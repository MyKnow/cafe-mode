using System.Runtime.InteropServices.WindowsRuntime;
using Windows.Devices.Enumeration;
using Windows.Graphics.Imaging;
using Windows.Media.Capture;
using Windows.Media.Capture.Frames;
using Windows.Media.Devices;
using Windows.Media.MediaProperties;

namespace CafeMode;

enum CameraState { On, Missing, Denied, Broken }

/// 그림을 차례로 넘겨주는 것. 점검할 때는 카메라 대신 그림 파일을 쓴다.
interface ICamera
{
    /// 카메라 스레드에서 불린다. 그림이 든 자리는 다음 장이 다시 쓰므로 돌아가기 전에 다 봐야 한다.
    event Action<Picture>? Taken;
    /// Start와 Stop은 UI 스레드에서 부른다.
    Task<CameraState> Start();
    Task Stop();
}

/// 노트북에 달린 카메라
sealed class Camera : ICamera
{
    /// 가상 카메라인지 알려 주는 값의 이름 (DEVPKEY_DeviceInterface_IsVirtualCamera)
    private const string IsVirtual = "{6EDC630D-C2E3-43B7-B2D1-20525A1AF120} 3";
    private const int Refused = unchecked((int)0x80070005);

    /// 가짜 카메라도 쓸지. 점검할 때만 바꾼다.
    public static bool TakesFake { get; set; }

    public event Action<Picture>? Taken;

    /// 켜고 끄는 일은 앱을 통틀어 한 번에 하나씩, 부른 차례대로 한다. 등록 창이 카메라를 다 끄기 전에 자리 비움이 켜려 들 수 있다.
    /// 카메라가 갑자기 뽑히면 몇십 초씩 걸리기도 해서, 일은 UI 스레드가 아닌 곳에서 한다.
    private static readonly SemaphoreSlim turn = new(1);
    private MediaCapture? capture;
    private MediaFrameReader? reader;
    private volatile bool isWanted;
    private double takenAt;
    private byte[] bytes = [];

    public async Task<CameraState> Start()
    {
        isWanted = true;
        await turn.WaitAsync();
        try
        {
            return await Task.Run(async () =>
            {
                if (capture != null) return CameraState.On;
                var state = await Open();
                if (state == CameraState.On) KeepOpen(capture!);
                return state;
            });
        }
        finally { turn.Release(); }
    }

    public async Task Stop()
    {
        isWanted = false;
        await turn.WaitAsync();
        try { await Task.Run(Close); }
        finally { turn.Release(); }
    }

    /// 노트북이 자다 깨거나 다른 앱이 카메라를 가져가면 그림이 끊긴다. 5초 동안 안 오면 닫고 다시 켜 본다.
    private async void KeepOpen(MediaCapture mine)
    {
        while (isWanted)
        {
            await Task.Delay(1000);
            if (Clock.Now - takenAt < 5) continue;
            await turn.WaitAsync();
            try
            {
                if (!isWanted || (capture != mine && capture != null)) return;
                await Close();
                takenAt = Clock.Now;
                if (await Open() == CameraState.On) mine = capture!;
            }
            finally { turn.Release(); }
        }
    }

    private async Task<CameraState> Open()
    {
        // 혼자 쓰겠다고 해야 사람을 따라 화면을 옮기는 기능을 끌 수 있다. 화상 회의 중이라 안 되면 같이 쓴다.
        foreach (var way in (MediaCaptureSharingMode[])[MediaCaptureSharingMode.ExclusiveControl, MediaCaptureSharingMode.SharedReadOnly])
        {
            try
            {
                if (await Find() is not { } source) return CameraState.Missing;
                await Open(source, way);
                takenAt = Clock.Now;
                return CameraState.On;
            }
            catch (Exception problem)
            {
                await Close();
                if (problem.HResult == Refused) return CameraState.Denied;
            }
        }
        return CameraState.Broken;
    }

    /// 적외선 카메라와, 영상 합성 프로그램이 만든 가짜 카메라는 뺀다. 남은 것 가운데 화면 쪽에 달린 것을 먼저 고른다.
    private static async Task<MediaFrameSourceInfo?> Find()
    {
        List<(bool IsFront, MediaFrameSourceInfo Source)> found = [];
        foreach (var group in await MediaFrameSourceGroup.FindAllAsync())
        {
            var source = group.SourceInfos.FirstOrDefault(it =>
                it.SourceKind == MediaFrameSourceKind.Color && it.MediaStreamType is MediaStreamType.VideoPreview or MediaStreamType.VideoRecord);
            if (source?.DeviceInformation is not { } device) continue;
            var more = await DeviceInformation.CreateFromIdAsync(device.Id, new List<string> { IsVirtual });
            if (!TakesFake && more.Properties.TryGetValue(IsVirtual, out var isVirtual) && isVirtual is true) continue;
            found.Add((device.EnclosureLocation?.Panel == Windows.Devices.Enumeration.Panel.Front, source));
        }
        return found.OrderByDescending(it => it.IsFront).FirstOrDefault().Source;
    }

    private async Task Open(MediaFrameSourceInfo info, MediaCaptureSharingMode way)
    {
        capture = new();
        await capture.InitializeAsync(new()
        {
            SourceGroup = info.SourceGroup, SharingMode = way,
            StreamingCaptureMode = StreamingCaptureMode.Video, MemoryPreference = MediaCaptureMemoryPreference.Cpu,
        });
        var source = capture.FrameSources[info.Id];
        if (way == MediaCaptureSharingMode.ExclusiveControl)
        {
            // 1280×720을 1초에 30번. 없으면 카메라가 정한 대로 둔다.
            var format = source.SupportedFormats.FirstOrDefault(it =>
                it.VideoFormat is { Width: 1280, Height: 720 } && Math.Abs((double)it.FrameRate.Numerator / it.FrameRate.Denominator - 30) < 1);
            if (format != null) await source.SetFormatAsync(format);
            TurnOffEffects(capture.VideoDeviceController);
        }
        var video = source.CurrentFormat.VideoFormat;
        var width = Math.Min(1280, video.Width);
        var size = new BitmapSize { Width = width, Height = width * video.Height / video.Width / 2 * 2 };
        reader = await capture.CreateFrameReaderAsync(source, MediaEncodingSubtypes.Bgra8, size);
        reader.AcquisitionMode = MediaFrameReaderAcquisitionMode.Realtime;
        reader.FrameArrived += Arrived;
        if (await reader.StartAsync() != MediaFrameReaderStartStatus.Success) throw new InvalidOperationException();
    }

    /// 화면이 사람을 따라다니면 누구든 늘 가운데에 있는 것처럼 보이고, 배경을 흐리게 하면 지나가는 사람이 안 보인다.
    private static void TurnOffEffects(VideoDeviceController controls)
    {
        try
        {
            if (controls.DigitalWindowControl is { IsSupported: true } framing) framing.Configure(DigitalWindowMode.Off);
            // 배경 흐리기(KSPROPERTY_CAMERACONTROL_EXTENDED_BACKGROUNDSEGMENTATION, 41번)를 끔(0)으로 정한다.
            byte[] which = [.. new Guid("1CB79112-C0D2-4213-9CA6-CD4FDB927972").ToByteArray(), .. BitConverter.GetBytes(41), .. BitConverter.GetBytes(2)];
            byte[] off = [.. BitConverter.GetBytes(1), .. BitConverter.GetBytes(uint.MaxValue), .. BitConverter.GetBytes(40), .. new byte[28]];
            controls.SetDevicePropertyByExtendedId(which, off);
        }
        catch (Exception) { }   // 이런 기능이 없는 카메라는 오류로 답하기도 한다.
    }

    private void Arrived(MediaFrameReader sender, MediaFrameArrivedEventArgs arrived)
    {
        using var frame = sender.TryAcquireLatestFrame();
        using var bitmap = frame?.VideoMediaFrame?.SoftwareBitmap;
        if (bitmap == null) return;
        takenAt = Clock.Now;
        var length = bitmap.PixelWidth * bitmap.PixelHeight * 4;
        if (bytes.Length != length) bytes = new byte[length];
        bitmap.CopyToBuffer(bytes.AsBuffer());
        Taken?.Invoke(new(bytes, bitmap.PixelWidth, bitmap.PixelHeight));
    }

    /// 카메라가 이미 뽑혔으면 닫는 것도 실패한다.
    private async Task Close()
    {
        var (oldReader, oldCapture) = (reader, capture);
        (reader, capture) = (null, null);
        if (oldReader != null) oldReader.FrameArrived -= Arrived;
        try { if (oldReader != null) await oldReader.StopAsync(); } catch (Exception) { }
        try { oldReader?.Dispose(); } catch (Exception) { }
        try { oldCapture?.Dispose(); } catch (Exception) { }
    }
}

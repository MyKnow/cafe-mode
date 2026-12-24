using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Windows.Data.Xml.Dom;
using Windows.UI.Notifications;
using Process = System.Diagnostics.Process;

namespace CafeMode;

/// GitHub의 컴퓨터에는 카메라, 소리 장치, 두 번째 모니터가 없다. 가짜를 깔아 놓고 본다. 까는 방법은 windows-parts.yml에 있다.
static partial class SelfCheck
{
    /// 그린 얼굴을 보여 주는 가짜 카메라로 등록하고, 카메라를 뽑았다가 다시 꽂아 본다.
    private static async Task RealCamera(App app)
    {
        var camera = new Camera();
        var (count, size) = (0, "");
        camera.Taken += picture => { count++; size = $"{picture.Width}×{picture.Height}"; };
        var clock = Stopwatch.StartNew();
        var state = await camera.Start();
        Check("the camera opens", state == CameraState.On, $"{state} {clock.Elapsed.TotalSeconds:0.00}초");
        await CheckSoon("a picture arrives", 5, () => count > 0);
        count = 0;
        await Pause(2);
        Check("pictures keep coming", count > 20, $"1초에 {count / 2.0}장, {size}");
        await camera.Stop();
        count = 0;
        await Pause(1);
        Check("nothing comes after closing", count == 0, count);

        app.Enroll();
        await Pause(1);
        var window = app.Windows.OfType<EnrollWindow>().Single();
        window.Begin();
        await CheckSoon("the face in the cup is taken", 10, () => window.Next.IsEnabled);
        Shoot("camera-enroll", window);
        Push(window.Next);
        await CheckSoon("the face is saved", 2, () => OwnerFile.Exists);

        // 등록 창이 카메라를 끄는 중에 바로 시작해 본다.
        window.Close();
        app.StartAway();
        await Pause(5);
        Check("it waits while the owner is sitting", app.Away.IsArmed);
        var plugged = Process.GetProcessesByName("vcam_host").Single();
        var host = plugged.MainModule!.FileName;
        plugged.Kill();
        var took = await Until(() => app.Away.Cover != null, 8);
        Check("it covers when the camera is gone", took < 5, $"{took:0.00}초");
        await Pause(2);
        Shoot("camera-gone");
        using var again = Process.Start(new ProcessStartInfo(host, "start") { CreateNoWindow = true })!;
        await CheckSoon("the owner opens it when the camera is back", 25, () => !app.Away.IsOn);
        again.Kill();
    }

    /// 이어폰을 쓰는 동안 스피커를 막고, 끊기면 알리는지 본다.
    private static async Task Speaker(App app)
    {
        var outputs = new Outputs();
        foreach (var it in outputs.All) Note($"{it}");
        Note($"지금 소리 나는 곳 {outputs.Current?.Name ?? "없음"}, 패널에 보일 상태 {app.Speaker.State?.ToString() ?? "없음"}");
        if (outputs.Speaker is not { } speaker || outputs.All.FirstOrDefault(it => it.Id != speaker.Id) is not { } other) return;
        Notice? Told() => app.Windows.OfType<Notice>().FirstOrDefault();
        var changes = 0;
        outputs.Changed += () => changes++;
        var system = (IPolicyConfig)new PolicyConfigClient();
        // 장치 하나를 이어폰(3번)처럼 꾸민다.
        var (form, name) = (new PropertyKey("1da5d803-d492-4edd-8c23-e0c0ffee7f0e", 0), new PropertyKey("a45c254e-df1c-4efd-8020-67d146a850e0", 2));
        Note($"이어폰으로 꾸미기 {system.SetPropertyValue(other.Id, 0, form, new() { Type = (ushort)VarEnum.VT_UI4, Number = 3 }):X}");
        system.SetPropertyValue(other.Id, 0, name, new() { Type = (ushort)VarEnum.VT_LPWSTR, Pointer = Marshal.StringToCoTaskMemUni("AirPods Pro") });
        await Pause(1);
        if (outputs.All.FirstOrDefault(it => it.Kind == OutputKind.Earphones) is not { } earphones) { Check("earphones can be imitated", false); return; }

        Use(speaker);
        await Pause(1);
        Check("the speaker plays without earphones", !outputs.IsMuted(speaker.Id) && app.Speaker.State == SpeakerState.Waiting, app.Speaker.State);
        Use(earphones);
        await CheckSoon("earphones mute the speaker", 3, () => outputs.IsMuted(speaker.Id));
        Check("the change is heard", changes > 0 && app.Speaker.State == SpeakerState.Guarding, $"{changes}번 {app.Speaker.State}");
        Check("it can still be undone after a crash", Saved.Now.HoldsSpeaker);
        system.SetEndpointVisibility(earphones.Id, 0);
        await CheckSoon("a notice comes when they drop", 3, () => Told() != null);
        await Pause(0.5);
        Check("the speaker stays muted", outputs.Current?.Id == speaker.Id && outputs.IsMuted(speaker.Id) && app.Speaker.State == SpeakerState.Dropped, app.Speaker.State);
        Shoot("speaker-dropped");
        Push(Told()!.Press);
        await CheckSoon("its button brings the speaker back", 2, () => !outputs.IsMuted(speaker.Id));

        system.SetEndpointVisibility(earphones.Id, 1);
        await Pause(1);
        Use(earphones);
        await CheckSoon("earphones mute it again", 3, () => outputs.IsMuted(speaker.Id));
        outputs.Mute(speaker.Id, false);
        await CheckSoon("the owner may unmute it", 2, () => app.Speaker.State == SpeakerState.Waiting);
        app.Speaker.IsOn = false;
        app.Speaker.IsOn = true;
        await CheckSoon("switching it off and on guards again", 2, () => outputs.IsMuted(speaker.Id));
        system.SetEndpointVisibility(earphones.Id, 0);
        await CheckSoon("a notice comes again", 3, () => Told() != null);
        Press(Keys.VolumeUp);
        await CheckSoon("the volume key brings the speaker back", 2, () => !outputs.IsMuted(speaker.Id));
        await CheckSoon("and the notice goes away", 2, () => Told() == null);
        // 이어폰을 다시 켜면 윈도우가 저절로 그리로 넘어가기도 하므로, 그전에 주인이 막아 둔다.
        outputs.Mute(speaker.Id, true);
        await Pause(0.5);
        system.SetEndpointVisibility(earphones.Id, 1);
        await Pause(1);
        Use(earphones);
        await Pause(1);
        app.Speaker.Release();
        await Pause(0.5);
        Check("a speaker muted by the owner is left alone", outputs.IsMuted(speaker.Id) && app.Speaker.State == SpeakerState.Waiting, app.Speaker.State);
        outputs.Mute(speaker.Id, false);

        void Use(Output output) { for (var role = 0; role < 3; role++) Marshal.ThrowExceptionForHR(system.SetDefaultEndpoint(output.Id, role)); }
    }

    /// 덮은 동안 모니터를 뽑고 꽂아도 빈 곳이 없어야 한다.
    private static async Task Monitors(App app)
    {
        Note($"모니터 {string.Join(' ', Cover.Monitors)}");
        app.StartAway();
        await PageIsUp(app.Away.Cover?.Windows[^1].View);
        await Pause(2);
        await CheckPicture(app, "monitors-both");
        var count = Cover.Monitors.Length;
        await Plug("Disable");
        await CheckSoon("a monitor is unplugged", 10, () => Cover.Monitors.Length < count);
        await Pause(2.5);
        await CheckPicture(app, "monitors-one");
        await Plug("Enable");
        await CheckSoon("a monitor is plugged in", 10, () => Cover.Monitors.Length == count);
        await Pause(2.5);
        await CheckPicture(app, "monitors-again");
        Check("it did not lock by itself", !LockScreen.IsShowing);
        app.Away.Finish();
        await CheckSoon("it lifts", 2, () => !app.Away.IsOn);

        static Task Plug(string way) => Process.Start(new ProcessStartInfo("powershell", $"-Command Get-PnpDevice -Class Display | Where-Object FriendlyName -like '*Virtual Display*' | {way}-PnpDevice -Confirm:$false") { CreateNoWindow = true })!.WaitForExitAsync();
    }

    /// 덮은 동안 온 알림이 화면 위로 나오는지 본다.
    private static async Task Toast(App app)
    {
        Tell("덮기 전");
        await Pause(2);
        Shoot("toast-before");
        app.StartAway();
        await Pause(3);
        Check("Windows holds notifications back", Tell("덮은 뒤") is 2 or 3);
        for (var time = 0; time < 4; time++) { await Pause(0.7); Note($"맨 위에 있음 {IsOnTop}"); }
        Shoot("toast-covered");
        app.Away.Finish();
        await Pause(1);

        static int Tell(string text)
        {
            SHQueryUserNotificationState(out var state);
            Note($"{text} 윈도우가 보는 상태 {state} (5면 알림을 보이고, 2나 3이면 전체 화면이라 미룬다)");
            var toast = new XmlDocument();
            toast.LoadXml($"<toast duration='long'><visual><binding template='ToastGeneric'><text>비밀 이야기</text><text>{text}에 온 알림</text></binding></visual></toast>");
            ToastNotificationManager.CreateToastNotifier(@"{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe").Show(new(toast));
            return state;
        }
    }

    [DllImport("shell32")] private static extern int SHQueryUserNotificationState(out int state);
}

/// 소리 설정 창이 쓰는 기능. 문서에는 없다.
[ComImport, Guid("870AF99C-171D-4F9E-AF0D-E63DF40C2BC9")]
class PolicyConfigClient;

[ComImport, Guid("F8679F50-850A-41CF-9C72-430F290290C8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IPolicyConfig
{
    void GetMixFormat(); void GetDeviceFormat(); void ResetDeviceFormat(); void SetDeviceFormat(); void GetProcessingPeriod();
    void SetProcessingPeriod(); void GetShareMode(); void SetShareMode(); void GetPropertyValue();
    [PreserveSig] int SetPropertyValue([MarshalAs(UnmanagedType.LPWStr)] string id, int isEffect, in PropertyKey key, in PropVariant value);
    [PreserveSig] int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role);
    [PreserveSig] int SetEndpointVisibility([MarshalAs(UnmanagedType.LPWStr)] string id, int isVisible);
}

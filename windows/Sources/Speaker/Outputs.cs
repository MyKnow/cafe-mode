using System.Runtime.InteropServices;
using System.Windows.Threading;

namespace CafeMode;

/// 소리가 나는 장치 하나
/// <param name="IsVirtual">프로그램이 만든 가짜 장치인지</param>
sealed record Output(string Id, string Name, OutputKind Kind, bool IsVirtual)
{
    public static Output From(string id, string name, uint form, Guid container, string? bus)
    {
        const uint Speakers = 1, Headphones = 3, Headset = 5;
        // 윈도우는 노트북 안에 든 장치에 모두 이 번호를 붙인다.
        var isInside = container == new Guid("00000000-0000-0000-ffff-ffffffffffff");
        return new(id, name, form is Headphones or Headset ? OutputKind.Earphones : form == Speakers && isInside ? OutputKind.Speaker : OutputKind.Other, bus is "ROOT" or "SWD");
    }
}

/// 윈도우의 소리 장치(Core Audio)를 보고, 끄고 켠다. 모두 UI 스레드에서만 부른다.
sealed class Outputs : IMMNotificationClient, IAudioEndpointVolumeCallback
{
    private const int Render = 0, Multimedia = 1;
    private const uint ActiveOnly = 1, ReadOnly = 0, InProcess = 1;
    private static readonly PropertyKey
        name = new("a45c254e-df1c-4efd-8020-67d146a850e0", 14),
        bus = new("a45c254e-df1c-4efd-8020-67d146a850e0", 24),
        container = new("8c7ed206-3f8a-4827-b3ab-ae9e1faefc6c", 2),
        form = new("1da5d803-d492-4edd-8c23-e0c0ffee7f0e", 0);

    /// 소리 나는 곳이 바뀌었거나, 스피커가 꺼지거나 켜졌다.
    public event Action? Changed;

    private readonly Dispatcher ui = Dispatcher.CurrentDispatcher;
    private readonly IMMDeviceEnumerator devices = (IMMDeviceEnumerator)new MMDeviceEnumerator();
    private readonly Dictionary<string, IAudioEndpointVolume> volumes = [];

    public Outputs() => devices.RegisterEndpointNotificationCallback(this);

    public Output? Current => devices.GetDefaultAudioEndpoint(Render, Multimedia, out var device) < 0 ? null : Describe(device!);

    /// 노트북에 든 스피커. 소리 장치가 없거나 알아볼 수 없으면 null이다.
    /// 스팀이나 VB-CABLE이 만든 가짜 스피커도 똑같아 보이므로, 진짜가 있으면 진짜를 고른다.
    public Output? Speaker => All.Where(it => it.Kind == OutputKind.Speaker).MinBy(it => it.IsVirtual);

    /// 지금 소리를 낼 수 있는 장치
    public IEnumerable<Output> All
    {
        get
        {
            if (devices.EnumAudioEndpoints(Render, ActiveOnly, out var list) < 0) yield break;
            list!.GetCount(out var count);
            for (uint at = 0; at < count; at++)
                if (list.Item(at, out var device) >= 0) yield return Describe(device!);
        }
    }

    public bool IsMuted(string id) => Volume(id) is { } volume && volume.GetMute(out var isMuted) >= 0 && isMuted;

    public void Mute(string id, bool isMuted) => Volume(id)?.SetMute(isMuted, 0);

    /// 한 번 연 장치는 들고 있어야 누가 끄고 켜는지 들을 수 있다.
    private IAudioEndpointVolume? Volume(string id)
    {
        if (volumes.TryGetValue(id, out var known)) return known;
        if (devices.GetDevice(id, out var device) < 0 || device!.Activate(typeof(IAudioEndpointVolume).GUID, InProcess, 0, out var made) < 0) return null;
        var volume = (IAudioEndpointVolume)made!;
        volume.RegisterControlChangeNotify(this);
        return volumes[id] = volume;
    }

    private static Output Describe(IMMDevice device)
    {
        device.GetId(out var id);
        device.OpenPropertyStore(ReadOnly, out var store);
        return Output.From(id, Read(store, name) as string ?? "", Read(store, form) as uint? ?? 0, Read(store, container) as Guid? ?? default, Read(store, bus) as string);
    }

    private static object? Read(IPropertyStore? store, PropertyKey key)
    {
        if (store == null || store.GetValue(key, out var value) < 0) return null;
        try
        {
            return (VarEnum)value.Type switch
            {
                VarEnum.VT_UI4 => value.Number,
                VarEnum.VT_LPWSTR => Marshal.PtrToStringUni(value.Pointer),
                VarEnum.VT_CLSID => Marshal.PtrToStructure<Guid>(value.Pointer),
                _ => null,
            };
        }
        finally { PropVariantClear(ref value); }
    }

    /// 윈도우가 자기 스레드에서 알려 온다. 거기서 기다리게 하면 멈출 수 있어서, 말만 전하고 바로 돌아간다.
    private void Post(string? gone = null) => ui.BeginInvoke(() =>
    {
        // 상태가 바뀐 장치는 다시 열어야 한다.
        if (gone != null && volumes.Remove(gone, out var volume)) volume.UnregisterControlChangeNotify(this);
        Changed?.Invoke();
    });

    void IMMNotificationClient.OnDeviceStateChanged(string id, uint state) => Post(gone: id);
    void IMMNotificationClient.OnDefaultDeviceChanged(int flow, int role, string? id) => Post();
    void IAudioEndpointVolumeCallback.OnNotify(nint data) => Post();
    void IMMNotificationClient.OnDeviceAdded(string id) { }
    void IMMNotificationClient.OnDeviceRemoved(string id) { }
    void IMMNotificationClient.OnPropertyValueChanged(string id, PropertyKey key) { }

    [DllImport("ole32")] private static extern int PropVariantClear(ref PropVariant value);
}

// ── 아래는 윈도우가 정한 모양이다. 함수의 차례를 바꾸면 안 된다. ──

readonly struct PropertyKey(string format, uint id)
{
    private readonly Guid format = new(format);
    private readonly uint id = id;
}

[StructLayout(LayoutKind.Explicit, Size = 24)]
struct PropVariant
{
    [FieldOffset(0)] public ushort Type;
    [FieldOffset(8)] public uint Number;
    [FieldOffset(8)] public nint Pointer;
}

[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
class MMDeviceEnumerator;

[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator
{
    [PreserveSig] int EnumAudioEndpoints(int flow, uint states, out IMMDeviceCollection? devices);
    [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice? device);
    [PreserveSig] int GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IMMDevice? device);
    [PreserveSig] int RegisterEndpointNotificationCallback(IMMNotificationClient client);
}

[ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceCollection
{
    [PreserveSig] int GetCount(out uint count);
    [PreserveSig] int Item(uint index, out IMMDevice? device);
}

[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice
{
    [PreserveSig] int Activate(in Guid kind, uint context, nint options, [MarshalAs(UnmanagedType.IUnknown)] out object? made);
    [PreserveSig] int OpenPropertyStore(uint access, out IPropertyStore? store);
    void GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
}

[ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IPropertyStore
{
    [PreserveSig] int GetCount(out uint count);
    [PreserveSig] int GetAt(uint index, out PropertyKey key);
    [PreserveSig] int GetValue(in PropertyKey key, out PropVariant value);
}

[ComImport, Guid("7991EEC9-7E89-4D85-8390-6C703CEC60C0"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMNotificationClient
{
    void OnDeviceStateChanged([MarshalAs(UnmanagedType.LPWStr)] string id, uint state);
    void OnDeviceAdded([MarshalAs(UnmanagedType.LPWStr)] string id);
    void OnDeviceRemoved([MarshalAs(UnmanagedType.LPWStr)] string id);
    void OnDefaultDeviceChanged(int flow, int role, [MarshalAs(UnmanagedType.LPWStr)] string? id);
    void OnPropertyValueChanged([MarshalAs(UnmanagedType.LPWStr)] string id, PropertyKey key);
}

[ComImport, Guid("657804FA-D6AD-4496-8A60-352752AF4F89"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolumeCallback
{
    void OnNotify(nint data);
}

[ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume
{
    [PreserveSig] int RegisterControlChangeNotify(IAudioEndpointVolumeCallback callback);
    [PreserveSig] int UnregisterControlChangeNotify(IAudioEndpointVolumeCallback callback);

    // 부르지 않는다. 자리만 지킨다.
    void GetChannelCount(); void SetMasterVolumeLevel(); void SetMasterVolumeLevelScalar();
    void GetMasterVolumeLevel(); void GetMasterVolumeLevelScalar(); void SetChannelVolumeLevel();
    void SetChannelVolumeLevelScalar(); void GetChannelVolumeLevel(); void GetChannelVolumeLevelScalar();

    [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool isMuted, nint context);
    [PreserveSig] int GetMute([MarshalAs(UnmanagedType.Bool)] out bool isMuted);
}

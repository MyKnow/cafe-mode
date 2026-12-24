using System.Windows.Threading;

namespace CafeMode;

/// 카메라로 사람이 어디에 있는지 본다. 얼굴을 등록했다면 가까운 얼굴의 특징도 뽑는다.
/// 영상은 한 번 본 뒤 바로 버리고 저장하지 않는다.
sealed class PeopleWatcher
{
    /// 점검할 때만 바꾼다.
    public static Func<ICamera> MakeCamera { get; set; } = () => new Camera();

    /// 모델을 읽는 데 시간이 걸려서 한 번만 읽고, 앱을 켤 때 미리 읽어 둔다.
    private static readonly Lazy<Eyes> eyes = new(() => Eyes.Load(Path.Combine(AppContext.BaseDirectory, "models")));
    public static void WarmUp() => Task.Run(() => eyes.Value);

    /// 한 번 볼 때마다 UI 스레드에서 불린다.
    public event Action<Look>? Looked;
    /// 얼굴을 비교할 일이 있을 때만 켠다. Start를 부르기 전에 정해 둔다.
    public bool ReadsFaces { get; set; }
    /// 거울처럼 비추려고 그림을 그대로 받을 때 쓴다. 카메라 스레드에서 불린다.
    public event Action<Picture>? Taken { add => camera.Taken += value; remove => camera.Taken -= value; }

    private readonly ICamera camera = MakeCamera();
    private readonly Dispatcher ui = Dispatcher.CurrentDispatcher;
    private readonly Pace pace = new();
    private byte[] bytes = [];
    private volatile bool isLooking;
    private double nextLook;
    private volatile bool isOn;

    public PeopleWatcher() => camera.Taken += picture =>
    {
        if (!isOn || isLooking || Clock.Now < nextLook) return;
        isLooking = true;
        // 보는 동안에도 카메라가 다음 장을 찍을 수 있게 옮겨 담는다.
        if (bytes.Length != picture.Bytes.Length) bytes = new byte[picture.Bytes.Length];
        picture.Bytes.CopyTo(bytes, 0);
        Task.Run(() => Look(picture with { Bytes = bytes }));
    };

    public async Task<CameraState> Start()
    {
        isOn = true;
        var state = await camera.Start();
        if (state == CameraState.On) Saved.Change(it => it with { HasUsedCamera = true });
        return state;
    }

    public Task Stop()
    {
        isOn = false;
        return camera.Stop();
    }

    private void Look(Picture picture)
    {
        try
        {
            var began = Clock.Now;
            var look = eyes.Value.See(picture, ReadsFaces);
            nextLook = began + pace.Rest(look.Faces.Count > 0, began, Clock.Now - began);
            ui.BeginInvoke(() => { if (isOn) Looked?.Invoke(look); });
        }
        finally { isLooking = false; }
    }
}

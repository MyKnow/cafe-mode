using System.Windows.Threading;
using Microsoft.Win32;

namespace CafeMode;

enum AwayMode
{
    Real,
    /// 잠그지 않고 30초 뒤에 저절로 걷힌다. esc를 누르면 바로 걷힌다.
    Trial,
}

/// 자리 비움을 시작하고 끝낸다. 화면(Cover), 카메라(PeopleWatcher), 잠금 화면(LockScreen)을 여기서 잇는다.
sealed class Away
{
    /// 자리 비우기를 누른 때부터 화면이 다 걷힐 때까지 true이다.
    public bool IsOn { get; private set; }
    /// 자리 비우기를 눌렀지만 주인이 아직 앉아 있어서 덮지 않은 상태
    public bool IsArmed { get; private set; }
    /// 주인이 자리에 없다고 볼지. 덮기를 기다리는 동안은 아직 앉아 있으므로 false이다.
    public bool IsAway => IsOn && !IsArmed;
    public Cover? Cover { get; private set; }

    private readonly PeopleWatcher watcher = new();
    private readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromSeconds(0.25) };
    private AwayMode mode;
    private OwnerFace? owner;
    private bool isWatching;

    // 덮기 전에 주인이 뜨기를 기다릴 때 쓴다. leaving은 얼굴로 연 다음에도 쓴다.
    private double armedAt;
    private LeavingRules? leaving;
    private Use? use;
    private Hint? hint;
    private ScreenView? warm;

    // 덮은 동안에 쓴다.
    private AwayRules rules = new(0);
    private FaceRules? faceRules;
    private nint lastWindow;
    private int timesLost;
    private Watchdog? watchdog;
    /// 노트북을 잠그는 중이거나 화면을 걷는 중. 이때는 카메라에 보인 것에 반응하지 않고, 또 잠그지도 않는다.
    private bool isResting;

    public Away()
    {
        watcher.Looked += Saw;
        timer.Tick += (_, _) => { if (IsArmed) WaitTick(); else Tick(); };
        LockScreen.Locked += () => { if (Cover != null) Rest(); };
        LockScreen.Unlocked += () => Finish();
        // 모니터를 꽂거나 빼면 빈 곳이 생기지 않게 다시 덮는다.
        SystemEvents.DisplaySettingsChanged += (_, _) => Recover();
    }

    /// 얼굴을 등록했다면 바로 덮지 않고, 주인이 자리를 뜰 때까지 지켜보다가 덮는다.
    /// 그렇지 않으면 떠났는지 알 수 없으니 바로 덮는다. isGone은 이미 자리를 뜬 것을 알고 다시 덮을 때 쓴다.
    public async Task Start(AwayMode mode, bool isGone = false)
    {
        // 기다리는 중에 다시 눌렀으면 처음부터 다시 기다린다.
        if (IsArmed) Disarm();
        if (IsOn) return;
        IsOn = true;
        this.mode = mode;
        owner = OwnerFile.Load();
        if (owner == null || isGone)
        {
            // 카메라를 처음 켤 때는 윈도우가 허락을 물을 수 있다. 그 창이 자리 비움 화면에 가리지 않도록 먼저 켜 본다.
            // 아무도 대답하지 않으면 30초 뒤에는 덮는다.
            if (!Saved.Now.HasUsedCamera) await Task.WhenAny(Watch(), Task.Delay(TimeSpan.FromSeconds(30)));
            Put();
            if (!isWatching) await Watch();
            return;
        }
        IsArmed = true;
        armedAt = Clock.Now;
        leaving = new(armedAt);
        use = new();
        warm = ScreenView.WarmUp();
        hint = new("자리를 뜨면 화면을 덮을게요. 노트북을 다시 쓰면 취소돼요.");
        timer.Start();
        await Watch();
        if (IsArmed && !isWatching) Put();
    }

    // ── 덮기 전 ──

    private void WaitTick()
    {
        var isUsed = use!.Saw();
        if (LockScreen.IsShowing) { Disarm(); return; }
        // 일어나면서 건드린 것까지 취소로 치지 않도록 처음 몇 초는 넘긴다.
        if (isUsed && Clock.Now >= armedAt + AwayRules.Settling) { Disarm("노트북을 써서 자리 비우기를 취소했어요."); return; }
        if (mode == AwayMode.Trial && Clock.Now >= armedAt + AwayRules.Trial) { Disarm("자리를 뜨지 않아서 체험을 끝냈어요."); return; }
        CoverIfLeft();
    }

    private void CoverIfLeft()
    {
        if (IsArmed && leaving!.HasLeft(Clock.Now)) Put();
    }

    private void Disarm(string? saying = null)
    {
        StopWaiting(saying);
        warm?.Dispose();
        warm = null;
        watcher.Stop();
        isWatching = false;
        IsOn = false;
    }

    private void StopWaiting(string? saying = null)
    {
        IsArmed = false;
        leaving = null;
        timer.Stop();
        hint?.Close(saying);
        hint = null;
    }

    // ── 덮기 ──

    private void Put()
    {
        StopWaiting();
        lastWindow = Native.GetForegroundWindow();
        rules = new(Clock.Now);
        faceRules = owner == null ? null : new();
        timesLost = 0;
        isResting = false;
        // 덮다가 멈출 수도 있으니 먼저 켠다.
        if (mode == AwayMode.Real) watchdog = new();
        Raise();
        // 치우는 동안 앱이 0.2초쯤 멈추기도 한다. 새 화면의 얼굴이 늦게 뜨지 않게 다 뜬 다음에 치운다.
        DisposeLater(warm, seconds: 2);
        warm = null;
        StayAwake.On();
        timer.Start();
    }

    /// 모든 모니터에 화면을 올린다.
    private void Raise()
    {
        Cover = mode == AwayMode.Trial ? new("체험 중이에요. 30초 뒤에 저절로 걷히고, esc를 누르면 바로 걷혀요.", () => Finish()) : new();
        Cover.Touched += Touched;
        Cover.UnlockAsked += Lock;
        Cover.StayOnTop();
        ShowWatching();
    }

    private void Recover()
    {
        if (Cover is not { } old || old.Windows.Select(it => it.Bounds).SequenceEqual(Cover.Monitors)) return;
        Raise();
        DisposeLater(old, seconds: 0.1);
    }

    /// 새 화면은 다 덮고 나서야 WebView2를 부탁한다(ScreenView.Load). 옛것을 그보다 먼저 치우면 WebView2가 꺼졌다가 처음부터 다시 켜질 수 있다.
    private static async void DisposeLater(IDisposable? old, double seconds)
    {
        await Task.Delay(TimeSpan.FromSeconds(seconds));
        old?.Dispose();
    }

    // ── 카메라 ──

    private async Task Watch()
    {
        watcher.ReadsFaces = owner != null;
        isWatching = await watcher.Start() == CameraState.On;
        // 카메라가 켜지는 사이에 걷혔거나 잠겼을 수 있다.
        if (IsOn && !isResting) { ShowWatching(); return; }
        isWatching = false;
        await watcher.Stop();
    }

    /// 카메라가 켜져 있을 때만 카메라 안내와 얼굴로 여는 방법을 보여 준다.
    private void ShowWatching()
    {
        Cover?.Tell("setWatching", isWatching);
        if (isWatching && owner != null)
            Cover?.OfferFace(mode == AwayMode.Trial ? "체험 중이에요. 돌아와서 화면을 보면 얼굴로 열려요. esc를 누르면 바로 걷혀요." : null);
    }

    /// 카메라로 한 번 볼 때마다 불린다.
    private void Saw(Look look)
    {
        var likeness = owner?.Likeness(look.Faces);
        leaving?.Saw(likeness, look.SeatIsTaken, Clock.Now);
        CoverIfLeft();
        if (Cover == null || isResting) return;
        Cover.Tell("setPeople", look.People.Select(it => new { x = it.X, y = it.Y, size = it.Size }));
        if (faceRules?.Saw(likeness) == true) Finish(byFace: true);
    }

    // ── 누가 만졌을 때 ──

    private void Tick()
    {
        watchdog?.Pat();
        if (isResting) return;
        if (mode == AwayMode.Trial && Clock.Now >= rules.StartedAt + AwayRules.Trial) { Finish(); return; }
        // 관리자 권한으로 켠 창, Ctrl+Alt+Del 화면, 창을 모두 늘어놓는 작업 보기에는 밀릴 수밖에 없다. 그때는 진짜로 잠근다.
        // 화면은 가린 채로 초점만 빼앗겼으면 조금 더 기다린다. 다른 앱이 켜지는 동안에는 되찾는 데 1초쯤 걸리기도 한다.
        timesLost = Cover!.StayOnTop() ? 0 : timesLost + 1;
        var isLost = timesLost >= (Cover.IsOnTop ? 6 : 2);
        if (mode == AwayMode.Real && (isLost || rules.ShouldLock(Clock.Now))) Lock();
    }

    private void Touched()
    {
        if (isResting || Clock.Now < rules.StartedAt + AwayRules.Settling) return;
        if (mode == AwayMode.Trial)
        {
            Cover?.Tell("touched");
        }
        else if (rules.Touched(Clock.Now))
        {
            Cover?.Tell("touched", AwayRules.Patience);
            Cover?.EmphasizeUnlock();
        }
    }

    /// 윈도우의 진짜 잠금 화면을 띄운다. 주인이 거기서 열고 들어오면 자리 비움도 끝난다.
    private async void Lock()
    {
        if (isResting) return;
        // 잠금 화면에서 얼굴로 열 수 있게 카메라부터 놓아준다.
        await Rest();
        LockScreen.Show();
        await Task.Delay(TimeSpan.FromSeconds(3));
        if (Cover == null || LockScreen.IsShowing) return;
        // 잠기지 않았으면 덮은 채로 처음부터 다시 지켜본다.
        rules = new(Clock.Now);
        isResting = false;
        StayAwake.On();
        await Watch();
    }

    /// 노트북이 잠기면 이 화면은 보이지 않으니 카메라를 끄고, 화면이 꺼지는 것도 막지 않는다.
    private Task Rest(bool keepsWatching = false)
    {
        isResting = true;
        isWatching = false;
        Cover?.Tell("setWatching", false);
        StayAwake.Off();
        // 카메라가 말을 듣지 않아도 1초 뒤에는 넘어간다. 잠그는 일이 카메라를 기다리면 안 된다.
        return keepsWatching ? Task.CompletedTask : Task.WhenAny(watcher.Stop(), Task.Delay(1000));
    }

    // ── 걷기 ──

    public async void Finish(bool byFace = false)
    {
        if (Cover is not { } cover) return;
        Cover = null;
        var staysAlert = byFace && mode == AwayMode.Real;
        var openedAt = Clock.Now;
        timer.Stop();
        watchdog?.Dispose();
        watchdog = null;
        _ = Rest(keepsWatching: staysAlert);
        // 기다리게 하지 않는다. 쓰던 앱부터 돌려주고, 반기는 표정은 화면이 걷히는 동안에만 보여 준다.
        cover.LetGo();
        cover.Tell("welcome");
        Native.SetForegroundWindow(lastWindow);
        await cover.FadeOut();
        isResting = false;
        IsOn = false;
        if (staysAlert) await CoverAgainIfLeft(openedAt);
    }

    /// 얼굴로 열렸는데 아무것도 누르지 않고 자리를 뜨면 다시 덮는다.
    /// 물건만 집으러 왔다가 가거나, 나가다가 실수로 건드려 열린 경우이다.
    private async Task CoverAgainIfLeft(double openedAt)
    {
        var sinceOpening = new Use();
        leaving = new(Clock.Now);
        while (Clock.Now < openedAt + AwayRules.AfterOpening)
        {
            await Task.Delay(250);
            if (IsOn) return;
            // 쓰기 시작했거나, 덮개를 닫아 노트북이 잠긴 경우
            if (sinceOpening.Saw() || LockScreen.IsShowing) break;
            if (leaving.HasLeft(Clock.Now)) { await Start(AwayMode.Real, isGone: true); return; }
        }
        leaving = null;
        _ = watcher.Stop();
    }
}

using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;

namespace CafeMode;

/// 앱의 부품을 만들어 잇고, 창에서 시킨 일을 맡은 부품에 넘긴다.
partial class App
{
    internal Away Away { get; private set; } = null!;
    internal SpeakerGuard Speaker { get; private set; } = null!;
    internal CafeTab Tab { get; private set; } = null!;

    private Tray? tray;
    private Panel? panel;
    private SettingsWindow? settings;
    private PreviewWindow? preview;
    private Guide? guide;
    private EnrollWindow? enroll;

    // ── 켜고 끌 때 ──

    protected override void OnStartup(StartupEventArgs start)
    {
        base.OnStartup(start);
        if (!IsFirst()) { Shutdown(); return; }
#if CHECK
        SelfCheck.Start(this, start.Args);
#endif
        // 그래픽 장치로 그리면 창이 뜨는 사이에 첫 그림이 사라져 빈 채로 남기도 한다. 가상 컴퓨터에서는 알림 다섯 번에 한 번이 그랬다.
        RenderOptions.ProcessRenderMode = RenderMode.SoftwareOnly;
        LockWhenBroken();
        LockScreen.Watch();
        PeopleWatcher.WarmUp();
        // 모니터가 바뀌었다는 알림을 UI 스레드에서 받으려면, 앱이 돌기 시작한 뒤에 만들어야 한다.
        (Away, Speaker) = (new(), new());
        Tab = new(() => Away.IsAway || LockScreen.IsShowing, () => Speaker.IsPrivate);
        panel = new(this);
        tray = new("\uEC32", panel.Toggle, MakeMenu);
        Speaker.Start();
        Tab.Start();
        Autostart.Repair();
        // 작업 표시줄에만 있는 앱이라, 처음 켰을 때는 무엇이 생겼는지 안내한다.
        if (Saved.Now.HasOpened) return;
        Saved.Change(it => it with { HasOpened = true });
        ShowGuide();
    }

    /// 이미 켜져 있으면 그쪽에 창을 열어 달라고 부탁하고 false를 돌려준다. 아이콘이 숨겨져 있을 때 앱을 다시 켜면 이렇게 된다.
    private bool IsFirst()
    {
        var call = new EventWaitHandle(false, EventResetMode.AutoReset, "CafeMode", new NamedWaitHandleOptions(), out var isFirst);
        if (isFirst)
        {
            ThreadPool.RegisterWaitForSingleObject(call, (_, _) => Dispatcher.BeginInvoke(ShowPreview), null, Timeout.Infinite, executeOnlyOnce: false);
            return true;
        }
        const int anyone = -1;
        Native.AllowSetForegroundWindow(anyone);
        call.Set();
        return false;
    }

    /// 자리를 비운 동안 앱이 고장 나면 화면이 그대로 드러난다. 그전에 노트북을 잠근다.
    private void LockWhenBroken()
    {
        DispatcherUnhandledException += (_, broken) =>
        {
            if (Away is not { IsOn: true }) return;
            LockScreen.Show();
            // 다 덮은 화면은 주인이 잠금 화면을 열고 들어오면 걷힌다. 덮다가 고장 났으면 걷을 수 없으니 앱이 꺼지게 둔다.
            broken.Handled = Away.IsArmed || Away.Cover != null;
        };
        AppDomain.CurrentDomain.UnhandledException += (_, _) =>
        {
            if (Away is not { IsOn: true }) return;
            LockScreen.Show();
            // 돌아가면 앱이 꺼진다. 잠금 화면이 뜰 때까지 버틴다.
            Thread.Sleep(2000);
        };
    }

    /// 앱을 끄면 되돌릴 방법이 없어지므로, 막아 둔 스피커를 먼저 되돌린다.
    protected override void OnExit(ExitEventArgs exit)
    {
        Speaker?.Release();
        tray?.Dispose();
        base.OnExit(exit);
    }

    // ── 창에 보여 줄 상태와, 창에서 시킨 일 ──

    public PanelState PanelState =>
        new(OwnerFile.Exists, Speaker.State, Speaker.IsOn, Saved.Now.Visit, Saved.Now.RemindAfter, DateTime.UtcNow);

    public SettingsState SettingsState =>
        new(OwnerFile.Exists, Speaker.State == null ? null : Speaker.IsOn, Saved.Now.RemindAfter, Autostart.IsOn, Autostart.IsBlocked);

    public void StartAway() { if (CanLock()) Start(AwayMode.Real); }
    public void StartTrial() => Start(AwayMode.Trial);

    /// 회사에서 관리하는 노트북처럼 잠글 수 없으면, 남이 만져도 막을 방법이 없고 주인도 열 수 없다.
    private static bool CanLock()
    {
        if (LockScreen.IsAllowed) return true;
        MessageBox.Show("이 노트북은 잠그지 못하게 되어 있어요. 자리 비움 화면은 윈도우의 잠금 화면으로 열기 때문에 쓸 수 없어요.", "자리 비우기를 쓸 수 없어요");
        return false;
    }

    /// 기다리지 않으면 시작하다가 난 오류를 LockWhenBroken이 알 수 없다.
    private async void Start(AwayMode mode)
    {
        enroll?.Close();
        await Away.Start(mode);
    }

    public void ChangeMessage(string text)
    {
        Saved.Change(it => it with { Message = Message.Clean(text) });
        preview?.Screen?.Tell("setMessage", Saved.Now.Message);
    }

    public void ShowBuddy() => preview?.Screen?.Tell("setCharacter", Saved.Now.Buddy.Pick(Buddies.All));

    public void ChangeAutostart(bool isOn)
    {
        Autostart.IsOn = isOn;
        if (isOn && Autostart.IsBlocked) Links.Open(Links.StartupSettings);
    }

    public void EraseFace()
    {
        try { OwnerFile.Erase(); }
        catch (Exception problem) when (problem is IOException or UnauthorizedAccessException) { MessageBox.Show(problem.Message, "얼굴을 지우지 못했어요"); }
        ShowFaceState();
    }

    /// 얼굴을 등록하거나 지우면 열려 있는 창의 말도 바꾼다.
    private void ShowFaceState()
    {
        settings?.Refresh();
        preview?.Refresh();
        guide?.Refresh();
    }

    // ── 창 ──

    private ContextMenu MakeMenu()
    {
        panel?.Hide();
        var menu = new ContextMenu();
        Add("자리 비우기", StartAway);
        menu.Items.Add(new Separator());
        Add("설정…", ShowSettings);
        Add("카페 모드 끝내기", Shutdown);
        return menu;

        void Add(string title, Action work)
        {
            var item = new MenuItem { Header = title };
            item.Click += (_, _) => work();
            menu.Items.Add(item);
        }
    }

    /// 커서가 작업 표시줄의 아이콘 위에 있는지
    public bool IsOnIcon => TrayPlace?.Contains(System.Windows.Forms.Cursor.Position) == true;
    internal System.Drawing.Rectangle? TrayPlace => tray?.Place;

    /// 아이콘이 있는 화면 오른쪽 아래에 연다.
    public void ShowPanel()
    {
        var corner = System.Windows.Forms.Screen.PrimaryScreen!.WorkingArea;
        panel?.Toggle(corner.Right, corner.Bottom);
    }

    public void ShowSettings()
    {
        settings ??= Forget(new SettingsWindow(this), () => settings = null);
        Open(settings);
    }

    public void ShowPreview()
    {
        // 덮은 화면 위로 창이 뜨면 안 된다.
        if (Away.IsAway) return;
        preview ??= Forget(new PreviewWindow(this), () => preview = null);
        Open(preview);
    }

    public void ShowGuide()
    {
        guide ??= Forget(new Guide(this), () => guide = null);
        Open(guide);
    }

    public void Enroll()
    {
        if (!CanLock()) return;
        if (enroll == null)
        {
            enroll = Forget(new EnrollWindow(), () => enroll = null);
            enroll.Enrolled += ShowFaceState;
            enroll.TryAsked += StartTrial;
        }
        Open(enroll);
    }

    private static T Forget<T>(T window, Action forget) where T : Window
    {
        window.Closed += (_, _) => forget();
        return window;
    }

    private static void Open(Window window)
    {
        window.Show();
        if (window.WindowState == WindowState.Minimized) window.WindowState = WindowState.Normal;
        window.Activate();
    }
}

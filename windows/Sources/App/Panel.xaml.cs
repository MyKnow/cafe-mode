using System.Windows;
using System.Windows.Forms;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Threading;

namespace CafeMode;

/// 작업 표시줄의 커피잔을 누르면 그 위에 열리는 패널
partial class Panel : Window
{
    private const int Backdrop = 38, Acrylic = 3;

    private readonly App app;
    private (int X, int Y) icon;
    /// 이때까지는 아이콘을 눌러도 열지 않는다.
    private double closedUntil;
    /// 이때까지는 아이콘을 또 눌러도 닫지 않는다. 두 번 눌러 여는 사람도 있다.
    private double openUntil;

    public Panel(App app)
    {
        InitializeComponent();
        this.app = app;
        this.KeepPlace(Place);
        // 아이콘을 눌러 닫을 때는, 누르는 순간 초점을 잃어 먼저 닫히고 손을 떼면 Toggle이 불린다. 그때 다시 열리지 않게 한다.
        Deactivated += (_, _) =>
        {
            if (app.IsOnIcon && Clock.Now < openUntil) return;
            closedUntil = Clock.Now + (app.IsOnIcon ? 2 : 0.3);
            Hide();
        };
        PreviewKeyDown += (_, press) => { if (press.Key == Key.Escape) Hide(); };
        // 열려 있는 동안 이어폰을 끼거나 시간이 지나면 바로 보여 준다.
        var reading = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
        reading.Tick += (_, _) => Refresh();
        IsVisibleChanged += (_, _) => reading.IsEnabled = IsVisible;
    }

    public void Refresh() => DataContext = app.PanelState;

    public void Toggle(int x, int y)
    {
        if (IsVisible && Clock.Now < openUntil) { Activate(); return; }
        // 다른 창에 밀려 초점을 받지 못했으면, 누르는 순간에 닫히지 않고 여기까지 열려 있다.
        if (IsVisible || Clock.Now < closedUntil) { Hide(); closedUntil = 0; return; }
        icon = (x, y);
        Refresh();
        // 자리는 Place가 정한다. 보이기 전에 한 번 옮겨서 그 모니터의 배율에 미리 맞춘다.
        Native.MoveTo(Handle, x, y);
        Native.Round(Handle);
        Native.Decorate(Handle, Backdrop, Acrylic);
        Show();
        Activate();
        openUntil = Clock.Now + SystemInformation.DoubleClickTime / 1000.0;
    }

    private nint Handle => new WindowInteropHelper(this).Handle;

    /// 아이콘 가까이, 작업 표시줄을 가리지 않는 곳에 둔다.
    private (int, int) Place(int width, int height)
    {
        var room = Screen.FromPoint(new(icon.X, icon.Y)).WorkingArea;
        var gap = 12 * (int)Native.GetDpiForWindow(Handle) / 96;
        return (Fit(icon.X - width / 2, room.Left, room.Right - width), Fit(icon.Y - height, room.Top, room.Bottom - height));

        int Fit(int wish, int low, int high) => Math.Max(low + gap, Math.Min(wish, high - gap));
    }

    private void Do(Action work, bool closes = true)
    {
        if (closes) Hide();
        work();
        Refresh();
    }

    private void StartAway(object sender, RoutedEventArgs press) => Do(app.StartAway);
    private void Enroll(object sender, RoutedEventArgs press) => Do(app.Enroll);
    private void ShowReceipt(object sender, RoutedEventArgs press) => Do(app.Tab.ShowReceipt);
    private void ShowSettings(object sender, RoutedEventArgs press) => Do(app.ShowSettings);
    private void BuyCoffee(object sender, RoutedEventArgs press) => Do(() => Links.Open(Links.Coffee));
    private void GuardSpeaker(object sender, RoutedEventArgs press) => Do(() => app.Speaker.IsOn = Guards.IsChecked == true, closes: false);
    private void Listen(object sender, RoutedEventArgs press) => Do(app.Speaker.Release, closes: false);
    private void Order(object sender, RoutedEventArgs press) => Do(app.Tab.Order, closes: false);
}

using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media.Animation;
using Rectangle = System.Drawing.Rectangle;

namespace CafeMode;

/// 자리 비움 화면 위에 얹은, 거의 보이지 않는 창. 여는 단추를 보여 주고 나머지 입력은 모두 삼킨다.
partial class Glass : Window
{
    private const int SystemCommand = 0x112, ScreenSaver = 0xF140, CloseWindow = 0xF060;

    public event Action? Touched, UnlockAsked;

    private Point? last;
    private double travelled, movedAt;

    public nint Handle => new WindowInteropHelper(this).EnsureHandle();

    /// note를 주면 여는 단추 대신 그 글만 보여 준다.
    public Glass(string? note)
    {
        InitializeComponent();
        if (note != null) Unlock.Visibility = Visibility.Collapsed;
        ShowWays(note);
        PreviewMouseDown += (_, _) => Pressed();
        PreviewStylusDown += (_, _) => Pressed();
        PreviewMouseWheel += (_, _) => Touched?.Invoke();
        MouseMove += (_, move) => Moved(move.GetPosition(this));
    }

    /// 화소로 잰 자리에 놓는다. 배율이 다른 모니터로 넘어가면 WPF가 크기를 바꾸므로, 띄운 뒤 한 번 더 맞춘다.
    public void Show(Rectangle place)
    {
        Native.AddLook(Handle, Native.ToolWindow);
        HwndSource.FromHwnd(Handle)!.AddHook(StayOn);
        Fit();
        Show();
        Fit();

        void Fit() => Native.Put(Handle, place, isAboveAll: true);
    }

    /// 카메라가 켜지고 등록한 얼굴이 있을 때, 얼굴로도 열 수 있다고 알려 준다.
    public void OfferFace(string? note) => ShowWays(note ?? "얼굴을 비추면 열려요");

    /// 누가 만지면 여는 방법을 또렷하게 보여 준다.
    public void EmphasizeUnlock() => Bar.BeginAnimation(OpacityProperty, new DoubleAnimation(1, TimeSpan.FromSeconds(0.25)));

    private void ShowWays(string? text)
    {
        Ways.Text = text;
        Ways.Visibility = text == null ? Visibility.Collapsed : Visibility.Visible;
    }

    private void AskUnlock(object sender, RoutedEventArgs press) => UnlockAsked?.Invoke();

    private void Pressed()
    {
        if (!Unlock.IsMouseOver && !Unlock.IsStylusOver) Touched?.Invoke();
    }

    /// 테이블이 흔들려 커서가 조금 움직인 정도는 넘어간다.
    private void Moved(Point here)
    {
        var step = last == null ? 0 : (here - last.Value).Length;
        last = here;
        if (step == 0) return;
        Cursor = Cursors.Arrow;
        var now = Clock.Now;
        travelled = now - movedAt > 1 ? step : travelled + step;
        movedAt = now;
        if (travelled > 60) Touched?.Invoke();
    }

    /// 화면 보호기가 이 화면을 가리지 않게 하고, 체험하다가 Alt+F4를 눌러도 이 창만 닫히지 않게 한다.
    private static nint StayOn(nint window, int message, nint what, nint more, ref bool handled)
    {
        handled = message == SystemCommand && (int)(what & 0xFFF0) is ScreenSaver or CloseWindow;
        return 0;
    }
}

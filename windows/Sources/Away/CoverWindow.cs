using System.Windows.Forms;
using System.Windows.Interop;
using Rectangle = System.Drawing.Rectangle;

namespace CafeMode;

/// 모니터 한 대를 통째로 덮는 창. 자리 비움 화면만 보여 주고, 입력은 그 위에 얹은 유리창(Glass)이 받는다.
/// 웹 화면이 든 창은 WPF로는 서서히 투명하게 만들 수 없어서 이 창만 WinForms로 만든다.
sealed class CoverWindow : Form
{
    private const int NoClose = 0x200;

    public ScreenView View { get; }
    public Glass Glass { get; }

    public CoverWindow(Rectangle place, string? note)
    {
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        Bounds = place;
        BackColor = System.Drawing.ColorTranslator.FromHtml(ScreenView.Night);
        ShowInTaskbar = false;
        TopMost = true;
        Enabled = false;
        Show();
        // 배율이 다른 모니터로 넘어가면서 크기가 바뀌었을 수 있다.
        Bounds = place;
        View = new ScreenView(Handle) { Size = place.Size };
        Glass = new Glass(note);
        new WindowInteropHelper(Glass).Owner = Handle;
        Glass.Show(place);
    }

    protected override bool ShowWithoutActivation => true;

    /// 이 모양의 창은 앱 전환 화면에 나오지 않고, 가상 데스크톱을 바꿔도 따라오고, Alt+F4로 닫히지 않는다.
    protected override CreateParams CreateParams
    {
        get
        {
            var made = base.CreateParams;
            made.ExStyle |= Native.ToolWindow;
            made.ClassStyle |= NoClose;
            return made;
        }
    }

    /// 모니터의 배율이 바뀌어도 화면을 꽉 채운 채로 둔다.
    protected override void OnDpiChanged(DpiChangedEventArgs change) => change.Cancel = true;

    /// 메신저의 알림 창처럼 맨 위에 뜨는 다른 창이 나중에 나와도 그 위로 올라간다.
    public void Raise()
    {
        Native.Raise(Handle);
        Native.Raise(Glass.Handle);
    }

    /// 한가운데를 짚었을 때 이 앱의 창이 나오는지. 작업 보기는 어떤 창보다도 위에 뜨므로, 떠 있는 동안에는 false이다.
    public bool IsOnTop => Native.IsOurs(Native.WindowFromPoint(new() { X = Left + Width / 2, Y = Top + Height / 2 }));

    /// 서서히 사라진다. 다 걷히기 전에도 밑에 있는 앱을 바로 누를 수 있다.
    public async Task FadeOut(TimeSpan time)
    {
        Glass.Close();
        for (var clock = System.Diagnostics.Stopwatch.StartNew(); clock.Elapsed < time; await Task.Delay(10))
        {
            Opacity = Math.Pow(1 - clock.Elapsed / time, 2);
            // 투명해지기 시작할 때 창의 모양이 CreateParams대로 되돌아가므로, 그다음에 더한다.
            Native.AddLook(Handle, Native.ClickThrough);
        }
        // WebView2는 닫다가 멈추기도 한다. 그때 보이지 않는 창이 마우스를 막고 있지 않게 먼저 숨긴다.
        Hide();
        Close();
    }

    protected override void OnFormClosed(FormClosedEventArgs closed)
    {
        View.Dispose();
        Glass.Close();
        base.OnFormClosed(closed);
    }
}

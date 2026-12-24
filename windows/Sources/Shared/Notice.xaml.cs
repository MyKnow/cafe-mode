using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Threading;

namespace CafeMode;

/// 화면 오른쪽 아래에 뜨는, 누를 수 있는 알림
partial class Notice : Floating
{
    protected override bool IsCentered => false;

    private readonly Action act;
    private double left;

    public Notice(string title, string detail, string symbol, string button, double seconds, Action act)
    {
        InitializeComponent();
        (Head.Text, Detail.Text, Symbol.Content, Press.Content) = (title, detail, symbol, button);
        (left, this.act) = (seconds, act);
        var timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(0.5) };
        timer.Tick += (_, _) => Pass();
        timer.Start();
        Closed += (_, _) => timer.Stop();
        ContentRendered += (_, _) => UIElementAutomationPeer.CreatePeerForElement(Head).RaiseAutomationEvent(AutomationEvents.LiveRegionChanged);
        Show();
    }

    /// 읽거나 누르려고 마우스를 올려 둔 동안에는 사라지지 않는다.
    private void Pass()
    {
        if (!IsMouseOver) left -= 0.5;
        if (left <= 0) Close();
    }

    private void PressAction(object sender, RoutedEventArgs press)
    {
        Close();
        act();
    }

    private void PressClose(object sender, RoutedEventArgs press) => Close();
}

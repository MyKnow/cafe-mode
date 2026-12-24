using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace CafeMode;

partial class SettingsWindow : Window
{
    private readonly App app;

    public SettingsWindow(App app)
    {
        InitializeComponent();
        this.app = app;
        Message.Text = Saved.Now.Message;
        About.Tag = $"버전 {typeof(App).Assembly.GetName().Version!.ToString(3)}, 만든 사람 {Links.Author}";
        Picker.Changed += app.ShowBuddy;
        // 다른 창이나 윈도우 설정에서 바꾸고 돌아왔을 수 있다.
        Activated += (_, _) => Refresh();
        this.StayOnScreen();
        Refresh();
    }

    public void Refresh() => DataContext = app.SettingsState;

    /// 그냥 두면 얼굴 목록 위에서는 창이 구르지 않고, 방금 쓴 고르는 칸 위에서는 고른 값이 바뀐다.
    private void Roll(object sender, MouseWheelEventArgs wheel)
    {
        // 고르는 목록을 펼쳐 놓았으면 그 목록이 구른다.
        if (Mouse.Captured != null) return;
        Page.ScrollToVerticalOffset(Page.VerticalOffset - wheel.Delta);
        wheel.Handled = true;
    }

    private void ChangeMessage(object sender, TextChangedEventArgs change) => app?.ChangeMessage(Message.Text);
    private void Enroll(object sender, RoutedEventArgs press) => app.Enroll();
    private void ShowPreview(object sender, RoutedEventArgs press) => app.ShowPreview();
    private void ShowGuide(object sender, RoutedEventArgs press) => app.ShowGuide();
    private void ShowHome(object sender, RoutedEventArgs press) => Links.Open(Links.Home);
    private void BuyCoffee(object sender, RoutedEventArgs press) => Links.Open(Links.Coffee);
    private void Quit(object sender, RoutedEventArgs press) => app.Shutdown();

    private void EraseFace(object sender, RoutedEventArgs press)
    {
        const string text = "지우면 자리 비움 화면은 잠금 화면에서만 열려요. 얼굴은 언제든 다시 등록할 수 있어요.";
        if (MessageBox.Show(this, text, "등록한 얼굴을 지울까요?", MessageBoxButton.OKCancel, MessageBoxImage.None, MessageBoxResult.Cancel) == MessageBoxResult.OK)
            app.EraseFace();
    }

    private void GuardSpeaker(object sender, RoutedEventArgs press)
    {
        app.Speaker.IsOn = Guards.IsChecked == true;
        Refresh();
    }

    private void ChangeReminder(object sender, SelectionChangedEventArgs change)
    {
        if (Reminders.SelectedValue is double seconds) Saved.Change(it => it with { RemindAfter = seconds });
    }

    private void ChangeAutostart(object sender, RoutedEventArgs press)
    {
        app.ChangeAutostart(Starts.IsChecked == true);
        Refresh();
    }
}

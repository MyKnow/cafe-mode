using System.Windows;

namespace CafeMode;

/// 자리 비움 화면을 미리 보는 창. 아이콘이 숨겨져 있을 때 앱을 한 번 더 켜면 열린다.
partial class PreviewWindow : Window
{
    private readonly App app;
    internal ScreenView? Screen => Host.View;

    public PreviewWindow(App app)
    {
        InitializeComponent();
        this.app = app;
        this.StayOnScreen();
        Refresh();
    }

    /// 얼굴을 등록하거나 지우면 단추의 말이 바뀐다.
    public void Refresh() => Face.Content = OwnerFile.Exists ? "얼굴 다시 등록…" : "얼굴 등록…";

    private void ShowSettings(object sender, RoutedEventArgs press) => app.ShowSettings();
    private void Enroll(object sender, RoutedEventArgs press) => app.Enroll();
    private void StartTrial(object sender, RoutedEventArgs press) => app.StartTrial();
    private void StartAway(object sender, RoutedEventArgs press) => app.StartAway();
}

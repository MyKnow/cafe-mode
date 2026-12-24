using System.Windows;

namespace CafeMode;

/// 처음 켰을 때 보여 주는 안내. 무엇을 하는 앱인지, 얼굴로 여는 법, 아이콘이 어디 있는지를 차례로 알려 준다.
partial class Guide : Window
{
    private enum Step { Eyes, Face, Icon }

    private readonly App app;
    private Step step;

    public Guide(App app)
    {
        InitializeComponent();
        this.app = app;
        Loaded += (_, _) => { Host.View?.Tell("setHint", false); Go(Step.Eyes); };
    }

    public void Refresh() => Go(step);

    private void Go(Step next)
    {
        step = next;
        (Head.Text, Detail.Text) = step switch
        {
            Step.Eyes => ("자리를 비우면, 얘가 지켜봐요", "화면을 가리고, 지나가는 사람을 눈으로 따라가요.\n위에서 마우스를 움직이거나 클릭해 보세요. 얼굴은 설정에서 바꿀 수 있어요."),
            Step.Face => ("돌아오면 얼굴로 열려요", "사진이나 영상은 저장하지 않아요. 얼굴은 숫자로 바꿔 이 노트북에만 둬요.\n주인 사진이나 닮은 가족에게도 열릴 수 있으니, 중요한 자료가 있으면 노트북을 잠그세요."),
            _ => ("커피잔은 작업 표시줄에 있어요", "이어폰이 끊기거나 음료 시킨 지 오래되면 알려 드려요.\n자리를 비울 때마다 커피잔에서 자리 비우기를 누르세요. 음료 타이머도 거기 있어요."),
        };
        var hasFace = OwnerFile.Exists;
        Host.Visibility = Visible(step != Step.Icon);
        Taskbar.Visibility = Visible(step == Step.Icon);
        Face.Visibility = Visible(step == Step.Face && !hasFace);
        HasFace.Visibility = Visible(step == Step.Face && hasFace);
        Starts.Visibility = Try.Visibility = Visible(step == Step.Icon);
        Starts.IsChecked = Autostart.IsOn;
        Back.Visibility = Visible(step != Step.Eyes);
        Next.Content = step switch { Step.Icon => "커피잔 열어 보기", Step.Face when !hasFace => "나중에 하기", _ => "다음" };
        for (var at = 0; at < Dots.Children.Count; at++) Dots.Children[at].Opacity = at == (int)step ? 0.9 : 0.25;
        // 얼굴 이야기를 할 때는 화면 속 얼굴도 주인을 반긴다.
        Host.View?.Tell(step == Step.Face ? "welcome" : "reset");

        static Visibility Visible(bool shows) => shows ? Visibility.Visible : Visibility.Collapsed;
    }

    private void GoBack(object sender, RoutedEventArgs press) => Go(step - 1);
    private void Enroll(object sender, RoutedEventArgs press) => app.Enroll();
    private void StartTrial(object sender, RoutedEventArgs press) => app.StartTrial();

    private void GoNext(object sender, RoutedEventArgs press)
    {
        if (step != Step.Icon) { Go(step + 1); return; }
        Close();
        app.ShowPanel();
    }

    private void ChangeAutostart(object sender, RoutedEventArgs press)
    {
        app.ChangeAutostart(Starts.IsChecked == true);
        Starts.IsChecked = Autostart.IsOn;
    }
}

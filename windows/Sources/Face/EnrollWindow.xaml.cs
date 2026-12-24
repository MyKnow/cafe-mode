using System.Windows;

namespace CafeMode;

/// 얼굴 등록 창. 주인인지 확인한 다음, 커피잔에 비친 얼굴을 보면서 정면과 네 방향을 한 번씩 보여 주면 끝난다.
partial class EnrollWindow : Window
{
    public event Action? Enrolled, TryAsked;

    private readonly PeopleWatcher watcher = new() { ReadsFaces = true };
    private readonly Enrollment progress = new();
    private OwnerFace? owner;
    /// 오른쪽 단추를 누르면 할 일
    private Action next;

    public EnrollWindow()
    {
        InitializeComponent();
        next = Save;
        watcher.Looked += Saw;
        watcher.Taken += Cup.Show;
        Loaded += async (_, _) => await Confirm();
        Closed += (_, _) => { LockScreen.Unlocked -= Begin; LockScreen.Locked -= Close; watcher.Stop(); };
    }

    // ── 주인인지 확인하기 ──

    private async Task Confirm()
    {
        var isOwner = await OwnerCheck.Ask(this);
        if (isOwner == true) Begin();
        else if (isOwner == false) Close();
        else AskToLock();
    }

    /// Windows Hello를 쓰지 않는 노트북에서는 잠금 화면을 거쳐 온 사람을 주인으로 본다.
    private void AskToLock()
    {
        (Head.Text, Detail.Text) = ("주인인지 먼저 확인할게요", "노트북을 잠갔다가 열고 돌아오면 바로 등록할 수 있어요.");
        Offer("잠그기", () =>
        {
            LockScreen.Unlocked -= Begin;
            LockScreen.Unlocked += Begin;
            LockScreen.Show();
        });
    }

    // ── 얼굴 담기 ──

    public async void Begin()
    {
        LockScreen.Unlocked -= Begin;
        if (!IsVisible) return;   // 주인인지 확인하는 사이에 창이 닫혔다.
        // 잠그면 그만둔다. 잠근 동안 카메라를 켜 두지 않고, 그사이 앞에 앉은 사람을 등록하지도 않는다.
        LockScreen.Locked += Close;
        (Head.Text, Detail.Text) = ("카메라를 켜고 있어요", "사진은 저장하지 않아요. 얼굴 특징만 숫자로 바꿔 이 노트북에 둬요.");
        Offer("이대로 마치기", Save, isReady: false);
        var state = await watcher.Start();
        if (state == CameraState.On) return;
        Head.Text = "카메라를 켜지 못했어요";
        if (state == CameraState.Missing) Detail.Text = "쓸 수 있는 카메라가 없어요.";
        if (state != CameraState.Denied) return;
        Detail.Text = "윈도우 설정의 개인 정보 및 보안 > 카메라에서 데스크톱 앱이 카메라를 쓸 수 있게 켜 주세요.";
        Offer("윈도우 설정 열기", () => { Links.Open(Links.CameraSettings); Close(); });
    }

    private void Saw(Look look)
    {
        // 등록하는 사람이 가장 가까이 있다. 멀리 있는 얼굴은 비교하지 않으므로 여기 오지 않는다.
        var face = look.Faces.FirstOrDefault();
        if (owner != null) { ShowScore(face == null ? null : owner.Likeness(face)); return; }
        var step = progress.Add(face);
        Cup.Fill(progress.Sides);
        Next.IsEnabled = progress.HasFront;
        if (step == EnrollStep.Done) { Save(); return; }
        Head.Text = step switch
        {
            EnrollStep.FindFace when look.People.Count == 0 => "커피잔에 얼굴을 비춰 주세요",
            EnrollStep.LookStraight => "화면을 똑바로 봐 주세요",
            EnrollStep.TurnHead => "고개를 천천히 돌려 접시 테두리를 채워 주세요",
            EnrollStep.SomeoneElse => "다른 얼굴이 보여요. 한 사람만 비춰 주세요",
            _ => "조금 더 가까이 와 주세요",
        };
    }

    private void Save()
    {
        var made = new OwnerFace(progress.Prints);
        try { OwnerFile.Save(made); }
        catch (Exception problem) when (problem is IOException or UnauthorizedAccessException)
        {
            // 볼 때마다 다시 저장하려 들지 않게 카메라를 끈다. 단추를 누르면 한 번 더 해 본다.
            watcher.Stop();
            (Head.Text, Detail.Text) = ("저장하지 못했어요", problem.Message);
            return;
        }
        owner = made;
        Cup.Fill(Enum.GetValues<Side>());
        Head.Text = "등록했어요. 이제 얼굴로 열려요";
        Leave.Content = "닫기";
        Offer("30초만 체험하기", () => { Close(); TryAsked?.Invoke(); });
        Enrolled?.Invoke();
    }

    /// 안경을 벗거나 마스크를 써 보면서 열릴 만한지 바로 확인할 수 있다.
    private void ShowScore(float? likeness)
    {
        var limit = (int)MathF.Round(OwnerFace.Same * 100);
        Detail.Text = likeness is { } found
            ? $"지금 얼굴은 {Math.Max(0, (int)(found * 100))}점이에요. {limit}점부터 열리고 높을수록 빨라요."
            : $"얼굴을 비추면 몇 점인지 보여요. {limit}점부터 열려요.";
    }

    // ── 단추 ──

    private void Offer(string title, Action work, bool isReady = true) => (Next.Content, Next.IsEnabled, next) = (title, isReady, work);
    private void GoNext(object sender, RoutedEventArgs press) => next();
    private void Close(object sender, RoutedEventArgs press) => Close();
}

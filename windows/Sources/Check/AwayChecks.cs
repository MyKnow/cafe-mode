using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Process = System.Diagnostics.Process;

namespace CafeMode;

/// 자리 비움 화면을 덮고 걷는 순서를 본다.
static partial class SelfCheck
{
    /// 체험은 esc로 걷히고 만져도 잠그지 않아야 한다. 가상 데스크톱을 바꿔도 화면은 가려져 있어야 한다.
    private static async Task Trial(App app)
    {
        app.ShowPreview();
        await Pause(1);
        var usedWindow = Native.GetForegroundWindow();
        app.StartTrial();
        await PageIsUp(app.Away.Cover?.Windows[0].View);
        // 덮고 3초 동안 만진 것은 세지 않는다.
        await Pause(3);
        await CheckPicture(app, "trial");
        Press(Keys.A);
        await Pause(0.5);
        Check("a touch never starts the countdown", await Ask(app, "[cafe.state.mode, cafe.state.lockAt]") == """["touched",null]""", await Ask(app, "[cafe.state.mode, cafe.state.lockAt]"));
        var cover = app.Away.Cover!.Windows[0];
        foreach (var window in new[] { cover.Glass.Handle, cover.Handle })
        {
            Check("the glass gets the keys", Native.GetForegroundWindow() == cover.Glass.Handle, Front);
            Native.SetForegroundWindow(window);
            Press(Keys.LMenu, Keys.F4);
            await Pause(0.5);
            Check("Alt+F4 does not close it", app.Away.Cover != null && IsOnTop && !IsLocked);
        }
        Press(Keys.LWin, Keys.LControlKey, Keys.D);
        await Pause(2);
        Check("a new virtual desktop is covered too", IsOnTop);
        Shoot("trial-new-desktop");
        Press(Keys.LWin, Keys.LControlKey, Keys.F4);
        await Pause(1);
        Press(Keys.Escape);
        if (!await CheckSoon("esc lifts it", 2, () => !app.Away.IsOn)) app.Away.Finish();
        await Pause(1);
        Check("no window is left", Application.OpenForms.Count == 0 && !app.Windows.OfType<Glass>().Any());
        Check("the window used before gets the focus back", Native.GetForegroundWindow() == usedWindow);
    }

    /// 진짜 자리 비움. 다른 창이 앞에 나와도 도로 가져오고, 누른 키를 삼키는지 본다.
    private static async Task Full(App app)
    {
        var (used, usedWindow) = await OpenOther();
        app.StartAway();
        await CheckSoon("it takes the focus", 3, () => IsInFront);
        Press(Keys.A);
        await PageIsUp(app.Away.Cover?.Windows[0].View);
        Check("a hand that leaves is not a touch", await Ask(app, "cafe.state.mode") == "\"away\"");
        await Pause(2);
        await CheckPicture(app, "full");
        Check("the screen stays on", PowerRequests.Contains("CafeMode.exe"), PowerRequests.ReplaceLineEndings(" "));

        var (other, _) = await OpenOther();
        if (!await CheckSoon("another window does not stay in front", 2, () => IsInFront)) Note(Front);
        await Pause(1);
        Check("it is still in front and not locked", IsInFront && IsOnTop && !LockScreen.IsShowing);
        Shoot("full-after-another");
        await CheckPopup();

        Down(Keys.B);
        await Pause(0.1);
        Check("keys are swallowed", !IsDown(Keys.B));
        Up(Keys.B);
        await Pause(0.4);
        Check("a later key starts the countdown", await Ask(app, "cafe.state.mode") == "\"touched\"", await Ask(app, "document.getElementById('status').textContent"));
        Shoot("full-touched");
        Press(Keys.LWin);
        await Pause(1);
        Check("the Start menu stays closed", IsInFront);
        Down(Keys.LMenu);
        Press(Keys.Tab);
        await Pause(0.3);
        Check("Alt+Tab does nothing", IsInFront && !IsDown(Keys.LMenu));
        Up(Keys.LMenu);

        app.Away.Finish();
        if (!await CheckSoon("the app used before gets the focus back", 1, () => Native.GetForegroundWindow() == usedWindow)) Note(Front);
        await CheckSoon("it lifts", 2, () => !app.Away.IsOn);
        Down(Keys.C);
        await Pause(0.1);
        Check("keys work again", IsDown(Keys.C));
        Up(Keys.C);
        Check("the screen may turn off again", !PowerRequests.Contains("CafeMode.exe"));
        used.Kill();
        other.Kill();

        // 0.15초 만에 걷히는 것을 일부러 천천히 걷으면서 본다.
        var cover = new Cover();
        cover.LetGo();
        await CheckSoon("a new cover is on top", 3, () => IsOnTop);
        var fading = cover.Windows[0].FadeOut(TimeSpan.FromSeconds(1));
        await Pause(0.5);
        Check("a click goes through while it fades", cover.Windows[0].Visible && !Native.IsOurs(Native.WindowFromPoint(new() { X = 100, Y = 100 })));
        await fading;
    }

    /// 얼굴을 등록하고, 떠나면 덮이고, 돌아오면 열리는지 본다.
    private static async Task Face(App app)
    {
        (await EnrollDrawing(app)).Close();
        var (used, usedWindow) = await OpenOther();
        app.StartAway();
        await Pause(5);
        Check("it waits while the owner is sitting", app.Away.IsArmed && app.Away.Cover == null);
        Shoot("face-waiting");
        StillCamera.Showing = StillCamera.Nobody;
        await CheckSoon("it covers after the owner leaves", 6, () => app.Away.Cover != null);
        await PageIsUp(app.Away.Cover?.Windows[0].View);
        await Pause(0.1);
        Shoot("face-just-covered");
        await Pause(1.5);
        Check("the page says the camera is on", await Ask(app, "document.getElementById('notice').hidden") == "false");
        for (var at = 0.8; at > 0.3; at -= 0.05) { StillCamera.Showing = StillCamera.Passer(at); await Pause(0.12); }
        var seen = await Ask(app, "cafe.state.target && cafe.state.target.x");
        Check("the eyes follow a passer-by", double.TryParse(seen, out var x) && x is > 0.5 and < 0.8, seen);
        Shoot("face-passer-by");
        Check("a passer-by does not open it", app.Away.Cover != null);

        StillCamera.Showing = StillCamera.Owner;
        await CheckSoon("the owner opens it", 3, () => app.Away.Cover == null);
        if (!await CheckSoon("the app used before is ready", 2, () => Native.GetForegroundWindow() == usedWindow)) Note(Front);
        await CheckSoon("everything is gone", 2, () => !app.Away.IsOn);
        await Pause(2);
        StillCamera.Showing = StillCamera.Nobody;
        await CheckSoon("it covers again when the owner leaves without using it", 6, () => app.Away.Cover != null);
        await Pause(1);
        StillCamera.Showing = StillCamera.Owner;
        await CheckSoon("and opens again", 4, () => !app.Away.IsOn);
        await Pause(1);
        for (var time = 0; time < 6; time++) { Press(Keys.F13); await Pause(0.3); }
        await CheckSoon("the camera goes off when the owner uses the laptop", 2, () => !StillCamera.IsOn);
        used.Kill();
    }

    /// 화면을 그리는 프로그램이 죽어도 화면은 가려져 있고, 곧 다시 그려야 한다.
    private static async Task Broken(App app)
    {
        app.StartAway();
        foreach (var part in new[] { CoreWebView2ProcessKind.Renderer, CoreWebView2ProcessKind.Browser })
        {
            var view = app.Away.Cover!.Windows[0].View;
            await PageIsUp(view);
            foreach (var it in view.Web!.Environment.GetProcessInfos().Where(it => it.Kind == part)) Process.GetProcessById(it.ProcessId).Kill();
            await Pause(0.5);
            Check($"still covered without the {part}", IsOnTop);
            Shoot($"broken-{part}");
            await Pause(1);
        }
        await PageIsUp(app.Away.Cover!.Windows[0].View);
        app.Away.Finish();
        await CheckSoon("it lifts", 2, () => !app.Away.IsOn);
    }

    /// WebView2가 없는 컴퓨터에서도 화면은 가려지고, 여는 단추가 보여야 한다. 없는 것처럼 꾸미는 일은 check.ps1이 한다.
    private static async Task Plain(App app)
    {
        app.StartAway();
        await Pause(3.5);
        Check("it covers without WebView2", IsInFront && IsOnTop && app.Away.Cover!.Windows[0].View.Web == null);
        Press(Keys.A);
        await Pause(0.5);
        Shoot("plain");
        app.Away.Finish();
        await CheckSoon("it lifts", 2, () => !app.Away.IsOn);
        app.ShowPreview();
        app.ShowGuide();
        await Pause(1);
        Shoot("plain-windows");
    }

    /// 누가 만지고 15초가 지나면 잠그고, 열고 들어오면 걷히는지 본다.
    private static async Task Lock(App app)
    {
        app.StartAway();
        await Pause(4);
        Press(Keys.A);
        var took = await Until(() => LockScreen.IsShowing, 20);
        Check("it locks 15 seconds after a touch", took is > 14 and < 18, $"{took:0.0}초");
        await CheckUnlock(app);
    }

    /// UI 스레드가 멈춰도 잠그는지 본다.
    private static async Task Stuck(App app)
    {
        app.StartAway();
        await Pause(4);
        var clock = Stopwatch.StartNew();
        double? took = null;
        while (clock.Elapsed.TotalSeconds < 10) { if (took == null && IsLocked) took = clock.Elapsed.TotalSeconds; Thread.Sleep(50); }
        Check("another thread locks it", took is > 3 and < 8, $"{took:0.0}초");
        await Pause(1);
        await CheckUnlock(app);
    }

    /// 덮은 동안 예상하지 못한 오류가 나도 앱이 꺼지지 않고 잠그는지 본다.
    private static async Task Error(App app)
    {
        app.StartAway();
        await Pause(4);
        _ = app.Dispatcher.BeginInvoke(new Action(() => throw new OnPurpose()));
        await CheckSoon("an error locks it", 5, () => LockScreen.IsShowing);
        await CheckUnlock(app);
    }

    /// 창을 모두 늘어놓는 작업 보기가 떠도 잠그는지 본다. 터치패드를 세 손가락으로 쓸어 올리면 키보드를 막아 두었어도 나온다.
    private static async Task Buried(App app)
    {
        var (other, _) = await OpenOther();
        app.StartAway();
        await Pause(4);
        app.Away.Cover!.LetGo();
        await Pause(0.5);
        Press(Keys.LWin, Keys.Tab);
        await CheckSoon("Task View locks it", 4, () => LockScreen.IsShowing);
        other.Kill();
        await CheckUnlock(app);
    }

    private static async Task CheckUnlock(App app)
    {
        Check("Windows says it is locked", IsLocked);
        await Pause(1.5);
        Check("the camera is off and the cover stays", !StillCamera.IsOn && app.Away.Cover != null);
        // 암호를 넣을 수 없으니 닷넷이 받는 신호만 흉내 낸다.
        const int sessionChange = 0x2B1, unlocked = 8;
        foreach (ProcessThread thread in Process.GetCurrentProcess().Threads)
            EnumThreadWindows(thread.Id, (window, _) => { if (KindOf(window).StartsWith(".NET-BroadcastEventWindow")) PostMessageW(window, sessionChange, unlocked, 0); return true; }, 0);
        await CheckSoon("unlocking lifts the cover", 3, () => !app.Away.IsOn);
    }

    // ── 도움 ──

    /// 메신저의 알림처럼, 초점은 가져가지 않으면서 맨 위에 뜨는 다른 프로그램의 창이 덮은 화면 위에 남지 않는지 본다.
    private static async Task CheckPopup()
    {
        const string script = """
            Add-Type -ReferencedAssemblies System.Windows.Forms 'public class Popup : System.Windows.Forms.Form {
                protected override bool ShowWithoutActivation { get { return true; } }
                protected override System.Windows.Forms.CreateParams CreateParams { get { var made = base.CreateParams; made.ExStyle |= 0x08000008; return made; } } }'
            [Windows.Forms.Application]::Run((New-Object Popup -Property @{ Text = 'cafe popup'; FormBorderStyle = 'None'; BackColor = 'Red'; StartPosition = 'Manual'; Location = '40,40' }))
            """;
        var how = Convert.ToBase64String(System.Text.Encoding.Unicode.GetBytes(script));
        using var other = Process.Start(new ProcessStartInfo("powershell", $"-NoProfile -EncodedCommand {how}") { CreateNoWindow = true })!;
        nint popup = 0;
        await CheckSoon("another program shows a pop-up", 40, () => (popup = Native.FindWindowW(null, "cafe popup")) != 0 && IsWindowVisible(popup));
        var seen = await Until(() => IsRed, 0.5);
        await CheckSoon("the pop-up is covered at once", 1, () => !IsRed);
        Note(seen == null ? "알림 창은 한 번도 보이지 않음" : "알림 창이 잠깐 보임");
        await Pause(1);
        Check("and stays covered", !IsRed && IsWindowVisible(popup) && IsInFront);
        other.Kill();
    }

    private static bool IsRed
    {
        get
        {
            using var spot = Take(new(60, 60, 1, 1));
            return spot.GetPixel(0, 0) is { R: > 200, G: < 50, B: < 50 };
        }
    }

    /// 맨 앞에 있는 창이 무엇인지
    private static string Front
    {
        get
        {
            var window = Native.GetForegroundWindow();
            Native.GetWindowThreadProcessId(window, out var id);
            var title = new char[256];
            return window == 0 ? "맨 앞에 아무 창도 없음" : $"맨 앞에 있는 창: {Process.GetProcessById(id).ProcessName} {KindOf(window)} '{new string(title, 0, GetWindowTextW(window, title, title.Length))}'";
        }
    }

    /// 다른 앱을 쓰는 것처럼 작은 창(윈도우 정보)을 띄운다.
    private static async Task<(Process App, nint Window)> OpenOther()
    {
        var other = Process.Start("winver.exe");
        nint window = 0;
        await Until(() => Native.GetWindowThreadProcessId(window = Native.GetForegroundWindow(), out var id) != 0 && id == other.Id, 3);
        Note($"다른 앱이 앞에 있음 {window != 0 && !IsInFront}");
        await Pause(0.5);
        return (other, window);
    }

    /// 화면을 가득 채우고, 얼굴이 그려져 움직이는지
    private static async Task CheckPicture(App app, string name)
    {
        var places = app.Away.Cover?.Windows.SelectMany(it => new[] { Place(it.Handle), Place(it.Glass.Handle) });
        Check("covers every monitor", places?.SequenceEqual(Cover.Monitors.SelectMany(it => new[] { it, it })) == true, string.Join(' ', places ?? []));
        Check("nothing is above it", IsOnTop);
        var place = Screen.PrimaryScreen!.Bounds;
        var eyes = new Rectangle(place.X + place.Width / 4, place.Y + place.Height / 8, place.Width / 2, place.Height / 2);
        using var empty = new Bitmap(eyes.Width, eyes.Height);
        // 막 눈을 감았거나, 화면이 아직 서서히 나타나는 중일 수 있다.
        await CheckSoon("the face is drawn", 3, () => { using var now = Take(eyes); return Difference(now, empty) > 500; });
        using var first = Take(eyes);
        await CheckSoon("the face moves", 5, () => { using var now = Take(eyes); return Difference(first, now) > 20; });
        Shoot(name);
    }

    /// 네 칸에 하나씩 견주어 색이 많이 다른 곳을 센다.
    private static int Difference(Bitmap one, Bitmap two)
    {
        var count = 0;
        for (var y = 0; y < one.Height; y += 4)
            for (var x = 0; x < one.Width; x += 4)
            {
                var (a, b) = (one.GetPixel(x, y), two.GetPixel(x, y));
                if (Math.Abs(a.R - b.R) + Math.Abs(a.G - b.G) + Math.Abs(a.B - b.B) > 120) count++;
            }
        return count;
    }

    private static Task<string> Ask(App app, string script) => app.Away.Cover?.Windows[0].View.Ask(script) ?? Task.FromResult("");

    private static bool IsInFront => Native.IsOurs(Native.GetForegroundWindow());

    /// 모니터마다 다섯 군데를 짚어 보면 맨 위에 모두 이 앱의 창이 있는지
    private static bool IsOnTop => Cover.Monitors.All(place => new[] { (0.5, 0.5), (0.02, 0.02), (0.98, 0.02), (0.02, 0.98), (0.98, 0.98) }
        .All(it => Native.IsOurs(Native.WindowFromPoint(new() { X = place.X + (int)(place.Width * it.Item1), Y = place.Y + (int)(place.Height * it.Item2) }))));

    /// 화면이 꺼지지 않게 해 달라고 부탁한 프로그램들
    private static string PowerRequests
    {
        get
        {
            using var asked = Process.Start(new ProcessStartInfo("powercfg", "/requests") { RedirectStandardOutput = true, CreateNoWindow = true })!;
            return asked.StandardOutput.ReadToEnd();
        }
    }

    /// 윈도우가 잠겨 있는지 바로 묻는다.
    private static bool IsLocked
    {
        get
        {
            const int current = -1, sessionInfo = 25, flags = 16;
            if (!WTSQuerySessionInformationW(0, current, sessionInfo, out var info, out _)) return false;
            var isLocked = Marshal.ReadInt32(info, flags) == 0;
            WTSFreeMemory(info);
            return isLocked;
        }
    }

    private static string KindOf(nint window)
    {
        var name = new char[256];
        return new(name, 0, GetClassNameW(window, name, name.Length));
    }

    private delegate bool Each(nint window, nint extra);
    [DllImport("user32")] private static extern bool IsWindowVisible(nint window);
    [DllImport("user32", CharSet = CharSet.Unicode)] private static extern int GetWindowTextW(nint window, [Out] char[] title, int length);
    [DllImport("user32")] private static extern bool EnumThreadWindows(int thread, Each each, nint extra);
    [DllImport("user32", CharSet = CharSet.Unicode)] private static extern int GetClassNameW(nint window, [Out] char[] name, int length);
    [DllImport("user32")] private static extern bool PostMessageW(nint window, int message, nint what, nint more);
    [DllImport("wtsapi32")] private static extern bool WTSQuerySessionInformationW(nint server, int session, int kind, out nint info, out int size);
    [DllImport("wtsapi32")] private static extern void WTSFreeMemory(nint info);
}

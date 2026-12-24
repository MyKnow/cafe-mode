using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using System.Windows.Controls;
using System.Windows.Media;
using Microsoft.Web.WebView2.Core;
using Clipboard = System.Windows.Clipboard;
using Point = System.Drawing.Point;
using Rectangle = System.Drawing.Rectangle;
using Screen = System.Windows.Forms.Screen;

namespace CafeMode;

/// 이 컴퓨터가 어떤지, 그리고 창의 모양과 단추를 본다.
static partial class SelfCheck
{
    private static async Task Facts(App app)
    {
        Note($"윈도우 {Environment.OSVersion.Version} {RuntimeInformation.ProcessArchitecture}, .NET {Environment.Version}, 화면 {string.Join(' ', Screen.AllScreens.Select(it => it.Bounds))}");
        Note($"WebView2 {CoreWebView2Environment.GetAvailableBrowserVersionString()}, 움직임 {SystemParameters.ClientAreaAnimation}, 충전기 {Power.IsPluggedIn}, 배터리 {Power.BatteryWatts?.ToString() ?? "없음"}, 잠글 수 있음 {LockScreen.IsAllowed}");

        GlyphTypeface? icons = null;
        foreach (var face in new System.Windows.Media.FontFamily("Segoe Fluent Icons").GetTypefaces()) if (face.TryGetGlyphTypeface(out icons)) break;
        Check("the icon font has every icon", icons != null && "\uE890\uEC32\uE74F\uE711\uE713\uEB51\uE70E\uE701\uE767\uE856".All(it => icons.CharacterToGlyphMap.ContainsKey(it)), icons?.FontUri);

        var clock = Stopwatch.StartNew();
        var eyes = Eyes.Load(Path.Combine(AppContext.BaseDirectory, "models"));
        Note($"모델 읽기 {clock.ElapsedMilliseconds}ms, 한 번에 셈하는 수 {System.Numerics.Vector<float>.Count}개, 프로세서 {Environment.ProcessorCount}개");
        for (var time = 0; time < 40; time++) eyes.See(StillCamera.Owner, true);
        foreach (var readsFaces in new[] { false, true })
        {
            clock.Restart();
            for (var time = 0; time < 30; time++) eyes.See(StillCamera.Owner, readsFaces);
            Note($"얼굴 {(readsFaces ? "찾고 읽기" : "찾기")} {clock.Elapsed.TotalMilliseconds / 30:0.0}ms");
        }
        Check("the drawn face is found and read", eyes.See(StillCamera.Owner, true) is { People.Count: 1, Faces.Count: 1 });
        Check("a passer-by is found but not read", eyes.See(StillCamera.Passer(0.25), true) is { People.Count: 1, Faces.Count: 0 });
        Check("nobody is nobody", eyes.See(StillCamera.Nobody, true) is { People.Count: 0, Faces.Count: 0 });

        Autostart.IsOn = true;
        var isOn = Autostart.IsOn;
        Autostart.IsOn = false;
        Check("autostart can be turned on and off", isOn && !Autostart.IsOn);

        var camera = new Camera();
        Note($"진짜 카메라 {await camera.Start()}");
        await camera.Stop();
    }

    /// 앱을 처음 켠 사람처럼 창을 하나씩 열어 찍는다.
    private static async Task Windows(App app)
    {
        T? Find<T>() where T : Window => app.Windows.OfType<T>().FirstOrDefault(it => it.IsVisible);

        await CheckSoon("the guide opens the first time", 3, () => Find<Guide>() != null);
        var guide = Find<Guide>()!;
        await PageIsUp(guide.Host.View);
        Check("the guide fits the screen", Fits(guide), Place(guide));
        for (var step = 1; step <= 3; step++)
        {
            await Pause(1);
            Shoot($"guide-{step}", guide);
            if (step < 3) Push(guide.Next);
        }
        guide.Close();

        app.Tab.Order();
        Saved.Change(it => it with { Visit = it.Visit! with { StartedAt = DateTime.UtcNow.AddHours(-3), Drinks = [DateTime.UtcNow.AddMinutes(-70)], WattHours = 162 } });
        // GitHub에서는 아이콘이 ^ 안에 숨지 않게 미리 맞춰 둔다.
        var icon = app.TrayPlace;
        Check("the icon is on the taskbar", icon != null, icon);
        if (icon is { } place)
        {
            var spot = new Point(place.X + place.Width / 2, place.Y + place.Height / 2);
            Click(spot);
            await CheckSoon("a click opens the panel", 2, () => Find<Panel>() != null);
            await Pause(1);
            Shoot("desktop-panel");
            Click(spot);
            await Pause(1);
            Check("another click closes it", Find<Panel>() == null);
            Click(spot);
            await Pause(0.15);
            Click(spot);
            await Pause(1);
            Check("a double click opens it too", Find<Panel>() is { IsActive: true });
            Click(spot);
            await Pause(1);
            Check("and one more click closes it", Find<Panel>() == null);
            Click(spot, isRight: true);
            await Pause(1);
            Shoot("desktop-menu");
            Press(System.Windows.Forms.Keys.Escape);
            await Pause(0.5);
        }
        // 패널은 2초마다 진짜 상태로 바뀐다. 그전에 찍는다.
        app.ShowPanel();
        await Pause(0.5);
        var panel = Find<Panel>()!;
        Check("the panel stays beside the taskbar", IsAtBottom(panel), Place(panel));
        Shoot("panel", panel);
        panel.DataContext = app.PanelState with { HasFace = true, Speaker = SpeakerState.Dropped };
        await Pause(0.3);
        Check("the panel grows upwards", IsAtBottom(panel), Place(panel));
        Shoot("panel-dropped", panel);
        panel.DataContext = app.PanelState with { HasFace = true, Speaker = SpeakerState.Guarding };
        await Pause(0.3);
        Shoot("panel-guarding", panel);
        await CheckSoon("the panel keeps itself up to date", 3, () => app.PanelState.HasFace == ((PanelState)panel.DataContext).HasFace);
        panel.Hide();

        app.ShowSettings();
        await Pause(1);
        var settings = Find<SettingsWindow>()!;
        settings.DataContext = app.SettingsState with { GuardsSpeaker = true, HasFace = true, IsAutostartBlocked = true };
        await Pause(0.5);
        Shoot("settings-top", settings);
        await Roll(settings.Picker.Faces);
        await CheckSoon("the page rolls over the faces", 1, () => settings.Page.VerticalOffset > 0);
        settings.Page.ScrollToEnd();
        await Pause(0.5);
        Shoot("settings-end", settings);
        settings.Reminders.Focus();
        await Roll(settings.Reminders);
        await Pause(0.3);
        Check("rolling does not change a choice", settings.Reminders.IsFocused && Saved.Now.RemindAfter == new Saved().RemindAfter, Saved.Now.RemindAfter);
        settings.Message.Text = "화장실 다녀올게요";
        Check("typing a message saves it", Saved.Now.Message == "화장실 다녀올게요");
        settings.Picker.Families.SelectedIndex = 1;
        settings.Picker.Faces.SelectedIndex = 2;
        Check("choosing a face saves it", Saved.Now.Buddy.Id == Buddies.All[1].Items[2].Id, Saved.Now.Buddy);
        settings.Page.ScrollToTop();
        await Pause(0.5);
        Shoot("settings-changed", settings);
        settings.Close();

        // 켜져 있는데 또 켜면 미리 보는 창이 열린다.
        Process.Start(Environment.ProcessPath!);
        await CheckSoon("starting it again shows the preview", 15, () => Find<PreviewWindow>() != null);
        if (Find<PreviewWindow>() == null) app.ShowPreview();
        var preview = Find<PreviewWindow>()!;
        await PageIsUp(preview.Screen);
        Check("the preview fits the screen", Fits(preview), Place(preview));
        await Pause(1);
        Shoot("preview", preview);
        app.ChangeMessage("커피 사러 가요");
        await Pause(0.3);
        Check("a new message shows at once", await preview.Screen!.Ask("document.getElementById('message').textContent") == "\"커피 사러 가요\"");
        preview.Close();

        app.Tab.ShowReceipt();
        await Pause(1);
        var receipt = Find<ReceiptWindow>()!;
        Shoot("receipt", receipt);
        Push(receipt.Copy);
        await Pause(0.3);
        Check("the receipt can be pasted", Clipboard.ContainsImage(), receipt.Copy.Content);
        if (Clipboard.GetData("PNG") is MemoryStream copied) File.WriteAllBytes(Path.Combine(folder, "receipt-copied.png"), copied.ToArray());
        receipt.Close();

        var (notice, hint) = (MakeNotice(), MakeHint());
        await Pause(1);
        Check("notices stay at the bottom", IsAtBottom(notice) && IsAtBottom(hint), $"{Place(notice)} {Place(hint)}");
        if (Screen.PrimaryScreen!.WorkingArea.Width > Place(notice).Width + Place(hint).Width + 100) Check("they do not cover each other", !Place(notice).IntersectsWith(Place(hint)));
        Check("and leave the focus alone", !Native.IsOurs(Native.GetForegroundWindow()), Front);
        Shoot("desktop-notices");
        Shoot("notice", notice);
        Shoot("hint", hint);
        notice.Close();
        hint.Close(null);
        var blank = 0;
        for (var time = 0; time < 20; time++)
        {
            Window window = time % 2 == 0 ? MakeNotice() : MakeHint();
            await Pause(0.25);
            if (IsPlain(Place(window))) blank++;
            window.Close();
        }
        Check("they never come up blank", blank == 0, $"20번 가운데 {blank}번");
        var drink = new Notice("음료 시킨 지 2시간 됐어요", "더 있을 거라면 한 잔 더 어때요?", "\uEC32", "주문했어요", 60, () => { });
        await Pause(1);
        Shoot("notice-drink", drink);
        drink.Close();

        // 앱을 켜 둔 채로 배율이 다른 모니터로 바꿔도 창이 화면을 벗어나면 안 된다.
        var scale = ((int)Native.GetDpiForWindow(Native.FindWindowW("Shell_TrayWnd", null)) - 96) / 24;
        Zoom(3);
        await Pause(3);
        app.ShowSettings();
        app.ShowPanel();
        await Pause(1);
        Check("windows still fit after the scale changes", Fits(Find<SettingsWindow>()!) && Fits(panel), $"{Place(Find<SettingsWindow>()!)} {Place(panel)}");
        Shoot("desktop-scaled");
        panel.Hide();
        Find<SettingsWindow>()!.Close();
        Zoom(scale);
        await Pause(1);
    }

    private static async Task Enroll(App app)
    {
        var window = await EnrollDrawing(app, shoots: true);
        Check("the owner's face is kept", OwnerFile.Load() is { Prints.Count: 1 });
        await Pause(1);
        Check("it shows a score", window.Detail.Text.Contains("99점") || window.Detail.Text.Contains("100점"), window.Detail.Text);
        Shoot("enroll-4-done", window);
        window.Close();
        await Pause(0.3);
        Check("the camera is off after closing", !StillCamera.IsOn);
        app.EraseFace();
        Check("the face can be erased", OwnerFile.Load() == null && !OwnerFile.Exists);
    }

    /// 그린 얼굴의 정면만 등록한다.
    private static async Task<EnrollWindow> EnrollDrawing(App app, bool shoots = false)
    {
        StillCamera.Showing = StillCamera.Nobody;
        app.Enroll();
        await Pause(1.5);
        var window = app.Windows.OfType<EnrollWindow>().Single();
        Note($"주인 확인: {window.Head.Text} [{window.Next.Content}]");
        if (shoots) Shoot("enroll-1-owner", window);
        window.Begin();
        await Pause(1);
        Check("it asks for a face", window.Head.Text == "커피잔에 얼굴을 비춰 주세요", window.Head.Text);
        if (shoots) Shoot("enroll-2-nobody", window);
        StillCamera.Showing = StillCamera.Owner;
        await CheckSoon("it takes the front of the face", 8, () => window.Next.IsEnabled);
        if (shoots) Shoot("enroll-3-front", window);
        Push(window.Next);
        return window;
    }

    // ── 도움 ──

    /// 화면이 뜰 때까지 기다린다. 가상 컴퓨터에서는 몇 초 걸리기도 한다.
    private static async Task PageIsUp(ScreenView? view)
    {
        var clock = Stopwatch.StartNew();
        while (view != null && await view.Ask("typeof cafe") != "\"object\"" && clock.Elapsed.TotalSeconds < 20) await Task.Delay(50);
        Check("the page is up", view != null && clock.Elapsed.TotalSeconds < 20, $"{clock.Elapsed.TotalSeconds:0.00}초");
    }

    private static void Push(System.Windows.Controls.Button button) => ((IInvokeProvider)new ButtonAutomationPeer(button).GetPattern(PatternInterface.Invoke)).Invoke();

    /// 작업 표시줄을 가리지 않고 화면 안에 다 들어가는지
    private static bool Fits(Window window) => Screen.PrimaryScreen!.WorkingArea.Contains(Place(window));

    /// 작업 표시줄 바로 위에 있는지
    private static bool IsAtBottom(Window window) => Fits(window) && Place(window).Bottom > Screen.PrimaryScreen!.WorkingArea.Bottom - 40;

    private static Notice MakeNotice() => new("AirPods Pro 연결이 끊겼어요", "소리가 새지 않게 노트북 스피커를 막아 뒀어요. 음량 단추로 켜도 돼요.", "\uE74F", "스피커로 듣기", 60, () => { });
    private static Hint MakeHint() => new("자리를 뜨면 화면을 덮을게요. 노트북을 다시 쓰면 취소돼요.");

    /// 가장자리를 뺀 안쪽이 모두 한 색인지
    private static bool IsPlain(Rectangle place)
    {
        place.Inflate(-12, -12);
        using var picture = Take(place);
        var first = picture.GetPixel(0, 0);
        for (var y = 0; y < picture.Height; y += 3)
            for (var x = 0; x < picture.Width; x += 3)
                if (picture.GetPixel(x, y) != first) return false;
        return true;
    }

    /// 화면 배율을 권장 배율에서 steps단계 키운다. 문서에는 없지만 설정 앱이 쓰는 번호이다. (SPI_SETLOGICALDPIOVERRIDE)
    private static void Zoom(int steps) => SystemParametersInfoW(0x9F, steps, 0, 1);
    [DllImport("user32")] private static extern bool SystemParametersInfoW(int action, int number, nint value, int flags);

    /// 그 위에서 마우스 휠을 한 칸 굴린다.
    private static async Task Roll(FrameworkElement over)
    {
        var spot = over.PointToScreen(new(over.ActualWidth / 2, over.ActualHeight / 2));
        System.Windows.Forms.Cursor.Position = new((int)spot.X, (int)spot.Y);
        // 커서가 온 것을 창이 알아야 휠도 받는다.
        await Pause(0.2);
        Send(0, (16, -120), (20, 0x800));
    }
}

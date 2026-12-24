using System.Runtime.InteropServices;
using System.Text.Json;
using System.Windows.Interop;
using Microsoft.Web.WebView2.Core;
using Rectangle = System.Drawing.Rectangle;
using Size = System.Drawing.Size;

namespace CafeMode;

/// 맥과 윈도우가 같이 쓰는 자리 비움 화면(screen 폴더)을 창 하나에 가득 보여 준다. 그리는 일은 윈도우에 든 WebView2가 한다.
/// WebView2가 없거나 고장 나면 창의 바탕색만 남는다. 그래도 화면은 가려져 있다.
sealed class ScreenView : IDisposable
{
    /// 이 화면은 노트북에 있는 파일만 쓴다. WebView2가 스스로 바깥과 통신하는 일도 되도록 줄인다.
    private const string Quiet =
        "--host-resolver-rules=\"MAP * ~NOTFOUND\" --no-proxy-server --no-pings --disable-sync --disable-domain-reliability " +
        "--disable-background-networking --disable-component-update " +
        "--disable-features=msSmartScreenProtection,msOneAuthWAM,msLazyLoadOneAuthInWebView,msLoadOneAuthInBackground,msForceOneAuthWAM";

    /// 창에 붙이지 않고 미리 켜 두기만 할 때 창 대신 넣는다. (HWND_MESSAGE)
    private const nint Nowhere = -3;

    private static Task<CoreWebView2Environment>? shared;

    private readonly nint window;
    private readonly string page;
    /// 함수마다 마지막으로 부른 것. 아직 불러오는 중이거나 화면이 새로 뜨면 차례로 다시 부른다.
    private readonly OrderedDictionary<string, string> calls = [];
    private CoreWebView2Controller? controller;
    public CoreWebView2? Web => controller?.CoreWebView2;
    private Size size;
    private bool isReady, isClosed;
    private int failures;

    public ScreenView(nint window, bool isPreview = false)
    {
        this.window = window;
        page = new UriBuilder(new Uri(Path.Combine(AppContext.BaseDirectory, "screen", "index.html"))) { Query = isPreview ? "preview=1" : "" }.Uri.AbsoluteUri;
        Tell("setMessage", Saved.Now.Message);
        Tell("setCharacter", Saved.Now.Buddy.Pick(Buddies.All));
        Load();
    }

    /// WebView2는 처음 켤 때 1초 넘게 걸리기도 한다. 화면을 덮기 전에 미리 켜 두면 덮자마자 얼굴이 뜬다. 다 쓰면 Dispose한다.
    public static ScreenView WarmUp() => new(Nowhere);

    /// 창의 안쪽 크기(화소)
    public Size Size
    {
        set
        {
            size = value;
            if (controller != null) controller.Bounds = new Rectangle(default, value);
        }
    }

    /// screen.js의 window.cafe에 있는 함수를 부른다.
    public void Tell(string function, object? value = null)
    {
        var script = $"cafe.{function}({(value == null ? "" : JsonSerializer.Serialize(value))})";
        calls.Remove(function);
        calls.Add(function, script);
        if (isReady) Run(script);
    }

    /// 화면을 그리던 프로그램이 막 죽었으면 부를 수 없다. 다시 뜨면 calls에 적어 둔 것을 부른다.
    private async void Run(string script)
    {
        try { await Ask(script); } catch (Exception) { }
    }

    public async Task<string> Ask(string script) => Web == null ? "" : await Web.ExecuteScriptAsync(script);

    private async void Load()
    {
        // 처음 부를 때는 부탁만 하는 데도 0.5초쯤 걸리기도 한다. 화면부터 다 덮고 나서 부른다.
        await Task.Yield();
        if (isClosed) return;
        try
        {
            // 이름과 달리, true로 해야 WebView2가 고장 기록을 마이크로소프트로 보내지 않는다.
            var options = new CoreWebView2EnvironmentOptions(Quiet) { IsCustomCrashReportingEnabled = true };
            var environment = await (shared ??= CoreWebView2Environment.CreateAsync(null, Path.Combine(Saved.Folder, "WebView2"), options));
            var look = environment.CreateCoreWebView2ControllerOptions();
            // 화면이 뜨기 전에 하얗게 번쩍이지 않게 한다.
            look.DefaultBackgroundColor = System.Drawing.ColorTranslator.FromHtml(Night);
            var made = await environment.CreateCoreWebView2ControllerAsync(window, look);
            if (isClosed) { made.Close(); return; }
            controller = made;
            Show(made);
        }
        // 오래된 WebView2는 모르는 설정에도 예외를 낸다. 화면을 덮은 동안에는 무엇이 잘못되어도 앱이 꺼지면 안 된다.
        catch (Exception) { shared = null; }
    }

    private void Show(CoreWebView2Controller made)
    {
        made.Bounds = new Rectangle(default, size);
        made.AllowExternalDrop = false;
        var web = made.CoreWebView2;
        web.Settings.IsReputationCheckingRequired = false;
        web.Settings.AreDefaultContextMenusEnabled = false;
        web.Settings.AreDevToolsEnabled = false;
        web.Settings.AreBrowserAcceleratorKeysEnabled = false;
        web.Settings.IsZoomControlEnabled = false;
        web.Settings.IsPinchZoomEnabled = false;
        web.Settings.IsSwipeNavigationEnabled = false;
        web.Settings.IsStatusBarEnabled = false;
        web.Settings.IsBuiltInErrorPageEnabled = false;
        web.ProcessFailed += (_, failure) => Recover(failure.ProcessFailedKind);
        web.NavigationCompleted += (_, done) =>
        {
            isReady = done.IsSuccess;
            if (isReady) foreach (var script in calls.Values) Run(script);
        };
        web.Navigate(page);
    }

    /// 화면을 그리던 프로그램이 죽으면 다시 띄운다. 자꾸 죽으면 바탕색만 둔다.
    private async void Recover(CoreWebView2ProcessFailedKind kind)
    {
        var isAllGone = kind == CoreWebView2ProcessFailedKind.BrowserProcessExited;
        if (!isAllGone && kind is not (CoreWebView2ProcessFailedKind.RenderProcessExited or CoreWebView2ProcessFailedKind.RenderProcessUnresponsive)) return;
        isReady = false;
        if (isClosed || ++failures > 3) return;
        // 죽었다고 알려 주는 도중에는 새로 만들 수 없다.
        await Task.Yield();
        if (isClosed) return;
        if (!isAllGone) try { Web?.Reload(); return; } catch (Exception) { }
        (controller, shared) = (null, null);
        Load();
    }

    public void Dispose()
    {
        isClosed = true;
        isReady = false;
        controller?.Close();
        controller = null;
    }

    /// 자리 비움 화면이 뜨기 전에 보이는 바탕
    public const string Night = "#120C09";
    public static System.Windows.Media.Brush NightBrush { get; } = (System.Windows.Media.Brush)new System.Windows.Media.BrushConverter().ConvertFrom(Night)!;
}

/// WPF 창 안에 자리 비움 화면을 넣는 자리
sealed class ScreenHost : HwndHost
{
    private const uint Child = 0x40000000, Visible = 0x10000000, ClipChildren = 0x02000000;

    public ScreenView? View { get; private set; }

    protected override HandleRef BuildWindowCore(HandleRef parent)
    {
        var window = Native.CreateWindowExW(0, "static", null, Child | Visible | ClipChildren, 0, 0, 0, 0, parent.Handle, 0, 0, 0);
        View = new ScreenView(window, isPreview: true);
        return new(this, window);
    }

    protected override void OnWindowPositionChanged(System.Windows.Rect place)
    {
        base.OnWindowPositionChanged(place);
        View?.Size = new((int)place.Width, (int)place.Height);
    }

    protected override void DestroyWindowCore(HandleRef window)
    {
        View?.Dispose();
        View = null;
        Native.DestroyWindow(window.Handle);
    }
}

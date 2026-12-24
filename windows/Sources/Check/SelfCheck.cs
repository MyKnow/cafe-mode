using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using System.Windows.Interop;
using System.Windows.Threading;
using Microsoft.Win32;

namespace CafeMode;

/// 자체 점검. 빌드할 때 -p:Check=true를 붙였을 때만 들어간다. 쓰는 중인 컴퓨터가 아니라 GitHub의 윈도우에서 돌린다.
/// 사용법: CafeMode.exe --selfcheck 이름 결과폴더
/// 결과폴더에 이름.txt와 그림이 남는다. 카메라 대신 그림을 쓰고, 설정과 얼굴은 임시 폴더에 둔다.
static partial class SelfCheck
{
    private static readonly Dictionary<string, Func<App, Task>> kinds = new()
    {
        ["facts"] = Facts, ["windows"] = Windows, ["enroll"] = Enroll,
        // 자리 비움. 진짜로 화면을 덮는다.
        ["trial"] = Trial, ["full"] = Full, ["face"] = Face, ["broken"] = Broken, ["plain"] = Plain,
        // 진짜로 잠근다. 끝나도 잠겨 있다.
        ["lock"] = Lock, ["stuck"] = Stuck, ["error"] = Error, ["buried"] = Buried,
        // 가짜 기계를 깔아 놓고 본다.
        ["camera"] = RealCamera, ["speaker"] = Speaker, ["monitors"] = Monitors, ["toast"] = Toast,
    };

    /// 일부러 낸 오류
    private sealed class OnPurpose : Exception;

    private static string kind = "", folder = "";
    private static int failures;

    /// 점검하라고 켠 것이 아니면 아무 일도 하지 않는다.
    public static void Start(App app, string[] arguments)
    {
        if (arguments is not ["--selfcheck", _, _]) return;
        kind = arguments[1];
        folder = Directory.CreateDirectory(arguments[2]).FullName;
        Saved.Folder = Directory.CreateDirectory(Path.Combine(Path.GetTempPath(), "카페 모드 설정")).FullName;
        foreach (var file in Directory.GetFiles(Saved.Folder)) File.Delete(file);
        // 처음 켰을 때 뜨는 안내는 windows에서만 본다.
        Saved.Change(it => it with { HasOpened = kind != "windows" });
        if (kind == "camera") Camera.TakesFake = true; else PeopleWatcher.MakeCamera = () => new StillCamera();
        app.DispatcherUnhandledException += (_, broken) =>
        {
            if (broken.Exception is not OnPurpose) Check("no surprise", false, broken.Exception);
            broken.Handled = true;
        };
        app.Dispatcher.BeginInvoke(Go, DispatcherPriority.ApplicationIdle);

        async void Go()
        {
            // 잠기고 풀린 때도 함께 적는다.
            var clock = Stopwatch.StartNew();
            SystemEvents.SessionSwitch += (_, change) => Note($"{change.Reason} ({clock.Elapsed.TotalSeconds:0.0}초)");
            try { await kinds[kind](app); }
            catch (Exception problem) { Check("runs to the end", false, problem); }
            app.Shutdown(failures);
        }
    }

    private static void Check(string name, bool isRight, object? detail = null)
    {
        if (!isRight) failures++;
        Note($"{(isRight ? "ok  " : "FAIL")} {name}  {detail}");
    }

    /// 그렇게 될 때까지 기다리고, 되었는지와 걸린 시간을 적는다.
    private static async Task<bool> CheckSoon(string name, double limit, Func<bool> isDone)
    {
        var took = await Until(isDone, limit);
        Check(name, took != null, took == null ? $"{limit}초를 기다려도 안 됨" : $"{took:0.00}초");
        return took != null;
    }

    /// 그렇게 될 때까지 걸린 시간(초). 끝내 안 되면 null이다. 도중에 UI 스레드가 오래 멈추면 그것도 적는다.
    private static async Task<double?> Until(Func<bool> isDone, double limit)
    {
        var clock = Stopwatch.StartNew();
        for (double last = 0; ; last = clock.Elapsed.TotalSeconds, await Task.Delay(15))
        {
            var now = clock.Elapsed.TotalSeconds;
            if (now - last > 0.7) Note($"UI 스레드가 {now - last:0.0}초 멈춤");
            if (isDone()) return now;
            if (now > limit) return null;
        }
    }

    /// 도중에 멈춰도 거기까지는 남도록 한 줄씩 적는다.
    private static void Note(string line) => File.AppendAllLines(Path.Combine(folder, kind + ".txt"), [line]);

    private static Task Pause(double seconds) => Task.Delay(TimeSpan.FromSeconds(seconds));

    // ── 그림으로 남기기 ──

    private static void Shoot(string name) => Shoot(name, SystemInformation.VirtualScreen);

    private static void Shoot(string name, System.Windows.Window window)
    {
        var place = Place(window);
        place.Inflate(12, 12);
        Shoot(name, place);
    }

    private static void Shoot(string name, Rectangle place)
    {
        using var picture = Take(place);
        picture.Save(Path.Combine(folder, name + ".png"));
    }

    private static Bitmap Take(Rectangle place)
    {
        var picture = new Bitmap(place.Width, place.Height);
        using var pen = Graphics.FromImage(picture);
        pen.CopyFromScreen(place.Location, default, place.Size);
        return picture;
    }

    private static Rectangle Place(System.Windows.Window window) => Place(new WindowInteropHelper(window).Handle);

    private static Rectangle Place(nint window)
    {
        Native.GetWindowRect(window, out var box);
        return Rectangle.FromLTRB(box.Left, box.Top, box.Right, box.Bottom);
    }

    // ── 키보드와 마우스 ──

    /// 입력 하나를 보낸다. kind가 0이면 마우스, 1이면 키보드이다. parts는 INPUT 구조체의 몇 번째 바이트에 어떤 값을 넣을지이다.
    private static void Send(int kind, params (int At, int Value)[] parts)
    {
        var input = new byte[40];
        BitConverter.GetBytes(kind).CopyTo(input, 0);
        foreach (var (at, value) in parts) BitConverter.GetBytes(value).CopyTo(input, at);
        Native.SendInput(1, input, input.Length);
    }

    private static void Down(Keys key) => Send(1, (8, (int)key));
    private static void Up(Keys key) => Send(1, (8, (int)key), (12, 2));

    /// 여럿이면 앞의 키를 누른 채로 다음 키를 누른다.
    private static void Press(params Keys[] keys)
    {
        foreach (var key in keys) Down(key);
        foreach (var key in keys.Reverse()) Up(key);
    }

    private static void Click(Point spot, bool isRight = false)
    {
        Cursor.Position = spot;
        Send(0, (20, isRight ? 8 : 2));
        Send(0, (20, isRight ? 16 : 4));
    }

    /// 윈도우가 그 키를 눌린 것으로 아는지. 앱이 삼킨 키는 윈도우도 모른다.
    private static bool IsDown(Keys key) => (GetAsyncKeyState((int)key) & 0x8000) != 0;

    [DllImport("user32")] private static extern short GetAsyncKeyState(int key);
}

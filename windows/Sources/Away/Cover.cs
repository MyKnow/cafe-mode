using System.Windows.Forms;
using Rectangle = System.Drawing.Rectangle;

namespace CafeMode;

/// 모든 모니터를 덮고, 그 위에서 일어나는 입력을 대신 받는다.
sealed class Cover : IDisposable
{
    public event Action? Touched, UnlockAsked;
    public IReadOnlyList<CoverWindow> Windows { get; }
    private readonly KeyboardGuard keyboard;
    private readonly double madeAt = Clock.Now;

    public static Rectangle[] Monitors => [.. Screen.AllScreens.Select(it => it.Bounds)];

    /// onEscape를 주면 esc로 걷을 수 있고, 다른 앱으로 빠져나가는 키도 막지 않는다. 체험할 때 쓴다.
    public Cover(string? note = null, Action? onEscape = null)
    {
        Windows = [.. Monitors.Select(place => new CoverWindow(place, note))];
        foreach (var glass in Glasses)
        {
            glass.Touched += () => Touched?.Invoke();
            glass.UnlockAsked += () => UnlockAsked?.Invoke();
        }
        keyboard = new KeyboardGuard(() => Touched?.Invoke(), onEscape);
    }

    private IEnumerable<Glass> Glasses => Windows.Select(it => it.Glass);

    public void Tell(string function, object? value = null) { foreach (var window in Windows) window.View.Tell(function, value); }
    public void OfferFace(string? note) { foreach (var glass in Glasses) glass.OfferFace(note); }
    public void EmphasizeUnlock() { foreach (var glass in Glasses) glass.EmphasizeUnlock(); }

    /// 맨 위, 맨 앞으로 나온다. 다른 창에 밀려 그러지 못하면 false이다.
    public bool StayOnTop()
    {
        foreach (var window in Windows) window.Raise();
        if (!IsInFront)
        {
            // 윈도우는 방금 입력을 보낸 프로그램만 앞으로 나올 수 있게 한다. 그래서 아무 일도 하지 않는 마우스 입력(모두 0인 INPUT)을 하나 보낸다.
            var nothing = new byte[40];
            Native.SendInput(1, nothing, nothing.Length);
            Native.SetForegroundWindow(Windows[0].Glass.Handle);
        }
        return IsInFront && IsOnTop;
    }

    /// 화면을 다 가리고 있는지. 막 띄운 창은 다 그려질 때까지 짚어도 밑에 있는 창이 나오므로, 처음 2초는 그렇다고 친다.
    public bool IsOnTop => Clock.Now < madeAt + 2 || Windows.All(it => it.IsOnTop);

    /// 이 앱의 다른 창이 앞에 있어도 안 된다. 체험 중에 누른 키를 그 창이 받는다.
    private bool IsInFront => Glasses.Any(it => it.Handle == Native.GetForegroundWindow());

    /// 키보드부터 놓아준다. 창은 FadeOut이나 Dispose로 닫는다.
    public void LetGo() => keyboard.Dispose();

    public Task FadeOut() => Task.WhenAll(Windows.Select(it => it.FadeOut(TimeSpan.FromSeconds(0.15))));

    public void Dispose()
    {
        LetGo();
        foreach (var window in Windows) window.Close();
    }
}

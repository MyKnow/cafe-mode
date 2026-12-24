using System.Windows.Threading;

namespace CafeMode;

/// 화면을 덮은 동안 누른 키를 모두 삼켜서, 시작 메뉴나 앱 전환으로 빠져나가지 못하게 한다. 무슨 키인지는 알리지 않고, 뗄 때도 삼키려고 누르고 있는 동안에만 기억한다.
/// Ctrl+Alt+Del과 Windows+L은 윈도우가 막지 못하게 한다.
/// 창이 키를 받을 때까지 기다리지 않는 것은, 화면을 그리는 WebView2가 초점을 가져가기도 하기 때문이다.
sealed class KeyboardGuard : IDisposable
{
    private const int Keyboard = 13;
    private const uint Released = 0x80, Escape = 0x1B;

    private readonly Native.HookProc hook;
    private readonly HashSet<uint> held = [];
    private readonly Dispatcher thread;
    private nint current;

    /// 둘 다 이 객체를 만든 스레드에서 불린다. onEscape를 주면 esc를 누를 때 부르고, 키는 삼키지 않고 지나가게 둔다.
    public KeyboardGuard(Action onPress, Action? onEscape)
    {
        var caller = Dispatcher.CurrentDispatcher;
        hook = (int code, nint message, ref Native.Key key) =>
        {
            if (code < 0) return Native.CallNextHookEx(0, code, message, ref key);
            var isDown = (key.Flags & Released) == 0;
            if (isDown) caller.BeginInvoke(onEscape != null && key.Code == Escape ? onEscape : onPress);
            if (isDown && onEscape == null) { held.Add(key.Code); return 1; }
            // 덮기 전부터 누르고 있던 키는 떼었다고 알려 줘야 눌린 채로 남지 않는다.
            return held.Remove(key.Code) ? 1 : Native.CallNextHookEx(0, code, message, ref key);
        };
        // 화면을 그리느라 답이 늦으면 윈도우가 훅을 말없이 떼어 버린다. 그래서 다른 일이 없는 스레드에 두고, 10초마다 새로 건다.
        var ready = new TaskCompletionSource<Dispatcher>();
        new Thread(() =>
        {
            Renew();
            _ = new DispatcherTimer(TimeSpan.FromSeconds(10), DispatcherPriority.Send, (_, _) => Renew(), Dispatcher.CurrentDispatcher);
            ready.SetResult(Dispatcher.CurrentDispatcher);
            Dispatcher.Run();
            Native.UnhookWindowsHookEx(current);
        }) { IsBackground = true, Priority = ThreadPriority.Highest, Name = "keyboard" }.Start();
        thread = ready.Task.Result;
    }

    private void Renew()
    {
        var old = current;
        current = Native.SetWindowsHookExW(Keyboard, hook, Native.GetModuleHandleW(null), 0);
        if (old != 0) Native.UnhookWindowsHookEx(old);
    }

    public void Dispose() => thread.InvokeShutdown();
}

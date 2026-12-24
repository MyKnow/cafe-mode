namespace CafeMode;

/// 화면을 덮은 동안 UI 스레드가 멈추면 남이 만져도 알아챌 수 없다. 5초 넘게 소식이 없으면 다른 스레드에서 노트북을 잠근다.
/// 그래도 깨어나지 않으면 앱을 끝낸다. 그러지 않으면 주인이 잠금 화면을 열고 들어와도 화면이 덮여 있다.
sealed class Watchdog : IDisposable
{
    private readonly Timer timer;
    private int silence;

    public Watchdog() => timer = new(_ =>
    {
        var seconds = Interlocked.Increment(ref silence);
        if (seconds == 5) LockScreen.Show();
        if (seconds == 20) System.Diagnostics.Process.GetCurrentProcess().Kill();
    }, null, 1000, 1000);

    /// UI 스레드에서 자주 부른다.
    public void Pat() => Interlocked.Exchange(ref silence, 0);

    public void Dispose() => timer.Dispose();
}

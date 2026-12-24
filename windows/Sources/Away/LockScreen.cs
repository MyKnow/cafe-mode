using Microsoft.Win32;

namespace CafeMode;

/// 윈도우의 진짜 잠금 화면
static class LockScreen
{
    public static bool IsShowing { get; private set; }
    public static event Action? Locked, Unlocked;

    /// 회사에서 관리하는 노트북이나 윈도우를 손보는 프로그램은 잠그기를 막아 두기도 한다. 그러면 자리 비움 화면을 열 방법도 없어진다.
    public static bool IsAllowed =>
        !IsOff(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\System") &&
        !IsOff(@"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon");

    private static bool IsOff(string key) => Registry.GetValue(key, "DisableLockWorkstation", 0) is 1;

    /// 앱을 켤 때 UI 스레드에서 한 번 부른다. 그래야 알림도 UI 스레드로 온다.
    public static void Watch() => SystemEvents.SessionSwitch += (_, change) =>
    {
        if (change.Reason == SessionSwitchReason.SessionLock) { IsShowing = true; Locked?.Invoke(); }
        if (change.Reason == SessionSwitchReason.SessionUnlock) { IsShowing = false; Unlocked?.Invoke(); }
    };

    /// 부탁만 하고 바로 돌아온다. 정말 잠겼는지는 Locked로 안다.
    public static void Show() => Native.LockWorkStation();
}

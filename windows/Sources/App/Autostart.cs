using Microsoft.Win32;

namespace CafeMode;

/// 윈도우를 켤 때 자동 실행
static class Autostart
{
    private const string Name = "CafeMode", User = @"HKEY_CURRENT_USER\", Place = @"Software\Microsoft\Windows\CurrentVersion\";

    private static string Command => $"\"{Environment.ProcessPath}\"";
    private static string? Registered => Registry.GetValue(User + Place + "Run", Name, null) as string;

    /// 윈도우 설정이나 작업 관리자에서 꺼 두었는지. 거기서 정한 것은 읽기만 하고 바꾸지 않는다.
    public static bool IsBlocked =>
        Registry.GetValue(User + Place + @"Explorer\StartupApproved\Run", Name, null) is byte[] { Length: > 0 } state && state[0] % 2 == 1;

    public static bool IsOn
    {
        get => Registered != null && !IsBlocked;
        set
        {
            using var run = Registry.CurrentUser.CreateSubKey(Place + "Run");
            if (value) run.SetValue(Name, Command); else run.DeleteValue(Name, throwOnMissingValue: false);
        }
    }

    /// 앱을 다른 폴더로 옮겼으면 적어 둔 자리도 고친다.
    public static void Repair()
    {
        if (Registered is { } old && old != Command) IsOn = true;
    }
}

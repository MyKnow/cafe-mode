using System.Runtime.InteropServices;

namespace CafeMode;

/// 닷넷에 없어서 윈도우에 바로 부탁하는 기능
static class Native
{
    public delegate nint HookProc(int code, nint message, ref Key key);

    public struct Spot { public int X, Y; }
    public struct Box { public int Left, Top, Right, Bottom; }
    public struct Key { public uint Code, Scan, Flags, Time; public nint Extra; }
    public struct LastInput { public int Size; public uint Time; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct TrayIcon
    {
        public int Size;
        public nint Window;
        public uint Id, Flags, Message;
        public nint Icon;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Tip;
        public uint State, StateMask;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string Info;
        public uint Version;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string InfoTitle;
        public uint InfoFlags;
        public Guid Guid;
        public nint BalloonIcon;
    }

    public struct TrayIconId { public int Size; public nint Window; public uint Id; public Guid Guid; }

    [DllImport("user32")] public static extern nint GetForegroundWindow();
    [DllImport("user32")] public static extern bool SetForegroundWindow(nint window);
    [DllImport("user32")] public static extern uint GetWindowThreadProcessId(nint window, out int process);
    [DllImport("user32")] public static extern bool AllowSetForegroundWindow(int process);
    [DllImport("user32")] public static extern uint SendInput(uint count, byte[] input, int size);
    [DllImport("user32")] public static extern bool GetLastInputInfo(ref LastInput input);
    [DllImport("user32")] public static extern bool GetCursorPos(out Spot spot);
    [DllImport("user32")] public static extern bool GetWindowRect(nint window, out Box box);
    [DllImport("user32")] public static extern nint WindowFromPoint(Spot spot);
    [DllImport("user32")] private static extern bool SetWindowPos(nint window, nint after, int x, int y, int width, int height, uint flags);
    [DllImport("user32")] public static extern nint GetWindowLongPtrW(nint window, int index);
    [DllImport("user32")] public static extern nint SetWindowLongPtrW(nint window, int index, nint value);
    [DllImport("user32", CharSet = CharSet.Unicode)] public static extern nint CreateWindowExW(
        uint look, string kind, string? title, uint style, int x, int y, int width, int height, nint parent, nint menu, nint module, nint extra);
    [DllImport("user32")] public static extern bool DestroyWindow(nint window);
    [DllImport("user32")] public static extern nint SetWindowsHookExW(int kind, HookProc hook, nint module, uint thread);
    [DllImport("user32")] public static extern bool UnhookWindowsHookEx(nint hook);
    [DllImport("user32")] public static extern nint CallNextHookEx(nint hook, int code, nint message, ref Key key);
    [DllImport("user32")] public static extern bool LockWorkStation();
    [DllImport("user32", CharSet = CharSet.Unicode)] public static extern int RegisterWindowMessageW(string name);
    [DllImport("user32", CharSet = CharSet.Unicode)] public static extern nint FindWindowW(string? kind, string? title);
    [DllImport("user32")] public static extern uint GetDpiForWindow(nint window);
    [DllImport("user32")] public static extern int GetSystemMetricsForDpi(int index, uint dpi);
    [DllImport("user32")] public static extern nint CreateIconFromResourceEx(byte[] bytes, int size, bool isIcon, uint version, int width, int height, uint flags);
    [DllImport("user32")] public static extern bool DestroyIcon(nint icon);
    [DllImport("shell32")] public static extern bool Shell_NotifyIconW(uint message, ref TrayIcon icon);
    [DllImport("shell32")] public static extern int Shell_NotifyIconGetRect(ref TrayIconId icon, out Box box);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] public static extern nint GetModuleHandleW(string? name);
    [DllImport("kernel32")] public static extern uint SetThreadExecutionState(uint flags);
    [DllImport("dwmapi")] private static extern int DwmSetWindowAttribute(nint window, int attribute, ref int value, int size);

    private const int Look = -20;
    private const nint AboveAll = -1;
    private const uint SameSize = 1, SamePlace = 2, SameDepth = 4, NoActivate = 0x10;

    /// AddLook에 넣는 모양. ToolWindow는 앱 전환 화면에 나오지 않고, NoFocus는 눌러도 초점을 가져가지 않는다.
    public const int ToolWindow = 0x80, ClickThrough = 0x20, NoFocus = 0x08000000;

    /// 창의 확장 모양(WS_EX_…)을 더한다.
    public static void AddLook(nint window, nint look) => SetWindowLongPtrW(window, Look, GetWindowLongPtrW(window, Look) | look);

    public static void MoveTo(nint window, int x, int y) => SetWindowPos(window, 0, x, y, 0, 0, SameSize | SameDepth | NoActivate);

    /// 화소로 잰 자리에 둔다. 초점은 그대로 둔다.
    public static void Put(nint window, System.Drawing.Rectangle place, bool isAboveAll = false) =>
        SetWindowPos(window, AboveAll, place.X, place.Y, place.Width, place.Height, NoActivate | (isAboveAll ? 0 : SameDepth));

    /// 초점은 그대로 두고 모든 창의 맨 위로 올린다.
    public static void Raise(nint window) => SetWindowPos(window, AboveAll, 0, 0, 0, 0, SameSize | SamePlace | NoActivate);

    /// 바탕 화면을 그리는 윈도우의 부품(DWM)에 창의 모양을 부탁한다.
    public static void Decorate(nint window, int attribute, int value) => DwmSetWindowAttribute(window, attribute, ref value, sizeof(int));

    /// 모서리를 둥글게 한다.
    public static void Round(nint window) => Decorate(window, 33, 2);

    public static bool IsOurs(nint window) =>
        window != 0 && GetWindowThreadProcessId(window, out var process) != 0 && process == Environment.ProcessId;
}

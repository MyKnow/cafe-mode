using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using Rectangle = System.Drawing.Rectangle;
using Screen = System.Windows.Forms.Screen;

namespace CafeMode;

/// 창이 있을 자리를 화소로 정한다.
static class Placing
{
    /// 창이 바뀌려 할 때 윈도우가 보여 주는 값(WINDOWPOS). 고쳐 쓰면 고친 대로 바뀐다.
    private record struct Change(nint Window, nint After, int X, int Y, int Width, int Height, uint Flags);

    /// 화면보다 큰 창을 한가운데에 놓으면 제목 막대가 화면 위로 나가서 옮기지도 닫지도 못한다. 화면에 들어오는 만큼으로 줄인다.
    /// WPF가 알려 주는 화면 크기는 앱을 켰을 때의 배율로 셈한 것이라서, 나중에 배율이 다른 모니터로 바꾸면 맞지 않는다.
    public static void StayOnScreen(this Window window) => window.SourceInitialized += (_, _) =>
    {
        var handle = new WindowInteropHelper(window).Handle;
        Native.GetWindowRect(handle, out var now);
        Native.Put(handle, Rectangle.Intersect(Rectangle.FromLTRB(now.Left, now.Top, now.Right, now.Bottom), Screen.FromHandle(handle).WorkingArea));
    };

    /// 내용에 따라 크기가 달라지는 창을 늘 정해 둔 자리에 붙여 둔다. 크기와 자리를 한꺼번에 바꾸므로 창이 튀어 보이지 않는다.
    /// place는 창의 크기를 받아 왼쪽 위 자리를 돌려준다.
    public static void KeepPlace(this Window window, Func<int, int, (int X, int Y)> place)
    {
        const int changing = 0x46;
        const uint sameSize = 1, sameSpot = 2;
        HwndSource.FromHwnd(new WindowInteropHelper(window).EnsureHandle())!.AddHook((nint handle, int message, nint _, nint more, ref bool _) =>
        {
            if (message != changing) return 0;
            var change = Marshal.PtrToStructure<Change>(more);
            Native.GetWindowRect(handle, out var now);
            var (width, height) = (change.Flags & sameSize) == 0 ? (change.Width, change.Height) : (now.Right - now.Left, now.Bottom - now.Top);
            (change.X, change.Y) = place(width, height);
            change.Flags &= ~sameSpot;
            Marshal.StructureToPtr(change, more, false);
            return 0;
        });
    }
}

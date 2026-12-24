using System.Windows;
using System.Windows.Forms;
using System.Windows.Interop;

namespace CafeMode;

/// 화면 아래쪽에 뜨는 판. 쓰던 앱에서 초점을 뺏지 않고, 앱 전환 화면에도 나오지 않는다. 안내(Hint)와 알림(Notice)이 이 창을 쓴다.
public abstract class Floating : Window
{
    protected Floating()
    {
        WindowStyle = WindowStyle.None;
        ResizeMode = ResizeMode.NoResize;
        SizeToContent = SizeToContent.WidthAndHeight;
        ShowInTaskbar = ShowActivated = false;
        Topmost = true;
        SourceInitialized += (_, _) =>
        {
            Native.AddLook(Handle, Native.NoFocus | Native.ToolWindow);
            Native.Round(Handle);
            this.KeepPlace(Place);
        };
    }

    private nint Handle => new WindowInteropHelper(this).Handle;

    /// 가로로 가운데에 둘지. 아니면 오른쪽 끝에 둔다.
    protected abstract bool IsCentered { get; }

    private (int, int) Place(int width, int height)
    {
        var room = Screen.PrimaryScreen!.WorkingArea;
        var dpi = (int)Native.GetDpiForWindow(Handle);
        var gap = 12 * dpi / 96;
        var left = room.Right - gap - width;
        // 좁은 화면에서는 오른쪽 끝에 뜨는 알림(너비 400)을 가리지 않게 왼쪽으로 비킨다.
        if (IsCentered) left = Math.Max(room.Left + gap, Math.Min(room.Left + (room.Width - width) / 2, left - gap - 400 * dpi / 96));
        return (left, room.Bottom - height - gap);
    }
}

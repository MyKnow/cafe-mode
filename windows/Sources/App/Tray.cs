using System.Globalization;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using Rectangle = System.Drawing.Rectangle;

namespace CafeMode;

/// 작업 표시줄 오른쪽 끝의 아이콘. 누르면 onClick에 그 자리(화소)를 알려 준다.
sealed class Tray : IDisposable
{
    private const uint Add = 0, Modify = 1, Delete = 2, UseVersion = 4;
    private const int Called = 0x8001, SettingChange = 0x1A, SmallIcon = 49;
    private const int Pressed = 0x400, PressedByKey = 0x401, RightPressed = 0x7B;
    /// 작업 표시줄이 새로 떴다는 신호. 그러면 아이콘을 다시 달아야 한다.
    private static readonly int taskbarCreated = Native.RegisterWindowMessageW("TaskbarCreated");

    private readonly HwndSource window = new(new HwndSourceParameters("카페 모드 아이콘") { WindowStyle = 0 });
    private readonly string glyph;
    private readonly Action<int, int> onClick;
    private readonly Func<ContextMenu> makeMenu;
    private Color color;
    private nint icon;

    public Tray(string glyph, Action<int, int> onClick, Func<ContextMenu> makeMenu)
    {
        (this.glyph, this.onClick, this.makeMenu) = (glyph, onClick, makeMenu);
        window.AddHook(Hear);
        Put();
    }

    /// 작업 표시줄이 밝으면 검은색, 어두우면 하얀색으로 그린다.
    private static Color Ink =>
        SystemParameters.HighContrast ? SystemColors.WindowTextColor
        : Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "SystemUsesLightTheme", 1) is 1
            ? Colors.Black : Colors.White;

    private void Put()
    {
        var old = icon;
        color = Ink;
        icon = Draw(glyph, color);
        const uint message = 1, picture = 2, tip = 4, showTip = 0x80;
        var data = Data(message | picture | tip | showTip);
        if (!Native.Shell_NotifyIconW(Modify, ref data))
        {
            Native.Shell_NotifyIconW(Add, ref data);
            Native.Shell_NotifyIconW(UseVersion, ref data);
        }
        Native.DestroyIcon(old);
    }

    private Native.TrayIcon Data(uint flags) => new()
    {
        Size = Marshal.SizeOf<Native.TrayIcon>(), Window = window.Handle, Id = 1, Flags = flags, Message = Called, Icon = icon, Tip = "카페 모드", Version = 4,
    };

    private nint Hear(nint window, int message, nint place, nint what, ref bool handled)
    {
        if (message == taskbarCreated || (message == SettingChange && color != Ink)) Put();
        if (message != Called) return 0;
        var happened = (int)what & 0xFFFF;
        if (happened is Pressed or PressedByKey) onClick((short)place, (short)(place >> 16));
        if (happened == RightPressed) ShowMenu();
        return 0;
    }

    /// 아이콘이 있는 자리(화소). 아이콘이 숨겨져 있으면 ^ 단추의 자리이다.
    public Rectangle? Place
    {
        get
        {
            var id = new Native.TrayIconId { Size = Marshal.SizeOf<Native.TrayIconId>(), Window = window.Handle, Id = 1 };
            return Native.Shell_NotifyIconGetRect(ref id, out var box) == 0 ? Rectangle.FromLTRB(box.Left, box.Top, box.Right, box.Bottom) : null;
        }
    }

    private void ShowMenu()
    {
        var menu = makeMenu();
        menu.Placement = PlacementMode.MousePoint;
        menu.IsOpen = true;
        // 앞으로 나와 있어야 다른 곳을 눌렀을 때 닫힌다.
        if (PresentationSource.FromVisual(menu) is HwndSource popup) Native.SetForegroundWindow(popup.Handle);
        menu.Focus();
    }

    /// 윈도우에 든 그림 글꼴의 글자 하나로 아이콘을 만든다.
    private static nint Draw(string glyph, Color color)
    {
        var dpi = Native.GetDpiForWindow(Native.FindWindowW("Shell_TrayWnd", null));
        var size = Native.GetSystemMetricsForDpi(SmallIcon, dpi == 0 ? 96 : dpi);
        var text = new FormattedText(glyph, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface("Segoe Fluent Icons, Segoe MDL2 Assets"), size, new SolidColorBrush(color), 1);
        var picture = new DrawingVisual();
        using (var pen = picture.RenderOpen()) pen.DrawText(text, new((size - text.Width) / 2, (size - text.Height) / 2));
        var bitmap = new RenderTargetBitmap(size, size, 96, 96, PixelFormats.Pbgra32);
        bitmap.Render(picture);
        using var stream = new MemoryStream();
        var encoder = new PngBitmapEncoder { Frames = { BitmapFrame.Create(bitmap) } };
        encoder.Save(stream);
        return Native.CreateIconFromResourceEx(stream.ToArray(), (int)stream.Length, true, 0x30000, size, size, 0);
    }

    public void Dispose()
    {
        var data = Data(0);
        Native.Shell_NotifyIconW(Delete, ref data);
        Native.DestroyIcon(icon);
        window.Dispose();
    }
}

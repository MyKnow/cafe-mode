using System.Runtime.InteropServices;

namespace CafeMode;

/// 마지막 입력과 커서를 윈도우에 물어 UseWatch에 넣는다.
sealed class Use
{
    private readonly UseWatch watch = new(InputAt, Cursor);

    public bool Saw() => watch.Saw(InputAt, Cursor, Clock.Now);

    private static uint InputAt
    {
        get
        {
            var last = new Native.LastInput { Size = Marshal.SizeOf<Native.LastInput>() };
            Native.GetLastInputInfo(ref last);
            return last.Time;
        }
    }

    private static (int, int) Cursor => Native.GetCursorPos(out var spot) ? (spot.X, spot.Y) : default;
}

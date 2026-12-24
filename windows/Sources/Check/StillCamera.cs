using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace CafeMode;

/// 카메라 대신 그림 한 장을 1초에 30번 보여 준다. 얼굴은 맥 앱의 시험에서도 쓰는, 그린 얼굴이다.
sealed class StillCamera : ICamera
{
    private static readonly Picture face = Load();
    public static Picture Nobody { get; } = Make((_, _) => null);
    public static Picture Owner { get; } = Make((x, y) => (x, y));
    /// 멀리서 지나가는 사람. at은 그림의 가로 어디에 있는지(0~1)이다.
    public static Picture Passer(double at) => Make((x, y) => ((int)((x - 1280 * at) * 2.2) + 640, (int)((y - 330) * 2.2) + 360));

    public static Picture Showing { get; set; } = Nobody;
    public static bool IsOn { get; private set; }

    public event Action<Picture>? Taken;
    private System.Threading.Timer? timer;

    public Task<CameraState> Start()
    {
        IsOn = true;
        timer ??= new(_ => Taken?.Invoke(Showing), null, 0, 33);
        return Task.FromResult(CameraState.On);
    }

    public Task Stop()
    {
        IsOn = false;
        timer?.Dispose();
        timer = null;
        return Task.CompletedTask;
    }

    /// from은 새 그림의 한 칸에 얼굴 그림의 어느 칸을 옮길지이다. 없으면 회색 벽이다.
    private static Picture Make(Func<int, int, (int X, int Y)?> from)
    {
        var bytes = new byte[face.Bytes.Length];
        Array.Fill(bytes, (byte)120);
        for (var at = 0; at < bytes.Length; at += 4)
            if (from(at / 4 % face.Width, at / 4 / face.Width) is var (x, y) && x >= 0 && y >= 0 && x < face.Width && y < face.Height)
                Array.Copy(face.Bytes, (y * face.Width + x) * 4, bytes, at, 4);
        return face with { Bytes = bytes };
    }

    private static Picture Load()
    {
        using var file = typeof(StillCamera).Assembly.GetManifestResourceStream("drawn-face.png")!;
        using var bitmap = new Bitmap(file);
        var data = bitmap.LockBits(new(default, bitmap.Size), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var bytes = new byte[bitmap.Width * bitmap.Height * 4];
        Marshal.Copy(data.Scan0, bytes, 0, bytes.Length);
        return new(bytes, bitmap.Width, bitmap.Height);
    }
}

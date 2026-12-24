using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace CafeMode;

/// 위에서 내려다본 커피잔. 커피 자리에 카메라 영상을 거울처럼 비추고, 담은 방향만큼 접시 테두리를 칠한다.
partial class CupMirror : UserControl
{
    private static readonly Brush filled = new SolidColorBrush(Color.FromRgb(0x2F, 0x4F, 0x9E));
    private WriteableBitmap? bitmap;

    public CupMirror() => InitializeComponent();

    /// 카메라 스레드에서 불러도 된다. 그림을 다 옮긴 다음에 돌아온다.
    public void Show(Picture picture) => Dispatcher.Invoke(() =>
    {
        if (bitmap?.PixelWidth != picture.Width || bitmap.PixelHeight != picture.Height)
            Mirror.ImageSource = bitmap = new(picture.Width, picture.Height, 96, 96, PixelFormats.Bgr32, null);
        bitmap.WritePixels(new Int32Rect(0, 0, picture.Width, picture.Height), picture.Bytes, picture.Width * 4, 0);
    });

    public void Fill(IEnumerable<Side> sides)
    {
        foreach (var side in sides)
            (side switch { Side.Left => LeftRim, Side.Right => RightRim, Side.Up => UpRim, _ => DownRim }).Stroke = filled;
    }
}

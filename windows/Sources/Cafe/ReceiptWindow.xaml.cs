using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace CafeMode;

partial class ReceiptWindow : Window
{
    private readonly Action leave;

    public ReceiptWindow(Receipt receipt, Action leave)
    {
        InitializeComponent();
        this.leave = leave;
        DataContext = receipt;
        Maker.Text = $"카페 모드 · {Links.Short}";
        if (receipt.Coffee == null) Coffee.Visibility = Visibility.Collapsed;
    }

    /// 아래쪽을 톱니처럼 뜯은 모양으로 자른다.
    private void Tear(object sender, SizeChangedEventArgs change)
    {
        const int teeth = 29;
        var (width, height) = (Paper.ActualWidth, Paper.ActualHeight);
        var edge = Enumerable.Range(0, teeth * 2 + 1).Select(it => new Point(width - it * width / teeth / 2, height - (it % 2 == 0 ? 7 : 0)));
        Paper.Clip = new PathGeometry([new PathFigure(new(0, 0), [new PolyLineSegment([new(width, 0), .. edge], false)], true)]);
    }

    /// 다른 앱에 붙여 넣을 수 있게, 두 배로 크게 그려 클립보드에 넣는다.
    private void CopyPaper(object sender, RoutedEventArgs press)
    {
        const int scale = 2;
        var area = new Rect(Paper.RenderSize);
        var picture = new DrawingVisual();
        using (var pen = picture.RenderOpen())
        {
            // 투명한 그림을 받지 못하는 앱이 많아서 바탕을 하얗게 칠한다.
            pen.DrawRectangle(Brushes.White, null, area);
            pen.DrawRectangle(new VisualBrush(Paper) { ViewboxUnits = BrushMappingMode.Absolute, Viewbox = area }, null, area);
        }
        var bitmap = new RenderTargetBitmap((int)area.Width * scale, (int)area.Height * scale, 96 * scale, 96 * scale, PixelFormats.Pbgra32);
        bitmap.Render(picture);
        var opaque = new FormatConvertedBitmap(bitmap, PixelFormats.Bgr24, null, 0);
        var data = new DataObject();
        // 오래된 앱은 DIB(머리말 14바이트를 뗀 BMP)를, 요즘 앱은 PNG를 읽는다.
        data.SetData(DataFormats.Dib, new MemoryStream(Pack(new BmpBitmapEncoder(), opaque)[14..]));
        data.SetData("PNG", new MemoryStream(Pack(new PngBitmapEncoder(), opaque)));
        try
        {
            Clipboard.SetDataObject(data, copy: true);
            Copy.Content = "복사했어요";
        }
        // 다른 프로그램이 클립보드를 쓰고 있으면 실패한다. 다시 누르면 된다.
        catch (System.Runtime.InteropServices.ExternalException) { }
    }

    private static byte[] Pack(BitmapEncoder encoder, BitmapSource bitmap)
    {
        using var stream = new MemoryStream();
        encoder.Frames.Add(BitmapFrame.Create(bitmap));
        encoder.Save(stream);
        return stream.ToArray();
    }

    private void BuyCoffee(object sender, RoutedEventArgs press) => Links.Open(Links.Coffee);
    private void Leave(object sender, RoutedEventArgs press) => leave();
}

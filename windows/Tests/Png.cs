using System.Buffers.Binary;
using System.IO.Compression;

namespace CafeMode;

/// 시험에 쓰는 PNG를 카메라 그림처럼 바꾼다. 한 칸이 빨강, 초록, 파랑, 투명도 네 바이트인 PNG만 읽는다.
public static class Png
{
    public static Picture Read(string file)
    {
        var bytes = File.ReadAllBytes(file);
        var (width, height) = (Number(bytes, 16), Number(bytes, 20));
        var packed = new MemoryStream();
        // 파일은 토막으로 이어져 있고, 토막은 길이 4, 이름 4, 내용, 검사값 4바이트이다.
        for (var at = 8; at < bytes.Length; at += Number(bytes, at) + 12)
            if (bytes.AsSpan(at + 4, 4).SequenceEqual("IDAT"u8)) packed.Write(bytes, at + 8, Number(bytes, at));
        packed.Position = 0;
        using var lines = new ZLibStream(packed, CompressionMode.Decompress);

        var (picture, row) = (new byte[width * height * 4], width * 4);
        var line = new byte[row + 1];
        for (var y = 0; y < height; y++)
        {
            lines.ReadExactly(line);
            // 줄마다 첫 바이트가 가리키는 방법으로, 왼쪽과 위쪽 칸과의 차이만 적혀 있다.
            for (var x = 0; x < row; x++)
            {
                var left = x < 4 ? 0 : picture[y * row + x - 4];
                var up = y == 0 ? 0 : picture[(y - 1) * row + x];
                var corner = x < 4 || y == 0 ? 0 : picture[(y - 1) * row + x - 4];
                var guess = line[0] switch { 0 => 0, 1 => left, 2 => up, 3 => (left + up) / 2, _ => Nearest(left, up, corner) };
                picture[y * row + x] = (byte)(line[x + 1] + guess);
            }
        }
        for (var at = 0; at < picture.Length; at += 4) (picture[at], picture[at + 2]) = (picture[at + 2], picture[at]);
        return new(picture, width, height);
    }

    private static int Number(byte[] bytes, int at) => BinaryPrimitives.ReadInt32BigEndian(bytes.AsSpan(at));

    private static int Nearest(int left, int up, int corner)
    {
        var (toLeft, toUp, toCorner) = (Math.Abs(up - corner), Math.Abs(left - corner), Math.Abs(left + up - 2 * corner));
        return toLeft <= toUp && toLeft <= toCorner ? left : toUp <= toCorner ? up : corner;
    }
}

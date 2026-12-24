namespace CafeMode;

/// 카메라에서 온 그림 한 장. 칸마다 파랑, 초록, 빨강, 빈 바이트 순서로 네 바이트씩 있다.
public sealed record Picture(byte[] Bytes, int Width, int Height)
{
    /// (centerX, centerY)가 가운데인 네모를 줄여서 옮긴다. 그림 밖은 까맣게 둔다. 얼굴 찾는 모델이 받는 모양이다.
    public Tensor Shrink(double centerX, double centerY, int width, int height, double scale)
    {
        var small = new Tensor(3, height, width);
        // 옮길 한 칸에 들어가는 원래 칸들을 고르게 훑어 평균을 낸다.
        var steps = Math.Max(1, (int)Math.Round(scale));
        for (var place = 0; place < small.Area; place++)
        {
            var left = centerX + (place % width - width / 2.0) * scale;
            var top = centerY + (place / width - height / 2.0) * scale;
            for (var part = 0; part < steps * steps; part++)
            {
                var x = (int)Math.Floor(left + (part % steps + 0.5) * scale / steps);
                var y = (int)Math.Floor(top + (part / steps + 0.5) * scale / steps);
                if (x < 0 || y < 0 || x >= Width || y >= Height) continue;
                for (var color = 0; color < 3; color++) small.Values[color * small.Area + place] += Bytes[(y * Width + x) * 4 + color];
            }
            for (var color = 0; color < 3; color++) small.Values[color * small.Area + place] /= steps * steps;
        }
        return small;
    }
}

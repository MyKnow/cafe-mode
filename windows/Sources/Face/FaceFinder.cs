namespace CafeMode;

/// 그림에서 찾은 얼굴 하나. (X, Y)는 얼굴의 한가운데이고, 단위는 그림의 칸이다.
/// 점은 차례로 오른눈, 왼눈, 코끝, 오른쪽 입꼬리, 왼쪽 입꼬리이고, 왼쪽과 오른쪽은 그 사람이 볼 때의 방향이다.
public sealed record FoundFace(double X, double Y, double Width, double Height, (double X, double Y)[] Points)
{
    /// 이 네모와 other가 겹치는 정도. 똑같으면 1, 떨어져 있으면 0이다.
    public double Overlap(FoundFace other)
    {
        var width = Math.Min(X + Width / 2, other.X + other.Width / 2) - Math.Max(X - Width / 2, other.X - other.Width / 2);
        var height = Math.Min(Y + Height / 2, other.Y + other.Height / 2) - Math.Max(Y - Height / 2, other.Y - other.Height / 2);
        if (width <= 0 || height <= 0) return 0;
        return width * height / (Width * Height + other.Width * other.Height - width * height);
    }
}

/// 그림에서 얼굴을 찾는다. OpenCV가 나눠 주는 YuNet 모델을 쓴다.
public sealed class FaceFinder(byte[] model)
{
    /// 이보다 확실해야 얼굴로 친다.
    private const float Sure = 0.6f;
    /// 셈하는 자리는 그림 크기 하나만 기억하므로, 크기마다 따로 둔다.
    private readonly Network whole = new(model), closeUp = new(model);

    /// 줄인 그림에서 먼저 찾는다. 가로 320칸이면 카페 건너편에 있는 얼굴까지 보인다.
    public List<FoundFace> Find(Picture picture)
    {
        var scale = picture.Width / 320.0;
        var height = (int)Math.Ceiling(picture.Height / scale / 32) * 32;
        return Find(whole, picture, picture.Width / 2.0, picture.Height / 2.0, 320, height, scale);
    }

    /// 찾은 얼굴 둘레만 크게 다시 봐서 눈, 코, 입의 자리를 다듬는다. 얼굴을 비교하기 전에 부른다.
    public FoundFace Refine(Picture picture, FoundFace face)
    {
        var scale = Math.Max(face.Width, face.Height) * 2 / 160;
        return Find(closeUp, picture, face.X, face.Y, 160, 160, scale).FirstOrDefault(it => it.Overlap(face) > 0.3) ?? face;
    }

    private static List<FoundFace> Find(Network network, Picture picture, double centerX, double centerY, int width, int height, double scale)
    {
        network.Run("input", picture.Shrink(centerX, centerY, width, height, scale));
        var found = new List<(float Score, FoundFace Face)>();
        // 모델은 8, 16, 32칸 간격으로 바둑판을 놓고, 자리마다 얼굴이 있을 만한 정도와 거기서 잰 위치를 내놓는다.
        foreach (var step in (int[])[8, 16, 32])
        {
            var (isFace, isThere) = (network[$"cls_{step}"], network[$"obj_{step}"]);
            var (box, points) = (network[$"bbox_{step}"], network[$"kps_{step}"]);
            for (var place = 0; place < isFace.Length; place++)
            {
                var score = MathF.Sqrt(isFace[place] * isThere[place]);
                if (score < Sure) continue;
                double X(double offset) => centerX + ((place % (width / step) + offset) * step - width / 2.0) * scale;
                double Y(double offset) => centerY + ((place / (width / step) + offset) * step - height / 2.0) * scale;
                found.Add((score, new(
                    X(box[place * 4]), Y(box[place * 4 + 1]),
                    Math.Exp(box[place * 4 + 2]) * step * scale, Math.Exp(box[place * 4 + 3]) * step * scale,
                    [.. Enumerable.Range(0, 5).Select(point => (X(points[place * 10 + point * 2]), Y(points[place * 10 + point * 2 + 1])))]
                )));
            }
        }
        // 한 얼굴을 여러 자리에서 찾으므로, 확실한 것부터 남기고 겹치는 것은 버린다.
        var faces = new List<FoundFace>();
        foreach (var (_, face) in found.OrderByDescending(it => it.Score))
            if (faces.All(it => it.Overlap(face) <= 0.3)) faces.Add(face);
        return faces;
    }
}

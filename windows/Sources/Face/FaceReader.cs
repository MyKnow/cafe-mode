namespace CafeMode;

/// 얼굴을 숫자로 바꾼다. OpenCV가 나눠 주는 SFace 모델을 쓴다.
public sealed class FaceReader(byte[] model)
{
    /// 모델이 배운 그림에서 두 눈, 코끝, 두 입꼬리가 있던 자리(112×112칸)
    private static readonly (double X, double Y)[] places =
        [(38.2946, 51.6963), (73.5318, 51.5014), (56.0252, 71.7366), (41.5493, 92.3655), (70.7299, 92.2041)];

    private readonly Network network = new(model);

    public NearFace Read(Picture picture, FoundFace face)
    {
        network.Run("data", Straighten(picture, face.Points));
        var (turn, nod) = Pose(face.Points);
        return new(FacePrint.From(network["fc1"]), turn, nod, face.Width / picture.Width);
    }

    /// 눈, 코, 입이 정해진 자리에 오도록 돌리고 줄여서 옮긴다. 얼굴 찾는 모델과 달리 이 모델은 색을 빨강, 초록, 파랑 순서로 받는다.
    private static Tensor Straighten(Picture picture, (double X, double Y)[] points)
    {
        var (middleX, middleY) = (points.Average(it => it.X), points.Average(it => it.Y));
        var (targetX, targetY) = (places.Average(it => it.X), places.Average(it => it.Y));
        // 다섯 점의 어긋남이 가장 작은 회전과 크기를 구한다.
        var (along, across, size) = (0.0, 0.0, 0.0);
        foreach (var ((x, y), (toX, toY)) in points.Zip(places))
        {
            var (fromX, fromY, newX, newY) = (x - middleX, y - middleY, toX - targetX, toY - targetY);
            along += newX * fromX + newY * fromY;
            across += newX * fromY - newY * fromX;
            size += newX * newX + newY * newY;
        }
        // 옮길 칸마다 원래 그림의 어디인지 거꾸로 찾는다. (along, across)는 옮긴 그림에서 원래 그림으로 가는 회전이다.
        (along, across) = (along / size, across / size);
        var straight = new Tensor(3, 112, 112);
        for (var place = 0; place < straight.Area; place++)
        {
            var (x, y) = (place % 112 - targetX, place / 112 - targetY);
            var (fromX, fromY) = (along * x - across * y + middleX, across * x + along * y + middleY);
            for (var color = 0; color < 3; color++) straight.Values[color * straight.Area + place] = Blend(picture, fromX, fromY, 2 - color);
        }
        return straight;
    }

    /// 칸과 칸 사이의 색. 가까운 네 칸을 거리만큼 섞는다.
    private static float Blend(Picture picture, double x, double y, int color)
    {
        var (left, top) = ((int)Math.Floor(x), (int)Math.Floor(y));
        var (right, bottom) = (x - left, y - top);
        double Color(int column, int row) =>
            column < 0 || row < 0 || column >= picture.Width || row >= picture.Height ? 0 : picture.Bytes[(row * picture.Width + column) * 4 + color];
        return (float)((Color(left, top) * (1 - right) + Color(left + 1, top) * right) * (1 - bottom)
            + (Color(left, top + 1) * (1 - right) + Color(left + 1, top + 1) * right) * bottom);
    }

    /// 코끝은 눈과 입보다 앞으로 나와 있어서, 고개를 돌리거나 숙이면 두 눈과 입 사이에서 자리가 바뀐다.
    /// 코끝이 두 눈 사이 거리의 0.42배만큼 나와 있고, 정면에서는 눈에서 입까지의 0.58쯤에 온다고 치고 각도를 어림한다.
    private static (double Turn, double Nod) Pose((double X, double Y)[] points)
    {
        var (rightEye, leftEye, nose, mouth) = (points[0], points[1], points[2], (X: (points[3].X + points[4].X) / 2, Y: (points[3].Y + points[4].Y) / 2));
        var (eyeX, eyeY) = ((rightEye.X + leftEye.X) / 2, (rightEye.Y + leftEye.Y) / 2);
        var apart = double.Hypot(leftEye.X - rightEye.X, leftEye.Y - rightEye.Y);
        var (sideX, sideY) = ((leftEye.X - rightEye.X) / apart, (leftEye.Y - rightEye.Y) / apart);
        double Down((double X, double Y) point) => (point.Y - eyeY) * sideX - (point.X - eyeX) * sideY;
        var aside = ((nose.X - eyeX) * sideX + (nose.Y - eyeY) * sideY) / apart;
        return (Math.Atan(aside / 0.42) * 180 / Math.PI, (Down(nose) / Down(mouth) - 0.58) * 165);
    }
}

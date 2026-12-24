namespace CafeMode;

/// 얼굴의 특징을 나타내는 숫자 묶음. 카메라 영상에서 이것만 뽑고 사진은 남기지 않는다.
public sealed record FacePrint(float[] Numbers)
{
    public static FacePrint From(float[] numbers)
    {
        var length = MathF.Sqrt(Network.Dot(numbers, numbers));
        return new([.. numbers.Select(it => it / length)]);
    }

    /// 똑같으면 1이고, 남이면 보통 0.1 안팎이다.
    public float Likeness(FacePrint other) => Numbers.Length == other.Numbers.Length ? Network.Dot(Numbers, other.Numbers) : 0;
}

/// 비교할 수 있을 만큼 가까이 있는 얼굴
/// <param name="Turn">고개를 돌린 각도(도). 거울로 볼 때 왼쪽을 보면 +, 오른쪽을 보면 -이다.</param>
/// <param name="Nod">고개를 숙이면 +, 들면 -인 각도(도). 사람마다 기준이 달라서 정면을 볼 때와 견줘 써야 한다.</param>
/// <param name="Width">영상 너비에서 얼굴이 차지하는 비율</param>
public sealed record NearFace(FacePrint Print, double Turn, double Nod, double Width)
{
    /// 얼굴 너비가 영상 너비의 이만큼은 되어야 비교한다. 대략 1미터 안쪽이다.
    public const double Narrowest = 0.09;
}

namespace CafeMode;

/// 카메라를 얼마나 자주 볼지 정하는 규칙
public sealed class Pace
{
    /// 1초에 여덟 번이면 걸어가는 사람을 따라가기에 충분하다.
    public const double Calm = 0.12;
    /// 가까운 얼굴이 나타나면 이만큼(초)은 영상이 올 때마다 본다. 돌아온 주인을 기다리게 하지 않으려는 것이다.
    public const double Rush = 3;

    /// 이만큼(초) 안에 다시 보인 얼굴은 잠깐 놓쳤던 것이다. 새로 온 얼굴로 치면, 쉬지 않고 보는 일이 끝나지 않는다.
    private const double Missed = 1.5;

    private double nearSince, nearAt = double.NegativeInfinity;

    /// 방금 본 결과와 보는 데 걸린 시간(초)을 넣으면, 보기 시작한 때부터 다음에 볼 때까지 둘 시간을 돌려준다.
    public double Rest(bool isNear, double now, double took)
    {
        if (isNear)
        {
            if (now > nearAt + Missed) nearSince = now;
            nearAt = now;
            if (now < nearSince + Rush) return 0;
        }
        // 느린 노트북에서도 프로세서 하나의 3분의 1 넘게는 쓰지 않는다.
        return Math.Clamp(took * 3, Calm, 1);
    }
}

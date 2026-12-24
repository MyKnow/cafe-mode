namespace CafeMode;

/// 언제 진짜로 잠글지 정하는 규칙. 시각은 초 단위이고 밖에서 넣어 준다.
public sealed class AwayRules(double startedAt)
{
    /// 덮은 직후에는 손을 떼는 움직임을 남이 만진 것으로 치지 않는다.
    public const double Settling = 3;
    /// 누가 만진 뒤 주인이 확인될 때까지 기다리는 시간
    public const double Patience = 15;
    /// 이 화면으로 버티는 가장 긴 시간. 잠깐 자리를 비울 때 쓰는 기능이라 오래 열어 두지 않는다.
    public const double Longest = 30 * 60;
    /// 체험할 때 저절로 걷히기까지의 시간
    public const double Trial = 30;
    /// 얼굴로 열린 뒤, 아무것도 누르지 않고 다시 자리를 뜨는지 지켜보는 시간
    public const double AfterOpening = 60;

    public double StartedAt => startedAt;
    private double? lockAt;

    /// 처음 만진 순간에만 true를 돌려준다. 계속 만져도 남은 시간은 늘어나지 않는다.
    public bool Touched(double now)
    {
        if (lockAt != null || now < startedAt + Settling) return false;
        lockAt = now + Patience;
        return true;
    }

    public bool ShouldLock(double now) => now >= startedAt + Longest || now >= lockAt;
}

/// 주인이 자리를 떴는지 정하는 규칙. 앉아 있는 동안은 덮지 않고, 뜨면 덮는다.
public sealed class LeavingRules(double startedAt)
{
    /// 앞자리에 주인이 이만큼(초) 안 보이면 떠난 것으로 본다.
    /// 맥과 달리 얼굴만 찾으므로, 고개를 숙이고 짐을 챙기는 동안에 덮지 않도록 조금 더 기다린다.
    public const double Gone = 3;
    /// 카메라가 켜지기를 이만큼(초)까지 기다린다. 그래도 아무것도 못 보면 덮는 쪽이 안전하다.
    public const double WarmUp = 6;
    /// 이보다 덜 닮은 얼굴이 화면을 보고 있으면 남이 앉은 것이다.
    public const float Stranger = 0.4f;

    private double presentAt = startedAt + WarmUp - Gone;
    private bool hasSeen;

    /// 옆을 보느라 얼굴을 비교할 수 없어도, 앞자리에 누가 있으면 아직 주인으로 본다.
    public void Saw(float? likeness, bool seatTaken, double now)
    {
        if (!hasSeen) presentAt = Math.Min(presentAt, now);
        hasSeen = true;
        if (likeness is { } found ? found >= Stranger : seatTaken) presentAt = now;
    }

    public bool HasLeft(double now) => now - presentAt >= Gone;
}

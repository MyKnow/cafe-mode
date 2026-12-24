namespace CafeMode;

/// 카페에 한 번 앉아 있는 동안의 기록. 음료를 주문했다고 누르면 시작한다.
public sealed record Visit(DateTime StartedAt, IReadOnlyList<DateTime> Drinks, double? WattHours, double? Counter, DateTime SeenAt, bool HasReminded = false)
{
    /// 1kWh에 몇 원인지. 한전의 가게용(일반용 갑, 저압) 요금은 철마다 90~130원쯤이고, 세금과 부담금을 더해 어림했다.
    public const double WonPerKWh = 150;
    /// 이만큼 노트북을 덮어 두었으면 카페를 떠난 것으로 본다.
    public static readonly TimeSpan LongestGap = TimeSpan.FromHours(3);
    /// 노트북 충전기가 낼 수 있는 가장 큰 힘(W)보다 넉넉하게 잡았다. 이보다 많이 늘었으면 잘못 읽은 것이다.
    public const double MostWatts = 300;

    public static Visit Start(DateTime now, double? counter) => new(now, [now], counter == null ? null : 0, counter, now);

    public double? Won => WattHours / 1000 * WonPerKWh;

    public Visit Order(DateTime now) => this with { Drinks = [.. Drinks, now], HasReminded = false };

    /// 너무 오래 덮여 있었으면 true. 그때는 이 기록을 끝낸다.
    public bool IsOver(DateTime now) => now - SeenAt > LongestGap;

    /// counter는 앱을 켠 뒤로 콘센트에서 가져온 전기를 모두 더한 값(Wh)이다. 앱을 껐다 켜면 0부터 다시 센다.
    public Visit Measure(double? counter, DateTime now)
    {
        var grown = counter - Counter;
        var isRight = grown >= 0 && grown <= MostWatts * (now - SeenAt).TotalHours;
        return this with { SeenAt = now, Counter = counter ?? Counter, WattHours = isRight ? (WattHours ?? 0) + grown : WattHours };
    }

    /// 마지막 음료를 시킨 지 오래됐는데 아직 알리지 않았으면 true이다.
    public bool ShouldRemind(TimeSpan after, DateTime now) => !HasReminded && now - Drinks[^1] >= after;
}

namespace CafeMode;

/// 콘센트에서 가져온 전기를 어림해 더한다(Wh). 윈도우에는 이것을 재는 기능이 없다.
/// 배터리로 쓸 때 얼마나 닳는지 봐 두었다가, 충전기를 꽂으면 그만큼 쓴다고 보고 배터리로 들어가는 전기를 더한다.
public sealed class WallMeter(double? usualWatts = null)
{
    /// 충전기에서 새는 전기를 셈에 넣는다. 유럽 연합이 노트북 충전기에 요구하는 가장 낮은 효율이다.
    private const double Efficiency = 0.88;

    /// 배터리로 쓸 때의 평균 전력(W). 배터리로 쓰는 것을 한 번도 못 봤으면 null이고, 그동안은 재지 못한다.
    public double? UsualWatts { get; private set; } = usualWatts;
    private double total;
    private DateTime? seenAt;

    /// batteryWatts는 배터리로 들어가면 +, 배터리에서 나가면 -이다.
    public double? Read(double? batteryWatts, bool isPluggedIn, DateTime now)
    {
        var hours = (now - seenAt)?.TotalHours ?? 0;
        seenAt = now;
        if (!isPluggedIn && batteryWatts is { } flow and < 0) UsualWatts = UsualWatts is { } usual ? usual * 0.95 - flow * 0.05 : -flow;
        // 노트북이 자는 동안처럼 오래 못 봤으면 얼마나 썼는지 모른다.
        if (isPluggedIn && hours < 0.1 && UsualWatts is { } watts) total += (watts + Math.Max(0, batteryWatts ?? 0)) / Efficiency * hours;
        return UsualWatts == null ? null : total;
    }
}

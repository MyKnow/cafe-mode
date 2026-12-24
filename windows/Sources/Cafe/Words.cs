namespace CafeMode;

/// 시간과 돈을 읽기 쉬운 말로 바꾼다. 패널, 알림, 영수증에 쓴다.
public static class Words
{
    public static string Time(TimeSpan span)
    {
        var minutes = (int)span.TotalMinutes;
        return minutes < 60 ? $"{minutes}분" : minutes % 60 == 0 ? $"{minutes / 60}시간" : $"{minutes / 60}시간 {minutes % 60}분";
    }

    /// 재지 못했으면 "-"이다.
    public static string Won(double? amount) => amount is not { } won ? "-" : won < 1 ? "1원 미만" : $"{Math.Round(won, MidpointRounding.AwayFromZero):N0}원";

    /// 4,500원짜리 커피 한 잔 값으로 이 노트북을 얼마나 더 쓸 수 있는지. 전기를 거의 안 썼으면 말하지 않는다.
    public static string? Coffee(Visit visit, DateTime now)
    {
        var hours = (now - visit.StartedAt).TotalHours;
        if (visit.Won is not { } won || won < 0.5 || hours < 0.05) return null;
        var left = 4500 / (won / hours);
        return left >= 48 ? $"{Math.Floor(left / 24):N0}일" : $"{(int)left}시간";
    }
}

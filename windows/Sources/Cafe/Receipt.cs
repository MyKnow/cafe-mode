using System.Globalization;

namespace CafeMode;

/// 영수증에 적을 말
public sealed record Receipt(Visit Visit, DateTime Now)
{
    public string StartedAt => Visit.StartedAt.ToLocalTime().ToString("yyyy년 M월 d일 tt h:mm", CultureInfo.GetCultureInfo("ko-KR"));
    public string Stayed => Words.Time(Now - Visit.StartedAt);
    public string Drinks => $"{Visit.Drinks.Count}잔";
    public string Energy => Visit.WattHours is { } used ? $"약 {used:0.#}Wh" : "재지 못함";
    public string Won => Words.Won(Visit.Won);
    public string? Coffee => Words.Coffee(Visit, Now) is { } left ? $"4,500원짜리 커피 한 잔 값이면\n이 노트북을 {left} 더 쓸 수 있어요" : null;
    public string Basis => Visit.WattHours == null ? "배터리로 1분쯤 쓰고 나면\n그때부터 전기를 잴 수 있어요" : $"배터리가 닳는 빠르기와\n1kWh에 {Visit.WonPerKWh}원으로 어림했어요";
}

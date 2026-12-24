namespace CafeMode;

/// 패널에 보여 줄 지금 상태
/// <param name="Speaker">노트북에 막을 스피커가 없으면 null이고, 그 줄을 보여 주지 않는다.</param>
public sealed record PanelState(bool HasFace, SpeakerState? Speaker, bool GuardsSpeaker, Visit? Visit, double RemindAfter, DateTime Now)
{
    public string AwayHint => HasFace ? "자리를 뜨면 화면을 가리고,\n돌아오면 얼굴로 열어요" : "화면을 바로 가리고, 잠금 화면에서 열어요";
    public bool AsksForFace => !HasFace;

    public bool HasSpeaker => Speaker != null;
    public bool IsDropped => GuardsSpeaker && Speaker == SpeakerState.Dropped;
    public string SpeakerHint => !GuardsSpeaker ? "꺼져 있어요" : Speaker switch
    {
        SpeakerState.Guarding => "이어폰 쓰는 중, 스피커를 막아 뒀어요",
        SpeakerState.Dropped => "연결이 끊겨 스피커를 막아 뒀어요",
        _ => "이어폰을 쓰면 스피커를 막아 둬요",
    };

    private TimeSpan SinceDrink => Visit == null || Now < Visit.Drinks[^1] ? TimeSpan.Zero : Now - Visit.Drinks[^1];
    public bool HasDrink => Visit != null;
    public string DrinkTitle => Visit == null ? "카페 영수증" : $"{Visit.Drinks.Count}잔째";
    public string DrinkHint => Visit == null ? "음료 시간과 전기요금을 재 드려요"
        : SinceDrink.TotalMinutes < 1 ? "방금 주문했어요" : $"주문한 지 {Words.Time(SinceDrink)} 됐어요";
    public string OrderText => Visit == null ? "음료 주문했어요" : "한 잔 더 주문했어요";
    public string Won => Words.Won(Visit?.Won);

    /// 잔에 남은 음료의 비율. 다음 알림이 가까울수록 비어 간다. 알리지 않기로 했으면 늘 가득하다.
    public double GlassLeft => Visit == null ? 0 : RemindAfter > 0 ? Math.Max(0, 1 - SinceDrink.TotalSeconds / RemindAfter) : 1;
}

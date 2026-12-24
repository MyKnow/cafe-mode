namespace CafeMode;

/// 설정 창에 보여 줄 지금 값
/// <param name="GuardsSpeaker">노트북에 막을 스피커가 없으면 null이고, 그 항목을 보여 주지 않는다.</param>
/// <param name="IsAutostartBlocked">윈도우 설정이나 작업 관리자에서 자동 실행을 꺼 두었는지</param>
public sealed record SettingsState(bool HasFace, bool? GuardsSpeaker, double RemindAfter, bool Autostarts, bool IsAutostartBlocked)
{
    public string FaceHint => HasFace ? "돌아오면 얼굴로 열려요" : "등록하면 돌아왔을 때 얼굴로 열려요";
    public string EnrollText => HasFace ? "다시 등록…" : "얼굴 등록…";
    public bool HasSpeaker => GuardsSpeaker != null;
    public string? AutostartHint => IsAutostartBlocked ? "윈도우 설정에서 꺼져 있어요. 켜면 그 화면을 열어 드려요." : null;

    public static IReadOnlyList<Reminder> Reminders { get; } =
        [new("알리지 않기", 0), new("1시간마다", 3600), new("1시간 30분마다", 5400), new("2시간마다", 7200), new("3시간마다", 10800)];
}

public sealed record Reminder(string Title, double Seconds);

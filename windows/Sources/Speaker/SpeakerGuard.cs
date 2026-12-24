namespace CafeMode;

/// 이어폰을 쓰는 동안 노트북 스피커를 막아 두고, 끊기면 알린다.
sealed class SpeakerGuard
{
    private readonly Outputs outputs = new();
    private readonly SpeakerRules rules = new(Saved.Now.HoldsSpeaker);
    private Notice? notice;
    private string lastName = "이어폰";

    public void Start()
    {
        outputs.Changed += Look;
        Look();
    }

    public bool IsOn
    {
        get => Saved.Now.GuardsSpeaker;
        set
        {
            Saved.Change(it => it with { GuardsSpeaker = value });
            Look();
        }
    }

    /// 패널에 보여 줄 지금 상태. 막을 스피커가 없으면 null이다.
    public SpeakerState? State => outputs.Speaker is not { } speaker ? null
        : !rules.IsHolding ? SpeakerState.Waiting
        : outputs.Current?.Id == speaker.Id ? SpeakerState.Dropped : SpeakerState.Guarding;

    /// 소리를 내도 나만 듣는지
    public bool IsPrivate => outputs.Current?.Kind == OutputKind.Earphones;

    /// 막아 둔 것을 푼다. 주인이 직접 꺼 둔 스피커는 건드리지 않는다.
    /// 스피커가 지금 없으면 풀 수 없으니 막아 둔 것으로 남겨 두고, 다시 나타나거나 앱을 다시 켰을 때 이어받는다.
    public void Release()
    {
        if (outputs.Speaker != null) Run(rules.Release());
    }

    private void Look()
    {
        if (outputs.Speaker is not { } speaker) return;
        var isMuted = outputs.IsMuted(speaker.Id);
        Run(rules.MuteChanged(isMuted));
        if (!IsOn) { Release(); return; }
        if (outputs.Current is not { } output) return;
        if (output.Kind == OutputKind.Earphones) lastName = output.Name;
        Run(rules.OutputChanged(output.Kind, isMuted));
    }

    private void Run(SpeakerStep? step)
    {
        // 막다가 앱이 꺼져도 다음에 풀 수 있게, 막기 전에 적어 둔다.
        Saved.Change(it => it with { HoldsSpeaker = rules.IsHolding });
        if (step == null) return;
        notice?.Close();
        if (step is SpeakerStep.Mute or SpeakerStep.Unmute && outputs.Speaker is { } speaker) outputs.Mute(speaker.Id, step == SpeakerStep.Mute);
        if (step == SpeakerStep.Tell)
            notice = new($"{lastName} 연결이 끊겼어요", "소리가 새지 않게 노트북 스피커를 막아 뒀어요. 음량 단추로 켜도 돼요.", "\uE74F", "스피커로 듣기", 60, Release);
    }
}

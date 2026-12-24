namespace CafeMode;

/// 소리가 나는 곳
public enum OutputKind { Earphones, Speaker, Other }

public enum SpeakerStep { Mute, Unmute, Tell, Hide }

/// 패널에 보여 줄 상태
public enum SpeakerState { Waiting, Guarding, Dropped }

/// 스피커를 언제 막고 언제 푸는지 정하는 규칙.
/// 끊긴 다음에 막으면 늦으므로, 이어폰을 쓰는 동안 미리 막아 둔다.
public sealed class SpeakerRules(bool isHolding = false)
{
    /// 우리가 막아 둔 상태인지. 주인이 직접 꺼 둔 스피커는 막은 것으로 치지 않고, 켜지도 않는다.
    public bool IsHolding { get; private set; } = isHolding;
    private OutputKind output = OutputKind.Other;

    /// 소리 나는 곳이 바뀌었거나 앱을 막 켰을 때 부른다.
    public SpeakerStep? OutputChanged(OutputKind now, bool speakerMuted)
    {
        var before = output;
        output = now;
        if (!speakerMuted) IsHolding = false;
        if (now == OutputKind.Earphones)
        {
            if (IsHolding) return SpeakerStep.Hide;
            if (before == OutputKind.Earphones || speakerMuted) return null;
            IsHolding = true;
            return SpeakerStep.Mute;
        }
        return now == OutputKind.Speaker && IsHolding && before != OutputKind.Speaker ? SpeakerStep.Tell : null;
    }

    /// 음량 키 등으로 주인이 스피커를 다시 켜면 우리 일은 끝난다.
    public SpeakerStep? MuteChanged(bool isMuted)
    {
        if (!IsHolding || isMuted) return null;
        IsHolding = false;
        return SpeakerStep.Hide;
    }

    /// 막기를 그만둔다. 이어폰을 낀 채로 껐다 켜도 다시 막도록, 이어폰을 보았던 것도 잊는다.
    public SpeakerStep? Release()
    {
        output = OutputKind.Other;
        if (!IsHolding) return null;
        IsHolding = false;
        return SpeakerStep.Unmute;
    }
}

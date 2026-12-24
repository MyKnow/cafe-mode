using NUnit.Framework;

namespace CafeMode;

public class SpeakerTests
{
    [Test]
    public void MutesBeforehandAndTellsWhenItDrops()
    {
        var rules = new SpeakerRules();
        Assert.That(rules.OutputChanged(OutputKind.Earphones, speakerMuted: false), Is.EqualTo(SpeakerStep.Mute));
        Assert.That(rules.MuteChanged(true), Is.Null, "우리가 막은 것");
        Assert.That(rules.OutputChanged(OutputKind.Speaker, speakerMuted: true), Is.EqualTo(SpeakerStep.Tell));
        Assert.That(rules.OutputChanged(OutputKind.Speaker, speakerMuted: true), Is.Null, "같은 말을 두 번 하지 않는다");
        Assert.That(rules.OutputChanged(OutputKind.Earphones, speakerMuted: true), Is.EqualTo(SpeakerStep.Hide));
        Assert.That(rules.OutputChanged(OutputKind.Speaker, speakerMuted: true), Is.EqualTo(SpeakerStep.Tell));
        Assert.That(rules.Release(), Is.EqualTo(SpeakerStep.Unmute));
        Assert.That(rules.Release(), Is.Null);
    }

    [Test]
    public void LeavesASpeakerTheOwnerMuted()
    {
        var rules = new SpeakerRules();
        Assert.That(rules.OutputChanged(OutputKind.Earphones, speakerMuted: true), Is.Null);
        Assert.That(rules.OutputChanged(OutputKind.Speaker, speakerMuted: true), Is.Null);
        Assert.That(rules.Release(), Is.Null);
    }

    [Test]
    public void VolumeKeyEndsIt()
    {
        var rules = new SpeakerRules();
        rules.OutputChanged(OutputKind.Earphones, speakerMuted: false);
        rules.OutputChanged(OutputKind.Speaker, speakerMuted: true);
        Assert.That(rules.MuteChanged(false), Is.EqualTo(SpeakerStep.Hide));
        Assert.That(rules.IsHolding, Is.False);
        Assert.That(rules.OutputChanged(OutputKind.Earphones, speakerMuted: false), Is.EqualTo(SpeakerStep.Mute), "다시 끼면 다시 막는다");
    }

    [Test]
    public void OwnerMayUnmuteWhileWearingEarphones()
    {
        var rules = new SpeakerRules();
        rules.OutputChanged(OutputKind.Earphones, speakerMuted: false);
        rules.MuteChanged(false);
        Assert.That(rules.OutputChanged(OutputKind.Earphones, speakerMuted: false), Is.Null);
        Assert.That(rules.OutputChanged(OutputKind.Speaker, speakerMuted: false), Is.Null);
    }

    [Test]
    public void SwitchingOffAndOnGuardsAgain()
    {
        var rules = new SpeakerRules();
        rules.OutputChanged(OutputKind.Earphones, speakerMuted: false);
        Assert.That(rules.Release(), Is.EqualTo(SpeakerStep.Unmute));
        Assert.That(rules.OutputChanged(OutputKind.Earphones, speakerMuted: false), Is.EqualTo(SpeakerStep.Mute), "이어폰은 그대로 끼고 있다");
    }

    [Test]
    public void TakesOverAfterACrash()
    {
        Assert.That(new SpeakerRules(isHolding: true).OutputChanged(OutputKind.Speaker, speakerMuted: true), Is.EqualTo(SpeakerStep.Tell));
        var gone = new SpeakerRules(isHolding: true);
        Assert.That(gone.OutputChanged(OutputKind.Speaker, speakerMuted: false), Is.Null, "그사이 주인이 켰다");
        Assert.That(gone.IsHolding, Is.False);
    }

    [Test]
    public void PassingThroughAMonitorStillTells()
    {
        var rules = new SpeakerRules();
        rules.OutputChanged(OutputKind.Earphones, speakerMuted: false);
        Assert.That(rules.OutputChanged(OutputKind.Other, speakerMuted: true), Is.Null);
        Assert.That(rules.OutputChanged(OutputKind.Speaker, speakerMuted: true), Is.EqualTo(SpeakerStep.Tell));
    }
}

using NUnit.Framework;

namespace CafeMode;

public class AwayRulesTests
{
    [Test]
    public void TouchStartsOneCountdownThatCannotBeExtended()
    {
        var rules = new AwayRules(startedAt: 100);
        Assert.That(rules.ShouldLock(160), Is.False);
        Assert.That(rules.Touched(160), Is.True);
        Assert.That(rules.Touched(170), Is.False, "계속 만져도 다시 시작하지 않는다");
        Assert.That(rules.ShouldLock(174.9), Is.False);
        Assert.That(rules.ShouldLock(175), Is.True);
    }

    [Test]
    public void OwnersHandLeavingIsNotATouch()
    {
        var rules = new AwayRules(startedAt: 100);
        Assert.That(rules.Touched(101), Is.False);
        Assert.That(rules.ShouldLock(120), Is.False);
        Assert.That(rules.Touched(103), Is.True);
    }

    [Test]
    public void LocksAfterTheLongestTimeEvenIfNobodyTouches()
    {
        var rules = new AwayRules(startedAt: 100);
        Assert.That(rules.ShouldLock(100 + 29 * 60), Is.False);
        Assert.That(rules.ShouldLock(100 + 30 * 60), Is.True);
    }
}

public class LeavingRulesTests
{
    /// 1초에 여덟 번 보는 카메라를 흉내 낸다. 떠났다고 본 시각을 돌려준다.
    private static double? Watch(LeavingRules rules, double from, double to, float? likeness = null, bool seatTaken = false)
    {
        for (var time = from; time < to; time += 0.125)
        {
            rules.Saw(likeness, seatTaken, time);
            if (rules.HasLeft(time)) return time;
        }
        return null;
    }

    [Test]
    public void StaysOpenWhileTheOwnerSits()
    {
        var rules = new LeavingRules(startedAt: 100);
        Assert.That(Watch(rules, 101.5, 160, 0.8f, true), Is.Null);
        Assert.That(Watch(rules, 160, 162.8), Is.Null, "고개를 숙이고 짐을 챙긴다");
        Assert.That(Watch(rules, 163, 190, seatTaken: true), Is.Null, "옆을 보고 이야기한다");
        Assert.That(Watch(rules, 190, 200, 0.45f, true), Is.Null, "어두워서 점수가 낮은 주인");
    }

    [Test]
    public void CoversSoonAfterTheOwnerLeaves()
    {
        var rules = new LeavingRules(startedAt: 100);
        Assert.That(Watch(rules, 100, 110, 0.8f, true), Is.Null);
        Assert.That(Watch(rules, 110, 120), Is.EqualTo(110 + LeavingRules.Gone).Within(0.13));
    }

    [Test]
    public void CoversWhenSomebodyElseTakesTheSeat()
    {
        var rules = new LeavingRules(startedAt: 100);
        Assert.That(Watch(rules, 100, 110, 0.8f, true), Is.Null);
        Assert.That(Watch(rules, 110, 114, 0.1f, true), Is.Not.Null);
    }

    [Test]
    public void CoversEvenIfTheCameraShowsNothing()
    {
        var rules = new LeavingRules(startedAt: 100);
        Assert.That(rules.HasLeft(100 + LeavingRules.WarmUp - 0.1), Is.False);
        Assert.That(rules.HasLeft(100 + LeavingRules.WarmUp), Is.True);
    }

    [Test]
    public void CoversWhenTheOwnerLeftBeforeTheCameraWasReady()
    {
        var rules = new LeavingRules(startedAt: 100);
        Assert.That(Watch(rules, 101, 110), Is.EqualTo(101 + LeavingRules.Gone).Within(0.13));
    }
}

public class UseWatchTests
{
    [Test]
    public void TypingCountsButMovingTheCursorDoesNot()
    {
        var watch = new UseWatch(inputAt: 0, cursor: (10, 10));
        Assert.That(watch.Saw(0, (10, 10), 1), Is.False, "아무 일도 없다");
        Assert.That(watch.Saw(5, (12, 10), 1.25), Is.False, "마우스를 움직였다");
        Assert.That(watch.Saw(6, (12, 10), 1.5), Is.False, "한 번으로는 모른다");
        Assert.That(watch.Saw(7, (12, 10), 1.75), Is.True, "글을 쓴다");
    }

    [Test]
    public void ShakingTheTableNowAndThenIsNotUse()
    {
        var watch = new UseWatch(inputAt: 0, cursor: (10, 10));
        for (uint time = 1; time < 100; time += 3) Assert.That(watch.Saw(time, (10, 10), time), Is.False);
    }
}

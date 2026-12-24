using NUnit.Framework;

namespace CafeMode;

public class VisitTests
{
    private static readonly DateTime start = new(2027, 1, 2, 13, 0, 0);
    private static DateTime After(double minutes) => start.AddMinutes(minutes);

    [Test]
    public void AddsUpElectricity()
    {
        var visit = Visit.Start(start, 180);
        for (var minute = 1; minute <= 180; minute++) visit = visit.Measure(180 + minute, After(minute));
        Assert.That(visit.WattHours, Is.EqualTo(180).Within(0.001));
        Assert.That(visit.Won, Is.EqualTo(27).Within(0.001));
        Assert.That(Words.Coffee(visit, After(180)), Is.EqualTo("20일"));
    }

    [Test]
    public void RestartAndNonsenseAreNotCounted()
    {
        var visit = Visit.Start(start, 180).Measure(181, After(1)).Measure(0.5, After(10)).Measure(1.5, After(11)).Measure(9000, After(12)).Measure(9001, After(13));
        Assert.That(visit.WattHours, Is.EqualTo(3));
    }

    [Test]
    public void ALaptopThatCannotTellSaysNothing()
    {
        var visit = Visit.Start(start, null).Measure(null, After(60));
        Assert.That(visit.Won, Is.Null);
        Assert.That(Words.Coffee(visit, After(60)), Is.Null);
    }

    [Test]
    public void RemindsOncePerDrink()
    {
        var visit = Visit.Start(start, null);
        var limit = TimeSpan.FromHours(2);
        Assert.That(visit.ShouldRemind(limit, After(119)), Is.False);
        Assert.That(visit.ShouldRemind(limit, After(120)), Is.True);
        visit = visit with { HasReminded = true };
        Assert.That(visit.ShouldRemind(limit, After(200)), Is.False);
        visit = visit.Order(After(200));
        Assert.That(visit.ShouldRemind(limit, After(310)), Is.False);
        Assert.That(visit.ShouldRemind(limit, After(320)), Is.True);
    }

    [Test]
    public void EndsAfterALongSleep()
    {
        var visit = Visit.Start(start, 1).Measure(1, After(170));
        Assert.That(visit.IsOver(After(340)), Is.False);
        Assert.That(visit.IsOver(After(360)), Is.True);
    }

    [Test]
    public void SaysTimeAndMoneyInPlainWords()
    {
        Assert.That(Words.Time(TimeSpan.FromMinutes(59.9)), Is.EqualTo("59분"));
        Assert.That(Words.Time(TimeSpan.FromHours(2)), Is.EqualTo("2시간"));
        Assert.That(Words.Time(TimeSpan.FromMinutes(90)), Is.EqualTo("1시간 30분"));
        Assert.That(Words.Won(0.4), Is.EqualTo("1원 미만"));
        Assert.That(Words.Won(1234.4), Is.EqualTo("1,234원"));
    }
}

public class WallMeterTests
{
    private static readonly DateTime start = new(2027, 1, 2, 13, 0, 0);

    /// 30초마다 한 번씩 본다. 마지막에 읽은 값을 돌려준다.
    private static double? Watch(WallMeter meter, double fromMinute, double toMinute, double? watts, bool isPluggedIn)
    {
        double? last = null;
        for (var minute = fromMinute; minute <= toMinute; minute += 0.5) last = meter.Read(watts, isPluggedIn, start.AddMinutes(minute));
        return last;
    }

    [Test]
    public void LearnsOnBatteryAndCountsOnThePlug()
    {
        var meter = new WallMeter();
        Assert.That(Watch(meter, 0, 60, -8.8, false), Is.Zero, "배터리로 쓰는 동안에는 콘센트에서 가져오지 않는다");
        Assert.That(meter.UsualWatts, Is.EqualTo(8.8).Within(0.001));
        Assert.That(Watch(meter, 60, 120, 35.2, true), Is.EqualTo(50).Within(0.5), "쓰는 것과 충전하는 것을 더하고, 충전기에서 새는 것을 셈한다");
        Assert.That(Watch(meter, 120, 180, 0, true), Is.EqualTo(60).Within(0.5), "다 충전된 다음");
    }

    [Test]
    public void SaysNothingUntilItHasSeenTheBatteryDrain()
    {
        var meter = new WallMeter();
        Assert.That(Watch(meter, 0, 60, 20, true), Is.Null);
        Assert.That(Watch(meter, 60, 60, null, true), Is.Null, "배터리가 없는 컴퓨터");
        Assert.That(new WallMeter(usualWatts: 9).Read(20, true, start), Is.Zero, "전에 봐 둔 것이 있으면 바로 센다");
    }

    [Test]
    public void SleepIsNotCounted()
    {
        var meter = new WallMeter(usualWatts: 8.8);
        meter.Read(0, true, start);
        Assert.That(meter.Read(0, true, start.AddHours(2)), Is.Zero);
    }
}

using NUnit.Framework;

namespace CafeMode;

public class PanelTests
{
    private static readonly DateTime start = new(2027, 1, 2, 4, 0, 0, DateTimeKind.Utc);

    private static PanelState State(Visit? visit = null, double after = 7200, double minutes = 0, SpeakerState? speaker = null, bool guards = true, bool hasFace = false) =>
        new(hasFace, speaker, guards, visit, after, start.AddMinutes(minutes));

    [Test]
    public void SaysHowTheScreenWillOpen()
    {
        Assert.That(State(hasFace: true).AwayHint, Does.Contain("얼굴로 열어요"));
        Assert.That(State().AwayHint, Does.Contain("잠금 화면에서 열어요"));
        Assert.That(State().AsksForFace, Is.True);
    }

    [Test]
    public void TheGlassEmptiesUntilTheNextReminder()
    {
        var visit = Visit.Start(start, null);
        Assert.That(State().GlassLeft, Is.Zero);
        Assert.That(State(visit, minutes: 30).GlassLeft, Is.EqualTo(0.75).Within(0.001));
        Assert.That(State(visit, minutes: 500).GlassLeft, Is.Zero);
        Assert.That(State(visit, after: 0, minutes: 500).GlassLeft, Is.EqualTo(1), "알리지 않기로 했으면 늘 가득하다");
    }

    [Test]
    public void TellsAboutDrinks()
    {
        Assert.That(State().OrderText, Is.EqualTo("음료 주문했어요"));
        var visit = Visit.Start(start, 0).Order(start.AddMinutes(60));
        Assert.That(State(visit, minutes: 60).DrinkHint, Is.EqualTo("방금 주문했어요"));
        Assert.That(State(visit, minutes: 125).DrinkHint, Is.EqualTo("주문한 지 1시간 5분 됐어요"));
        Assert.That((State(visit).DrinkTitle, State(visit).OrderText, State(visit).Won), Is.EqualTo(("2잔째", "한 잔 더 주문했어요", "1원 미만")));
        Assert.That(State(Visit.Start(start, null)).Won, Is.EqualTo("-"), "전기를 재지 못하는 노트북");
    }

    [Test]
    public void OffersTheSpeakerOnlyAfterTheEarphonesDrop()
    {
        Assert.That(State().HasSpeaker, Is.False);
        Assert.That(State(speaker: SpeakerState.Guarding).IsDropped, Is.False);
        Assert.That(State(speaker: SpeakerState.Dropped).IsDropped, Is.True);
        Assert.That(State(speaker: SpeakerState.Dropped, guards: false).SpeakerHint, Is.EqualTo("꺼져 있어요"));
    }

    [Test]
    public void PrintsAReceipt()
    {
        var visit = Visit.Start(start, 0);
        for (var minute = 1; minute <= 180; minute++) visit = visit.Measure(minute * 0.9, start.AddMinutes(minute));
        var receipt = new Receipt(visit, start.AddMinutes(180));
        Assert.That((receipt.Stayed, receipt.Drinks, receipt.Energy, receipt.Won), Is.EqualTo(("3시간", "1잔", "약 162Wh", "24원")));
        Assert.That(receipt.Coffee, Is.EqualTo("4,500원짜리 커피 한 잔 값이면\n이 노트북을 23일 더 쓸 수 있어요"));
        var unknown = new Receipt(Visit.Start(start, null), start);
        Assert.That((unknown.Energy, unknown.Won, unknown.Basis), Is.EqualTo(("재지 못함", "-", "배터리로 1분쯤 쓰고 나면\n그때부터 전기를 잴 수 있어요")));
    }

    [Test]
    public void SettingsExplainABlockedAutostart()
    {
        Assert.That(new SettingsState(false, null, 0, false, IsAutostartBlocked: true).AutostartHint, Is.Not.Null);
        Assert.That(new SettingsState(false, null, 0, false, IsAutostartBlocked: false).AutostartHint, Is.Null);
        Assert.That(SettingsState.Reminders.Select(it => it.Seconds), Does.Contain(new Saved().RemindAfter));
    }
}

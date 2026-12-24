using NUnit.Framework;

namespace CafeMode;

public class SavedTests
{
    private readonly string folder = Path.Combine(Path.GetTempPath(), "cafe-mode-" + Guid.NewGuid());

    [SetUp]
    public void Start() => Saved.Folder = folder;

    [TearDown]
    public void Clean() => Directory.Delete(folder, recursive: true);

    /// 앱을 껐다 켠 것처럼 파일을 다시 읽는다.
    private Saved Reopen()
    {
        Saved.Folder = folder;
        return Saved.Now;
    }

    [Test]
    public void RemembersAfterRestart()
    {
        var drinks = new[] { new DateTime(2027, 1, 2, 3, 0, 0, DateTimeKind.Utc), new DateTime(2027, 1, 2, 4, 30, 0, DateTimeKind.Utc) };
        Saved.Change(it => it with
        {
            Message = "커피 사러 가요", Buddy = new("cafe/mug", Mix.Family), GuardsSpeaker = false, RemindAfter = 0,
            Visit = Visit.Start(drinks[0], 1.5).Order(drinks[1]),
        });
        var saved = Reopen();
        Assert.That((saved.Message, saved.Buddy, saved.GuardsSpeaker, saved.RemindAfter), Is.EqualTo(("커피 사러 가요", new BuddyChoice("cafe/mug", Mix.Family), false, 0.0)));
        Assert.That(saved.Visit!.Drinks, Is.EqualTo(drinks));
        Assert.That(saved.Visit.StartedAt.Kind, Is.EqualTo(DateTimeKind.Utc), "시간대가 바뀌어도 어긋나지 않는다");
    }

    [TestCase("{ 깨진 파일")]
    [TestCase("""{ "message": "안녕", "buddy": null }""")]
    [TestCase("""{ "message": "안녕", "visit": { "startedAt": "2027-01-02T03:00:00Z", "drinks": null, "wattHours": null, "counter": null, "seenAt": "2027-01-02T03:00:00Z" } }""")]
    [TestCase("""{ "message": "안녕", "visit": { "startedAt": "2027-01-02T03:00:00Z" } }""")]
    public void ABrokenFileMeansTheFirstValues(string text)
    {
        Directory.CreateDirectory(folder);
        File.WriteAllText(Path.Combine(folder, "settings.json"), text);
        Assert.That(Reopen().Message, Is.EqualTo(Message.Standard));
        Saved.Change(it => it with { HasOpened = true });
        Assert.That(Reopen().HasOpened, Is.True, "고장 난 파일은 새로 쓴다");
    }

    [Test]
    public void KeepsWorkingWhenItCannotWrite()
    {
        Directory.CreateDirectory(Path.Combine(folder, "settings.json"));
        Saved.Change(it => it with { Message = "잠깐만요" });
        Assert.That(Saved.Now.Message, Is.EqualTo("잠깐만요"));
    }
}

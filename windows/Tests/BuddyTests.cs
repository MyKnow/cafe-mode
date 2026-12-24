using NUnit.Framework;

namespace CafeMode;

public class BuddyTests
{
    [Test]
    public void Pick()
    {
        var families = new[] { "a", "b" }.Select(it => new Family(it, it, "#000", [new($"{it}/1", ""), new($"{it}/2", ""), new($"{it}/3", "")])).ToList();
        Assert.That(new BuddyChoice("b/2").Pick(families), Is.EqualTo("b/2"));
        Assert.That(new BuddyChoice("b/2").Family, Is.EqualTo("b"));
        Assert.That(new BuddyChoice("b/2", Mix.All).Pick([]), Is.EqualTo("b/2"));
        for (var i = 0; i < 50; i++) Assert.That(new BuddyChoice("b/2", Mix.Family).Pick(families), Does.StartWith("b/"));
        Assert.That(Enumerable.Range(0, 300).Select(_ => new BuddyChoice("b/2", Mix.All).Pick(families)).Distinct().Count(), Is.EqualTo(6));
    }

    /// 목록과 그림은 맥의 점검용 앱이 만든다. 여기서는 윈도우 앱이 그것을 읽을 수 있는지만 본다.
    [Test]
    public void ReadsTheListMadeOnTheMac()
    {
        var folder = Path.Combine(Folder.Project, "screen", "characters");
        var families = Family.Read(File.ReadAllText(Path.Combine(folder, "list.json")));
        var ids = families.SelectMany(it => it.Items).Select(it => it.Id).ToList();
        Assert.That(ids, Has.Count.EqualTo(100).And.Contains(BuddyChoice.Standard));
        Assert.That(ids.Where(it => !File.Exists(Path.Combine(folder, $"{it}.png"))), Is.Empty);
        Assert.That(families.Select(it => it.Paper), Has.All.StartsWith("#"));
    }
}

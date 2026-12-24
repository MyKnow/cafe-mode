using System.Text.Json;

namespace CafeMode;

/// 자리 비움 화면을 지키는 캐릭터 하나. 생김새와 이름은 screen/faces에 있고, 목록(list.json)과 작은 그림은 맥의 점검용 앱이 만든다.
public sealed record Buddy(string Id, string Title);

/// 생김새가 비슷한 캐릭터 묶음. 설정 창에서는 '디자인'이라고 부른다.
public sealed record Family(string Id, string Title, string Paper, IReadOnlyList<Buddy> Items)
{
    public static IReadOnlyList<Family> Read(string json) => JsonSerializer.Deserialize<Family[]>(json, JsonSerializerOptions.Web) ?? [];
}

/// 매번 다르게 띄울 때, 어디에서 고를지. 설정 창의 목록(BuddyPicker.xaml)과 차례가 같아야 한다.
public enum Mix { None, Family, All }

/// 무엇을 띄울지 고른 것
public sealed record BuddyChoice(string Id = BuddyChoice.Standard, Mix Mix = Mix.None)
{
    public const string Standard = "dot/dot";

    public string Family => Id.Split('/')[0];

    /// 이번에 띄울 캐릭터. 목록에 없는 것은 화면 쪽에서 첫 번째 캐릭터로 바꾼다.
    public string Pick(IReadOnlyList<Family> families)
    {
        var choices = families.Where(it => Mix == Mix.All || (Mix == Mix.Family && it.Id == Family)).SelectMany(it => it.Items).ToList();
        return choices.Count == 0 ? Id : choices[Random.Shared.Next(choices.Count)].Id;
    }
}

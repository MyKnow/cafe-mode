using System.Windows.Media.Imaging;

namespace CafeMode;

/// 앱에 든 캐릭터들. 목록과 작은 그림은 screen/characters에 있다.
static class Buddies
{
    private static readonly string folder = Path.Combine(AppContext.BaseDirectory, "screen", "characters");

    public static IReadOnlyList<Family> All { get; } = Family.Read(File.ReadAllText(Path.Combine(folder, "list.json")));

    public static BitmapImage Picture(string id) => new(new Uri(Path.Combine(folder, id + ".png")));
}

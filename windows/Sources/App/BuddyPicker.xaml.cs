using System.Windows.Controls;
using System.Windows.Media;

namespace CafeMode;

/// 설정에서 디자인을 고르고, 그 안의 캐릭터를 고른다. 디자인만 바꿔 보는 동안에는 고른 캐릭터가 그대로다.
partial class BuddyPicker : UserControl
{
    private sealed record Card(string Id, string Title, Brush Paper, ImageSource Picture);

    public event Action? Changed;

    private static BuddyChoice Choice => Saved.Now.Buddy;

    public BuddyPicker()
    {
        InitializeComponent();
        Families.ItemsSource = Buddies.All;
        Families.SelectedItem = Buddies.All.FirstOrDefault(it => it.Id == Choice.Family) ?? Buddies.All[0];
        Mixes.SelectedIndex = (int)Choice.Mix;
    }

    private void ShowFamily(object sender, SelectionChangedEventArgs change)
    {
        var family = (Family)Families.SelectedItem;
        var paper = (Brush)new BrushConverter().ConvertFromString(family.Paper)!;
        var cards = family.Items.Select(it => new Card(it.Id, it.Title, paper, Buddies.Picture(it.Id))).ToList();
        Faces.ItemsSource = cards;
        Faces.SelectedItem = cards.Find(it => it.Id == Choice.Id);
    }

    private void Choose(object sender, SelectionChangedEventArgs change)
    {
        if (Faces.SelectedItem is Card card) Keep(Choice with { Id = card.Id });
    }

    private void ChooseMix(object sender, SelectionChangedEventArgs change) => Keep(Choice with { Mix = (Mix)Mixes.SelectedIndex });

    private void Keep(BuddyChoice choice)
    {
        if (choice == Choice) return;
        Saved.Change(it => it with { Buddy = choice });
        Changed?.Invoke();
    }
}

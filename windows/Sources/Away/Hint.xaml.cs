namespace CafeMode;

/// 작업 표시줄 위에 잠깐 뜨는 작은 안내
partial class Hint : Floating
{
    protected override bool IsCentered => true;

    public Hint(string text)
    {
        InitializeComponent();
        Words.Text = text;
        Show();
    }

    /// 마지막 말을 남기고 사라진다. 말이 없으면 바로 사라진다.
    public async void Close(string? saying)
    {
        if (saying != null)
        {
            Words.Text = saying;
            await Task.Delay(TimeSpan.FromSeconds(1.5));
        }
        Close();
    }
}

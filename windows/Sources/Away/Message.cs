namespace CafeMode;

/// 자리 비움 화면에 띄우는 문구
public static class Message
{
    public const string Standard = "금방 돌아올게요";
    public const int Longest = 40;

    /// 비워 두면 기본 문구를 쓴다.
    public static string Clean(string text)
    {
        var letters = new System.Globalization.StringInfo(text.Trim());
        var cut = letters.LengthInTextElements > Longest ? letters.SubstringByTextElements(0, Longest) : letters.String;
        return cut.Length == 0 ? Standard : cut;
    }
}

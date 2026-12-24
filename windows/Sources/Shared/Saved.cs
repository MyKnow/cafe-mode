using System.Text.Json;
using System.Text.Json.Serialization;

namespace CafeMode;

/// 앱을 껐다 켜도 남는 값. 저장한 적이 없거나 읽을 수 없으면 처음 값을 쓴다.
public sealed record Saved
{
    public string Message { get; init; } = CafeMode.Message.Standard;
    public BuddyChoice Buddy { get; init; } = new();
    public bool GuardsSpeaker { get; init; } = true;
    /// 앱이 갑자기 꺼졌으면 스피커를 막아 둔 채로 남는다. 다음에 켤 때 이어받으려고 적어 둔다.
    public bool HoldsSpeaker { get; init; }
    /// 음료를 시키고 몇 초 뒤에 알릴지. 0이면 알리지 않는다.
    public double RemindAfter { get; init; } = 7200;
    public Visit? Visit { get; init; }
    /// 배터리로 쓸 때의 평균 전력(W)
    public double? UsualWatts { get; init; }
    public bool HasOpened { get; init; }
    public bool HasUsedCamera { get; init; }

    /// 있어야 할 값이 비어 있는 파일은 깨진 것으로 보고 읽지 않는다.
    private static readonly JsonSerializerOptions style = new(JsonSerializerOptions.Web)
    {
        WriteIndented = true, Converters = { new JsonStringEnumConverter(JsonNamingPolicy.CamelCase) },
        RespectNullableAnnotations = true, RespectRequiredConstructorParameters = true,
    };
    private static Saved? now;

    /// 이 앱의 파일을 두는 곳. 시험할 때만 바꾼다.
    public static string Folder { get; set => (field, now) = (value, null); } =
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "CafeMode");

    private static string Settings => Path.Combine(Folder, "settings.json");

    public static Saved Now => now ??= Read();

    /// 파일에 쓰지 못해도, 앱이 켜져 있는 동안에는 바뀐 값으로 움직인다.
    public static void Change(Func<Saved, Saved> change)
    {
        var next = change(Now);
        if (next == now) return;
        now = next;
        try { Write(Settings, JsonSerializer.SerializeToUtf8Bytes(next, style)); }
        catch (Exception problem) when (problem is IOException or UnauthorizedAccessException) { }
    }

    private static Saved Read()
    {
        try { return JsonSerializer.Deserialize<Saved>(File.ReadAllBytes(Settings), style) ?? new(); }
        catch (Exception problem) when (problem is IOException or JsonException or UnauthorizedAccessException) { return new(); }
    }

    /// 쓰다가 꺼져도 먼저 있던 파일이 깨지지 않게, 옆에 다 쓴 다음 이름을 바꾼다.
    public static void Write(string file, byte[] bytes)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        File.WriteAllBytes(file + ".new", bytes);
        File.Move(file + ".new", file, overwrite: true);
    }
}

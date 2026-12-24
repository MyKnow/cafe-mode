using System.Security.Cryptography;
using System.Text.Json;

namespace CafeMode;

/// 등록한 얼굴을 두는 파일. 윈도우에 로그인한 이 사용자만 풀 수 있게 잠가 두어서, 다른 컴퓨터로 옮기면 읽을 수 없다.
static class OwnerFile
{
    private static string Place => Path.Combine(Saved.Folder, "owner-face.bin");

    public static bool Exists => Load() != null;

    /// 등록한 적이 없거나 읽을 수 없으면 null이다.
    public static OwnerFace? Load()
    {
        try { return JsonSerializer.Deserialize<OwnerFace>(ProtectedData.Unprotect(File.ReadAllBytes(Place), null, DataProtectionScope.CurrentUser)); }
        catch (Exception problem) when (problem is IOException or UnauthorizedAccessException or CryptographicException or JsonException) { return null; }
    }

    public static void Save(OwnerFace owner) =>
        Saved.Write(Place, ProtectedData.Protect(JsonSerializer.SerializeToUtf8Bytes(owner), null, DataProtectionScope.CurrentUser));

    public static void Erase() => File.Delete(Place);
}

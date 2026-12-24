using System.Runtime.CompilerServices;

namespace CafeMode;

/// 시험에 쓰는 파일이 있는 곳
public static class Folder
{
    public static readonly string Project = Path.GetFullPath("../..", Here());

    private static string Here([CallerFilePath] string path = "") => Path.GetDirectoryName(path)!;
}

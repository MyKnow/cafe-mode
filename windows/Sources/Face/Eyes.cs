namespace CafeMode;

/// 그림 한 장에서 사람이 어디 있는지 보고, 가까운 얼굴은 숫자로 바꾼다.
public sealed class Eyes(FaceFinder finder, FaceReader reader)
{
    private readonly Lock one = new();

    public static Eyes Load(string folder) =>
        new(new(File.ReadAllBytes(Path.Combine(folder, "yunet.onnx"))), new(File.ReadAllBytes(Path.Combine(folder, "sface.onnx"))));

    public Look See(Picture picture, bool readsFaces)
    {
        // 두 모델은 셈하는 자리를 돌려쓰므로 한 번에 한 장만 본다.
        lock (one)
        {
            var found = finder.Find(picture);
            // 옆에 일행이 있을 수 있어서 가까운 얼굴을 둘까지 본다.
            var near = found.Where(it => readsFaces && it.Width >= picture.Width * NearFace.Narrowest).OrderByDescending(it => it.Width).Take(2);
            return new([.. found.Select(it => Person.From(it, picture))], [.. near.Select(it => reader.Read(picture, finder.Refine(picture, it)))]);
        }
    }
}

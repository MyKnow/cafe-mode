namespace CafeMode;

/// 등록한 주인 얼굴. 특징 숫자만 들고 있다.
public sealed record OwnerFace(IReadOnlyList<FacePrint> Prints)
{
    /// 이보다 닮아야 주인으로 본다. macOS에 딸려 온 견본 사진의 51명으로 재 보니, 흔들리고 어두운 화면에서도
    /// 가장 닮은 남이 0.57이었다. 가까이 앉은 본인은 다른 날 찍은 사진과 견줘도 대부분 0.65를 넘었다.
    public const float Same = 0.6f;

    public float Likeness(NearFace face) => Prints.Max(it => it.Likeness(face.Print));

    /// 화면을 보고 있는 얼굴 가운데 가장 닮은 점수. 그런 얼굴이 없으면 null이다.
    /// 주인이 옆을 보며 지나갈 때 열리지 않도록, 고개를 많이 돌린 얼굴은 뺀다.
    public float? Likeness(IEnumerable<NearFace> faces) =>
        faces.Where(it => Math.Abs(it.Turn) < 35).Select(it => (float?)Likeness(it)).Max();
}

/// 언제 얼굴로 열지 정하는 규칙. 주인이 떠난 뒤에 덮으므로, 주인이 보이면 기다리지 않고 연다.
public sealed class FaceRules
{
    /// 볼 때마다 점수가 기준(OwnerFace.Same)을 넘은 만큼 확신이 쌓이고 모자란 만큼 줄어든다. 이만큼 쌓이면 연다.
    /// 0.65점보다 높으면 한 번에 차고, 0.61점이면 다섯 번 만에 찬다. 기준을 오르내리는 닮은 남은 좀처럼 채우지 못한다.
    public const float Enough = 0.05f;

    private float sureness;

    /// 카메라로 한 번 볼 때마다 부른다. 이제 열어도 되면 true이다.
    /// likeness는 화면을 보고 있는 가까운 얼굴의 점수이고, 그런 얼굴이 없으면 null이다.
    public bool Saw(float? likeness)
    {
        sureness = likeness is { } found ? Math.Clamp(sureness + found - OwnerFace.Same, 0, Enough) : 0;
        return sureness >= Enough;
    }
}

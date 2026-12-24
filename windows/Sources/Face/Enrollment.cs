namespace CafeMode;

/// 거울로 볼 때의 방향
public enum Side { Left, Up, Right, Down }

public enum EnrollStep { FindFace, ComeCloser, LookStraight, TurnHead, SomeoneElse, Done }

/// 얼굴 등록이 얼마나 됐는지. 정면을 먼저 담고, 고개를 조금씩 돌린 네 방향을 하나씩 더 담는다.
public sealed class Enrollment
{
    private static readonly Side[] all = Enum.GetValues<Side>();

    private readonly Dictionary<Side, FacePrint> sides = [];
    private NearFace? front;
    private NearFace? last;
    private int steady;

    public bool HasFront => front != null;
    public IReadOnlyCollection<Side> Sides => sides.Keys;
    public IReadOnlyList<FacePrint> Prints => front == null ? [] : [front.Print, .. sides.Values];

    public EnrollStep Add(NearFace? face)
    {
        if (sides.Count == all.Length) return EnrollStep.Done;
        var before = last;
        last = null;
        if (face == null) return EnrollStep.FindFace;
        if (face.Width < 0.12) return EnrollStep.ComeCloser;
        if (front == null)
        {
            if (Math.Abs(face.Turn) >= 12) return EnrollStep.LookStraight;
            // 흔들리지 않은 정면을 담으려고, 거의 똑같은 얼굴이 세 번 이어질 때까지 기다린다.
            steady = before?.Print.Likeness(face.Print) >= 0.8 ? steady + 1 : 1;
            last = face;
            if (steady == 3) front = face;
            return front == null ? EnrollStep.LookStraight : EnrollStep.TurnHead;
        }
        // 남의 얼굴이 섞이면 그 사람도 열 수 있게 된다. 같은 사람은 고개를 조금 돌려도 이만큼은 닮았다.
        if (Prints.Max(it => it.Likeness(face.Print)) < 0.5) return EnrollStep.SomeoneElse;
        var nod = face.Nod - front.Nod;
        foreach (var (side, isThere) in ((Side, bool)[])[(Side.Left, face.Turn > 14), (Side.Right, face.Turn < -14), (Side.Down, nod > 8), (Side.Up, nod < -8)])
            if (isThere) sides.TryAdd(side, face.Print);
        return sides.Count == all.Length ? EnrollStep.Done : EnrollStep.TurnHead;
    }
}

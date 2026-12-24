namespace CafeMode;

/// 카메라로 한 번 본 결과
/// <param name="Faces">가까운 얼굴. 얼굴을 비교할 일이 없으면 비어 있다.</param>
public sealed record Look(IReadOnlyList<Person> People, IReadOnlyList<NearFace> Faces)
{
    /// 노트북 바로 앞자리에 누가 있는지
    public bool SeatIsTaken => People.Any(it => it.Size >= 0.3 && Math.Abs(it.X - 0.5) < 0.3);
}

/// 화면에서 본 사람 위치. 왼쪽 위가 (0, 0), 오른쪽 아래가 (1, 1)이고 Size는 머리 높이의 비율이다.
public sealed record Person(double X, double Y, double Size)
{
    /// 카메라는 화면 반대쪽을 보기 때문에 좌우가 뒤집힌다.
    public static Person From(FoundFace face, Picture picture) =>
        new(1 - face.X / picture.Width, face.Y / picture.Height, face.Height / picture.Height * 1.1);
}

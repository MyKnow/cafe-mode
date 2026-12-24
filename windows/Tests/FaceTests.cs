using NUnit.Framework;

namespace CafeMode;

public class FaceRulesTests
{
    /// 몇 번 만에 여는지 센다. 안 열리면 null이다.
    private static int? Looks(params float?[] likeness)
    {
        var rules = new FaceRules();
        return Enumerable.Range(1, 3000).Cast<int?>().FirstOrDefault(it => rules.Saw(likeness[(it!.Value - 1) % likeness.Length]));
    }

    [Test]
    public void OpensAtFirstSightOfTheOwner()
    {
        Assert.That(Looks(0.75f), Is.EqualTo(1));
        Assert.That(Looks(0.62f, 0.8f), Is.EqualTo(2), "막 나타나서 조금 흐릿할 때");
    }

    [Test]
    public void OpensQuicklyEvenWithAMiddlingScore() =>
        Assert.That(Looks(0.61f, 0.62f, 0.615f), Is.LessThan(6), "안경을 쓰거나 어두워서 점수가 조금 낮은 날");

    /// 견본 사진에서 가장 닮은 남이 0.57이었다. 그보다 조금 더 닮은 사람이 움직인다고 치고 본다.
    [Test]
    public void LookAlikeAroundTheLimitDoesNotOpen() => Assert.That(Looks(0.56f, 0.58f, 0.60f, 0.61f, 0.60f, 0.57f, 0.55f), Is.Null);

    [Test]
    public void OneWrongGlanceDoesNotOpen()
    {
        Assert.That(Looks(0.64f, 0.45f, 0.48f, 0.42f), Is.Null);
        Assert.That(Looks(0.64f, null), Is.Null);
    }

    [Test]
    public void StrangerNeverOpens()
    {
        Assert.That(Looks(0.5f), Is.Null);
        Assert.That(Looks((float?)null), Is.Null);
    }
}

public class EnrollmentTests
{
    private static NearFace Face(double turn = 0, double nod = 0, double width = 0.2, float[]? numbers = null) => new(new(numbers ?? [1, 0, 0]), turn, nod, width);

    [Test]
    public void FrontAndFourSidesCompleteIt()
    {
        var progress = new Enrollment();
        Assert.That(progress.Add(null), Is.EqualTo(EnrollStep.FindFace));
        Assert.That(progress.Add(Face(width: 0.1)), Is.EqualTo(EnrollStep.ComeCloser));
        Assert.That(progress.Add(Face(turn: 25)), Is.EqualTo(EnrollStep.LookStraight));
        // 화면이 뒤로 젖혀져 있으면 정면을 봐도 고개를 숙인 것처럼 보인다. 그래서 정면과의 차이로 센다.
        foreach (var expected in (EnrollStep[])[EnrollStep.LookStraight, EnrollStep.LookStraight, EnrollStep.TurnHead])
            Assert.That(progress.Add(Face(nod: 12)), Is.EqualTo(expected));
        Assert.That(progress.Add(Face(turn: 20, nod: 12)), Is.EqualTo(EnrollStep.TurnHead));
        Assert.That(progress.Sides, Is.EquivalentTo((Side[])[Side.Left]));
        Assert.That(progress.Add(Face(turn: -20, nod: 12)), Is.EqualTo(EnrollStep.TurnHead));
        Assert.That(progress.Add(Face(nod: 22)), Is.EqualTo(EnrollStep.TurnHead));
        Assert.That(progress.Add(Face(nod: 2)), Is.EqualTo(EnrollStep.Done));
        Assert.That(progress.Prints, Has.Count.EqualTo(5));
    }

    [Test]
    public void AnotherPersonIsNotAdded()
    {
        var progress = new Enrollment();
        for (var i = 0; i < 3; i++) progress.Add(Face());
        Assert.That(progress.Add(Face(turn: 20, numbers: [0.4f, 0.92f, 0])), Is.EqualTo(EnrollStep.SomeoneElse));
        Assert.That(progress.Sides, Is.Empty);
    }

    [Test]
    public void FrontWaitsUntilTheFaceIsSteady()
    {
        var progress = new Enrollment();
        progress.Add(Face());
        progress.Add(Face());
        Assert.That(progress.Add(Face(numbers: [0.7f, 0.7f, 0])), Is.EqualTo(EnrollStep.LookStraight));
        Assert.That(progress.HasFront, Is.False);
    }
}

public class PaceTests
{
    [Test]
    public void NewNearFaceIsWatchedCloselyButNotForever()
    {
        var pace = new Pace();
        Assert.That(pace.Rest(isNear: false, 100, took: 0.02), Is.EqualTo(Pace.Calm));
        Assert.That(pace.Rest(isNear: true, 101, took: 0.03), Is.Zero);
        Assert.That(pace.Rest(isNear: true, 102.4, took: 0.03), Is.Zero);
        Assert.That(pace.Rest(isNear: true, 103.8, took: 0.03), Is.Zero);
        Assert.That(pace.Rest(isNear: true, 104.1, took: 0.03), Is.EqualTo(Pace.Calm), "앞에 계속 앉아 있는 사람 때문에 배터리를 쓰지 않는다");
        Assert.That(pace.Rest(isNear: false, 104.3, took: 0.02), Is.EqualTo(Pace.Calm));
        Assert.That(pace.Rest(isNear: true, 104.5, took: 0.03), Is.EqualTo(Pace.Calm), "한 번 놓친 얼굴을 새로 온 얼굴로 치지 않는다");
        Assert.That(pace.Rest(isNear: true, 107, took: 0.03), Is.Zero, "자리를 떴다가 돌아오면 다시 자주 본다");
    }

    [Test]
    public void SlowLaptopRestsLonger()
    {
        var pace = new Pace();
        Assert.That(pace.Rest(isNear: false, 100, took: 0.2), Is.EqualTo(0.6).Within(0.001));
        Assert.That(pace.Rest(isNear: false, 101, took: 2), Is.EqualTo(1), "자리를 떴는지 모를 만큼 오래 쉬지는 않는다");
    }
}

/// 사람 사진 대신 그린 얼굴(맥 앱의 시험에 쓰는 drawn-face.png)로, 찾기부터 비교까지 한 번에 본다.
public class DrawnFaceTests
{
    private static byte[] Model(string name) => File.ReadAllBytes(Path.Combine(Folder.Project, "windows", "Models", name));

    private readonly FaceFinder finder = new(Model("yunet.onnx"));
    private readonly FaceReader reader = new(Model("sface.onnx"));
    private readonly Picture drawing = Png.Read(Path.Combine(Folder.Project, "mac", "Tests", "drawn-face.png"));

    private NearFace Read(Picture picture) => reader.Read(picture, finder.Refine(picture, finder.Find(picture).Single()));

    /// 가운데를 기준으로 times배로 줄이고 어둡게 한 그림. 빈 곳은 회색으로 채운다.
    private static Picture Farther(Picture near, double times, double light)
    {
        var bytes = new byte[near.Bytes.Length];
        for (var at = 0; at < bytes.Length; at++)
        {
            var (x, y) = ((at / 4 % near.Width - near.Width / 2) / times + near.Width / 2, (at / 4 / near.Width - near.Height / 2) / times + near.Height / 2);
            var isInside = x >= 0 && y >= 0 && x < near.Width && y < near.Height;
            bytes[at] = isInside ? (byte)(near.Bytes[((int)y * near.Width + (int)x) * 4 + at % 4] * light) : (byte)128;
        }
        return near with { Bytes = bytes };
    }

    [Test]
    public void FaceOnCameraLeftIsSeenOnScreenRight()
    {
        var face = finder.Find(drawing).Single();
        var person = Person.From(face, drawing);
        Assert.That(person.X, Is.EqualTo(0.75).Within(0.02));
        Assert.That(person.Y, Is.EqualTo(0.42).Within(0.03));
        Assert.That(person.Size, Is.EqualTo(0.33).Within(0.04));
        Assert.That(new Look([person], []).SeatIsTaken, Is.True);

        var (rightEye, leftEye, nose) = (face.Points[0], face.Points[1], face.Points[2]);
        Assert.That(rightEye.X, Is.EqualTo(282).Within(8), "그림에서 왼쪽에 있는 눈이 그 사람의 오른눈이다");
        Assert.That(leftEye.X, Is.EqualTo(358).Within(8));
        Assert.That(nose.Y, Is.EqualTo(320).Within(8));
    }

    [Test]
    public void KnowsTheSameFaceFartherAndDarker()
    {
        var first = Read(drawing);
        Assert.That(first.Width, Is.EqualTo(0.13).Within(0.02));
        Assert.That(first.Turn, Is.Zero.Within(6), "정면을 보고 있다");
        var owner = new OwnerFace([first.Print]);
        var again = Read(Farther(drawing, times: 0.75, light: 0.7));
        Assert.That(owner.Likeness([again]), Is.GreaterThan(OwnerFace.Same + FaceRules.Enough));
    }

    [Test]
    public void FaceLookingAsideIsNotCompared()
    {
        var face = Read(drawing);
        Assert.That(new OwnerFace([face.Print]).Likeness([face with { Turn = 40 }]), Is.Null);
    }

    [Test]
    public void EmptyTableHasNobody()
    {
        var table = new Picture([.. Enumerable.Repeat<byte>(170, 1280 * 720 * 4)], 1280, 720);
        Assert.That(finder.Find(table), Is.Empty);
    }

    /// 빠르게 셈하려고 여러 칸씩 묶기 때문에, 처리 장치(인텔, ARM)마다 다른 길로 간다. 한 칸씩 단순하게 셈한 값과 같은지 본다.
    [Test]
    public void CalculatesTheSameOnEveryProcessor()
    {
        var finding = new Network(Model("yunet.onnx"));
        // 가장 깊은 곳에서 너비가 세 칸까지 줄어드는 크기
        finding.Run("input", Pattern(192, 96));
        Same(finding["cls_8"], 0.61474f, 0.64130f, 0.64483f, 0.65070f);
        Same(finding["bbox_8"], 0.32125f, 0.06812f, 1.01410f, 1.15098f);
        Same(finding["kps_32"], 0.42195f, 0.46346f, 1.20829f, 0.41129f);
        var reading = new Network(Model("sface.onnx"));
        reading.Run("data", Pattern(112, 112));
        Same(reading["fc1"], -0.63034f, -0.05696f, 0.25886f, -0.29031f);

        static Tensor Pattern(int height, int width) => new(3, height, width, [.. Enumerable.Range(0, 3 * height * width).Select(it => (float)(it * 37 % 256))]);
        static void Same(float[] numbers, params float[] expected) => Assert.That(numbers.Take(expected.Length), Is.EqualTo(expected).Within(0.0001));
    }
}

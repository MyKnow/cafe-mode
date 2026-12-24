namespace CafeMode;

/// 누가 노트북을 쓰고 있는지 알아낸다. 윈도우는 마지막으로 입력이 있던 때만 알려 주므로, 커서가 그대로인데 입력이 있었으면 키나 단추를 누른 것으로 본다.
/// 커서만 움직인 것은 세지 않는다. 테이블이 흔들려도 움직이기 때문이다.
public sealed class UseWatch(uint inputAt, (int X, int Y) cursor)
{
    /// 테이블이 흔들리면 커서는 그대로인데 입력만 있을 때도 있다. 이 시간(초) 안에 또 있어야 쓰는 것으로 친다.
    public const double Again = 2;

    private uint inputAt = inputAt;
    private (int X, int Y) cursor = cursor;
    private double usedAt = double.NegativeInfinity;

    /// 1초에 서너 번 부른다. 쓰고 있으면 true이다.
    public bool Saw(uint inputNow, (int X, int Y) cursorNow, double now)
    {
        var isUsed = inputNow != inputAt && cursorNow == cursor;
        (inputAt, cursor) = (inputNow, cursorNow);
        if (!isUsed) return false;
        var isAgain = now - usedAt < Again;
        usedAt = now;
        return isAgain;
    }
}

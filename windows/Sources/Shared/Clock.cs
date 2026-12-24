namespace CafeMode;

static class Clock
{
    /// 컴퓨터를 켠 뒤로 흐른 시간(초). 시계를 바꿔도 어긋나지 않아서, 얼마나 지났는지 잴 때 쓴다.
    public static double Now => Environment.TickCount64 / 1000.0;
}

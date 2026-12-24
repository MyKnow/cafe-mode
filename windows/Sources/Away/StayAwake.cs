namespace CafeMode;

/// 화면이 저절로 꺼지거나 노트북이 잠들지 않게 한다. 부탁은 스레드마다 따로라서 UI 스레드에서만 부른다.
static class StayAwake
{
    private const uint Continuous = 0x80000000, System = 1, Display = 2;

    public static void On() => Native.SetThreadExecutionState(Continuous | System | Display);
    public static void Off() => Native.SetThreadExecutionState(Continuous);
}

using Windows.Devices.Power;
using Windows.System.Power;

namespace CafeMode;

/// 충전기와 배터리의 지금 상태
static class Power
{
    public static bool IsPluggedIn => PowerManager.PowerSupplyStatus != PowerSupplyStatus.NotPresent;

    /// 배터리로 들어가면 +, 배터리에서 나가면 -(W). 배터리가 없거나 알려 주지 않으면 null이다.
    public static double? BatteryWatts => Battery.AggregateBattery.GetReport().ChargeRateInMilliwatts / 1000.0;
}

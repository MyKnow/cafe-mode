using System.Media;
using System.Windows.Threading;

namespace CafeMode;

/// 음료 타이머와 전기요금을 맡고, 영수증을 보여 준다. 기록은 이 노트북에만 두고 카페를 나가면 지운다.
sealed class CafeTab(Func<bool> isAway, Func<bool> isPrivate)
{
    private readonly WallMeter meter = new(Saved.Now.UsualWatts);
    private Notice? notice;
    private ReceiptWindow? window;

    public void Start()
    {
        Look();
        var timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(30) };
        timer.Tick += (_, _) => Look();
        timer.Start();
    }

    private void Look()
    {
        var now = DateTime.UtcNow;
        var counter = meter.Read(Power.BatteryWatts, Power.IsPluggedIn, now);
        if (meter.UsualWatts is { } usual) Saved.Change(it => it with { UsualWatts = Math.Round(usual, 1) });
        if (Saved.Now.Visit is not { } visit) return;
        if (visit.IsOver(now)) { Leave(); return; }
        // 자리를 비웠으면 돌아온 다음에 알린다.
        var after = Saved.Now.RemindAfter;
        var reminds = after > 0 && !isAway() && visit.ShouldRemind(TimeSpan.FromSeconds(after), now);
        Keep(visit.Measure(counter, now) with { HasReminded = visit.HasReminded || reminds });
        if (reminds) Remind(now - visit.Drinks[^1]);
    }

    private void Remind(TimeSpan since)
    {
        // 이어폰을 끼고 있을 때만 소리를 낸다. 스피커로는 카페에 울린다.
        if (isPrivate()) SystemSounds.Asterisk.Play();
        notice?.Close();
        notice = new($"음료 시킨 지 {Words.Time(since)} 됐어요", "더 있을 거라면 한 잔 더 어때요?", "\uEC32", "주문했어요", 30, Order);
    }

    public void Order()
    {
        Look();
        var now = DateTime.UtcNow;
        Keep(Saved.Now.Visit?.Order(now) ?? Visit.Start(now, meter.Read(Power.BatteryWatts, Power.IsPluggedIn, now)));
        notice?.Close();
    }

    public void Leave()
    {
        Keep(null);
        notice?.Close();
        window?.Close();
    }

    public void ShowReceipt()
    {
        Look();
        if (Saved.Now.Visit is not { } visit) return;
        window?.Close();
        window = new(new Receipt(visit, DateTime.UtcNow), Leave);
        window.Show();
        window.Activate();
    }

    private static void Keep(Visit? visit) => Saved.Change(it => it with { Visit = visit });
}

using System.ComponentModel;
using System.Diagnostics;

namespace CafeMode;

/// 앱에서 여는 주소와 윈도우 설정 화면. 누를 때 열 뿐이다.
static class Links
{
    public const string Author = "MyKnow", Short = "github.com/MyKnow/cafe-mode", Home = "https://" + Short;
    /// 후원 방법이 바뀌어도 앱을 고치지 않도록 README의 안내로 보낸다.
    public const string Coffee = Home + "#%EC%BB%A4%ED%94%BC-%EC%82%AC-%EC%A3%BC%EA%B8%B0";
    public const string CameraSettings = "ms-settings:privacy-webcam", StartupSettings = "ms-settings:startupapps";

    public static void Open(string address)
    {
        // 열 프로그램이 없는 컴퓨터도 있다.
        try { Process.Start(new ProcessStartInfo(address) { UseShellExecute = true }); } catch (Win32Exception) { }
    }
}

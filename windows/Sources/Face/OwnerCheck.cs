using System.Windows;
using System.Windows.Interop;
using Windows.Security.Credentials.UI;

namespace CafeMode;

/// 얼굴을 등록하기 전에 주인인지 묻는다. 다른 사람이 자기 얼굴을 등록하면 안 되기 때문이다.
static class OwnerCheck
{
    /// 윈도우의 확인 창(Windows Hello)을 띄운다. 그 창을 쓸 수 없는 컴퓨터이면 null이다.
    public static async Task<bool?> Ask(Window window)
    {
        try
        {
            if (await UserConsentVerifier.CheckAvailabilityAsync() != UserConsentVerifierAvailability.Available) return null;
            return await UserConsentVerifierInterop.RequestVerificationForWindowAsync(
                new WindowInteropHelper(window).EnsureHandle(), "얼굴을 등록하려고 해요") switch
            {
                UserConsentVerificationResult.Verified => true,
                UserConsentVerificationResult.Canceled or UserConsentVerificationResult.RetriesExhausted => false,
                _ => null,
            };
        }
        catch (Exception) { return null; }
    }
}

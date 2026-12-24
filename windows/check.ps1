# 앱을 점검용으로 만들고 진짜로 켜서 점검한다. 화면을 덮거나 잠그고 설정도 바꾸므로, 쓰는 컴퓨터가 아니라 GitHub의 컴퓨터나 가상 컴퓨터에서 돌린다.
# 사용법: ./check.ps1 'facts windows enroll' 결과폴더 [-Dark] [-Scale 2]
# 점검의 종류는 Sources/Check/SelfCheck.cs에 있다. Scale은 권장 배율에서 몇 단계를 키울지이다.
param([string]$Kinds, [string]$Out, [switch]$Dark, [int]$Scale)
[Console]::OutputEncoding = [Text.UTF8Encoding]::new()
# 윈도우 사용자 이름이 한글이면 앱도 이런 폴더에 놓인다.
$folder = "$env:TEMP/카페 모드"
# global.json은 서 있는 폴더에서부터 찾는다.
Push-Location $PSScriptRoot
dotnet build Sources -c Release -p:Check=true --nologo -o $folder
Pop-Location
if ($LASTEXITCODE) { exit 1 }

# ── 사람이 쓰는 컴퓨터처럼 맞추기 ──

Add-Type -Namespace Win32 -Name Ui -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SystemParametersInfo(int action, int number, IntPtr value, uint flags);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeout(IntPtr window, uint message, IntPtr what, string more, uint how, uint wait, out IntPtr answer);
'@
# 첫 안내 창과, WSL을 깔라며 아무 때나 뜨는 창을 막는다. (windows-11-arm)
reg add HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE /v DisablePrivacyExperience /t REG_DWORD /d 1 /f | Out-Null
reg add 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wsl.exe' /v Debugger /d systray.exe /f | Out-Null
Stop-Process -Name UserOOBEBroker, WWAHost, wsl -Force -ErrorAction SilentlyContinue
if (Get-Command Set-DisplayResolution -ErrorAction SilentlyContinue) { Set-DisplayResolution -Width 1920 -Height 1080 -Force }
# 서버에서는 움직임이 꺼져 있다. (SPI_SETCLIENTAREAANIMATION)
[void][Win32.Ui]::SystemParametersInfo(0x1043, 0, 1, 3)
# 문서에는 없지만 설정 앱이 배율을 바꿀 때 쓰는 번호이다. (SPI_SETLOGICALDPIOVERRIDE)
[void][Win32.Ui]::SystemParametersInfo(0x9F, $Scale, 0, 1)
foreach ($name in 'AppsUseLightTheme', 'SystemUsesLightTheme') {
  reg add HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize /v $name /t REG_DWORD /d ($Dark ? 0 : 1) /f | Out-Null
}
$answer = [IntPtr]::Zero
[void][Win32.Ui]::SendMessageTimeout(0xFFFF, 0x1A, 0, 'ImmersiveColorSet', 2, 1000, [ref]$answer)
# 열려 있는 시작 메뉴와 창을 치운다.
(New-Object -ComObject WScript.Shell).SendKeys('{ESC}')
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep 2

# ── 켜 보기 ──

$bad = @()
# WebView2가 깔린 곳을 적어 두는 자리. plain에서는 이것을 숨겨서 WebView2가 없는 컴퓨터처럼 꾸민다.
$webView = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\ClientState\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
foreach ($kind in -split $Kinds) {
  if ($kind -eq 'plain') { Rename-ItemProperty $webView EBWebView hidden }
  Remove-Item "$Out/$kind.txt" -ErrorAction SilentlyContinue
  $began = Get-Date
  $run = Start-Process "$folder/CafeMode.exe" -ArgumentList '--selfcheck', $kind, $Out -PassThru
  $null = $run.Handle
  if (-not $run.WaitForExit(120000)) { $run.Kill($true); $run.WaitForExit(); "$kind 멈춤" }
  if ($kind -eq 'plain') { Rename-ItemProperty $webView hidden EBWebView }
  "::group::$kind ($([int]((Get-Date) - $began).TotalSeconds)초, 끝난 값 $($run.ExitCode))"
  $lines = Get-Content "$Out/$kind.txt" -ErrorAction SilentlyContinue
  $lines
  if ($run.ExitCode -lt 0 -or $run.ExitCode -gt 200) {
    Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = '.NET Runtime', 'Application Error'; StartTime = $began } -ErrorAction SilentlyContinue | ForEach-Object Message
  }
  "::endgroup::"
  # 하나도 확인하지 못했으면 통과가 아니다.
  if ($run.ExitCode -or -not ($lines -match '^ok')) { $bad += $kind }
  # 아이콘이 ^ 안에 숨지 않게 한다. 한 번 켠 뒤에야 정할 수 있다.
  Get-ChildItem 'HKCU:\Control Panel\NotifyIconSettings' -ErrorAction SilentlyContinue |
    Where-Object { (Get-ItemProperty $_.PSPath).ExecutablePath -like '*CafeMode.exe' } |
    ForEach-Object { New-ItemProperty $_.PSPath -Name IsPromoted -Value 1 -PropertyType DWord -Force | Out-Null }
}
if ($bad) { "안 된 점검: $bad"; exit 1 }
exit 0

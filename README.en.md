# Cafe Mode ☕️

**Leave your seat, and your laptop starts staring at passers-by.**

![Two white dot eyes on a black screen following a passer-by](docs/away.gif)

A small app for people who work from cafes, for Mac and Windows (beta). The app itself is in Korean for now.

- **Away screen:** press **자리 비우기** (Away) in the panel when you get up. It covers the display and opens with your face when you return. The face on it follows whoever walks past.
- **Earphone guard:** keeps the built-in speakers muted while you wear earphones, so nothing blares out if they disconnect.
- **Cafe receipt:** a drink timer, plus roughly what your electricity cost the cafe.
- **Fan alert (Mac only):** tells you when the fans get loud, which you cannot hear with noise cancelling on, and can slow down the program behind it.

<img src="docs/faces.png" alt="One hundred faces in ten styles: dots, cafe friends, eyes only, shapes, animals, neon signs, chalk doodles, pixels, text faces and gadgets">

Pick from **100 faces** in ten styles, or let it surprise you every time.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/panel-dark.png">
  <img src="docs/panel-light.png" alt="Left: the menu bar panel. Right: alerts for loud fans, dropped AirPods and a two-hour-old drink">
</picture>

The Mac app: its menu bar panel, and the alerts for loud fans, dropped AirPods and a two-hour-old drink. The numbers and app names are made up for the picture.

## What works on which laptop

✅ confirmed on a real laptop · 🟡 built in, but not yet confirmed on a real laptop · ➖ not available

| Feature | MacBook Pro | MacBook Air | MacBook Neo | Windows laptop (beta) |
|---|---|---|---|---|
| Watches passers-by | ✅ | 🟡 | 🟡 | 🟡 only when it sees a face |
| Opens with your face | ✅ | 🟡 | 🟡 | 🟡 |
| Opens with a fingerprint on the away screen | ✅ | 🟡 | 🟡 models with Touch ID | ➖ lock screen only |
| Earphone guard | ✅ | 🟡 | 🟡 | 🟡 |
| Drink reminder | ✅ | 🟡 | 🟡 | 🟡 |
| Electricity on the receipt | ✅ | 🟡 | 🟡 | 🟡 estimated from the battery |
| Fan alert | ✅ | ➖ no fan | ➖ no fan | ➖ |

The MacBook columns mean models with Apple chips. Every ✅ comes from one M5 Pro MacBook Pro. It has not been run on an Intel MacBook.

| OS | Supported | Tested on |
|---|---|---|
| macOS 27 | Yes | A real MacBook Pro |
| macOS 15, 26 | Yes | Virtual Macs only, without a camera, fans or a battery |
| macOS 14 (from 14.5) | Probably | Not run yet |
| Windows 11 (Intel, AMD) | Beta | Virtual machines only, with a fake camera and earphones |
| Windows 11 (ARM) | Beta | Virtual machines only; locking and earphones not tested |
| Windows 10, macOS 13 or earlier | No | |

## Privacy

The app never connects to the internet, and camera images are never saved. On Windows, the Edge component that draws the screen may contact Microsoft on its own, but it never receives camera images or faces. If you enroll your face, it stays on this laptop, as numbers rather than a photo. The app is a cover, not a lock: a photo of you or a close look-alike may open it, so lock the laptop if it holds anything important.

## Install

Download it from [Releases](https://github.com/MyKnow/cafe-mode/releases/latest). On first launch a guide opens and a coffee cup icon appears. Click it for the panel. If you cannot see the icon, open the app again.

| Laptop | File |
|---|---|
| Mac | `CafeMode-<version>.dmg` |
| Windows 11 (Intel, AMD) | `CafeMode-<version>-win-x64.zip` |
| Windows 11 (ARM) | `CafeMode-<version>-win-arm64.zip` |

The app never goes online, so it cannot tell you about new versions. Download the new one and replace the old one; your settings and enrolled face stay.

### Mac

Requires macOS 14.5 or later. Open the file, drag the app into Applications, and open it from there. The icon is in the menu bar.

So far it has been used on only one real Mac, an M5 Pro MacBook Pro with macOS 27.3. On macOS 15 and 26 it was tested only on virtual Macs, which have no camera, fans or battery, and it has not been tried on macOS 14 yet.

### Windows (beta)

**The Windows version is in beta. It has not been used on a real Windows laptop yet**, only on virtual machines with a fake camera and fake earphones. Please open an issue if something looks wrong.

Unzip it, move the `CafeMode` folder where you want to keep it, and open `CafeMode.exe` inside. The app is not signed yet, so Windows may show "Windows protected your PC". Choose **More info**, then **Run anyway**, or build it yourself as shown below. The icon is at the right end of the taskbar, maybe behind the ^ button.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/windows-dark.png">
  <img src="docs/windows-light.png" alt="Left: the taskbar panel on Windows. Right: alerts for dropped AirPods and a two-hour-old drink">
</picture>

### Build it yourself

On a Mac with Xcode 16 or later:

```bash
git clone https://github.com/MyKnow/cafe-mode.git
cd cafe-mode
./mac/build.sh
open CafeMode.app
```

On Windows with Git and the .NET 10 SDK (`winget install Microsoft.DotNet.SDK.10`, then open a new terminal):

```powershell
git clone https://github.com/MyKnow/cafe-mode.git
cd cafe-mode
dotnet publish windows/Sources -c Release -o CafeMode
.\CafeMode\CafeMode.exe
```

More details are in [docs/details.md](docs/details.md), in Korean.

## Buy me a coffee

If it saved you from one awkward moment, [buy me a coffee](https://github.com/sponsors/MyKnow). A star helps too.

Made by [MyKnow](https://github.com/MyKnow). [MIT License](LICENSE). The face models in the Windows version were published by OpenCV and have their own licenses in [windows/Models](windows/Models).

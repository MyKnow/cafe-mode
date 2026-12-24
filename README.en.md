# Cafe Mode ☕️

**Leave your seat, and your MacBook starts staring at passers-by.**

![Coffee cup eyes following a passer-by](docs/away.gif)

A menu bar app for people who work from cafes. The app itself is in Korean for now.

- **Away screen:** covers the display when you leave and opens with your face when you return. Coffee cup eyes follow whoever walks past.
- **Fan alert:** tells you when the fans get loud, which you cannot hear with noise cancelling on, and can slow down the program behind it.
- **Earphone guard:** keeps the built-in speakers muted while you wear earphones, so nothing blares out if they disconnect.
- **Cafe receipt:** a drink timer, plus what your electricity actually cost the cafe.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/panel-dark.png">
  <img src="docs/panel-light.png" alt="Left: the menu bar panel. Right: alerts for loud fans, dropped AirPods and a two-hour-old drink">
</picture>

The menu bar panel, and the alerts for loud fans, dropped AirPods and a two-hour-old drink. The numbers and app names are made up for the picture.

The app never connects to the internet, and camera images are never saved. It is a cover, not a lock: a photo of you or a close look-alike may open it.

## Install

Requires macOS 14 or later and Xcode. Tested only on one M5 Pro MacBook Pro with macOS 27.3.

```bash
git clone https://github.com/MyKnow/cafe-mode.git
cd cafe-mode
./mac/build.sh
open CafeMode.app
```

## Buy me a coffee

If it saved you from one awkward moment, [buy me a coffee](https://github.com/sponsors/MyKnow). A star helps too.

Made by [MyKnow](https://github.com/MyKnow). [MIT License](LICENSE)

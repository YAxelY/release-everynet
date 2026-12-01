<p align="center"><img src="everynet.png" width="96" alt="everynet icon"></p>

# everynet

Use your Android phone's internet on your computer, through **EveryProxy** or **PdaNet+**
on the phone. One window, one Connect button, and nothing left behind when you stop.

This repository holds the downloads only.

## Download

Get the latest version from the [releases page](https://github.com/YAxelY/release-everynet/releases/latest).

| Your computer | File | How |
|---|---|---|
| Windows 10 or 11 | `everynet-<version>-windows-x64-setup.exe` | Double-click, then Next, Install, Finish |
| Windows, without a setup program | `everynet-<version>-windows-x64.zip` | Unzip, then run `install.cmd`, or just `everynet-gui.exe` |

Or install with one line, which downloads the latest release and checks it first:

```powershell
irm https://raw.githubusercontent.com/YAxelY/release-everynet/main/install.ps1 | iex
```

Installing needs no administrator rights. Windows may warn about an unknown publisher,
because the app isn't code-signed: choose **More info**, then **Run anyway**. Each release
lists a SHA-256 checksum beside every file.

## How to use it

1. On the phone, open **EveryProxy** and turn its proxy on (or open **PdaNet+**).
2. Connect your computer to the phone's hotspot.
3. Open **everynet** and press **Connect**.

It finds the phone app by itself. Two modes:

- **All apps:** every program uses the phone. Windows asks for approval, because it adds a
  temporary network adapter that disappears when you stop, even after a crash.
- **Browsers and desktop apps:** only changes your proxy setting, with nothing to approve.
  Your original setting comes back when you stop.

## Good to know

- Phone proxies carry TCP only. Websites and most apps work. Games and voice or video calls
  use UDP, so they need a VPN that connects over TCP, running on top of All apps mode.
- If the phone's connection drops for a moment, everynet waits for it instead of cutting
  you off. If the phone goes away, your normal network is put back.
- `everynet diagnose` checks each step for 3 minutes and says which one is slow, changing
  nothing.

## Remove it

Settings > Apps > everynet > Uninstall. Your log and remembered choices stay in
`%LOCALAPPDATA%\everynet`; delete that folder too if you want them gone.

## Licence

everynet is [MIT licensed](LICENSE). Its icons come from the Yaru icon theme and are
licensed CC BY-SA 4.0, see [ICONS-LICENSE.md](ICONS-LICENSE.md).

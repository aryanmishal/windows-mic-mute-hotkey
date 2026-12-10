# Toggle Microphone

**Mute, unmute or toggle your Windows microphone with a global hotkey, with a clean on-screen indicator that looks like the built-in Windows volume popup.**

Windows has no built-in shortcut for muting your microphone. Toggle Microphone fixes that: press a key combination from anywhere, in any app, and your default microphone is muted or unmuted instantly.

<!-- Add a screenshot or a short GIF of the flyout here, for example: -->
<!-- ![Toggle Microphone flyout](docs/flyout.gif) -->

## Features

- **Three global hotkeys:** mute, unmute and toggle. All of them are fully customisable.
- **Windows-style flyout:** a dark rounded popup that slides in from the taskbar and slides back out, just like the Windows volume popup.
- **Taskbar aware:** follows your taskbar wherever it is (bottom, top, left or right), and works with an auto-hidden taskbar and multiple monitors. The popup appears on the monitor you are working on.
- **Mutes the right microphone:** acts on your default recording device, including the "communications" device used by Teams, Discord and similar apps.
- **Start with Windows:** one setting in `config.ini`, no UAC prompt at every sign-in.
- **Optional mute on startup:** always start the day with a muted microphone.
- **Optional administrator mode:** makes the hotkeys work even while an elevated program (Task Manager, installers) is in front.
- **Lightweight:** no installer, no background services, no network access.

## Requirements

- Windows 11 (recommended) or Windows 10.
  On Windows 10 the popup has square corners and uses the *Segoe MDL2 Assets* icon font instead of *Segoe Fluent Icons*.
- Nothing else for the `.exe` version. To run the script version you need [AutoHotkey v2](https://www.autohotkey.com/).

## Installation

### Option 1: the `.exe` (easiest)

1. Download the latest `ToggleMicrophone-vX.Y.Z.zip` from the [**Releases**](../../releases) page.
2. Extract it to a folder you can write to, for example `C:\Users\<you>\Tools\ToggleMicrophone`.
   Avoid `C:\Program Files`, because you would need administrator rights to edit `config.ini` there.
3. Keep `ToggleMicrophone.exe` and `config.ini` **in the same folder**.
4. Double-click `ToggleMicrophone.exe`. A microphone icon appears in the system tray and the hotkeys are active.

> **Windows SmartScreen or your antivirus shows a warning?**
> This is common for small open-source programs that are not code-signed, especially ones made with AutoHotkey.
> The complete source code is in this repository, and every release lists a SHA-256 checksum so you can verify your download (see [Verify your download](#verify-your-download)).
> If you prefer, you can run the script directly (Option 2) or build the `.exe` yourself (see [Building from source](#building-from-source)).

### Option 2: run the script

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Download `Toggle_Microphone.ahk` and `config.ini` into the same folder.
3. Double-click `Toggle_Microphone.ahk`.

## Usage

Default hotkeys:

| Action | Default hotkey | What it does |
| --- | --- | --- |
| Mute | `Ctrl` + `Win` + `Shift` + `F8` | Mutes the microphone (stays muted if it already is) |
| Toggle | `Ctrl` + `Win` + `Shift` + `F9` | Switches between muted and unmuted |
| Unmute | `Ctrl` + `Win` + `Shift` + `F10` | Unmutes the microphone (stays unmuted if it already is) |

After each action the flyout shows the new state: a microphone icon when it is **on**, and a crossed-out microphone when it is **muted**.

### Tray menu

Right-click the tray icon for:

- **Open config.ini**: opens the settings file in Notepad.
- **Reload (apply config changes)**: re-reads `config.ini` without restarting Windows.
- **Exit**: closes the program.

## Configuration

All settings live in `config.ini`, next to the program. The file is fully commented, so open it in any text editor and read the description above each option. After saving your changes, choose **Reload** from the tray menu.

| Section | Setting | Default | Description |
| --- | --- | --- | --- |
| `[Hotkeys]` | `MuteHotkey` | `^#+F8` | Hotkey that mutes the microphone. Leave empty to disable. |
| `[Hotkeys]` | `UnmuteHotkey` | `^#+F10` | Hotkey that unmutes the microphone. Leave empty to disable. |
| `[Hotkeys]` | `ToggleHotkey` | `^#+F9` | Hotkey that switches between muted and unmuted. Leave empty to disable. |
| `[General]` | `StartWithWindows` | `false` | `true` starts the program automatically when you sign in to Windows (by creating a Task Scheduler task). `false` does not, and removes the task if it exists. |
| `[General]` | `MuteOnStartup` | `true` | `true` silently mutes the microphone every time the program starts. `false` leaves the microphone untouched. |
| `[General]` | `RunAsAdmin` | `false` | `true` runs the program with administrator rights so the hotkeys also work in elevated windows. `false` runs it with normal rights and never shows a UAC prompt. |

### Hotkey syntax

| Symbol | Key |
| --- | --- |
| `^` | `Ctrl` |
| `!` | `Alt` |
| `+` | `Shift` |
| `#` | `Windows` key |

Put the modifiers first, followed by a single main key. For example `^!m` means `Ctrl` + `Alt` + `M`, and `#F9` means `Win` + `F9`. See the [AutoHotkey key list](https://www.autohotkey.com/docs/v2/KeyList.htm) for every key name.
If a hotkey in `config.ini` is invalid, the program tells you at startup and skips it.

### Do I need administrator rights?

Usually not. Muting the microphone works with normal rights.

The only reason to enable `RunAsAdmin` is this: Windows does not let a normal program see key presses made while an **administrator** program has the focus (Task Manager, some installers, some games' launchers). In those windows the hotkeys would do nothing, unless Toggle Microphone is also running as administrator.

### Start with Windows

Set `StartWithWindows=true` and start the program once. It creates a scheduled task named `ToggleMicrophone` that launches it about 10 seconds after you sign in. A scheduled task is used instead of the Startup folder because it can start the program with administrator rights without a UAC prompt at every sign-in.

Set it back to `false` to remove the task. If you move the program to another folder, run it once from the new location and the task is updated automatically. You can also see or remove the task manually in **Task Scheduler**.

## How the flyout behaves

- **Taskbar visible:** the flyout slides out from behind the taskbar, rests just above it, and slides back after about two seconds.
- **Taskbar set to auto-hide:** the flyout rests where it would sit if the taskbar were visible, so it never collides with the taskbar when you hover over it. It slides in from the edge of the screen.
- **Taskbar on another edge** (left, right or top): the flyout slides in from that edge instead.
- **Multiple monitors:** it appears on the monitor that contains your active window.

## Troubleshooting

**The hotkey does nothing in some programs.**
The program in front is probably running as administrator. Set `RunAsAdmin=true` and reload.

**Nothing happens at all.**
Make sure the program is running (look for the tray icon) and that no other program already uses the same hotkey. Try a different combination in `config.ini`.

**A hotkey "is not valid" message appears at startup.**
There is a typo in `config.ini`. Check the [hotkey syntax](#hotkey-syntax).

**My microphone is muted after I start the program.**
That is the `MuteOnStartup` setting. Set `MuteOnStartup=false` if you do not want it.

**"Microphone not available" message.**
Windows has no active recording device, or another program has taken exclusive control of it. Check **Settings > System > Sound > Input**.

**The flyout does not show over a full-screen game or video.**
Some full-screen programs draw above all other windows. The mute still works.

**Start with Windows does not work.**
Run the program once as administrator and check the setting again. You can also look for the `ToggleMicrophone` task in Task Scheduler.

**I changed `config.ini` and nothing changed.**
Choose **Reload (apply config changes)** from the tray menu.

## Privacy and security

- Toggle Microphone makes **no network connections** and collects **no data**.
- It only changes the mute state of your microphone.
- If you enable `StartWithWindows`, it creates one scheduled task in Windows Task Scheduler, and nothing else on your system.
- The source code is a single readable script, so you can check it yourself.

## Verify your download

Each release lists a SHA-256 checksum. To check your file, open PowerShell in the folder with the download and run:

```powershell
Get-FileHash .\ToggleMicrophone-vX.Y.Z.zip -Algorithm SHA256
```

The result must match the checksum shown on the release page.

## Building from source

1. Install [AutoHotkey v2](https://www.autohotkey.com/). It includes the **Ahk2Exe** compiler.
2. Right-click `Toggle_Microphone.ahk` and choose **Compile Script**, or open **Ahk2Exe** from the Start menu.
3. In Ahk2Exe, pick the script as the *Source*, choose where to save the `.exe`, select the **v2.x 64-bit** base file, and click **Convert**.
4. Put the `.exe` and `config.ini` in the same folder.

Command line:

```powershell
& "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe" /in "Toggle_Microphone.ahk" /out "ToggleMicrophone.exe" /base "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
```

The version number, description and copyright of the `.exe` come from the `;@Ahk2Exe-` lines at the top of the script. Do not compress the `.exe` with UPX or MPRESS: it makes antivirus false positives more likely.

## Contributing

Bug reports and ideas are welcome. Please [open an issue](../../issues) and include your Windows version and what you expected to happen. Pull requests are welcome too; for larger changes, please open an issue first so we can talk about it.

## License

Released under the [MIT License](LICENSE). Copyright (c) 2026 Aryan Mishal.

## Acknowledgements

Built with [AutoHotkey v2](https://www.autohotkey.com/). Toggle Microphone is an independent project and is not affiliated with or endorsed by Microsoft.
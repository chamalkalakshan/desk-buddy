# desk-buddy

A small interactive creature that lives on your desktop, for [Quickshell](https://quickshell.org).
It runs on **niri**, **KDE Plasma 6** and **Hyprland**: one install that works out which desktop is
running when it starts.

This is the buddy from [desk-widgets](https://github.com/chamalkalakshan/desk-widgets) on its own,
without the widget cards.

| | |
|---|---|
| ![The buddy saying a line in its dialog box](docs/buddy-talking.png) | ![The buddy waving hello](docs/buddy-hello.png) |

## What it does

- **It talks** in a little game-style dialog box that types each line out: cute lines, silly lines,
  Arch Linux jokes, and what your computer is up to. It never repeats a line soon, even after a
  restart.
- **It reacts.** Hover and it perks up with hearts, click and it hops and says something, rub the
  mouse over it to pet it, hold the button to squish it, scroll to spin it, right-click and it gets
  shy, click it too often and it gets dizzy.
- **It has poses.** It tilts its head when curious, gets a laptop out while the CPU is busy, peeks
  over the screen edge before climbing out, waves hello, and walks to its corner to sleep.
- **It has moods.** It sweats when the CPU is hot, looks sad on low battery, and sleeps late at
  night or when left alone for a while.
- **It stays out of the way.** It comes out about 2.5 seconds after you reach an empty desktop and
  leaves when a window opens. Next to a single window that leaves the left part of the screen free,
  it parks beside that window and stays calm. When CPU, memory, GPU or temperature run high, it
  steps aside until things calm down.
- **It saves power.** It only breathes while something is going on, and its system readings only run
  while it is out. On a laptop its energy follows the power profile: power saver = asleep,
  balanced = calm, performance = lively.
- **It matches your colours:** Noctalia's wallpaper palette on niri, your Plasma colour scheme on
  KDE, Caelestia's scheme on Hyprland.

## Desktops

| | niri | KDE Plasma 6 | Hyprland |
|---|---|---|---|
| Empty desktop / lone window | `niri msg` + event stream | KWin script (`helpers/kwin/desk-buddy.js`) | `hyprctl` + events |
| Screen lock | Noctalia hooks | screen saver D-Bus signal | `helpers/lock-notify` |
| Colours | Noctalia (`helpers/noctalia-colors`) | `~/.config/kdeglobals` | Caelestia |
| Eyes follow the mouse | no (niri doesn't report it) | no | yes |
| Stands on | the screen edge | the bottom panel | Caelestia's border |

## Requirements

- [Quickshell](https://quickshell.org), built against your current Qt version
- Fonts: Material Symbols Rounded and Rubik
- Optional: `nvidia-smi` (GPU power), power-profiles-daemon (laptop pacing)
- **niri:** [Noctalia](https://github.com/noctalia-dev/noctalia) for colours and lock hooks
- **KDE Plasma 6:** Python 3 with `dbus-python` and PyGObject (`python-dbus`, `python-gobject`)
- **Hyprland:** [Caelestia shell](https://github.com/caelestia-dots/shell) for colours; `gcc`,
  `wayland-scanner` and the Wayland client headers to build the lock helper

## Install

```sh
git clone https://github.com/chamalkalakshan/desk-buddy ~/.config/quickshell/desk-buddy
```

### niri + Noctalia

In `~/.config/niri/config.kdl`:

```kdl
spawn-sh-at-startup "echo unlocked > ~/.local/state/desk-buddy/lock-state; qs -c desk-buddy"
spawn-sh-at-startup "sleep 3; ~/.config/quickshell/desk-buddy/helpers/noctalia-colors"
```

In Noctalia's settings (`~/.local/state/noctalia/settings.toml`):

```toml
[hooks]
colors_changed = [ "~/.config/quickshell/desk-buddy/helpers/noctalia-colors" ]
session_locked = [ "echo locked > ~/.local/state/desk-buddy/lock-state" ]
session_unlocked = [ "echo unlocked > ~/.local/state/desk-buddy/lock-state" ]
```

### KDE Plasma 6

Add `qs -c desk-buddy` to System Settings → Autostart (as a login script or application). The buddy
starts `helpers/kwin-watch` by itself; that loads the KWin script and unloads it again when the
buddy stops. To check the script is loaded:
`qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded desk-buddy`.

### Hyprland + Caelestia

```sh
~/.config/quickshell/desk-buddy/helpers/build.sh
```

and add `exec-once = qs -c desk-buddy` to your Hyprland config.

## Settings

Settings are the `readonly property` lines at the top of `Pet.qml`. Restart the buddy after a
change. Try them out with `DESK_BUDDY_PREVIEW=1 qs -c desk-buddy`, which shows it above windows.

| Setting | Default | Meaning |
|---|---|---|
| `enabled` | `true` | turn the buddy off without removing it |
| `size` | `1.45` | buddy size; `1` is the original size |
| `onlyOnEmptyWorkspace` | `true` | `false` keeps the buddy on the desktop all the time |
| `trickEverySec` | `5` | seconds between tricks (plus up to 4) |
| `trickEverySecEmpty` | `2` | the same on an empty desktop |
| `trickEverySecBeside` | `12` | the same beside a lone window |
| `sleepAfterIdleMin` | `10` | idle minutes before it sleeps |
| `paceByPowerProfile` | `true` | laptops: energy follows the power profile |
| `stepAsideWhenBusy` | `true` | leave while the computer is working hard |
| `nightFrom`, `nightTo` | `1`, `6` | hours between which it sleeps |

It keeps its position, the lines it said and the lock state in `~/.local/state/desk-buddy/`.

## Files

| Path | Purpose |
|---|---|
| `shell.qml` | detects the desktop, reads colours and system values, hosts the buddy |
| `Pet.qml` | the buddy |
| `helpers/kwin-watch` | KDE: loads the KWin script, reports windows and lock state, writes Plasma colours |
| `helpers/kwin/desk-buddy.js` | KDE: KWin script that reports windows on the current desktop |
| `helpers/noctalia-colors` | niri: writes Noctalia's wallpaper palette for the buddy |
| `helpers/lock-notify.c`, `helpers/build.sh` | Hyprland: tells the buddy when the screen locks |

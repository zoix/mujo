# CLI reference

Every command has `--help` and `--json`; every command that changes something
has `--dry-run`.

| Command | Does | Needs |
| --- | --- | --- |
| `mujo status` | One snapshot of everything below | nothing (missing parts are `null`) |
| `mujo audio` | Volume, mute, default output and input | PipeWire (`wpctl`, `pw-dump`) |
| `mujo net` | Wi-Fi status, scan, connect, forget, radio; `net tui` | NetworkManager (`nmcli`) |
| `mujo bt` | Bluetooth status and power; `bt tui` opens bluetui | `bluetoothctl` |
| `mujo display` | Brightness; night light; screen scale | `brightnessctl`; Hyprland + `hyprsunset` |
| `mujo theme` | Build, check, accent, reduce-motion | nothing |
| `mujo wall` | Set or cycle the wallpaper | nothing |
| `mujo dnd` | Do not disturb for notifications | nothing |
| `mujo notify` | `open`: go to the app of the newest notification; `clear`: dismiss all | the interface |
| `mujo power` | lock, suspend, logout, reboot, shutdown | `systemctl`; lock needs the UI |
| `mujo shot` | Region, window or screen screenshot | Wayland (`grim`, `slurp`, `wl-copy`) |
| `mujo clip` | Clipboard history picker; `clip list`, `clip clear` | `cliphist`; picking needs Wayland |
| `mujo launch` | Application launcher; `launch list`, `launch run` | `fzf`; starting needs Wayland |
| `mujo menu` | System menu over every command | `fzf` |
| `mujo keys` | Keybinding cheat sheet; `keys tui` | Hyprland |
| `mujo log` / `undo` | Action journal | nothing |
| `mujo pkg` | Search, install and remove packages with fzf | `pacman`, `sudo`; `yay` or `paru` for the AUR |
| `mujo sys` | Processor, memory, temperature, disk, uptime | nothing |
| `mujo time` | Time zone; `time auto` keeps it right while travelling | `timedatectl`; `curl` for the lookup |
| `mujo services` | Background services you enabled (Docker, Tailscale, ...) and their state | `systemctl` |
| `mujo doctor` | Check packages, links, theme, services, session | nothing |
| `mujo update` | Update mujo (git) and the system (pacman), with a summary; snapshots and rollback | `git`; `pacman` and `sudo`; `snapper` for snapshots |
| `mujo uninstall` | Remove mujo's links and restore the backups | `sudo` for the `/etc` part |

A command whose "Needs" are missing exits with code 3 and says what is missing.

## Contract

**Global flags**, accepted anywhere on the line (`--` ends flag parsing):

| Flag | Effect |
| --- | --- |
| `--json` | Print exactly one JSON object on stdout |
| `--dry-run` | Print what would change (as a diff); change and record nothing |
| `--yes`, `-y` | Confirm an action that cannot be undone |
| `--window` | Open the command in a floating terminal; again closes it (needs Wayland) |
| `--help`, `-h` | Help for the command |

**Exit codes:** 0 ok, 1 failure, 2 usage error, 3 unsupported environment
(missing dependency, or a command that needs Wayland run without it).

**JSON envelope** (`schema_version` 1):

```json
{"schema_version": 1, "ok": true, "command": "theme accent", "dry_run": false, "data": { }}
{"schema_version": 1, "ok": false, "command": "theme accent", "error": {"code": 2, "message": "..."}}
```

Warnings go to stderr in both modes. Human error messages go to stderr.

## Journal entry

One per line in `~/.local/state/mujo/journal.jsonl`:

```json
{
  "schema_version": 1,
  "id": "20261114T094622Z-3df5",
  "time": "2026-11-14T09:46:22Z",
  "command": ["theme", "accent", "blue"],
  "summary": "theme accent: mauve -> blue",
  "before": {"accent": "mauve"},
  "after": {"accent": "blue"},
  "undo": ["theme", "accent", "mauve"],
  "reversible": true,
  "undo_of": null
}
```

## State-changing commands

Volume, mute, device, brightness, night light, Wi-Fi, Bluetooth power and
wallpaper changes all run the same way and return the same `data`:

```json
{"journal_id": "20261114T163855Z-4662", "changed": true,
 "before": {"volume": 40}, "after": {"volume": 45}}
```

- Nothing to change: `changed` is `false`, `journal_id` is `null`, nothing is journaled.
- `--dry-run`: prints a diff of `before` and `after`, `journal_id` is `null`.
- Otherwise the change is applied and journaled, and `mujo undo` reverts it.

Without a value the same subcommand only reports the current state.

## Interactive commands

`launch`, `menu`, `clip`, `wall pick`, `net tui`, `keys tui`, `bt tui` and `audio tui` need a terminal
(exit 3 without one) and have no `--json` form (exit 2). With `--window` they
open in a floating Ghostty window with the class `mujo.tui.<command>`; running
the same command again closes that window, so one key toggles it. Four of
them have a panel in the Quickshell UI, which `--window` uses instead while
the UI runs: `launch`, `menu`, `wall pick`, `clip`, `keys tui`, `net tui`,
`power` (the power menu) and `sys` (the dashboard). `bt tui` and `audio tui`
are full terminal programs (bluetui, wiremix) and stay in a terminal. Each has a
non-interactive sibling for scripts: `launch list`, `menu list`, `clip list`,
`net scan`, `keys`, `bt`.

## mujo status

`data`: `{audio, network, bluetooth, display, theme, wallpaper, battery, session}`.
Each of the first four has the shape of its own command's status below, or is
`null` when it cannot be read here. `theme` is `{accent, reduce_motion}`,
`wallpaper` a path or `null`, `battery` `{name, percent, status}` or `null`,
`session` `{wayland, hyprland, type}`.

## mujo audio

| Subcommand | Mutates | Notes |
| --- | --- | --- |
| `status` (default) | no | Levels and devices |
| `volume [N\|+N\|-N] [--input] [--muted on\|off]` | yes | Percent, clamped to 0-100. Raising the volume unmutes; `--muted` sets mute in the same step |
| `mute [on\|off\|toggle] [--input]` | yes | Without a word: toggle |
| `output [ID\|NAME]`, `input [ID\|NAME]` | yes | Without an argument: list |
| `tui` | - | The wiremix mixer |

`--input` targets the default microphone. Status `data`:

```json
{"output": {"volume": 40, "muted": false, "device": "Speaker"},
 "input": {"volume": 100, "muted": false, "device": "Microphone"},
 "outputs": [{"id": 54, "name": "alsa_output...", "description": "Speaker", "default": true}],
 "inputs": []}
```

`volume` and `mute` without a value: `{"volume": 40, "muted": false}`.
`output`/`input` without an argument: `{"devices": [...]}`. State keys in
`before`/`after`: `volume` and `muted` (both, for a volume change), `device` (node name). Undo of a device
change uses the node name, which survives a restart; ids do not.

## mujo display

| Subcommand | Mutates | Notes |
| --- | --- | --- |
| `status` (default) | no | `{brightness: {device, percent} \| null, night: {on, temperature} \| null, scale: {monitor, scale, chosen, choices} \| null}` |
| `brightness [N\|+N\|-N]` | yes | Percent, clamped to 1-100. Without a value: `{device, percent}` |
| `night [on\|off\|toggle] [--temp K]` | yes | 1000-10000 K, default 4000; needs Hyprland |
| `scale [bigger\|smaller\|N\|reset] [--monitor NAME]` | yes | How big a screen draws everything; needs Hyprland. Without a value: `{monitor, scale, chosen, choices}` |

The night light is hyprsunset, started on first use. The temperature is kept
in `config.json` (`night_temperature`); whether it is on is not restored at
the next login.

`scale` acts on the screen with the focus unless `--monitor` names one.
`choices` are the scales from 1 to 3 at which that screen's resolution divides
into whole pixels; `bigger` and `smaller` step through them and a number picks
the nearest. The choice is kept in `config.json` (`display_scale`, by screen
name) and in `~/.local/state/mujo/scale.lua`, which `~/.config/hypr/scale.lua`
reads: it replaces the scale of that screen's line in `host.lua`, whose mode
and position stay. `reset` drops the choice. `chosen` tells whether there is
one. State keys in `before`/`after`: `monitor`, `scale`, `chosen`.
SUPER + = and SUPER + - are bound to `bigger` and `smaller`.

## mujo net

| Subcommand | Mutates | Notes |
| --- | --- | --- |
| `status` (default) | no | See below |
| `scan [--no-rescan]` | no | `{networks: [{ssid, signal, security, in_use, saved}]}`, one row per SSID |
| `connect SSID [--password-stdin]` | yes | Undo reconnects to the previous network (or disconnects) |
| `disconnect` | yes | Undo reconnects |
| `forget SSID` | yes | Needs `--yes`; not reversible |
| `wifi [on\|off\|toggle]` | yes | The radio. Without a word: `{wifi_enabled}` |
| `login [--print\|--force]` | - | Open the login page of a network that asks for one: `{connectivity, ssid, url, opened}` |
| `tui` | - | fzf picker |

Status `data`:

```json
{"wifi_enabled": true,
 "wifi": {"device": "wlan0", "ssid": "Home", "signal": 80, "ip4": "192.0.2.9/24"},
 "connectivity": "full",
 "connections": [{"device": "wlan0", "type": "wifi", "state": "connected", "connection": "Home"}]}
```

`connectivity` is NetworkManager's word: `full`, `portal` (the network
wants a login first), `limited`, `none` or `unknown`. When it turns to
`portal` the interface runs `mujo net login`, which opens the login page in
the browser. It also runs on `limited`, because a network that blocks
NetworkManager's own check looks like that; the command then looks for the
page itself and stays quiet when there is none. The Wi-Fi icon on the bar is amber until the login is done, and
a click on it opens the page again.

From the interface the result of `connect` is shown as a notification.
Passwords are never written to the journal. On a terminal `connect` lets
nmcli ask for the password; `--password-stdin` reads one line instead.

## mujo bt

`status` (default): `{powered, adapter, name, devices: [{address, name, connected}]}`
(paired devices). `power [on|off|toggle]` mutates; without a word it returns
`{powered}`. `tui` opens bluetui.

## mujo wall

| Subcommand | Mutates | Notes |
| --- | --- | --- |
| `status` (default) | no | `{wallpaper, directory, available}` |
| `list` | no | `{directory, current, images: [{path, name, thumb}]}`; `thumb` is `null` until indexed |
| `index` | no | Cache a thumbnail and the brightness and main colour of each image (`~/.cache/mujo/wallpapers`) |
| `pick` | - | With `--window` in the desktop: the thumbnail strip of the UI, which applies as you move. In a terminal: an fzf list with a preview of each image (drawn with the kitty graphics protocol, which Ghostty supports) |
| `set FILE` | yes | png, jpg, jpeg or webp |
| `next`, `prev` | yes | Cycle through the directory by name |
| `clear` | yes | No wallpaper |
| `dir [DIRECTORY]` | yes | Default `~/Pictures/Wallpapers`. Without an argument: `{directory}` |
| `clock [on\|off\|toggle]` | yes | A clock on the desktop, with bars that follow the music. Off by default |

The choice is stored in `config.json` (`wallpaper`, `wallpaper_dir`) and sent
to the UI (`wallpaper set PATH`), which draws it on every screen.

While `theme mode` is `auto`, a wallpaper change also sets the mode from the
image's mean brightness (ImageMagick; 55% or more is light). That step has
its own journal entry, marked not reversible, so `mujo undo` reverts the
wallpaper, and the mode follows it back.

## mujo dnd

`dnd [on|off|toggle]` mutates `dnd` in `config.json`; without a word it
returns `{dnd}`. While it is on the UI shows only critical notifications.

## mujo power

`power profile [NAME]` shows or sets the power profile (`power-saver`,
`balanced`, `performance`; needs power-profiles-daemon); `power awake
[on|off|toggle]` keeps the session from locking by itself by stopping the idle
daemon. Both are journaled and can be undone.

`power limit [PERCENT|off|toggle]` stops charging at 50 to 100 percent
(`toggle` switches it off, or back on at the limit used last, 80 at first)
(`{limit, method}`; `method` is `kernel` when the battery has a
`charge_control_end_threshold` file, `framework_tool` when that tool is
installed, otherwise `none`). Setting it runs `sudo`, so it needs a
terminal; the value is also kept as `charge_limit` in `config.json`, which
is what is shown when only root could ask the firmware. Journaled; undo
sets the previous limit.

`power auto [on|off|toggle]` mutates `power_auto`: while it is on, the
interface runs `power sync` whenever the charger is plugged in or pulled,
and `sync` sets `power-saver` on battery and `balanced` on the charger
(`{auto, changed, profile, battery}`; not journaled, it only carries out
`auto` and `battery`). The interface also warns once at 20% and once at 10%
battery.

`power battery [refresh|solid] [on|off|toggle]` mutates `battery_refresh` and
`battery_solid`, what to save while on battery; without a value it reports
`{refresh, solid, now}`. `sync` applies them when the charger is pulled and
lifts them when it is plugged in:

- `refresh`: the built-in screen (eDP, LVDS or DSI) is set to the lowest
  refresh rate its current resolution offers, 48 Hz or more.
- `solid`: while `glass` is on, the blur behind the frame is switched off and
  the panels are drawn opaque. The `glass` setting itself is not changed.

What applies is kept in `battery_now` (`{solid, monitor}` or `null`) and in
`~/.local/state/mujo/battery.lua`, which `~/.config/hypr/battery.lua` reads
after `host.lua`; `sync` reloads Hyprland when it changes. `sync` reports it
as `battery: {on_battery, solid, monitor, changed}`.

`power` or `power list`: `{actions: [...]}`. `lock`, `suspend`, `logout`,
`reboot`, `shutdown` return `{journal_id, action, command}`; with `--dry-run`
nothing runs and `journal_id` is `null`. `logout`, `reboot` and `shutdown`
need `--yes` (exit 2 without it). Entries are journaled as not reversible.
`lock` calls the Quickshell lock screen and exits 3 while the UI is not running.

## mujo shot

`shot [region|window|screen] [--no-save] [--no-copy] [--dir DIR]`, and for
`region` also `--geometry "X,Y WxH"` (take exactly that area) or `--slurp`.
With the interface running, `region` opens its area picker and returns at
once with `picking: true`; the picker then runs the command again with
`--geometry`.
`data`: `{mode, path, copied, geometry}`. Saves to `~/Pictures/Screenshots`
(`screenshot_dir` in `config.json`) and copies to the clipboard. Not journaled.

`shot text [--geometry "X,Y WxH"] [--lang LANG]` reads the text in an area
with tesseract and copies it: `{mode: "text", text, copied}`. No image is
kept; exit 1 if the area holds no text.

`shot copy FILE` puts a saved screenshot on the clipboard again and
`shot open FILE` opens a screenshot or recording in the program for its
type; `data` is `{file, action, done}`. Both need a Wayland session.
`shot folder [screenshots | recordings]` opens that folder in the file
manager (`{folder, done}`).

## mujo record

`record [toggle|start|stop|status] [region|screen] [--audio] [--dir DIR]`
records with wf-recorder to `~/Videos/Recordings/mujo-<date>-<time>.mp4`
(`record_dir` in `config.json`). `toggle` (the default) starts, or stops
the recording that is running. `data`: `{recording, mode, path}`. The
recorder's process id and file are in `$XDG_RUNTIME_DIR/mujo-record.pid`;
stopping interrupts it, copies the path to the clipboard and tells the
interface (IPC `record state`), which shows a red dot in the bar meanwhile.
Not journaled.

## mujo calc

`calc EXPRESSION... [--copy]` works the expression out with `qalc -t`:
`{expression, result, copied}`; exit 1 if qalc has no answer.

## mujo emoji

`emoji [pick]` (fzf), `emoji list`: `{emoji: [{emoji, name}]}` from
`/usr/share/unicode/emoji/emoji-test.txt` without the skin-tone variants,
`emoji copy EMOJI`: `{emoji, copied}`. Exit 3 if the list is not installed.

## mujo term

`term` shows or hides the drop-down terminal: a Ghostty window of class
`mujo.drop` that a window rule keeps on the special workspace `term`. The
first call starts it. `data`: `{started, toggled}`. Needs Hyprland.

`term open` opens an ordinary terminal; `SUPER + Return` runs it. If
`~/.config/mujo/terminal` exists and is executable, that file is run instead
and decides what opens (for example Ghostty attached to a tmux session with
your usual windows). The file is yours: mujo never writes it, and nothing
else uses it, so the drop-down terminal and the windows of other commands
stay as they are. `data`: `{opened, custom}`. Exit 3 outside a graphical
session.

## mujo focus

`focus start [MINUTES]` (default 25, at most 480) writes
`focus: {until, dnd_before}` to `config.json`, turns do-not-disturb on and
schedules `mujo focus finish` with a one-off systemd user timer
(`mujo-focus`). `focus stop` ends it early; either way do-not-disturb goes
back to `dnd_before`. `focus` or `focus status`:
`{running, until, minutes_left}`. Start and stop are journaled; undoing a
start stops the session.

## mujo weather

`weather set PLACE` looks the name up at open-meteo.com ("Name, Region"
picks among namesakes) and stores `weather: {name, region, lat, lon}` in
`config.json`, the coordinates rounded to two decimals. `weather` then
returns `{set, place, region, unit, temperature, code, description, day,
high, low, fetched}`, kept for 30 minutes in `~/.cache/mujo/weather.json`
(`--refresh` asks again). Without a place it returns `{set: false}` and
makes no request. `weather units [c|f]` mutates `weather_units`;
`weather clear` forgets the place. All three changes are journaled.

## mujo clip

`pick` (default, interactive), `list [--limit N]`: `{entries: [{id, preview}]}`,
`copy ID`: put that entry back on the clipboard (`{id, copied}`; needs Wayland),
`delete ID`: remove that entry from the history (`{id, deleted}`, not reversible),
`clear` (needs `--yes`, not reversible). In the picker, and in the launcher's
clipboard (`SUPER + V`), Delete removes the entry under the cursor.

## mujo launch

`pick` (default, interactive), `list`:
`{apps: [{id, name, comment, exec, terminal, file, launches}]}`, most used
first. `run ID`: `{id, name, exec, terminal, started}`; `--dry-run` prints the
command. Launch counts live in `~/.local/state/mujo/launch-history.tsv`.

## mujo menu

`pick` (default, interactive), `list`: `{entries: [{label, kind, command}]}`,
`run LABEL`: do what that entry does without a terminal (`{label, kind, command, done}`);
a setting's result is shown as a notification. The UI's launcher uses it.
`kind` is `run`, `tui`, `app`, `shot`, `accent` or `confirm`.

## mujo keys

`list` (default): `{binds: [{keys, description, mods, key, locked, repeat, mouse, action}]}`;
`action` is the Lua expression Hyprland runs for the binding, or `null` for
ones that only make sense on their key. `tui`: search with fzf, Enter runs
the chosen one. `run DESCRIPTION`: do what that binding does
(`{description, action}`; `--dry-run` only shows the expression).

## mujo pkg

| Subcommand | Mutates | Notes |
| --- | --- | --- |
| `install` (default) | yes | fzf over every package of the official repositories and, with `yay` or `paru`, the AUR. Tab marks several, Enter installs: `sudo pacman -S --needed` for official ones, the helper for AUR ones. A star marks installed packages |
| `remove` | yes | fzf over the packages you installed explicitly; Enter runs `sudo pacman -Rns`, which lists everything and asks |
| `list [--aur]` | no | `{packages: [{name, source, installed}]}`; `source` is `repo` or `aur` |

The pickers need a terminal (`--window` opens one) and have no `--json`.
Installs and removals are journaled as not reversible.

## mujo sys

Read-only. `data`:

```json
{"cpu": {"total": 16560151, "idle": 16287148, "cores": 24},
 "memory": {"total_kb": 131156640, "available_kb": 127231148, "percent": 3},
 "temperature_c": 53, "disk": {"total_kb": 975694848, "used_kb": 15857984, "percent": 2},
 "net": {"interface": "wlan0", "address": "192.168.0.9", "rx_bytes": 36007294, "tx_bytes": 20965687},
 "uptime_s": 6896}
```

`cpu.total` and `cpu.idle` are counters since boot; the load between two
readings is `1 - Δidle / Δtotal`. `sys workspaces` lists the Hyprland
workspaces with their windows (`{workspaces: [{id, name, monitor, windows}]}`). The human output takes two readings itself.
`temperature_c` is `null` without a sensor. `net` is the interface that
carries the default route, with byte counters since it came up (two readings
give the speed), or `null` when offline. `sys --window` opens the dashboard.

`sys activity` gathers what the dashboard's Activity page shows:

```json
{"changes": [{"id": "20261115T202411Z-1f0c", "time": "2026-11-15T20:24:11Z",
              "summary": "dnd: on -> off", "reversible": true, "undone": false}],
 "battery": [[86330, 17], [284, 55]],
 "captures": [{"time": 1794717924, "kind": "screenshot",
               "path": "/home/u/Pictures/Screenshots/mujo-20261114-224524.png"}]}
```

`changes` holds the seven newest journal entries. `battery` is the charge
over the last 24 hours as `[seconds ago, percent]`, oldest first, from
UPower's own record (empty without one). `captures` lists the six newest
screenshots and recordings (`kind` is `screenshot` or `recording`).

## mujo time

`time` returns `{zone, auto}`. `time auto [on|off|toggle]` mutates
`time_auto` in `config.json` (journaled). While it is on, the interface runs
`time sync` shortly after start and each time the network changes.

`time sync` asks which zone this connection is in and, with auto on, sets it
(`timedatectl set-timezone`), restarts the interface so its clock follows,
and notifies. Not journaled. `data`:

```json
{"auto": true, "changed": true, "zone": "Europe/Lisbon", "here": "Europe/Lisbon", "previous": "Europe/Madrid"}
```

The lookup goes by network address: `ipinfo.io/timezone`, then `ipwho.is`
when that gives no usable answer. Both see the address and nothing else.
A VPN's exit decides the answer, so turn auto off behind one. Setting the
zone without a password needs `/etc/polkit-1/rules.d/49-mujo-timezone.rules`,
which `install.sh` installs (wheel members at the machine may set the time
zone; nothing else); without it `time sync` exits 3.

## mujo keyboard

`keyboard` returns `{auto, off, builtin, external}`: the names of the
keyboards that are connected and whether the built-in one is off right now.
`keyboard auto [on|off|toggle]` mutates `keyboard_auto` in `config.json`
(journaled) and syncs at once.

`keyboard sync` looks at the keyboards udev knows (`ID_INPUT_KEYBOARD=1`). A
USB or Bluetooth one is external, any other is built-in; virtual keyboards
and Yubico security keys are left out. With auto on and an external one
connected it writes `~/.local/state/mujo/keyboard.lua`, which `keyboard.lua`
in the Hyprland config turns into `hl.device({ name, enabled = false })` for
each built-in keyboard; otherwise it removes the file. Then it reloads
Hyprland and notifies. Not journaled. `data` is that of `keyboard` plus
`changed`.

`keyboard watch` syncs, then again after every input device that comes or
goes (`udevadm monitor`). Hyprland starts it with the session. The file
carries the boot id and is ignored in any other boot, so a keyboard pulled
while the machine was off never leaves the laptop without one.

## mujo voyager

`voyager flash [FILE] [--wait SECONDS]` writes a firmware file from Oryx to a
ZSA Voyager. Without `FILE` it takes the newest `zsa_voyager_*.bin` in the
downloads folder. The file must look like Voyager firmware (size, and a
start address after the bootloader). It then waits, 60 seconds by default,
for the keyboard to appear in its bootloader (USB `3297:0791`, after the
reset button), runs

```
dfu-util -d 3297:0791 -a 0 -s 0x08002000:leave -D FILE
```

and waits for the keyboard to come back. Not journaled. `data`:

```json
{"file": "/home/me/Downloads/zsa_voyager_abc.bin", "bytes": 64312, "flashed": true, "back": true}
```

With `--dry-run` only the file is chosen and checked (`flashed: false`).
Writing without a password needs `/etc/udev/rules.d/70-mujo-voyager.rules`,
which `install.sh` installs (the person logged in at the machine may write
to a Voyager in its bootloader; nothing else); without it the command exits
3. No keyboard in its bootloader in time, or a failed write, exits 1.

## mujo services

Read-only. The system services and sockets that are enabled, without the
base desktop's own (systemd's units, the network, Bluetooth, the login
screen). A service and its socket are one entry. `data`:

```json
{"services": [{"name": "docker", "state": "ready", "description": "Docker Application Container Engine",
               "units": ["docker.service", "docker.socket"]}]}
```

`state` is `running`, `ready` (only the socket is up; the service starts on
first use), `stopped` or `failed`. The sidebar's System page shows the list.

## mujo about

Read-only: the machine, and how mujo is doing. `data`:

```json
{"mujo": {"version": "0.1.0", "commit": "48abd2f"},
 "host": "Framework Laptop 13 (AMD Ryzen AI 300 Series)", "os": "Arch Linux",
 "kernel": "7.3.4-arch1-2", "hyprland": "0.57.2",
 "cpu": "AMD Ryzen AI 9 HX 370 w/ Radeon 890M", "gpu": "Radeon 880M / 890M",
 "memory_kb": 131156644, "disk": {"total_kb": 975694848, "used_kb": 19220432, "percent": 2},
 "uptime_s": 2915, "packages": 809,
 "doctor": {"ok": true, "failed": 0, "warnings": 0},
 "updates": {"count": 0, "checked": 1794770791},
 "snapshot": {"config": "root", "pre": 41, "post": 42, "time": "2026-11-15T19:20:56Z", "packages": ["btop"]},
 "recent": [{"id": "20261115T195749Z-5ab0", "time": "2026-11-15T19:57:49Z",
             "summary": "audio volume: 35% -> 40%", "reversible": true, "undone": false}]}
```

A fact that cannot be found is `null` (`hyprland` outside a session, `gpu`
without `lspci`, `commit` outside a git checkout). `doctor` is the summary
of `mujo doctor`, run for this call. `updates` is the last count kept by
`mujo update check` and `null` before the first one; `about` never asks the
network. `snapshot` is the pair taken around the last update, or `null`.
`recent` holds the three newest journal entries. `about --window` opens the
card behind the logo in the bar.

## mujo doctor

Read-only. `data`:

```json
{"ok": false, "failed": 1, "warnings": 1,
 "checks": [{"group": "links", "status": "fail",
             "message": "3 of 43 config file(s) are not linked: ...",
             "fix": "~/mujo/install.sh --skip-system"}]}
```

`group` is `packages`, `links`, `theme`, `settings`, `services` or `session`;
`status` is `ok`, `warn`, `fail` or `skip` (session checks outside the
graphical session). Exit code 1 if any check failed; warnings do not fail.

## mujo update

`update [--mujo-only | --system-only] [--no-snapshot]`. Pulls the checkout
(`git pull --ff-only`; skipped without an upstream branch), relinks the config
and rebuilds the theme if commits arrived, then runs `sudo pacman -Syu` and,
if `yay` or `paru` is installed, `yay -Sua` for AUR packages. In a
terminal they ask before installing; `--yes` passes `--noconfirm` and is
required without a terminal (exit 2 otherwise). `--dry-run` lists pending
packages and unmerged commits; only the AUR is asked over the network. `data`:

```json
{"journal_id": "...", "mujo": {"state": "updated", "commits": 3},
 "system": {"packages": ["linux", "jq"]},
 "snapshot": {"config": "root", "pre": 41, "post": 42, "time": "...", "packages": ["linux", "jq"]},
 "reboot_recommended": true}
```

`mujo.state` is `updated`, `current`, `no-upstream`, `failed`, `skipped`, or
`pending` (dry run). In `--json` mode pacman's own output goes to stderr.
Journaled as not reversible.

**Snapshots.** If snapper has a configuration whose subvolume is `/` (btrfs),
the system update is wrapped in a pair of snapshots: `snapper create --type
pre` before pacman runs and `--type post` after the AUR helper finishes, both
with the `number` clean-up algorithm, so snapper's own limits remove old ones.
`snapshot` is `null` without such a configuration, with `--no-snapshot`, or if
snapper fails (the update goes on with a warning). The last pair is kept in
`~/.local/state/mujo/update-snapshot.json`.

`update snapshots` lists the pairs (`sudo snapper list --type pre-post`).

`update rollback [BEFORE..AFTER]`, needs `--yes`; `--dry-run` prints the
steps. It runs `sudo snapper undochange BEFORE..AFTER` (by default the pair of
the last update), which puts back every file under `/` that the update
changed and leaves later changes and `/home` alone. `/boot` is not in the
snapshot, so each kernel image in `/usr/lib/modules/*/vmlinuz` that differs
from `/boot/vmlinuz-<pkgbase>` is copied there and `mkinitcpio -P` rebuilds
the initramfs. Reboot afterwards. `data`: `{journal_id, config, pre, post,
kernels, reboot_recommended}`. A system that no longer boots has to be
repaired from a rescue medium with the same snapper command.

`update check [--refresh]` changes nothing: `{repo, aur, count, checked}`,
the names of the packages that can be upgraded, kept for an hour in
`~/.cache/mujo/updates.json` (a finished update removes it). The bar shows
`count` while it is above zero.

## mujo uninstall

`uninstall [--skip-system]`, needs `--yes`; `--dry-run` prints the plan.
Removes the links from `config/`, moves what mujo generated or wrote to
`~/.local/state/mujo/uninstalled/<time>/`, restores the backups (files,
restowed and refolded dotfile packages) and, with sudo, the `/etc` files, the
previous login screen and locale. Packages are not removed. `data`:
`{journal_id, moved_to, steps: [...], notes: [...]}`; `notes` lists what could
not be restored. See [install.md](install.md).

## UI notifications

After a change mujo calls the Quickshell IPC (`qs -c mujo ipc call ...`),
best effort and never fatal. `qs -c mujo ipc show` lists the targets:

| Target | Function | Called by |
| --- | --- | --- |
| `osd` | `volume PERCENT MUTED`, `microphone PERCENT MUTED`, `brightness PERCENT` | `mujo audio`, `mujo display` |
| `wallpaper` | `set PATH` | `mujo wall` |
| `notify` | `reload` (re-read `config.json`), `clear` (dismiss all cards), `open` (go to the newest one's app) | `mujo dnd`, `mujo notify` |
| `theme` | `reload` (re-read the colours; the UI is not restarted) | `mujo theme` |
| `lock` | `lock` | `mujo power lock` |
| `launcher` | `apps`, `actions`, `wallpapers`, `clipboard`, `keys`, `wifi`, `calc`, `emoji` (each toggles that mode), `close` | `--window` on `launch`, `menu`, `wall pick`, `calc`, `emoji` |
| `session` | `toggle` (the power menu) | `mujo power --window` |
| `dashboard` | `toggle`, `workspaces` (the page of workspace miniatures) | `mujo sys --window`, `mujo sys workspaces --window` |
| `sidebar` | `toggle` (quick settings) | `mujo status --window` |
| `picker` | `open`, `close` (the screenshot area picker) | `mujo shot region` |
| `record` | `state BOOL` (show or hide the recording dot) | `mujo record` |
| `bar` | `toggle` (hide or show the frame and bar) | by hand |

## mujo theme

| Subcommand | Mutates | Notes |
| --- | --- | --- |
| `build [ID...]` | yes | Render all or the given consumers. Journaled; undo restores the previous files |
| `check [ID...]` | no | Exit 1 on drift or hardcoded values |
| `accent [NAME\|auto]` | yes | Without NAME: show. With NAME: set in config.json, rebuild, journal. `auto` (the default) picks the accent closest to the wallpaper's main colour |
| `palette [catppuccin\|wallpaper]` | yes | `wallpaper` tints backgrounds, borders and text with the wallpaper's main colour and makes the accent a colour of that hue (when the accent is `auto`); red, green and the other named colours stay. A wallpaper without a clear colour keeps the Catppuccin colours. Without a word: `{palette, hue, available}` |
| `mode [dark\|light\|auto]` | yes | Dark (Catppuccin Mocha) or light (Latte) palette for every app. `auto` (the default) follows the wallpaper: light when the image is bright. Without a word: `{mode, preference, available}` |
| `motion [normal\|gentle]` | yes | `gentle` makes every animation about twice as slow and has Hyprland fade instead of slide. Without a word: `{motion, reduce_motion, available}` |
| `glass [on\|off]` | yes | `on` makes the frame and its panels see-through, with the desktop blurred behind them; the terminal's background a little, the drop-down terminal's more |
| `reduce-motion [on\|off]` | yes | `on` switches every animation off |
| `list` | no | Consumers, paths and status |
| `show [PATH]` | no | Resolved tokens, or one subtree (`color.bg`, `term.ansi.5`) |
| `render FILE` | no | Render a template to stdout, no header |
| `restore SNAPSHOT` | yes | Put back files saved by a journaled build; used by `undo` |

`data` for `build`, `accent`, `reduce-motion` and `restore`:

```json
{
  "journal_id": "20261114T094622Z-3df5",
  "settings": {"accent": "blue", "reduce_motion": false},
  "files": [
    {"id": "ghostty", "scope": "user", "path": "/home/u/.config/ghostty/mujo-theme",
     "status": "changed", "diff": "--- ... (only with --dry-run)"}
  ]
}
```

`status` is one of `new`, `changed`, `unchanged` or `remove` (restore only).
`journal_id` is `null` for a dry run or a no-op. `accent` and `reduce-motion`
without an argument return `{"accent": "mauve", "available": [...]}` and
`{"reduce_motion": false}`.

`data` for `check`:

```json
{
  "ok": false,
  "problems": [
    {"kind": "drift", "consumer": "ghostty", "path": "...", "message": "...", "diff": "..."},
    {"kind": "hardcoded", "file": "config/ghostty/config", "line": 1, "rule": "hex-colour", "text": "..."}
  ],
  "notes": [{"consumer": "greetd", "path": "/etc/greetd/config.toml", "message": "..."}]
}
```

`data` for `list`: `{"consumers": [{id, scope, path, status}]}`.
`data` for `show`: `{"path": "color.bg", "value": {...}}`.
`data` for `render`: `{"output": "..."}`.

## mujo log

`mujo log [--limit N]`, newest first (default 20).
`data`: `{"entries": [<journal entry> + {"undone_by": id | null}]}`.

## mujo undo

`mujo undo [ID]` with `--dry-run` and `--json` passed through. ID may be a
unique prefix. Output is the output of the undo command it runs (for example
`theme accent`). Errors: no matching entry, ambiguous prefix (exit 2), entry
not reversible, entry already undone (exit 1).

## mujo version

`data`: `{"version": "0.1.0"}`.

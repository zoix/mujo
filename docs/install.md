# Installing mujo

`install.sh` installs mujo for the user who runs it. It works on a fresh Arch
install and on a machine that already has its own dotfiles. Running it again
with the same answers changes nothing.

```sh
sudo pacman -S --needed git jq stow    # a fresh Arch install has none of the three
git clone https://github.com/zoix/mujo ~/.local/share/mujo     # or run it from any checkout
cd ~/.local/share/mujo
./install.sh --dry-run    # the full plan, nothing changes
./install.sh              # questions, the plan, one confirmation, then unattended
```

| Flag | Effect |
| --- | --- |
| `--dry-run` | Print the plan and change nothing (no sudo needed) |
| `--yes`, `-y` | No questions: take every default. Defaults never remove packages and never retire an old `hyprland.conf` |
| `--skip-system` | Only `$HOME`: no sudo, no packages, no `/etc`, no services |
| `--retire-old-config` | With `--yes`: also retire `~/.config/hypr/hyprland.conf` |

Without a terminal and without `--yes`, the installer stops instead of
guessing. Every run is appended to `~/.local/state/mujo/install.log`.

## What it does, in order

1. **Preflight.** Arch Linux, not root, `jq`/`stow` present, 3 GiB free,
   network up, sudo works. A failed check stops the install.
2. **Questions.** Keyboard layout and variant, time zone, editor, browser
   package. Then the decisions that are expensive to undo: replacing the
   current login screen with greetd, switching the locale to `en_US.UTF-8`,
   removing packages mujo replaces (`packages/replaced.txt`), removing
   Vicinae, and retiring the old `hyprland.conf`. Defaults come from the last
   run (`~/.config/mujo/config.json`, key `install`), then from the system.
3. **The plan.** Every link, every file that will be backed up, every stow
   package that will be unfolded or unstowed (with the links it removes).
4. **Packages** from `packages/pacman.txt` (`pacman -S --needed`). Then the
   AUR: where neither `yay` nor `paru` is installed, the installer asks
   whether to install `yay` (default: yes; it installs `base-devel` and
   builds `yay-bin`). A browser that only the AUR has, such as
   `zen-browser-bin`, is installed through it. With a helper in place
   `mujo pkg install` and `mujo update` cover the AUR too.
5. **Your home directory.**
   - Folded stow links that mujo needs to write into (for example
     `~/.local/bin` pointing into another stow tree) are unfolded: the
     package is restowed with `--no-folding`, so the same files stay reachable.
   - Everything that is about to be replaced is backed up first.
   - Conflicting stow packages are unstowed; plain files in the way are removed.
   - `stow --no-folding` links `config/*` into `$HOME`.
   - `~/.config/hypr/host.lua` and `~/.config/zsh/local.zsh` are written once.
   - `mujo theme build` generates the theme files.
   - GSettings: dark colour scheme and adw-gtk3 (when a session bus exists).
   - Wallpapers: when the wallpaper directory (`~/Pictures/Wallpapers`)
     holds no image, mujo's five are copied there and one is put on the
     desktop. A directory with pictures in it is left alone.
   - File types: pictures open in imv, videos and music in mpv, PDFs in
     zathura. Only types
     you have not chosen a program for in `mimeapps.list` are set, and
     `mujo uninstall` takes exactly those back.
6. **`/etc`.** The greetd config and console palette (generated, staged in
   `~/.local/state/mujo/theme/system/`), `mujo-vtrgb.service`, a greetd drop-in
   that keeps late boot messages off the login screen, and the udev
   rule that lets `mujo voyager flash` write to the keyboard. Each file
   is shown as a diff or in full before it is written; the previous version is
   backed up.
7. **Services.** NetworkManager, bluetooth, `mujo-vtrgb` (palette loads at
   once), greetd (from the next boot; the old login screen is disabled only if
   you agreed). It warns if iwd and NetworkManager would fight over Wi-Fi.
8. **Locale, time zone, login shell.** Time zones are compared by content, so
   `Canada/Mountain` and `America/Edmonton` count as the same.
9. **Removals** you agreed to (`pacman -Rns`). mujo cannot undo these.

**Automatic login.** The installer asks whether your user should be logged
in when the machine starts (default: no). It is meant for a machine that has
to reach its desktop unattended, such as a remote desktop host: whoever
switches it on is then in without a password. greetd starts that session
once per boot; after a logout the login screen is back. Run the installer
again and answer no to take it out.

**Framework laptops.** The installer reads the maker's name from the
firmware. On a Framework it also installs `framework-system` and a service
that gives the battery charge limit to the firmware again at every start
(that firmware forgets it). Every other machine gets neither: there
`mujo power limit` uses the kernel's own charge threshold, which the laptop
keeps by itself, and a machine without a battery shows no battery at all.

**NVIDIA cards.** With NVIDIA's driver installed, the installer asks whether
to cap the card's power draw (default: none). Give a number of watts and it
writes `/etc/mujo/gpu-power-limit` (`WATTS=450`) and enables
`nvidia-power-limit.service`, which runs `nvidia-smi -pl` at every start,
and `nvidia-power-limit-resume.service`, which does it again after sleep;
the driver keeps the limit through neither. The installer never sets the
limit on the running card, which may be in the middle of a job: it applies
from the next boot, or at once with
`sudo systemctl restart nvidia-power-limit.service`. To change the number
later, edit the file and run that same command (or run the installer again;
`none` takes the cap out).

**Fingerprint.** On a machine with a fingerprint reader the installer asks
whether `sudo` should accept a fingerprint (default: no). If you agree it
installs `fprintd`, lets you enroll a finger, and puts `pam_fprintd.so` first
in `/etc/pam.d/sudo`, with the password as the fallback; the old file is
backed up and `mujo uninstall` restores it. The lock screen uses an enrolled
finger by itself, without any of this.

Packages on mujo's list that were only installed as a dependency of something
else are marked as explicitly installed, so that removing that something does
not take them along.

## Backups

Each run that replaces something creates
`~/.local/state/mujo/backups/<time>/`:

| Path | Contents |
| --- | --- |
| `home/...` | Replaced files and symlinks, at their path under `$HOME` (symlinks stay symlinks) |
| `etc/...` | Replaced files from `/etc` |
| `stow-<name>.tar` | The whole stow directory, taken before mujo unfolds or unstows any of its packages |
| `manifest.json` | Every action: backed-up paths, unfolded and unstowed packages (with their links), `/etc` files and whether they existed, the old login screen, the old locale, removed packages |

## Uninstalling

```sh
mujo uninstall --dry-run   # the plan; changes nothing
mujo uninstall --yes       # asks for sudo for the /etc part
```

`mujo uninstall` reads every manifest, newest first, and reverses it: the
links from `config/` are removed, files are restored from `home/` and `etc/`,
dotfile packages that were unstowed are stowed again, directories that were
unfolded become the single link they were, and the previous login screen and
locale come back. What mujo itself generated or wrote (theme files,
`host.lua`, `local.zsh`, `~/.config/mujo`) is moved to
`~/.local/state/mujo/uninstalled/<time>/`, not deleted.

The wallpapers a first install copied to `~/Pictures/Wallpapers` stay
there: they are your pictures from then on.

It does not remove packages, does not reinstall packages you let the
installer remove (it lists them), and leaves the login shell, the checkout,
the backups and the journal alone. A backup directory without a manifest
comes from an install that was interrupted; its files stay there and are
reported, not restored. `--skip-system` leaves `/etc` and services untouched.
Run `install.sh` again to bring mujo back.

## Coming from an existing Hyprland setup

**Hyprland 0.57 removed `hyprland.conf` support** (release notes: "config:
remove legacy config support"). With 0.57 installed, a `hyprland.conf` alone
is ignored, and Hyprland writes its example `hyprland.lua` instead.

The installer prints every line of the old file and where it went:

| Old setting | Goes to |
| --- | --- |
| App compatibility: `xwayland force_zero_scaling`, `ELECTRON_OZONE_PLATFORM_HINT`, `OZONE_PLATFORM`, cursor sizes, `gnome-keyring-daemon` | `compat.lua`, each with a comment saying what it fixes |
| `monitor =` lines, lid switch binds, `moveworkspacetomonitor` | `host.lua` (ported automatically) |
| Keyboard layout, variant, options, pointer sensitivity | `host.lua` (they are the defaults of the keyboard question) |
| Gaps, borders, rounding, animations | Replaced by the token-driven `look.lua` and `animations.lua` |
| Binds | `binds.lua`, same keys where they still make sense |
| waybar, hyprpaper, nm-applet, swaync | Replaced by the Quickshell UI (phase 3) |
| `xrdb -merge ~/.Xresources` | Dropped when the file does not exist |
| `dwindle:pseudotile` | Dropped: no longer a Hyprland option |

Retiring the old file is a question, never a default. If it comes from a stow
package, the whole package is unstowed (the question lists its links); the
files stay in your dotfiles directory and in the backup.

Once mujo's `~/.zshenv` is linked, zsh reads `~/.config/zsh` and no longer
reads `~/.zshrc`; the old file stays where it is. mujo's `aliases.zsh` has
the everyday aliases (`ll`, `gs`, `lg`, `v`, ...; each only if its tool is
installed). `local.zsh` is read after it: it sources your `~/.aliases` if
there is one (so yours win), sets `EDITOR`, and hooks zoxide, direnv and mise
if they are installed. Copy anything else you want from the old file into
`local.zsh`.

The installer does not reload the running Hyprland: the new configuration
starts with the next login, which is why it ends by asking for a reboot.

## Testing in a VM

Hyprland needs 3D acceleration. In virt-manager: Video **Virtio** with **3D
acceleration** on, Display **Spice** with **OpenGL** on. With QEMU directly:
`-device virtio-vga-gl -display gtk,gl=on`. A fresh archinstall "minimal"
profile with one sudo user and NetworkManager is enough; then clone and run
`./install.sh`.

What only real hardware can show: the lid switch, brightness keys, the
fractional scales on the laptop panel and the Dell, and how the console
palette looks on the real panel.

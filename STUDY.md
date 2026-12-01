# rice_nothing (glyph rice) — study notes

- Written: 2026-11-30
- Repo: `/home/adriel/.local/share/glyph` — Nothing-OS-styled rice for Hyprland + Quickshell; GPL-3.0 fork of Nebelung-cloud/glyph-rice; remote `github.com/AMM021/rice_nothing`.
- Branch studied: `bar-sni-tray` (HEAD `49c403b`); `main` and `origin` fetched and compared (`git fetch --prune`, nothing new on the remote).
- This file is untracked personal notes. `install.sh --update` stops only on edits to *tracked* files, so it does not affect updates.
- Source: direct reads of the working tree + three read-only research passes (Hyprland/installer, Quickshell shell, login screens); their full digests are Appendices A–C.

## 1. What it is

A complete Nothing-OS-styled desktop for Hyprland + Quickshell, kept as one repo that installs the whole session:

| Part | Path | What it is |
|---|---|---|
| Installer | `install.sh` (817 ln) | bash, pacman-based; install / update / uninstall / fix-plasma / report |
| Hyprland config | `config/hypr/` | Hyprland 0.56+ **Lua** API; 11 modules + gitignored `user.lua` |
| The shell | `config/quickshell/glyph/` | ~90 QML/JS/Python/GLSL files: bar, panels, system app |
| Shell switcher | `config/quickshell/rice/` | the `rice` command (switch / lock / update) |
| Login screens | `config/greeter/`, `config/greeter-dial/`, `config/sddm/` | three screens on two backends |
| Terminal stack | `config/{kitty,fish,fonts,qtengine,pacman}`, `glyph/term/` | kitty, fish/starship/fastfetch, cava, btop, GTK/Qt colors, OFL fonts |

Design language: black / white / one red (`#D71921`), the Doto dot font, a dot-matrix wallpaper shader, and a UI drawn on a 1920×1080 canvas scaled to whatever screen you have (`Theme.s`). The system is **shell-agnostic**: one shared Hyprland config (base look = **demonshot** scheme, crimson `#C7303D`) with swappable Quickshell shells overlaid at runtime — here: `glyph` + `demonshot`, switched with `rice switch`.

## 2. Branches and remote (after `git fetch --prune`)

| Ref | Head | Date | vs `main` |
|---|---|---|---|
| `main` = `origin/main` | `c6b62b5` | Nov 29 | — (up to date; "Network: the password prompt sends what was typed…") |
| `bar-sni-tray` (**HEAD**) | `49c403b` | Nov 29 | forked at `e8fc802` (Nov 5); **1 ahead, 58 behind** |
| `origin/dev` | `0e8a957` | Nov 3 | forked at `2b4490b` (Oct 31); **12 ahead / 113 behind** — superseded |

- The branch's single commit: `49c403b` — SNI/AppIndicator tray icons (Ferdium, …); touches only `Theme.qml` (+2/−2) and `bar/Bar.qml` (+37/−2).
- `origin/dev` is the early-November line (per-screen displays, audio prefs, launcher icons, plain-kitty fix #12) whose ideas all landed on `main` in different shape — nothing unique remains.
- `main` has had 58 commits since the fork point, condensed: settings redesign (rows + inspector; `Rail/Opt/Sheet/Switch` kit; free bento widget placement via `bento.js`), per-screen Display page (`settings/sizes.js`), bar auto-hide + outline/glow settings, keyboard-layout pill (`kbd.js`), Bluetooth pair-then-connect fixes, per-monitor bar workspaces, Ghostty palette theming — plus `tests/` (`test_bento.mjs`, `test_ear.py`, `test_sizes.mjs`), **main-only** (which is why this working tree has no `tests/`; not a repo defect). Commit `436aeda` on main records that **Quickshell's JS engine lacks `Object.fromEntries`**.
- Merge-base sha: `e8fc8022468a9009480cac8b6e9edd364c3577c2`.

## 3. What's live on this machine

- Fedora 44 box; the rice targets Arch (pacman installer, AUR extras). It runs here because the repo is symlinked into place:
  - `~/.config/hypr` → `config/hypr` (so every Lua `require` resolves inside the repo)
  - Quickshell resolves through `~/.config/quickshell` → `~/projects/dotfiles/quickshell/.config/quickshell` → the repo dirs
  - `~/.config/kitty` → `config/kitty` — so kitty edits show up as repo changes
- Running: Hyprland; `qs -p ~/.config/quickshell/glyph -d`; `system/agent.py` (the D-Bus agent).
- `rice` at `~/.local/bin/rice` — `list | start | kill | restart | switch <n> | lock | update`; active shell in `~/.local/state/rice/shell` = **glyph**; second shell **demonshot** with per-user state in `~/.config/demonshot/` (rules.json, hypridle.conf, kitty.conf overlay).
- `~/projects/dotfiles` is an older Stow-era setup (its AGENTS.md says Fedora/Zsh — stale context); the observed runtime is the glyph rice.

## 4. Architecture

```mermaid
flowchart TB
  subgraph REPO["rice_nothing repo (bar-sni-tray)"]
    IS["install.sh"]
    HY["config/hypr — Lua base (demonshot scheme)"]
    GL["config/quickshell/glyph — the shell"]
    RI["config/quickshell/rice — rice command"]
    GR["config/greeter · greeter-dial · sddm"]
    TM["config/kitty · fish · fonts + glyph/term"]
  end
  IS -- "symlinks; pre-existing targets → ~/.dots-backup-*" --> CFG["~/.config/{hypr,kitty,fish,starship,cava,btop,gtk-3.0,gtk-4.0,qtengine} · fonts"]
  GR -- "installers copy, never link" --> GD["/var/lib/greetd/shell · /var/lib/greetd/dial · /usr/share/sddm/themes/glyph"]
  HY -- "require('user') loaded last" --> UL["~/.config/hypr/user.lua (gitignored personal layer)"]
  GL -- "qs -p shell.qml -d (single instance)" --> QS["glyph shell process + agent.py"]
  QS -- "runtime overlay: hyprctl eval (no configreloaded), kitty include, gtk/qt color copies" --> HY
  QS -- "JsonAdapter" --> ST1["~/.local/state/rice/glyph.json — Theme.state"]
  QS -- "JsonAdapter" --> ST2["~/.config/demonshot/rules.json — Rules (shared with demonshot)"]
  RI -- "rice term(): re-links active shell's term files; hyprctl reload drops the old overlay" --> CFG
```

### 4.1 `install.sh` — installer and switcher

- Default install phases (`install.sh:808-816`): `check_machine → explain → choose → summary → sudo_once → packages → services → links → default_apps → login_screen → sleep_tip → finish`. One sudo, then a keeper loop re-validates every 50 s (`:367-375`); every machine mutation goes through `run()`, so `--dry-run` only prints (`:85-88`).
- Everything on the machine is a **symlink** into the repo (`LINKS` table `:60-78`); pre-existing targets are moved to `~/.dots-backup-YYYY-MM-DD_HH-MM/` (`:433-450`) — the repo is the single source of truth, and `--uninstall` (`:700-726`) only undoes its own links (packages stay).
- `--update` is two-phase (`:556-596`): record HEAD → `git pull --ff-only` (a local edit in a tracked file stops it cleanly) → re-execs itself as `--update-rest <oldsha>` from the fresh file; then it prints the rice changelog, installs only newly required packages, re-runs the active greeter installer **only if the watched paths changed** (`:570-572`), and `rice restart` inside a session.
- Extras: `--fix-plasma` pulls Wi-Fi PSKs out of the KDE Wallet into nmcli profiles and stops `xwaylandvideobridge` (`:585-683`); `--report` is a scrubbed read-only diagnostic; a pacman hook (`config/pacman/rice-notify.sh`) prints "run `rice update`" after system updates — it only informs, dedupes per minute, and can never fail a transaction.

### 4.2 Hyprland base — `config/hypr/` (Lua)

- `hyprland.lua` sets `monitor = auto` and loads `env → general → input → misc → animations → decoration → group → execs → rules → gestures → keybinds` (`:8-18`), then `user.lua` last if present (`:20-22`).
- `variables.lua` (128 ln) is the shared contract: every `kb*` combo string (`:82-128`), app strings — `terminal = "kitty"` deliberately plain (not `kitty -1`), per the white-window fix #12 and a GL-after-sleep bug note (`:27-28`) — and the special-workspace `apps` table read **on keypress** so `user.lua` can swap it.
- `functions.lua`: `wsaction`/`wsstep` (workspace arithmetic in groups of ten, capped by the shell-set `glyph_ws_limit` global), `toggle_special` (shows the special WS **then** launches its app — order matters, Hyprland opens new windows where focus was at launch time), `resizer` (Bitwarden floated 20%×54%), `record` (gpu-screen-recorder).
- `rules.lua`: float/opaque lists, sized floaters, PiP placement, special-WS routing (btop→sysmon; feishin/Spotify/etc→music; discord/equibop/vesktop/whatsapp/telegram→communication; Todoist/planify→todo); every `glyph-*` layer namespace gets `no_anim` — the shell animates itself (only `glyph-power` fades).
- `keybinds.lua` (209 ln) is the full bind map; panels bind to `shell:<name>` **global dispatches** ("registered by whichever shell is alive; what it doesn't have stays silent"). Two workarounds to know: the ~40-key `launcherInterrupt` mirror loop exists because the bindin catchall is broken since Hyprland 0.55 (`:10-25`), and there's a `group.lock()` vs `lock_active()` version fork at 0.57 (`:99-100`). The cliphist paste bind is deliberately **not** `locked` — it would type the last clip into the lock's password field (`:195-199`).
- `gestures.lua`: 3-finger vertical = workspace, 4-finger up/down = special, 5-finger down = sleep. `misc.lua`: `cm_auto_hdr = 0` (a fullscreen Chromium window was triggering an HDR modeset stall), `session_lock_xray`, background = scheme `void`.
- **The shell contract**: the glyph shell lays its look on top at bootstrap and re-applies after every `configreloaded` via `hyprctl eval` (gaps/borders/blur/ws globals); `eval` emits no `configreloaded`, so the shell never re-triggers itself, and a `hyprctl reload` reverts to these Lua defaults before the shell re-overlays. `WorkspacesPage` even **greps `keybinds.lua`/`variables.lua` on disk** to enumerate the special-WS binds — keep them in the `hl.bind(vars.kbX, fn.toggle_special("name"))` shape.

### 4.3 The Quickshell shell — `config/quickshell/glyph/`

- **`shell.qml`** — `//@ pragma UseQApplication` (branch addition; the SNI right-click menus are Qt `QMenu`s) + `IconTheme Rice` (its own tinted Papirus theme, built by `rice`). Eager singletons: Launcher, Quick, Agent, Auth, Glyph (edge OSD), Buds, Deck, Shot, Vpn, Welcome; the rest are `Lazy` (built on first open, released 60 s after closing). One `Variants` per screen → `Back` (shader wallpaper) + `Home` + `Hot` edge + `Bar` — the bar is genuinely per-monitor. Bootstrap (`:98-103`): `hypr()` overlay → `Rules.monitor/input/motion` → `Theme.apply()` + `Theme.workspaces()` → `Theme.apps()` → `Rules.night/idle`.
- **Style system** — `Theme.qml` + `schemes.js`. Three paint modes: **Nothing** (black/white/one red), **Wallpaper** (`ColorQuantizer` → hue-voting `pick()` → `Schemes.dynamic()`, with ANSI rotated toward the accent so the terminal harmonizes), and **Palettes** (catppuccin/rosepine/gruvbox/nord/dracula/tokyonight/everforest/kanagawa, light/dark pairs, nine variants). ~50 state props persist to `~/.local/state/rice/glyph.json` (`Theme.qml:144`); every color animates over 600 ms on theme switch. `Theme.apply()` writes outward: Hyprland via `hyprctl eval`, the kitty include file at `~/.config/demonshot/kitty.conf` + `pkill -USR1 kitty`, tmux, gsettings color-scheme, and color-substituted `gtk.css`/`qtengine.colors` copies into `~/.local/state/rice/glyph/` whose `~/.config` symlinks get swapped — a user's real file is never touched.
- **`bar/Bar.qml`** — the launcher `Ring` mark (center dot red while recording/mic), workspace dots (current stretches to a pill; wheel switches via a `Notch` MouseArea — Quickshell's `WheelHandler` receives no wheel events on layer-shell surfaces), window title, Doto clock (click → calendar), and a `Pile` of tray parts whose list is `Theme.state.bar`. The branch adds **`sni`**: a `Repeater` over `SystemTray.items`, left click `activate()`, right click `display()` popping the app's DBusMenu at the icon's position inside the bar window (Bar.qml:~243-280).
- **Panels** (all `Lazy` singletons, exclusive keyboard focus while open, self-animated `t`): **launcher** (Super tap; app+file fuzzy search), **quick** (Super+A; wifi/bt/sound/night/record/dnd pills + pickers), **deck** (Super+Space; bottom dashboard — personal `user.lua` swaps this with a clean Super tap), **overview** (Super+Tab; live window snapshots, drag between workspaces), **shot** (Print; region → dot-ink editor → clipboard, or record), **clip** (Super+V; cliphist), **charms** (Super+Period; kaomoji/emoji table in `charms.js`, regenerated by `charms/emoji.py` from Unicode + CLDR), **wall** (Super+Shift+W; wallpaper previewer with shader looks; picking one drives the wallpaper paint mode), **cal** (bar clock; calendar + pomodoro), **power** (Super+Esc), **vpn** (Super+P; clash-verge tray + mihomo core over its Unix socket), **buds** (Nothing earbuds; `ear` Python RFCOMM script for battery/ANC), and `Glyph.qml` — the **edge OSD**: volume/brightness bars, the notification island, and a bottom progress bar fed by `qs ipc call progress …` from `glyph-progress.fish`, so any long terminal command lights the edge.
- **Lock** is a **separate process** (`rice lock` → `lock.qml`) so a shell crash never leaves the screen unlocked: dot grid + clock + password dot keyboard, auth via `PamContext` on the shipped `pam/lock` service (pam_unix + faillock counting), exit on `secure` change (QS 0.3.2's `lockedChanged` doesn't fire after unlock); `Super+Alt+L` restarts it if it dies.
- **System app** (Super+I) — 14 pages: network (nmtui-alike; field model `conn.js`), Bluetooth, sound (PipeWire, per-app volume), display, drives (udisks2 + udiskie), workspaces, power modes (off/eco/custom/ultra), battery, input, idle (generates `hypridle.conf` from rules.json, `Rules.qml:184-198`; restarts only when the text changes), firewall (`fw.js` parses ufw rules **rootless**, changes via `pkexec`), apps (MIME defaults), and about — with the **update-everything** flow (`update.sh`): faillock sanity check → `install.sh --update` → `yay`/`pacman -Syu` with a kernel-upgrade warning. `agent.py` (long-lived Python) registers on the session bus as both an `org.bluez.Agent1` and a NetworkManager secret agent; `Auth.qml` registers the shell's own **polkit** agent so auth prompts appear in-panel (re-checks every 4 s, falls back to polkit-gnome).
- **`services/`** — Media (MPRIS; position polled 500 ms since MPRIS doesn't signal it), Weather (open-meteo, 30 min), SysStats (2 s; per-core `/proc/stat`; nvidia-smi only when the dGPU is awake, since reading it wakes it), Cava (real process; bass level pulses the wallpaper in beat mode), Backlight (sysfs + `udevadm monitor` events + DDC/CI via `ddcutil`), Gifs, Game (auto game mode from client events), Photos.
- **`components/`** — the visual signature: `Stage` (the 1920×1080 canvas), `wall.frag` dot-matrix shader (ribbed-glass refraction, wave transition, bass swell; compiled with `qsb`), `Dm` dot-mask layer effect (uniform named `pitch` because `step` is a GLSL builtin), `Ring`/`Num`/`Grow` (render big once, scale down — avoids re-rasterizing every animated frame), `Lb` (`Text.PlainText` — `AutoText` would fetch `<img src>` from untrusted strings), `Notch` (wheel accumulator for hi-res wheels).
- **`rice` switcher** — `switch` writes the state file, kills the old shell, `hyprctl reload` (drops the old overlay back to the Lua base), re-links the active shell's `term/` files + icon folders, `exec qs`; `term()` also reloads cava (USR1) and btop (USR2) in place.

### 4.4 Login screens — three screens, two backends

- **Lock greeter** (`config/greeter/`): greetd + `cage -s -- qs` as user `greeter`. The installer **copies your whole installed glyph** into `/var/lib/greetd/shell` and **sed-builds `lock/LockView.qml` from your `lock/LockSurface.qml`** — a 5-marker grep exits 1 if the lock screen's shape changed upstream (`config/greeter/install.sh:31-33`). Auth goes through Quickshell's `Services.Greetd` (greetd does PAM; faillock wording surfaces in the pill). F10/F11/F12 = suspend/reboot/poweroff; the session launches wrapped in `systemd-cat -t glyph-session`.
- **Dial greeter** (`config/greeter-dial/`): a 619-line standalone verbatim port of the SDDM dial — session disc (22° per entry, spring), a 32-capsule tachometer that revs 1/32 per typed letter and trembles at the 0.94 "redline" while PAM is busy, a 4-step boot self-test with queued login, Caps/Num dots polled from `/sys/class/leds`.
- **SDDM theme** (`config/sddm/glyph/`): the original Nebelung dial under SDDM 0.21+; **copied** (not linked) to `/usr/share/sddm/themes/glyph`, enabled by `/etc/sddm.conf.d/zz-glyph.conf` (empty `[General] InputMethod=` kills the fullscreen virtual keyboard). Data/auth come from SDDM daemon models (`sessionModel`, `sddm.login`, `sddm.canSuspend…`) — and it is **not refreshed by `--update`** (manual `--sddm`).

### 4.5 Terminal and fonts

- `kitty.conf`: JetBrainsMono Nerd 11, warm 16 colors (red accent); the mid-file `include ~/.config/demonshot/kitty.conf` is the **shell-owned overlay layer** (16 ANSI + font/padding) rewritten on every theme switch, then kitty is reloaded with USR1; lines after the include are re-asserted on purpose. Custom kittens: `search.py` (Ctrl+F), `scroll_mark.py`.
- `config.fish` puts `~/.local/bin` on PATH (where `rice` lives) and inits starship/direnv/zoxide; `fish_greeting` runs fastfetch; starship is the minimal `dir ›` (red on error).
- Fonts: Doto (title face), Space Grotesk (UI), Space Mono — SIL OFL, linked to `~/.local/share/fonts/glyph`.
- qtengine (Darkly + the `Rice` icon theme + `qtengine.colors`) and the linked GTK3/4 css keep Qt and GTK apps in palette.

## 5. Local modifications (working tree, as of 2026-11-30)

**Uncommitted (4 files):**
- `bar/Bar.qml` — `"tray"` added to the default `Theme.state.bar` list; SNI items take their own left/right clicks.
- `shell.qml` — `//@ pragma UseQApplication` (SNI right-click DBusMenu renders via `QMenu`).
- `kitty/kitty.conf` — opacity 1→0.8 + `dynamic_background_opacity`, padding → 8, bold/italic auto, 950×500 initial size.
- `term/btop/btop.conf` — regenerated for btop 1.4.7.

**Untracked:**
- `config/hypr/deck-tap.sh` — clean Super tap → deck: reads the `_G.superCombo` flag in the hypr config VM via `hyprctl eval` (which emits no `configreloaded` → no shell re-stomp).
- `config/hypr/ws-anim.sh` — `sleep 3`, then re-asserts the ML4W workspace animation after the shell's `Theme.workspaces()` post-reload re-apply stomps it.
- `user.lua.bak-20261129{,-fix2,-preanim}` — three Nov 29 checkpoints of the personal `user.lua`.
- `user.lua` (gitignored, 140 ln): vim focus keys, ML4W muscle memory (Super+T float / Super+M maximize / Super+N music / Super+Shift+arrows 25% resize / Super+Alt+arrows swap / Super+Shift+1..0 move-to-ws), voxtype Super+Z, Super+Lock→Ctrl+Super+L, the full ML4W bezier + animation set, and the launcher↔deck swap (Super+Space = launcher, clean tap = deck) through the `_G.superCombo` gate + `deck-tap.sh`. It hardcodes `/home/adriel/...` paths (`user.lua:79,140`) — not portable as-is.

## 6. Footguns (consolidated from the sources)

1. **`--update` stops on tracked-file edits** — personal config belongs in `user.lua` (gitignored) or the state files (`glyph.json`/`rules.json`), which survive updates.
2. **Both greetd installers write the same `/etc/greetd/config.toml`** (each run `.bak`s it; last one wins) — and greetd reads its config only at daemon start, so changes need a reboot.
3. **The Lock greeter's `LockView.qml` is sed-built** from the installed `LockSurface.qml`; an upstream lock-screen shape change makes the install fail hard by design.
4. **The SDDM theme is never refreshed by `--update`** — manual `--sddm`.
5. **`hl.unbind` wipes every action on a combo** (including the launcher-interrupt mirrors) — re-add them after custom rebinding a Super+key.
6. **Release binds only fire dispatcher actions, not Lua functions** — hence the `_G.superCombo` + `deck-tap.sh` trick; the ~40-key interrupt loop exists because the bindin catchall is broken since Hyprland 0.55.
7. **Quickshell engine constraints** (documented where they bite in-source): JS lacks `Object.fromEntries`; `WlSessionLock.lockedChanged` is broken in QS 0.3.2 (exit on `secure`); `WheelHandler` gets no wheel events on layer-shell (→ `Notch`); invisible `Image` textures don't update (→ `opacity: 0` crossfades); inline QML components break hot-reload (→ `Pile.qml` as a file).
8. **Machine-generated files** — `~/.config/demonshot/{hypridle.conf,kitty.conf,rules.json}`: change via System settings, never by hand.
9. **Single-instance shell by convention** — an extra `qs` copy double-draws and steals the D-Bus names (notifications, tray).
10. GTK reads `gtk.css` once at app startup — theme changes are copy + symlink-swap, picked up on next launch.

## 7. Where the branch stands

`bar-sni-tray` is one commit, 58 behind `main`. That commit (plus the uncommitted diff) touches `bar/Bar.qml`, which `main` has reworked heavily since the fork (auto-hide, per-monitor workspaces, outline/glow) — **expect merge conflicts on rebase**. The natural next step: rebase `49c403b` onto `main` and port the `sni` tray part + `UseQApplication` pragma over. `origin/dev` has nothing unique left and can be deleted.

## Session artifacts

- Full subagent digests (unabridged, appended below): `HyprArch.md`, `QSArch.md`, `Greeters.md` in the omp session dir `~/.omp/agent/sessions/-.local-share-glyph/2026-11-29T15-57-30-111Z_01a22806-967f-7150-9ab9-8196ed4f0d21/`, transcripts `*.jsonl` alongside.

---

## Appendix A — Hyprland runtime, dotfiles, installer (full digest)
# Architecture digest — Hyprland runtime, dotfiles, installer

## 1. Hyprland runtime config assembly

The runtime config is Hyprland 0.56+'s **Lua config API**, rooted at `config/hypr/hyprland.lua` (installed as a dir symlink at `~/.config/hypr/hyprland.lua`, so all `require`s resolve inside `~/.config/hypr/`).

- `hyprland.lua:2` — `hl.monitor({output="", mode="highres", position="auto", scale="auto"})`: Hyprland picks monitor scale itself.
- `hyprland.lua:8-18` — loads in this order: `env` → `general` → `input` → `misc` → `animations` → `decoration` → `group` → `execs` → `rules` → `gestures` → `keybinds`. Every file calls `hl.config({section = {...}})` (tables merge/accumulate), `hl.bind(...)`, `hl.window_rule/layer_rule/animation/curve/monitor/gesture`, `hl.env`.
- `hyprland.lua:20-22` — **last**, if `~/.config/hypr/user.lua` exists it is `require("user")`d on top of everything (see §4).
- Content by file: `env.lua:4-23` env vars (QT_QPA_PLATFORMTHEME=qtengine, cursor, GDK/QT/SDL/Clutter backends, XDG session); `general.lua:3-33` dwindle layout, gaps/border from `vars`, crimson→rose 135° gradient active border, wine inactive; `input.lua:3-26` kb `us,ru` with alt+grp toggle, touchpad; `misc.lua:3-32` background = `scheme.void`, `cm_auto_hdr=0` (comment: fullscreen Chromium caused a HDR modeset stall), `session_lock_xray`; `animations.lua:8-32` four bezier curves + leaves (speeds 3–6, workspaces `slidevert`); `decoration.lua:3-27` blur size 8/passes 2, red-glow shadow (`crimson` @ 12% alpha); `group.lua:4-31` group bar (Grenze Gotisch, red gradients); `execs.lua:4-36` on `hyprland.start`: `rice start` (starts whichever Quickshell shell is selected), gnome-keyring, polkit-gnome agent (only when shell ≠ glyph), cliphist text+image watchers, `trash-empty 30`, cursor, geoclue, mpris-proxy; `execs.lua:39-59` `window.title`/`window.open` listeners float+resize Bitwarden (20×54%, exact match) and PiP windows via `fn.resizer`/`fn.move_actions`.

**`variables.lua`** (`config/hypr/variables.lua:16-128`) is the single tunable table every other file reads (`local vars = require("variables")`): shell paths (`rice`, `lockCmd = rice .. " lock"`, `:9-11`), default apps (`terminal = "kitty"` — deliberately the *shared* kitty instance, ~230 ms, due to a GL-after-sleep bug `:27-28`; `browser`/`fileExplorer` are `gtk-launch x-scheme-handler` shells `:30-32`; `apps = {sysmon, music, communication}` for special workspaces `:39-43`, read **on keypress** so user.lua can swap them), touchpad/blur/shadow/gaps/window styling, `volumeStep=5`, cursor, `sleepGestureCmd`, and the whole `KEYBINDS` section of `kb*` key-combo strings (`:82-128`). It also requires `scheme.demonshot` and honors `DEMONSHOT_NESTED` for nested debugging sessions (`:6`).

**Shared contract with Quickshell** (the "rice" is shell-agnostic; glyph/demonshot shells run over this one hypr config):
- The shell lays its own look on top at runtime via `hyprctl eval` (`Theme.qml:283,309-311`); `hyprctl eval` emits no `configreloaded`, but `hyprctl reload` reverts to `variables.lua` defaults and the shell re-applies (`shell.qml:91-92`).
- `Theme.workspaces()` sets the hypr-VM globals `glyph_ws_limit`/`glyph_ws_wrap` (`Theme.qml:309`), read by `functions.lua:4` `ws_limit()` — so the workspace count/wrap toggle in System → Workspaces rebinds behavior in hypr.
- All panel binds dispatch `hl.dsp.global("shell:<name>")` — "registered by whichever shell is alive; what it doesn't have stays silent" (`keybinds.lua:4`).
- The System → Workspaces page **greps `keybinds.lua`/`variables.lua` on disk** to enumerate `fn.toggle_special("…")` binds, their keys and apps (`WorkspacesPage.qml:21-25`) — the repo files are a data source, so keep `hl.bind(vars.kbX, fn.toggle_special("name"))` in that shape.
- `~/.config/demonshot/` is the shared per-user state dir the shells own (rules.json, hypridle.conf, kitty.conf overlay) — created by `install.sh links()` (install.sh:452).

## 2. The `hl` API surface (as used here)

`hl` (Hyprland's global): `hl.config(table)` merge, `hl.env(k,v)`, `hl.bind(combo, action, opts)` with opts `{release, locked, repeating, non_consuming, ignore_mods, mouse}`, `hl.unbind`, `hl.dispatch(action)`, `hl.exec_cmd`, `hl.on("hyprland.start" | "window.title" | "window.open")`, `hl.animation/curve/window_rule/layer_rule/gesture/monitor`, `hl.version()`, `hl.get_active_window/monitor/workspace()`, `hl.get_workspaces()`. Dispatch actions (`hl.dsp`): `focus{workspace|direction}`, `window.{move|resize|float|center|pin|close|fullscreen|drag|swap|cycle_next|set_prop}`, `group.{next|prev|toggle|lock|lock_active}`, `workspace.toggle_special`, `global(name)`, `exec_cmd`.

`config/hypr/hyprland/functions.lua` is the rice's own `fn` helper module (`:131-140`):
- `wsaction(action, range, i)` `:6-24` — Super+N focus / Super+Alt+N move, with 10-group arithmetic (group mode keeps the same in-group slot); plain Super+N is capped at `ws_limit()`.
- `wsstep(d, move)` `:28-44` — ±1 within the current group-of-10, wrap-around unless `glyph_ws_wrap == false`.
- `resize_by_screen(x%, y%)` / `resize_active_window(x%, y%)` `:46-65` — percent size args for `hl.dsp.window.resize`.
- `resizer(win, titlePattern, x%, y%, actions, exact)` `:67-77` — if title matches (Lua pattern or plain), dispatch given actions + resize to screen %, `keep_aspect_ratio`.
- `move_actions(win)` `:79-104` — PiP placement: scale window to ~¼ monitor height (min 200×150), bottom-right with 3% offset.
- `toggle_special(name)` `:108-119` — toggles `special:<name>`; if empty, launches `vars.apps[name]` **after** showing (order matters: hypr opens new windows where focus was at launch time).
- `record(region, sound)` `:122-129` — gpu-screen-recorder toggle via `pkill -INT`, slurp for region, saves to `~/Videos`.

## 3. Keybind map (keybinds.lua, grouped)

**Shell panels** (→ `shell:<name>` globals): Super tap (release) = launcher `:7`; ~50 mirror binds send `shell:launcherInterrupt` non-consumingly because "bindin catchall is broken since 0.55" `:10-25`; `kbAltar` Super+Space altar/deck `:28`; Super+I settings, Super+Tab overview, Super+N ward, Super+P pact (VPN), Super+A quick settings, Super+Shift+W wallpapers `:29-34`; power menu `kbSession` (Ctrl+Alt+Del) + `kbPower` (Super+Esc) `:35-36`; lock `kbLock` Super+L / restore Super+Alt+L (`locked=true`) `:37-38`; brightness XF86 → `shell:briUp/Down` (locked, repeating) `:41-42`; playerctl play/next/prev/stop (XF86 + Ctrl+Super, locked) `:45-52`; `rice kill` Ctrl+Super+Shift+R / `rice restart` Ctrl+Super+Alt+R `:55-56`; screenshot Print/Super+Shift+S → `shell:shot` `:159-160`; clipboard Super+V, charms Super+Period `:193-194`; Super+Alt+F12 test notification `:202-209`.

**Workspaces**: `kbGoToWs`+1..0 / `kbMoveWinToWs`+1..0 / group variants `:58-64`; ±1 via Super+mouse_up/down, Super+Page_Up/Down, `kbPrevWs/kbNextWs` (Ctrl+Super+Left/Right, repeating) `:67-72`; ±10 Ctrl+Super+mouse `:75-76`; move-window ±1 Super+Alt+Page/mouse, Ctrl+Super+Shift+Left/Right `:79-84`; to special: Ctrl+Super+Shift+Up / Super+Alt+S `:87-89`; off special: Ctrl+Super+Shift+Down `:88`.

**Window groups**: Alt+Tab / Shift+Alt+Tab cycle, Ctrl+Alt+Tab group next/prev, `kbToggleGroup` Super+,, `kbUngroup` Super+U, lock Super+Shift+, with a 0.56-vs-0.57 API fork (`keybinds.lua:99-100`).

**Window ops**: focus Super+arrows, move Super+Shift+arrows, resize 10% steps Super+ and Super+Alt+arrows (repeating), Super+mouse:272 drag-move (tiled too), `kbResizeWindow` (Super+X) mouse resize, center / 55×70%+center, `kbWindowPip` (float+pin+move), `kbPinWindow`, `kbWindowFullscreen` / bordered (maximized), `kbToggleWindowFloating`, `kbCloseWindow` Super+Q `:103-142`.

**Special WS toggles**: `kbSpecialWs` Super+S → special, `kbSystemMonitorWs` Ctrl+Shift+Esc → sysmon, `kbMusicWs` Super+M → music, `kbCommunicationWs` Super+D → communication, `kbTodoWs` Super+R → todo `:145-149`.

**Apps**: `kbTerminal` Super+T kitty, `kbBrowser` Super+W, `kbEditor` Super+Shift+K (no default — empty opens nothing), `kbFileExplorer` Super+E, Ctrl+Alt+V pavucontrol `:152-156`.

**Utilities/audio/power**: record (Super+Alt+R w/ sound, Ctrl+Alt+R, Super+Shift+Alt+R region) `:161-163`, hyprpicker, `hyprctl kill`; lid switch → shell `:168-169`; mic/sink mute + volume via wpctl (locked, repeating) `:170-187`; Super+Shift+L suspend-then-hibernate (locked) `:190`; cliphist paste via ydotool (deliberately **not** locked — would type last clip into the lock's password field, `:195-199`).

**Configurable via variables.lua**: every `kb*` combo (27 keys, `variables.lua:88-128`), `volumeStep/volumeMax`, `sleepGestureCmd`, the app strings, and the `apps` table.

## 4. user.lua contract

- Loaded last by `hyprland.lua:20-22` (io.open probe + `require("user")`); gitignored (`.gitignore:2`), so `git pull` never touches it; README `:244, :306` states local edits to *tracked* files make `--update` stop — personalization belongs here.
- It can override **anything later**: `require("variables").apps.*` (effective immediately — binds read apps on keypress, `variables.lua:36-37`), new `hl.bind`s, `hl.unbind` (footgun: clears *every* action on the combo, incl. launcher interrupts — user.lua:31 comment), and `hl.config`/`hl.curve`/`hl.animation` (merge later → win over the rice's). README example: `apps.editor = "codium"`, `hl.bind("SUPER + G", hl.dsp.global("shell:game"))`.
- **The untracked `.bak-20261129*` files** are three local checkpoints of this machine's personal user.lua from 2026-11-29 (gitignore keeps `user.lua` only, so the baks sit untracked): `user.lua.bak-20261129` = the original 23-line personal set (Super+Return terminal, vim HJKL focus, Super+L freed → Ctrl+Super+L lock, Super+Z voxtype *single toggle*); `.bak-20261129-fix2` = + the ML4W "muscle memory" block (Super+T float, Super+M maximize, Super+N music, 25% resize, window swap, Super+Shift+1..0 move) with the launcher↔deck swap gated by a **Lua-local `combo` variable**; `.bak-20261129-preanim` = fix2 minus the animation section; current `user.lua` = preanim + ML4W curves/animations + deck gate moved into the **config VM** (`_G.superCombo` checked by `deck-tap.sh` via `hyprctl eval`, because "function bind actions don't fire on release binds", user.lua:74-77) + voxtype as press=start/release=stop.
- Note user.lua hardcodes `/home/adriel/.config/hypr/{deck-tap.sh,ws-anim.sh}` (user.lua:79,140) — not portable as-is.

## 5. Special files

- **`config/hypr/scheme/demonshot.lua`** — the "scheme" is a named 8-color palette table (void/crypt/wine/plum/rose/crimson/ash/bone, `:2-11`); the hypr config's *base* look belongs to the **demonshot** shell (one of several Quickshell shells selectable via `rice switch`; the shared state dir is `~/.config/demonshot`). `variables.lua` and `misc.lua` consume it; glyph's `Theme.apply()` overrides colors/borders/rounding at runtime (Theme.qml:278-282).
- **`config/quickshell/glyph/pam/lock`** — a PAM *service* file used by the lock screen: `lock.qml:31-33` feeds its `PAM` component `configDirectory: Quickshell.shellPath("pam")`; the service runs `pam_faillock preauth` → `pam_unix` (nullok) → `faillock authfail/authsucc`, i.e. unix password check with automatic lockout counting; failures surface in the UI ("what PAM said", lock.qml:21).
- **hypridle** — no config in the repo; **generated at runtime** by the glyph shell's `Rules.idle()` (`settings/Rules.qml:188-198`) from `~/.config/demonshot/rules.json` (System → Idle page) into `~/.config/demonshot/hypridle.conf`, restarted only when the text changes (so a shell reload doesn't reset the idle counter); `lock_cmd = rice lock`, `inhibit_sleep = 3` (waits for the lock to be up before sleeping — monitor drop in the first 0.5 s kills the shell, comment `:184-187`), listeners for lock/DPMS/sleep. On this box: lock 180 s, DPMS 900 s.
- **`deck-tap.sh`** (untracked, personal) — invoked by the user.lua bind `hl.bind("SUPER + SUPER_L", exec_cmd(deck-tap.sh), {release=true})` (user.lua:79). On Super *release* it runs `hyprctl eval 'if not _G.superCombo then hl.dispatch(hl.dsp.global("shell:altar")) end'`: a clean Super tap opens the deck; any Super+<key> had first set `_G.superCombo = true` via mirror binds (user.lua:85-96) and bare Super press clears it (user.lua:80). `hyprctl eval` emits no `configreloaded`, so the shell's re-stomp logic never fires. It self-exports `HYPRLAND_INSTANCE_SIGNATURE` from `$XDG_RUNTIME_DIR/hypr/` if absent (lines 5-8).
- **`ws-anim.sh`** (untracked, personal) — launched by `hl.exec_cmd` at the end of user.lua (`:140`). `sleep 3`, then `hyprctl eval` re-applies the ML4W workspace animation (speed 1.5, `menu_decel`, `slidefade 90%`), beating glyph's `Theme.workspaces()` which re-asserts speed 5/standard after every configreloaded. Race noted in comments: a `rice restart` re-stomps it until the next config reload.

## 6. install.sh (43 KB, 817 lines)

Pure bash, `set -Eeuo pipefail`; one password then a sudo-keeper background loop re-validates every 50 s (install.sh:367-375); **every** machine mutation goes through `run()` so `--dry-run` only prints (install.sh:85-88); `trap ERR` stops with one plain sentence and tells you it's safe to re-run.

**Flags** (install.sh:752-766): `--dry-run`, `--yes/-y`, `--uninstall`, `--update` (internally `--update-rest <oldsha>` after the pull), `--report`, `--links`, `--file-manager`, `--login-screen`, `--lock-greeter`, `--dial-greeter`, `--sddm`, `--fix-plasma`. Defaults: `SETUP=recommended LOGIN=greeter FILES=thunar BROWSER=zen EXTRAS=(wallpapers)`, `MIN_HYPRLAND=0.56`.

**Phases (default install**, `:808-816`): `check_machine` (requires pacman/Arch, prints OS/RAM/GPU/current DM, curl internet check, repo Hyprland ≥ 0.56) → `explain` → `choose` (recommended/custom/minimal menus — custom asks login screen, file manager Thunar/Dolphin/Strata, browser zen/firefox/chromium/chrome/keep, and extras ticks: wallpapers, telegram, spotify+spicetify, vpn (clash-verge), ufw firewall, cava, ddcutil, pywalfox, tmux) → `summary` (accept/change/cancel loop) → `sudo_once` → `packages` → `services` → `links` → `default_apps` → `login_screen` → `sleep_tip` (NVIDIA+s2idle warning) → `finish`.

**Packages** (install.sh:32-52): base (base-devel git curl jq python) · session (hyprland, hypridle, hyprsunset, hyprpicker, xdg portals, quickshell, polkit-gnome, gnome-keyring, geoclue, upower, xdg-user-dirs/utils) · audio/net/bt (pipewire trio, wireplumber, networkmanager, bluez, power-profiles-daemon) · system (python-dbus, python-gobject, pacman-contrib) · util (brightnessctl, playerctl, wl-clipboard, cliphist, grim, slurp, swappy, imagemagick, libvips, libqalculate, gpu-screen-recorder, ydotool, libnotify, trash-cli, gtk3, pciutils) · terminal/console (kitty, fish, starship, fastfetch, btop, eza, zoxide, direnv) · drives (udisks2, gvfs+mtp+gphoto2, udiskie, ntfs-3g, exfatprogs, dosfstools) · pavucontrol · fonts/icons (JetBrainsMono Nerd, noto family, papirus, adw-gtk-theme); AUR: qtengine, darkly-bin, bibata-cursor-theme-bin (yay built from the AUR if missing). pulseaudio modules + pulseaudio removed with `-Rdd` *before* so pipewire-pulse can replace it (`:383-388`).

**Services**: system `NetworkManager bluetooth power-profiles-daemon`; user `pipewire-pulse.socket wireplumber ydotool`; `usermod -aG input,video`; `xdg-user-dirs-update`; the pacman hook; `ufw` if the firewall extra.

**Where things are written** — the `LINKS` table (install.sh:60-78), all symlinked with pre-existing targets moved to the **backup dir `$HOME/.dots-backup-YYYY-MM-DD_HH-MM`** (install.sh:20, 433-450): `config/hypr→~/.config/hypr`, `config/quickshell/glyph→~/.config/quickshell/glyph`, `config/quickshell/rice→~/.config/quickshell/rice` + `rice→~/.local/bin/rice`, `config/kitty→~/.config/kitty`, `config/qtengine→~/.config/qtengine`, and per-file from `glyph/term/`: qtengine.colors, starship.toml, fastfetch, btop, cava, gtk-3.0/gtk.css, **gtk-4.0/gtk.css** (dir exists on main; on this branch the gtk-4.0 file is present too — `ls` shows it), fish conf.d progress, `config/fish/*→~/.config/fish/*`, `config/fonts→~/.local/share/fonts/glyph`. Also: creates `~/.config/demonshot`, `~/.local/state/rice` (+ writes `shell=glyph`), `~/Pictures/Wallpapers` (+ copies starter wallpapers), `fc-cache -f`, gsettings dark-mode. `--sddm` copies `config/sddm/glyph` to `/usr/share/sddm/themes/glyph` (a copy — the sddm user can't read $HOME) + `/etc/sddm.conf.d/zz-glyph.conf`. Greeters are installed by their own `config/greeter[-dial]/install.sh` (covered by the Greeters scout); `switch_dm` records the previous DM in `~/.local/state/rice/previous-dm` and only then disables it.

**`--update`** (`:556-596`): records old HEAD, `git pull --ff-only` (local edits in tracked files → clean stop), then re-execs itself as `--update-rest <old>` (bash reads the new file fresh). `update_rest` prints the rice changelog (`git log old..HEAD`), installs *only* newly required packages (`pacman -T` against the new lists), re-adds a missing pacman hook, reruns `links()`, re-runs the greeter installer **only if** the greeter's own files or `glyph/lock|Theme|components` changed (git diff watch patterns, `:570-572`), and runs `rice restart` when inside a Hyprland session. So "rice changes" = pull + changelog + delta packages + conditional greeter refresh; system updates stay the user's (or the System → About "update everything" flow).

**`--uninstall`** (`:700-726`): removes only links pointing into the repo (or at `~/.local/state/rice/glyph/*` — the shell's recolored gtk/qt copies), restores files from the *oldest* `.dots-backup-*`, re-enables the previous DM from `previous-dm`, removes the pacman hook; packages stay.

**`--fix-plasma`** (`:585-683`): (a) Wi-Fi — Plasma kept PSKs in KDE Wallet (psk-flags 1) or asking every time (flag 2); it reads each network's PSK with `kwallet-query` from the wallet's "Network Management" folder, key `"{uuid};802-11-wireless-security"` JSON `.psk` field (`wallet_psk`, `:599-605`), then `nmcli connection modify … psk-flags 0 psk=… permissions ""` so the profile connects pre-login; wallet-found ones are pre-ticked. (b) Adds `NotShowIn=Hyprland;` to any user autostart entry referencing `xwaylandvideobridge`.

**`--report`**: read-only diagnostic (system, hypr version, DM, network services/resolv, nmcli profiles with psk-flags, scrubbed journal tail, lock state) — no passwords or network names.

## 7. Dotfiles, one paragraph each

**Kitty** (`config/kitty/`): `kitty.conf` — JetBrainsMono Nerd 11, block cursor, warm 16-color palette (red = the accent), 0.8 opacity; it `include`s `~/.config/demonshot/kitty.conf` (line 33) — a **shell-owned overlay file** that glyph's `Theme.apply` (or demonshot's Rules) rewrites with 16 ANSI + font/padding on every theme switch, then kitty reloads; `cursor_trail 3` etc. are re-asserted *after* the include on purpose (lines 35-39). Local uncommitted changes: `background_opacity 1→0.8` + `dynamic_background_opacity yes`, dropped `window_padding_width 18 20` for `8`, dropped `shell fish` (fish is now the login shell), added `bold_font/italic_font auto` and 950×500 initial size. Custom kittens: `search.py` (Ctrl+F / kitty_mod+F, hsplit search, vendored from trygveaa/kitty-kitten-search, GPLv3) and `scroll_mark.py` (headless remote-control result handler for scroll marks).

**Fish + starship**: `config/fish/config.fish` puts `~/.local/bin` on PATH (where `rice` and the installer live — "Arch doesn't put it in PATH"), then, if present: starship init, direnv, zoxide-as-cd, eza `ls` alias, `cava → ~/.config/cava/dots` alias, a wall of git/ls abbrs, and foot's `mark_prompt_start`. `fish_greeting.fish` runs `fastfetch` in place of the default greeting. The prompt itself (`glyph/term/starship.toml`) is the minimal "dir ›" concept — grey dir, white branch, white `›`, red on error — linked into `~/.config/starship.toml` by the `rice` script, which also re-links fastfetch/btop/cava/gtk/qt config per active shell and rebuilds the "Rice" icon theme (Papirus-Dark with tinted folders, `rice:40-64`).

**Fonts** (`config/fonts/`): Doto (variable, `ROND` axis — the glyph title face per `rice.json` "title": "Doto"), Space Grotesk (text face), Space Mono, under the SIL OFL (`OFL.txt`). Linked as a directory to `~/.local/share/fonts/glyph` (a fontconfig user dir) and `fc-cache -f`'d at install; the `fc-cache`-written `.uuid` is gitignored (`.gitignore:5`) because every machine gets its own.

**Pacman hooks** (`config/pacman/rice-notify.sh`): `install.sh` writes `/etc/pacman.d/hooks/glyph-rice.hook` (Trigger: `Operation=Upgrade, Type=Package, Target=*`; Action: `PostTransaction`) which runs the script **as the user** via `runuser` (root shouldn't execute code from $HOME, install.sh:424 comment). The script dedupes per minute (yay invokes pacman several times) via a timestamp file in `~/.cache`, does `git fetch` (8 s timeout) in the rice repo, counts `HEAD..@{u}`, and prints "Glyph rice: N new change(s). To get them, run: rice update" — it only informs, never updates, and can never fail a package transaction (every path exits 0).

**Qt engine colors** (`config/qtengine/`): `config.json` selects the Darkly style, the "Rice" icon theme, and pulls colors from `~/.config/qtengine.colors` (a linked copy of `glyph/term/qtengine.colors`, recolored by the shell on theme change; QT apps pick it up on next launch because `env.lua:4` sets `QT_QPA_PLATFORMTHEME=qtengine`); menus-with-icons on, single-click off. The matching dark GTK base is `glyph/term/gtk-3.0/gtk.css` linked to `~/.config/gtk-3.0/gtk.css` with `adw-gtk3-dark` set as the gsettings theme.

## 8. tests/

**Not present in this checkout.** The working tree (branch `bar-sni-tray`) has no `tests/` directory and no test files tracked at HEAD; on `main` there are three, each a pure-logic test of a shell helper with no hardware/QS needed: `tests/test_bento.mjs` (node, assert — home bento grid layout/placement/swap from `glyph/bento.js`: hole-preserving order layout, free placement, clash/overflow "off grid", wide-widget row pulls), `tests/test_sizes.mjs` (node, assert — `glyph/settings/sizes.js` resolution choices: every suggested scale > 1 is a multiple of 1/120 yielding whole-pixel sizes below the screen), `tests/test_ear.py` (python `unittest` — the `glyph/ear` Bluetooth earbud-battery helper: fragmented SOCOM-style frames, charging bit, invalid/missing replies, disconnect → SystemExit). Run as `node tests/test_bento.mjs` / `node tests/test_sizes.mjs` and `python3 tests/test_ear.py` (unittest discovery); the files must be fetched from `main` before running. Separately, README.md:70-101 is a manual "Tested / Not tested" matrix (installer dry-runs in a fake home, real boots of the Dial greeter, `--update` in a sandbox, `--fix-plasma` on throwaway profiles, etc.).

### Footguns worth remembering
1. `require`s in the hypr Lua config are relative to `~/.config/hypr/` (the symlinked `config/hypr` dir); anything added there is picked up by every `rice`/Hyprland restart.
2. `hl.unbind` wipes all actions on a combo (incl. the launcher-interrupt mirrors) — re-add the interrupt after any custom rebind of a Super+key.
3. Release binds only fire dispatcher actions (`hl.dsp.*`), not Lua-function binds — hence `_G.superCombo` + `deck-tap.sh`.
4. Editing tracked hypr files blocks `install.sh --update` mid-flight; personal config belongs in `user.lua` (or in the shell's `rules.json`, which survives updates in `~/.local/state/rice`).
5. `~/.config/demonshot/{hypridle.conf,kitty.conf,rules.json}` are machine-generated — never edit by hand, change via System → settings.
6. user.lua's `deck-tap.sh`/`ws-anim.sh` paths are hardcoded to this home.

---

## Appendix B — Quickshell shell architecture (full digest)

# Glyph Quickshell — Architecture Digest

## 1. Entry: `config/quickshell/glyph/shell.qml`

- **`//@ pragma UseQApplication`** (shell.qml:1) — runs under QApplication, not a bare Quickshell runtime, *because the SNI tray right-click menus are Qt `QMenu` popups* (the bar-sni-tray feature).
- **`//@ pragma IconTheme Rice`** (shell.qml:3-4) — uses the shell's own icon theme (`~/.local/share/icons/Rice`, built by `rice` from Papirus-Dark); Qt falls back to `hicolor` only if it fails.
- **`ShellRoot`** (shell.qml:56) declares `settings.applicationName "glyph"` and the IPC namespace. Eager singletons: `Launcher`, `Quick`, `Agent`, `Auth`, `Glyph`, `Buds`, `Deck`, `Shot`, `Vpn`, `Welcome` (via `Lazy`). Deferred the same way: `overview`, `power`, `prefs`, `system`, `cal`, `clip`, `charms`, `walls` (shell.qml:57-67).
- **`Lazy.qml`** — builds on first `.get()`, releases when `!open && hidden` after 60 s (10 s in Lite) (Lazy.qml:16-27).
- **Per-screen**: `Variants { model: Quickshell.screens }` → one `Back` (grid + wallpaper) + `Home` + `Hot` (hot edge) + `Bar` per screen, with `Connections` wiring `bar` to `launcher`, `quick`, `power`, `cal` (shell.qml:76-92). So the bar is genuinely per-monitor.
- **Shortcuts**: inline `GlobalShortcut` component `Shortcut { appid: "shell" }` (shell.qml:175+): launcher = *tap* Super (with an `launcherArm`/`launcherInterrupt` trick so Super+key chords don't open it), `altar` Super+Space (deck), quick Super+A / ward Super+N, settings Super+I, shot, pact (vpn Super+P), clip Super+V, charms Super+Period, wall Super+Shift+W, overview Super+Tab, game, plus `lidClose`/`lidOpen`.
- **Bootstrap order** (shell.qml:98-103, `Component.onCompleted`): `shell.hypr()` → `Rules.monitor/input/motion` + `Theme.apply()` + `Theme.workspaces()`; then `Theme.apps()`; `Rules.night()`; `Rules.idle()`. `hypr()` runs `hyprctl reload`-era Lua via `hyprctl eval` (Hyprland 0.56).
- **Re-sync**: `configreloaded` → `shell.hypr()`; `monitoradded/removed` → `Rules.reread()` (shell.qml:112-117). Any of the 5 color props changing → 300 ms debounce → `Theme.apply()` + `Theme.apps()` (shell.qml:120-122).
- **Single-instance/lock**: the shell itself has no lock; locking is a *separate process* (`rice lock`, see §10). The shell keeps a single instance by convention: `rice stop` kills every `qs` process for `shell.qml` and waits, because extra copies double-draw and hold the D-Bus names (notifications, tray) — the new shell never gets them (rice/rice, `stop()`).

## 2. Style system

**Sources** — `Theme.qml` (singleton) `state` (JsonAdapter) persisted to **`~/.local/state/rice/glyph.json`** (`riceState` FileView, Theme.qml:144, 166-190):
1. **Nothing** (`state.paint: ""`): black / white / one red, all surfaces greys 0.05–0.85 (Theme.qml make()).
2. **Wallpaper** (`state.paint: "wall"`): dynamic palette from the wallpaper. `ColorQuantizer` (depth 4, 64 px) runs on the current wallpaper when `state.paint === "wall"` (shell.qml:127-138) → `Theme.pick(colors)`: hue-voting over the 16 quantized colors, chroma > 0.12, hue clusters ±15°, up to 4 tones ≥30° apart → `state.tones`. `Schemes.dynamic(tones, variant)` (schemes.js) turns them into a full palette (backgrounds darkened to the blackest tone, accent = most voted hue, **ANSI rotated toward the accent** up to 15° so the terminal harmonizes).
3. **Palettes** (`state.paint: "scheme"`): curated sets in `schemes.js` (catppuccin×4, rosepine×3, gruvbox×2, nord, dracula, tokyonight, everforest, kanagawa), each with a **light/dark pair** in the same group, 7 greys `bg..fg`, `accent`, `red`, 16 ANSI. Variants (monochrome, neutral, tonalspot, rainbow, content, fidelity, fruitsalad, expressive, vibrant) remap the base via `Schemes.variant()`, with OKLCH conversions for desaturation.

**Color computation/propagation**: `Theme.make()` (Theme.qml) produces `bg,s1,s2,s3,mute,grey,fg,ink,accent,red` + computed `glow/scrim/dim`; every prop has a 600 ms `ColorAnimation` on `Behavior` (glide) so a theme switch animates. Fonts: **Doto** (dot face, variable `ROND 100 wght 900`), **Space Grotesk** (ui), **Space Mono** (mono), **JetBrainsMono Nerd Font** (nf). Scale `s = min(max/1920, min/1080)` of the first screen (Theme.qml) — the entire UI is laid out on a 1920×1080 canvas (`components/Stage.qml` scales it); all window sizes are `ceil(x * Theme.s)`.

**Light/dark/Extra Dark**: `pair()`/`setLight()` swap to the paired palette; **Extra Dark** (`st.extraDark`) is a dark-only option: pure black background, surfaces scaled to 0.7–0.8× (`Schemes.extraDark`, schemes.js). Wallpaper "looks" (matrix, mono, color, color-dots) + glass/ribbed + wave transition are shader params on `wall.frag`.

There is **no emoji.py for Material You** — `charms/emoji.py` is a generator that regenerates the emoji table in `charms.js` from Unicode `emoji-test.txt` + CLDR words. The Material-You-style extraction is exactly the ColorQuantizer→`pick()`→`dynamic()` pipeline above.

**Applying the style outward** — `Theme.apply()` (Theme.qml): writes Hyprland via `hyprctl eval` Lua (gaps, border colors, rounding, blur, shadow, group bar, background), writes a kitty include file to `~/.config/demonshot/kitty.conf` + `pkill -USR1 kitty`, writes a tmux `theme.conf`, and `Theme.workspaces()` sets `glyph_ws_limit`/`glyph_ws_wrap` globals that Hyprland's `functions.lua` reads. `Theme.apps()` sets gsettings `color-scheme`, color-substitutes copies of `term/gtk.css` + `term/qtengine.colors` into `~/.local/state/rice/glyph/` and swaps the `~/.config` symlinks (only if a link exists — a user's real file is never touched), and writes `pywalfox` colors.

**Persistence** (three files):
- `~/.local/state/rice/glyph.json` — `Theme.state` (~50 props: paint, accent, light, extraDark, variant, wallpapers, deck/widgets/bar lists, barAt, wsCount, barTitle, barHide, dnd, caffeine, gameAuto, bud*, …).
- `~/.config/demonshot/rules.json` — `Rules.store` (settings/Rules.qml:8, 34): the "house rules" shared with the parent demonshot rice — per-screen monitor/scale/hz/refresh/vrr, gaps, border, blur, shadow, idle timeouts, power modes, lid action, night light, input repeat, autoMount.
- `~/.local/state/rice/shell` — the active rice shell name (rice switcher).

## 3. Bar: `bar/Bar.qml`

- `PanelWindow`, one per screen (Variants). Placement per `Theme.state.barAt` (Theme.qml): **left/right** (vertical 78 px pill, full height) or **top** (horizontal, 78 px). Experimental **auto-hide** per screen (`state.barHide`): layer `exclusionMode: Ignore`, a 2 px invisible hit strip, `slide` 0→1 animated (Bar.qml:33-46).
- Content left→right (top: rotated): **mark** = `Ring { n: 16 }` of dots with a center dot — the launcher trigger; center dot turns red while `Sys.live` (recording/mic). **Workspaces**: dots for `min(wsCount, max(6, active, occupied))`; current stretches into a 28 px white pill, occupied grey, empty a line; click → `go(n)` via `hyprctl dispatch workspace`. **Mouse wheel over the dots** switches workspaces (swipe support: pixelDelta × 0.4) — implemented with a `MouseArea`, because *`WheelHandler` receives no wheel events on layer-shell surfaces* (Bar.qml:64-90). **Window title** (`appId · title`, rotated 90° on side bars, `state.barTitle`). **Clock**: Doto digits (`Theme.hh` 12/24), day of week; click → `cal`.
- **Tray**: `Pile` of `Loader`s over `Theme.state.bar` part names (layout, wifi, bluetooth, sound, notes, battery, mode, power, cat, tray). Each part is an inline subcomponent; e.g. `cat` is a `RunCat` `AnimatedImage` whose frame rate scales with `SysStats.cpu`.
- **SNI/AppIndicator tray (branch feature)** — inline `Component sniC` (Bar.qml:~243-280): a `Repeater` over **`SystemTray.items`** (Quickshell's SNI service); each item draws its `icon` as an `Image`; **left click → `item.activate()`**, **right click → `item.display(bar, x, y)`**, which pops the app's `DBusMenu` *at the icon's position inside the bar window* as a Qt `QMenu` — this is what forces the `UseQApplication` pragma in shell.qml.
- `quick` part → `quick.toggle()` (the quick settings panel); sound part has wheel-volume via `Notch` (wheel accumulator, 120/notch, hi-res wheels send 15 px per click so they're accumulated).

## 4. Panels (trigger → what → how)

All are `Lazy` singletons that open a `PanelWindow`/`FullScreenWindow` with **exclusive WLR keyboard focus while open** (`WlrKeyboardFocus.Exclusive`/`None`) and animate their own `t` (the `glyph` layer is `no_anim` in hypr, so they don't get Hyprland animations — `shown && mapped ? 1 : 0` pattern, plus a ~20 ms `mapped` timer before the first frame, since layer-shell surface creation of the first frame is slow).

- **launcher/Launcher.qml** — *Super tap*. App + file fuzzy search (apps from `Theme.apps()`' `.desktop` scan + `Theme.styles` sections for the current look); Super+key accelerators launch directly. The one place "which apps exist" is computed.
- **quick/Quick.qml** — *Super+A / Super+N, or hovering the hot edge (`Hot.qml` peek mode)*. Pill list (wifi, bluetooth, sound, night light, airplane, caffeine, buds/ANC, lock, record, dnd): wifi/bt via `Quickshell.Networking`/`Bluetooth` + right-click `Picker.qml` (network/adapter lists); sound via `Quickshell.Audios` (wheel = volume, right-click `Out.qml` sink/source picker); record via `Rec.qml` (`gpu-screen-recorder`); lock → `rice lock`; gear → `system`, power → `power`.
- **deck/Deck.qml** — *Super+Space or bottom hot edge*. Center-bottom dashboard, sections from `Theme.state.deck` (clock, weather, perf, net, media), height 232; the "altar".
- **overview/Overview.qml** — *Super+Tab*. Workspace tiles with live window snapshots; drag a window tile to move it between workspaces; `+`/`−` adjust `Theme.state.wsCount`; `settingsRequested` → System workspaces page.
- **shot/Shot.qml** — *Super+Shift+S* (Hyprland binds it to `shell:shot`). Screenshot: capture region → chips → `Editor.qml` (pen/arrow/rect/blur/text in the rice's dot inks; bakes edits via `grabToImage`) → clipboard; or **record** mode.
- **clip/Clip.qml** — *Super+V*. `cliphist` history panel, filter chips, paste-to-clipboard.
- **charms/Charms.qml** — *Super+Period*. Kaomoji/emoji/symbol picker from the table in `charms.js` (regenerated by `charms/emoji.py`).
- **wall/Walls.qml** — *Super+Shift+W*. Full-screen wallpaper previewer: dot wave, looks/glass/pitch/brightness controls; picking a wallpaper copies it into `~/.cache/glyph/walls/` (magick) and sets `Theme.state.wall` — which drives the Material-You `pick()` pipeline.
- **cal/Cal.qml** — *click the bar clock*. Calendar + a focus/pomodoro timer backed by the `Focus.qml` singleton.
- **power/Power.qml** — *Super+Esc*. lock (`rice lock`), sleep, suspend, reboot, shutdown, logout — `quickshell` `Process`/detached `systemd-inhibit`d commands.
- **lock/** — separate process (`rice lock`): `lock.qml` (ShellRoot) + `lock/LockSurface.qml` (dot grid + clock + unread count from `Notes.qml`) + `lock/Pick.qml` (password dot keyboard). Auth via **`PamContext`** with `configDirectory: shellPath("pam")` (the `pam/lock` file). Quirks: `settings.watchFiles: false` so hot-reload doesn't recreate the `WlSessionLock` (process would hang), and exit on `onSecureChanged` because `lockedChanged` doesn't fire after unlock in Quickshell 0.3.2 (lock.qml). "Unlocked — we exit"; Hyprland keeps the screen black if the lock crashes, `Super+Alt+L` restarts it.
- **welcome/Welcome.qml** — first-run key list, shown once (`state.welcomed`).
- **vpn/Vpn.qml** — *Super+P*. Talks to **clash-verge** tray via `QsMenuOpener` (a menu-automation helper), and to the **mihomo core** over its Unix socket (traffic, per-connection stats, proxy switching), reads `profiles.yaml`, handles portal pages.
- **buds/Buds.qml** — Nothing/CMF earbuds: card on Bluetooth connect, battery ring, EQ; the "ear" protocol runs `./ear` (a Python Bluetooth-RFCOMM script, `Sys.earRun`) for battery/ANC queries.
- **glyph/Glyph.qml** — no key: the **edge OSD**. Volume/brightness edges (or "island" pills) slide from screen edges; a dynamic-island-style **notification island** (card stack); power events; a **bottom progress bar** fed by `qs ipc … call progress start/set/end` from terminals (see §9) via the `IpcHandler` here.

**Running system commands from QML** (the shared toolkit in `Sys.qml`): `Quickshell.execDetached` for fire-and-forget, `Process` + `StdioCollector` for one-shot JSON (e.g. `hyprctl -j | jq`), `Process { running: true }` + `SplitParser` for long-lived streams (`cava`, `udiskie`, `udevadm monitor`), and `hyprctl eval` with Lua for anything the Hyprland 0.56 scripting layer exposes.

## 5. System app: `system/`

- **System.qml** (Super+I): sidebar of sections — NETWORK, BLUETOOTH, SOUND, DISPLAY, DRIVES, WORKSPACES, POWER, [BATTERY], INPUT, IDLE, [FIREWALL if ufw present], APPS, ABOUT — each an inline `Component`; "customize the rice" → `prefs`.
- **Pages** (one line each):
  - **NetPage** (385 lines, the big one) — nmtui-alike: scan via `Quickshell.Networking`, connection list via `nmcli`, `Edit.qml` for full editing; the field model is **`conn.js`** (see below).
  - **BtPage** — scan/pair/forget/trust via `Quickshell.Bluetooth`; pairing codes answered by **agent.py** over D-Bus.
  - **SoundPage** — PipeWire sinks/sources/streams (`Quickshell.Audios`), volume + balance, per-app volume.
  - **DisplayPage** — brightness (live from sysfs via `Backlight.qml`), scale, refresh, VRR, night light, multi-monitor arrangement → written to `Rules` (rules.json) and applied by `Rules.monitor()`.
  - **DrivesPage** — `udisks2` mount/open/eject, auto-mount toggle (starts/stops the `udiskie` process in shell.qml).
  - **WorkspacesPage** — wsCount, wrap, bar display, animation, special workspaces (read from Hyprland config variables).
  - **PowerPage** — four power **modes** (off/eco/custom/ultra) via `Rules.modes`; "ultra" = power-saver + 60 Hz + no animations.
  - **BatteryPage** — charge ring, health, cycle count, charge type/thresholds (root parts via `pkexec`).
  - **InputPage** — keyboard repeat delay/rate as live rings (applied to Hyprland).
  - **IdlePage** — `hypridle` stages (awake → lock → off → sleep) with scale slider, via `Rules.idle()`.
  - **FirewallPage** — **ufw**: reads `/etc/ufw/user{,6}.rules` *without root* (parsing in `fw.js`); changes go through `pkexec ufw`.
  - **AppsPage** — default application per MIME type (`.desktop` `MimeType` scan).
  - **AboutPage** — system info probes; **update check**: `checkupdates` (pacman) + `yay -Qua`/`paru -Qua` for AUR, `git rev-list --count HEAD..@{upstream}` for the rice itself, and a **"update everything"** button that opens a titled kitty window running **`update.sh`**: faillock sanity check → `install.sh --update` (the rice) → `yay -Syu` / `sudo pacman -Syu` with a kernel-upgrade warning. Also selects the login greeter (greetd dial/lock, sddm) and rewrites `/etc/greetd/`.
- **agent.py** (D-Bus agent, spoken to by **Agent.qml** over JSON-lines stdio): registers on the session bus as **`org.bluez.Agent1`** (Bluetooth pairing — `KeyboardDisplay` pin entry) *and* as a **NetworkManager secret agent** (`/org/freedesktop/NetworkManager/SecretAgent`); watches for service restarts and re-registers; secrets are written into NM profiles via `save_secret`. **Auth.qml** is the matching **polkit** side: the shell registers its own `PolkitAgent` so sudo prompts appear in-panel; a `Timer` re-checks every 4 s and falls back to `polkit-gnome`'s agent if ours isn't registered.
- **conn.js** — the nmtui-style connection editor model: per-connection-type field groups, `visible(type, value)` logic, `writes()` → `nmcli connection modify` arg lists, and parsers for `nmcli -t -f` dumps (bond options, WireGuard peers, wifi security mapping).
- **fw.js** — ufw ruleset parsing: tuple lines from `user.rules`, `args()` validation for adding new rules, `conf()` for `/etc/default/ufw`.

## 6. Settings: `settings/Rules.qml` + `prefs/`

- **Rules.qml** is the rules engine: a `JsonAdapter` over **`~/.config/demonshot/rules.json`** (the single source of truth shared with demonshot; the FileView is waited on before first use, else the startup reader sees defaults — Rules.qml:29-34). It *enforces* (i.e. re-applies to Hyprland on top of the shared hypr config, via `hyprctl eval` Lua) — per-screen mode/position/scale, `vrr`, gaps in/out, border width/color, blur, shadow, special-workspace rules (`rule()`) — plus `night()` (spawns a `hyprsunset -t <warmth>` process over Hyprland's `hyprland-ctm-control-v1` protocol — needs the `hyprsunset` binary installed; there is no `misc.colortemp` option in Hyprland), `idle()` (hypridle stages), `motion()`/`input()` (animations, keyboard repeat), and the power `modes`. `reread()` re-parses on monitor add/remove.
- **`settings/sizes.js` does not exist in this tree** (`settings/` contains only `Rules.qml`; nothing references a `sizes.js`). The size logic lives in `Theme` (scale `s`) + `Stage` + per-panel layout code.
- **prefs/** (the "customize the rice" app, `Prefs.qml`): sections HOME / DECK / BAR / LOOK / STYLE / WINDOWS / SHELL. Widget kit: **Dial** (a number ring — `250 ms` debounce, or live), **Pick** (sliding segmented pill), **Toggle** (sliding pill), **Tray** (circular tray of widget-type icons), **Swatch** (color swatches), **Act** (action button), **Desk** (deck preview). Prefs pages write straight into `Theme.state` (persisted to glyph.json via the JsonAdapter) and `Rules.store` (rules.json) — e.g. the bar/deck/home section editors manipulate the `state.bar` / `state.deck` / `state.widgets` *string arrays* with move/cut/cycle/flip helpers, then the JsonAdapter persists. **`prefs/Keep.qml` is not present** in this tree (prefs/ has Act, Desk, Dial, Pick, Prefs, Swatch, Toggle, Tray).

## 7. Services (`services/`)

- **Media.qml** — `Mpris` players (Quickshell service); current title/cover, play/pause/seek; **position polled every 500 ms** while playing (MPRIS doesn't signal it).
- **Weather.qml** — **open-meteo** via `curl` JSON, fetched **every 30 min** (retry after 2 min); location from `DEMONSHOT_LATLON` env or `ipinfo.io`.
- **SysStats.qml** — **2 s** interval while anything detailed is visible (deck/home/cat): CPU (per-core from `/proc/stat` deltas), RAM, disk (`df` when opened), processes (when perf shown); GPU is auto-detected (nvidia / intel / DRM generic); **nvidia-smi is only polled when the dGPU isn't suspended** (reading it wakes it).
- **Cava.qml** — runs a real `cava` process (own `term/cava` config) with an 8-bar `SplitParser` stream while active; computes a "bass" level that pulses the wallpaper (`wallPulse`) in beat mode.
- **Backlight.qml** — backlight backend: `brightnessctl -m` device detection + sysfs value (for the panel ring, no root), **`udevadm monitor`** for change events (inotify is silent on brightness writes), step-on-4th-root grid for the dial, and **DDC/CI** (`ddcutil`) for external monitors (i2c-bus detection, 5 s `getvcp` poll, writes through a single process pump to keep ordering); exposes `GlobalShortcut`s `briUp`/`briDown` in the `shell` appid.
- **Gifs.qml** — `FolderListModel` over `state.gifDir` (default `~/Pictures/Gifs`), feeds the bar "cat" tile's gif picker.
- **Game.qml** — auto game-mode: watches `Hyprland` client events (fullscreen/open/close/move) + 400 ms debounce scan; enters/exits game mode (gaps, DND) with a 5 s grace period; `state.gameAuto` toggle.
- (Also present: **Photos.qml** — a photo-folder widget for the deck.)

## 8. Components (the visual signature)

- **`Stage.qml`** — the scaling backbone: 1920×1080 logical canvas scaled by `Theme.s`.
- **`Wall.qml`** + **`shaders/wall.frag`** — *the* signature: wallpaper rendered as a **dot-matrix / mono / color shader** with ribbed-glass refraction, a wave transition between wallpapers, and bass-beat swell; compiled with **`qsb --qt6`** into `.frag.qsb`. Double `Image` crossfade with **`opacity: 0` instead of `visible: false`** (the Qt Quick scene doesn't update textures of invisible items).
- **`Dm.qml`** + **`shaders/dots.frag`** — dot-mask layer effect (used as `layer.effect` to halftone anything — e.g. `Orb`); monochrome luminance sampling at cell centers; the GLSL uniform is named **`pitch` because `step` is a GLSL builtin** (SPIRV-Cross renames it).
- **`Ring.qml`** — n dots with a traveling wave (per-dot 8 ms `PauseAnimation` offsets) — the launcher mark, the battery ring, dial feedback.
- **`Num.qml`** — Doto digits with `ROND 100` variable axes; negative top/bottom padding to emulate line-height 0.85.
- **`Grow.qml`** — renders text once at a large size, then scales down: avoids re-rasterizing every frame while animating `font.pixelSize`.
- **`Lb.qml`** — Space Mono, uppercase, `.14em` tracking, **`Text.PlainText`** (security: `AutoText` would load `<img src=http://…>` from untrusted strings).
- **`Notch.qml`** — wheel-accumulator MouseArea (the layer-shell wheel workaround); **`Icon.qml`** (Nerd Font); **`Orb`** (halftone orb via Shape + RadialGradient + Dm); `Seg/Pile/GifDots/Art/Controls` are small layout/formatting helpers. `Pile` is a *file* rather than an inline component because **inline QML components break Quickshell hot-reload** ("is not a type") until `qs` restarts (Pile.qml:6).

## 9. Terminal stack (`term/`)

- Contents: `starship.toml`, `fastfetch/config.jsonc` (+ logo), `cava` config + dots theme + custom orion shaders, `btop/btop.conf` + `themes/glyph.theme`, `gtk-3.0/gtk.css` + `gtk-4.0/gtk.css`, `qtengine.colors`, `folders` (a Papirus folder color name), `glyph-progress.fish`.
- The **`rice` command's `term()`** links `~/.config/{starship.toml,fastfetch,cava,btop,gtk-3.0/gtk.css,gtk-4.0/gtk.css,qtengine.colors}` → the active shell's `term/` files (real user files are never replaced), then `pkill -USR1 cava` / `pkill -USR2 btop` (in-app reload) and flips the GTK theme to force reloads. `Theme.apps()` color-substitutes the css/qtengine copies for non-default palettes. Kitty colors come from `Theme.apply()`'s `~/.config/demonshot/kitty.conf` include + `pkill -USR1 kitty`.
- **`glyph-progress.fish`** — hooks `fish_preexec`/`fish_postexec` to fire `qs ipc -p ~/.config/quickshell/glyph call progress start|end` (backgrounded, with a skip-list for interactive tools); the shell's `IpcHandler` in `Glyph.qml` turns those into the **bottom-edge progress bar** — so any long terminal command lights the rice's edge.

## 10. `config/quickshell/rice/` — the `rice` switcher

- `rice/rice` (POSIX sh): state in `~/.local/state/rice/shell` (current shell name, default `glyph`); `list` = folders under `~/.config/quickshell` containing a `rice.json`. `start/restart/kill` drive `qs -p <shell>/shell.qml` (with `pids()` found via `qs list --all`, kill + 10×0.2 s grace + SIGKILL). `switch <name>`: writes state, stops the old shell, **`hyprctl reload`** (drop the previous shell's look — the new shell lays its own on top of the shared demonshot Hyprland config), re-links the `term/` files + icon-theme folders, `exec qs`. `lock`: `qs -p …/lock.qml` if not already running. `update`: `install.sh --update`.
- **Interface with Hyprland's `scheme/`**: the hypr config (`config/hypr/`, shared with demonshot, `variables.lua` etc.) is the *base*; the shell is an *overlay* applied at bootstrap and re-applied after any `hyprctl reload`. Switching rices is therefore: reload hypr back to base, then the new shell re-overlays it — no per-rice hypr config directory. Each shell folder's `rice.json` marks it switchable (glyph's declares `{"name": "glyph"}`-style metadata).

## Quickshell/QtQuick engine constraints the code works around (consolidated)

1. SNI right-click menus need QApplication → `//@ pragma UseQApplication` (shell.qml:1).
2. Custom icon theme via pragma + hicolor fallback (shell.qml:3-4).
3. No logical scaling in layer shell → everything drawn on a 1920×1080 canvas and scaled by `Theme.s`/`Stage`.
4. `WheelHandler` gets no wheel events on layer-shell surfaces → `MouseArea` + wheel accumulation (Notch, Bar); hi-res wheels (15 px/click) need an accumulator; touchpad pixelDelta ×0.4.
5. Invisible `Image`s don't get texture updates → crossfade with `opacity: 0` (Wall, Buds).
6. Inline QML components break hot-reload → shared parts in separate files (Pile).
7. GLSL builtin collision: uniform `step` → `pitch` (dots.frag); shaders compiled via `qsb`.
8. `JsonAdapter` writes: single debounced `writeAdapter()` on `onAdapterUpdated` via `Qt.callLater`, never per field (Theme).
9. State file: `blockLoading` + explicit load before first apply, so startup reads the file, not defaults (Theme/Rules).
10. `WlSessionLock.lockedChanged` doesn't fire after unlock (Quickshell 0.3.2) → exit on `secure` change; `watchFiles: false` in lock so reload can't recreate the surface (lock.qml).
11. First-frame surface creation lag → ~20 ms `mapped` timer before panels animate; panels animate their own `t` because the `glyph` layer is `no_anim`.
12. Exclusive keyboard focus only while open (`WlrKeyboardFocus`).
13. Animating `font.pixelSize` re-rasters every frame → render big once, scale (Grow).
14. Untrusted text → `Text.PlainText` everywhere (no `<img src=http://…>` auto-loading).
15. Poll-based data where the API is silent: MPRIS position (500 ms), brightness (udevadm), DDC (5 s), nvidia-smi (only when dGPU awake), sysfs (2 s).
16. cava can emit NaN if its input device is unavailable → bass guarded (Cava.qml).
17. clash-verge rebuilds its menu after each click → 350 ms press queue (Vpn).
18. polkit: fall back to `polkit-gnome` agent if the shell's `PolkitAgent` isn't registered (re-check every 4 s).
19. `systemd-inhibit` to hold `HandleLidSwitch` while a lid action is configured; `IdleInhibitor` needs a live window → invisible 0×0 `PanelWindow` (Sys.caffeine).
20. `pam/lock` config directory shipped with the shell; lock is a separate `qs` process so a shell crash never leaves the screen unlocked.
21. faillock (3 password failures in 10 min) → update flow explains instead of asking (update.sh).
22. GTK reads `gtk.css` once at startup → theme changes are copy+symlink-swap, apps pick up new colors on next launch.

**Navigation path**: `shell.qml` (bootstrap, shortcuts, per-screen Variants) → `Theme.qml`/`schemes.js` (style, glyph.json) + `settings/Rules.qml` (rules.json) → `bar/Bar.qml` (mark/ws/clock/tray/SNI) → panels (each `Lazy` singleton, §4) → `system/System.qml` (pages + agent.py/conn.js/fw.js + update.sh) → `prefs/Prefs.qml` (widget kit over the two JSON stores) → `services/` (timers) → `components/` (Stage/Shader/dot kit) → `term/` + `rice/rice` (terminal theming + shell switching).

---

## Appendix C — Login screens (full digest)

# Login screens digest: `config/greeter/`, `config/greeter-dial/`, `config/sddm/`

Big picture: three login screens on two backends. The Lock and Dial greeters are **greetd + cage + Quickshell** (no SDDM); the SDDM theme is the original Nebelung design running under SDDM 0.21+ (Qt6). All three are black/white/one-red (#D71921), and the Dial greeter is a verbatim port of the SDDM theme's dial onto greetd (dial greeter header comment `config/greeter-dial/greeter.qml:6`; git `8a74a04`). The two greetd greeters share **no code files** with each other — they only duplicate two shell one-liners (session/user listing).

---

## 1. Lock greeter — `config/greeter/`

**Files**
- `config.toml` (8 lines) — greetd config: `[terminal] vt=1`; `[default_session]` runs `env XDG_STATE_HOME=/var/lib/greetd/state QT_WAYLAND_DISABLE_WINDOWDECORATION=1 cage -s -- qs -p /var/lib/greetd/shell/greeter.qml` as user `greeter` (`config.toml:3-8`). The `QT_WAYLAND_DISABLE...` var is needed because cage draws no server-side decorations (`config.toml:2`).
- `greeter.qml` (147 lines) — the greeter entry point.
- `install.sh` (57 lines) — sudo installer.

**install.sh (`config/greeter/install.sh`)**
- `pacman -S --needed --noconfirm greetd cage` (line 13). The `greeter` user it later chowns/`usermod`s onto is created by the greetd package itself.
- Builds `/var/lib/greetd/shell`: `rm -rf` + `cp -r` of the user's installed glyph (`$HOME/.config/quickshell/glyph`, i.e. the main install's symlink, line 10, 18) plus `greeter.qml` (line 19).
- **Builds `lock/LockView.qml` by sed-rewriting `glyph/lock/LockSurface.qml`** (lines 20–30): `WlSessionLockSurface {` → `Item {`, avatar/user text → `root.user`/`root.face`, drops the `Quickshell.Hyprland` import + `focusedMonitor` logic, forces `primary: true` and `power: false`. Then a marker check greps the result for 5 expected strings and **exits 1 if any is missing** (lines 31–33) — if the upstream glyph lock screen changes shape, this install breaks until the sed is updated.
- Copies your rice state `~/.local/state/rice/glyph.json` to `/var/lib/greetd/state/rice/glyph.json` with `unread: 0` (lines 35–39) and your current wallpaper jpg to the greeter home's cache (lines 40–41).
- Installs `config/fonts/*.{o,t}tf` to `/usr/share/fonts/glyph` + `fc-cache` (lines 43–45); copies `~/.face` to `/var/lib/AccountsService/icons/<you>` for the avatar (line 46).
- Ownership: root:root + `a+rX` on the tree; `greeter:greeter` on `/var/lib/greetd/home`; `usermod -d /var/lib/greetd/home greeter` (lines 48–51).
- Backs up `/etc/greetd/config.toml` → `.bak`, installs its own (lines 53–54).
- Does **not** switch display managers — prints `sudo systemctl disable sddm && sudo systemctl enable greetd` unless greetd is already enabled (line 57). The main installer wraps it with `switch_dm` (below).

**Runtime behavior (`config/greeter/greeter.qml`)**
- **Sessions**: `Process` runs a `sh -c` one-liner parsing `Name=`/`Exec=` from `/usr/share/wayland-sessions/*.desktop`, stripping `%U`-style field codes (lines 38–50). Default pick = last choice from `$HOME/last.json`, else first session matching `/uwsm/i` (line 47).
- **Users**: `getent passwd | awk '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$'` (lines 51–60).
- **Auth**: Quickshell's `Quickshell.Services.Greetd` singleton talks to the running greetd daemon over its D-Bus IPC (greetd does the actual PAM, service `greetd` from the distro's `/etc/pam.d/greetd` — the repo ships no PAM file for the greeters). Enter in the pill field → `auth.submit()` → `Greetd.createSession(user)` (lines 69–73); the typed buffer is delivered to PAM via `Greetd.respond()` in `onAuthMessage` when `responseRequired` (lines 82–84). `busy` = `Greetd.state === GreetdState.Authenticating` (line 68).
- **Errors**: `onAuthFailure`/`onError` → `failed()`: clear buffer, `fail=true`, `cancelSession` if mid-auth (lines 75–79). PAM info messages without a response (e.g. faillock's "locked after 3 attempts / lock time") land in `gate.why` (line 67, 84) and are shown by the view.
- **Success**: `onReadyToLaunch` → `leaving=true` (view plays exit), memo saved (lines 88–95), then 470 ms later `Greetd.launch(["systemd-cat","-t","glyph-session", exec])` — the session's stdout/stderr are kept in the journal under tag `glyph-session` because greetd drops it otherwise (lines 97–99).
- **Keys** not consumed by the password field bubble up (lines 110–121): ↑/↓ session, PgUp/PgDn user (resets buffer), **F10/F11/F12 → `systemctl suspend/reboot/poweroff` directly** (lines 116–118).
- **UI**: `LockView` (the sed-built lock surface) with `auth: gate`, layout from `XKB_DEFAULT_LAYOUT`, avatar from AccountsService icons (lines 123–130); bottom-left column of three `Pick` lists (session/user/power, from the copied glyph's components) that also take clicks — the power list's `onPicked` runs `systemctl <action>` (lines 133–144).
- **Caps Lock**: polled from `/sys/class/leds/*capslock/brightness` by the LockSurface itself (700 ms timer); on failure the label reads "wrong password · caps lock is on" (`config/quickshell/glyph/lock/LockSurface.qml:279`).

---

## 2. Dial greeter — `config/greeter-dial/`

**Files**
- `config.toml` (8 lines) — identical shape to the lock's, entry point `/var/lib/greetd/dial/greeter.qml` (`config.toml:7`).
- `greeter.qml` (619 lines) — completely self-contained; no imports from the glyph project.
- `fonts` → `../fonts` symlink (materialized at install).
- `install.sh` (33 lines).

**install.sh (`config/greeter-dial/install.sh`)**
- `pacman -S --needed --noconfirm greetd cage quickshell` (line 12).
- `rm -rf /var/lib/greetd/dial`; copies `greeter.qml` and `fonts` with `-L` (lines 14–17).
- Writes `/var/lib/greetd/state/rice/glyph.json` containing **only** `clock24` and `grid` (defaults true), pulled from your state file — "no notification counts or paths from your home" (lines 19–22).
- Same ownership dance (root a+rX on `dial/`+`state/`, greeter on `home/`, `usermod -d`) and same `config.toml` backup+install + reboot hint + DM-switch hint (lines 24–33).
- Re-run: idempotent; `home/last.json` (last pick) survives.

**Runtime behavior (`config/greeter-dial/greeter.qml`)**
- Header (lines 6–14) documents the whole UX. **Control map**: ←/→ or mouse wheel turns the session disc; Tab cycles users; Shift+Tab or clicking the name focuses the user field (any name typeable, hidden users included); Esc clears the password; ↑ opens the second power ring (←/→ pick, Enter runs, ↓/Esc back, any letter falls through to the password field).
- **Power-on staging**: a `SequentialAnimation` plays 4 steps — knurl circle draws (0→1), glyph scale + needle self-test to the stop and back, clock/sessions/name fade in, `step` counter drives the on-screen boot log "01 dial · ok / 02 glyph · ok / 03 needle · ok / 04 auth · ready" (lines 47–64; log arcs lines 387–402).
- **Tachometer**: 32 capsule glyphs, one per password letter (`n: 32`, line 67; scale lines 432–448). Needle target = `ok ? 1 : busy ? 0.94 : max(test, min(pwd.length/32, 1))` (line 77) — each typed letter revs it 1/32. It follows with a spring Behavior (spring 4, damping 0.26), deliberately disabled during the self-test; the comment explains the per-frame-target trap (lines 74–79). While PAM thinks (`busy`), it sits at 0.94 "redline" with a sinusoidal tremble added to the angle (line 477–480) and a `wave` dip sweeping over the capsules (lines 72–73, 438, 445).
- **Dial mechanics**: sessions are `Arc` labels on a rotating `Item` (22° apart); `rot = -si * 22°` with a spring `Behavior` (lines 159–165, 334–375); wheel input accumulates ≥120° per click to defeat touchpad micro-steps (lines 314–324). The "second ring" power mark springs between the three power arcs (lines 419–430).
- **Sessions/users/hostname**: same two `sh -c` one-liners as the lock greeter (lines 122–146, verbatim); hostname from `/proc/sys/kernel/hostname` (line 121); `last.json` memo at `$HOME/last.json` (lines 98–109); prefs `clock24`/`grid` from `$XDG_STATE_HOME/rice/glyph.json` (lines 110–120, grid line 327, 24-h clock line 507).
- **Auth**: `login()` (lines 203–215): guards `busy`/`ok`, trims the user, refuses "no sessions found", **queues the login if Enter happened during the self-test** (`step < 4` → fired at step 4, lines 208, 216), then `Greetd.createSession(who)`; outside greetd it refuses everything with "preview · not running under greetd" (lines 213, 14). Password goes through `Greetd.respond(pwd.text)` (line 228); non-response PAM messages (faillock wording) are kept in `msg` (lines 202, 229).
- **Failure**: `refuse()` clears the field, restarts the red flash ×3 (`denied` animation, lines 82–89), keeps whatever PAM said, cancels the session (lines 217–224); status label under the clock shows `msg || "denied · try again"` (lines 550–559).
- **Success**: `onReadyToLaunch` → `ok=true` (stage fades out, lines 311–312), memo saved, 800 ms later `Greetd.launch(["systemd-cat","-t","glyph-session", exec])` (lines 233–245).
- **Power**: same three `systemctl` actions via `execDetached` (lines 168–172), run from the ring on Enter (line 183) or by clicking an arc (lines 405–418).
- **Caps/Num indicators**: polled every second from `/sys/class/leds/*capslock/brightness` / `*numlock/brightness`; lit dots top-right (lines 147–158, 600–614).

---

## 3. SDDM theme — `config/sddm/glyph/`

**Files**: `Main.qml` (516), `metadata.desktop` (10), `theme.conf` (3), `fonts` → `../../fonts`.

**How it's enabled (main `install.sh`)**
- `sddm_theme()` (`install.sh:474–489`): `rm -rf` + `cp -rLT` to `/usr/share/sddm/themes/glyph` (copy, not link — the sddm user can't read a private `$HOME`; `-L` materializes the fonts symlink), `chmod -R a+rX` (umask 077 would give 600).
- Writes `/etc/sddm.conf.d/zz-glyph.conf`: `[Theme] Current=glyph` + `[General] InputMethod=` — empty InputMethod stops SDDM's default qtvirtualkeyboard from popping a full-screen on-screen keyboard (`install.sh:481–484`); the `zz-` prefix sorts last so it overrides other conf.d files. If `/etc/sddm.conf` itself sets `Current=`, the installer warns it outranks conf.d (lines 485–488).
- `login_screen()` for sddm: `sddm_theme` + `switch_dm sddm` (disable old DM, remember it in `$STATE/previous-dm` for `--uninstall`, enable sddm) (`install.sh:491–513, 733–742`). Standalone re-install: `./install.sh --sddm` (`install.sh:773`); **`--update` does NOT reinstall the SDDM theme** (only greetd greeters are re-run on relevant git changes, `install.sh:574–577, 587`).
- `metadata.desktop`: `MainScript=Main.qml`, `ConfigFile=theme.conf`, `Theme-API=2.0`, `QtVersion=6` (`metadata.desktop:6–9`). `theme.conf` defaults `clock24=true`, `grid=true`, read via `config.boolValue` (`theme.conf:2–3`; `Main.qml:224, 404`); user overrides go in `theme.conf.user` per SDDM convention.

**Structure and behavior (`Main.qml`)**
- Root is a plain `Rectangle` 1920×1080 (lines 11–16), same 1920×1080 scaled stage as the dial greeter (lines 200–209).
- UI is a near-verbatim copy of the dial greeter's: same power-on sequence (lines 34–51), same tachometer/needle math (lines 53–67), same `Lb`/`Arc`/`Polar` inline components (lines 144–198), same key handling `key()` (lines 97–109), same status label states (lines 449–459), same "GLYPH / login" corner and caps/num dots.
- **Divergences from the dial greeter** (all in the data/auth layer):
  - Sessions/users come from SDDM's daemon models, not shell one-liners: `si: sessionModel.lastIndex` (line 79), `ui: Math.max(0, userModel.lastIndex)` (line 112), Tab list = `Repeater { model: userModel }` (line 426), initial username `userModel.lastUser` (line 434).
  - Login: `sddm.login(who, pwd.text, si)` (line 134) with `onLoginFailed`/`onLoginSucceeded`/`onInformationMessage` (lines 137–142). No launch step — the daemon starts the session; no `systemd-cat` wrapper. Note `loginFailed()` carries no reason string, so the label usually stays "denied · try again" (line 455).
  - Power: `sddm.suspend()/reboot()/powerOff()` gated by `sddm.canSuspend/canReboot/canPowerOff` (lines 86–89); in `sddm-greeter --test-mode` all `can*` are false → arcs dark and not clickable (comment lines 284–286). The SDDM daemon executes these directly (no confirm step exists in SDDM's config/source).
  - Keyboard: `keyboard.capsLock`/`numLock` and `keyboard.layouts[currentLayout].shortName` (lines 301, 504–513) instead of `/sys/class/leds` polling.
  - Hostname: `sddm.hostName` (line 300).

---

## 4. Lock vs Dial greeter — shared vs divergent

**Shared (conceptually, not by code):**
- Identical runtime path: `greetd` (system) → `cage -s` → `qs -p <entry>`, user `greeter`, `XDG_STATE_HOME=/var/lib/greetd/state` (both `config.toml:7`).
- Same session/user sh one-liners, same `last.json` memo in the greeter home, same `uwsm` default-session preference, same `systemd-cat -t glyph-session` launch wrapper, same three `systemctl` power actions, same color/font system (Doto, Space Grotesk, Space Mono from `config/fonts`).
- Identical installer skeletons: pacman deps, state copy, ownership, `config.toml` `.bak` backup, no-DM-switch, reboot hint.

**Divergent:**
- **Code sharing**: Lock reuses the glyph quickshell project wholesale (its `Theme.qml`, `components/`, `lock/` surface + `Pick`), so it stays in sync with the lock screen at the cost of the fragile sed build. Dial is standalone; its only shared DNA with anything is the SDDM theme's UI.
- **Look**: Lock = the in-session lock screen (dot clock, pill password with dot feedback, three pick lists bottom-left). Dial = camera-dial disc on the bottom edge + tachometer, boot-log arc, seconds ring.
- **Input model**: Lock has no session wheel, no typed user, no mouse-wheel rotation; it's ↑↓/PgUpPgDn/F-keys + clicks. Dial has full keyboard+mouse dial, real `TextInput`s (user visible, password hidden 1×1 — IME-capable, `greeter.qml:563–583`), queued login during boot self-test, and a preview mode that refuses logins outside greetd.
- **Install footprint**: Lock → `/var/lib/greetd/shell` (full glyph copy) + fonts in `/usr/share/fonts/glyph` + wallpaper copy. Dial → `/var/lib/greetd/dial` (greeter + fonts) + 2-key state file only.

## 5. Notable mechanisms and footguns

1. **Both greetd installers write the same `/etc/greetd/config.toml`** (backup `.bak` each time): last one run wins — installing the dial greeter silently switches an active Lock greeter to the dial at next login, and vice versa. The main installer tells which is active by `grep '/dial/' /etc/greetd/config.toml` (`install.sh:576`).
2. **Fragile sed build**: the Lock greeter's `LockView.qml` is generated from the user-installed `LockSurface.qml`; a glyph upstream change that breaks a sed pattern makes the install fail hard with "LockView not built" (`config/greeter/install.sh:31–33`) rather than produce a broken greeter.
3. **Copies, not links**: greeters see only install-time copies of your rice state/wallpaper/fonts; `--update` re-runs the active greetd installer only if the watched paths changed (`install.sh:574–577, 587` — Lock watches `^config/greeter/|glyph/lock/|glyph/Theme.qml|glyph/components/`, Dial watches `^config/greeter-dial/`). The SDDM theme is never refreshed by `--update` — manual `--sddm` (`install.sh:773`; README:223).
4. **greetd reads `config.toml` only at daemon start** — config changes need a reboot (both install.sh epilogues). If login breaks: `Ctrl+Alt+F2` → `install.sh --uninstall` (`install.sh:542–547, 796`).
5. **No double-press power confirm anywhere**: power is single-press — F10/F11/F12 or a click in the Lock greeter (`config/greeter/greeter.qml:116–118, 143`), Enter/click in the Dial ring (`config/greeter-dial/greeter.qml:183, 416`), `sddm.powerOff()` etc. in SDDM (`config/sddm/glyph/Main.qml:87–89, 101`). The only "confirm" is PAM's: faillock counts failures via the distro's `/etc/pam.d/greetd` and its lockout wording is surfaced as the login error (`config/greeter/greeter.qml:67, 84`; `config/greeter-dial/greeter.qml:202, 229`).
6. **PAM files in the repo** are for the *in-session* lock, not the login screens: `config/quickshell/glyph/pam/lock` (pam_unix + pam_faillock chain) is consumed by `PamContext { config: "lock" }` in `config/quickshell/glyph/lock.qml:30–43`. The greeters have no PAM of their own — greetd's daemon does it.
7. **`greeter` user dependency**: both greetd installers `chown`/`usermod` the `greeter` system user, which exists only because the greetd package created it (that's why `pacman -S greetd` runs before the ownership block).
8. **Session sources differ**: the greetd greeters parse `/usr/share/wayland-sessions` themselves; SDDM serves `sessionModel` from its daemon — expect the same list on a normal Wayland box, but it's a different code path.
9. **Error display parity**: Lock surfaces PAM info in the pill label (+caps-lock variant); Dial and SDDM surface it in the red status line under the clock with a 3× red flash; SDDM's failure signal is reason-less, so it shows the generic "denied · try again" unless an info message arrived first (`config/sddm/glyph/Main.qml:137–142, 455`).
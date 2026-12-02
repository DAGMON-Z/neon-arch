# 3. Hyprland

**Hyprland** is a *tiling* window manager. Instead of you dragging windows
around, it places them side by side automatically. It also handles animations,
blur, rounded corners and keybinds.

Config: `~/.config/hypr/hyprland.lua`

## Hyprland now uses Lua

Since version 0.55, Hyprland's config is written in **Lua**, a small
programming language. Older guides online use `hyprland.conf` with lines like
`bind = SUPER, Q, exec, kitty`. In Lua, the same bind looks like this:

```lua
hl.bind("SUPER + Q", hl.dsp.exec_cmd("kitty"))
```

Most settings live inside `hl.config({ ... })` blocks:

```lua
hl.config({
    general = {
        gaps_in  = 4,   -- space between windows
        gaps_out = 10,  -- space between windows and the screen edge
    },
})
```

`--` starts a comment in Lua. The config file is full of comments explaining
each part.

## Sections of the config

| Section | What it does |
| --- | --- |
| MONITORS | Screen resolution and scaling (`auto` works for most laptops) |
| MY PROGRAMS | Which terminal (kitty), file manager (Thunar) and launcher (rofi) the keybinds open |
| AUTOSTART | Programs started at login: Waybar, the wallpaper, clipboard history |
| ENVIRONMENT VARIABLES | Cursor size and theme, telling Qt apps to use `qt6ct`, and Electron apps to use Wayland |
| LOOK AND FEEL | Gaps, the gradient border, rounding, opacity, blur, shadows, animations |
| INPUT | Keyboard layouts (`us,ara`, switched by tapping Alt+Shift, like Windows) and touchpad |
| KEYBINDINGS | All shortcuts. See the [cheat sheet](../README.md#keybinds-cheat-sheet) |
| WINDOWS AND WORKSPACES | Window rules, and blur behind Waybar |

## What I changed from the default

- **Gaps:** 4 px between windows and 10 px at the edges, to suit a small screen.
- **Border:** a blue → purple → cyan gradient on the focused window.
- **Inactive windows:** 92% opacity, so the focused window stands out.
- **Blur:** 2 passes. More passes look smoother but use more battery.
- **Workspaces:** slide sideways, matching the three-finger swipe.
- **Keybinds:** `SUPER+F` maximizes, and `SUPER+SHIFT+F` makes a window fullscreen.
- **Hide a window:** `SUPER+S` hides the window you're using, like minimizing it.
  Press `SUPER+S` again to bring it back, to the workspace you're on. Hidden
  windows wait in `special:drawer`, a workspace that's never shown, so
  workspaces 1 to 5 don't change. With several hidden, each press brings back
  the newest. (This replaced Hyprland's default scratchpad keys.)
- **Launcher:** `SUPER+R` opens rofi in Run mode (`local menu = "rofi -show run"`).
  See [chapter 5](05-kitty-rofi-dunst.md).
- **Volume and brightness keys:** run `~/.config/hypr/scripts/osd.sh`, which
  changes the level and shows a popup (see [chapter 5](05-kitty-rofi-dunst.md)).
- **Screenshots:** the `Print` keys run `~/.config/hypr/scripts/screenshot.sh`.
  It uses `grim` (take the picture), `slurp` (drag to select an area) and
  `wl-copy` (copy to the clipboard). Every screenshot is copied, so you can
  paste it right away with `Ctrl + V`, and a notification shows a preview.

  | Keys | Screenshot | Saved to `~/Pictures/Screenshots`? |
  | --- | --- | --- |
  | `Print` | Whole screen | No, only copied |
  | `SHIFT + Print` | An area you drag | No, only copied |
  | `SUPER + Print` | Whole screen | Yes |
  | `SUPER + SHIFT + Print` | An area you drag | Yes |

  So: **`SUPER` saves, `SHIFT` picks an area.** `Esc` cancels an area
  selection. Copy-only screenshots never touch the disk: the preview is kept
  in `$XDG_RUNTIME_DIR`, a folder in memory that's emptied when you log out.
- **Autostart:** `set-wallpaper --restore` shows the wallpaper (see [chapter 7](07-wallpaper.md)),
  and `bemo run` starts BEMO, the desk buddy (see [chapter 18](18-bemo.md)).
- **Frozen windows:** `SUPER+C` asks a window to close, which a frozen program
  can't answer. `SUPER+SHIFT+Q` force-kills the program of the window you're on.
- **Touchpad scrolling:** natural, like Windows and phones: the page moves
  with your fingers (`natural_scroll = true` under `touchpad`). A mouse wheel
  isn't affected. For the old direction, set it back to `false`, and remove
  `"reverse-scrolling": true` from `~/.config/waybar/config.jsonc` so the bar
  icons (volume, brightness, workspaces) match again.
- **Calculator:** the keyboard's Calculator key (if it has one) opens GNOME
  Calculator, as a small floating window. Its menu switches to **Advanced** for
  scientific functions, or **Programming** for binary and hex.
- **Minimize buttons:** the `–` button of any app (Discord, VS Code, GTK apps...)
  hides the window like `SUPER + S`, and `SUPER + S` brings it back. Hyprland
  itself ignores minimize buttons; a small plugin, **hypr-minimize**, passes
  them on as the `window.minimize` event, which `hyprland.lua` handles. At
  login, `~/.local/bin/hypr-minimize` builds the plugin for the installed
  Hyprland (only the first time and after Hyprland updates, about 10 seconds)
  and loads it. Source: `~/.local/share/hypr-minimize/main.cpp`; build log:
  `~/.local/state/hypr-minimize.log`.
- **Title bar buttons:** GTK apps show minimize and close
  (`gtk-decoration-layout=menu:minimize,close` in `~/.config/gtk-3.0/settings.ini`
  and `gtk-4.0`). Maximize is left out because `hyprland.lua` ignores maximize
  requests on purpose (use `SUPER + F`).
- **Task manager:** `CTRL+SHIFT+Esc` opens Mission Center, like Windows' Task
  Manager: every running app with **End Task**, and live usage graphs.
- **BEMO:** `SUPER + SHIFT + C` starts or finishes a coffee with BEMO, and
  `SUPER + B` hides it or brings it back.
- **Safety:** `allow_session_lock_restore` lets you restart the lock screen if
  it crashes (see [chapter 6](06-lockscreen.md)).

## Making things bigger or smaller (scale)

**Scale** sets how big everything is drawn: text, windows, the bar, the cursor.
`1` is 100%, `1.25` is 125%, `1.5` is 150%. The shared config uses `auto`,
which picks a size from the screen. On my 15.6" laptop that's 1.5, but on a 22"
desktop monitor it's 1, which looks small.

Each computer can have its own size in **`~/.config/hypr/monitors.lua`**. That
file isn't in the repository and `sync.sh` never copies it, so every computer
keeps its own.

**The easy way:** the installer asks about this. Run `bash ~/neon-arch/install.sh`
from inside Hyprland. After copying the configs, it lists each screen with the
sizes that fit it, and writes `monitors.lua` for you. With `--all`, add
`--scale 1.25` instead.

**By hand:**

**1. Find your screen's name:**

```bash
hyprctl monitors | grep Monitor
```

It prints something like `Monitor HDMI-A-1 (ID 0):`. Here the name is `HDMI-A-1`.
Laptop screens are usually `eDP-1`.

**2. Create the file**, using your screen's name:

```bash
cat > ~/.config/hypr/monitors.lua <<'EOF'
hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto", scale = 1.25 })
EOF
```

- `cat > file <<'EOF' ... EOF` writes the lines between the two `EOF`s into the
  file.
- `output` is your screen's name, and `scale` is the size.

**3. Apply it:**

```bash
hyprctl reload
```

`hyprctl reload` tells Hyprland to read its config again. It's needed here
because Hyprland only notices changes to `hyprland.lua` by itself, not to
`monitors.lua`. Everything resizes right away.

Try `1.25` first, then `1.5` if you want it as big as my laptop. Run
`hyprctl reload` after every change to the file.

**Allowed values:** the screen's width and height divided by the scale must both
be whole numbers. For a 1920×1080 screen, `1`, `1.25`, `1.5` and `2` work.
Hyprland shows a red warning and picks the closest value if yours doesn't fit.

**Go back to automatic:** `rm ~/.config/hypr/monitors.lua && hyprctl reload`

## Testing changes safely

Hyprland reloads the config every time you save it. A mistake shows a red error
bar at the top of the screen. To check a file before using it:

```bash
cp ~/.config/hypr/hyprland.lua /tmp/test.lua
nvim /tmp/test.lua                     # make your change
Hyprland --verify-config -c /tmp/test.lua
```

If it says `config ok`, copy it back. You can also reload by hand:

```bash
hyprctl reload
hyprctl configerrors   # empty output means no errors
```

## Running commands from scripts

With the Lua config, `hyprctl dispatch` also takes Lua:

```bash
hyprctl dispatch 'hl.dsp.focus({ workspace = 2 })'
```

The old style, `hyprctl dispatch workspace 2`, gives an error. Waybar 0.16 and
newer detect the Lua style by themselves.

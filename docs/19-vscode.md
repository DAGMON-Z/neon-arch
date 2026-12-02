# 19. VS Code: Neon Arch look and Synthwave glow

VS Code gets the same look as the rest of the desktop, plus a second, louder
look you can switch to with one key.

| Look | What you get |
| --- | --- |
| **Neon Arch** (default) | Tokyo Night colors, like kitty, Waybar and Neovim |
| **Synthwave** | The SynthWave '84 theme: purple and pink, and the code glows like neon signs |

**Switch with `Ctrl + Alt + T`**, or click the button on the right of the
status bar (`Tokyo Night` / `Synthwave`).

Both looks share:

- the VS Code window is always a little see-through (92%), with the wallpaper
  blurred behind it, like the kitty terminal
- JetBrains Mono Nerd Font with ligatures (`!=`, `<=`, `->` drawn as one symbol)
- Material file and folder icons
- the same typing feel as Neovim in kitty: a thin line cursor that fades in
  and out and jumps straight to where you type, and **kitty's cursor trail**:
  when the cursor jumps (a click, Enter, Ctrl+End...) its corners slide from
  the old place, front ones in 0.1 s and back ones in 0.4 s
  (`cursor_trail_decay 0.1 0.4`), so it stretches into a thin streak and snaps
  back. Typing, single arrow presses and scrolling get no trail, like in kitty
- smooth scrolling, colored bracket pairs, no minimap, and a slim title bar
  with the search box in the middle

Your own settings stay as they are (no pop-up suggestions, Copilot off, your
shortcuts, CPH and Code Runner).

## How it works

| Part | File | What it does |
| --- | --- | --- |
| Themes and settings | `~/.local/bin/vscode-neon` | Installs Tokyo Night, SynthWave '84 and Material Icon Theme from the Marketplace, installs the theme switch, and sets the look settings in `~/.config/Code/User/settings.json` (backed up first as `settings.json.bak`) |
| Theme switch | `~/.local/share/neon-vscode/theme-switch/` | A tiny extension made for this setup: the `Ctrl + Alt + T` key and the status bar button. The themes it switches between are the `neonArch.themes` setting |
| See-through window | `hyprland.lua`, rule `vscode-glass` | Hyprland draws VS Code at 92% opacity, focused or not, with blur |
| The glow | `/usr/local/bin/vscode-neon-glow`, `/usr/local/share/neon-vscode/neon-glow.js` | Adds a small script to VS Code's own window that makes SynthWave '84's colors glow. It does nothing with other themes |
| Cursor trail | `/usr/local/share/neon-vscode/neon-cursor.js` | Draws kitty's cursor trail on top of VS Code, in the cursor's color. Added by `vscode-neon-glow` together with the glow. VS Code's own gliding cursor (`editor.cursorSmoothCaretAnimation`) is off: two animations at once looked like a second cursor |
| Glow after updates | `/etc/pacman.d/hooks/90-vscode-neon-glow.hook` | A VS Code update replaces VS Code's files and removes the glow; this hook adds it again right after |

`install.sh` sets all of this up (the `vscode_neon` step) when VS Code is
installed. To set it up by hand:

```bash
sudo vscode-neon-glow    # the glow (asks for your password)
vscode-neon              # themes, switch and settings
```

### Why the glow needs a script

No VS Code setting can make text glow. The SynthWave '84 extension has its own
"Enable Neon Dreams" command for this, but it has to change VS Code's files,
which belong to the system (`/usr/share/code`), so it can't. `vscode-neon-glow`
does the same kind of change with `sudo`:

1. copies `neon-glow.js` next to VS Code's window page, `workbench.html`
2. adds one line to `workbench.html` that loads it
3. updates the checksum VS Code keeps for `workbench.html` in `product.json`,
   so VS Code doesn't say "Your installation appears to be corrupt"

`neon-glow.js` watches the colors of the code. When they're SynthWave '84's, it
adds a glow (`text-shadow`) to the red, yellow, green, cyan, pink and orange
text, and to the cursor and the current tab. With any other theme it removes it.

## Change or undo it

| To... | Do this |
| --- | --- |
| Make VS Code more or less see-through | Change `0.92` in the `vscode-glass` rule in `hyprland.lua` (1.0 = solid) |
| Switch between other themes | Change `neonArch.themes` in VS Code's settings, for example `["Tokyo Night Storm", "SynthWave '84"]` |
| Remove the glow and the trail | `sudo vscode-neon-glow remove` (and delete the hook in `/etc/pacman.d/hooks/` so updates don't add them back) |
| Change the trail's speed | `FAST` and `SLOW` at the top of `neon-cursor.js` (then `sudo vscode-neon-glow`) |

## If something is off

- **Synthwave doesn't glow:** run `sudo vscode-neon-glow`, then restart VS
  Code. If it says "VS Code changed its page", a VS Code update changed
  `workbench.html` and the script needs updating.
- **VS Code says the installation is corrupt:** run `sudo vscode-neon-glow`
  again: it updates the checksum.
- **`Ctrl + Alt + T` does nothing:** run `vscode-neon` again, then reload VS Code
  (`Ctrl + Shift + P`, "Reload Window").

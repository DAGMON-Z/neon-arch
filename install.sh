#!/bin/bash
# Neon Arch installer
#
# Please read this file before running it. It:
#   1. installs the packages in packages.txt with pacman
#   2. installs yay (if needed) and the AUR packages in aur-packages.txt
#   3. copies the config files from home/ into your home folder
#   4. sets dark mode, icons, cursor and font, and asks how big things should be
#   5. turns on the services this setup needs, and optionally switches to
#      power-saver automatically on battery
#   6. optionally installs the MSI Modern 15 touchpad fix (hardware-specific!)
#   7. installs the login screen theme (SDDM)
#   8. installs the boot menu theme (GRUB)
#   9. sets your wallpaper
#
# Any file it would replace is backed up first, to <file>.bak, or
# <file>.bak.<date-time> if a .bak already exists.
#
# Usage (as your normal user, not with sudo):
#   bash install.sh                  ask before each step
#   bash install.sh --dry-run        only show what would happen, change nothing
#   bash install.sh --all            do every general step without asking
#   bash install.sh --all --wallpaper ~/Pictures/my-image.jpg
#   bash install.sh --all --scale 1.25    also make everything 125% size
#   bash install.sh --update         get the latest version and apply what changed
#
# --all never installs the AUR apps (community-made) or the MSI touchpad fix
# (one laptop model only). Run without --all to choose those yourself.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
ALL=no
DRY=no
UPDATE=no
PULL=yes
SINCE=""
SHOW_PLACED=no
WALLPAPER=""
SCALE=""
FAILED=()

usage() {
    sed -n '/^# Usage/,/^# (one laptop/p' "$0" | sed 's/^# \{0,1\}//'
    exit "${1:-0}"
}

while [[ $# -gt 0 ]]; do
    case $1 in
        --all) ALL=yes ;;
        --dry-run) DRY=yes ;;
        --update) UPDATE=yes ;;
        --scale)
            [[ $# -ge 2 ]] || usage 1
            SCALE=$2
            [[ $SCALE =~ ^[0-9]+(\.[0-9]+)?$ ]] || { echo "--scale needs a number, like 1.25" >&2; exit 1; }
            shift
            ;;
        --no-pull) PULL=no ;;          # used internally by --update
        --since)                        # used internally by --update
            [[ $# -ge 2 ]] || usage 1
            SINCE=$2
            shift
            ;;
        --wallpaper)
            [[ $# -ge 2 ]] || usage 1
            WALLPAPER="${2/#\~/$HOME}"
            shift
            ;;
        -h|--help) usage ;;
        *) echo "Unknown option: $1" >&2; usage 1 ;;
    esac
    shift
done

if [[ $EUID -eq 0 ]]; then
    echo "Please run this as your normal user, not with sudo." >&2
    exit 1
fi
if [[ -n $WALLPAPER && ! -f $WALLPAPER ]]; then
    echo "Wallpaper not found: $WALLPAPER" >&2
    exit 1
fi

# ask "question": yes or no. With --all, the answer is always yes.
ask() {
    local answer
    echo
    if [[ $ALL == yes ]]; then
        echo "$1 yes (--all)"
        return 0
    fi
    read -r -p "$1 [y/N] " answer
    [[ $answer == [yY]* ]]
}

# ask_yourself "question": like ask, but --all always skips it
ask_yourself() {
    echo
    if [[ $ALL == yes ]]; then
        echo "$1 skipped (--all never does this; run without --all to choose)"
        return 1
    fi
    ask "$1"
}

# run a command, or only print it with --dry-run
run() {
    if [[ $DRY == yes ]]; then
        printf '  would run:'
        printf ' %q' "$@"
        echo
        return 0
    fi
    "$@"
}

# try "step name" command...: like run, but a failure doesn't stop the installer
try() {
    local name=$1
    shift
    if ! run "$@"; then
        echo "  WARNING: \"$name\" failed. Continuing with the next step."
        FAILED+=("$name")
    fi
}

# Install from a package list file (pacman and yay read names from input)
install_list() { # tool, list file
    local tool=$1 list=$2 extra=()
    [[ $ALL == yes ]] && extra=(--noconfirm)
    if [[ $DRY == yes ]]; then
        echo "  would run: $tool -S --needed ${extra[*]} - < $(basename "$list")"
        return 0
    fi
    if [[ $tool == pacman ]]; then
        sudo pacman -S --needed "${extra[@]}" - < "$list"
    else
        yay -S --needed - < "$list"
    fi
}

# Copy one file into place, backing up anything different that is already there
place() {
    local source=$1 target=$2 backup ready
    ready="$(mktemp)"
    cp -p "$source" "$ready"
    # Put the real home folder where the repository has @HOME@
    if grep -qF '@HOME@' "$ready"; then
        sed -i "s#@HOME@#$HOME#g" "$ready"
    fi
    if [[ -e $target || -L $target ]] && cmp -s "$ready" "$target"; then
        rm -f "$ready"
        return 0
    fi
    if [[ $DRY == yes ]]; then
        [[ -e $target ]] && echo "  would back up and replace: ${target/#$HOME/\~}" ||
            echo "  would copy: ${target/#$HOME/\~}"
        rm -f "$ready"
        return 0
    fi
    mkdir -p "$(dirname "$target")"
    if [[ -e $target || -L $target ]]; then
        backup="$target.bak"
        [[ -e $backup ]] && backup="$target.bak.$STAMP"
        cp -a "$target" "$backup"
        [[ $SHOW_PLACED == yes ]] && echo "  updated: ${target/#$HOME/\~}"
        echo "  backup: $backup"
    else
        [[ $SHOW_PLACED == yes ]] && echo "  added: ${target/#$HOME/\~}"
    fi
    mv "$ready" "$target"
}

# Screen size: "1.25" -> "125%"
percent() { awk -v s="$1" 'BEGIN { printf "%d%%", s * 100 + 0.5 }'; }

# Does this scale fit the resolution? Width and height divided by the scale
# must both be whole numbers, or Hyprland picks a different value.
scale_fits() { # width height scale
    awk -v w="$1" -v h="$2" -v s="$3" 'BEGIN { x = w / s; y = h / s; exit !(x == int(x) && y == int(y)) }'
}

# Ask how big things should be on each screen and write ~/.config/hypr/monitors.lua
setup_scale() {
    local screens name size width height current choice options i lines="" file new
    screens=$(hyprctl monitors 2>/dev/null | awk '
        /^Monitor /  { name = $2 }
        /^\t[0-9]+x[0-9]+@/ { split($1, r, "@"); size = r[1] }
        /^\tscale:/  { print name, size, $2 }')
    if [[ -z $screens ]]; then
        echo "  Screens can only be detected from inside Hyprland, so this was skipped."
        echo "  To change the size later, see docs/03-hyprland.md (\"Making things bigger\")."
        return 0
    fi
    # The list of screens comes in on input 3, so questions still read the keyboard
    while read -r name size current <&3; do
        width=${size%x*}
        height=${size#*x}
        options=()
        for s in 1 1.25 1.5 1.6 1.75 2; do
            scale_fits "$width" "$height" "$s" && options+=("$s")
        done
        echo "  $name: $width x $height, automatic size is $(percent "$current")"
        if [[ -n $SCALE ]]; then
            choice=$SCALE
            if ! scale_fits "$width" "$height" "$choice"; then
                echo "  $(percent "$choice") doesn't fit $width x $height, so keeping automatic."
                echo "  Sizes that fit: $(for s in "${options[@]}"; do printf '%s ' "$s"; done)"
                continue
            fi
        elif [[ $ALL == yes ]]; then
            echo "  Keeping automatic (add --scale 1.25 to choose a size)."
            continue
        else
            echo "    0) keep automatic"
            i=1
            for s in "${options[@]}"; do
                echo "    $i) $(percent "$s")"
                i=$((i + 1))
            done
            read -r -p "  Choose a size for $name [0]: " choice
            if [[ -z $choice || $choice == 0 ]]; then
                continue
            elif [[ $choice =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#options[@]} )); then
                choice=${options[$((choice - 1))]}
            else
                echo "  Not one of the choices, so keeping automatic."
                continue
            fi
        fi
        lines+="hl.monitor({ output = \"$name\", mode = \"preferred\", position = \"auto\", scale = $choice })"$'\n'
        echo "  $name will be $(percent "$choice")."
    done 3<<< "$screens"
    if [[ -z $lines ]]; then
        return 0
    fi
    file="$HOME/.config/hypr/monitors.lua"
    new="$(mktemp)"
    {
        echo "-- Screen sizes for this computer only. Not synced to GitHub."
        echo "-- After editing, run: hyprctl reload"
        printf '%s' "$lines"
    } > "$new"
    place "$new" "$file"
    rm -f "$new"
    run hyprctl reload >/dev/null || true
    [[ $DRY == no ]] && echo "  Saved in ~/.config/hypr/monitors.lua"
    return 0
}

# Print the list of failed steps, if any
summary() {
    echo
    if [[ ${#FAILED[@]} -gt 0 ]]; then
        echo "Finished, but these steps had problems:"
        printf '  - %s\n' "${FAILED[@]}" | sort -u
        echo "See docs/11-troubleshooting.md, or run the installer again later."
    else
        echo "All done."
    fi
    [[ $DRY == yes ]] && echo "(That was a dry run. Nothing was changed.)"
    return 0
}

# The keyring (KWallet): logging in unlocks only the wallet named "kdewallet"
# (kwallet-pam). KWallet 6 can create it as "Default Keyring" instead, which
# then asks for its password after every restart. Rename it, keeping a backup,
# and make "kdewallet" the default wallet.
# Bluetooth and Wi-Fi (docs/11-troubleshooting.md, "Bluetooth audio stutters"):
#  - Wi-Fi turns off while a network cable is connected (all computers);
#  - the TP-Link Archer T2UB Nano adapter stays awake (its udev rule only
#    matches that adapter);
#  - with that adapter plugged in, Bluetooth audio uses SBC instead of AAC.
# Safe to run again: only files that changed are installed.
bluetooth_wifi_fixes() {
    local f=etc/NetworkManager/dispatcher.d/70-wifi-off-when-wired
    if ! cmp -s "$REPO/system/$f" "/$f" 2>/dev/null; then
        try "Wi-Fi off when wired" sudo install -D -m 755 -o root -g root "$REPO/system/$f" "/$f"
    fi
    systemctl is-enabled -q NetworkManager-dispatcher.service 2>/dev/null ||
        try "Wi-Fi off when wired" sudo systemctl enable --now NetworkManager-dispatcher.service

    f=etc/udev/rules.d/99-bt-wifi-adapter-awake.rules
    if ! cmp -s "$REPO/system/$f" "/$f"; then
        try "Bluetooth adapter awake" sudo install -D -m 644 "$REPO/system/$f" "/$f"
        try "Bluetooth adapter awake" sudo udevadm control --reload
        try "Bluetooth adapter awake" sudo udevadm trigger --action=add --subsystem-match=usb \
            --attr-match=idVendor=0bda --attr-match=idProduct=c820
    fi

    # Headphones that forgot this computer (paired with a phone or the other
    # computer meanwhile) ask to pair again when they connect. BlueZ refuses
    # that by default because it still has the old pairing, so connecting
    # fails with "br-connection-key-missing". "always" lets them pair again
    # without a question (docs/11-troubleshooting.md).
    local btconf=/etc/bluetooth/main.conf
    if [[ -f $btconf ]] && ! grep -qE '^JustWorksRepairing *= *always' "$btconf"; then
        [[ -f $btconf.bak ]] || try "Bluetooth re-pairing" sudo cp "$btconf" "$btconf.bak"
        try "Bluetooth re-pairing" sudo sed -i -E 's/^#? *JustWorksRepairing *=.*/JustWorksRepairing = always/' "$btconf"
        grep -qE '^JustWorksRepairing' "$btconf" ||
            try "Bluetooth re-pairing" sudo sed -i 's/^\[General\]$/[General]\nJustWorksRepairing = always/' "$btconf"
        try "Bluetooth re-pairing" sudo systemctl restart bluetooth
    fi

    local adapter=no d
    for d in /sys/bus/usb/devices/*; do
        if [[ $(cat "$d/idVendor" 2>/dev/null) == 0bda && $(cat "$d/idProduct" 2>/dev/null) == c820 ]]; then
            adapter=yes
        fi
    done
    if [[ $adapter == yes ]]; then
        local conf=$HOME/.config/wireplumber/wireplumber.conf.d/51-bluetooth-sbc.conf
        if ! cmp -s "$REPO/system/wireplumber/51-bluetooth-sbc.conf" "$conf"; then
            place "$REPO/system/wireplumber/51-bluetooth-sbc.conf" "$conf"
            # headphones reconnect with the new codec (sound pauses for a second)
            run systemctl --user restart wireplumber >/dev/null 2>&1 || true
        fi
    fi
}

# VS Code: Neon Arch look, theme switch and the Synthwave glow (docs/19-vscode.md)
vscode_neon() {
    command -v code >/dev/null 2>&1 || return 0
    local f changed=no
    for f in usr/local/share/neon-vscode/neon-glow.js usr/local/bin/vscode-neon-glow \
            etc/pacman.d/hooks/90-vscode-neon-glow.hook; do
        if ! cmp -s "$REPO/system/$f" "/$f" 2>/dev/null; then
            local mode=644; [[ $f == usr/local/bin/* ]] && mode=755
            try "VS Code glow" sudo install -D -m $mode -o root -g root "$REPO/system/$f" "/$f"
            changed=yes
        fi
    done
    # add the glow now (after that, the pacman hook adds it after each update)
    if [[ $changed == yes ]] || ! grep -q neon-glow.js \
            /usr/share/code/resources/app/out/vs/code/electron-browser/workbench/workbench.html 2>/dev/null; then
        try "VS Code glow" sudo /usr/local/bin/vscode-neon-glow apply
    fi
    try "VS Code look" "$HOME/.local/bin/vscode-neon"
    # Keyring: the system one (ksecretd, unlocked when you log in). Older
    # setups used "kwallet6", which asked for the wallet password (see apps.sh)
    local argv=$HOME/.vscode/argv.json
    if [[ -f $argv ]] && grep -q '"password-store": *"kwallet6"' "$argv"; then
        run cp "$argv" "$argv.bak"
        run sed -i 's/"password-store": *"kwallet6"/"password-store": "gnome-libsecret"/; s#// Hyprland is not detected, so name the keyring: KWallet#// Hyprland is not detected, so name the keyring: the system keyring (ksecretd)#' "$argv"
        echo "  VS Code now uses the system keyring: sign in to GitHub in VS Code again once"
    fi
}

# Mount every internal data partition at boot (docs/14-files-and-downloads.md).
# Asks for the password only if there is a partition to add to /etc/fstab.
mount_partitions() {
    local script=$REPO/home/.local/bin/mount-partitions found
    if ! found=$(bash "$script" --check); then
        FAILED+=("mount partitions")
        return 0
    fi
    [[ -n $found ]] || return 0
    echo
    echo "These partitions are not mounted at boot yet:"
    sed 's/^/  /' <<< "$found"
    if [[ $UPDATE == yes ]] || ask "Mount them at every start (adds them to /etc/fstab, with a backup)?"; then
        try "mount partitions" sudo bash "$script"
    fi
}

fix_wallet_name() {
    local dir=$HOME/.local/share/kwalletd rc=$HOME/.config/kwalletrc f old
    # The wallet to rename: the one kwalletrc names, or "Default Keyring"
    # (apps create it with a capital or a small k)
    old=$(sed -n "s/^Default Wallet=//p" "$rc" 2>/dev/null | head -n 1 || true)
    if [[ -z $old || $old == kdewallet || ! -f $dir/$old.kwl ]]; then
        old=""
        for f in "$dir"/[Dd]efault\ [Kk]eyring.kwl; do
            if [[ -f $f ]]; then old=$(basename "$f" .kwl); fi
        done
    fi
    if [[ -n $old && ! -e $dir/kdewallet.kwl ]]; then
        echo
        echo "Renaming your keyring from \"$old\" to \"kdewallet\","
        echo "so logging in unlocks it (backup: ${dir/#$HOME/\~}.bak.$STAMP)."
        if [[ $DRY == no ]]; then
            cp -a "$dir" "$dir.bak.$STAMP"
            pkill -x ksecretd || true # it starts again when an app needs it
            sleep 1
            for f in .kwl .salt _attributes.json; do
                if [[ -e $dir/$old$f ]]; then mv "$dir/$old$f" "$dir/kdewallet$f"; fi
            done
        fi
    fi
    # Point to "kdewallet" if it exists, or if no wallet exists yet (so the
    # first one gets that name). Never switch away from another existing wallet.
    if [[ -e $dir/kdewallet.kwl ]] || ! compgen -G "$dir/*.kwl" >/dev/null; then
        grep -qx 'Default Wallet=kdewallet' "$rc" 2>/dev/null && return 0
        [[ $DRY == yes ]] && { echo "  would set Default Wallet=kdewallet in ~/.config/kwalletrc"; return 0; }
        [[ -f $rc ]] && cp -a "$rc" "$rc.bak.$STAMP"
        if grep -q '^Default Wallet=' "$rc" 2>/dev/null; then
            sed -i 's/^Default Wallet=.*/Default Wallet=kdewallet/' "$rc"
        elif grep -q '^\[Wallet\]' "$rc" 2>/dev/null; then
            sed -i '/^\[Wallet\]/a Default Wallet=kdewallet' "$rc"
        else
            mkdir -p "$(dirname "$rc")"
            printf '[Wallet]\nDefault Wallet=kdewallet\n' >>"$rc"
        fi
    fi
}

# --update: get the latest version and apply only what changed.
# Asks for your password only if something needs administrator rights.
if [[ $UPDATE == yes ]]; then
    echo "Neon Arch update"

    # The project was renamed from "Arch Style" (folder ~/arch-style) to
    # "Neon Arch" (~/neon-arch). Move the folder, keep a link with the old name
    # so old commands still work, and use the new GitHub address.
    if [[ $(basename "$REPO") == arch-style && ! -L $REPO && ! -e $HOME/neon-arch ]]; then
        echo
        echo "Arch Style is now called Neon Arch. Moving $REPO to ~/neon-arch"
        echo "(~/arch-style stays as a link, so old commands keep working)."
        if [[ $DRY == no ]] && mv "$REPO" "$HOME/neon-arch"; then
            ln -s "$HOME/neon-arch" "$REPO"
            REPO="$HOME/neon-arch"
            git -C "$REPO" remote set-url origin https://github.com/DAGMON-Z/neon-arch.git
        fi
    fi
    THEMES="$REPO/home/.local/share/rice-boot-themes"

    # 1. Download the latest version of this repository
    if [[ $PULL == yes && $DRY == no ]]; then
        OLD=$(git -C "$REPO" rev-parse HEAD)
        echo
        echo "Downloading the latest version..."
        if ! git -C "$REPO" pull --ff-only; then
            echo "The repository couldn't be updated automatically. Fix it with:" >&2
            echo "  cd $REPO && git fetch origin && git reset --hard origin/main" >&2
            echo "That only replaces files inside $REPO. Then run this again." >&2
            exit 1
        fi
        # Run the new version of this script, in case it changed too
        exec bash "$REPO/install.sh" --update --no-pull --since "$OLD"
    fi
    [[ $DRY == yes ]] && echo "  would run: git pull --ff-only (in $REPO)"
    echo
    if [[ -n $SINCE && $SINCE != "$(git -C "$REPO" rev-parse HEAD)" ]]; then
        echo "New in this update:"
        git -C "$REPO" log --format='  - %s' "$SINCE..HEAD"
    else
        echo "You already have the latest version. Checking that everything is in place."
    fi

    # 2. Packages: install only the ones that are missing
    echo
    missing=$(pacman -T $(cat "$REPO/packages.txt") || true)
    if [[ -n $missing ]]; then
        echo "New packages:" $missing
        install_list pacman "$REPO/packages.txt" || FAILED+=("packages")
    else
        echo "Packages: all installed."
    fi

    # 3. Config files: copy the ones that changed (old versions are backed up)
    echo
    echo "Config files:"
    SHOW_PLACED=yes
    while IFS= read -r -d '' file; do
        rel=${file#"$REPO/home/"}
        place "$file" "$HOME/$rel"
    done < <(find "$REPO/home" -type f -print0)
    echo "  checked"
    fix_wallet_name
    bluetooth_wifi_fixes
    vscode_neon
    mount_partitions

    # 4. Desktop settings (safe to apply again)
    for setting in "color-scheme prefer-dark" "gtk-theme adw-gtk3-dark" "icon-theme Papirus-Dark" \
                   "cursor-theme capitaine-cursors" "cursor-size 24"; do
        try "desktop settings" gsettings set org.gnome.desktop.interface $setting
    done
    try "desktop settings" gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font 11'
    # title bar buttons of GTK 4 apps (minimize works through the hypr-minimize plugin)
    try "desktop settings" gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,close'
    try "desktop settings" xdg-mime default thunar.desktop inode/directory

    # 5. Services: turn on only the ones that are off
    off=()
    for service in NetworkManager bluetooth power-profiles-daemon thermald; do
        systemctl is-enabled -q "$service.service" 2>/dev/null || off+=("$service.service")
    done
    if [[ ${#off[@]} -gt 0 ]]; then
        echo
        echo "Turning on services:" "${off[@]}"
        try "system services" sudo systemctl enable --now "${off[@]}"
    fi
    systemctl is-enabled -q sddm.service 2>/dev/null || try "login screen service" sudo systemctl enable sddm.service
    run systemctl --user daemon-reload >/dev/null 2>&1 || true
    run systemctl --user enable --now hyprpolkitagent.service hypridle.service bt-trust-audio.service >/dev/null 2>&1 || true
    # load a newer bt-trust-audio (it runs all the time)
    run systemctl --user try-restart bt-trust-audio.service >/dev/null 2>&1 || true

    # Automatic power-saver: update its files only if it's installed and changed
    for f in usr/local/bin/power-profile-auto etc/udev/rules.d/99-power-profile-auto.rules \
             etc/systemd/system/power-profile-auto.service; do
        if [[ -e /$f ]] && ! cmp -s "$REPO/system/$f" "/$f"; then
            mode=644; [[ $f == usr/local/bin/* ]] && mode=755
            try "power-saver on battery" sudo install -m "$mode" "$REPO/system/$f" "/$f"
        fi
    done

    # Touchpad fix (MSI Modern 15 only): update it only if it's installed.
    # The login screen waits for it, so the touchpad works there too.
    if [[ -e /etc/systemd/system/touchpad-i2c-reset.service ]]; then
        tp_changed=no
        for f in usr/local/bin/touchpad-i2c-reset etc/systemd/system/touchpad-i2c-reset.service \
                 etc/systemd/system/sddm.service.d/wait-for-touchpad.conf; do
            if ! cmp -s "$REPO/system/$f" "/$f"; then
                mode=644; [[ $f == usr/local/bin/* ]] && mode=755
                try "touchpad fix" sudo install -D -m "$mode" "$REPO/system/$f" "/$f"
                tp_changed=yes
            fi
        done
        [[ $tp_changed == yes ]] && try "touchpad fix" sudo systemctl daemon-reload
    fi

    # 6. Login screen theme: reinstall only if it changed (your wallpaper is kept)
    sddm_dir=/usr/share/sddm/themes/tokyo-night
    if [[ -d $sddm_dir ]]; then
        # tap to click on the login screen
        f=etc/X11/xorg.conf.d/30-touchpad.conf
        cmp -s "$REPO/system/$f" "/$f" ||
            try "login screen tap to click" sudo install -D -m 644 "$REPO/system/$f" "/$f"
        changed=no
        for f in Main.qml metadata.desktop theme.conf; do
            cmp -s "$THEMES/sddm/tokyo-night/$f" "$sddm_dir/$f" || changed=yes
        done
        if [[ $changed == yes ]]; then
            echo
            echo "The login screen theme changed. Updating it:"
            try "login screen theme" sudo bash "$THEMES/install-sddm-theme.sh"
            if [[ -s $HOME/.local/share/wallpaper/current.jpg ]]; then
                try "login screen theme" sudo install -m 644 "$HOME/.local/share/wallpaper/current.jpg" "$sddm_dir/background.jpg"
            fi
        fi
    fi

    # 7. Boot menu theme: reinstall only if it changed in this update
    if [[ -n $SINCE ]] && git -C "$REPO" diff --name-only "$SINCE" HEAD -- \
            home/.local/share/rice-boot-themes/grub | grep -qv 'background.jpg$'; then
        echo
        echo "The boot menu theme changed. Updating it:"
        try "boot menu theme" sudo bash "$THEMES/install-grub-theme.sh"
        echo "  Run set-wallpaper again to put your wallpaper back on the boot menu."
    fi

    # Java: make sure one is set as the default. Removing the default Java (for
    # example an older version) leaves none, and then "java" isn't found.
    if command -v archlinux-java >/dev/null 2>&1 && [[ -z $(archlinux-java get 2>/dev/null) ]] &&
            [[ -n $(archlinux-java status 2>/dev/null | sed -n 2p) ]]; then
        echo
        echo "No default Java is set. Setting it:"
        try "default Java" sudo archlinux-java fix
    fi

    # zsh as the terminal shell (VS Code style editing). Computers set up before
    # this existed got .zshrc but were still on bash, so ask here too.
    if command -v zsh >/dev/null 2>&1 && [[ $(getent passwd "$USER" | cut -d: -f7) != */zsh ]]; then
        if ask "Use zsh as your terminal shell (select, copy, undo and redo like VS Code)?"; then
            try "zsh as shell" sudo chsh -s "$(command -v zsh)" "$USER"
            echo "  Log out and back in to start using zsh."
        fi
    fi

    # 8. Show the changes right away
    if hyprctl -i 0 version >/dev/null 2>&1; then
        run hyprctl -i 0 reload >/dev/null || true
        run pkill -SIGUSR2 -x waybar || true
        run dunstctl reload >/dev/null 2>&1 || true
        run systemctl --user try-restart hypridle.service >/dev/null 2>&1 || true
        # BEMO, the desk buddy (docs/18-bemo.md): restart it if this update
        # changed it, and start it if it isn't running. Hyprland starts it, so
        # it runs on the desktop even when this update runs over SSH.
        # ("bemo run" does nothing if BEMO is already running.)
        if [[ -x $HOME/.local/bin/bemo ]]; then
            if [[ -n $SINCE ]] && ! git -C "$REPO" diff --quiet "$SINCE" HEAD -- home/.local/bin/bemo; then
                run "$HOME/.local/bin/bemo" quit >/dev/null 2>&1 || true
                [[ $DRY == no ]] && sleep 1
            fi
            run hyprctl -i 0 dispatch "hl.dsp.exec_cmd(\"$HOME/.local/bin/bemo run\")" >/dev/null || true
        fi
        # Minimize buttons: build (if needed) and load the hypr-minimize plugin
        if [[ -x $HOME/.local/bin/hypr-minimize ]]; then
            run hyprctl -i 0 dispatch "hl.dsp.exec_cmd(\"$HOME/.local/bin/hypr-minimize\")" >/dev/null || true
        fi
        echo
        echo "Reloaded Hyprland, Waybar, dunst and BEMO. Reopen apps to see their changes."
    fi
    summary
    exit 0
fi

echo "Neon Arch installer"
[[ $DRY == yes ]] && echo "DRY RUN: nothing will be changed."
if [[ $ALL == yes ]]; then
    echo "--all: every general step runs without questions."
    if [[ $DRY == no ]]; then
        echo "Enter your password once. It is kept for the whole install."
        sudo -v
        # Keep sudo's password memory fresh while the installer runs
        while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done &
        KEEPALIVE=$!
        trap 'kill $KEEPALIVE 2>/dev/null' EXIT
    fi
else
    echo "Answer y to run a step, or press Enter to skip it."
fi

# 1. Official packages
echo
echo "Step 1 installs these packages from the official repositories (packages.txt):"
tr '\n' ' ' < "$REPO/packages.txt" | fold -s -w 76 | sed 's/^/  /'
echo
if ask "Install official packages?"; then
    if ! install_list pacman "$REPO/packages.txt"; then
        echo "Installing packages failed. The other steps need them, so stopping here." >&2
        exit 1
    fi
fi

# 2. AUR packages
echo
echo "Step 2 installs these AUR packages (aur-packages.txt) with yay:"
sed 's/^/  /' "$REPO/aur-packages.txt"
echo "AUR packages are made by the community, not by Arch. yay shows each build"
echo "file (PKGBUILD) before installing, so you can check it."
if ask_yourself "Install AUR packages?"; then
    if ! command -v yay >/dev/null 2>&1; then
        echo "  yay is not installed. Building it from the AUR:"
        try "build yay" sudo pacman -S --needed git base-devel
        build="$(mktemp -d)"
        try "build yay" git clone https://aur.archlinux.org/yay.git "$build/yay"
        if [[ $DRY == no && -d $build/yay ]]; then
            (cd "$build/yay" && makepkg -si) || FAILED+=("build yay")
        fi
        rm -rf "$build"
    fi
    install_list yay "$REPO/aur-packages.txt" || FAILED+=("AUR packages")
fi

# 3. Config files
echo
echo "Step 3 copies these config files into $HOME:"
(cd "$REPO/home" && find . -type f | sed 's#^\./#  ~/#' | sort)
if ask "Copy config files?"; then
    while IFS= read -r -d '' file; do
        rel=${file#"$REPO/home/"}
        place "$file" "$HOME/$rel"
    done < <(find "$REPO/home" -type f -print0)
    run mkdir -p "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots"
    echo "  done"
fi

# 4. Desktop settings (these are stored by gsettings, not in files)
if ask "Step 4: set dark mode, Papirus icons, cursor, monospace font, and Thunar for folders?"; then
    try "desktop settings" gsettings set org.gnome.desktop.interface color-scheme prefer-dark
    try "desktop settings" gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark
    try "desktop settings" gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark
    try "desktop settings" gsettings set org.gnome.desktop.interface cursor-theme capitaine-cursors
    try "desktop settings" gsettings set org.gnome.desktop.interface cursor-size 24
    try "desktop settings" gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font 11'
    # title bar buttons of GTK 4 apps (minimize works through the hypr-minimize plugin)
    try "desktop settings" gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,close'
    # Open folders with Thunar
    try "desktop settings" xdg-mime default thunar.desktop inode/directory
fi

# The keyring: name it so logging in unlocks it (see fix_wallet_name)
fix_wallet_name

# Bluetooth audio and Wi-Fi (see bluetooth_wifi_fixes)
bluetooth_wifi_fixes

# VS Code look and the Synthwave glow (see vscode_neon)
vscode_neon

# Internal data partitions: mount them at boot (see mount_partitions)
mount_partitions

# Java: make sure one is set as the default. Removing the default Java (for
# example an older version) leaves none, and then "java" isn't found.
if command -v archlinux-java >/dev/null 2>&1 && [[ -z $(archlinux-java get 2>/dev/null) ]] &&
        [[ -n $(archlinux-java status 2>/dev/null | sed -n 2p) ]]; then
    echo
    echo "No default Java is set. Setting it:"
    try "default Java" sudo archlinux-java fix
fi

# zsh as the terminal shell: VS Code style editing (see docs/15-terminal-shell.md)
if command -v zsh >/dev/null 2>&1 && [[ $(getent passwd "$USER" | cut -d: -f7) != */zsh ]]; then
    if ask "Use zsh as your terminal shell (select, copy, undo and redo like VS Code)?"; then
        try "zsh as shell" sudo chsh -s "$(command -v zsh)" "$USER"
        echo "  Log out and back in to start using zsh."
    fi
fi

echo
echo "Screen size: how big text, windows and the bar are drawn."
setup_scale

# 5. Services
echo
echo "Step 5 turns on:"
echo "  system: NetworkManager (network), bluetooth, sddm (login screen),"
echo "          power-profiles-daemon (power modes), thermald (Intel cooling)"
echo "  user:   hyprpolkitagent (password popups), hypridle (lock and suspend),"
echo "          pipewire, pipewire-pulse and wireplumber (sound)"
if ask "Turn on services?"; then
    try "system services" sudo systemctl enable --now NetworkManager.service bluetooth.service \
        power-profiles-daemon.service thermald.service
    # sddm is only enabled, not started, so it can't interrupt a running session
    try "login screen service" sudo systemctl enable sddm.service
    run systemctl --user daemon-reload >/dev/null 2>&1 || true
    if ! run systemctl --user enable --now hyprpolkitagent.service hypridle.service bt-trust-audio.service \
            pipewire.socket pipewire-pulse.socket wireplumber.service; then
        echo "  Could not start your user services now (normal outside Hyprland)."
        echo "  Run this after logging in to Hyprland:"
        echo "  systemctl --user enable --now hyprpolkitagent.service hypridle.service bt-trust-audio.service"
    fi
fi

echo
echo "Optional: switch to power-saver on battery and balanced on the charger."
echo "Works on most laptops. Desktops are kept on balanced. See docs/12-power-management.md."
if ask "Install automatic power-saver on battery?"; then
    try "power-saver on battery" sudo install -m 755 "$REPO/system/usr/local/bin/power-profile-auto" /usr/local/bin/power-profile-auto
    try "power-saver on battery" sudo install -m 644 "$REPO/system/etc/udev/rules.d/99-power-profile-auto.rules" /etc/udev/rules.d/99-power-profile-auto.rules
    try "power-saver on battery" sudo install -m 644 "$REPO/system/etc/systemd/system/power-profile-auto.service" /etc/systemd/system/power-profile-auto.service
    try "power-saver on battery" sudo udevadm control --reload
    try "power-saver on battery" sudo systemctl daemon-reload
    try "power-saver on battery" sudo systemctl enable --now power-profile-auto.service
fi

# 6. Touchpad fix: only for one laptop model
MODEL="$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)"
echo
echo "Step 6 is a touchpad fix for the MSI Modern 15 F13MG ONLY."
echo "Your computer reports its model as: $MODEL"
echo "Skip this unless you have that laptop and its touchpad fails with error -110."
if ask_yourself "Install the MSI Modern 15 touchpad fix?"; then
    try "touchpad fix" sudo install -m 755 "$REPO/system/usr/local/bin/touchpad-i2c-reset" /usr/local/bin/touchpad-i2c-reset
    try "touchpad fix" sudo install -m 644 "$REPO/system/etc/systemd/system/touchpad-i2c-reset.service" /etc/systemd/system/touchpad-i2c-reset.service
    # the login screen waits for the fix, so the touchpad works there too
    try "touchpad fix" sudo install -D -m 644 "$REPO/system/etc/systemd/system/sddm.service.d/wait-for-touchpad.conf" /etc/systemd/system/sddm.service.d/wait-for-touchpad.conf
    try "touchpad fix" sudo systemctl daemon-reload
    try "touchpad fix" sudo systemctl enable touchpad-i2c-reset
fi

# 7. Login screen theme
if ask "Step 7: install the Tokyo Night login screen theme (SDDM)?"; then
    try "login screen theme" sudo bash "$REPO/home/.local/share/rice-boot-themes/install-sddm-theme.sh"
    # tap to click on the login screen
    try "login screen tap to click" sudo install -D -m 644 "$REPO/system/etc/X11/xorg.conf.d/30-touchpad.conf" /etc/X11/xorg.conf.d/30-touchpad.conf
fi

# 8. Boot menu theme
echo
echo "Step 8 changes your GRUB boot menu. It only works if GRUB is your"
echo "bootloader and /boot is its own partition. It keeps backups and checks"
echo "the new menu before using it. See docs/10-boot-and-login-themes.md."
if ask "Install the Tokyo Night boot menu theme (GRUB)?"; then
    try "boot menu theme" sudo bash "$REPO/home/.local/share/rice-boot-themes/install-grub-theme.sh"
fi

# 9. Wallpaper
echo
echo "Step 9 sets one image as the wallpaper everywhere."
if [[ -z $WALLPAPER && $ALL == yes ]]; then
    # No image given: use the wallpaper that comes with the themes
    WALLPAPER="$REPO/home/.local/share/rice-boot-themes/sddm/tokyo-night/background.jpg"
    echo "No --wallpaper given, so using the included sci-fi city wallpaper."
    echo "Later, run: set-wallpaper ~/Pictures/Wallpapers/your-image.jpg"
elif [[ -z $WALLPAPER ]]; then
    read -r -p "Path to your own image (or press Enter for the included wallpaper): " WALLPAPER
    WALLPAPER="${WALLPAPER/#\~/$HOME}"
    if [[ -z $WALLPAPER ]]; then
        WALLPAPER="$REPO/home/.local/share/rice-boot-themes/sddm/tokyo-night/background.jpg"
    fi
fi
if [[ -n $WALLPAPER ]]; then
    try "wallpaper" "$HOME/.local/bin/set-wallpaper" "$WALLPAPER"
fi

summary
echo "Restart and log in. The session pill at the bottom left of the login screen"
echo "should say \"Hyprland (uwsm-managed)\". Click it to switch if it doesn't."
echo "Then run hyprland-welcome to check that every item is green or blue."

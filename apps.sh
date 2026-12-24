#!/bin/bash
# My personal apps: one command installs them all.
#
#   bash apps.sh            show the list, ask once, then install everything
#   bash apps.sh --yes      install without asking
#   bash apps.sh --dry-run  only show what would happen, change nothing
#
# It installs:
#   - apps/official.txt  from the official Arch repositories (pacman)
#   - apps/aur.txt       from the AUR, the community repository (yay)
#   - Claude Code        with Anthropic's own installer, if it's missing
#   - an "Outlook" app   Outlook on the web in its own window (Outlook classic
#                        is Windows-only)
#   - VS Code keyring    tells VS Code to keep sign-ins in KWallet, because it
#                        doesn't recognise Hyprland
# and sets up VirtualBox: kernel part for your kernel, USB access, then the
# Extension Pack (virtualbox-ext-oracle, from the AUR), and makes fullscreen
# work on Hyprland (vbox-hyprland).
# Restart afterwards so VirtualBox can load its kernel part.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY=no
YES=no
FAILED=()

for arg in "$@"; do
    case $arg in
        --yes) YES=yes ;;
        --dry-run) DRY=yes ;;
        -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

if [[ $EUID -eq 0 ]]; then
    echo "Please run this as your normal user, not with sudo." >&2
    exit 1
fi

# run a command, or only print it with --dry-run
run() {
    if [[ $DRY == yes ]]; then
        printf '  would run:'; printf ' %q' "$@"; echo
        return 0
    fi
    "$@"
}

# try "name" command...: a failure prints a warning and the script carries on
try() {
    local name=$1
    shift
    if ! run "$@"; then
        echo "  WARNING: \"$name\" failed. Continuing."
        FAILED+=("$name")
    fi
}

# VirtualBox needs "headers" for each installed kernel to build its kernel part
headers=()
for kernel in linux linux-lts linux-zen linux-hardened; do
    pacman -Q "$kernel" >/dev/null 2>&1 && headers+=("$kernel-headers")
done
mapfile -t official < <(grep -v '^\s*$' "$REPO/apps/official.txt")
mapfile -t aur < <(grep -v '^\s*$' "$REPO/apps/aur.txt")
official+=("${headers[@]}")

echo "Personal apps installer"
[[ $DRY == yes ]] && echo "DRY RUN: nothing will be changed."
echo
echo "From the official repositories:"
echo "  ${official[*]}" | fold -s -w 78
echo "From the AUR (made by the community, not by Arch):"
echo "  ${aur[*]}" | fold -s -w 78
echo "Then VirtualBox setup, and its Extension Pack (virtualbox-ext-oracle, AUR)."
echo "Plus: Claude Code (if missing), an Outlook web app, and KWallet for VS Code sign-ins."
if [[ $YES == no && $DRY == no ]]; then
    echo
    read -r -p "Install all of this? [y/N] " answer
    [[ $answer == [yY]* ]] || { echo "Nothing was installed."; exit 0; }
fi

if [[ $DRY == no ]]; then
    echo
    echo "Enter your password once. It's kept for the whole install."
    sudo -v
    while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done &
    trap 'kill $! 2>/dev/null' EXIT
fi

# 1. Official packages
echo
echo "1. Official packages"
try "official packages" sudo pacman -S --needed --noconfirm "${official[@]}"

# 2. yay, then AUR packages
echo
echo "2. AUR packages"
if ! command -v yay >/dev/null 2>&1; then
    echo "  yay is not installed. Building it from the AUR:"
    try "build yay" sudo pacman -S --needed --noconfirm git base-devel
    build="$(mktemp -d)"
    try "build yay" git clone https://aur.archlinux.org/yay.git "$build/yay"
    if [[ $DRY == no && -d $build/yay ]]; then
        (cd "$build/yay" && makepkg -si --noconfirm) || FAILED+=("build yay")
    fi
    rm -rf "$build"
fi

# VS Code: the list has Microsoft's build (visual-studio-code-bin, with the
# extension marketplace). It can't be installed next to "code", the open-source
# build from the official repositories, so replace that one. Its settings and
# shortcuts are copied to where Microsoft's build looks for them.
if [[ " ${aur[*]} " == *" visual-studio-code-bin "* ]] && pacman -Q code >/dev/null 2>&1 &&
        ! pacman -Q visual-studio-code-bin >/dev/null 2>&1; then
    echo "  Replacing \"code\" (open-source VS Code) with Microsoft's VS Code:"
    for f in settings.json keybindings.json; do
        old="$HOME/.config/Code - OSS/User/$f"
        new="$HOME/.config/Code/User/$f"
        if [[ -f $old && ! -e $new ]]; then
            run mkdir -p "$(dirname "$new")"
            run cp "$old" "$new" && echo "  copied your $f"
        fi
    done
    try "remove code" sudo pacman -R --noconfirm code
fi

# One app at a time, so a problem with one doesn't stop the others
for pkg in "${aur[@]}"; do
    if pacman -Q "$pkg" >/dev/null 2>&1; then
        echo "  $pkg: already installed"
        continue
    fi
    echo "  Installing $pkg"
    try "$pkg" yay -S --needed --noconfirm --answerclean None --answerdiff None --removemake "$pkg"
done

# 3. Claude Code, with Anthropic's own installer
echo
echo "3. Claude Code"
if command -v claude >/dev/null 2>&1; then
    echo "  already installed"
elif [[ $DRY == yes ]]; then
    echo "  would run: curl -fsSL https://claude.ai/install.sh | bash"
else
    curl -fsSL https://claude.ai/install.sh | bash || FAILED+=("Claude Code")
fi

# 4. Outlook: classic Outlook is Windows-only, so add Outlook on the web as an app
echo
echo "4. Outlook (web app)"
desktop="$HOME/.local/share/applications/outlook-web.desktop"
if [[ $DRY == yes ]]; then
    echo "  would create: ${desktop/#$HOME/\~}"
else
    mkdir -p "$(dirname "$desktop")"
    cat > "$desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Outlook
Comment=Outlook on the web in its own window
Exec=brave --app=https://outlook.office.com/mail/
Icon=solstice-microsoft-outlook
Categories=Network;Email;
StartupWMClass=outlook.office.com__mail
EOF
    echo "  added \"Outlook\" to your app list"
fi

# 5. VirtualBox: load its kernel part, allow USB devices, then the Extension Pack
echo
echo "5. VirtualBox setup"
if getent group vboxusers >/dev/null 2>&1 || [[ $DRY == yes ]]; then
    try "VirtualBox USB access" sudo usermod -aG vboxusers "$USER"
fi
run sudo modprobe vboxdrv 2>/dev/null ||
    echo "  The VirtualBox kernel part loads after you restart."
# The Extension Pack (USB 3, webcam, disk encryption) goes in after VirtualBox
echo "  Extension Pack:"
try "VirtualBox Extension Pack" yay -S --needed --noconfirm --answerclean None --answerdiff None virtualbox-ext-oracle
# Fullscreen (Right Ctrl + F) is black on Hyprland unless the mini-toolbar is
# off; this also hides the menu and status bars (docs/16-personal-apps.md)
echo "  Fullscreen on Hyprland:"
try "VirtualBox fullscreen fix" "$REPO/home/.local/bin/vbox-hyprland"

# 6. VS Code: keep sign-ins in the system keyring. VS Code picks a keyring by
#    desktop name, doesn't know Hyprland, and otherwise asks to use "weaker
#    encryption". "gnome-libsecret" is the standard keyring (Secret Service),
#    which ksecretd serves and logging in unlocks. Not "kwallet6": that starts
#    a second wallet service that logging in doesn't unlock, so VS Code asked
#    for the wallet password after every restart.
echo
echo "6. VS Code keyring"
argv="$HOME/.vscode/argv.json"
if [[ -f $argv ]] && grep -q '"password-store": *"gnome-libsecret"' "$argv"; then
    echo "  already set in ${argv/#$HOME/\~}"
elif [[ $DRY == yes ]]; then
    echo "  would set \"password-store\": \"gnome-libsecret\" in ${argv/#$HOME/\~}"
elif [[ -f $argv ]] && grep -q '"password-store"' "$argv"; then
    # an older setup chose "kwallet6": switch it
    sed -i 's/"password-store": *"[^"]*"/"password-store": "gnome-libsecret"/; s#// Hyprland is not detected, so name the keyring: KWallet#// Hyprland is not detected, so name the keyring: the system keyring (ksecretd)#' "$argv"
    echo "  switched to the system keyring in ${argv/#$HOME/\~} (sign in to GitHub in VS Code again once)"
elif [[ -f $argv ]]; then
    # add the setting right after the opening { (the file allows comments)
    sed -i '0,/^{/s//{\n\t\/\/ Hyprland is not detected, so name the keyring: the system keyring (ksecretd)\n\t"password-store": "gnome-libsecret",/' "$argv"
    echo "  set in ${argv/#$HOME/\~}"
else
    # VS Code hasn't run yet: create the file, VS Code adds its own entries later
    mkdir -p "$(dirname "$argv")"
    printf '{\n\t// Hyprland is not detected, so name the keyring: the system keyring (ksecretd)\n\t"password-store": "gnome-libsecret"\n}\n' > "$argv"
    echo "  created ${argv/#$HOME/\~}"
fi

echo
if [[ ${#FAILED[@]} -gt 0 ]]; then
    echo "Finished, but these had problems:"
    printf '  - %s\n' "${FAILED[@]}" | sort -u
    echo "Run the script again later; finished parts are skipped."
else
    echo "All done."
fi
[[ $DRY == yes ]] && echo "(That was a dry run. Nothing was changed.)"
echo "Restart your computer so VirtualBox and the new kernel part are ready."

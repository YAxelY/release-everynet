#!/bin/sh
# Installs everynet for the current user: the app, its app-menu entry and
# icons, and if you want it the debug version too. Everything goes under your home folder; the only
# thing that ever uses sudo is installing nftables, and only if you say yes.
# The nftables service is never enabled: everynet doesn't use it.
#
#   From the unpacked tarball:  ./install.sh
#   From a source checkout:     packaging/linux/install.sh   (builds it first)
#   From the internet:          curl -fsSL https://raw.githubusercontent.com/YAxelY/release-everynet/main/install.sh | sh
#                               (uses the latest GitHub release)
#
# Options: --source DIR   use the package in DIR
#          --yes          answer yes to installing nftables
#          --no-nftables  don't offer to install nftables
#          --with-debug   also install "everynet (debug)", which keeps a detailed log
#          --no-debug     don't (the default; removes one installed earlier)
set -eu

# The public repo that carries only the releases; the source stays private.
REPO=YAxelY/release-everynet
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
BIN=${EVERYNET_BIN:-$HOME/.local/bin}
LIB=${EVERYNET_LIB:-$HOME/.local/lib/everynet}
MENU=$DATA/applications
ICONS=$DATA/icons/hicolor

source_dir=
nftables=ask
debug=ask
while [ $# -gt 0 ]; do
    case $1 in
        --source) source_dir=$2; shift ;;
        --yes) nftables=yes ;;
        --no-nftables) nftables=no ;;
        --with-debug) debug=yes ;;
        --no-debug) debug=no ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

# Empty when piped into sh: then there is no folder to look in.
here=
case $0 in */*) [ -f "$0" ] && here=$(dirname "$(readlink -f "$0")") ;; esac

is_package() {
    [ -n "$1" ] && [ -x "$1/everynet" ] && [ -x "$1/everynet-gui" ] && [ -x "$1/debug/everynet-gui" ]
}

fetch() { # url, file
    if command -v curl >/dev/null; then
        curl -fsSL -o "$2" "$1"
    elif command -v wget >/dev/null; then
        wget -q -O "$2" "$1"
    else
        die "this needs curl or wget"
    fi
}

from_github() {
    say "Looking for the latest everynet release..."
    temp=$(mktemp -d)
    fetch "https://api.github.com/repos/$REPO/releases/latest" "$temp/release.json" ||
        die "no release found on github.com/$REPO. Ask for the everynet tarball and run install.sh from it."
    url=$(sed -n 's/.*"browser_download_url": *"\(.*linux-x86_64\.tar\.gz\)".*/\1/p' "$temp/release.json" | head -n1)
    [ -n "$url" ] || die "the latest release has no Linux package."
    file=$(basename "$url")
    say "Downloading $file..."
    fetch "$url" "$temp/$file"
    fetch "$url.sha256" "$temp/$file.sha256"
    (cd "$temp" && sha256sum -c --status "$file.sha256") ||
        die "the download is damaged (checksum mismatch). Nothing was installed."
    tar -C "$temp" -xzf "$temp/$file"
    package=$temp/${file%.tar.gz}
}

find_package() {
    if [ -n "$source_dir" ]; then
        is_package "$source_dir" || die "$source_dir does not hold an everynet package."
        package=$source_dir
    elif is_package "$here"; then
        package=$here
    elif [ -n "$here" ] && [ -f "$here/build.sh" ]; then
        command -v cargo >/dev/null ||
            die "building from source needs Rust: curl https://sh.rustup.rs -sSf | sh (no root needed)"
        "$here/build.sh" --no-appimage
        package=$(ls -dt "$here"/../../target/dist/everynet-*-linux-x86_64/ | head -n1)
    else
        from_github
    fi
}

ask_yes() { # question, preset answer (yes, no or ask)
    case $2 in
        yes) return 0 ;;
        no) return 1 ;;
    esac
    [ -r /dev/tty ] && [ -w /dev/tty ] || return 1
    printf '%s [y/N] ' "$1" > /dev/tty
    read -r answer < /dev/tty || return 1
    case $answer in y | Y | yes) return 0 ;; esac
    return 1
}

have_nft() {
    for p in /usr/sbin/nft /sbin/nft /usr/bin/nft /bin/nft; do
        [ -x "$p" ] && return 0
    done
    return 1
}

offer_nftables() {
    have_nft && return 0
    [ -x "$LIB/nft/nft" ] && return 0 # the package's own copy will do
    say "All apps mode needs nftables, which isn't installed."
    if command -v apt-get >/dev/null; then set -- apt-get install -y nftables
    elif command -v dnf >/dev/null; then set -- dnf install -y nftables
    elif command -v pacman >/dev/null; then set -- pacman -S --noconfirm nftables
    elif command -v zypper >/dev/null; then set -- zypper install -y nftables
    else
        say "Install the nftables package with your package manager to use it."
        return 0
    fi
    if ask_yes "Install it now with sudo? (It won't enable any service.)" "$nftables"; then
        sudo "$@" || say "That didn't work. Install nftables later to use All apps mode."
    else
        say "Skipped. Install it later with: sudo $*"
    fi
}

[ "$(uname -m)" = x86_64 ] || die "everynet packages are for 64-bit Intel/AMD (x86_64)."
[ -n "${HOME:-}" ] || die "HOME is not set"
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo: everynet installs for you alone."

find_package

install -Dm755 "$package/everynet" "$BIN/everynet"
install -Dm755 "$package/everynet-gui" "$BIN/everynet-gui"
install -Dm755 "$package/uninstall.sh" "$LIB/uninstall.sh"
# everynet's own nft, used only when the system has none: offline installs work.
if [ -d "$package/nft" ]; then
    rm -rf "$LIB/nft"
    cp -r "$package/nft" "$LIB/nft"
fi
install -Dm644 "$package/icons/LICENSE.md" "$LIB/ICONS-LICENSE.md"

menu_entry() { # name, program, window class, file
    sed -e "s|@NAME@|$1|" -e "s|@EXEC@|$2|" -e "s|@WMCLASS@|$3|" "$package/everynet.desktop" > "$4"
}
mkdir -p "$MENU"
menu_entry everynet "$BIN/everynet-gui" everynet-gui "$MENU/everynet.desktop"
if ask_yes "Also install \"everynet (debug)\"? Only useful for reporting a problem: it keeps a detailed log." "$debug"; then
    install -Dm755 "$package/debug/everynet" "$LIB/debug/everynet"
    install -Dm755 "$package/debug/everynet-gui" "$LIB/debug/everynet-gui"
    menu_entry "everynet (debug)" "$LIB/debug/everynet-gui" everynet-gui-debug "$MENU/everynet-debug.desktop"
    with_debug=yes
else
    rm -rf "$LIB/debug"
    rm -f "$MENU/everynet-debug.desktop"
    with_debug=no
fi
for size in 16 24 32 48 64 128 256 512; do
    install -Dm644 "$package/icons/everynet-$size.png" "$ICONS/${size}x$size/apps/everynet.png"
done
install -Dm644 "$package/icons/everynet.svg" "$ICONS/scalable/apps/everynet.svg"
update-desktop-database -q "$MENU" 2>/dev/null || true
gtk-update-icon-cache -qtf "$ICONS" 2>/dev/null || true

# The same app under its old name (pdanet-rs): remove what `make install` once put here.
rm -f "$BIN/pdanet" "$BIN/pdanet-gui" "$MENU/pdanet-gui.desktop"

offer_nftables

say ""
say "everynet is installed. Open it from the app menu, or run: $BIN/everynet status"
case :$PATH: in
    *:"$BIN":*) ;;
    *) say "$BIN is not on your PATH yet; open a new terminal, or use the full path." ;;
esac
[ "$with_debug" = yes ] && say "The debug version is in the app menu as \"everynet (debug)\"."
say "To remove it: $LIB/uninstall.sh"
if pgrep -f "^$BIN/everynet-gui" >/dev/null 2>&1; then
    say "An older copy is still running: quit it from the tray icon, then start everynet again."
fi

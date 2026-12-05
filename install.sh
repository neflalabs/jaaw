#!/usr/bin/env bash
#
# Linux/macOS installer & dependency helper for jaaw
# Supports local execution & one-line install (curl -fsSL ... | bash)
# Usage: ./install.sh [PREFIX]   (default PREFIX=/usr/local)

set -euo pipefail

PREFIX="${1:-/usr/local}"
REPO_RAW_URL="https://raw.githubusercontent.com/neflalabs/jaaw/main"

# Colors and styling
BOLD='\033[1m'
DIM='\033[2m'
RED='\033[31m'
GREEN='\033[32m'
YELLOW='\033[33m'
CYAN='\033[36m'
RESET='\033[0m'

# Detect if running from local repo or via curl/stdin
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"

TMP_DIR=""
cleanup() {
    [ -n "$TMP_DIR" ] && rm -rf "$TMP_DIR" 2>/dev/null || true
}
trap cleanup EXIT

die() {
    echo -e "\n${RED}${BOLD}[!] Error:${RESET} $*" >&2
    exit 1
}

# 1. Distro & Package Manager Detection
detect_distro() {
    local distro_name="Linux"
    if [ -f /etc/os-release ]; then
        # shellcheck disable=SC1091
        distro_name=$(. /etc/os-release && echo "${PRETTY_NAME:-$NAME}")
    fi
    echo "$distro_name"
}

detect_pkg_manager() {
    local m
    for m in dnf apt pacman zypper apk; do
        if command -v "$m" >/dev/null 2>&1; then
            echo "$m"
            return 0
        fi
    done
    echo ""
}

# 2. Dependency Package Names
get_pkg_name() {
    local tool="$1"
    local mgr="$2"
    case "$tool:$mgr" in
        adb:apt)                                   echo "adb" ;;
        adb:dnf|adb:zypper|adb:pacman|adb:apk)     echo "android-tools" ;;
        qrencode:apk)                              echo "libqrencode-tools" ;;
        qrencode:*)                                echo "qrencode" ;;
        avahi-browse:dnf|avahi-browse:zypper)      echo "avahi-tools" ;;
        avahi-browse:apt)                          echo "avahi-utils" ;;
        avahi-browse:pacman|avahi-browse:apk)      echo "avahi" ;;
        scrcpy:*)                                  echo "scrcpy" ;;
        *)                                         echo "$tool" ;;
    esac
}

# --- Latest adb from Google, independent of distro package versions ---
adb_supports_pairing() {
    local bin="$1"
    [ -x "$bin" ] || return 1
    local out
    out=$("$bin" pair 2>&1 || true)
    [[ "$out" == *"usage: adb pair"* ]]
}

platform_tools_zip() {
    case "$(uname -s)" in
        Linux)                   echo "platform-tools-latest-linux.zip" ;;
        Darwin)                  echo "platform-tools-latest-darwin.zip" ;;
        MINGW*|MSYS*|CYGWIN*)    echo "platform-tools-latest-windows.zip" ;;
        *)                       return 1 ;;
    esac
}

extract_zip() {
    local zip="$1" dest="$2"
    mkdir -p "$dest"
    if command -v unzip >/dev/null 2>&1; then
        unzip -q -o "$zip" -d "$dest"
    elif command -v bsdtar >/dev/null 2>&1; then
        bsdtar -xf "$zip" -C "$dest"
    elif command -v python3 >/dev/null 2>&1; then
        python3 -m zipfile -e "$zip" "$dest"
    else
        return 1
    fi
}

setup_adb() {
    echo ""
    echo -e "${BOLD}Setup adb (platform-tools terbaru):${RESET}"

    # Explicit override wins.
    if [ -n "${JAAW_ADB:-}" ]; then
        if adb_supports_pairing "$JAAW_ADB"; then
            echo -e "  [✓] JAAW_ADB      : ${GREEN}$JAAW_ADB${RESET} (siap pairing)"
            return 0
        fi
        echo -e "  ${YELLOW}[!]${RESET} JAAW_ADB='$JAAW_ADB' tidak mendukung 'adb pair'; diabaikan."
    fi

    local current=""
    current=$(command -v adb 2>/dev/null || true)
    if [ -n "$current" ] && adb_supports_pairing "$current"; then
        echo -e "  [✓] adb           : ${GREEN}$current${RESET} (sudah mendukung pairing)"
        return 0
    fi
    if [ -n "$current" ]; then
        echo -e "  [✗] adb           : ${YELLOW}$current${RESET} terlalu lama / tidak mendukung 'adb pair'."
    else
        echo -e "  [✗] adb           : ${RED}Belum terpasang${RESET}."
    fi

    if [ "${JAAW_SKIP_ADB_SETUP:-0}" = "1" ]; then
        echo -e "  ${YELLOW}[!]${RESET} Dilewati (JAAW_SKIP_ADB_SETUP=1)."
        return 0
    fi

    local zip
    zip=$(platform_tools_zip) || die "OS tidak didukung untuk unduhan platform-tools otomatis."
    command -v curl >/dev/null 2>&1 || die "curl tidak ditemukan; install curl atau set JAAW_SKIP_ADB_SETUP=1."

    [ -n "$TMP_DIR" ] || TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/jaaw-install.XXXXXX")
    local pt_dir="$TMP_DIR/platform-tools"
    mkdir -p "$pt_dir"

    echo -e "  [i] Mengunduh ${CYAN}$zip${RESET} dari Google..."
    curl -fsSL --retry 2 "https://dl.google.com/android/repository/$zip" \
        -o "$TMP_DIR/platform-tools.zip" || die "Gagal mengunduh platform-tools."
    extract_zip "$TMP_DIR/platform-tools.zip" "$pt_dir" \
        || die "Gagal mengekstrak arsip (butuh unzip, bsdtar, atau python3)."

    local src="$pt_dir/platform-tools/adb"
    [ -x "$src" ] || src="$pt_dir/platform-tools/adb.exe"
    [ -x "$src" ] || die "adb tidak ditemukan di dalam arsip platform-tools."
    adb_supports_pairing "$src" || die "adb hasil unduhan tidak mendukung 'adb pair'."

    local dest=""
    if mkdir -p "$PREFIX/bin" 2>/dev/null && [ -w "$PREFIX/bin" ]; then
        dest="$PREFIX/bin/adb"
        install -m 0755 "$src" "$dest"
    elif command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        dest="$PREFIX/bin/adb"
        sudo mkdir -p "$PREFIX/bin"
        sudo install -m 0755 "$src" "$dest"
    else
        # No writable prefix and no passwordless sudo: keep it user-local.
        dest="$HOME/.local/bin/adb"
        mkdir -p "$HOME/.local/bin"
        install -m 0755 "$src" "$dest"
        case ":$PATH:" in
            *":$HOME/.local/bin:"*) ;;
            *)
                for rc in "$HOME/.profile" "$HOME/.bashrc" "$HOME/.zshrc"; do
                    [ -e "$rc" ] || touch "$rc"
                    grep -qF 'export PATH="$HOME/.local/bin:$PATH"' "$rc" 2>/dev/null \
                        || printf '\n%s\n' 'export PATH="$HOME/.local/bin:$PATH"' >> "$rc"
                done
                echo -e "  [i] ${DIM}PATH user-local ditambahkan di ~/.profile, ~/.bashrc, ~/.zshrc${RESET}"
                ;;
        esac
    fi

    "$dest" kill-server >/dev/null 2>&1 || true
    adb_supports_pairing "$dest" || die "Instalasi adb gagal diverifikasi."
    echo -e "  [✓] adb terpasang  : ${GREEN}$dest${RESET}"
    local ver_line
    ver_line=$(grep -m1 '^Version' < <("$dest" version 2>/dev/null) || true)
    echo -e "      ${DIM}${ver_line}${RESET}"
}

# Interactive Dependency Helper
check_and_install_dependencies() {
    local distro
    distro=$(detect_distro)
    local mgr
    mgr=$(detect_pkg_manager)

    echo -e "${CYAN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
    echo -e "${GREEN}${BOLD}                    JAAW INSTALLER & SETUP                        ${RESET}"
    echo -e "${CYAN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
    echo -e "  Distro          : ${BOLD}$distro${RESET} ($(uname -m))"
    [ -n "$mgr" ] && echo -e "  Package Manager : ${BOLD}$mgr${RESET}"
    echo ""

    echo -e "${BOLD}Pemeriksaan Dependensi Sistem:${RESET}"

    local missing_pkgs=()

    # adb ditangani terpisah oleh setup_adb() (selalu platform-tools terbaru).
    echo -e "  [i] adb          : ${CYAN}Dicek terpisah${RESET} (setup platform-tools terbaru)"

    # qrencode
    if command -v qrencode >/dev/null 2>&1; then
        echo -e "  [✓] qrencode     : ${GREEN}Terpasang${RESET} ($(command -v qrencode))"
    else
        local p
        p=$(get_pkg_name "qrencode" "$mgr")
        echo -e "  [✗] qrencode     : ${RED}Belum terpasang${RESET} (${YELLOW}paket: $p${RESET})"
        [ -n "$p" ] && missing_pkgs+=("$p")
    fi

    # avahi-browse
    if command -v avahi-browse >/dev/null 2>&1; then
        echo -e "  [✓] avahi-browse : ${GREEN}Terpasang${RESET} ($(command -v avahi-browse))"
    else
        local p
        p=$(get_pkg_name "avahi-browse" "$mgr")
        echo -e "  [✗] avahi-browse : ${YELLOW}Belum terpasang${RESET} (disarankan untuk mDNS, ${YELLOW}paket: $p${RESET})"
        [ -n "$p" ] && missing_pkgs+=("$p")
    fi

    # scrcpy (optional)
    local missing_scrcpy=false
    if command -v scrcpy >/dev/null 2>&1; then
        echo -e "  [✓] scrcpy       : ${GREEN}Terpasang${RESET} (opsional - screen mirroring)"
    else
        echo -e "  [-] scrcpy       : ${DIM}Tidak terpasang${RESET} (opsional - untuk fitur 'jaaw -s' mirror screen)"
        missing_scrcpy=true
    fi
    echo ""

    # Check if interactive terminal input is available
    if [ -t 0 ] || [ -e /dev/tty ]; then
        if [ ${#missing_pkgs[@]} -gt 0 ] && [ -n "$mgr" ]; then
            local cmd=""
            case "$mgr" in
                dnf)    cmd="sudo dnf install -y ${missing_pkgs[*]}" ;;
                apt)    cmd="sudo apt update && sudo apt install -y ${missing_pkgs[*]}" ;;
                pacman) cmd="sudo pacman -S --noconfirm ${missing_pkgs[*]}" ;;
                zypper) cmd="sudo zypper install -y ${missing_pkgs[*]}" ;;
                apk)    cmd="sudo apk add ${missing_pkgs[*]}" ;;
            esac

            echo -e "${YELLOW}Dependensi yang belum lengkap:${RESET} ${BOLD}${missing_pkgs[*]}${RESET}"
            echo -ne "${BOLD}Ingin menginstall paket di atas sekarang? [Y/n]: ${RESET}"
            local ans=""
            if [ -e /dev/tty ]; then
                read -r ans </dev/tty || true
            else
                read -r ans || true
            fi
            ans="${ans:-y}"

            if [[ "$ans" =~ ^[Yy]$ ]]; then
                echo -e "Menjalankan: ${CYAN}$cmd${RESET}"
                eval "$cmd" || echo -e "${YELLOW}[!] Gagal otomatis menginstall. Anda dapat menginstall manual nanti.${RESET}"
                echo ""
            fi
        fi

        if [ "$missing_scrcpy" = true ] && [ -n "$mgr" ]; then
            echo -ne "${BOLD}Ingin menginstall scrcpy (mirror layar HP) sekarang? [y/N]: ${RESET}"
            local ans_scrcpy=""
            if [ -e /dev/tty ]; then
                read -r ans_scrcpy </dev/tty || true
            else
                read -r ans_scrcpy || true
            fi
            if [[ "$ans_scrcpy" =~ ^[Yy]$ ]]; then
                local scrcpy_cmd="sudo $mgr install -y scrcpy"
                [ "$mgr" = "pacman" ] && scrcpy_cmd="sudo pacman -S --noconfirm scrcpy"
                [ "$mgr" = "apt" ] && scrcpy_cmd="sudo apt install -y scrcpy"
                echo -e "Menjalankan: ${CYAN}$scrcpy_cmd${RESET}"
                eval "$scrcpy_cmd" || true
                echo ""
            fi
        fi
    fi
}

check_and_install_dependencies
setup_adb

if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/bin/jaaw" ]; then
    SRC_BIN="$SCRIPT_DIR/bin/jaaw"
    SRC_BASH_COMP="$SCRIPT_DIR/completions/jaaw.bash"
    SRC_ZSH_COMP="$SCRIPT_DIR/completions/_jaaw"
    SRC_FISH_COMP="$SCRIPT_DIR/completions/jaaw.fish"
else
    echo "Mengunduh jaaw dari GitHub repository..."
    TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/jaaw-install.XXXXXX")
    SRC_BIN="$TMP_DIR/jaaw"
    SRC_BASH_COMP="$TMP_DIR/jaaw.bash"
    SRC_ZSH_COMP="$TMP_DIR/_jaaw"
    SRC_FISH_COMP="$TMP_DIR/jaaw.fish"

    curl -fsSL "$REPO_RAW_URL/bin/jaaw" -o "$SRC_BIN" || { echo "Error: Gagal mendownload jaaw." >&2; exit 1; }
    curl -fsSL "$REPO_RAW_URL/completions/jaaw.bash" -o "$SRC_BASH_COMP" 2>/dev/null || true
    curl -fsSL "$REPO_RAW_URL/completions/_jaaw" -o "$SRC_ZSH_COMP" 2>/dev/null || true
    curl -fsSL "$REPO_RAW_URL/completions/jaaw.fish" -o "$SRC_FISH_COMP" 2>/dev/null || true
fi

DEST_BIN="$PREFIX/bin/jaaw"

echo "Memasang jaaw ke $DEST_BIN ..."
if mkdir -p "$PREFIX/bin" 2>/dev/null && [ -w "$PREFIX/bin" ]; then
    install -m 0755 "$SRC_BIN" "$DEST_BIN"
elif command -v sudo >/dev/null 2>&1; then
    sudo mkdir -p "$PREFIX/bin"
    sudo install -m 0755 "$SRC_BIN" "$DEST_BIN"
else
    mkdir -p "$PREFIX/bin"
    install -m 0755 "$SRC_BIN" "$DEST_BIN"
fi
echo -e "  [✓] Binary terinstall : ${GREEN}$DEST_BIN${RESET}"

# Install Bash completion
if [ -f "$SRC_BASH_COMP" ]; then
    BASH_COMP_DIR="/usr/share/bash-completion/completions"
    [ ! -d "$BASH_COMP_DIR" ] && [ -d "/etc/bash_completion.d" ] && BASH_COMP_DIR="/etc/bash_completion.d"

    if [ -w "$BASH_COMP_DIR" ] 2>/dev/null; then
        mkdir -p "$BASH_COMP_DIR"
        install -m 0644 "$SRC_BASH_COMP" "$BASH_COMP_DIR/jaaw" 2>/dev/null && echo -e "  [✓] Bash completion   : ${GREEN}$BASH_COMP_DIR/jaaw${RESET}" || true
    elif command -v sudo >/dev/null 2>&1; then
        sudo mkdir -p "$BASH_COMP_DIR" 2>/dev/null || true
        sudo install -m 0644 "$SRC_BASH_COMP" "$BASH_COMP_DIR/jaaw" 2>/dev/null && echo -e "  [✓] Bash completion   : ${GREEN}$BASH_COMP_DIR/jaaw${RESET}" || true
    fi
fi

# Install Zsh completion
if [ -f "$SRC_ZSH_COMP" ]; then
    ZSH_COMP_DIR="/usr/share/zsh/site-functions"
    if [ -w "$ZSH_COMP_DIR" ] 2>/dev/null; then
        mkdir -p "$ZSH_COMP_DIR"
        install -m 0644 "$SRC_ZSH_COMP" "$ZSH_COMP_DIR/_jaaw" 2>/dev/null && echo -e "  [✓] Zsh completion    : ${GREEN}$ZSH_COMP_DIR/_jaaw${RESET}" || true
    elif command -v sudo >/dev/null 2>&1; then
        sudo mkdir -p "$ZSH_COMP_DIR" 2>/dev/null || true
        sudo install -m 0644 "$SRC_ZSH_COMP" "$ZSH_COMP_DIR/_jaaw" 2>/dev/null && echo -e "  [✓] Zsh completion    : ${GREEN}$ZSH_COMP_DIR/_jaaw${RESET}" || true
    fi
fi

# Install Fish completion
if [ -f "${SRC_FISH_COMP:-}" ]; then
    FISH_COMP_DIR="/usr/share/fish/vendor_completions.d"
    if [ -w "$FISH_COMP_DIR" ] 2>/dev/null; then
        mkdir -p "$FISH_COMP_DIR"
        install -m 0644 "$SRC_FISH_COMP" "$FISH_COMP_DIR/jaaw.fish" 2>/dev/null && echo -e "  [✓] Fish completion   : ${GREEN}$FISH_COMP_DIR/jaaw.fish${RESET}" || true
    elif command -v sudo >/dev/null 2>&1; then
        sudo mkdir -p "$FISH_COMP_DIR" 2>/dev/null || true
        sudo install -m 0644 "$SRC_FISH_COMP" "$FISH_COMP_DIR/jaaw.fish" 2>/dev/null && echo -e "  [✓] Fish completion   : ${GREEN}$FISH_COMP_DIR/jaaw.fish${RESET}" || true
    fi
fi

echo ""
echo -e "${GREEN}${BOLD}[✓] Instalasi jaaw selesai!${RESET}"
echo -e "adb aktif : ${GREEN}$(command -v adb 2>/dev/null || echo 'tidak di PATH') ${RESET}"
echo -e "Pastikan ${CYAN}$PREFIX/bin${RESET} ada di PATH Anda, lalu jalankan:"
echo -e "  ${BOLD}jaaw -w${RESET}      (Buka Menu Wizard Interaktif)"
echo -e "  ${BOLD}jaaw -p${RESET}      (Scan QR Code Pairing Android)"
echo -e "  ${BOLD}jaaw --help${RESET}  (Lihat semua opsi)"


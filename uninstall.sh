#!/usr/bin/env bash
#
# Linux uninstaller for jaaw
# Supports local execution & one-line uninstaller (curl -fsSL ... | bash)
# Usage: ./uninstall.sh [PREFIX] [--purge] (default PREFIX=/usr/local)

set -euo pipefail

# Colors and styling
BOLD='\033[1m'
DIM='\033[2m'
RED='\033[31m'
GREEN='\033[32m'
YELLOW='\033[33m'
CYAN='\033[36m'
RESET='\033[0m'

PREFIX="/usr/local"
PURGE=false
INTERACTIVE=true

for arg in "$@"; do
    case "$arg" in
        --purge|-p)
            PURGE=true
            INTERACTIVE=false
            ;;
        --non-interactive|-y)
            INTERACTIVE=false
            ;;
        -h|--help)
            echo -e "${BOLD}Usage:${RESET} $0 [PREFIX] [--purge]"
            echo "  PREFIX   Installation directory prefix (default: /usr/local)"
            echo "  --purge  Also delete configuration & device history (~/.config/jaaw)"
            exit 0
            ;;
        *)
            if [[ "$arg" != -* ]]; then
                PREFIX="$arg"
            fi
            ;;
    esac
done

echo -e "${CYAN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
echo -e "${RED}${BOLD}                    UNINSTALLING JAAW                             ${RESET}"
echo -e "${CYAN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
echo ""

# Find binary
DEST="$PREFIX/bin/jaaw"
if [ ! -f "$DEST" ] && command -v jaaw >/dev/null 2>&1; then
    DEST=$(command -v jaaw)
fi

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/jaaw"

# Remove binary
if [ -f "$DEST" ]; then
    if [ -w "$DEST" ] || [ -w "$(dirname "$DEST")" ]; then
        rm -f "$DEST"
    elif command -v sudo >/dev/null 2>&1; then
        sudo rm -f "$DEST"
    fi
    echo -e "  [✓] Berhasil menghapus binary        : ${GREEN}$DEST${RESET}"
else
    echo -e "  [i] Binary $DEST tidak ditemukan."
fi

# Remove completions
for comp in /usr/share/bash-completion/completions/jaaw \
            /etc/bash_completion.d/jaaw \
            /usr/share/zsh/site-functions/_jaaw \
            /usr/share/fish/vendor_completions.d/jaaw.fish; do
    if [ -f "$comp" ]; then
        if [ -w "$comp" ] || [ -w "$(dirname "$comp")" ]; then
            rm -f "$comp" 2>/dev/null || true
        elif command -v sudo >/dev/null 2>&1; then
            sudo rm -f "$comp" 2>/dev/null || true
        fi
        echo -e "  [✓] Berhasil menghapus completion    : ${GREEN}$comp${RESET}"
    fi
done

# Remove jaaw init snippets from shell config files
# jaaw init injects a block between "# BEGIN jaaw" and "# END jaaw" markers,
# or a block starting with "# jaaw smart adb wrapper" (legacy, no markers).
remove_shell_snippet() {
    local file="$1"
    [ -f "$file" ] || return 0

    # Check if file contains any jaaw injection
    if ! grep -q 'jaaw' "$file" 2>/dev/null; then
        return 0
    fi

    local tmp
    tmp=$(mktemp "${TMPDIR:-/tmp}/jaaw-rc-clean.XXXXXX")

    # A legacy block has no END marker. Never delete to EOF unless its
    # terminator is actually present, otherwise user config is destroyed.
    if grep -q '^# jaaw smart adb wrapper' "$file" 2>/dev/null; then
        local legacy_ok
        legacy_ok=$(awk '
            /# jaaw smart adb wrapper/ { legacy=1; next }
            legacy && (/^if[[:space:]]/ || /^complete -c adb -s s -a/ || /^complete -F _jaaw_adb_complete_bash adb/) { found=1; exit }
            END { print found ? "yes" : "no" }
        ' "$file" 2>/dev/null || true)
        if [ "$legacy_ok" != "yes" ]; then
            echo -e "  ${YELLOW}[!]${RESET} Snippet legacy tanpa penanda akhir ditemukan di ${BOLD}$file${RESET}; dilewati untuk menghindari penghapusan konfigurasi. Hapus manual blok 'jaaw smart adb wrapper'." >&2
            rm -f "$tmp"
            return 0
        fi
    fi

    # Remove marked block: # BEGIN jaaw ... # END jaaw
    # Remove legacy block: # jaaw smart adb wrapper ... until its known terminator
    awk '
        /# BEGIN jaaw/ { skip=1; next }
        /# END jaaw/   { skip=0; next }
        skip           { next }
        /# jaaw smart adb wrapper/ { legacy=1; next }
        legacy && /^if[[:space:]]/ { legacy_if=1; next }
        legacy && legacy_if && /^fi[[:space:]]*$/ { legacy=0; legacy_if=0; next }
        legacy && /^complete -c adb -s s -a/ { legacy=0; next }
        legacy { next }
        { print }
    ' "$file" > "$tmp" 2>/dev/null

    # Only overwrite if we actually changed something
    if ! diff -q "$file" "$tmp" > /dev/null 2>&1; then
        cp -p "$file" "${file}.jaaw-bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null || true
        mv "$tmp" "$file"
        echo -e "  [✓] Berhasil membersihkan snippet jaaw dari: ${GREEN}$file${RESET}"
    else
        rm -f "$tmp"
    fi
}

echo ""
echo -e "${BOLD}Membersihkan snippet 'jaaw init' dari shell config...${RESET}"

# Bash
remove_shell_snippet "$HOME/.bashrc"
remove_shell_snippet "$HOME/.bash_profile"
remove_shell_snippet "$HOME/.profile"

# Zsh
remove_shell_snippet "$HOME/.zshrc"
remove_shell_snippet "$HOME/.zprofile"

# Fish (fish stores functions in separate files, but jaaw init outputs to stdout)
# Clean fish config if user manually appended it
FISH_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish"
remove_shell_snippet "$FISH_CONFIG"

# Check if purge should be asked interactively
if [ "$PURGE" = false ] && [ "$INTERACTIVE" = true ] && [ -d "$CONFIG_DIR" ]; then
    if [ -t 0 ] || [ -e /dev/tty ]; then
        echo ""
        echo -ne "${YELLOW}Hapus juga seluruh riwayat & konfigurasi perangkat ($CONFIG_DIR)? [y/N]: ${RESET}"
        ans=""
        if [ -e /dev/tty ]; then
            read -r ans < /dev/tty || true
        else
            read -r ans || true
        fi
        if [[ "$ans" =~ ^[Yy]$ ]]; then
            PURGE=true
        fi
    fi
fi

# Purge config if requested
if [ "$PURGE" = true ]; then
    if [ -d "$CONFIG_DIR" ]; then
        rm -rf "$CONFIG_DIR"
        echo -e "  [✓] Berhasil menghapus riwayat & config: ${GREEN}$CONFIG_DIR${RESET}"
    fi
else
    if [ -d "$CONFIG_DIR" ]; then
        echo ""
        echo -e "  ${DIM}[i] Riwayat perangkat di $CONFIG_DIR tetap dipertahankan.${RESET}"
        echo -e "  ${DIM}    (Gunakan flag '--purge' jika ingin menghapus seluruh data)${RESET}"
    fi
fi

echo ""
echo -e "${GREEN}${BOLD}[✓] Selesai! jaaw telah berhasil di-uninstall dari sistem.${RESET}"
echo -e "  ${DIM}Restart shell atau jalankan: ${BOLD}exec \$SHELL${RESET}${DIM} agar perubahan aktif.${RESET}"


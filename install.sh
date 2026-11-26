#!/usr/bin/env bash
#
# Copyright (C) 2026 cadmium
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Per-user installer for the "Send with Blip" Nautilus extension.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_FILE="$SCRIPT_DIR/nautilus-blip.py"
DEST_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/nautilus-python/extensions"
DEST_FILE="$DEST_DIR/nautilus-blip.py"

NATIVE_COMMAND="blip"
FLATPAK_COMMAND="flatpak run net.blip.Blip"

forced=""
assume_yes=false
native_available=false
flatpak_available=false
native_path=""
kind=""
tmp_file=""

say() {
    printf '%s\n' "$*"
}

warn() {
    printf 'Warning: %s\n' "$*" >&2
}

die() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [ -n "$tmp_file" ] && [ -e "$tmp_file" ]; then
        rm -f -- "$tmp_file"
    fi
}
trap cleanup EXIT

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

Install the "Send with Blip" extension for the current user.

Options:
  --native     Use the native 'blip' command.
  --flatpak    Use the Blip Flatpak (net.blip.Blip).
  -y, --yes    Skip the confirmation prompt.
  -h, --help   Show this help.

Without --native or --flatpak, the installer detects which version of Blip
is installed. If both or neither are found, it asks you to choose.
EOF
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --native)
                [ -z "$forced" ] || [ "$forced" = "native" ] \
                    || die "--native and --flatpak are mutually exclusive."
                forced="native"
                ;;
            --flatpak)
                [ -z "$forced" ] || [ "$forced" = "flatpak" ] \
                    || die "--native and --flatpak are mutually exclusive."
                forced="flatpak"
                ;;
            -y|--yes)
                assume_yes=true
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                die "Unknown option: $1 (try --help)."
                ;;
        esac
        shift
    done
}

detect_blip() {
    if command -v blip >/dev/null 2>&1; then
        native_available=true
        native_path="$(command -v blip)"
    fi

    if command -v flatpak >/dev/null 2>&1 \
        && flatpak info net.blip.Blip >/dev/null 2>&1; then
        flatpak_available=true
    fi

    say "Checking for Blip..."
    if $native_available; then
        say "  Native:  found ($native_path)"
    else
        say "  Native:  not found"
    fi
    if $flatpak_available; then
        say "  Flatpak: found (net.blip.Blip)"
    else
        say "  Flatpak: not found"
    fi
    say ""
}

prompt_for_choice() {
    local choice

    if $native_available && $flatpak_available; then
        say "Both a native Blip and the Blip Flatpak are installed."
    else
        say "No installed version of Blip was found."
    fi

    say "Which command should \"Send with Blip\" use?"
    if $native_available; then
        say "  1) Native  ($native_path)"
    else
        say "  1) Native  (blip)"
    fi
    if $flatpak_available; then
        say "  2) Flatpak (net.blip.Blip)"
    else
        say "  2) Flatpak (flatpak run net.blip.Blip)"
    fi

    while true; do
        printf 'Choice [1]: ' >&2
        if ! read -r choice; then
            die "No input received."
        fi
        case "${choice:-1}" in
            1)
                kind="native"
                return
                ;;
            2)
                kind="flatpak"
                return
                ;;
            *)
                say "Please enter 1 or 2."
                ;;
        esac
    done
}

nautilus_python_installed() {
    local dir
    for dir in \
        /usr/lib/nautilus/extensions-4 \
        /usr/lib64/nautilus/extensions-4 \
        /usr/lib/*/nautilus/extensions-4
    do
        if [ -e "$dir/libnautilus-python.so" ]; then
            return 0
        fi
    done
    return 1
}

confirm_install() {
    local blip_command="$1"
    local answer

    if $assume_yes; then
        return 0
    fi

    say ""
    say "Install \"Send with Blip\" for this user?"
    say "  Extension: $DEST_FILE"
    say "  Command:   $blip_command"
    if [ -e "$DEST_FILE" ]; then
        say "  (The existing extension file will be replaced.)"
    fi

    while true; do
        printf 'Proceed? [Y/n] ' >&2
        if ! read -r answer; then
            say ""
            say "Installation cancelled."
            return 1
        fi
        case "$answer" in
            ""|[yY]|[yY][eE][sS])
                return 0
                ;;
            [nN]|[nN][oO])
                say "Installation cancelled."
                return 1
                ;;
            *)
                say "Please answer y or n."
                ;;
        esac
    done
}

install_extension() {
    local blip_command="$1"

    mkdir -p "$DEST_DIR"
    tmp_file="$(mktemp "$DEST_DIR/.nautilus-blip.XXXXXX")"

    sed "s|^BLIP_COMMAND = \"__BLIP_COMMAND__\"$|BLIP_COMMAND = \"$blip_command\"|" \
        "$SOURCE_FILE" > "$tmp_file"
    if ! grep -Fqx "BLIP_COMMAND = \"$blip_command\"" "$tmp_file"; then
        die "Failed to set the Blip command in the extension file."
    fi
    chmod 644 "$tmp_file"
    mv -f -- "$tmp_file" "$DEST_FILE"
    tmp_file=""
}

main() {
    parse_args "$@"

    [ -f "$SOURCE_FILE" ] || die "Extension file not found: $SOURCE_FILE"
    [ -n "${HOME:-}" ] || die "HOME is not set."

    detect_blip

    if [ -n "$forced" ]; then
        kind="$forced"
    elif $native_available && ! $flatpak_available; then
        kind="native"
        say "Using the native Blip command."
    elif ! $native_available && $flatpak_available; then
        kind="flatpak"
        say "Using the Blip Flatpak."
    else
        if $assume_yes; then
            die "Both or neither Blip version was found; pass --native or --flatpak together with --yes."
        fi
        prompt_for_choice
        say ""
    fi

    if [ "$kind" = "native" ]; then
        blip_command="$NATIVE_COMMAND"
        if ! $native_available; then
            warn "'blip' is not currently in your PATH. Install native Blip, or the menu item will do nothing."
        fi
    else
        blip_command="$FLATPAK_COMMAND"
        if ! $flatpak_available; then
            warn "The Blip Flatpak is not currently installed."
            warn "Install it with: flatpak install flathub net.blip.Blip"
        fi
    fi

    if ! nautilus_python_installed; then
        warn "nautilus-python was not found. Install it with your package manager, or the extension will not load."
        say ""
    fi

    if ! confirm_install "$blip_command"; then
        exit 0
    fi

    install_extension "$blip_command"

    say ""
    say "Installed \"Send with Blip\"."
    say ""
    say "Restart Nautilus to load it:"
    say "  nautilus -q"
    say ""
    say "Then reopen Files and right-click a file or folder."
}

main "$@"

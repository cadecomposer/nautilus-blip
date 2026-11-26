#!/usr/bin/env python3
# Copyright (C) 2026 cadmium
# SPDX-License-Identifier: GPL-3.0-or-later

"""Nautilus extension that opens the selected files or folders in Blip."""

import shlex
import shutil
import subprocess

import gi

# Older Nautilus releases ship the 4.0 introspection API; newer ones ship
# 4.1. Use whichever version is available (or already loaded by Nautilus).
for _api_version in ("4.1", "4.0"):
    try:
        gi.require_version("Nautilus", _api_version)
        break
    except ValueError:
        pass

from gi.repository import GObject, Nautilus

# install.sh replaces this placeholder with the command Blip was installed
# with, either "blip" or "flatpak run net.blip.Blip". If it is left as-is
# (manual install), the command is detected at runtime instead.
BLIP_COMMAND = "__BLIP_COMMAND__"

_MENU_ITEM_NAME = "NautilusBlip::send_with_blip"
_cached_command = None


def _flatpak_blip_installed() -> bool:
    flatpak = shutil.which("flatpak")
    if not flatpak:
        return False

    try:
        result = subprocess.run(
            [flatpak, "info", "net.blip.Blip"],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=10,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return False

    return result.returncode == 0


def _blip_command() -> list[str]:
    """Return the Blip command as an argument list, or [] if unavailable."""
    global _cached_command

    if _cached_command is not None:
        return _cached_command

    if BLIP_COMMAND and "__BLIP_COMMAND__" not in BLIP_COMMAND:
        _cached_command = shlex.split(BLIP_COMMAND)
    elif shutil.which("blip"):
        _cached_command = ["blip"]
    elif _flatpak_blip_installed():
        _cached_command = ["flatpak", "run", "net.blip.Blip"]
    else:
        _cached_command = []

    return _cached_command


class BlipExtension(GObject.GObject, Nautilus.MenuProvider):
    def get_file_items(self, *args):
        # nautilus-python 4.0 passes (files); older versions pass
        # (window, files). Using *args supports both.
        files = args[-1]

        if not files or not _blip_command():
            return []

        # Blip needs local paths, so hide the item if anything in the
        # selection is remote or otherwise not a regular file location.
        paths = []
        for file_info in files:
            if file_info.get_uri_scheme() != "file":
                return []
            path = file_info.get_location().get_path()
            if not path:
                return []
            paths.append(path)

        if len(paths) == 1:
            label = "Send with Blip"
            tip = "Open this file or folder in Blip"
        else:
            label = f"Send {len(paths)} Items with Blip"
            tip = f"Open these {len(paths)} items in Blip"

        item = Nautilus.MenuItem(
            name=_MENU_ITEM_NAME,
            label=label,
            tip=tip,
            icon="net.blip.Blip",
        )
        item.connect("activate", self._on_activate, paths)

        return [item]

    def get_background_items(self, *args):
        return []

    def _on_activate(self, _menu_item, paths):
        command = _blip_command()
        if not command or not paths:
            return

        try:
            subprocess.Popen(
                [*command, *[f"--file={path}" for path in paths]],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
                close_fds=True,
            )
        except OSError:
            # Nothing useful to show from inside Nautilus; the item simply
            # fails to open Blip.
            pass

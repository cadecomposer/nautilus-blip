# Send with Blip for Nautilus

Adds **Send with Blip** to the right-click menu in GNOME Files (Nautilus).
Select one or more files or folders, choose it, and they open in
[Blip](https://blip.net), ready to send.

Works with both the native Blip app and the Flatpak (`net.blip.Blip`).

## Requirements

- GNOME Files (Nautilus) 43 or newer
- `nautilus-python` (Python extension support for Nautilus)
- Blip, installed natively (`blip` in your `PATH`) or as the Flatpak
  `net.blip.Blip`

Install `nautilus-python` with your distribution's package manager, for
example:

| Distribution | Package |
| --- | --- |
| Debian / Ubuntu | `python3-nautilus` |
| Fedora | `nautilus-python` |
| Arch Linux | `nautilus-python` |

## Install

```bash
git clone https://github.com/cadecomposer/nautilus-blip.git
cd nautilus-blip
./install.sh
```

The installer:

- checks for a native `blip` command and for the Blip Flatpak
- uses whichever one it finds; if both or neither are found, asks you to choose
- shows the command it will use and asks for confirmation
- installs the extension for the current user only, with no `sudo`

The extension is copied to:

```
~/.local/share/nautilus-python/extensions/nautilus-blip.py
```

Then restart Nautilus:

```bash
nautilus -q
```

Reopen Files, select one or more files or folders, and right-click. You should
see **Send with Blip**, or **Send N Items with Blip** for a multi-selection.

### Non-interactive install

```bash
./install.sh --flatpak --yes
./install.sh --native --yes
```

Run `./install.sh --help` for all options.

## How it works

Clicking **Send with Blip** runs one of these, depending on the version chosen
during installation:

```bash
blip --file=/path/to/item
```

```bash
flatpak run net.blip.Blip --file=/path/to/item
```

When several items are selected, one `--file=` argument is passed per item,
so they are sent together in a single Blip transfer.

## Manual install

Copy `nautilus-blip.py` into `~/.local/share/nautilus-python/extensions/` and
restart Nautilus. If the `__BLIP_COMMAND__` placeholder is still in the file,
the extension detects Blip automatically at runtime.

## Uninstall

```bash
rm ~/.local/share/nautilus-python/extensions/nautilus-blip.py
nautilus -q
```

## Troubleshooting

- **No menu item:** Make sure `nautilus-python` is installed, then restart
  Nautilus with `nautilus -q`. Running `nautilus` from a terminal can reveal
  Python errors when the context menu is opened.
- **Nothing happens on click:** Verify that
  `blip --file=/path/to/file` (or the Flatpak equivalent) works in a terminal.
- **Network locations and Trash:** The menu item only appears when every
  selected item is a local file or folder, because Blip needs local paths.

## License

This project is licensed under the GNU General Public License, version 3 or
later. See [LICENSE](LICENSE) for the full text.

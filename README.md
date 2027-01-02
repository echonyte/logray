English | [Русский](README.ru.md)

# logray

<img width="800" height="400" alt="logray_demo" src="https://github.com/user-attachments/assets/73456bfe-9006-4d47-b5c4-500bcabf8949" />

Console log viewer with a built-in editor, written in x86-64 Flat Assembler (FASM).
Files open read-only until you enter edit mode and save.
One 88 KB `.exe` on Windows (`KERNEL32.DLL` + `USER32.DLL`) and one 85 KB static ELF64 binary on Linux (no libc).
Requires Windows 10/11 (x64) or Linux (x86-64).
Tested on 1-10 GB logs (106M lines): 1 GB opens in ~380 ms from OS cache (cold speed is disk-bound), ~27 MB RAM.

## Usage

```text
logray app.log
logray -f -q ERROR app.log
journalctl -f | logray
logray -h | --version
```

## Keys

Command hotkeys use physical key positions (works with non-English layouts).

### View

| Key | Action |
|---|---|
| `j` / `k` / Arrows / Wheel | Move up / down (`Ctrl+Up/Down`: +/-10) |
| `h` / `l` / `Left` / `Right` | Scroll +/-8 cols / move cursor (`Ctrl`: word; `Shift`: select) |
| `g` / `G` / `Ctrl+Home` / `Ctrl+End` | Start / end of file |
| `/` or `Ctrl+F` | Search / filter: words, `-exclude`, `"phrase"`, `key=val`, `-key=val` |
| `Tab` | Switch `All` / `Filter` (`Tab` completes paths in prompts) |
| `n` / `N` / `F3` / `Shift+F3` | Next / prev match (`e`/`E`: error; `w`/`W`: warn) |
| `f` / `Shift+F` / `[Tail]` | Live tail (`Shift+F` keeps tail with filter) |
| `c` / `a` / `s` / `i` / `b` | Case / ANSI strip or raw / syntax / inspector / tail alert bell |
| `Ctrl+C` / `y` / `Ctrl+A` | Copy selection or line / copy line / select all |
| `x` / `o` / `Ctrl+O` / `Ctrl+G` | Export view / open file / go to line |
| `F4` / `Ctrl+E` / `Ctrl+N` | Edit current file / new empty file |
| `Esc` / `q` / `Ctrl+Q` | Clear selection or filter / close file, then quit / quit now |

Mouse: click scrollbar or top-bar `[ERR]`/`[WRN]`/`[INF]`/`[Tail]`; in inspector LMB includes field, RMB excludes. On start screen: `1`-`5` opens recent files.

### Edit

- `F4` / `Ctrl+E` (or click `[EDIT]`): back to view
- `Ctrl+S`: save (`Tab` complete, `Ctrl+L` LF/CRLF, `Ctrl+B` BOM, `Ctrl+A` strip ANSI, `Ctrl+U` clear)
- `Ctrl+Z` / `Ctrl+Y`: undo / redo
- `Ctrl+X` / `Ctrl+C` / `Ctrl+V`: cut / copy / paste (Linux: OSC 52 on copy; `Ctrl+Shift+V` to paste from terminal)
- `Ctrl+D` / `Ctrl+K` / `Ctrl+W`: duplicate line / delete line / delete word
- Same navigation, selection (incl. double-click), `Ctrl+F`/`F3`, `Ctrl+G`, `Ctrl+O`, `Ctrl+N`, `Ctrl+Q`

## Notes

- Recent files: `%APPDATA%\logray\recent.txt` (Windows), `$XDG_CONFIG_HOME/logray/recent.txt` or `~/.config/logray/recent.txt` (Linux).
- Piped `stdin` is stored in a temp file (up to 2 GB) and deleted on close.
- For English or ISO dates from `journalctl`: `LC_ALL=C journalctl -u ssh -f | logray` or `-o short-iso`.
- Per-line syntax highlighting for logs (journalctl, syslog, ISO, logfmt), JSON, YAML, TOML/INI, and XML (toggle with `s`).

## Install

Prebuilt binaries and `.deb` packages are in [Releases](https://github.com/echonyte/logray/releases).

Linux (static binary):

```bash
wget -qO /tmp/logray https://github.com/echonyte/logray/releases/latest/download/logray \
  && chmod +x /tmp/logray \
  && sudo mv /tmp/logray /usr/local/bin/logray
```

Debian / Ubuntu (`.deb`):

```bash
wget -qO /tmp/logray.deb https://github.com/echonyte/logray/releases/download/v1.1.0/logray_1.1.0_amd64.deb \
  && sudo dpkg -i /tmp/logray.deb \
  && rm -f /tmp/logray.deb
```

Windows (PowerShell):

```powershell
Invoke-WebRequest https://github.com/echonyte/logray/releases/latest/download/logray.exe -OutFile logray.exe
```

## Build

Requires `fasm` 1.73+.

```bash
fasm src/build_tui_win64.asm build/logray.exe
fasm src/build_tests_win64.asm build/logray_tests.exe

fasm src/build_tui_lin64.asm build/logray
fasm src/build_tests_lin64.asm build/logray_tests
```

On Linux: `make lin64`, `make tests`, `make deb` (or `python3 scripts/build_deb.py`).

## License

Free for personal and commercial use (unmodified official version only). Package managers distributing unmodified official releases and pull requests are allowed; no third-party redistribution, independent forks, modified builds, or rebranding. See [LICENSE.txt](LICENSE.txt).

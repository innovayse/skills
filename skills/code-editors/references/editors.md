# Editors: commands and places

`scripts/editors.py list` finds the command itself, so use its answer. This page is for a computer without Python and for the differences.

## Built on VS Code
VS Code, VS Code Insiders, VSCodium, Cursor, Windsurf (newer installs are named Devin Desktop), Antigravity, Kiro and Trae share one shape:

| What | Where |
|---|---|
| Facts of the editor | `product.json`: `applicationName` (command), `urlProtocol` (link scheme), `dataFolderName` (extensions folder in the home folder) |
| `product.json` on macOS | `/Applications/<Name>.app/Contents/Resources/app/` |
| on Windows | `%LOCALAPPDATA%\Programs\<Name>\resources\app\` or `C:\Program Files\<Name>\resources\app\`; newer builds have a folder named after the version before `resources` |
| on Linux | `/usr/share/<name>/resources/app/`, `/opt/<name>/resources/app/` |
| Command on macOS | `bin/<command>` beside `product.json`; often not in `PATH` |
| Command on Windows | `<Name>\bin\<command>.cmd` |
| Installed extensions | `~/<dataFolderName>/extensions/extensions.json` |

Commands of VS Code (the others keep most of them; check with `<command> --help`):

| Task | Command |
|---|---|
| Open a folder; in a new window | `code DIR`; `code --new-window DIR` |
| Add a folder to the window | `code --add DIR` |
| Open at a line | `code --goto FILE:LINE:COLUMN` |
| Compare two files | `code --diff OLD NEW` |
| Merge | `code --merge MINE THEIRS BASE RESULT` |
| Extensions | `code --list-extensions --show-versions`, `--install-extension ID` (`--force` updates), `--uninstall-extension ID` |
| Extension from a file | `code --install-extension file.vsix` |
| A link for an extension | `code --open-url "vscode://publisher.name/path"` |

Not certain, so check first:
- `agy` is Antigravity's terminal agent. The editor's command is `antigravity` or `antigravity-ide`, depending on the version.
- `cursor DIR` and `kiro DIR` may start the terminal agent in some versions. If no window opens, use the command inside the app folder.
- VS Code uses the Visual Studio Marketplace; the others mostly use Open VSX. Sonik Code (`innovayse.sonik`) is in both, sometimes in different versions.

## Others

| Editor | Open at a line | Compare | Extensions |
|---|---|---|---|
| Zed | `zed FILE:LINE:COLUMN` (`zeditor` in some Linux packages) | `zed --diff OLD NEW` | in the app only |
| Sublime Text | `subl FILE:LINE:COLUMN` | none | in the app only |
| JetBrains (`idea`, `webstorm`, `pycharm` …) | `idea --line N --column N FILE` | `idea diff A B` | `idea installPlugins ID`, while the IDE is closed |
| Xcode | `xed -l N FILE` | `opendiff A B` | none |

- JetBrains without the command in `PATH`: Toolbox puts scripts in `~/Library/Application Support/JetBrains/Toolbox/scripts` (macOS), `%LOCALAPPDATA%\JetBrains\Toolbox\scripts` or `~/.local/share/JetBrains/Toolbox/scripts`. On macOS also `open -na "IntelliJ IDEA.app" --args DIR`.
- JetBrains can format and inspect without a window: `format.sh -r DIR`, `inspect.sh PROJECT PROFILE OUT` (`format.bat`, `inspect.bat` on Windows), while no other instance of the IDE runs.
- Xcode: build and test with `xcodebuild -list`, `xcodebuild -scheme NAME build`. It needs no window.
- Sonik Code runs only in editors built on VS Code. In the others do the work in the files yourself.

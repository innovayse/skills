# Settings, key bindings, tasks and servers

## Files of editors built on VS Code

| What | For the person | For one project |
|---|---|---|
| Settings | `<user folder>/settings.json` | `.vscode/settings.json` |
| Key bindings | `<user folder>/keybindings.json` | none |
| Tasks | `<user folder>/tasks.json` | `.vscode/tasks.json` |
| Run and debug | in `settings.json` under `launch` | `.vscode/launch.json` |
| Recommended extensions | none | `.vscode/extensions.json` |
| Snippets | `<user folder>/snippets/*.json` | `.vscode/*.code-snippets` |

`<user folder>` is `~/Library/Application Support/<Folder>/User` on macOS, `%APPDATA%\<Folder>\User` on Windows and `~/.config/<Folder>/User` on Linux. `<Folder>` is `Code`, `Code - Insiders`, `VSCodium`, `Cursor`, `Windsurf`, `Antigravity`, `Kiro` or `Trae`; look which one exists. A person who uses profiles has more of them in `User/profiles/<id>/`; the default one is `User/` itself.

- The files allow comments and trailing commas. A strict JSON parser refuses them, and writing the file back through one deletes the comments: change the text itself.
- A project setting wins over the person's. If a change shows no effect, look in `.vscode/settings.json`.
- Ask before you change the person's own settings when they spoke about one project only.

## Examples

Format when saving, for one language:

```json
"[typescript]": { "editor.defaultFormatter": "esbenp.prettier-vscode", "editor.formatOnSave": true }
```

A key binding:

```json
{ "key": "cmd+alt+t", "command": "workbench.action.tasks.test", "when": "editorTextFocus" }
```

A build task, `.vscode/tasks.json`:

```json
{ "version": "2.0.0", "tasks": [{ "label": "build", "type": "shell", "command": "npm run build", "group": { "kind": "build", "isDefault": true }, "problemMatcher": "$tsc" }] }
```

Debugging a Node program, `.vscode/launch.json`:

```json
{ "version": "0.2.0", "configurations": [{ "type": "node", "request": "launch", "name": "Start", "program": "${workspaceFolder}/src/index.js" }] }
```

## MCP servers
- VS Code: `.vscode/mcp.json` in a project, or `code --add-mcp '{"name":"files","command":"npx","args":["-y","<package>"]}'` for the person.
- Sonik Code: `~/.sonik/mcp.json` for the person, `.sonik/mcp.json` in a project.
- Name the package to the person and get a yes before you add a server: it runs as a program on their computer.
- Put no key or token in a project's file, where it would be committed.

## Other editors
- Zed: `~/.config/zed/settings.json` and `keymap.json`; on Windows `%APPDATA%\Zed`.
- Sublime Text: `Packages/User/Preferences.sublime-settings` in `~/Library/Application Support/Sublime Text`, `%APPDATA%\Sublime Text` or `~/.config/sublime-text`.
- JetBrains: run configurations and code style of a project are XML files in `.idea/`; commit only what the project already commits. The person's own settings are in `JetBrains/<Product><version>` under the same roots; change them only while the IDE is closed.
- For every editor, `.editorconfig` in the project sets indentation, line ends and encoding; most read it, some through an extension.

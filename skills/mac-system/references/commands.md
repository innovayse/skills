# Commands by area (macOS)

Read forms first; change forms only after the person agreed.

## System
- Version, chip, memory: `sw_vers; uname -m; sysctl -n machdep.cpu.brand_string; sysctl -n hw.memsize`
- Uptime and load: `uptime`; memory pressure: `memory_pressure | tail -1`; `vm_stat`
- Hardware summary: `system_profiler SPHardwareDataType`

## Processes
- Top by CPU / memory: `ps -Ao pid,pcpu,pmem,comm -r | head -15` (`-m` for memory); `top -l 1 -o cpu -n 15`
- Find: `pgrep -lf <name>`; path and args: `ps -p <pid> -o command=`
- Who holds a port: `lsof -nP -iTCP:<port> -sTCP:LISTEN`
- Quit an app politely (ask): `osascript -e 'quit app "<Name>"'`; stop a process (ask): `kill <pid>`
- Open an app: `open -a "<Name>"`; in background: `open -g -a "<Name>"`

## Services (launchd)
- List own: `launchctl list | grep -v com.apple`; one: `launchctl print gui/$(id -u)/<label>`
- Files: `~/Library/LaunchAgents`, `/Library/LaunchAgents`, `/Library/LaunchDaemons`
- Change (ask): `launchctl bootstrap gui/$(id -u) <plist>`, `launchctl bootout gui/$(id -u)/<label>`, `launchctl kickstart -k gui/$(id -u)/<label>`
- Homebrew services: `brew services list`, `brew services restart <name>`

## Installed apps
- Apps: `ls /Applications ~/Applications`; version: `mdls -name kMDItemVersion "/Applications/<Name>.app"`
- Bundle id: `osascript -e 'id of app "<Name>"'`
- Homebrew: `brew list --versions`, `brew list --cask`, `brew outdated`; install (ask): `brew install <name>` / `brew install --cask <name>`
- App Store: `mdfind "kMDItemAppStoreHasReceipt == 1"`

## Disks and files
- Free space: `df -h /`; volumes: `diskutil list`; one: `diskutil info /`
- Biggest folders: `du -sh <path>/* 2>/dev/null | sort -rh | head -20`
- Find files: `mdfind -onlyin <folder> 'kMDItemFSName == "*.pdf"'` or `find <path> -name '*.pdf' -mtime -7`
- Copy / move: `cp -p`, `mv -n` (no overwrite). To Trash: see SKILL.md Rules.
- Extended attributes and quarantine (read only): `xattr -l <file>`

## Network
- Addresses: `ifconfig | grep 'inet '`; services: `networksetup -listallnetworkservices`
- Wi-Fi name: `networksetup -getairportnetwork en0` (newer: `ipconfig getsummary en0 | grep ' SSID'`)
- DNS: `scutil --dns | grep nameserver | sort -u`; test: `nc -vz <host> 443`, `dscacheutil -q host -a name <host>`
- Flush DNS (sudo, the person runs): `sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder`

## Settings
- Read: `defaults read <domain> <key>`; find a domain: `defaults domains | tr ',' '\n' | grep -i <name>`
- Change (ask, read the old value first): `defaults write <domain> <key> -<type> <value>`, then `killall <App>` if needed (`Dock`, `Finder`, `SystemUIServer`)
- Open a settings pane for the person: `open "x-apple.systempreferences:com.apple.preference.security"`
- Default app for a type (read): `defaults read com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers`
- Login items: `osascript -e 'tell application "System Events" to get the name of every login item'`
- Power: `pmset -g`; prevent sleep for a job: `caffeinate -i <command>`

## Scheduled jobs
- A launchd agent with `StartCalendarInterval` in `~/Library/LaunchAgents/<label>.plist` (preferred over cron); check with `plutil -lint <plist>`.
- cron (read): `crontab -l`

## Logs
- Recent errors: `log show --last 1h --predicate 'messageType == error' --style compact | tail -50`
- One process: `log show --last 30m --predicate 'process == "<name>"' --style compact`
- Crash reports: `ls -t ~/Library/Logs/DiagnosticReports | head`

## Updates
- `softwareupdate -l` (read); installing is the person's choice: `softwareupdate -ia` needs their yes and often a restart.

# Commands by area (Linux)

Read forms first; change forms only after the person agreed. Prefix changes with `sudo` only as SKILL.md says.

## System
- Distribution, kernel: `cat /etc/os-release; uname -r`; hardware: `lscpu | head -15; free -h; lsblk`
- Uptime and load: `uptime`; boot time per unit: `systemd-analyze blame | head`

## Processes
- Top by CPU / memory: `ps -eo pid,pcpu,pmem,comm --sort=-pcpu | head -15` (`--sort=-pmem`)
- Find: `pgrep -a <name>`; details: `ps -p <pid> -o pid,user,etime,args`
- Who holds a port: `ss -ltnp | grep :<port>`
- Stop (ask): `kill <pid>`; `kill -9` only if it does not exit and the person agreed.

## Services (systemd)
- State: `systemctl status <unit> --no-pager`; failed: `systemctl --failed`; list: `systemctl list-units --type=service --state=running`
- Change (ask): `systemctl restart|start|stop <unit>`, `systemctl enable --now|disable <unit>`; after editing a unit: `systemctl daemon-reload`
- Override without editing the vendor file: `systemctl edit <unit>`

## Packages
- Installed: `dpkg -l | grep <name>` / `rpm -qa | grep <name>` / `pacman -Q <name>`
- Search: `apt search <name>` / `dnf search <name>` / `pacman -Ss <name>`
- Install (ask, show the plan first): `apt install <name>` / `dnf install <name>` / `pacman -S <name>`
- Updates available: `apt list --upgradable` / `dnf check-update`
- Flatpak and snap: `flatpak list`, `snap list`

## Disks and files
- Free space: `df -h -x tmpfs -x devtmpfs`; biggest folders: `du -xh --max-depth=1 <path> 2>/dev/null | sort -rh | head -20`
- Find: `find <path> -name '*.log' -mtime -1 -size +100M`
- Copy / move: `cp -a`, `mv -n`. To trash on a desktop: `gio trash <path>`
- Clean logs safely (ask): `journalctl --vacuum-size=500M`; package cache: `apt clean`

## Network
- Addresses and routes: `ip -br a; ip r`; DNS: `resolvectl status` or `cat /etc/resolv.conf`
- Test: `nc -vz <host> 443`, `getent hosts <host>`, `curl -sI https://<host>`
- NetworkManager: `nmcli device status`, `nmcli connection show`
- Firewall (read): `ufw status verbose` / `firewall-cmd --list-all` / `nft list ruleset`

## Settings
- GNOME and similar: `gsettings get <schema> <key>`; change (ask): `gsettings set <schema> <key> <value>`
- Default app: `xdg-mime query default application/pdf`; change (ask): `xdg-mime default <app>.desktop application/pdf`
- Time and locale: `timedatectl`, `localectl`; hostname: `hostnamectl`

## Timers and cron
- Timers: `systemctl list-timers --all`; cron: `crontab -l`, `ls /etc/cron.d`
- New job (ask): a `.service` plus `.timer` pair (`OnCalendar=*-*-* 09:00`), then `systemctl enable --now <name>.timer`; check with `systemd-analyze calendar '<expr>'`

## Logs
- One unit: `journalctl -u <unit> -n 100 --no-pager`; since: `--since '1 hour ago'`
- All errors: `journalctl -p err -b --no-pager | tail -50`; kernel: `dmesg -T | tail -30`

## Users
- `id`, `who`, `last -n 10`; groups: `getent group <name>`
- Changes to users, groups and `sudoers` (ask): `usermod -aG <group> <user>`; edit sudoers only with `visudo -c` check.

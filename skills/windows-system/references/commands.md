# Commands by area

Read forms first; change forms only after the person agreed. All are PowerShell; in `cmd` wrap them in `powershell -NoProfile -Command "..."`.

## System
- Version and hardware: `Get-ComputerInfo -Property OsName,OsVersion,OsArchitecture,CsManufacturer,CsModel,CsTotalPhysicalMemory`
- Uptime: `(Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime`
- CPU and memory now: `Get-CimInstance Win32_Processor | Select LoadPercentage`; `Get-CimInstance Win32_OperatingSystem | Select FreePhysicalMemory,TotalVisibleMemorySize`

## Processes
- Top by CPU / memory: `Get-Process | Sort-Object CPU -Descending | Select -First 15 Id,ProcessName,CPU,@{n='MB';e={[int]($_.WorkingSet64/1MB)}}`
- Path and command line: `Get-CimInstance Win32_Process -Filter "ProcessId=<id>" | Select ExecutablePath,CommandLine`
- Start: `Start-Process "<full path>.exe" [-ArgumentList ...]`
- Stop (ask first): `Stop-Process -Id <id>`; add `-Force` only if it does not exit and the person agreed.
- Who holds a port: `Get-NetTCPConnection -LocalPort <port> | Select LocalPort,State,OwningProcess`

## Services
- List: `Get-Service | Where Status -eq Running | Sort DisplayName`
- One: `Get-Service -Name <name> | Select Name,DisplayName,Status,StartType`
- Change (admin, ask first): `Start-Service <name>`, `Stop-Service <name>`, `Restart-Service <name>`, `Set-Service <name> -StartupType Manual|Automatic|Disabled`

## Installed programs
- List without `Win32_Product`:
  `Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*, HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* | Where DisplayName | Select DisplayName,DisplayVersion,Publisher,InstallLocation | Sort DisplayName`
- Store apps: `Get-AppxPackage | Select Name,Version`
- winget: `winget list`, `winget search <name>`, `winget install --id <exact id> -e` (ask), `winget upgrade --id <id> -e` (ask)
- Find an exe: look at `InstallLocation` above, Start menu shortcuts in `$env:ProgramData\Microsoft\Windows\Start Menu\Programs` and `$env:APPDATA\Microsoft\Windows\Start Menu\Programs` (`(New-Object -ComObject WScript.Shell).CreateShortcut('<lnk>').TargetPath`).

## Disks and files
- Free space: `Get-PSDrive -PSProvider FileSystem | Select Name,@{n='FreeGB';e={[math]::Round($_.Free/1GB,1)}},@{n='UsedGB';e={[math]::Round($_.Used/1GB,1)}}`
- Biggest folders one level down: `Get-ChildItem <path> -Directory | ForEach-Object { [pscustomobject]@{Path=$_.FullName; GB=[math]::Round((Get-ChildItem $_.FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum/1GB,2)} } | Sort GB -Descending`
- Find files: `Get-ChildItem <path> -Recurse -File -Filter *.xlsx -ErrorAction SilentlyContinue | Sort LastWriteTime -Descending | Select -First 20 FullName,LastWriteTime,Length`
- Known folders: `[Environment]::GetFolderPath('Desktop')` (also `MyDocuments`); Downloads is `"$env:USERPROFILE\Downloads"`. OneDrive may move Desktop and Documents.
- Copy / move: `Copy-Item`, `Move-Item` with `-WhatIf` first. To Recycle Bin: `Add-Type -AssemblyName Microsoft.VisualBasic; [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile('<file>','OnlyErrorDialogs','SendToRecycleBin')`
- Text files in UTF-8: `Get-Content -Encoding UTF8`, `Set-Content -Encoding UTF8`.

## Network
- Addresses: `Get-NetIPConfiguration | Select InterfaceAlias,IPv4Address,IPv4DefaultGateway,DNSServer`
- Reachability: `Test-NetConnection <host> -Port 443`; DNS: `Resolve-DnsName <host>`
- Wi-Fi name (not the key): `netsh wlan show interfaces`
- Shared drives: `Get-SmbMapping`; `Get-PSDrive -PSProvider FileSystem`

## Settings and registry
- Read: `Get-ItemProperty -Path 'HKCU:\...' -Name <value>`
- Change (ask, export first): `reg export "HKCU\..." "%TEMP%\before.reg"`, then `Set-ItemProperty -Path 'HKCU:\...' -Name <value> -Value <data>`
- Open a settings page for the person: `Start-Process ms-settings:display` (also `ms-settings:defaultapps`, `ms-settings:printers`, `ms-settings:network`, `ms-settings:windowsupdate`)
- Default program for a type: `cmd /c assoc .pdf` and `cmd /c ftype <type>` (read); changes go through Settings, which the person does.
- Startup programs: `Get-CimInstance Win32_StartupCommand | Select Name,Command,Location`

## Scheduled tasks
- List own: `Get-ScheduledTask | Where TaskPath -notlike '\Microsoft\*' | Select TaskName,State`
- Create (ask): `$a=New-ScheduledTaskAction -Execute '<exe>' -Argument '<args>'; $t=New-ScheduledTaskTrigger -Daily -At 09:00; Register-ScheduledTask -TaskName '<name>' -Action $a -Trigger $t`
- Run / remove (ask): `Start-ScheduledTask -TaskName <name>`; `Unregister-ScheduledTask -TaskName <name> -Confirm:$false`

## Event logs
- Recent errors: `Get-WinEvent -FilterHashtable @{LogName='System','Application'; Level=1,2; StartTime=(Get-Date).AddHours(-24)} -MaxEvents 50 | Select TimeCreated,ProviderName,Id,Message`
- One program's crashes: filter `ProviderName='Application Error'` and look for its exe in `Message`.

## Updates and printers
- Last updates: `Get-HotFix | Sort InstalledOn -Descending | Select -First 10`
- Printers: `Get-Printer | Select Name,DriverName,PrinterStatus`; queue: `Get-PrintJob -PrinterName <name>`

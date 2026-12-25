#!/usr/bin/env pwsh

<#
.SYNOPSIS
Reads and operates Windows desktop programs in the background with UI Automation.

.DESCRIPTION
Never moves the mouse, never sends keys, never brings a window to the front.
An element that cannot be operated that way is refused with exit code 4.
Prints one JSON object in UTF-8. Works in Windows PowerShell 5.1 and PowerShell 7.

Usage: powershell -NoProfile -ExecutionPolicy Bypass -File win-ui.ps1 <command> [options]

Read:
  windows    [-Find text]                      top-level windows and their dialogs
  tree       -Window handle | -Ref ref         elements, with a ref for each
             [-Find text] [-Role name] [-Depth 25] [-Max 200] [-All]
  focused    [-Window handle]                  the element that has the keyboard, its
                                               window and, in a table, the active cell
  get-value  -Ref ref                          text, number or state of an element
  wait       [-Window handle] -Find text       until an element (or, without -Window,
             [-Role name] [-Timeout 10] [-Gone]  a window) appears or is gone

Act:
  invoke     -Ref ref                          press a button, open an item
  set-value  -Ref ref -Value text | -ValueFile file.txt
  toggle     -Ref ref [-State on|off]          check box or switch
  select     -Ref ref                          list item, tab, radio button
  expand     -Ref ref [-Collapse]              tree node, combo box, menu
  scroll     -Ref ref [-Direction up|down|left|right] [-Percent 0-100]
             without options: scrolls the element into view
  close      -Ref ref                          window ref from "windows" or "tree"

-Find matches part of a name (any case) or a whole automationId.
-FindFile file.txt reads the -Find text from a UTF-8 file: use it for non-Latin
  text, which a cmd or PowerShell command line can garble.
-Out file writes the full result to a UTF-8 file and prints only a short
  summary: use it for large trees and for non-Latin names.
-Flat (tree) gives one line per element instead of JSON:
  ref|role|name|automationId|value|actions
-ValueFile is a UTF-8 file; one line break at its end is ignored.
-All also lists nameless layout elements.
focused looks at the whole computer; with -Window it adds inWindow. cell.known is false
  when the focus is in a table and the program does not tell the cell. Then do not type.

Exit codes: 0 done, 1 error, 2 wrong usage, 3 not found or changed (read again),
4 no way to do it in the background (the person does it), 5 refused (password
field or no access), 6 wait timed out.

.EXAMPLE
win-ui.ps1 windows

.EXAMPLE
win-ui.ps1 tree -Window 131844 -Find Save

.EXAMPLE
win-ui.ps1 invoke -Ref 131844/0.3.1/9f3a1c2e55
#>
param(
    [Parameter(Position = 0)][string]$Command = '',
    [string]$Window = '',
    [string]$Ref = '',
    [string]$Find = '',
    [string]$FindFile = '',
    [string]$Out = '',
    [switch]$Flat,
    [string]$Role = '',
    [int]$Depth = 25,
    [int]$Max = 200,
    [switch]$All,
    [string]$Value,
    [string]$ValueFile = '',
    [string]$State = '',
    [switch]$Collapse,
    [string]$Direction = '',
    [int]$Percent = -1,
    [int]$Timeout = 10,
    [switch]$Gone,
    [Alias('h')][switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# This file is ASCII only: Windows PowerShell 5.1 reads a file without a BOM as ANSI.

$VisitCap = 5000      # elements looked at in one run
$ShortText = 200      # characters of a name or value in a list
$LongText = 20000     # characters returned by get-value

# ---------------------------------------------------------------- output

function Write-Utf8([string]$Text) {
    if ([Console]::IsOutputRedirected) {
        # Raw bytes: independent of the console code page, which is not changed.
        $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($Text + "`n")
        $stdout = [Console]::OpenStandardOutput()
        $stdout.Write($bytes, 0, $bytes.Length)
        $stdout.Flush()
    } else {
        $Host.UI.WriteLine($Text)
    }
}

function Write-Result($Data) {
    $text = ConvertTo-Json -InputObject $Data -Depth 8 -Compress
    if ($Flat -and $Data.Contains('elements')) {
        $lines = New-Object System.Collections.ArrayList
        $null = $lines.Add("count=$($Data.count) truncated=$($Data.truncated)")
        foreach ($e in $Data.elements) {
            $val = ''; if ($e.Contains('value')) { $val = [string]$e.value }
            $id = ''; if ($e.Contains('automationId')) { $id = [string]$e.automationId }
            $cells = @($e.ref, $e.role, $e.name, $id, $val, (@($e.actions) -join ',')) | ForEach-Object { ([string]$_) -replace '[\r\n|]', ' ' }
            $null = $lines.Add($cells -join '|')
        }
        $text = $lines -join "`n"
    }
    if ($Out -and $Data.Contains('ok') -and $Data.ok) {
        $path = [System.IO.Path]::GetFullPath($Out)
        [System.IO.File]::WriteAllText($path, $text + "`n", (New-Object System.Text.UTF8Encoding($false)))
        $short = [ordered]@{ ok = $true; out = $path }
        if ($Data.Contains('count')) { $short.count = $Data.count }
        if ($Data.Contains('truncated')) { $short.truncated = $Data.truncated }
        $text = ConvertTo-Json -InputObject $short -Compress
    }
    Write-Utf8 $text
}

function Stop-With([int]$Code, [string]$Kind, [string]$Message) {
    Write-Result ([ordered]@{ ok = $false; error = $Kind; message = $Message })
    exit $Code
}

function Get-Short([string]$Text, [int]$Limit) {
    if ($Text.Length -le $Limit) { return $Text }
    return $Text.Substring(0, $Limit) + '...'
}

# ---------------------------------------------------------------- start-up

function Initialize-Automation {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        Stop-With 1 'not_windows' 'This script works on Windows only.'
    }
    # Known 5.1 defect: arrays can turn into {"value":[],"Count":0} in JSON.
    Remove-TypeData -TypeName System.Array -ErrorAction SilentlyContinue
    try {
        Add-Type -AssemblyName UIAutomationClient
        Add-Type -AssemblyName UIAutomationTypes
        Add-Type -Namespace SonikUi -Name Native -MemberDefinition @'
[DllImport("user32.dll")]
public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll", SetLastError = true)]
public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);
[DllImport("user32.dll")]
public static extern bool IsWindow(IntPtr hWnd);
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern IntPtr GetProp(IntPtr hWnd, string name);
'@
    } catch {
        Stop-With 1 'automation_unavailable' ('UI Automation cannot be loaded here (a company policy may forbid it): ' + $_.Exception.Message)
    }

    # Support for classic controls is loaded by the library on first use, by looking at the
    # calling assembly. PowerShell calls from dynamic code, where that lookup can fail. It is
    # tried once only, so provoke it here and register the support by name when it failed.
    try {
        $none = [System.Windows.Automation.ClientSideProviderDescription[]]@()
        [System.Windows.Automation.ClientSettings]::RegisterClientSideProviders($none)
    } catch {
        try {
            $own = [System.Windows.Automation.AutomationElement].Assembly.GetName().FullName
            $name = New-Object System.Reflection.AssemblyName(($own -replace '^[^,]+', 'UIAutomationClientsideProviders'))
            [System.Windows.Automation.ClientSettings]::RegisterClientSideProviderAssembly($name)
        } catch {
            $script:Warning = 'Classic controls may be missing from the list: ' + $_.Exception.GetBaseException().Message
        }
    }

    # Everything an element list needs is fetched in one call per parent.
    $AE = [System.Windows.Automation.AutomationElement]
    $script:PatternProps = [ordered]@{
        Invoke         = $AE::IsInvokePatternAvailableProperty
        Value          = $AE::IsValuePatternAvailableProperty
        RangeValue     = $AE::IsRangeValuePatternAvailableProperty
        Toggle         = $AE::IsTogglePatternAvailableProperty
        SelectionItem  = $AE::IsSelectionItemPatternAvailableProperty
        ExpandCollapse = $AE::IsExpandCollapsePatternAvailableProperty
        Scroll         = $AE::IsScrollPatternAvailableProperty
        ScrollItem     = $AE::IsScrollItemPatternAvailableProperty
        Text           = $AE::IsTextPatternAvailableProperty
        Window         = $AE::IsWindowPatternAvailableProperty
    }
    $request = New-Object System.Windows.Automation.CacheRequest
    foreach ($property in @($AE::NameProperty, $AE::AutomationIdProperty, $AE::ControlTypeProperty,
            $AE::ClassNameProperty, $AE::FrameworkIdProperty, $AE::NativeWindowHandleProperty,
            $AE::ProcessIdProperty, $AE::IsEnabledProperty, $AE::IsPasswordProperty,
            $AE::IsOffscreenProperty) + @($script:PatternProps.Values)) {
        $request.Add($property)
    }
    $request.Push()   # stays active until the script ends
    $script:Request = $request
}

# ---------------------------------------------------------------- elements

function Get-Hash([string]$Text) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text)) } finally { $sha.Dispose() }
    return ([BitConverter]::ToString($bytes, 0, 5) -replace '-', '').ToLowerInvariant()
}

# The kind of classic control behind a window class, also for WindowsForms10.BUTTON.app.0.1a2b.
function Get-Family([string]$Class) {
    switch -Regex ($Class) {
        '^(WindowsForms\d+\.)?Button(\.|$)'          { return 'button' }
        '^(WindowsForms\d+\.)?Edit(\.|$)'            { return 'edit' }
        '^(WindowsForms\d+\.)?RichEdit\w*(\.|$)'     { return 'edit' }
        '^(WindowsForms\d+\.)?ComboBox(\.|$)'        { return 'combo' }
        '^(WindowsForms\d+\.)?ListBox(\.|$)'         { return 'list' }
        '^(WindowsForms\d+\.)?SysListView32(\.|$)'   { return 'list' }
        '^(WindowsForms\d+\.)?SysTreeView32(\.|$)'   { return 'tree' }
        '^(WindowsForms\d+\.)?SysTabControl32(\.|$)' { return 'tab' }
    }
    return ''
}

# The commands that work on an element without disturbing the person.
#
# Programs with their own automation support (WPF, WinUI, browsers, Qt ...) run a pattern inside
# themselves. For classic Win32 and Windows Forms controls the pattern runs in THIS process, and the
# library then often takes the foreground, clicks with the real mouse or sends keys. So classic
# controls are only operated in the ways that use plain window messages.
function Get-Actions($Item) {
    $has = $Item.patterns
    $actions = @()
    if (-not $Item.secret) { $actions += 'get-value' }
    if ($Item.enabled) {
        if (-not $Item.classic) {
            if ($has -contains 'Invoke') { $actions += 'invoke' }
            if (-not $Item.secret -and ($has -contains 'Value' -or $has -contains 'RangeValue')) { $actions += 'set-value' }
            if ($has -contains 'Toggle') { $actions += 'toggle' }
            if ($has -contains 'SelectionItem') { $actions += 'select' }
            if ($has -contains 'ExpandCollapse') { $actions += 'expand' }
            if ($has -contains 'Scroll' -or $has -contains 'ScrollItem') { $actions += 'scroll' }
        } else {
            $own = $Item.handle -ne 0
            switch ($Item.family) {
                'button' {
                    if ($own -and @('Button', 'SplitButton') -contains $Item.role) { $actions += 'invoke' }
                    if ($own -and $Item.role -eq 'CheckBox') { $actions += 'toggle' }
                    if ($own -and $Item.role -eq 'RadioButton') { $actions += 'select' }
                }
                'edit' {
                    if ($own -and -not $Item.secret -and $has -contains 'Value') { $actions += 'set-value' }
                    if ($has -contains 'Scroll') { $actions += 'scroll' }
                }
                'combo' {
                    if ($own -and $Item.role -eq 'ComboBox' -and $has -contains 'Value') { $actions += 'set-value' }
                }
                'list' {
                    if ($has -contains 'SelectionItem') { $actions += 'select' }
                    if ($has -contains 'Scroll' -or $has -contains 'ScrollItem') { $actions += 'scroll' }
                }
                'tab' {
                    if ($has -contains 'SelectionItem') { $actions += 'select' }
                }
                'tree' {
                    # With this property set, selecting goes through a call that takes the focus.
                    $mapped = [SonikUi.Native]::GetProp([IntPtr]$Item.hostHandle, 'MSAAStateImageMapAddr') -ne [IntPtr]::Zero
                    if ($has -contains 'SelectionItem' -and -not $mapped) { $actions += 'select' }
                    if ($has -contains 'ExpandCollapse') { $actions += 'expand' }
                    if ($has -contains 'Scroll') { $actions += 'scroll' }
                }
            }
        }
    }
    return $actions
}

function New-Node($Element, $Parent, [string]$Path, [long]$Root) {
    $c = $Element.Cached
    $handle = [long]$c.NativeWindowHandle
    $class = [string]$c.ClassName
    $framework = [string]$c.FrameworkId
    $patterns = @(foreach ($key in $script:PatternProps.Keys) {
            if ($Element.GetCachedPropertyValue($script:PatternProps[$key]) -eq $true) { $key }
        })
    $hostHandle = $handle
    $family = Get-Family $class
    if ($handle -eq 0) {
        $family = ''
        $hostHandle = 0
        if ($null -ne $Parent) { $family = $Parent.family; $hostHandle = $Parent.hostHandle }
    }
    $role = 'Custom'
    if ($null -ne $c.ControlType) { $role = $c.ControlType.ProgrammaticName -replace '^ControlType\.', '' }
    $item = [pscustomobject]@{
        el         = $Element
        root       = $Root
        path       = $Path
        level      = 0
        role       = $role
        name       = [string]$c.Name
        id         = [string]$c.AutomationId
        class      = $class
        pid        = [int]$c.ProcessId
        handle     = $handle
        hostHandle = $hostHandle
        family     = $family
        classic    = (@('', 'Win32', 'WinForm') -contains $framework)
        enabled    = [bool]$c.IsEnabled
        offscreen  = [bool]$c.IsOffscreen
        # Parts of a password field count as the field.
        secret     = ([bool]$c.IsPassword -or ($null -ne $Parent -and $Parent.secret))
        patterns   = $patterns
        actions    = @()
    }
    if ($null -ne $Parent) { $item.level = $Parent.level + 1 }
    $item.actions = @(Get-Actions $item)
    return $item
}

# window handle / child positions from the window down / hash of what the element is.
# The hash decides: a ref whose element was replaced or renamed is never acted on.
function Get-Ref($Item) {
    if ($Item.path -eq '-') {
        $parts = @($Item.class, $Item.pid)   # window titles change all the time
    } else {
        $parts = @($Item.role, $Item.id, $Item.name, $Item.class, $Item.pid, (@($Item.el.GetRuntimeId()) -join '.'))
    }
    return '{0}/{1}/{2}' -f $Item.root, $Item.path, (Get-Hash ($parts -join '|'))
}

function Get-RootItem([long]$Handle) {
    if (-not [SonikUi.Native]::IsWindow([IntPtr]$Handle)) {
        Stop-With 3 'window_not_found' "There is no window $Handle any more. Run windows again."
    }
    $element = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$Handle)
    return New-Node $element $null '-' $Handle
}

function Get-Children($Item) {
    $found = $Item.el.FindAll([System.Windows.Automation.TreeScope]::Children,
        [System.Windows.Automation.Automation]::ControlViewCondition)
    $index = 0
    foreach ($child in $found) {
        $path = "$index"
        if ($Item.path -ne '-') { $path = $Item.path + '.' + $index }
        New-Node $child $Item $path $Item.root
        $index++
    }
}

# Every element below and including $Start, in reading order.
function Get-Nodes($Start, [int]$MaxDepth) {
    $script:Capped = $false
    $visited = 0
    $stack = New-Object System.Collections.Stack
    $stack.Push($Start)
    while ($stack.Count -gt 0) {
        $item = $stack.Pop()
        $visited++
        if ($visited -gt $VisitCap) { $script:Capped = $true; return }
        $item
        if ($item.secret) { continue }
        if ($item.level - $Start.level -ge $MaxDepth) { continue }
        try { $children = @(Get-Children $item) } catch { $script:Capped = $true; continue }   # gone or busy: not everything was seen
        for ($i = $children.Count - 1; $i -ge 0; $i--) { $stack.Push($children[$i]) }
    }
}

function Resolve-Ref([string]$Text) {
    if ($Text -notmatch '^(\d+)/(-|\d+(?:\.\d+)*)/([0-9a-f]{10})$') {
        Stop-With 2 'bad_ref' 'Give -Ref exactly as windows, tree or wait printed it.'
    }
    $path = $Matches[2]
    $root = Get-RootItem ([long]$Matches[1])
    $item = $root
    if ($path -ne '-') {
        foreach ($step in $path.Split('.')) {
            $children = @(Get-Children $item)
            if ([int]$step -ge $children.Count) { $item = $null; break }
            $item = $children[[int]$step]
        }
    }
    if ($null -ne $item -and (Get-Ref $item) -eq $Text) { return $item }

    # Moved inside the window: look for the same element elsewhere.
    $hash = $Text.Split('/')[2]
    $same = @(Get-Nodes $root 100 | Where-Object { (Get-Ref $_).Split('/')[2] -eq $hash } | Select-Object -First 2)
    if ($path -ne '-' -and $same.Count -eq 1) { return $same[0] }
    Stop-With 3 'element_changed' 'This element is gone or is not what it was. Nothing was done. Run tree again.'
}

function Get-Pattern($Item, [string]$Name) {
    $type = "System.Windows.Automation.${Name}Pattern" -as [type]
    return $Item.el.GetCurrentPattern($type::Pattern)
}

function Test-Match($Item) {
    if ($Role -and $Item.role -ne $Role) { return $false }
    if (-not $Find) { return $true }
    return ($Item.name.IndexOf($Find, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or $Item.id -eq $Find)
}

# False for pure layout: no name, no id and nothing to do with it.
function Test-Useful($Item) {
    if ($Item.name -or $Item.id -or $Item.secret) { return $true }
    return (@($Item.actions | Where-Object { @('get-value', 'scroll') -notcontains $_ }).Count -gt 0)
}

# Gives nothing for a password field.
function Read-Value($Item, [int]$Limit) {
    if ($Item.secret) { return $null }
    if ($Item.patterns -contains 'Value') { return Get-Short ([string](Get-Pattern $Item 'Value').Current.Value) $Limit }
    if ($Item.patterns -contains 'RangeValue') { return (Get-Pattern $Item 'RangeValue').Current.Value }
    if ($Item.patterns -contains 'Toggle') { return ([string](Get-Pattern $Item 'Toggle').Current.ToggleState).ToLowerInvariant() }
    if ($Item.patterns -contains 'SelectionItem') {
        if ((Get-Pattern $Item 'SelectionItem').Current.IsSelected) { return 'selected' }
        return 'not selected'
    }
    if ($Item.patterns -contains 'ExpandCollapse') { return ([string](Get-Pattern $Item 'ExpandCollapse').Current.ExpandCollapseState).ToLowerInvariant() }
    if ($Limit -gt $ShortText -and -not $Item.classic -and $Item.patterns -contains 'Text') {
        return Get-Short ([string](Get-Pattern $Item 'Text').DocumentRange.GetText($Limit + 1)) $Limit
    }
    return $null
}

function Format-Item($Item) {
    $out = [ordered]@{ ref = (Get-Ref $Item); level = $Item.level; role = $Item.role; name = (Get-Short $Item.name $ShortText) }
    if ($Item.id) { $out.automationId = $Item.id }
    if ($Item.secret) {
        $out.password = $true
    } else {
        $current = $null
        try { $current = Read-Value $Item $ShortText } catch { $current = $null }
        if ($null -ne $current -and "$current" -ne '') { $out.value = $current }
    }
    $out.enabled = $Item.enabled
    if ($Item.offscreen) { $out.offscreen = $true }
    $out.patterns = @($Item.patterns)
    $out.actions = @($Item.actions)
    return $out
}

# ---------------------------------------------------------------- windows

function Get-Front {
    return [SonikUi.Native]::GetForegroundWindow().ToInt64()
}

function Format-Window($Item, [long]$Owner) {
    $process = ''
    $limited = $false
    try {
        $p = [System.Diagnostics.Process]::GetProcessById($Item.pid)
        $process = $p.ProcessName
        # Full access is denied for programs that run as administrator when we do not.
        # Read through the getter method: PowerShell hides an error thrown by a property.
        try { $null = $p.get_Handle() } catch { $limited = $true }
    } catch { $limited = $true }
    $out = [ordered]@{
        title = (Get-Short $Item.name $ShortText); process = $process; pid = $Item.pid
        handle = $Item.root; ref = (Get-Ref $Item)
    }
    if ($Owner -ne 0) { $out.owner = $Owner }
    if ($Item.root -eq (Get-Front)) { $out.foreground = $true }
    if ($Item.patterns -contains 'Window') {
        try {
            if ([string](Get-Pattern $Item 'Window').Current.WindowVisualState -eq 'Minimized') { $out.minimized = $true }
        } catch { $null = $_ }
    }
    if ($limited) { $out.limited = $true }
    return $out
}

function Get-Windows {
    $top = New-Node ([System.Windows.Automation.AutomationElement]::RootElement) $null '-' 0
    foreach ($window in @(Get-Children $top)) {
        if ($window.handle -eq 0) { continue }
        try {
            $window.root = $window.handle; $window.path = '-'
            if ($window.name -and (Test-Match $window)) { Format-Window $window 0 }
            # Dialogs that belong to a window are listed below it, not beside it.
            foreach ($dialog in @(Get-Children $window)) {
                if ($dialog.role -ne 'Window' -or $dialog.handle -eq 0) { continue }
                $dialog.root = $dialog.handle; $dialog.path = '-'
                if (Test-Match $dialog) { Format-Window $dialog $window.handle }
            }
        } catch { continue }   # closed while reading
    }
}

# ---------------------------------------------------------------- focus

# The items from the window down to the element that has the keyboard.
function Get-FocusChain {
    $AE = [System.Windows.Automation.AutomationElement]
    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    $up = New-Object System.Collections.ArrayList
    $at = $AE::FocusedElement
    while ($null -ne $at -and $up.Count -lt 100 -and -not [System.Windows.Automation.Automation]::Compare($at, $AE::RootElement)) {
        $up.Insert(0, $at)
        $at = $walker.GetParent($at, $script:Request)
    }
    # Start at the innermost window: a dialog is found below the window that owns it.
    $start = -1
    for ($i = 0; $i -lt $up.Count; $i++) {
        if ($up[$i].Cached.NativeWindowHandle -eq 0) { continue }
        if ($start -lt 0 -or $up[$i].Cached.ControlType -eq [System.Windows.Automation.ControlType]::Window) { $start = $i }
    }
    if ($start -lt 0) { Stop-With 3 'no_focus' 'No element has the keyboard now, or the program does not tell. Do not type.' }

    $item = New-Node $up[$start] $null '-' ([long]$up[$start].Cached.NativeWindowHandle)
    $item
    $placed = $true
    for ($i = $start + 1; $i -lt $up.Count; $i++) {
        $next = $null
        if ($placed) {
            try {
                foreach ($child in @(Get-Children $item)) {
                    if ([System.Windows.Automation.Automation]::Compare($child.el, $up[$i])) { $next = $child; break }
                }
            } catch { $next = $null }
        }
        # An element its own parent does not list has no place in the tree, so it gets no ref.
        if ($null -eq $next) { $placed = $false; $next = New-Node $up[$i] $item '' $item.root }
        $item = $next
        $item
    }
}

function Format-Focus($Item) {
    $out = Format-Item $Item
    if ($Item.path -eq '') { $out.Remove('ref'); $out.actions = @() }
    return $out
}

function Find-Pattern($Item, [string]$Name) {
    try { return Get-Pattern $Item $Name } catch { return $null }
}

function Test-Table($Item) {
    if (@('DataGrid', 'Table') -contains $Item.role) { return $true }
    return ($Item.class -match '(Grid|Table)(Control|View)' -or $Item.id -match 'GridControl' -or $null -ne (Find-Pattern $Item 'Grid'))
}

# The name of the header above an element: only when the element lies within the width of one header.
function Get-HeaderAbove($Table, $Item) {
    $AE = [System.Windows.Automation.AutomationElement]
    $isHeader = New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::HeaderItem)
    $box = $Item.el.Current.BoundingRectangle
    if ($box.IsEmpty) { return '' }
    $names = @(foreach ($header in $Table.el.FindAll([System.Windows.Automation.TreeScope]::Descendants, $isHeader)) {
            $top = $header.Current.BoundingRectangle
            if ($top.IsEmpty -or -not $header.Cached.Name) { continue }
            if ($box.Left -ge $top.Left - 4 -and $box.Right -le $top.Right + 4 -and $box.Top -ge $top.Bottom - 4) { [string]$header.Cached.Name }
        })
    if ($names.Count -ne 1) { return '' }
    return $names[0]
}

# The active cell, or nothing when the focus is not in a table.
function Get-ActiveCell($Chain) {
    $cell = $null; $grid = $null; $table = $null; $row = $null
    $onTable = $false   # the focus is on the table as a whole
    for ($i = $Chain.Count - 1; $i -gt 0; $i--) {
        $item = $Chain[$i]
        if ($null -eq $cell) {
            $grid = Find-Pattern $item 'GridItem'
            if ($null -ne $grid) { $cell = $item; continue }
        }
        if ($null -eq $row -and @('DataItem', 'ListItem') -contains $item.role) { $row = $item }
        if (Test-Table $item) { $table = $item; $onTable = ($i -eq $Chain.Count - 1); break }
    }
    if ($null -eq $cell -and $null -eq $table) { return $null }

    $focus = $Chain[-1]
    $out = [ordered]@{ known = $false }
    if ($null -ne $table) {
        $out.table = Get-Short $table.name $ShortText
        if ($table.id) { $out.tableId = $table.id }
    }
    $column = ''
    if ($null -ne $cell) {
        $out.rowIndex = $grid.Current.Row
        $out.columnIndex = $grid.Current.Column
        $out.known = $true
        $part = Find-Pattern $cell 'TableItem'
        if ($null -ne $part) {
            try { $column = (@($part.Current.GetColumnHeaderItems() | ForEach-Object { $_.Current.Name }) -join ' / ') } catch { $column = '' }
        }
        if ($column) { $out.columnFrom = 'program' }
    }
    if (-not $column -and $null -ne $table -and -not $onTable) {
        $place = $focus
        if ($null -ne $cell) { $place = $cell }
        try { $column = Get-HeaderAbove $table $place } catch { $column = '' }
        if ($column) { $out.known = $true; $out.columnFrom = 'header position' }
    }
    if ($column) { $out.column = Get-Short $column $ShortText }
    if ($null -ne $row) { $out.row = Get-Short $row.name $ShortText }
    if ($null -ne $cell -and -not $focus.secret) {
        $value = $null
        try { $value = Read-Value $cell $ShortText } catch { $value = $null }
        if ($null -ne $value) { $out.value = $value }
    }
    if (-not $out.known) { $out.warning = 'The focus is in a table, but the program does not tell in which cell. Do not type until the active cell is known.' }
    return $out
}

# ---------------------------------------------------------------- acting

function Assert-Can($Item, [string]$Action) {
    if ($Item.secret -and @('set-value', 'get-value') -contains $Action) {
        Stop-With 5 'password_field' 'This is a password field. It is never read or filled in; the person types it.'
    }
    if ($Item.actions -contains $Action) { return }
    $what = "$($Item.role) '$(Get-Short $Item.name 80)'"
    if (-not $Item.enabled) {
        Stop-With 4 'disabled' "$what is disabled in the program now, so it cannot be used."
    }
    $why = "it offers no usable pattern for $Action"
    if ($Item.classic) { $why = "$Action on this classic control would need the mouse, the keyboard or the foreground" }
    $other = ''
    if ($Item.actions.Count -gt 0) { $other = " Possible here: $($Item.actions -join ', ')." }
    Stop-With 4 'no_background_way' "${what}: $why. Nothing was done.$other Otherwise tell the person what to press."
}

function Send-Message([long]$Handle, [int]$Message) {
    if (-not [SonikUi.Native]::PostMessage([IntPtr]$Handle, $Message, [IntPtr]::Zero, [IntPtr]::Zero)) {
        Stop-With 5 'no_access' 'Windows did not accept the request. The program probably runs as administrator, which cannot be reached from here.'
    }
}

$BM_CLICK = 0x00F5
$WM_CLOSE = 0x0010

function Complete-Action($Item, [string]$Action, [long]$Before, $Extra) {
    Start-Sleep -Milliseconds 250
    $out = [ordered]@{ ok = $true; action = $Action; role = $Item.role; name = (Get-Short $Item.name $ShortText) }
    foreach ($key in $Extra.Keys) { $out[$key] = $Extra[$key] }
    $out.foregroundChanged = ((Get-Front) -ne $Before)
    Write-Result $out
}

# on, off, indeterminate, or null when the program does not tell or the element is gone.
function Read-Toggle($Item) {
    if ($Item.patterns -notcontains 'Toggle') { return $null }
    try { return ([string](Get-Pattern $Item 'Toggle').Current.ToggleState).ToLowerInvariant() } catch { return $null }
}

function Invoke-Request {
    $needsRef = @('get-value', 'invoke', 'set-value', 'toggle', 'select', 'expand', 'scroll', 'close')
    if ($needsRef -contains $Command -and -not $Ref) { Stop-With 2 'usage' "$Command needs -Ref." }

    switch ($Command) {
        'windows' {
            $list = @(Get-Windows)
            $out = [ordered]@{ ok = $true; count = $list.Count; windows = $list }
            if ($script:Warning) { $out.warning = $script:Warning }
            Write-Result $out
            return
        }
        'tree' {
            if ($Ref) { $start = Resolve-Ref $Ref } else { $start = Get-RootItem (Get-Handle) }
            $list = New-Object System.Collections.ArrayList
            $more = $false
            $chosen = Get-Nodes $start $Depth | Where-Object { (Test-Match $_) -and ($All -or (Test-Useful $_)) } | Select-Object -First ($Max + 1)
            foreach ($item in $chosen) {
                if ($list.Count -ge $Max) { $more = $true; break }
                try { $null = $list.Add((Format-Item $item)) } catch { continue }
            }
            $out = [ordered]@{ ok = $true; window = $start.root; count = $list.Count; truncated = ($more -or $script:Capped); elements = $list.ToArray() }
            if ($script:Warning) { $out.warning = $script:Warning }
            Write-Result $out
            return
        }
        'focused' {
            $chain = @(Get-FocusChain)
            $item = $chain[-1]
            $out = [ordered]@{ ok = $true; window = (Format-Window $chain[0] 0); focused = (Format-Focus $item) }
            if ($Window) { $out.inWindow = ($chain[0].root -eq (Get-Handle)) }
            $cell = Get-ActiveCell $chain
            if ($null -ne $cell) { $out.cell = $cell }
            if ($script:Warning) { $out.warning = $script:Warning }
            Write-Result $out
            return
        }
        'wait' {
            if (-not $Find) { Stop-With 2 'usage' 'wait needs -Find.' }
            $handle = 0
            if ($Window) { $handle = Get-Handle }
            $clock = [System.Diagnostics.Stopwatch]::StartNew()
            while ($true) {
                $hit = $null
                $sure = $true   # false when the window could not be read completely
                if ($handle -ne 0) {
                    if ([SonikUi.Native]::IsWindow([IntPtr]$handle)) {
                        try {
                            $node = Get-Nodes (Get-RootItem $handle) 100 | Where-Object { Test-Match $_ } | Select-Object -First 1
                            if ($null -ne $node) { $hit = Format-Item $node }
                            if ($script:Capped) { $sure = $false }
                        } catch { $sure = $false }
                    } elseif (-not $Gone) {
                        Stop-With 3 'window_not_found' "Window $handle was closed while waiting."
                    }
                } else {
                    $hit = @(Get-Windows) | Select-Object -First 1
                }
                if ($Gone -and $sure -and $null -eq $hit) { Write-Result ([ordered]@{ ok = $true; gone = $true }); return }
                if (-not $Gone -and $null -ne $hit) { Write-Result ([ordered]@{ ok = $true; found = $hit }); return }
                if ($clock.Elapsed.TotalSeconds -ge $Timeout) {
                    Stop-With 6 'timeout' "Waited $Timeout s for '$Find'."
                }
                Start-Sleep -Milliseconds 400
            }
        }
    }

    $item = Resolve-Ref $Ref
    $before = Get-Front

    switch ($Command) {
        'get-value' {
            Assert-Can $item 'get-value'
            $current = Read-Value $item $LongText
            if ($null -eq $current) { $current = $item.name }
            Write-Result ([ordered]@{ ok = $true; role = $item.role; name = (Get-Short $item.name $ShortText); value = $current; enabled = $item.enabled })
        }
        'invoke' {
            Assert-Can $item 'invoke'
            if ($item.classic) { Send-Message $item.handle $BM_CLICK } else { (Get-Pattern $item 'Invoke').Invoke() }
            Complete-Action $item 'invoke' $before @{}
        }
        'set-value' {
            Assert-Can $item 'set-value'
            $text = $Value
            if ($ValueFile) {
                $file = (Resolve-Path -LiteralPath $ValueFile).ProviderPath
                $text = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8) -replace '\r?\n\z', ''
            }
            if ($item.patterns -contains 'Value') {
                $pattern = Get-Pattern $item 'Value'
                if ($pattern.Current.IsReadOnly) { Stop-With 4 'read_only' 'This field is read-only.' }
                # Classic edit boxes break lines only at CR LF.
                if ($item.classic) { $text = $text -replace '\r\n?|\n', "`r`n" }
                $pattern.SetValue($text)
                Start-Sleep -Milliseconds 150
                $now = [string]$pattern.Current.Value
                $same = ($now -replace '\r\n?', "`n") -ceq ($text -replace '\r\n?', "`n")
                $now = Get-Short $now $ShortText
            } else {
                $number = 0.0
                if (-not [double]::TryParse($text, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
                    Stop-With 2 'usage' 'This element takes a number, with a point for decimals.'
                }
                $pattern = Get-Pattern $item 'RangeValue'
                $range = $pattern.Current
                if ($range.IsReadOnly) { Stop-With 4 'read_only' 'This element is read-only.' }
                if ($number -lt $range.Minimum -or $number -gt $range.Maximum) {
                    Stop-With 2 'usage' "The number must be between $($range.Minimum) and $($range.Maximum)."
                }
                $pattern.SetValue($number)
                Start-Sleep -Milliseconds 150
                $now = $pattern.Current.Value
                $same = [Math]::Abs($now - $number) -lt 0.000001
            }
            Complete-Action $item 'set-value' $before ([ordered]@{ value = $now; valueMatches = $same })
        }
        'toggle' {
            Assert-Can $item 'toggle'
            $now = Read-Toggle $item
            if ($State -and $null -eq $now) { Stop-With 4 'state_unknown' 'The program does not tell the state, so on/off cannot be guaranteed. Nothing was done.' }
            # A three-state box may need two steps.
            for ($i = 0; $i -lt 2; $i++) {
                if ($State -and $now -eq $State) { break }
                if ($item.classic) { Send-Message $item.handle $BM_CLICK } else { (Get-Pattern $item 'Toggle').Toggle() }
                Start-Sleep -Milliseconds 150
                $now = Read-Toggle $item
                if (-not $State -or $null -eq $now) { break }
            }
            if ($State -and $null -ne $now -and $now -ne $State) { Stop-With 1 'not_changed' "The state is '$now', not '$State'." }
            Complete-Action $item 'toggle' $before ([ordered]@{ state = $now })
        }
        'select' {
            Assert-Can $item 'select'
            if ($item.classic -and $item.family -eq 'button') { Send-Message $item.handle $BM_CLICK } else { (Get-Pattern $item 'SelectionItem').Select() }
            Start-Sleep -Milliseconds 150
            $selected = $null
            try { $selected = [bool](Get-Pattern $item 'SelectionItem').Current.IsSelected } catch { $selected = $null }
            Complete-Action $item 'select' $before ([ordered]@{ selected = $selected })
        }
        'expand' {
            Assert-Can $item 'expand'
            $pattern = Get-Pattern $item 'ExpandCollapse'
            if ($Collapse) { $pattern.Collapse() } else { $pattern.Expand() }
            Start-Sleep -Milliseconds 150
            $now = $null
            try { $now = ([string]$pattern.Current.ExpandCollapseState).ToLowerInvariant() } catch { $now = $null }
            Complete-Action $item 'expand' $before ([ordered]@{ state = $now })
        }
        'scroll' {
            Assert-Can $item 'scroll'
            if (-not $Direction -and $Percent -lt 0) {
                if ($item.patterns -notcontains 'ScrollItem') { Stop-With 2 'usage' 'This element is a scroll area: give -Direction or -Percent.' }
                (Get-Pattern $item 'ScrollItem').ScrollIntoView()
                Complete-Action $item 'scroll' $before @{}
                return
            }
            if ($item.patterns -notcontains 'Scroll') { Stop-With 2 'usage' 'This element is not a scroll area. Use the list or pane around it.' }
            $pattern = Get-Pattern $item 'Scroll'
            $sideways = @('left', 'right') -contains $Direction
            if ($Percent -ge 0) {
                if ($sideways) { $pattern.SetScrollPercent($Percent, -1) } else { $pattern.SetScrollPercent(-1, $Percent) }
            } else {
                $step = [System.Windows.Automation.ScrollAmount]::LargeIncrement
                if (@('up', 'left') -contains $Direction) { $step = [System.Windows.Automation.ScrollAmount]::LargeDecrement }
                if ($sideways) { $pattern.ScrollHorizontal($step) } else { $pattern.ScrollVertical($step) }
            }
            $at = $pattern.Current
            Complete-Action $item 'scroll' $before ([ordered]@{ verticalPercent = [Math]::Round($at.VerticalScrollPercent, 1); horizontalPercent = [Math]::Round($at.HorizontalScrollPercent, 1) })
        }
        'close' {
            if ($item.path -ne '-') { Stop-With 2 'usage' 'close takes the ref of a window.' }
            Send-Message $item.root $WM_CLOSE
            $clock = [System.Diagnostics.Stopwatch]::StartNew()
            while ([SonikUi.Native]::IsWindow([IntPtr]$item.root) -and $clock.Elapsed.TotalSeconds -lt 3) { Start-Sleep -Milliseconds 200 }
            $closed = -not [SonikUi.Native]::IsWindow([IntPtr]$item.root)
            Complete-Action $item 'close' $before ([ordered]@{ closed = $closed })
        }
    }
}

function Get-Handle {
    if ($Window -match '^\d{1,18}$') { return [long]$Window }
    if ($Window -match '^0[xX][0-9a-fA-F]{1,15}$') { return [Convert]::ToInt64($Window, 16) }
    Stop-With 2 'usage' 'Give -Window as the handle printed by windows.'
}

# ---------------------------------------------------------------- main

$Commands = @('windows', 'tree', 'focused', 'get-value', 'wait', 'invoke', 'set-value', 'toggle', 'select', 'expand', 'scroll', 'close')
$Warning = $null
$Capped = $false
$PatternProps = $null
$Request = $null

if ($Help) {
    $source = [System.IO.File]::ReadAllText($PSCommandPath)
    $from = $source.IndexOf('<#') + 2
    Write-Utf8 ($source.Substring($from, $source.IndexOf('#>') - $from).Trim())
    exit 0
}
if ($FindFile) {
    if ($Find) { Stop-With 2 'usage' 'Give -Find or -FindFile, not both.' }
    try { $Find = ([System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $FindFile).ProviderPath, [System.Text.Encoding]::UTF8) -replace '\r?\n\z', '').Trim() } catch { Stop-With 2 'usage' "Cannot read -FindFile $FindFile." }
    if (-not $Find) { Stop-With 2 'usage' '-FindFile is empty.' }
}
if ($Flat -and $Command -ne 'tree') { Stop-With 2 'usage' '-Flat is only for tree.' }
if (@($Rest).Count -gt 0 -and $Rest) { Stop-With 2 'usage' "Unknown argument: $($Rest -join ' '). Run with -h for help." }
if ($Commands -notcontains $Command) { Stop-With 2 'usage' "Unknown command '$Command'. Use one of: $($Commands -join ', '). Run with -h for help." }
if ($Direction -and @('up', 'down', 'left', 'right') -notcontains $Direction) { Stop-With 2 'usage' '-Direction is up, down, left or right.' }
if ($State -and @('on', 'off') -notcontains $State) { Stop-With 2 'usage' '-State is on or off.' }
if ($Percent -gt 100) { Stop-With 2 'usage' '-Percent is 0 to 100.' }
if ($Command -eq 'tree' -and -not $Window -and -not $Ref) { Stop-With 2 'usage' 'tree needs -Window or -Ref.' }
if ($Command -eq 'set-value' -and $PSBoundParameters.ContainsKey('Value') -eq [bool]$ValueFile) {
    Stop-With 2 'usage' 'set-value needs either -Value or -ValueFile.'
}

try {
    Initialize-Automation
    Invoke-Request
    exit 0
} catch {
    $cause = $_.Exception.GetBaseException()
    $text = $cause.Message
    switch ($cause.GetType().Name) {
        'ElementNotAvailableException' { Stop-With 3 'element_changed' 'The element or window went away during the action. Look at the window again before you repeat anything.' }
        'ElementNotEnabledException' { Stop-With 4 'disabled' 'The element is disabled in the program now.' }
        'UnauthorizedAccessException' { Stop-With 5 'no_access' 'Windows denied access. The program probably runs as administrator, which cannot be reached from here.' }
    }
    if ($cause.HResult -eq -2147024891) {
        Stop-With 5 'no_access' 'Windows denied access. The program probably runs as administrator, which cannot be reached from here.'
    }
    Stop-With 1 'failed' "$text (line $($_.InvocationInfo.ScriptLineNumber))"
}

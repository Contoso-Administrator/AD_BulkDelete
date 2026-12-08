[CmdletBinding()]
param(
    [string]$CsvPath = ".\computers.csv",
    [string]$LogPath = ".\Remove-ADComputers_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
)

#Banner
$Banner = @'
╔══════════════════════════════════════════════════════════════╗
║                                                              ║
║    ____          _  _     ____         _        _            ║
║   | __ )  _   _ | || | __|  _ \   ___ | |  ___ | |_   ___    ║
║   |  _ \ | | | || || |/ /| | | | / _ \| | / _ \| __| / _ \   ║
║   | |_) || |_| || ||   < | |_| ||  __/| ||  __/| |_ |  __/   ║
║   |____/  \__,_||_||_|\_\|____/  \___||_| \___| \__| \___|   ║
║                                                              ║
╠══════════════════════════════════════════════════════════════╣
║                Bulk AD Computer Deletion Tool                ║
╚══════════════════════════════════════════════════════════════╝
'@
Write-Host $Banner -ForegroundColor Green
Write-Host ""

Import-Module ActiveDirectory -ErrorAction Stop

#Logging
function Write-Log {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('INFO','WARN','ERROR','SUCCESS')][string]$Level = 'INFO'
    )
    $line = "{0} [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Add-Content -Path $LogPath -Value $line
    switch ($Level) {
        'WARN'    { Write-Warning $Message }
        'ERROR'   { Write-Host $Message -ForegroundColor Red }
        'SUCCESS' { Write-Host $Message -ForegroundColor Green }
        default   { Write-Host $Message }
    }
}

Write-Log "===== BulkDelete started by $env:USERDOMAIN\$env:USERNAME on $env:COMPUTERNAME ====="
Write-Log "CSV: $CsvPath"

#Load & validate CSV
if (-not (Test-Path $CsvPath)) {
    Write-Log "CSV not found: $CsvPath" -Level ERROR
    exit 1
}

$rows = Import-Csv -Path $CsvPath
if (-not $rows -or -not ($rows[0].PSObject.Properties.Name -contains 'Name')) {
    Write-Log "CSV is empty or missing a 'Name' column." -Level ERROR
    exit 1
}

$names = $rows |
    ForEach-Object { "$($_.Name)".Trim() } |
    Where-Object { $_ } |
    Sort-Object -Unique

Write-Log "Unique computer names in CSV: $($names.Count)"

#AD Precheck
$toDelete = [System.Collections.Generic.List[object]]::new()
$notFound = [System.Collections.Generic.List[string]]::new()

foreach ($name in $names) {
    try {
        $comp = Get-ADComputer -Identity $name -Properties Enabled, LastLogonDate, OperatingSystem -ErrorAction Stop
        $toDelete.Add($comp)
        Write-Log "Found: $name ($($comp.DistinguishedName))"
    }
    catch {
        $notFound.Add($name)
        Write-Log "Not found / lookup failed: $name - $($_.Exception.Message)" -Level WARN
    }
}

if ($notFound.Count -gt 0) {
    Write-Host "`nThe following $($notFound.Count) name(s) were NOT found in AD and will be skipped:" -ForegroundColor Yellow
    $notFound | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
}

if ($toDelete.Count -eq 0) {
    Write-Log "No matching computer objects found. Nothing to delete." -Level WARN
    Write-Log "===== Run finished ====="
    exit 0
}

Write-Host "`nThe following $($toDelete.Count) computer(s) will be DELETED from Active Directory:`n" -ForegroundColor Red
$toDelete |
    Select-Object Name, Enabled, LastLogonDate, OperatingSystem, DistinguishedName |
    Format-Table -AutoSize -Wrap |
    Out-Host

#Confirmation
$choices = [System.Management.Automation.Host.ChoiceDescription[]]@(
    [System.Management.Automation.Host.ChoiceDescription]::new('&Yes', 'Delete all listed computers'),
    [System.Management.Automation.Host.ChoiceDescription]::new('&No',  'Cancel without deleting anything')
)
$answer = $Host.UI.PromptForChoice('Confirm deletion',
    "Delete these $($toDelete.Count) computer object(s)? This cannot be undone without the AD Recycle Bin.",
    $choices, 1)   # 1 = default to No

if ($answer -ne 0) {
    Write-Log "User selected No. No objects were deleted." -Level WARN
    Write-Log "===== Run finished ====="
    exit 0
}

Write-Log "User confirmed deletion of $($toDelete.Count) object(s)."

#Delete
$removed = 0; $failed = 0
foreach ($comp in $toDelete) {
    try {
        Remove-ADObject -Identity $comp.DistinguishedName -Recursive -Confirm:$false -ErrorAction Stop
        Write-Log "Removed: $($comp.Name)" -Level SUCCESS
        $removed++
    }
    catch {
        Write-Log "Failed: $($comp.Name) - $($_.Exception.Message)" -Level ERROR
        $failed++
    }
}

#Summary
Write-Log "Summary: Removed=$removed  Failed=$failed  NotFound=$($notFound.Count)"
Write-Log "===== Run finished ====="
Write-Host "`nLog saved to: $((Resolve-Path $LogPath).Path)" -ForegroundColor Cyan

<#
.SYNOPSIS
  Backs up the production database (app, auth and storage metadata schemas) with pg_dump.

.DESCRIPTION
  The free Supabase plan has no automatic backups. This script writes a compressed pg_dump
  (custom format) to a folder outside the repository and keeps the newest -Keep files.

  The connection string never touches the repository: -Setup asks for it once and stores it
  encrypted with Windows DPAPI, so only this Windows account on this computer can read it.
  -Schedule registers a weekly Windows scheduled task that runs the backup.

  Not included: Storage files (APKs, avatars). APKs can be rebuilt from git; avatars are optional.

.EXAMPLE
  ./supabase/scripts/backup-prod.ps1 -Setup      # once: paste the Supabase session pooler URI
  ./supabase/scripts/backup-prod.ps1             # run a backup now
  ./supabase/scripts/backup-prod.ps1 -Schedule   # weekly backup, Sundays 12:00
  # Restore into an empty database:
  # pg_restore --no-owner --no-privileges -d "<target-uri>" <file>.dump
#>
param(
  [switch]$Setup,
  [switch]$Schedule,
  [string]$BackupDir = (Join-Path $env:USERPROFILE 'MockGpsBackups'),
  [int]$Keep = 8
)

$ErrorActionPreference = 'Stop'
$secretFile = Join-Path $BackupDir 'db-url.secret'
$pgDump = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\pg_dump.exe' -ErrorAction SilentlyContinue |
  Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $pgDump) { $pgDump = (Get-Command pg_dump -ErrorAction SilentlyContinue).Source }
if (-not $pgDump) { throw 'pg_dump not found. Install PostgreSQL client tools.' }

New-Item -ItemType Directory -Force $BackupDir | Out-Null

if ($Setup) {
  Write-Host 'Paste the Supabase SESSION pooler connection string (Project -> Connect -> Session pooler),'
  Write-Host 'with the database password filled in. Input is hidden.'
  $secure = Read-Host 'Connection string' -AsSecureString
  $secure | ConvertFrom-SecureString | Set-Content -Path $secretFile -Encoding ascii
  Write-Host "Saved (DPAPI-encrypted) to $secretFile"
  return
}

if ($Schedule) {
  $script = $MyInvocation.MyCommand.Path
  $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`" -BackupDir `"$BackupDir`" -Keep $Keep"
  $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00
  # StartWhenAvailable: if the PC was off on Sunday, run at the next start.
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 1)
  Register-ScheduledTask -TaskName 'MockGPS database backup' -Action $action -Trigger $trigger -Settings $settings `
    -Description 'Weekly pg_dump of the MockGPS production database.' -Force | Out-Null
  Write-Host "Scheduled: weekly on Sunday 12:00 (task 'MockGPS database backup'). Backups go to $BackupDir"
  return
}

if (-not (Test-Path $secretFile)) { throw "No connection string yet. Run: $($MyInvocation.MyCommand.Path) -Setup" }
$secure = Get-Content $secretFile | ConvertTo-SecureString
$url = [System.Net.NetworkCredential]::new('', $secure).Password

$stamp = Get-Date -Format 'yyyy-MM-dd_HHmm'
$file = Join-Path $BackupDir "mockgps_$stamp.dump"
$log = Join-Path $BackupDir 'backup.log'

& $pgDump --dbname=$url --format=custom --compress=9 --no-owner --no-privileges `
  --schema=app --schema=auth --schema=storage --file=$file
if ($LASTEXITCODE -ne 0) {
  Add-Content $log "$(Get-Date -Format s) FAILED (pg_dump exit $LASTEXITCODE)"
  if (Test-Path $file) { Remove-Item $file -Force }
  throw "pg_dump failed with exit code $LASTEXITCODE"
}

$size = [math]::Round((Get-Item $file).Length / 1KB)
Add-Content $log "$(Get-Date -Format s) OK $file ($size KB)"
Write-Host "Backup written: $file ($size KB)"

Get-ChildItem $BackupDir -Filter 'mockgps_*.dump' | Sort-Object LastWriteTime -Descending |
  Select-Object -Skip $Keep | Remove-Item -Force

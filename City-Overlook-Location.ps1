[CmdletBinding(DefaultParameterSetName='Update')]
param(
    [Parameter(Mandatory=$true)][string]$ProjectDirectory,
    [Parameter(Mandatory=$true,ParameterSetName='Install')][switch]$Install,
    [Parameter(Mandatory=$true,ParameterSetName='Uninstall')][switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
$taskName = 'City Overlook Location Helper'
$project = (Resolve-Path -LiteralPath $ProjectDirectory).ProviderPath.TrimEnd('\')
$path = $project.TrimEnd('\')
$subscription = $path -match '(?i)\\steamapps\\workshop\\content\\431960\\3844991728$'
$privateCopy = $path -match '(?i)\\steamapps\\common\\wallpaper_engine\\projects\\myprojects\\memedroids-city-overlook-live$'
$locationRoot = [IO.Path]::GetPathRoot($path)
if (!$subscription -and !$privateCopy) { throw 'Choose the downloaded City Overlook item (3844991728) or the private City Overlook Live copy. The Workshop editor folder is never a location target.' }
if ((New-Object IO.DriveInfo $locationRoot).DriveFormat -ne 'NTFS') { throw 'The helper stores location only on an NTFS drive, where it can restrict file access.' }
$metadata = Get-Content -LiteralPath (Join-Path $path 'project.json') -Raw | ConvertFrom-Json
if ($metadata.file -ne 'index.html' -or !$metadata.general.properties.requestpclocation -or
    ($subscription -and $metadata.workshopid -ne '3844991728') -or
    ($privateCopy -and ($metadata.visibility -ne 'private' -or $metadata.workshopid))) {
    throw 'The selected directory does not contain the expected City Overlook project.'
}
for ($parent = Get-Item -LiteralPath $path; $parent; $parent = $parent.Parent) {
    if ($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Choose the physical Steam library path rather than a linked directory.' }
}
$positionFile = Join-Path $path 'city-overlook-location.local.json'
if ((Test-Path -LiteralPath $positionFile) -and ((Get-Item -LiteralPath $positionFile -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'The location file is a link and will not be used.'
}
$installedScript = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CityOverlookLocation\City-Overlook-Location.ps1'

if ($Install) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $sid = $identity.User.Value
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $installedScript) -Force
    if (-not [string]::Equals($PSCommandPath, $installedScript, [StringComparison]::OrdinalIgnoreCase)) {
        Copy-Item -LiteralPath $PSCommandPath -Destination $installedScript
    }
    $scheduler = New-Object -ComObject 'Schedule.Service'
    $scheduler.Connect()
    $folder = $scheduler.GetFolder('\')
    $task = $scheduler.NewTask(0)
    $task.RegistrationInfo.Description = 'Refreshes the private City Overlook wallpaper location at sign-in and hourly.'
    $task.Principal.UserId = $sid
    $task.Principal.LogonType = 3  # Interactive token for the current user.
    $task.Settings.StartWhenAvailable = $true
    $task.Settings.DisallowStartIfOnBatteries = $false
    $task.Settings.StopIfGoingOnBatteries = $false
    $task.Settings.ExecutionTimeLimit = 'PT30S'
    $task.Settings.MultipleInstances = 2  # Ignore a start while a run is in progress.
    $logon = $task.Triggers.Create(9)
    $logon.UserId = $sid
    $hourly = $task.Triggers.Create(1)
    $now = Get-Date
    $hourly.StartBoundary = $now.Date.AddHours($now.Hour + 1).ToString('yyyy-MM-ddTHH:mm:ss')
    $hourly.Repetition.Interval = 'PT1H'
    $action = $task.Actions.Create(0)
    $action.Path = Join-Path $PSHOME 'powershell.exe'
    $action.Arguments = '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "' +
        $installedScript + '" -ProjectDirectory "' + $project + '"'
    $registered = $folder.RegisterTaskDefinition($taskName, $task, 6, $sid, $null, 3, $null)
    # A user already signed in gets a position now as well as on future sign-ins.
    try { $null = $registered.Run($null) } catch { Write-Warning 'The task was registered but could not be started now.' }
    Write-Output 'City Overlook Location Helper installed for the current user.'
    return
}

if ($Uninstall) {
    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($task) {
        Stop-ScheduledTask -InputObject $task -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -InputObject $task -Confirm:$false
    }
    if (Test-Path -LiteralPath $positionFile -PathType Leaf) {
        Remove-Item -LiteralPath $positionFile
    }
    if (Test-Path -LiteralPath $installedScript -PathType Leaf) {
        Remove-Item -LiteralPath $installedScript
    }
    Write-Output 'City Overlook Location Helper uninstalled.'
    return
}

$data = @{schema=1; status='unavailable'}
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $locator = New-Object ([Windows.Devices.Geolocation.Geolocator, Windows.Devices.Geolocation, ContentType=WindowsRuntime].FullName)
    $positionType = [Windows.Devices.Geolocation.Geoposition, Windows.Devices.Geolocation, ContentType=WindowsRuntime]
    $operation = $locator.GetGeopositionAsync([TimeSpan]::FromMinutes(5), [TimeSpan]::FromSeconds(12))
    $asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq ('IAsyncOperation' + [char]96 + '1')
    } | Select-Object -First 1
    $coordinate = $asTask.MakeGenericMethod($positionType).Invoke($null, @($operation)).GetAwaiter().GetResult().Coordinate
    $position = $coordinate.Point.Position
    $observedAt = $coordinate.Timestamp.ToUnixTimeMilliseconds()
    $age = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - $observedAt
    if ([Math]::Abs($position.Latitude) -le 90 -and [Math]::Abs($position.Longitude) -le 180 -and
        $age -ge -60000 -and $age -le 600000) {
        $data = @{
            schema=1; status='available'
            latitude=[Math]::Round($position.Latitude, 2); longitude=[Math]::Round($position.Longitude, 2)
            observedAt=$observedAt
        }
    }
} catch {
    # Clear stale coordinates if Windows stops supplying a fix.
    if ($_.Exception.GetBaseException().HResult -eq -2147024891) { $data.status = 'denied' }
}
$temp = Join-Path $project ('.city-overlook-location-' + [Guid]::NewGuid().ToString('N') + '.tmp')
try {
    $acl = New-Object Security.AccessControl.FileSecurity
    $acl.SetAccessRuleProtection($true, $false)
    $owner = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $system = [Security.Principal.SecurityIdentifier]::new('S-1-5-18')
    foreach ($sid in @($owner, $system)) {
        $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid, 'FullControl', 'Allow'))
    }
    $stream = [IO.File]::Create($temp, 4096, [IO.FileOptions]::None, $acl)
    try {
        $json = [Text.Encoding]::UTF8.GetBytes(($data | ConvertTo-Json -Compress))
        $stream.Write($json, 0, $json.Length)
    } finally { $stream.Dispose() }
    if ([IO.File]::Exists($positionFile)) {
        [IO.File]::SetAccessControl($positionFile, $acl)
        [IO.File]::Replace($temp, $positionFile, [NullString]::Value)
    } else {
        [IO.File]::Move($temp, $positionFile)
    }
} finally {
    if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
}
Write-Output ('Windows location: ' + $data.status)

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$BandId,
    [Parameter(Mandatory)]
    [ValidateSet('forge', 'fabric', 'neoforge')]
    [string]$Loader,
    [switch]$SkipBuild,
    [switch]$Fresh,
    # Another Fabric loader than the band's, to check the oldest one its metadata accepts.
    [string]$FabricLoader,
    # Another patch of the band than the one it compiles against, with the loader version the matrix
    # gives for it.
    [string]$Minecraft,
    # Another loader version, such as the oldest one the metadata accepts, or the one of a patch the
    # matrix does not have yet.
    [string]$LoaderVersion,
    [int]$ServerPort = 25566,
    [int]$RconPort = 25576,
    [int]$TimeoutMinutes = 10
)

# Production smoke test: install the loader's real dedicated server for one band, drop
# the packaged JAR into mods/, boot the server, check that the mod logged its loaded
# line, run the scenarios of scripts/smoke-scenarios.ps1, stop the server over RCON and
# check that it saved the world and exited with code 0. This tests the file players
# install, not a dev run (gradlew runServer).

. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'smoke-helpers.ps1')
. (Join-Path $PSScriptRoot 'smoke-versions.ps1')

$band = (Get-VersionMatrix).bands | Where-Object { $_.id -eq $BandId } | Select-Object -First 1
if (-not $band) { throw "Unknown band '$BandId'." }
$loaderConfig = $band.loaders.$Loader
if (-not $loaderConfig) { throw "Loader '$Loader' is not defined for band '$BandId'." }
if (-not $Minecraft) { $Minecraft = $band.compileTarget }
$versionSettings = Get-MinecraftVersionSettings $Minecraft

# After the band: the rules of some scenarios depend on its Minecraft version.
. (Join-Path $PSScriptRoot 'smoke-scenarios.ps1')

$modProps = Get-ModProperties
$bandProps = Get-BandProperties $loaderConfig
if ($Minecraft -ne $band.compileTarget -and -not $LoaderVersion) {
    $LoaderVersion = $loaderConfig.patches.$Minecraft
    if (-not $LoaderVersion) { throw "The matrix has no $Loader version for Minecraft $Minecraft in band $BandId`: give -LoaderVersion." }
}
if ($LoaderVersion) {
    $bandProps[@{ fabric = 'fabric_loader_version'; forge = 'forge_version'; neoforge = 'neo_version' }[$Loader]] = $LoaderVersion
}
if ($FabricLoader) { $bandProps['fabric_loader_version'] = $FabricLoader }
$label = if ($Minecraft -eq $band.compileTarget) { "$BandId/$Loader" } else { "$BandId/$Loader on $Minecraft" }
$modId = $modProps['mod_id']
$expectedLine = "[$modId] loaded on $Loader, band $BandId"
$rconPassword = "$modId-smoke"
$cacheRoot = Join-Path $ProjectRoot 'build/prod-smoke'
$serverDir = Join-Path $cacheRoot $(if ($Minecraft -eq $band.compileTarget) { "$BandId-$Loader" } else { "$BandId-$Loader-$Minecraft" })
$script:stops = 'the server stopped cleanly each time'
$installedMarker = Join-Path $serverDir '.installed'

function Get-File {
    param([string]$Url, [string]$Destination)
    if (Test-Path -LiteralPath $Destination) { return }
    New-Item -ItemType Directory -Path (Split-Path -Parent $Destination) -Force | Out-Null
    Write-Host "  download $Url"
    $partial = "$Destination.part"
    Invoke-WebRequest -Uri $Url -OutFile $partial -UseBasicParsing -TimeoutSec 300
    Move-Item -LiteralPath $partial -Destination $Destination -Force
}

function Get-ModJar {
    $libs = Join-Path (Get-BandDirectory $loaderConfig) 'build/libs'
    $name = "$($loaderConfig.artifact)-$($modProps['mod_version']).jar"
    $jar = Join-Path $libs $name
    if (-not (Test-Path -LiteralPath $jar)) { throw "No release JAR $name in $libs. Build the band first." }
    return $jar
}

function Get-TestModJar {
    # The dev-only test mod (testmod/<minecraft>-<loader>), built with the band into build/testmod.
    $jar = Join-Path (Get-BandDirectory $loaderConfig) "build/testmod/cqtest-$($band.compileTarget)-$Loader.jar"
    if (-not (Test-Path -LiteralPath $jar)) { throw "No test mod JAR $jar. Build the band first." }
    return $jar
}

function Install-FabricServer {
    $installers = Invoke-RestMethod -Uri 'https://meta.fabricmc.net/v2/versions/installer' -TimeoutSec 120
    $installer = ($installers | Where-Object { $_.stable } | Select-Object -First 1).version
    $loaderVersion = $bandProps['fabric_loader_version']
    $url = "https://meta.fabricmc.net/v2/versions/loader/$Minecraft/$loaderVersion/$installer/server/jar"
    Get-File -Url $url -Destination (Join-Path $serverDir 'fabric-server-launch.jar')
}

function Install-InstallerServer {
    param([string]$Url, [string]$JavaExe)
    $installer = Join-Path $cacheRoot "_installers/$(Split-Path -Leaf $Url)"
    Get-File -Url $Url -Destination $installer
    Write-Host "  installServer ($label)"
    $log = Join-Path $serverDir 'install.log'
    # The installer writes its own log next to the current directory, so run it from the server folder.
    Push-Location -LiteralPath $serverDir
    try { $run = Invoke-NativeCapture -FilePath $JavaExe -Arguments @('-jar', $installer, '--installServer', $serverDir) } finally { Pop-Location }
    Set-Content -LiteralPath $log -Value $run.Output -Encoding utf8
    if ($run.Code -ne 0) { throw "installServer failed, see $log." }
}

function Get-InstallerLaunchArgs {
    $libraries = Join-Path $serverDir 'libraries'
    $argsName = if ($OnWindows) { 'win_args.txt' } else { 'unix_args.txt' }
    $argsFile = Get-ChildItem -LiteralPath $libraries -Recurse -Filter $argsName -File -ErrorAction SilentlyContinue |
        Select-Object -First 1
    $launch = @()
    if (Test-Path -LiteralPath (Join-Path $serverDir 'user_jvm_args.txt')) { $launch += '@user_jvm_args.txt' }
    if ($argsFile) {
        $relative = $argsFile.FullName.Substring($serverDir.Length).TrimStart('\', '/')
        $launch += "@$relative"
    } else {
        $shim = Get-ChildItem -LiteralPath $serverDir -Filter '*-shim.jar' -File -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $shim) { throw "The installer produced neither $argsName nor a shim JAR in $serverDir." }
        $launch += @('-jar', $shim.Name)
    }
    return $launch + 'nogui'
}

function Write-ServerConfig {
    Set-Content -LiteralPath (Join-Path $serverDir 'eula.txt') -Value 'eula=true' -Encoding ascii
    # No operator left from an earlier run: op then gives the level of op-permission-level.
    Remove-Item -LiteralPath (Join-Path $serverDir 'ops.json') -Force -ErrorAction SilentlyContinue
    Set-Content -LiteralPath (Join-Path $serverDir 'server.properties') -Encoding ascii -Value (@(
        'online-mode=false'
        "server-port=$ServerPort"
        'enable-rcon=true'
        "rcon.port=$RconPort"
        "rcon.password=$rconPassword"
        'view-distance=4'
        'simulation-distance=4'
        'spawn-protection=0'
        'level-name=smokeworld'
        # Only this machine can join the offline-mode server or reach RCON, whose password is public.
        'server-ip=127.0.0.1'
        # 26.3 turns the whitelist on in a new server, and 1.21.2 pauses a server without players.
        'white-list=false'
        'pause-when-empty-seconds=0'
        # The join client stands in the air after a teleport; without this the server kicks it.
        'allow-flight=true'
    ) + @(Get-SmokeServerProperties))
}

function Reset-ServerState {
    param([string]$ModJar, [string]$TestModJar)
    $mods = Join-Path $serverDir 'mods'
    if (Test-Path -LiteralPath $mods) { Remove-Item -LiteralPath $mods -Recurse -Force }
    New-Item -ItemType Directory -Path $mods -Force | Out-Null
    Copy-Item -LiteralPath $ModJar -Destination $mods
    Copy-Item -LiteralPath $TestModJar -Destination $mods
    foreach ($stale in 'smokeworld', 'logs', 'crash-reports', "config/$modId.json") {
        $path = Join-Path $serverDir $stale
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
    }
}

function Get-ServerLog {
    $latest = Join-Path $serverDir 'logs/latest.log'
    $stdout = Join-Path $serverDir 'smoke.stdout.log'
    $text = ''
    foreach ($path in $latest, $stdout) {
        if (Test-Path -LiteralPath $path) { $text += (Get-Content -LiteralPath $path -Raw -ErrorAction SilentlyContinue) }
    }
    return $text
}

function Invoke-Server {
    # Boots the server, runs $WhileRunning once it is ready, stops it over RCON and returns the
    # log of this boot. A failure in $WhileRunning is thrown after the server stopped. The scenes that
    # cause an error on purpose declare it with Add-SmokeExpectedError; the boot fails without it.
    param([string]$JavaExe, [string[]]$LaunchArgs, [string]$Boot, [scriptblock]$WhileRunning)
    $stdout = Join-Path $serverDir 'smoke.stdout.log'
    $stderr = Join-Path $serverDir 'smoke.stderr.log'
    Remove-Item -LiteralPath $stdout, $stderr -Force -ErrorAction SilentlyContinue
    # The log of the previous boot would show its 'Done' line, and its checks, before this server starts.
    Remove-Item -LiteralPath (Join-Path $serverDir 'logs/latest.log') -Force -ErrorAction SilentlyContinue

    Write-Host "Starting the $label dedicated server with the release JAR ($Boot)"
    $startArgs = @{
        FilePath               = $JavaExe
        ArgumentList           = $LaunchArgs
        WorkingDirectory       = $serverDir
        RedirectStandardOutput = $stdout
        RedirectStandardError  = $stderr
        PassThru               = $true
    }
    if ($OnWindows) { $startArgs.WindowStyle = 'Hidden' }
    $process = Start-Process @startArgs
    # Windows PowerShell 5.1 only keeps the exit code of a process whose handle was read.
    if ($PSVersionTable.PSEdition -eq 'Desktop') { $null = $process.Handle }

    $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
    $started = $false
    $stopSent = $false
    $rconFailures = 0
    $lastRconError = $null
    $scenarioDone = $false
    $scenarioError = $null
    $killed = $false
    $killError = $null
    $forgeHang = $false
    $script:serverProcess = $process
    $script:expectedErrors = New-Object System.Collections.Generic.List[string]
    try {
        while ((Get-Date) -lt $deadline -and -not $process.HasExited) {
            $log = Get-ServerLog
            $started = $log -match 'Done \([^)]+\)! For help'
            if ($started -and -not $scenarioDone) {
                $scenarioDone = $true
                if ($WhileRunning) {
                    try { & $WhileRunning } catch { $scenarioError = $_ }
                }
            }
            if ($started -and -not $stopSent) {
                # The RCON listener can open a little after the "Done" line.
                try { Invoke-Rcon -Port $RconPort -Password $rconPassword -Command 'stop' | Out-Null; $stopSent = $true }
                catch {
                    $rconFailures++
                    $lastRconError = $_.Exception.Message
                    if ($rconFailures -gt 30) { break }
                }
            }
            if ($stopSent) { break }
            Start-Sleep -Seconds 1
        }
        if ($stopSent -and -not $process.HasExited) { $process.WaitForExit(60000) | Out-Null }
    } finally {
        if (-not $process.HasExited) {
            $killed = $true
            if ($stopSent) {
                # What keeps a server that was told to stop from exiting; no dump is no reason to fail.
                $jcmd = Join-Path (Split-Path -Parent $JavaExe) 'jcmd'
                try { $threadDump = (Invoke-NativeCapture -FilePath $jcmd -Arguments @("$($process.Id)", 'Thread.print', '-l')).Output }
                catch { $threadDump = "no thread dump: $($_.Exception.Message)" }
                # The last Forge for 1.21 (51.0.33) and for 1.21.9 (59.0.5) sometimes leave their config watcher
                # running, without any mod too: the server saved the world but never exits. Forge fixed it for
                # 1.21.1 in 52.0.30 (its issue 10215).
                $forgeHang = $Loader -eq 'forge' -and $Minecraft -in '1.21', '1.21.9' -and (Test-ForgeWatcherHang $threadDump)
                if ($forgeHang) { Write-Host '  only the config watcher of Forge keeps the server running, a bug of this Forge version' }
                else { Write-Host $threadDump }
            }
            Write-Host '  server still running, killing it'
            try { $process.Kill($true) }
            catch {
                # Windows PowerShell 5.1 has no Kill(bool). taskkill fails when the server exits first,
                # and under 'Stop' its stderr would become an error that hides the original one.
                $killError = & { $ErrorActionPreference = 'Continue'; & taskkill.exe /PID $process.Id /T /F 2>&1 | Out-String }
            }
            if (-not $process.WaitForExit(30000)) {
                $killError = "server process $($process.Id) is still running after being killed, stop it before the next run. $killError"
            } else { $killError = $null }
        }
    }

    $log = Get-ServerLog
    $problems = New-Object System.Collections.Generic.List[string]
    if ($killError) { $problems.Add($killError.Trim()) }
    if ($scenarioError) {
        $problems.Add("scenario failed: $($scenarioError.Exception.Message)$($scenarioError.InvocationInfo.PositionMessage)")
    }
    $exitCode = $null
    if ($process.HasExited) { $exitCode = $process.ExitCode }
    if ($forgeHang) { $killed = $false; $exitCode = 0; $script:stops = 'the server saved the world but had to be killed at least once (see above)' }
    $verdict = Get-SmokeVerdict -Log $log -ModId $modId -ExpectedLine $expectedLine -Started $started `
        -StopSent $stopSent -Killed $killed -ExitCode $exitCode -LastRconError $lastRconError `
        -TimeoutMinutes $TimeoutMinutes -StdoutPath $stdout -StderrPath $stderr -ExpectedModError $script:expectedErrors.ToArray() `
        -SavedPattern $versionSettings.SavedPattern
    foreach ($problem in $verdict.Problems) { $problems.Add($problem) }
    if ($problems.Count -gt 0) {
        $nl = [Environment]::NewLine
        throw "$label, $Boot`:$nl- $($problems -join "$nl- ")$($nl)Server files: $serverDir"
    }
    Write-Host "  log: $($verdict.LoadedLine.Trim())"
    return $log
}

if (-not $SkipBuild) {
    Invoke-Gradle -ProjectDirectory (Get-BandDirectory $loaderConfig) -GradleJava $loaderConfig.gradleJava -Arguments @('build')
}

if ($Fresh -and (Test-Path -LiteralPath $serverDir)) { Remove-Item -LiteralPath $serverDir -Recurse -Force }
New-Item -ItemType Directory -Path $serverDir -Force | Out-Null

$javaExe = Get-JavaExe -Version $band.java
$modJar = Get-ModJar
$testModJar = Get-TestModJar

$installKey = switch ($Loader) {
    'fabric' { "fabric $Minecraft $($bandProps['fabric_loader_version'])" }
    'forge' { "forge $Minecraft-$($bandProps['forge_version'])" }
    'neoforge' { "neoforge $($bandProps['neo_version'])" }
}
$installed = if (Test-Path -LiteralPath $installedMarker) { (Get-Content -LiteralPath $installedMarker -Raw).Trim() } else { '' }
if ($installed -and $installed -ne $installKey) {
    Write-Host "  cached server is '$installed', the band wants '$installKey': reinstalling"
    Remove-Item -LiteralPath $serverDir -Recurse -Force
    New-Item -ItemType Directory -Path $serverDir -Force | Out-Null
    $installed = ''
}
if (-not $installed) {
    switch ($Loader) {
        'fabric' { Install-FabricServer }
        'forge' {
            $version = "$Minecraft-$($bandProps['forge_version'])"
            Install-InstallerServer -JavaExe $javaExe -Url "https://maven.minecraftforge.net/net/minecraftforge/forge/$version/forge-$version-installer.jar"
        }
        'neoforge' {
            $version = $bandProps['neo_version']
            Install-InstallerServer -JavaExe $javaExe -Url "https://maven.neoforged.net/releases/net/neoforged/neoforge/$version/neoforge-$version-installer.jar"
        }
    }
    Set-Content -LiteralPath $installedMarker -Value $installKey -Encoding ascii
}

Write-ServerConfig
Reset-ServerState -ModJar $modJar -TestModJar $testModJar
if ($Loader -eq 'fabric') {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'smoke-log4j2.xml') -Destination $serverDir
    $launchArgs = @('-Xmx2G', '-Dlog4j.configurationFile=smoke-log4j2.xml', '-jar', 'fabric-server-launch.jar', 'nogui')
} else {
    $launchArgs = Get-InstallerLaunchArgs
}
Invoke-SmokeScenarios -JavaExe $javaExe -LaunchArgs $launchArgs
Write-Host "$label OK: the release JAR loaded on a real dedicated server, every scenario passed, and $script:stops." -ForegroundColor Green

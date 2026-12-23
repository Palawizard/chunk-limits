# Tests the helpers of common.ps1 whose behaviour differs between Windows PowerShell 5.1 and
# PowerShell 7, the retry rule of the RCON client, the wait of the smoke scenarios, the version
# matrix and the verdict of a smoke boot. CI runs it with both.

. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'smoke-helpers.ps1')
. (Join-Path $PSScriptRoot 'smoke-versions.ps1')
. (Join-Path $PSScriptRoot 'smoke-scenario-helpers.ps1')
$failures = 0
function Assert-That {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "ok   $Name" } else { Write-Host "FAIL $Name" -ForegroundColor Red; $script:failures++ }
}

function Get-ErrorMessage {
    param([scriptblock]$Script)
    try { $null = & $Script; return $null } catch { return $_.Exception.Message }
}

# Fake RCON server run in a background runspace. It answers the login and the command with
# 'pong' and counts connections and commands. 'drop-first' closes the first connection before
# the login answer; 'drop-after-command' reads the command and closes without answering; 'no-answer'
# only answers the packet after the command, and 'slow' answers the command after a second.
$fakeRconServer = {
    param($Listener, $Mode, $Stats)
    function Read-Exact($Stream, $Count) {
        $buffer = New-Object byte[] $Count
        $offset = 0
        while ($offset -lt $Count) {
            $read = $Stream.Read($buffer, $offset, $Count - $offset)
            if ($read -le 0) { return $null }
            $offset += $read
        }
        return , $buffer
    }
    function Read-Packet($Stream) {
        $length = Read-Exact $Stream 4
        if ($null -eq $length) { return $null }
        $payload = Read-Exact $Stream ([BitConverter]::ToInt32($length, 0))
        if ($null -eq $payload) { return $null }
        return [BitConverter]::ToInt32($payload, 0)
    }
    function Write-Packet($Stream, $Id, $Body) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $packet = New-Object byte[] (14 + $bytes.Length)
        [Array]::Copy([BitConverter]::GetBytes([int](10 + $bytes.Length)), 0, $packet, 0, 4)
        [Array]::Copy([BitConverter]::GetBytes([int]$Id), 0, $packet, 4, 4)
        [Array]::Copy($bytes, 0, $packet, 12, $bytes.Length)
        $Stream.Write($packet, 0, $packet.Length)
    }
    while ($true) {
        try { $client = $Listener.AcceptTcpClient() } catch { return }
        $Stats.Connections++
        try {
            if ($Mode -eq 'drop-first' -and $Stats.Connections -eq 1) { continue }
            $stream = $client.GetStream()
            $loginId = Read-Packet $stream
            if ($null -eq $loginId) { continue }
            Write-Packet $stream $loginId ''
            $commandId = Read-Packet $stream
            if ($null -eq $commandId) { continue }
            $Stats.Commands++
            if ($Mode -eq 'drop-after-command') { continue }
            if ($Mode -eq 'slow') { Start-Sleep -Seconds 1 }
            if ($Mode -eq 'no-answer') {
                $nextId = Read-Packet $stream
                if ($null -ne $nextId) { Write-Packet $stream $nextId 'Unknown request 63' }
                continue
            }
            if ($Mode -eq 'wrong-id') { Write-Packet $stream 3 'pong'; continue }
            if ($Mode -eq 'wrong-probe-answer') {
                $nextId = Read-Packet $stream
                if ($null -ne $nextId) { Write-Packet $stream $nextId 'pong' }
                continue
            }
            Write-Packet $stream $commandId 'pong'
            # As a real server, it leaves the closing to the client: closing on a request it has not read
            # resets the connection, and on Windows the client may then lose the answer.
            while ($null -ne (Read-Packet $stream)) { }
        } finally { $client.Close() }
    }
}

function Test-FakeRcon {
    # Runs Invoke-Rcon against the fake server and returns its answer or error and the counters.
    param([string]$Mode, [int]$Retries, [switch]$SilentWhenEmpty)
    $listener = New-Object System.Net.Sockets.TcpListener -ArgumentList ([System.Net.IPAddress]::Loopback), 0
    $listener.Start()
    $stats = [hashtable]::Synchronized(@{ Connections = 0; Commands = 0 })
    $shell = [powershell]::Create()
    [void]$shell.AddScript($fakeRconServer).AddArgument($listener).AddArgument($Mode).AddArgument($stats)
    $handle = $shell.BeginInvoke()
    try {
        $port = $listener.LocalEndpoint.Port
        $script:answer = $null
        $errorMessage = Get-ErrorMessage { $script:answer = Invoke-Rcon -Port $port -Password 'p' -Command 'ping' -Retries $Retries -SilentWhenEmpty:$SilentWhenEmpty }
        return @{ Answer = $script:answer; Error = $errorMessage; Connections = $stats.Connections; Commands = $stats.Commands }
    } finally {
        $listener.Stop()
        [void]$shell.EndInvoke($handle)
        $shell.Dispose()
    }
}

$dir = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $dir | Out-Null
try {
    # Same layout as the results.json that prod-smoke-all.ps1 writes.
    $one = Join-Path $dir 'one.json'
    Set-Content -LiteralPath $one -Encoding utf8 -Value '[{"Band":"b1","Loader":"forge","Status":"PASS","Detail":"d","SmokeKey":"k1"}]'
    $passed = Read-PassedSmokeKeys $one
    Assert-That (($passed.Count -eq 1) -and ($passed['b1/forge'] -eq 'k1')) 'results.json with one entry'

    $three = Join-Path $dir 'three.json'
    Set-Content -LiteralPath $three -Encoding utf8 -Value ('[{"Band":"b1","Loader":"forge","Status":"PASS","Detail":"d","SmokeKey":"k1"},' +
        '{"Band":"b2","Loader":"neoforge","Status":"FAIL","Detail":"d","SmokeKey":null},' +
        '{"Band":"b3","Loader":"neoforge","Status":"PASS","Detail":"d","SmokeKey":"k3"}]')
    $passed = Read-PassedSmokeKeys $three
    Assert-That (($passed.Count -eq 2) -and ($passed['b1/forge'] -eq 'k1') -and ($passed['b3/neoforge'] -eq 'k3')) 'results.json with several entries keeps the PASS ones'

    if ($OnWindows) { $capture = Invoke-NativeCapture -FilePath 'cmd.exe' -Arguments @('/c', 'echo out& echo err 1>&2& exit /b 3') }
    else { $capture = Invoke-NativeCapture -FilePath 'sh' -Arguments @('-c', 'echo out; echo err >&2; exit 3') }
    Assert-That ($capture.Code -eq 3) 'Invoke-NativeCapture returns the exit code'
    Assert-That (($capture.Output -match 'out') -and ($capture.Output -match 'err')) 'Invoke-NativeCapture keeps stdout and stderr'
    # CI shells end with 'exit $LASTEXITCODE': the 3 above must not become the script's result.
    $global:LASTEXITCODE = 0

    $rangeBand = '{"compileTarget": "1.21.8", "loaders": {"forge": {"patches": {"1.21.6": "56.0.9", "1.21.7": "57.0.3"}},' +
        '"fabric": {"patches": {"1.21.7": "0.20.1"}}, "neoforge": {"path": "p"}}}' | ConvertFrom-Json
    Assert-That ((Get-DeclaredRange $rangeBand 'forge') -eq '[1.21.6,1.21.8]') 'Get-DeclaredRange spans the patches of a Forge JAR'
    Assert-That ((Get-DeclaredRange $rangeBand 'fabric') -eq '>=1.21.7 <=1.21.8') 'Get-DeclaredRange writes them as Fabric does'
    Assert-That ((Get-DeclaredRange $rangeBand 'neoforge') -eq '[1.21.8]') 'Get-DeclaredRange gives one patch without others'

    $firstBand = @((Get-VersionMatrix).bands)[0].id
    Assert-That ($null -eq (Get-ErrorMessage { Assert-BandSelection })) 'Assert-BandSelection accepts no filter'
    Assert-That ((Get-ErrorMessage { Assert-BandSelection -OnlyBands @('nope') }) -like 'Unknown band*') 'Assert-BandSelection refuses an unknown band'
    Assert-That ((Get-ErrorMessage { Assert-BandSelection -OnlyBands @($firstBand) -OnlyLoaders @('no-such-loader') }) -like 'No band and loader match*') 'Assert-BandSelection refuses a filter that selects nothing'

    $closed = New-Object System.Net.Sockets.TcpListener -ArgumentList ([System.Net.IPAddress]::Loopback), 0
    $closed.Start()
    $closedPort = $closed.LocalEndpoint.Port
    $closed.Stop()
    Assert-That ((Get-ErrorMessage { Invoke-Rcon -Port $closedPort -Password 'p' -Command 'ping' -Retries 1 }) -like '*no login after 2 attempt(s)*') 'Invoke-Rcon gives up on a closed port after its retries'

    $result = Test-FakeRcon -Mode 'drop-first' -Retries 3
    Assert-That (($result.Answer -eq 'pong') -and ($result.Connections -eq 2) -and ($result.Commands -eq 1)) 'Invoke-Rcon retries a login the server dropped'

    $result = Test-FakeRcon -Mode 'drop-after-command' -Retries 3
    Assert-That (($result.Error -like "RCON 'ping'*failed*") -and ($result.Connections -eq 1) -and ($result.Commands -eq 1)) 'Invoke-Rcon never sends a command twice'

    $result = Test-FakeRcon -Mode 'no-answer' -Retries 0 -SilentWhenEmpty
    Assert-That (($null -eq $result.Error) -and ($result.Answer -eq '') -and ($result.Commands -eq 1)) 'Invoke-Rcon reads a command the server does not answer as empty'

    foreach ($silent in $false, $true) {
        $result = Test-FakeRcon -Mode 'slow' -Retries 0 -SilentWhenEmpty:$silent
        Assert-That (($result.Answer -eq 'pong') -and ($result.Commands -eq 1)) "Invoke-Rcon waits for a slow answer (silent when empty: $silent)"

        $result = Test-FakeRcon -Mode 'wrong-id' -Retries 0 -SilentWhenEmpty:$silent
        Assert-That ($result.Error -like "*unexpected reply 3: pong*") "Invoke-Rcon refuses the reply to another request (silent when empty: $silent)"
    }

    $result = Test-FakeRcon -Mode 'wrong-probe-answer' -Retries 0 -SilentWhenEmpty
    Assert-That ($result.Error -like "*unexpected reply 3: pong*") 'Invoke-Rcon only takes the answer to an unknown request for an empty one'

    # Lines of a real smoke boot (NeoForge 1.21.1, 2026-12-08): the mod's loaded line, the
    # offline mode warnings, the join and the RCON stop up to the save. Each case breaks one part.
    $bootLog = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fixtures/neoforge-1.21.1-boot.log') -Raw
    $loaded = '[chunklimits] loaded on neoforge, band 1.21-1.21.4'
    # The timestamp of the fixture's first line, for the warning lines the cases add.
    $stamp = (($bootLog -split ' ')[0..1]) -join ' '
    function Get-LikeLiteral([string]$Text) { [System.Management.Automation.WildcardPattern]::Escape($Text) }
    function Get-Verdict {
        param([hashtable]$Change = @{})
        $verdictArgs = @{
            Log = $bootLog; ModId = 'chunklimits'; ExpectedLine = $loaded; Started = $true; StopSent = $true
            Killed = $false; ExitCode = 0; LastRconError = $null; TimeoutMinutes = 10
            StdoutPath = (Join-Path $dir 'stdout.log'); StderrPath = (Join-Path $dir 'stderr.log')
        }
        foreach ($key in $Change.Keys) { $verdictArgs[$key] = $Change[$key] }
        return Get-SmokeVerdict @verdictArgs
    }
    function Test-OneProblem {
        param([hashtable]$Change, [string]$Like, [string]$Name)
        $problems = @((Get-Verdict $Change).Problems)
        Assert-That (($problems.Count -eq 1) -and ($problems[0] -like $Like)) $Name
        if ($problems.Count -ne 1) { Write-Host "     problems: $($problems -join ' | ')" }
    }

    $verdict = Get-Verdict
    Assert-That ((@($verdict.Problems).Count -eq 0) -and ($verdict.LoadedLine.EndsWith($loaded))) 'Get-SmokeVerdict passes a clean boot and finds the loaded line'
    Test-OneProblem @{ Log = $bootLog.Replace($loaded, '[chunklimits] starting') } "*no '$(Get-LikeLiteral $loaded)' line*" 'Get-SmokeVerdict fails a boot without the loaded line'
    Test-OneProblem @{ Log = $bootLog.Replace('[chunklimits/]: ', '') } "*does not name the mod's logger*" 'Get-SmokeVerdict fails a log that does not name the loggers'
    Test-OneProblem @{ StopSent = $false; Killed = $true; LastRconError = 'Connection refused' } '*could not be stopped over RCON: Connection refused' 'Get-SmokeVerdict fails a server RCON could not stop'
    Test-OneProblem @{ StopSent = $false; ExitCode = 1; LastRconError = 'Connection refused' } '*stopped by itself with exit code 1 *Connection refused' 'Get-SmokeVerdict says that a server stopped by itself'
    Test-OneProblem @{ Killed = $true; ExitCode = 137 } '*did not exit within 60 s*' 'Get-SmokeVerdict fails a server killed after the stop command'
    Test-OneProblem @{ ExitCode = 1 } '*exited with code 1 after the stop command*' 'Get-SmokeVerdict fails a non-zero exit code'
    Test-OneProblem @{ Log = $bootLog.Replace('All dimensions are saved', 'Saving chunks') } '*did not finish saving*' 'Get-SmokeVerdict fails a boot that did not save the world'
    Test-OneProblem @{ SavedPattern = 'RCON Listener halted' } '*did not finish saving*' 'Get-SmokeVerdict looks for the save line of the Minecraft version'
    Test-OneProblem @{ Log = "$bootLog$stamp [Server thread/ERROR] [minecraft/MinecraftServer]: Exception stopping the server" } '*did not finish saving*' 'Get-SmokeVerdict fails a save that threw'
    Test-OneProblem @{ Log = "$stamp [IO-Worker-1/ERROR] [minecraft/IOWorker]: Failed to store chunk [3, 4]`n$bootLog" } '*lost a chunk: *Failed to store chunk*' 'Get-SmokeVerdict fails a boot that could not save a chunk'
    # Threads of a real Forge 59.0.5 server that did not exit after its stop command (2026-12-22).
    $stopThreads = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fixtures/forge-1.21.9-stop-threads.txt') -Raw
    Assert-That (Test-ForgeWatcherHang $stopThreads) 'Test-ForgeWatcherHang knows a server kept by the config watcher of Forge'
    foreach ($newline in "`n", "`r`n") {
        $modThread = "$($stopThreads -replace "`r?`n", $newline)$newline`"chunklimits-worker`" #99 prio=5 os_prio=0 waiting on condition$newline"
        Assert-That (-not (Test-ForgeWatcherHang $modThread)) 'Test-ForgeWatcherHang refuses a server that another thread keeps too'
    }
    Assert-That (-not (Test-ForgeWatcherHang $stopThreads.Replace('DelayedWorkQueue.take', 'DelayedWorkQueue.poll'))) 'Test-ForgeWatcherHang refuses a pool thread that waits for something else'
    Assert-That (-not (Test-ForgeWatcherHang 'no thread dump: jcmd not found')) 'Test-ForgeWatcherHang refuses a missing thread dump'

    # Lines of a real smoke boot (Fabric 26.3, 2026-12-22): the world is saved at the start too.
    $log263 = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fixtures/fabric-26.3-boot.log') -Raw
    foreach ($minecraft in '26.2', '26.3') {
        $late = @{ Log = $log263; ExpectedLine = '[chunklimits] loaded on fabric, band 26.3'; SavedPattern = (Get-MinecraftVersionSettings $minecraft).SavedPattern }
        if ($minecraft -eq '26.2') { $late.Log = [regex]::Replace($log263, "(?m)^(.* )Saving chunks for level (.*the_nether)(\r?)$", '$1ThreadedAnvilChunkStorage: All dimensions are saved$3') }
        Assert-That (@((Get-Verdict $late).Problems).Count -eq 0) "Get-SmokeVerdict passes a $minecraft boot that saved on shutdown"
        $late.Log = [regex]::Replace($late.Log, '(?s)(\]: Stopping server\r?\n).*', '$1')
        Test-OneProblem $late '*did not finish saving*' "Get-SmokeVerdict fails a $minecraft boot that saved at the start and not on shutdown"
    }
    $modWarnings = @(
        "[modloading-worker-0/WARN] [chunklimits/]: config file is invalid",
        "[main/ERROR] [net.neoforged.fml.loading.moddiscovery.ModFileParser/]: mod:chunklimits has no pack.mcmeta",
        "[main/WARN] [mixin/]: Error loading class from chunklimits.mixins.json"
    )
    foreach ($warning in $modWarnings) {
        Test-OneProblem @{ Log = "$bootLog$stamp $warning" } "*about the mod: *$(Get-LikeLiteral $warning)" "Get-SmokeVerdict fails on '$warning'"
    }
    $configError = "[Server thread/ERROR] [chunklimits/]: [chunklimits] config error, defaults in use (notify only): rules must be a list of rules"
    $expected = Get-Verdict @{ Log = "$bootLog$stamp $configError"; ExpectedModError = 'config error, defaults in use' }
    Assert-That (@($expected.Problems).Count -eq 0) 'Get-SmokeVerdict passes the mod error the boot expects'
    Test-OneProblem @{ Log = "$bootLog$stamp $configError$([Environment]::NewLine)$stamp $($modWarnings[0])"; ExpectedModError = 'config error, defaults in use' } `
        "*about the mod: *$(Get-LikeLiteral $modWarnings[0])" 'Get-SmokeVerdict fails another mod warning when one error is expected'
    Test-OneProblem @{ ExpectedModError = 'config error, defaults in use' } "*did not log the expected error 'config error, defaults in use'*" `
        'Get-SmokeVerdict fails a boot that did not log the error it expects'

    Test-OneProblem @{ Log = "$bootLog$stamp $configError"; ExpectedModError = 'config error, defaults in use', 'reload failed' } "*did not log the expected error 'reload failed'*" `
        'Get-SmokeVerdict fails a boot that logged only one of the two errors it expects'

    $otherFrame = "`tat net.minecraft.server.level.ServerLevel.tick(ServerLevel.java:300)"
    $crash = "[Server thread/ERROR] [minecraft/MinecraftServer]: Encountered an unexpected exception"
    Test-OneProblem @{ Log = "$bootLog$stamp $crash`n$otherFrame" } "*the server crashed: *$(Get-LikeLiteral $crash)" 'Get-SmokeVerdict fails a server that crashed outside the mod, saved the world and exited with code 0'

    foreach ($message in 'was slain by Zombie', 'discovered the floor was lava', 'experienced kinetic energy', 'left the confines of this world', "didn't want to live in the same world as Wither") {
        $death = "[Server thread/INFO] [minecraft/MinecraftServer]: PlainBot $message"
        Test-OneProblem @{ Log = "$bootLog$stamp $death" } "*a join client died: *$(Get-LikeLiteral $death)" "Get-SmokeVerdict fails a boot where a join client $message"
    }

    $gameError = "$stamp [Server thread/ERROR] [minecraft/Util]: No key layers in MapLike`n"
    $modFrame = 'at TRANSFORMER/chunklimits@0.1.0/fr.palawi.chunklimits.mc.LimitServer.tick(LimitServer.java:11)'
    foreach ($frame in $modFrame, 'at net.minecraft.server.level.ServerLevel.handler$zza000$chunklimits$tick(ServerLevel.java:512)') {
        Test-OneProblem @{ Log = "$bootLog$gameError`t$frame" } "*thrown through the mod: $(Get-LikeLiteral $frame)" "Get-SmokeVerdict fails on a stack trace with '$frame'"
    }
    Assert-That (@((Get-Verdict @{ Log = "$bootLog$gameError$otherFrame" }).Problems).Count -eq 0) 'Get-SmokeVerdict leaves out a stack trace that does not go through the mod'
    $expectedTrace = "$bootLog$stamp $configError`njava.lang.IllegalStateException: test`n`t$modFrame`n"
    $verdict = Get-Verdict @{ Log = $expectedTrace; ExpectedModError = 'config error, defaults in use' }
    Assert-That (@($verdict.Problems).Count -eq 0) 'Get-SmokeVerdict leaves out the stack trace of the error the boot expects'
    Test-OneProblem @{ Log = "$expectedTrace$gameError`t$modFrame"; ExpectedModError = 'config error, defaults in use' } '*thrown through the mod*' `
        'Get-SmokeVerdict fails on another stack trace after the expected one'

    Set-Content -LiteralPath (Join-Path $dir 'stdout.log') -Encoding utf8 -Value 'Exception in thread "main" java.lang.ExceptionInInitializerError'
    Set-Content -LiteralPath (Join-Path $dir 'stderr.log') -Encoding utf8 -Value 'Caused by: java.lang.NullPointerException'
    $problems = @((Get-Verdict @{ Log = ''; Started = $false; StopSent = $false; ExitCode = 1 }).Problems)
    Assert-That (($problems.Count -eq 2) -and ($problems[0] -like "*never reached*exited with code 1.") -and
        ($problems[1] -like '*ExceptionInInitializerError*NullPointerException*')) 'Get-SmokeVerdict fails a server that never started and shows its output'
    $problems = @((Get-Verdict @{ Log = ''; Started = $false; StopSent = $false; Killed = $true; ExitCode = $null }).Problems)
    Assert-That ($problems[0] -like '*still starting after 10 min.') 'Get-SmokeVerdict fails a server still starting at the deadline'
} finally {
    Remove-Item -LiteralPath $dir -Recurse -Force
}

# Wait-Smoke only reads HasExited of the server process.
$script:serverProcess = [pscustomobject]@{ HasExited = $false }
$looks = @{ Done = 0 }
$answer = Wait-Smoke -Milliseconds 10 -Otherwise 'too late' -Until { $looks.Done++; if ($looks.Done -eq 3) { 'found' } }
Assert-That ($answer -eq 'found' -and $looks.Done -eq 3) 'Wait-Smoke looks again until there is an answer and returns it'
$seen = @{}
$message = Get-ErrorMessage { Wait-Smoke -Seconds 0 -Milliseconds 10 -Otherwise { "last seen $($seen.Last)" } -Until { $seen.Last = 7; $false } }
Assert-That ($message -eq 'last seen 7') 'Wait-Smoke fails after its time with what was seen last'
Assert-That ((Wait-Smoke -Seconds 0 -Milliseconds 10 -OrFalse -Until { $false }) -eq $false) 'Wait-Smoke returns $false after its time when asked to'
$message = Get-ErrorMessage { Wait-Smoke -Seconds 0 -Milliseconds 10 -Until { $false } }
Assert-That ($message -like 'Not there after 0 s:*') 'Wait-Smoke fails after its time without a text for it too'
$message = Get-ErrorMessage { Wait-Smoke -Seconds 0 -Milliseconds 10 -Otherwise 'too late' -Until { 'left over'; $false } }
Assert-That ($message -like 'A wait got 2 values*') 'Wait-Smoke refuses a block that gives more than its answer'
$script:serverProcess.HasExited = $true
$message = Get-ErrorMessage { Wait-Smoke -Seconds 60 -Otherwise 'No door.' -Until { $false } }
Assert-That ($message -eq 'The server stopped during a wait. No door.') 'Wait-Smoke fails at once when the server stopped and says what it waited for'
$message = Get-ErrorMessage { Wait-Smoke -Seconds 60 -OrFalse -Until { $false } }
Assert-That ($message -like 'The server stopped during a wait.*') 'Wait-Smoke fails when the server stopped even when asked for $false'
$message = Get-ErrorMessage { Wait-Smoke -Seconds 60 -Otherwise 'too late' -Until { Invoke-SmokeRcon -Command 'list' } }
Assert-That ($message -eq "The server stopped before RCON 'list'.") 'Invoke-SmokeRcon does not try to reach a stopped server'
Assert-That ((Wait-Smoke -Otherwise 'too late' -Until { 'last line' }) -eq 'last line') 'Wait-Smoke still looks once at what a stopped server wrote'

# The build takes the Java version and the Minecraft range of each JAR from the matrix, and so does the
# check of the JARs: an error there would show in neither. The table of docs/SUPPORT.md is written by hand.
$unordered = @()
$wrongJava = @()
$inMatrix = @()
$inTable = @(foreach ($line in (Get-Content -LiteralPath (Join-Path $ProjectRoot 'docs/SUPPORT.md'))) {
        $cells = @($line.Trim('|') -split '\|' | ForEach-Object { $_.Trim() })
        if ($cells.Count -eq 6 -and $cells[4] -match '^(Forge|NeoForge|Fabric) ') { "$($cells[1]) $($Matches[1]): $($cells[2]) on Java $($cells[3])" }
    })
foreach ($band in (Get-VersionMatrix).bands) {
    foreach ($loader in (Get-LoaderNames $band)) {
        $patches = @(Get-LoaderPatches $band $band.loaders.$loader)
        $sorted = @($patches | Sort-Object { [version]$_ } -Unique)
        if (($patches -join ' ') -ne ($sorted -join ' ')) { $unordered += "$($band.id) $loader" }
        $java = @($patches | ForEach-Object { (Get-MinecraftVersionSettings $_).Java } | Select-Object -Unique)
        if ($java.Count -ne 1 -or $java[0] -ne $band.java) { $wrongJava += "$($band.id) $loader" }
        $inMatrix += "$($band.compileTarget) ${loader}: $($patches -join ', ') on Java $($band.java)"
    }
}
Assert-That ($unordered.Count -eq 0) "the version matrix lists the patches of each JAR oldest first$(if ($unordered) { ", not of: $($unordered -join ', ')" })"
Assert-That ($wrongJava.Count -eq 0) "the version matrix has the Java of each Minecraft version$(if ($wrongJava) { ", not for: $($wrongJava -join ', ')" })"
$apart = @(Compare-Object $inMatrix $inTable | ForEach-Object { "$($_.InputObject) $(if ($_.SideIndicator -eq '<=') { '(matrix)' } else { '(table)' })" })
Assert-That ($apart.Count -eq 0) "the version matrix and the table of docs/SUPPORT.md have the same JARs$(if ($apart) { ", not: $($apart -join '; ')" })"

if ($failures -gt 0) { throw "$failures script helper test(s) failed." }
Write-Host 'Script helpers behave as expected.' -ForegroundColor Green

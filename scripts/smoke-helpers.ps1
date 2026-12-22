# Helpers dot-sourced by prod-smoke.ps1 after common.ps1: server log waits, the verdict of a server boot, a small RCON client and
# the headless join client from testmod/join-bot. Works on Windows PowerShell 5.1 and on
# PowerShell 7.

function Read-GrowingText {
    # A log another process writes, as one string: Get-Content -Raw can give two strings while the
    # file grows, and callers cut the text at an earlier length.
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return '' }
    $stream = [System.IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
    try {
        $reader = New-Object System.IO.StreamReader($stream)
        return $reader.ReadToEnd()
    } finally {
        $stream.Dispose()
    }
}

function Get-ServerLogText {
    param([string]$ServerDir)
    return Read-GrowingText (Join-Path $ServerDir 'logs/latest.log')
}

function Wait-ServerLog {
    param([string]$ServerDir, [System.Diagnostics.Process]$Process, [string]$Pattern, [int]$Seconds, [int]$Offset = 0)
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        $text = Get-ServerLogText $ServerDir
        if ($text.Length -gt $Offset -and $text.Substring($Offset) -match $Pattern) { return }
        if ($Process.HasExited) { throw "The server stopped while waiting for '$Pattern'." }
        Start-Sleep -Milliseconds 500
    }
    throw "The server log has no '$Pattern' after $Seconds s."
}

function Get-SmokeVerdict {
    # End-of-boot checks of the smoke test. Returns the problems found (none when the boot
    # passed) and the mod's loaded line. $ExitCode is null when the process is still running.
    param(
        [string]$Log,
        [string]$ModId,
        [string]$ExpectedLine,
        [bool]$Started,
        [bool]$StopSent,
        [bool]$Killed,
        [Nullable[int]]$ExitCode,
        [string]$LastRconError,
        [int]$TimeoutMinutes,
        [string]$StdoutPath,
        [string]$StderrPath,
        # Patterns for the error lines this boot expects (the scenarios that check an error): each
        # must be logged, and none of their lines counts as a problem. Empty for none.
        [string[]]$ExpectedModError,
        # What the server logs once the world is saved on shutdown.
        [string]$SavedPattern = 'All dimensions are saved'
    )
    $expected = @($ExpectedModError | Where-Object { $_ }) -join '|'
    $nl = [Environment]::NewLine
    $problems = New-Object System.Collections.Generic.List[string]
    $loadedLine = $null
    if (-not $Started) {
        $state = "it exited with code $ExitCode"
        if ($Killed) { $state = "it was still starting after $TimeoutMinutes min" }
        $problems.Add("never reached 'Done! For help': $state.")
        $stdoutTail = (Get-Content -LiteralPath $StdoutPath -Tail 40 -ErrorAction SilentlyContinue) -join $nl
        $stderrTail = (Get-Content -LiteralPath $StderrPath -Tail 20 -ErrorAction SilentlyContinue) -join $nl
        $problems.Add("end of the server output:$nl$stdoutTail$nl$stderrTail")
    } else {
        $lines = $Log -split "`r?`n"
        $loadedLine = $lines | Where-Object { $_.Contains($ExpectedLine) } | Select-Object -First 1
        if (-not $loadedLine) { $problems.Add("the log has no '$ExpectedLine' line.") }
        # The checks below find the mod's warnings by the name of its logger.
        elseif ($loadedLine -notmatch "\[$ModId/[^\]]*\]: ") { $problems.Add("the log does not name the mod's logger: $($loadedLine.Trim())") }
        if (-not $StopSent -and $null -ne $ExitCode -and -not $Killed) {
            $problems.Add("it stopped by itself with exit code $ExitCode before the stop command. Last RCON error: $LastRconError")
        } elseif (-not $StopSent) {
            $problems.Add("it could not be stopped over RCON: $LastRconError")
        } elseif ($Killed) {
            $problems.Add('it did not exit within 60 s of the stop command and was killed.')
        } elseif ($ExitCode -ne 0) {
            $problems.Add("it exited with code $ExitCode after the stop command.")
        }
        # From 26.1 a server also saves the world once it has started: only the lines of the shutdown count.
        $stopping = $Log.LastIndexOf(']: Stopping server')
        $shutdown = if ($stopping -ge 0) { $Log.Substring($stopping) } else { '' }
        if ($shutdown -notmatch $SavedPattern -or $Log -match 'Exception (stopping the server|closing the level)') { $problems.Add('it did not finish saving the world on shutdown.') }
        # The game logs a chunk it could not save and goes on.
        $lost = $lines | Where-Object { $_ -match '/(WARN|ERROR)\].*Failed to (save|store) chunk' } | Select-Object -First 1
        if ($lost) { $problems.Add("it lost a chunk: $($lost.Trim())") }
        # The server saves the world and can exit with code 0 after a crash too.
        $crash = $lines | Where-Object { $_ -match 'Encountered an unexpected exception|crash report has been saved to|unable to save this crash report' } | Select-Object -First 1
        if ($crash) { $problems.Add("the server crashed: $($crash.Trim())") }
        # A dead client breaks a later scenario with a message that says nothing of it.
        $death = $lines | Where-Object { $_ -match '\]: (Smoke|Staff|Plain|Rider)Bot (was|died|drowned|burned|blew|fell|hit|went|walked|suffocated|starved|froze|withered|tried|discovered|experienced|left the confines|didn''t want)\b' } | Select-Object -First 1
        if ($death) { $problems.Add("a join client died: $($death.Trim())") }
        # The mod's own logger, the loader warning about the mod's resources (pack.mcmeta), and
        # Mixin messages about the mod's mixin config or refmap.
        $modPattern = "/(WARN|ERROR)\].*(\[$ModId/|mod:$ModId|$ModId\.(mixins|refmap)\.json)"
        $modProblem = @($lines | Where-Object {
                $_ -match $modPattern -and -not ($expected -and $_ -match $expected)
            }) | Select-Object -First 1
        if ($modProblem) { $problems.Add("it logged a warning or an error about the mod: $($modProblem.Trim())") }
        foreach ($pattern in @($ExpectedModError | Where-Object { $_ })) {
            if (-not @($lines -match $pattern)) { $problems.Add("the server did not log the expected error '$pattern'.") }
        }
        # A stack trace that goes through the mod, whatever logger wrote it: the mod's package, or a
        # method its mixins added to a game class (handler$abc000$<modId>$name). The trace of an
        # error this boot expects is left out.
        $expectedTrace = $false
        foreach ($line in $lines) {
            if ($line -match '/(TRACE|DEBUG|INFO|WARN|ERROR|FATAL)\]') {
                $expectedTrace = $expected -and $line -match $expected
            } elseif (-not $expectedTrace -and $line -match "^\s+at .*[.`$]$ModId[.`$]") {
                $problems.Add("it logged an exception thrown through the mod: $($line.Trim())")
                break
            }
        }
    }
    return @{ Problems = $problems.ToArray(); LoadedLine = $loadedLine }
}

function Test-ForgeWatcherHang {
    # Whether the config file watcher of Forge is the only thread that keeps the server running: in the
    # thread dump, one pool thread that waits for a scheduled task, and no other non-daemon thread.
    param([string]$ThreadDump)
    $threads = @([regex]::Matches($ThreadDump, '(?m)^"(?<name>[^"]+)" #\d+ (?!.*\bdaemon\b)[^\r\n]*(\r?\n(?!\r?\n)[^\r\n]+)*') |
            Where-Object { $_.Groups['name'].Value -ne 'DestroyJavaVM' })
    return $threads.Count -eq 1 -and $threads[0].Groups['name'].Value -match '^pool-\d+-thread-1$' -and
        $threads[0].Value -match 'ScheduledThreadPoolExecutor\$DelayedWorkQueue\.take'
}

function Stop-ProcessTree {
    param([System.Diagnostics.Process]$Process)
    if ($Process.HasExited) { return }
    try { $Process.Kill() } catch { Write-Host "  could not kill process $($Process.Id): $($_.Exception.Message)" }
    if (-not $Process.WaitForExit(30000)) { throw "Process $($Process.Id) is still running after being killed." }
}

function Read-RconBytes {
    param([System.IO.Stream]$Stream, [int]$Count)
    $buffer = New-Object byte[] $Count
    $offset = 0
    while ($offset -lt $Count) {
        $read = $Stream.Read($buffer, $offset, $Count - $offset)
        if ($read -le 0) { throw 'RCON connection closed.' }
        $offset += $read
    }
    return , $buffer
}

function Send-RconRequest {
    param([System.IO.Stream]$Stream, [int]$RequestId, [int]$Type, [string]$Body)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
    $length = 4 + 4 + $bytes.Length + 2
    $packet = New-Object byte[] (4 + $length)
    [Array]::Copy([BitConverter]::GetBytes([int]$length), 0, $packet, 0, 4)
    [Array]::Copy([BitConverter]::GetBytes($RequestId), 0, $packet, 4, 4)
    [Array]::Copy([BitConverter]::GetBytes($Type), 0, $packet, 8, 4)
    [Array]::Copy($bytes, 0, $packet, 12, $bytes.Length)
    $Stream.Write($packet, 0, $packet.Length)
    $Stream.Flush()
}

function Read-RconReply {
    param([System.IO.Stream]$Stream)
    $lengthBytes = Read-RconBytes -Stream $Stream -Count 4
    $payload = Read-RconBytes -Stream $Stream -Count ([BitConverter]::ToInt32($lengthBytes, 0))
    return @{
        Id   = [BitConverter]::ToInt32($payload, 0)
        Body = [System.Text.Encoding]::UTF8.GetString($payload, 8, $payload.Length - 10)
    }
}

function Open-RconConnection {
    # Connects and logs in; the caller disposes the returned Client. The listener opens a little
    # after the "Done" line, so both are retried.
    param([int]$Port, [string]$Password, [int]$Retries = 0)
    $attempt = 0
    while ($true) {
        $client = New-Object System.Net.Sockets.TcpClient
        try {
            $client.Connect('127.0.0.1', $Port)
            $stream = $client.GetStream()
            # A command such as forceload answers once its chunks are generated.
            $stream.ReadTimeout = 60000
            Send-RconRequest -Stream $stream -RequestId 1 -Type 3 -Body $Password
            $loginId = (Read-RconReply -Stream $stream).Id
            break
        } catch {
            $client.Dispose()
            $attempt++
            if ($attempt -gt $Retries) {
                throw "RCON on port ${Port}: no login after $attempt attempt(s): $($_.Exception.Message)"
            }
            if ($attempt -eq 1) { Write-Host "  rcon: waiting for the listener on port $Port" }
            Start-Sleep -Seconds 1
        }
    }
    if ($loginId -ne 1) {
        $client.Dispose()
        throw "RCON on port ${Port}: wrong password."
    }
    return [pscustomobject]@{ Client = $client; Stream = $stream }
}

function Invoke-Rcon {
    # Sends one command on its own connection and returns the server's answer. Only the connection is
    # retried; the command is sent once. -SilentWhenEmpty is for a server that sends nothing for a command
    # without output, as Forge 26.x: any other server answers every command, or this throws.
    param([int]$Port, [string]$Password, [string]$Command, [int]$Retries = 0, [switch]$SilentWhenEmpty)
    $rcon = Open-RconConnection -Port $Port -Password $Password -Retries $Retries
    try {
        Send-RconRequest -Stream $rcon.Stream -RequestId 2 -Type 2 -Body $Command
        # After half a second of silence, a request of a type the server does not know follows, on its own
        # as the server drops the second of two packets it reads at once. The server answers in order: this
        # answer comes first only when the command had none.
        $probed = $SilentWhenEmpty -and -not $rcon.Client.Client.Poll(500000, [System.Net.Sockets.SelectMode]::SelectRead)
        if ($probed) { Send-RconRequest -Stream $rcon.Stream -RequestId 3 -Type 99 -Body '' }
        $reply = Read-RconReply -Stream $rcon.Stream
        if ($reply.Id -eq 2) {
            $answer = $reply.Body.Trim()
        } elseif ($probed -and $reply.Id -eq 3 -and $reply.Body -match '^Unknown request') {
            $answer = ''
        } else {
            throw "unexpected reply $($reply.Id): $($reply.Body)"
        }
        Write-Host "  rcon> $Command -> $answer"
        return $answer
    } catch {
        throw "RCON '$Command' on port ${Port} failed: $($_.Exception.Message)"
    } finally {
        $rcon.Client.Dispose()
    }
}

function Install-JoinBotClasses {
    param([string]$JavaExe, [string]$Destination)
    if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Recurse -Force }
    $javacName = 'javac'
    if ($OnWindows) { $javacName = 'javac.exe' }
    $javac = Join-Path (Split-Path -Parent $JavaExe) $javacName
    $sources = @(Get-ChildItem -LiteralPath (Join-Path $ProjectRoot 'testmod/join-bot') -Filter '*.java' -File | ForEach-Object { $_.FullName })
    # The client reads JSON text components with the parser of the mod's core.
    & $javac -sourcepath (Join-Path $ProjectRoot 'core/src/main/java') -d $Destination $sources
    if ($LASTEXITCODE -ne 0) { throw "javac failed on the join bot (exit code $LASTEXITCODE)." }
}

# The last join client started under each name, for the waits on its log.
$script:joinBots = @{}

function Start-JoinBotProcess {
    param([string]$JavaExe, [string]$ClassDir, [string]$WorkDir, [int]$Port, [int]$Protocol, [string]$Name,
        [int]$StaySeconds, [int]$ViewDistance)
    $botArgs = @('-cp', $ClassDir, 'JoinBot', '--port', "$Port", '--protocol', "$Protocol", '--name', $Name,
        '--stay-seconds', "$StaySeconds", '--timeout-seconds', '120', '--view-distance', "$ViewDistance")
    $startArgs = @{
        FilePath               = $JavaExe
        ArgumentList           = $botArgs
        WorkingDirectory       = $WorkDir
        RedirectStandardOutput = (Join-Path $WorkDir "bot-$Name.log")
        RedirectStandardError  = (Join-Path $WorkDir "bot-$Name.err.log")
        PassThru               = $true
    }
    if ($OnWindows) { $startArgs.WindowStyle = 'Hidden' }
    $process = Start-Process @startArgs
    # Windows PowerShell 5.1 only keeps the exit code of a process whose handle was read.
    if ($PSVersionTable.PSEdition -eq 'Desktop') { $null = $process.Handle }
    $script:joinBots[$Name] = $process
    return $process
}

function Assert-JoinBotLeft {
    # The client leaves by itself, when asked to or after its stay. A kick is not used to end the
    # join: when the server closes a connection with unread client packets, Windows can drop the
    # disconnect packet before the client reads it.
    param([System.Diagnostics.Process]$Process, [string]$WorkDir, [string]$Name, [int]$Seconds)
    if (-not $Process.WaitForExit($Seconds * 1000)) { throw "The join bot $Name did not leave within $Seconds s." }
    # The overload without a timeout also waits for the redirected output to be written.
    $Process.WaitForExit()
    $text = Get-JoinBotLog $WorkDir $Name
    if ($text -notmatch 'joined the world' -or $text -notmatch 'left after staying') {
        $errPath = Join-Path $WorkDir "bot-$Name.err.log"
        $errors = (Get-Content -LiteralPath $errPath -Tail 20 -ErrorAction SilentlyContinue) -join [Environment]::NewLine
        throw "The join bot $Name did not join and leave normally (exit code $($Process.ExitCode)): $text$([Environment]::NewLine)$errors"
    }
}

function Get-JoinBotLog {
    param([string]$WorkDir, [string]$Name)
    $path = Join-Path $WorkDir "bot-$Name.log"
    return Read-GrowingText $path
}

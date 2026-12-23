# Helpers of the smoke scenarios, dot-sourced by smoke-scenarios.ps1 before the scenario files: RCON, the
# config, the logs of the server and of the join clients, counts, and what a join client is asked to do.
# They use the variables of prod-smoke.ps1, as the scenarios do; the helpers without them are in
# smoke-helpers.ps1. A helper only one scenario file needs stays in that file.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

function Wait-Smoke {
    # Runs $Until every $Milliseconds and returns its answer once it is true. Fails at once when the server
    # stopped, and with $Otherwise, a text or a block that gives it, after $Seconds; without $Otherwise,
    # returns $false then. $Until runs in a scope of its own: what $Otherwise reports goes through a
    # hashtable, as a variable set in $Until is lost.
    param([scriptblock]$Until, [object]$Otherwise, [int]$Seconds = 15, [int]$Milliseconds = 500)
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ($true) {
        # Read before the look, which then sees all that a stopped server wrote.
        $stopped = $script:serverProcess.HasExited
        $answer = & $Until
        if ($answer) { return $answer }
        if ($stopped) { throw "The server stopped during a wait for: $Until" }
        if ((Get-Date) -gt $deadline) {
            if (-not $Otherwise) { return $false }
            if ($Otherwise -is [scriptblock]) { $Otherwise = & $Otherwise }
            throw $Otherwise
        }
        Start-Sleep -Milliseconds $Milliseconds
    }
}

function Invoke-SmokeRcon {
    param([string]$Command, [string]$Pattern)
    $silent = $Loader -eq 'forge' -and $versionSettings.ForgeSilentRcon
    $answer = Invoke-Rcon -Port $RconPort -Password $rconPassword -Command $Command -Retries 30 -SilentWhenEmpty:$silent
    if ($Pattern -and $answer -notmatch $Pattern) { throw "RCON '$Command' answered '$answer', expected /$Pattern/." }
    return $answer
}

function Set-SmokeGameRule {
    param([string]$Rule, [ValidateSet('true', 'false')][string]$Value)
    $name = Get-SmokeGameRule $versionSettings $Rule
    Invoke-SmokeRcon -Command "gamerule $name $Value" -Pattern "$name.* is now set to:? $Value$" | Out-Null
}

function Add-SmokeExpectedError {
    # Declares an error the scene causes on purpose, a pattern of its whole log line: Get-SmokeVerdict
    # wants it in the log of this boot and does not count it as a problem.
    param([string]$Pattern)
    $script:expectedErrors.Add($Pattern)
}

function Get-SmokeConfigPath {
    return Join-Path $serverDir "config/$($modProps['mod_id']).json"
}

function Write-SmokeConfig {
    # Without a byte order mark, which Windows PowerShell 5.1 adds with -Encoding utf8.
    param([string]$Text)
    [System.IO.File]::WriteAllText((Get-SmokeConfigPath), $Text)
}

function Set-SmokeConfig {
    # Writes the config and reloads it: the answer must give the number of its rules, then $Then, a
    # pattern for the end of the line. Returns the answer.
    param([string]$Text, [string]$Then = '')
    Write-SmokeConfig $Text
    $count = @(($Text | ConvertFrom-Json).rules).Count
    $rules = if ($count -eq 1) { '1 rule' } else { "$count rules" }
    return Invoke-SmokeRcon -Command 'chunklimits reload' -Pattern "^\[Chunk Limits\] Config reloaded: $rules\b$Then"
}

function New-SmokeDatapack {
    # Writes a datapack with one file under data/chunklimits_smoke; the game's reload enables a new pack.
    param([string]$Name, [string]$File, [string]$Text)
    $pack = Join-Path $serverDir "smokeworld/datapacks/$Name"
    $path = Join-Path $pack "data/chunklimits_smoke/$File"
    New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $pack 'pack.mcmeta'), (Get-SmokePackMeta $versionSettings $Name))
    [System.IO.File]::WriteAllText($path, $Text)
    Invoke-SmokeRcon -Command 'reload' -Pattern 'Reloading' | Out-Null
}

function Get-SmokeLogOffset {
    return (Get-ServerLogText $serverDir).Length
}

function Get-SmokeDebugLogText {
    # The recount lines are at debug level, so only in debug.log.
    $debug = Join-Path $serverDir 'logs/debug.log'
    if (-not (Test-Path -LiteralPath $debug)) { throw "The server wrote no $debug, where the recount lines go." }
    return [string](Get-Content -LiteralPath $debug -Raw -ErrorAction Stop)
}

function Wait-SmokeLog {
    # Waits for a line of this boot's log after $Offset and returns its match.
    param([string]$Pattern, [int]$Offset, [int]$Seconds = 30)
    Wait-ServerLog -ServerDir $serverDir -Process $script:serverProcess -Pattern $Pattern -Seconds $Seconds -Offset $Offset
    return [regex]::Match((Get-ServerLogText $serverDir).Substring($Offset), $Pattern)
}

function Wait-SmokeHook {
    param([string]$Hook, [int]$Seconds = 60)
    $pattern = "\[$($modProps['mod_id'])\] hook $([regex]::Escape($Hook)) reached"
    try {
        Wait-ServerLog -ServerDir $serverDir -Process $script:serverProcess -Pattern $pattern -Seconds $Seconds
    } catch {
        $botLog = Get-JoinBotLog $serverDir 'SmokeBot'
        if ($botLog) { throw "$($_.Exception.Message) Join bot log:$([Environment]::NewLine)$botLog" }
        throw
    }
    Write-Host "  hook $Hook reached"
}

function Test-SmokeHook {
    # Whether the hook is reached within $Seconds. A server that stops meanwhile still throws.
    param([string]$Hook, [int]$Seconds)
    $pattern = "\[$($modProps['mod_id'])\] hook $([regex]::Escape($Hook)) reached"
    $reached = Wait-Smoke -Seconds $Seconds -Until { (Get-ServerLogText $serverDir) -match $pattern }
    if ($reached) { Write-Host "  hook $Hook reached" }
    return $reached
}

function Assert-SmokeNoDrift {
    # Waits for two recount passes done after $Offset of debug.log, and fails on any with drift.
    param([int]$Offset, [int]$Seconds = 60)
    Wait-Smoke -Seconds $Seconds -Otherwise "Fewer than two recount passes done in $Seconds s." -Until {
        $text = Get-SmokeDebugLogText
        if ($text.Length -lt $Offset) { throw "debug.log is shorter than before the reload ($($text.Length) < $Offset characters): it was rotated or cut." }
        $passes = [regex]::Matches($text.Substring($Offset), 'recount pass done: \d+ chunks, (\d+) with drift')
        foreach ($pass in $passes) {
            if ($pass.Groups[1].Value -ne '0') { throw "A recount pass found drift: $($pass.Value)" }
        }
        $passes.Count -ge 2
    } | Out-Null
}

function Wait-SmokeLoaded {
    # forceload returns before the chunks are loaded; the steps after it need them loaded.
    param([string[]]$Positions, [int]$Seconds = 60)
    foreach ($position in $Positions) {
        Wait-Smoke -Seconds $Seconds -Otherwise "The block at $position is not loaded after $Seconds s." -Until {
            (Invoke-SmokeRcon -Command "execute if loaded $position") -match '^Test passed'
        } | Out-Null
    }
}

function Clear-SmokeWildHoppers {
    # The random world can have hoppers of its own in a loaded chunk, those of a trial chamber (from 1.21)
    # for one. A count started by a reload only finds them once the recount gets to the chunk.
    param([int]$X, [int]$Z)
    foreach ($y in -64, 64, 192) {
        Invoke-SmokeRcon -Command "fill $X $y $Z $($X + 15) $($y + 127) $($Z + 15) minecraft:air replace minecraft:hopper" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    }
}

function Clear-SmokeWildEntities {
    # The entities of the world generation, at any height, in the chunk and up to three chunks around it.
    # -Around first loads the two chunks around it, for a chunk that players load: one generated later
    # brings its animals, which can walk in.
    param([int]$X, [int]$Z, [string[]]$Types = @('minecraft:cow'), [switch]$Around)
    $area = "$($X - 32) $($Z - 32) $($X + 47) $($Z + 47)"
    if ($Around) {
        Invoke-SmokeRcon -Command "forceload add $area" -Pattern '^Marked .+ chunks' | Out-Null
        Wait-SmokeLoaded @(foreach ($dx in -32, 0, 32) { foreach ($dz in -32, 0, 32) { "$($X + $dx) 0 $($Z + $dz)" } })
    }
    foreach ($type in $Types) {
        Invoke-SmokeRcon -Command "kill @e[type=$type,x=$($X - 48),y=-64,z=$($Z - 48),dx=112,dy=400,dz=112]" -Pattern 'Killed|No entity was found' | Out-Null
    }
    # A killed mob counts until its 20-tick death animation ends.
    Start-Sleep -Seconds 2
    if ($Around) { Invoke-SmokeRcon -Command "forceload remove $area" -Pattern '^Unmarked .+ chunks' | Out-Null }
}

function Get-SmokeCount {
    # The count of a rule in the chunk of a block, from /chunklimits here run at that block.
    param([int]$X, [int]$Z, [string]$Rule)
    $answer = Invoke-SmokeRcon -Command "execute positioned $X 200 $Z run chunklimits here"
    $found = [regex]::Match($answer, "(?m)^$Rule (\d+)/\d+")
    if (-not $found.Success) { throw "here at $X $Z has no $Rule line: $answer" }
    return [int]$found.Groups[1].Value
}

function Wait-SmokeCount {
    param([int]$X, [int]$Z, [string]$Rule, [int]$Count, [int]$Seconds = 15)
    $seen = @{}
    Wait-Smoke -Seconds $Seconds -Otherwise { "here at $X $Z gives $Rule $($seen.Last), expected $Count after $Seconds s." } -Until {
        $seen.Last = Get-SmokeCount $X $Z $Rule
        $seen.Last -eq $Count
    } | Out-Null
}

function Assert-SmokeBlock {
    param([int]$X, [int]$Y, [int]$Z, [string]$Block)
    $answer = Invoke-SmokeRcon -Command "execute if block $X $Y $Z $Block" -Pattern '^Test (passed|failed)'
    if ($answer -notmatch '^Test passed') { throw "The block at $X $Y $Z is not $Block." }
}

function Wait-SmokeRefusal {
    # Waits for a refusal line of the rule in the chunk after $Offset.
    param([string]$Rule, [string]$Chunk, [int]$Offset, [string]$What, [int]$Seconds = 20)
    $line = "Refused \d+ $Rule in $([regex]::Escape($Chunk))"
    Wait-Smoke -Seconds $Seconds -Otherwise "No refusal of $What in $Seconds s." -Until {
        (Get-ServerLogText $serverDir).Substring($Offset) -match $line
    } | Out-Null
}

function Get-SmokeProtocolId {
    # The protocol id the join bot logs for an entity type, an item or a block (default state).
    param([ValidateSet('entity', 'item', 'block')][string]$Kind, [string]$Id)
    $answer = Invoke-SmokeRcon -Command "cqtest id $Kind $Id" -Pattern "^$Kind $([regex]::Escape($Id)) \d+$"
    return [int]($answer -split ' ')[-1]
}

function Wait-JoinBotLog {
    param([string]$Pattern, [int]$Seconds = 30, [string]$Name = 'SmokeBot')
    $process = $script:joinBots[$Name]
    Wait-Smoke -Seconds $Seconds -Milliseconds 250 -Otherwise "The join bot log of $Name has no '$Pattern' after $Seconds s." -Until {
        # Read before the log: once WaitForExit returns, a client that left has written all of it.
        $exited = $process -and $process.HasExited
        if ($exited) { $process.WaitForExit() }
        if ((Get-JoinBotLog $serverDir $Name) -match $Pattern) { return $true }
        if ($exited) {
            $errors = (Get-Content -LiteralPath (Join-Path $serverDir "bot-$Name.err.log") -Tail 20 -ErrorAction SilentlyContinue) -join [Environment]::NewLine
            throw "The join bot $Name stopped (exit code $($process.ExitCode)) before its log had '$Pattern': $(Get-JoinBotLog $serverDir $Name)$([Environment]::NewLine)$errors"
        }
    } | Out-Null
}

function Wait-JoinBotSettled {
    # After a teleport the client reports its position at once. When that report reaches the server
    # before its next tick, the server measures the move from the position of its last tick, finds
    # it too quick and sends the player back with a new teleport; until the client confirms it, the
    # server ignores the use of an item on a block. Settled: no new teleport for one second.
    param([int]$Seconds = 10, [string]$Name = 'SmokeBot')
    $seen = @{ Teleports = -1 }
    Wait-Smoke -Seconds $Seconds -Milliseconds 1000 -Otherwise "The join bot $Name was still being teleported after $Seconds s." -Until {
        $before = $seen.Teleports
        $seen.Teleports = ([regex]::Matches((Get-JoinBotLog $serverDir $Name), '(?m)^\[join-bot\] at ')).Count
        $seen.Teleports -eq $before
    } | Out-Null
}

function Invoke-SmokeBotCommand {
    # Runs a command as the player, through RCON: the player's position and '@s', the console's
    # output and permission level.
    param([string]$Name, [string]$Command, [string]$Pattern)
    return Invoke-SmokeRcon -Command "execute as $Name at @s run $Command" -Pattern $Pattern
}

function Wait-SmokeBotLine {
    # What the server sent reaches the log of the client a little after the server's own answers.
    param([int]$Offset, [string]$Pattern, [string]$Otherwise, [string]$Name = 'PlainBot', [int]$Seconds = 15)
    Wait-Smoke -Seconds $Seconds -Milliseconds 250 -Otherwise $Otherwise -Until {
        (Get-JoinBotLog $serverDir $Name).Substring($Offset) -match $Pattern
    } | Out-Null
}

function Move-SmokeBot {
    # Teleports a client and waits until the server accepts its item uses again; the position as the
    # client logs it, one decimal each. The yaw sets the way it faces: 0 south, -90 east.
    param([string]$Name, [string]$Position, [int]$Yaw = 0)
    $botOffset = (Get-JoinBotLog $serverDir $Name).Length
    Invoke-SmokeRcon -Command "tp $Name $Position $Yaw 0" -Pattern 'Teleported' | Out-Null
    $at = "at {0} {1} {2}" -f (($Position -split ' ') | ForEach-Object { [regex]::Escape("$_") })
    Wait-SmokeBotLine -Name $Name -Offset $botOffset -Pattern $at -Seconds 30 -Otherwise "The join bot $Name was not teleported to $Position in 30 s."
    Wait-JoinBotSettled -Name $Name
}

function Send-SmokeBotUse {
    param([string]$Name, [int]$X, [int]$Y, [int]$Z)
    Invoke-SmokeRcon -Command "tellraw $Name `"joinbot:use-item-on $X $Y $Z`"" -Pattern '^$' | Out-Null
}

function Send-SmokeBotUseOnEntity {
    # Uses the item in the client's hand on an entity it was told of after $Offset of its log, found by its
    # type and where it was added ("x y z", one decimal each).
    param([string]$Name, [int]$Offset, [string]$Type, [string]$At)
    $typeId = Get-SmokeProtocolId -Kind entity -Id $Type
    $pattern = "(?m)entity add (\d+) type $typeId at $([regex]::Escape($At))\r?$"
    $entity = Wait-Smoke -Milliseconds 250 -Otherwise "$Name was told of no $Type at $At in 15 s." -Until {
        $found = [regex]::Match((Get-JoinBotLog $serverDir $Name).Substring($Offset), $pattern)
        if ($found.Success) { $found }
    }
    Invoke-SmokeRcon -Command "tellraw $Name `"joinbot:use-item-on-entity $($entity.Groups[1].Value)`"" -Pattern '^$' | Out-Null
}

function Assert-SmokeHolds {
    # clear with a count of 0 only counts the items.
    param([string]$Name, [string]$Item, [int]$Count)
    $answer = Invoke-SmokeRcon -Command "clear $Name $Item 0"
    if ($answer -notmatch "Found $Count matching item") { throw "$Name does not hold $Count $Item`: $answer" }
}

function Send-SmokeBotRun {
    # The client runs the command as the player, with the player's own permissions.
    param([string]$Name, [string]$Command)
    Invoke-SmokeRcon -Command "tellraw $Name `"joinbot:run $Command`"" -Pattern '^$' | Out-Null
}

function Assert-SmokeAlertCount {
    param([string]$Name, [int]$Id, [int]$Count)
    $found = ([regex]::Matches((Get-JoinBotLog $serverDir $Name), "chat: \[Chunk Limits\] #$Id ")).Count
    if ($found -ne $Count) { throw "$Name got $found alert line(s) for incident #$Id, expected $Count." }
}

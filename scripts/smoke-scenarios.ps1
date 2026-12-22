# Scenarios of the production-JAR smoke test, dot-sourced by prod-smoke.ps1 after common.ps1 and
# smoke-helpers.ps1. They use its variables ($band, $versionSettings, $modProps, $serverDir, $ServerPort, $RconPort,
# $rconPassword) and run over one boot, with the hook trace on (-Dchunklimits.hookTrace=true):
#   - /chunklimits answers the mod version over RCON;
#   - the headless join client, a vanilla client without the mod, joins, uses a spawn egg and a
#     block on a block under it, and leaves;
#   - the test harness works: the join client logs chat click and hover events, the action bar,
#     block and slot updates, entities added and removed, and the output of a command it runs;
#     a command run through RCON 'execute as' runs as that player;
#   - every game hook of the mod logs that it was reached: block change, chunk load and unload,
#     entity add from each source, entity chunk change, entity removal, block placement by a
#     dispenser. The trace logs each hook once per boot, so a wait proves that the hook was
#     reached during the boot, not that this step reached it.
# Then the limit scenarios of smoke-limits.ps1, the action scenarios of smoke-actions.ps1 and
# smoke-spawns.ps1, the removal scenarios of smoke-removals.ps1 and the marker scenarios of
# smoke-markers.ps1, and a second boot with a broken config file. From 1.21.2 the server of that boot
# is paused, as it is empty: the commands still answer, and the mod's own clock stops with the levels.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

. (Join-Path $PSScriptRoot 'smoke-limits.ps1')
. (Join-Path $PSScriptRoot 'smoke-actions.ps1')
. (Join-Path $PSScriptRoot 'smoke-spawns.ps1')
. (Join-Path $PSScriptRoot 'smoke-removals.ps1')
. (Join-Path $PSScriptRoot 'smoke-markers.ps1')

function Get-SmokeServerProperties {
    # Operators get level 2, the staff level: /chunklimits reload, at level 3, stays refused to them.
    # Command blocks, minecarts included, run only when enabled.
    return @('op-permission-level=2', 'enable-command-block=true')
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
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-ServerLogText $serverDir) -notmatch $pattern) {
        if ($script:serverProcess.HasExited) { throw "The server stopped while waiting for the hook $Hook." }
        if ((Get-Date) -gt $deadline) { return $false }
        Start-Sleep -Milliseconds 500
    }
    Write-Host "  hook $Hook reached"
    return $true
}

function Wait-SmokeLoaded {
    # forceload returns before the chunks are loaded; the steps after it need them loaded.
    param([string[]]$Positions, [int]$Seconds = 60)
    $deadline = (Get-Date).AddSeconds($Seconds)
    foreach ($position in $Positions) {
        while ((Invoke-SmokeRcon -Command "execute if loaded $position") -notmatch '^Test passed') {
            if ((Get-Date) -gt $deadline) { throw "The block at $position is not loaded after $Seconds s." }
            Start-Sleep -Milliseconds 500
        }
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

function Wait-JoinBotLog {
    param([string]$Pattern, [int]$Seconds = 30, [string]$Name = 'SmokeBot')
    $deadline = (Get-Date).AddSeconds($Seconds)
    $process = $script:joinBots[$Name]
    while ($true) {
        # Read before the log: once WaitForExit returns, a client that left has written all of it.
        $exited = $process -and $process.HasExited
        if ($exited) { $process.WaitForExit() }
        if ((Get-JoinBotLog $serverDir $Name) -match $Pattern) { return }
        if ($exited) {
            $errors = (Get-Content -LiteralPath (Join-Path $serverDir "bot-$Name.err.log") -Tail 20 -ErrorAction SilentlyContinue) -join [Environment]::NewLine
            throw "The join bot $Name stopped (exit code $($process.ExitCode)) before its log had '$Pattern': $(Get-JoinBotLog $serverDir $Name)$([Environment]::NewLine)$errors"
        }
        if ((Get-Date) -gt $deadline) { throw "The join bot log of $Name has no '$Pattern' after $Seconds s." }
        Start-Sleep -Milliseconds 250
    }
}

function Wait-JoinBotSettled {
    # After a teleport the client reports its position at once. When that report reaches the server
    # before its next tick, the server measures the move from the position of its last tick, finds
    # it too quick and sends the player back with a new teleport; until the client confirms it, the
    # server ignores the use of an item on a block. Settled: no new teleport for one second.
    param([int]$Seconds = 10, [string]$Name = 'SmokeBot')
    $deadline = (Get-Date).AddSeconds($Seconds)
    $teleports = -1
    while ($true) {
        $count = ([regex]::Matches((Get-JoinBotLog $serverDir $Name), '(?m)^\[join-bot\] at ')).Count
        if ($count -eq $teleports) { return }
        if ((Get-Date) -gt $deadline) { throw "The join bot $Name was still being teleported after $Seconds s." }
        $teleports = $count
        Start-Sleep -Seconds 1
    }
}

function Invoke-SmokeBotCommand {
    # Runs a command as the player, through RCON: the player's position and '@s', the console's
    # output and permission level.
    param([string]$Name, [string]$Command, [string]$Pattern)
    return Invoke-SmokeRcon -Command "execute as $Name at @s run $Command" -Pattern $Pattern
}

function Get-SmokeProtocolId {
    # The protocol id the join bot logs for an entity type, an item or a block (default state).
    param([ValidateSet('entity', 'item', 'block')][string]$Kind, [string]$Id)
    $answer = Invoke-SmokeRcon -Command "cqtest id $Kind $Id" -Pattern "^$Kind $([regex]::Escape($Id)) \d+$"
    return [int]($answer -split ' ')[-1]
}

function Invoke-SmokeHarness {
    # The join client stands on a stone block at y 249, with its chunk loaded.
    param([string]$Name)
    $hopperState = Get-SmokeProtocolId -Kind block -Id 'minecraft:hopper'
    $hopperItem = Get-SmokeProtocolId -Kind item -Id 'minecraft:hopper'
    $displayType = Get-SmokeProtocolId -Kind entity -Id 'minecraft:block_display'

    $events = if ($versionSettings.Nbt1215) {
        '"click_event":{"action":"run_command","command":"/cqtest"},"hover_event":{"action":"show_text","value":"Hover text"}'
    } else {
        '"clickEvent":{"action":"run_command","value":"/cqtest"},"hoverEvent":{"action":"show_text","contents":"Hover text"}'
    }
    $message = "{`"text`":`"Harness `",`"extra`":[{`"text`":`"[Run]`",$events}]}"
    Invoke-SmokeRcon -Command "tellraw $Name $message" -Pattern '^$' | Out-Null
    Wait-JoinBotLog -Pattern 'chat: Harness \[Run\]'
    Wait-JoinBotLog -Pattern 'chat click: run_command /cqtest'
    Wait-JoinBotLog -Pattern 'chat hover: Hover text'
    Invoke-SmokeRcon -Command "cqtest actionbar $Name Overlay text" -Pattern "^actionbar sent to $Name$" | Out-Null
    Wait-JoinBotLog -Pattern 'actionbar: Overlay text'
    Invoke-SmokeRcon -Command "title $Name actionbar `"Title text`"" -Pattern 'actionbar' | Out-Null
    Wait-JoinBotLog -Pattern 'actionbar: Title text'

    # One block, then four in one section in one tick (one section update packet).
    Invoke-SmokeBotCommand -Name $Name -Command 'setblock ~2 ~-1 ~ minecraft:hopper' -Pattern 'Changed the block' | Out-Null
    Wait-JoinBotLog -Pattern "block -?\d+ 249 -?\d+ state $hopperState\b"
    $position = [regex]::Match((Get-JoinBotLog $serverDir $Name), 'at (-?\d+)\.\d 250\.0 (-?\d+)\.\d')
    $x0 = [Math]::Floor([int]$position.Groups[1].Value / 16) * 16
    $z0 = [Math]::Floor([int]$position.Groups[2].Value / 16) * 16
    Invoke-SmokeRcon -Command "fill $x0 246 $z0 $($x0 + 3) 246 $z0 minecraft:hopper" -Pattern 'Successfully filled 4' | Out-Null
    foreach ($dx in 0..3) { Wait-JoinBotLog -Pattern "block $($x0 + $dx) 246 $z0 state $hopperState\b" }

    Invoke-SmokeRcon -Command "give $Name minecraft:hopper 5" -Pattern 'Gave 5' | Out-Null
    Wait-JoinBotLog -Pattern "slot container 0 slot \d+ item $hopperItem count 5"

    Invoke-SmokeBotCommand -Name $Name -Command 'summon minecraft:block_display ~ ~ ~ {Tags:["cq_harness"]}' -Pattern 'Summoned' | Out-Null
    Wait-JoinBotLog -Pattern "entity add \d+ type $displayType at"
    $entityId = [regex]::Match((Get-JoinBotLog $serverDir $Name), "entity add (\d+) type $displayType at").Groups[1].Value
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_harness]' -Pattern 'Killed' | Out-Null
    Wait-JoinBotLog -Pattern "entity remove( \d+)* $entityId\b"

    Invoke-SmokeBotCommand -Name $Name -Command 'cqtest actionbar @s Run as the player' -Pattern "^actionbar sent to $Name$" | Out-Null
    Wait-JoinBotLog -Pattern 'actionbar: Run as the player'
    Invoke-SmokeRcon -Command "op $Name" -Pattern 'Made' | Out-Null
    Invoke-SmokeRcon -Command "tellraw $Name `"joinbot:run cqtest id item minecraft:hopper`"" -Pattern '^$' | Out-Null
    Wait-JoinBotLog -Pattern "chat: item minecraft:hopper $hopperItem"
    Invoke-SmokeRcon -Command "deop $Name" -Pattern 'Made' | Out-Null
    Write-Host '  the test harness logged chat events, the action bar, blocks, slots, entities and command output'
}

function Invoke-SmokeJoin {
    # The client stands on a stone block high in the air, uses a spawn egg on it, then a stone
    # block, and leaves by itself when asked to.
    param([string]$JavaExe)
    Install-JoinBotClasses -JavaExe $JavaExe -Destination (Join-Path $serverDir 'join-bot')
    $offset = (Get-ServerLogText $serverDir).Length
    $bot = Start-JoinBotProcess -JavaExe $JavaExe -ClassDir 'join-bot' -WorkDir $serverDir -Port $ServerPort `
        -Protocol $versionSettings.Protocol -Name 'SmokeBot' -StaySeconds 45 -ViewDistance 4
    try {
        Wait-ServerLog -ServerDir $serverDir -Process $script:serverProcess -Pattern 'SmokeBot\[[^\]]*\] logged in' -Seconds 120 -Offset $offset
        Invoke-SmokeRcon -Command 'execute at SmokeBot run tp SmokeBot ~ 250 ~' -Pattern 'Teleported' | Out-Null
        Wait-JoinBotLog -Pattern 'at -?\d+\.\d -?250\.0 -?\d+\.\d'
        Wait-JoinBotSettled
        Invoke-SmokeRcon -Command 'execute at SmokeBot run setblock ~ ~-1 ~ minecraft:stone' -Pattern 'Changed the block' | Out-Null
        Invoke-SmokeRcon -Command 'give SmokeBot minecraft:cow_spawn_egg' -Pattern 'Gave 1' | Out-Null
        Invoke-SmokeRcon -Command 'tellraw SmokeBot "joinbot:use-item-below"' -Pattern '^$' | Out-Null
        Wait-SmokeHook 'spawn-egg-use'
        Invoke-SmokeRcon -Command 'give SmokeBot minecraft:stone' -Pattern 'Gave 1' | Out-Null
        Invoke-SmokeRcon -Command 'tellraw SmokeBot "joinbot:use-item-below"' -Pattern '^$' | Out-Null
        Wait-SmokeHook 'block-item-place:player'
        Invoke-SmokeHarness -Name 'SmokeBot'
        Invoke-SmokeRcon -Command 'tellraw SmokeBot "joinbot:leave"' -Pattern '^$' | Out-Null
        Assert-JoinBotLeft -Process $bot -WorkDir $serverDir -Name 'SmokeBot' -Seconds 60
        Wait-ServerLog -ServerDir $serverDir -Process $script:serverProcess -Pattern 'SmokeBot lost connection' -Seconds 30 -Offset $offset
        Write-Host '  a vanilla client without the mod joined, used items and left normally'
    } finally {
        Stop-ProcessTree $bot
    }
}

function Wait-SmokeWorldGeneration {
    # The biomes and structures made so far may hold no animal nor minecart, above all from 1.21.9 on, whose
    # servers load no spawn area: more land is generated until one has some.
    for ($z = 5000; $true; $z += 1000) {
        if (Test-SmokeHook 'entity-add:world-generation' -Seconds 5) { return }
        if ($z -gt 14000) { throw "World generation added no entity in the land up to z $z." }
        $land = "4000 $z 4239 $($z + 239)"
        Write-Host "  no entity from world generation yet, generating $land"
        Invoke-SmokeRcon -Command "forceload add $land" -Pattern '^Marked .+ chunks' | Out-Null
        Wait-SmokeLoaded @("4000 200 $z", "4239 200 $($z + 239)")
        Invoke-SmokeRcon -Command "forceload remove $land" -Pattern '^Unmarked .+ chunks' | Out-Null
    }
}

function Invoke-SmokeWorldHooks {
    # A far area no player is near: generated, loaded, changed, unloaded and loaded again from disk.
    $area = '4000 4000 4095 4095'
    $areaBlocks = @('4000 200 4000', '4095 200 4095', '4040 200 4008')
    Invoke-SmokeRcon -Command "forceload add $area" -Pattern '^Marked .+ chunks' | Out-Null
    Wait-SmokeLoaded $areaBlocks
    Wait-SmokeHook 'chunk-load'
    Wait-SmokeWorldGeneration
    # A mountain may reach that height.
    Invoke-SmokeRcon -Command 'fill 4000 200 4000 4047 208 4031 minecraft:air' -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4008 200 4008 minecraft:stone' -Pattern 'Changed the block' | Out-Null
    Wait-SmokeHook 'block-change'

    Invoke-SmokeRcon -Command 'summon minecraft:cow 4008 201 4008 {NoAI:1b,Tags:["cq_move"]}' -Pattern 'Summoned' | Out-Null
    Wait-SmokeHook 'entity-add:new'
    Invoke-SmokeRcon -Command 'tp @e[tag=cq_move] 4040 201 4008' -Pattern 'Teleported' | Out-Null
    Wait-SmokeHook 'entity-chunk-change'
    Invoke-SmokeRcon -Command 'execute as @e[tag=cq_move] in minecraft:the_nether run tp @s 0 100 0' -Pattern 'Teleported' | Out-Null
    Wait-SmokeHook 'entity-add:teleport'
    Wait-SmokeHook 'entity-remove:changed_dimension'

    Invoke-SmokeRcon -Command 'summon minecraft:cow 4012 201 4012 {NoAI:1b,Tags:["cq_kill"]}' -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_kill]' -Pattern 'Killed' | Out-Null
    Wait-SmokeHook 'entity-remove:killed'

    Invoke-SmokeRcon -Command 'setblock 4016 200 4016 minecraft:dispenser[facing=up]' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'item replace block 4016 200 4016 container.0 with minecraft:shulker_box' -Pattern '^Replaced (a|1) slot' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4017 200 4016 minecraft:redstone_block' -Pattern 'Changed the block' | Out-Null
    Wait-SmokeHook 'block-item-place:no-player'

    Invoke-SmokeRcon -Command 'summon minecraft:cow 4020 201 4020 {NoAI:1b,PersistenceRequired:1b}' -Pattern 'Summoned' | Out-Null
    # A hook is logged once, and the chunks around the client that left may have unloaded already: the
    # log does not say when this area has. The cow only comes from disk once it has, so try again with
    # more time.
    for ($attempt = 1; $true; $attempt++) {
        Invoke-SmokeRcon -Command "forceload remove $area" -Pattern '^Unmarked .+ chunks' | Out-Null
        Wait-SmokeHook 'chunk-unload'
        Wait-SmokeHook 'entity-remove:unloaded_to_chunk'
        Start-Sleep -Seconds (5 * ($attempt - 1))
        Invoke-SmokeRcon -Command "forceload add $area" -Pattern '^Marked .+ chunks' | Out-Null
        Wait-SmokeLoaded $areaBlocks
        if (Test-SmokeHook 'entity-add:disk' -Seconds 5) { break }
        if ($attempt -eq 4) { throw 'The entities came back from disk without reaching their hook, in 4 attempts.' }
    }
}

function Set-SmokePauseWhenEmpty {
    # server.properties for the next boot; versions before 1.21.2 ignore the setting.
    param([int]$Seconds)
    $path = Join-Path $serverDir 'server.properties'
    $lines = @(Get-Content -LiteralPath $path) -replace '^pause-when-empty-seconds=.*', "pause-when-empty-seconds=$Seconds"
    Set-Content -LiteralPath $path -Encoding ascii -Value $lines
}

function Invoke-SmokePausedServer {
    # An incident over for longer than closeAfterSeconds stays open while the empty server is paused,
    # and closes once the server runs again: a sprint wakes it without a player, also to load the chunk.
    Set-SmokeConfig '{"incidents": {"closeAfterSeconds": 1}, "rules": [{"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hopper"], "limit": 2}]}' | Out-Null
    Invoke-SmokeRcon -Command 'forceload add 4480 4480' -Pattern '^Marked chunk' | Out-Null
    Invoke-SmokeRcon -Command 'tick sprint 1d' -Pattern 'sprint' | Out-Null
    Wait-SmokeLoaded @('4480 200 4480')
    Clear-SmokeWildHoppers -X 4480 -Z 4480
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'tick sprint stop' | Out-Null
    Wait-SmokeLog -Offset $offset -Pattern 'Server empty for 1 seconds, pausing' | Out-Null
    Invoke-SmokeRcon -Command 'fill 4482 200 4482 4484 200 4482 minecraft:hopper' -Pattern 'Successfully filled' | Out-Null
    Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #\d+ hoppers 3/2 at minecraft:overworld \d+ 200 4482, chunk 280 280' | Out-Null
    Invoke-SmokeRcon -Command 'fill 4482 200 4482 4484 200 4482 minecraft:air' -Pattern 'Successfully filled' | Out-Null
    $closed = '\[Chunk Limits\] #\d+ hoppers closed at 0/2 in minecraft:overworld chunk 280 280'
    Start-Sleep -Seconds 4
    if ((Get-ServerLogText $serverDir).Substring($offset) -match $closed) { throw 'The incident closed while the server was paused.' }
    Invoke-SmokeRcon -Command 'tick sprint 60' -Pattern 'sprint' | Out-Null
    Wait-SmokeLog -Offset $offset -Pattern $closed | Out-Null
    Invoke-SmokeRcon -Command 'forceload remove 4480 4480' -Pattern '^Unmarked chunk' | Out-Null
    Write-Host '  an incident that was over stayed open while the empty server was paused, and closed once it ran again'
}

function Invoke-SmokeScenarios {
    param([string]$JavaExe, [string[]]$LaunchArgs)

    $traceArgs = @("-D$($modProps['mod_id']).hookTrace=true") + $LaunchArgs
    Invoke-Server -JavaExe $JavaExe -LaunchArgs $traceArgs -Boot 'boot 1: command, join, hooks and limits' -WhileRunning {
        $expected = [regex]::Escape("$($modProps['mod_name']) $($modProps['mod_version'])")
        Invoke-SmokeRcon -Command $modProps['mod_id'] -Pattern "^$expected$" | Out-Null
        New-SmokeCowFunction
        Invoke-SmokeJoin -JavaExe $JavaExe
        Invoke-SmokeWorldHooks
        Invoke-SmokeLimits -JavaExe $JavaExe
    } | Out-Null
    Set-SmokePauseWhenEmpty 1
    Invoke-SmokeBrokenConfig -JavaExe $JavaExe -LaunchArgs $LaunchArgs
}

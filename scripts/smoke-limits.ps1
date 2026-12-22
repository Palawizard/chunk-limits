# Limit scenarios of the production-JAR smoke test, dot-sourced by smoke-scenarios.ps1 with the
# same variables. Boot 1 runs Invoke-SmokeLimits after the hook scenarios, on the config file the
# mod wrote at startup (the starter rules), with two join clients: StaffBot (op level 2) and
# PlainBot (no op):
#   - the config file written at startup holds the starter rules;
#   - 49 hoppers open a starter-rule incident: StaffBot gets the alert line with its copy,
#     teleport and show clicks, PlainBot gets nothing and is refused /chunklimits tp, and StaffBot is refused reload
#     (operators have level 2 on the smoke server, reload needs 3);
#   - as StaffBot: tp to the incident, the same tp while asleep in a bed, here, alerts off (a new incident sends nothing) and on, top
#     with its buttons (the vanilla teleport on the surface); over RCON: status, list, top with three chunks in order;
#   - reload to the smoke rules (hoppers 4, cows 2, two entity rules with a high limit, short timers): the 3 cows counted before it
#     are counted again at once, open an incident on one of them and close it when one is killed
#     right after (and the recount passes find no drift),
#     the recount opens an incident on the first hopper of a chunk at 30, and the starter
#     incident closes once its hoppers are broken; in the far area: hoppers
#     filled, kept over an unload and a load with one alert, broken while the game is frozen
#     (no close; from 1.20.3, which has /tick freeze) and closed once it runs again; cows summoned,
#     moved across a chunk border and killed; a named cow not counted, and a cow named after it
#     was counted left out by the next recount; three cows on a lead (no incident), a tamed
#     wolf, an item, an orb and an arrow not counted, the vex of an evoker counted, the cows counted once their lead breaks; a
#     mob ridden by PlainBot left out by the recount and counted again once it gets off; a command
#     block minecart runs chunklimits status and is refused chunklimits reload.
# Boot 2, Invoke-SmokeBrokenConfig: a config file with an error: status says the defaults are in
# use, reload keeps them and status then says so too, and the file is left as it was; then a
# config with unknown ids and tags, which reload and status name, and a datapack reload that
# defines one of the tags, which leaves the list until the pack is disabled. On Fabric, this boot
# has the permission API of the permission mods.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

$smokeRules = @'
{
  "alerts": {"cooldownSeconds": 0, "maxLinesPerMinute": 1000},
  "incidents": {"closeAfterSeconds": 1},
  "recount": {"seconds": 2},
  "rules": [
    {"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hopper"], "limit": 4},
    {"name": "cows", "kind": "entities", "targets": ["minecraft:cow"], "limit": 2},
    {"name": "loose", "kind": "entities", "targets": ["minecraft:wolf", "minecraft:vex", "minecraft:item", "minecraft:experience_orb", "minecraft:arrow"], "limit": 50},
    {"name": "striders", "kind": "entities", "targets": ["minecraft:strider"], "limit": 50}
  ]
}
'@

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

function Assert-SmokeNoDrift {
    # Waits for two recount passes done after $Offset of debug.log, and fails on any with drift.
    param([int]$Offset, [int]$Seconds = 60)
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ($true) {
        $text = Get-SmokeDebugLogText
        if ($text.Length -lt $Offset) { throw "debug.log is shorter than before the reload ($($text.Length) < $Offset characters): it was rotated or cut." }
        $passes = [regex]::Matches($text.Substring($Offset), 'recount pass done: \d+ chunks, (\d+) with drift')
        foreach ($pass in $passes) {
            if ($pass.Groups[1].Value -ne '0') { throw "A recount pass found drift: $($pass.Value)" }
        }
        if ($passes.Count -ge 2) { return }
        if ($script:serverProcess.HasExited) { throw 'The server stopped while waiting for two recount passes.' }
        if ((Get-Date) -gt $deadline) { throw "Fewer than two recount passes done in $Seconds s." }
        Start-Sleep -Milliseconds 500
    }
}

function Wait-SmokeLog {
    # Waits for a line of this boot's log after $Offset and returns its match.
    param([string]$Pattern, [int]$Offset, [int]$Seconds = 30)
    Wait-ServerLog -ServerDir $serverDir -Process $script:serverProcess -Pattern $Pattern -Seconds $Seconds -Offset $Offset
    return [regex]::Match((Get-ServerLogText $serverDir).Substring($Offset), $Pattern)
}

function Send-SmokeBotRun {
    # The client runs the command as the player, with the player's own permissions.
    param([string]$Name, [string]$Command)
    Invoke-SmokeRcon -Command "tellraw $Name `"joinbot:run $Command`"" -Pattern '^$' | Out-Null
}

function Get-SmokeCount {
    # The count of a rule in the chunk of a block, from /chunklimits here run at that block.
    param([int]$X, [int]$Z, [string]$Rule)
    $answer = Invoke-SmokeRcon -Command "execute positioned $X 200 $Z run chunklimits here"
    $found = [regex]::Match($answer, "(?m)^$Rule (\d+)/\d+")
    if (-not $found.Success) { throw "here at $X $Z has no $Rule line: $answer" }
    return [int]$found.Groups[1].Value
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

function Wait-SmokeCount {
    param([int]$X, [int]$Z, [string]$Rule, [int]$Count, [int]$Seconds = 15)
    $deadline = (Get-Date).AddSeconds($Seconds)
    while (($last = Get-SmokeCount $X $Z $Rule) -ne $Count) {
        if ((Get-Date) -gt $deadline) { throw "here at $X $Z gives $Rule $last, expected $Count after $Seconds s." }
        Start-Sleep -Milliseconds 500
    }
}

function Assert-SmokeAlertCount {
    param([string]$Name, [int]$Id, [int]$Count)
    $found = ([regex]::Matches((Get-JoinBotLog $serverDir $Name), "chat: \[Chunk Limits\] #$Id ")).Count
    if ($found -ne $Count) { throw "$Name got $found alert line(s) for incident #$Id, expected $Count." }
}

function Wait-SmokeSleep {
    # A player has this tag in its data only while it lies in a bed. $Retry runs before each look.
    param([bool]$Asleep, [string]$What, [scriptblock]$Retry = {})
    $tag = if ($versionSettings.Nbt1215) { 'sleeping_pos' } else { 'SleepingX' }
    $deadline = (Get-Date).AddSeconds(15)
    while ($true) {
        & $Retry
        Start-Sleep -Milliseconds 500
        if (((Invoke-SmokeRcon -Command "data get entity StaffBot $tag") -match 'has the following entity data') -eq $Asleep) { return }
        if ((Get-Date) -gt $deadline) { throw "$What after 15 s." }
    }
}

function Invoke-SmokeSleepingTeleport {
    # StaffBot lies down in a bed on a platform 9 blocks above the incident and teleports there: it
    # must wake up first, or the game would put it back beside the bed, and land facing the way it did
    # before. Waking up turns a player to the bed, here 90 degrees.
    param([int]$Id, [int]$X, [int]$Y, [int]$Z)
    $bedX = $X + 1
    $bedY = $Y + 9
    Invoke-SmokeRcon -Command 'time set midnight' -Pattern '^Set ' | Out-Null
    Invoke-SmokeRcon -Command "fill $($X - 1) $($bedY - 1) $($Z - 1) $($X + 2) $($bedY - 1) $($Z + 2) minecraft:stone" -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command "setblock $bedX $bedY $Z minecraft:red_bed[part=foot,facing=south]" -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command "setblock $bedX $bedY $($Z + 1) minecraft:red_bed[part=head,facing=south]" -Pattern 'Changed the block' | Out-Null
    $beside = [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.0} {1:0.0} {2:0.0}', $X + 0.5, $bedY, $Z + 0.5)
    Move-SmokeBot -Name 'StaffBot' -Position $beside -Yaw 45
    # The bed refuses until the server's next tick makes it night.
    Wait-SmokeSleep -Asleep $true -What 'StaffBot did not lie down in the bed' -Retry {
        Invoke-SmokeRcon -Command "tellraw StaffBot `"joinbot:use-item-on $bedX $bedY $Z`"" -Pattern '^$' | Out-Null
    }
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits tp $Id"
    Wait-SmokeSleep -Asleep $false -What 'StaffBot still slept after tp'
    $at = [string]::Format([Globalization.CultureInfo]::InvariantCulture, '[{0:0.0}d, {1:0.0}d, {2:0.0}d]', $X + 0.5, $Y, $Z + 0.5)
    Invoke-SmokeRcon -Command 'data get entity StaffBot Pos' -Pattern ([regex]::Escape($at)) | Out-Null
    Invoke-SmokeRcon -Command 'data get entity StaffBot Rotation' -Pattern ([regex]::Escape('[45.0f, 0.0f]')) | Out-Null
    Start-Sleep -Seconds 1
    Invoke-SmokeRcon -Command 'data get entity StaffBot Pos' -Pattern ([regex]::Escape($at)) | Out-Null
    Invoke-SmokeRcon -Command "fill $($X - 1) $($bedY - 1) $($Z - 1) $($X + 2) $bedY $($Z + 2) minecraft:air" -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command 'time set day' -Pattern '^Set ' | Out-Null
    Write-Host '  a staff member asleep in a bed was woken up by tp, and stayed at the incident facing the same way'
}

function Invoke-SmokeStarterRules {
    # The two clients stand where they joined; 49 hoppers in a loaded chunk two chunks east.
    $config = Get-Content -LiteralPath (Get-SmokeConfigPath) -Raw
    if ($config -notmatch '"farm-animals"' -or $config -notmatch '"limit": 48') { throw "The config written at startup has no starter rules: $config" }
    $position = Invoke-SmokeRcon -Command 'data get entity StaffBot Pos' -Pattern 'entity data'
    $coordinates = [regex]::Match($position, '\[(-?[\d.]+)d, (-?[\d.]+)d, (-?[\d.]+)d\]')
    if (-not $coordinates.Success) { throw "No position in the answer: $position" }
    $x0 = ([Math]::Floor([double]::Parse($coordinates.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture) / 16) + 2) * 16
    $z0 = [Math]::Floor([double]::Parse($coordinates.Groups[3].Value, [Globalization.CultureInfo]::InvariantCulture) / 16) * 16

    # The random world may have hoppers of its own in the chunks whose counts are checked below, those of
    # a trial chamber for one. A fill takes 32768 blocks at most.
    for ($y = -64; $y -lt 104; $y += 21) {
        Invoke-SmokeRcon -Command "fill $x0 $y $($z0 - 16) $($x0 + 31) $($y + 20) $($z0 + 31) minecraft:air replace minecraft:hopper" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    }

    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command "fill $x0 230 $z0 $($x0 + 6) 230 $($z0 + 6) minecraft:hopper" -Pattern 'Successfully filled 49' | Out-Null
    $opened = Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) hoppers 49/48 at minecraft:overworld (-?\d+) 230 (-?\d+),'
    $id = [int]$opened.Groups[1].Value
    $ix = [int]$opened.Groups[2].Value
    $iz = [int]$opened.Groups[3].Value
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat: \[Chunk Limits\] #$id hoppers 49/48 at minecraft:overworld $ix 230 $iz \[Teleport\] \[Show\]"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat click: copy_to_clipboard $ix 230 $iz\b"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat click: run_command /chunklimits tp $id\b"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat click: run_command /chunklimits show $id\b"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern 'Over the limit: hoppers 49/48'
    Start-Sleep -Seconds 1
    if ((Get-JoinBotLog $serverDir 'PlainBot') -match 'Chunk Limits') { throw 'PlainBot, without op, got an alert line.' }
    Send-SmokeBotRun -Name 'PlainBot' -Command "chunklimits tp $id"
    Wait-JoinBotLog -Name 'PlainBot' -Pattern 'chat: .*command\.unknown'
    Invoke-SmokeRcon -Command 'cqtest asfake chunklimits status' -Pattern '^asfake refused$' | Out-Null
    # Each line of an answer stays on its own line, and so do two answers to one command.
    Invoke-SmokeRcon -Command 'execute as @a at @s run chunklimits here' -Pattern '(?m)^hoppers \d+/48\s[\s\S]*^\[Chunk Limits\] Chunk [\s\S]*^hoppers \d+/48\s' | Out-Null
    Invoke-SmokeRcon -Command 'execute as @a run chunklimits tp 9999' -Pattern '(?m)^No incident #9999[^\n]*\n+No incident #9999' | Out-Null
    Write-Host '  a starter rule alerted StaffBot with its buttons, and PlainBot got no alert and no tp'

    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits tp $id"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat: Teleported to incident #$id at minecraft:overworld $ix 230 $iz"
    $at = [string]::Format([Globalization.CultureInfo]::InvariantCulture, 'at {0:0.0} 231.0 {1:0.0}', $ix + 0.5, $iz + 0.5)
    Wait-JoinBotLog -Name 'StaffBot' -Pattern ([regex]::Escape($at))
    Invoke-SmokeSleepingTeleport -Id $id -X $ix -Y 231 -Z $iz
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits here'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat: \[Chunk Limits\] Chunk $($x0 / 16) $($z0 / 16) in minecraft:overworld"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern 'chat: hoppers 49/48'
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits tp 9999'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern 'chat: No incident #9999'
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits reload'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern 'chat: .*command\.unknown'

    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits alerts off'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern 'chat: \[Chunk Limits\] Alerts off'
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command "fill $x0 230 $($z0 + 16) $($x0 + 6) 230 $($z0 + 22) minecraft:hopper" -Pattern 'Successfully filled 49' | Out-Null
    $second = [int](Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) hoppers 49/48').Groups[1].Value
    Start-Sleep -Seconds 1
    Assert-SmokeAlertCount -Name 'StaffBot' -Id $second -Count 0
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits alerts on'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern 'chat: \[Chunk Limits\] Alerts on'

    # CMD-02: three chunks at 30, 20 and 10 hoppers come in that order, after the two over the limit.
    $counts = @{ 30 = @(($x0 + 16), $z0); 20 = @(($x0 + 16), ($z0 + 16)); 10 = @($x0, ($z0 - 16)) }
    foreach ($count in $counts.Keys) {
        $cx = $counts[$count][0]
        $cz = $counts[$count][1]
        Invoke-SmokeRcon -Command "fill $cx 230 $cz $($cx + 9) 230 $($cz + $count / 10 - 1) minecraft:hopper" -Pattern "Successfully filled $count" | Out-Null
    }
    # The vanilla teleport button of a chunk without an incident lands on its centre column's surface.
    Invoke-SmokeRcon -Command "setblock $($counts[30][0] + 8) 240 $($counts[30][1] + 8) minecraft:stone" -Pattern 'Changed the block' | Out-Null
    $top = Invoke-SmokeRcon -Command 'chunklimits top hoppers' -Pattern '^\[Chunk Limits\] Top chunks for hoppers'
    $order = '(?s)hoppers 49/48.*hoppers 49/48.*chunk {0} {1}: hoppers 30/48.*chunk {2} {3}: hoppers 20/48.*chunk {4} {5}: hoppers 10/48' -f `
        ($counts[30][0] / 16), ($counts[30][1] / 16), ($counts[20][0] / 16), ($counts[20][1] / 16), ($counts[10][0] / 16), ($counts[10][1] / 16)
    if ($top -notmatch $order) { throw "top hoppers is not in ratio order: $top" }
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits top hoppers'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat click: run_command /chunklimits tp $second\b"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat click: run_command /execute in minecraft:overworld run tp @s $($counts[30][0] + 8) 241 $($counts[30][1] + 8)\b"

    Invoke-SmokeRcon -Command 'chunklimits status' -Pattern '(?s)^\[Chunk Limits\] Chunk Limits [^,]+, config ok.*7 rules, \d+ loaded chunks counted.*\d+ open, \d+ kept incidents' | Out-Null
    Invoke-SmokeRcon -Command 'chunklimits list' -Pattern "(?s)^\[Chunk Limits\] Incidents, page 1/\d+ .*#$second hoppers 49/48 .*#$id hoppers 49/48 " | Out-Null
    Invoke-SmokeRcon -Command 'chunklimits list 99' -Pattern '^\[Chunk Limits\] No page 99, pages 1 to \d+' | Out-Null
    Write-Host '  tp, here, alerts off and on, top, status and list answered as expected'
    return @{ Id = $id; X = $x0; Z = $z0; ThirtyX = $counts[30][0]; ThirtyZ = $counts[30][1] }
}

function Invoke-SmokeReloadedRules {
    # In the far area of the hook scenarios, still forced loaded, with no player near.
    param([hashtable]$Starter)
    $starterId = $Starter.Id
    $area = '4000 4000 4095 4095'
    Invoke-SmokeRcon -Command 'kill @e[type=minecraft:cow,x=4000,y=-64,z=4000,dx=96,dy=400,dz=96]' | Out-Null
    Invoke-SmokeRcon -Command 'fill 4016 200 4016 4031 205 4031 minecraft:air' -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    # A killed mob stays in the world for its 20-tick death animation, so the reload would count it.
    Start-Sleep -Seconds 2
    foreach ($dx in 0, 2, 4) {
        Invoke-SmokeRcon -Command "summon minecraft:cow $(4020 + $dx).5 201 4020.5 {NoAI:1b,Tags:[`"cq_kept`"]}" -Pattern 'Summoned' | Out-Null
    }
    $offset = Get-SmokeLogOffset
    $debugOffset = (Get-SmokeDebugLogText).Length
    Set-SmokeConfig $smokeRules | Out-Null
    $keptCows = [int](Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) cows 3/2 at minecraft:overworld 402[024] 201 4020, chunk 251 251').Groups[1].Value
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_kept,limit=1]' -Pattern 'Killed' | Out-Null
    Wait-SmokeCount -X 4020 -Z 4020 -Rule 'cows' -Count 2
    Wait-SmokeLog -Offset $offset -Pattern "\[Chunk Limits\] #$keptCows cows closed at 2/2 in minecraft:overworld chunk 251 251" | Out-Null
    # The wild cows of other chunks open incidents too, which can push this one to a later page.
    $page = 0
    do {
        $page++
        $answer = Invoke-SmokeRcon -Command "chunklimits list $page" -Pattern '^\[Chunk Limits\] Incidents, page '
    } until ($answer -match "#$starterId hoppers 49/4 ")
    Wait-SmokeLog -Offset $offset -Pattern "hoppers 30/4 at minecraft:overworld $($Starter.ThirtyX) 230 $($Starter.ThirtyZ)," | Out-Null
    Assert-SmokeNoDrift -Offset $debugOffset
    Invoke-SmokeRcon -Command "fill $($Starter.X) 230 $($Starter.Z) $($Starter.X + 6) 230 $($Starter.Z + 6) minecraft:air" -Pattern 'Successfully filled 49' | Out-Null
    Wait-SmokeLog -Offset $offset -Pattern "\[Chunk Limits\] #$starterId hoppers closed at 0/4 " | Out-Null
    Write-Host '  after the reload, cows counted before it opened an incident on one of them and followed a kill at once with no drift, the recount placed a new incident on its first hopper, and the starter incident closed'

    # The world can have hoppers of its own there, in a trial chamber for example.
    foreach ($y in -64, 64, 192) {
        Invoke-SmokeRcon -Command "fill 4032 $y 4032 4047 $($y + 127) 4047 minecraft:air replace minecraft:hopper" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    }
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'fill 4040 200 4040 4044 200 4040 minecraft:hopper' -Pattern 'Successfully filled 5' | Out-Null
    $id = [int](Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) hoppers 5/4 at minecraft:overworld \d+ 200 4040, chunk 252 252').Groups[1].Value
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat: \[Chunk Limits\] #$id hoppers 5/4"
    Invoke-SmokeRcon -Command "forceload remove $area" -Pattern '^Unmarked .+ chunks' | Out-Null
    $deadline = (Get-Date).AddSeconds(30)
    while ((Invoke-SmokeRcon -Command 'execute if loaded 4040 200 4040' -Pattern '^Test (passed|failed)') -match '^Test passed') {
        if ((Get-Date) -gt $deadline) { throw 'The far area is still loaded 30 s after forceload remove.' }
        Start-Sleep -Milliseconds 500
    }
    Invoke-SmokeRcon -Command "forceload add $area" -Pattern '^Marked .+ chunks' | Out-Null
    Wait-SmokeLoaded @('4040 200 4040')
    Wait-SmokeCount -X 4040 -Z 4040 -Rule 'hoppers' -Count 5
    Start-Sleep -Seconds 3
    $reopened = [regex]::Matches((Get-ServerLogText $serverDir).Substring($offset), 'hoppers 5/4 at minecraft:overworld \d+ 200 4040, chunk 252 252').Count
    if ($reopened -ne 1) { throw "The hopper chunk opened $reopened incidents over an unload and a load, expected 1." }
    Assert-SmokeAlertCount -Name 'StaffBot' -Id $id -Count 1
    $closedLine = "\[Chunk Limits\] #$id hoppers closed at 0/4 in minecraft:overworld chunk 252 252"
    $breakHoppers = {
        Invoke-SmokeRcon -Command 'fill 4040 200 4040 4044 200 4040 minecraft:air' -Pattern 'Successfully filled 5' | Out-Null
        Wait-SmokeCount -X 4040 -Z 4040 -Rule 'hoppers' -Count 0
    }
    if ($versionSettings.TickFreeze) {
        Invoke-SmokeRcon -Command 'tick freeze' -Pattern '^The game is frozen' | Out-Null
        try {
            & $breakHoppers
            Start-Sleep -Seconds 3
            if ((Get-ServerLogText $serverDir).Substring($offset) -match $closedLine) { throw 'The incident closed while the game was frozen.' }
        } finally {
            Invoke-SmokeRcon -Command 'tick unfreeze' -Pattern '^The game (is running|runs) normally' | Out-Null
        }
        Write-Host '  an incident whose hoppers were broken did not close while the game was frozen'
    } else { & $breakHoppers }
    Wait-SmokeLog -Offset $offset -Pattern $closedLine | Out-Null
    Write-Host '  hoppers opened one incident, kept it over an unload and a load, and closed it once broken'

    # NoAI cows neither move nor fall, but take damage inside blocks.
    Invoke-SmokeRcon -Command 'fill 4048 200 4032 4095 205 4047 minecraft:air' -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    $offset = Get-SmokeLogOffset
    foreach ($dz in 0, 2, 4) {
        Invoke-SmokeRcon -Command "summon minecraft:cow 4056.5 201 $(4040 + $dz).5 {NoAI:1b,Tags:[`"cq_cow`"]}" -Pattern 'Summoned' | Out-Null
    }
    $cows = [int](Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) cows 3/2 at minecraft:overworld 4056 201 4044, chunk 253 252').Groups[1].Value
    Invoke-SmokeRcon -Command 'tp @e[tag=cq_cow,limit=1,sort=nearest,x=4056,y=201,z=4040] 4072.5 201 4040.5' -Pattern 'Teleported' | Out-Null
    Wait-SmokeCount -X 4056 -Z 4040 -Rule 'cows' -Count 2
    Wait-SmokeCount -X 4072 -Z 4040 -Rule 'cows' -Count 1
    Wait-SmokeLog -Offset $offset -Pattern "\[Chunk Limits\] #$cows cows closed at 2/2 in minecraft:overworld chunk 253 252" | Out-Null
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_cow,x=4064,y=190,z=4032,dx=16,dy=30,dz=16]' -Pattern 'Killed' | Out-Null
    Wait-SmokeCount -X 4072 -Z 4040 -Rule 'cows' -Count 0
    Write-Host '  cows opened an incident, moved across a chunk border and were killed, with the counts following'

    Invoke-SmokeRcon -Command "summon minecraft:cow 4088.5 201 4040.5 {NoAI:1b,CustomName:$(Get-SmokeTextNbt $versionSettings 'Daisy')}" -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command 'summon minecraft:cow 4088.5 201 4044.5 {NoAI:1b,Tags:["cq_rename"]}' -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X 4088 -Z 4040 -Rule 'cows' -Count 1
    Invoke-SmokeRcon -Command "data merge entity @e[tag=cq_rename,limit=1] {CustomName:$(Get-SmokeTextNbt $versionSettings 'Rosie')}" -Pattern 'Modified entity data' | Out-Null
    Wait-SmokeCount -X 4088 -Z 4040 -Rule 'cows' -Count 0
    Write-Host '  a named cow was not counted, and a cow named after it was counted left the count at the recount'

    # RULE-02: a summoned mob gets its saved lead like one loaded from disk, holder found at its
    # first tick, after the mob is added; three leashed cows over the limit of 2 open no incident.
    Invoke-SmokeRcon -Command 'fill 4080 200 4064 4095 205 4079 minecraft:air' -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4088 201 4072 minecraft:oak_fence' -Pattern 'Changed the block' | Out-Null
    $offset = Get-SmokeLogOffset
    $lead = if ($versionSettings.ItemComponents) { 'leash:[I;4088,201,4072]' } else { 'Leash:{X:4088,Y:201,Z:4072}' }
    Clear-SmokeWildEntities -X 4080 -Z 4064 -Types 'minecraft:wolf'
    foreach ($dz in 0, 2, 4) {
        Invoke-SmokeRcon -Command "summon minecraft:cow 4086.5 201 $(4070 + $dz).5 {NoAI:1b,$lead}" -Pattern 'Summoned' | Out-Null
    }
    Invoke-SmokeRcon -Command 'summon minecraft:wolf 4090.5 201 4066.5 {NoAI:1b,Owner:[I;1,2,3,4]}' -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command 'summon minecraft:wolf 4092.5 201 4066.5 {NoAI:1b}' -Pattern 'Summoned' | Out-Null
    # From 26.2 a vex keeps its evoker as its owner, in the same way as a tamed mob: it still counts.
    Invoke-SmokeRcon -Command 'summon minecraft:vex 4094.5 201 4066.5 {NoAI:1b,PersistenceRequired:1b,owner:[I;1,2,3,4]}' -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command "summon minecraft:item 4084.5 201 4068.5 {Item:$(Get-SmokeItemNbt $versionSettings 'minecraft:stone'),PickupDelay:32767}" -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command 'summon minecraft:experience_orb 4084.5 201 4070.5 {Value:1}' -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command 'summon minecraft:arrow 4084.5 203 4074.5 {NoGravity:1b}' -Pattern 'Summoned' | Out-Null
    Start-Sleep -Seconds 3
    $leashedIncident = '\[Chunk Limits\] #\d+ cows 3/2 at minecraft:overworld \d+ 201 \d+, chunk 255 254'
    if ((Get-ServerLogText $serverDir).Substring($offset) -match $leashedIncident) { throw "Cows on a lead opened an incident: $($matches[0])" }
    $leashed = Get-SmokeCount 4086 4072 'cows'
    if ($leashed -ne 0) { throw "Cows on a lead were counted: cows $leashed after a recount." }
    $loose = Get-SmokeCount 4086 4072 'loose'
    if ($loose -ne 2) { throw "loose gives $loose, expected 2: the wild wolf and the vex of an evoker, not the tamed wolf, the item, the orb or the arrow." }
    Invoke-SmokeRcon -Command 'kill @e[type=minecraft:leash_knot,x=4088,y=201,z=4072,distance=..2]' -Pattern 'Killed' | Out-Null
    Wait-SmokeCount -X 4086 -Z 4072 -Rule 'cows' -Count 3
    Wait-SmokeLog -Offset $offset -Pattern $leashedIncident | Out-Null
    Invoke-SmokeRcon -Command 'kill @e[x=4080,y=190,z=4064,dx=16,dy=30,dz=16,type=!minecraft:player]' -Pattern 'Killed' | Out-Null
    Write-Host '  cows on a lead, a tamed wolf, an item, an orb and an arrow were not counted, the vex of an evoker was, and the cows counted once their lead broke'

    # A player riding a mob: the recount leaves the mob out, and counts it again once the player gets off.
    $position = Invoke-SmokeRcon -Command 'data get entity PlainBot Pos' -Pattern 'entity data'
    $coordinates = [regex]::Match($position, '\[(-?[\d.]+)d, (-?[\d.]+)d, (-?[\d.]+)d\]')
    if (-not $coordinates.Success) { throw "No position in the answer: $position" }
    $px = [int][Math]::Floor([double]::Parse($coordinates.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture))
    $pz = [int][Math]::Floor([double]::Parse($coordinates.Groups[3].Value, [Globalization.CultureInfo]::InvariantCulture))
    Invoke-SmokeRcon -Command 'execute at PlainBot run summon minecraft:strider ~ ~ ~ {NoAI:1b,Tags:["cq_ride"]}' -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X $px -Z $pz -Rule 'striders' -Count 1
    Invoke-SmokeRcon -Command 'ride PlainBot mount @e[tag=cq_ride,limit=1]' -Pattern 'started riding' | Out-Null
    Wait-SmokeCount -X $px -Z $pz -Rule 'striders' -Count 0
    Invoke-SmokeRcon -Command 'ride PlainBot dismount' -Pattern 'stopped riding' | Out-Null
    Wait-SmokeCount -X $px -Z $pz -Rule 'striders' -Count 1
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_ride]' -Pattern 'Killed' | Out-Null
    Write-Host '  a mob ridden by a player left the count at the recount, and came back once the player got off'

    # A command block minecart is an entity source at op level 2: it runs the subcommands of that level.
    Invoke-SmokeRcon -Command 'setblock 4070 209 4070 minecraft:redstone_block' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4070 210 4070 minecraft:activator_rail' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'summon minecraft:command_block_minecart 4070.5 210 4070.5 {Command:"chunklimits status",Tags:["cq_minecart"]}' -Pattern 'Summoned' | Out-Null
    $deadline = (Get-Date).AddSeconds(10)
    while ((Invoke-SmokeRcon -Command 'data get entity @e[tag=cq_minecart,limit=1] LastOutput') -notmatch 'kept incidents') {
        if ((Get-Date) -gt $deadline) { throw 'The command block minecart did not run chunklimits status in 10 s.' }
        Start-Sleep -Milliseconds 500
    }
    Invoke-SmokeRcon -Command 'data merge entity @e[tag=cq_minecart,limit=1] {Command:"chunklimits reload"}' -Pattern 'Modified entity data' | Out-Null
    $deadline = (Get-Date).AddSeconds(10)
    while (($output = Invoke-SmokeRcon -Command 'data get entity @e[tag=cq_minecart,limit=1] LastOutput') -notmatch '"?text"?: ?"reload".*command\.context\.here') {
        if ($output -match 'Config reloaded') { throw "A command block minecart (op level 2) reloaded the config: $output" }
        if ((Get-Date) -gt $deadline) { throw "The command block minecart was not refused chunklimits reload in 10 s: $output" }
        Start-Sleep -Milliseconds 500
    }
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_minecart]' -Pattern 'Killed' | Out-Null
    Write-Host '  a command block minecart ran chunklimits status and was refused chunklimits reload (op level 3)'
}

function Invoke-SmokeLimits {
    param([string]$JavaExe)
    $bots = @()
    try {
        foreach ($name in 'StaffBot', 'PlainBot') {
            $offset = Get-SmokeLogOffset
            $bots += Start-JoinBotProcess -JavaExe $JavaExe -ClassDir 'join-bot' -WorkDir $serverDir -Port $ServerPort `
                -Protocol $versionSettings.Protocol -Name $name -StaySeconds 360 -ViewDistance 4
            Wait-SmokeLog -Offset $offset -Pattern "$name\[[^\]]*\] logged in" -Seconds 120 | Out-Null
        }
        Invoke-SmokeRcon -Command 'op StaffBot' -Pattern 'Made StaffBot a server operator|Nothing changed' | Out-Null
        Invoke-SmokeRcon -Command 'deop PlainBot' -Pattern 'Made PlainBot no longer a server operator|Nothing changed' | Out-Null
        # The world has a random seed: no monster may kill an idle client, nor a wild animal spawn in a
        # chunk whose count is checked. The scenarios that need the game rule turn it on for their time.
        Set-SmokeGameRule doMobSpawning false
        # Rain hurts an enderman, which then teleports away.
        Set-SmokeGameRule doWeatherCycle false
        $starter = Invoke-SmokeStarterRules
        Invoke-SmokeReloadedRules -Starter $starter
        Invoke-SmokeDenials
        Invoke-SmokeDenialSources
        Invoke-SmokeSpawns
        Invoke-SmokeMountBack -JavaExe $JavaExe
        Invoke-SmokeReloadCooldown
        Invoke-SmokeVillage
        Invoke-SmokeRemovals
        Invoke-SmokeCarrierRemovals
        Invoke-SmokeLoadRemoval
        Invoke-SmokeMarkers
    } finally {
        foreach ($bot in $bots) { Stop-ProcessTree $bot }
    }
}

function Add-SmokePermissionMod {
    # Fabric has no permission API of its own: the first boot runs on op levels, and this one with
    # the API the permission mods bring, and with Fabric API, which most servers have. The test mod
    # then gives chunklimits.command.status to all and refuses chunklimits.command.top to all.
    $jars = @(Get-ChildItem -LiteralPath (Join-Path (Get-BandDirectory $loaderConfig) 'build/testmod/permissions') -Filter '*.jar' -File)
    if ($jars.Count -eq 0) { throw 'The band built no permission API JAR (build/testmod/permissions).' }
    foreach ($jar in $jars) { Copy-Item -LiteralPath $jar.FullName -Destination (Join-Path $serverDir 'mods') }
}

function Invoke-SmokePermissionMod {
    # Without op, only the node that was given. With op (level 2 on this server), not the node that
    # was refused; the nodes the permission mod does not define follow the op level.
    Invoke-SmokeRcon -Command 'cqtest asfake chunklimits status' -Pattern '^asfake 1$' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest asfake chunklimits list' -Pattern '^asfake refused$' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest asfakeop chunklimits top' -Pattern '^asfake refused$' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest asfakeop chunklimits here' -Pattern '^asfake \d+$' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest asfakeop chunklimits reload' -Pattern '^asfake refused$' | Out-Null
    Write-Host '  with the permission API, a player without op ran the command it was given and no other, an operator was refused the command refused to it, and the other nodes followed the op level'
}

function Invoke-SmokeBrokenConfig {
    param([string]$JavaExe, [string[]]$LaunchArgs)
    $broken = '{"rules": 3}'
    # A block id in an entity rule and the reverse match nothing either; the two real tags must not be named.
    $typos = '{"rules": [{"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hoppers", "#minecraft:beds", "minecraft:cow", "#chunklimits_smoke:farm"], "limit": 4}, {"name": "cows", "kind": "entities", "targets": ["#minecraft:cowz", "#minecraft:skeletons"], "limit": 2}]}'
    Write-SmokeConfig $broken
    if ($Loader -eq 'fabric') { Add-SmokePermissionMod }
    Invoke-Server -JavaExe $JavaExe -LaunchArgs $LaunchArgs -Boot 'boot 2: broken config' -WhileRunning {
        Add-SmokeExpectedError '/ERROR\].*config error, defaults in use'
        Invoke-SmokeRcon -Command 'chunklimits status' -Pattern '^\[Chunk Limits\] Chunk Limits [^,]+, config error, defaults in use: .*rules must be a list of rules' | Out-Null
        Add-SmokeExpectedError '/ERROR\].*reload failed, previous config kept'
        $offset = Get-SmokeLogOffset
        Invoke-SmokeRcon -Command 'chunklimits reload' -Pattern '^\[Chunk Limits\] Config error, previous config kept: ' | Out-Null
        Wait-SmokeLog -Offset $offset -Pattern 'reload failed, previous config kept: .*rules must be a list of rules' | Out-Null
        Invoke-SmokeRcon -Command 'chunklimits status' -Pattern 'defaults in use: .*; last reload failed, config in use kept: .*rules must be a list of rules' | Out-Null
        $after = [System.IO.File]::ReadAllText((Get-SmokeConfigPath))
        if ($after -ne $broken) { throw "The broken config file was changed: $after" }
        if ($Loader -eq 'fabric') { Invoke-SmokePermissionMod }
        Write-Host '  a broken config file left the defaults in use, said so in status, and reload kept them, said so too and left the file as it was'

        $unknown = '4 targets match nothing: hoppers minecraft:hoppers, hoppers minecraft:cow, hoppers #chunklimits_smoke:farm, cows #minecraft:cowz'
        Add-SmokeExpectedError '/WARN\].*targets? match(es)? nothing'
        Set-SmokeConfig $typos -Then "\s*$unknown" | Out-Null
        Invoke-SmokeRcon -Command 'chunklimits status' -Pattern "config ok; $unknown" | Out-Null
        Write-Host '  reload and status named the ids and tags the game does not know, and only those'

        # A datapack that defines the missing tag.
        $offset = Get-SmokeLogOffset
        New-SmokeDatapack -Name 'chunklimits_smoke' -File "tags/$($versionSettings.BlockTagFolder)/farm.json" -Text '{"values": ["minecraft:hopper"]}'
        $left = '3 targets match nothing: hoppers minecraft:hoppers, hoppers minecraft:cow, cows #minecraft:cowz'
        Wait-SmokeLog -Offset $offset -Pattern $left | Out-Null
        Invoke-SmokeRcon -Command 'chunklimits status' -Pattern "config ok; $left" | Out-Null
        $offset = Get-SmokeLogOffset
        Invoke-SmokeRcon -Command 'datapack disable "file/chunklimits_smoke"' -Pattern 'Disabling data pack' | Out-Null
        Wait-SmokeLog -Offset $offset -Pattern $unknown | Out-Null
        Invoke-SmokeRcon -Command 'chunklimits status' -Pattern "config ok; $unknown" | Out-Null
        Write-Host '  a datapack reload that defined a missing tag took it off the list, and disabling the pack put it back'
        if ($versionSettings.PauseWhenEmpty) { Invoke-SmokePausedServer }
    } | Out-Null
}

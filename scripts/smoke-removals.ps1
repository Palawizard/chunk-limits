# Removal scenarios of the production-JAR smoke test, dot-sourced by smoke-scenarios.ps1 with the
# same variables; Invoke-SmokeLimits runs them after the action scenarios of smoke-actions.ps1.
# In the chunk east of the action scenarios, a scene built with the removals off, which a reload
# turns on:
#   - 40 hoppers over a limit of 32: the 8 of the top row are broken, the hopper items and their
#     iron ingots on the ground; 40 glass blocks over 32: 8 glass items;
#   - 40 cows over 30: the 10 first in the removal order are removed, no loot;
#   - a chest minecart over 0: the minecart item and its diamonds; a zombie over 0: its picked-up
#     sword, not its helmet (drop chance 0); a wither over 0 stays, and the log says why;
#   - one log line per removal and one staff line per incident and pass, past a cap of one line a
#     minute;
#   - 4 water sources over a limit of 2, in the End, which the level cannot break: each is tried
#     once;
#   - with the next recount an hour away, the 3 cows now first in the order are named and 3 more
#     summoned: the pass takes the named ones out of the count and removes no other cow;
#   - a zombie and a hopper holding an item that throws as it drops: the zombie stays and is tried
#     once, the hopper is broken with its own item.
# While the End chunk is loaded, StaffBot's tp to the water incident is cancelled as another mod can,
# and answered as refused.
# In the next chunk east, over limits of 0: a chest boat, a TNT minecart, an item frame, an armor
# stand, a villager, a saddled donkey with a chest, an enderman with a block, a falling block, a
# harnessed happy ghast (from 1.21.6), a copper golem with an item and its poppy (from 1.21.9) and a
# sulfur cube with a block (from 26.2), each with what it carries on the ground, once; two falling blocks the game would not drop (CancelDrop,
# DropItem off); a fixed item frame, one that never drops its item and one with a map, whose marker
# goes; eight kinds of entities whose item throws, which stay with what they have not dropped; with
# doEntityDrops off, a chest boat and a chest minecart that drop their contents alone, and an item frame, an armor
# stand, a TNT minecart, a boat, a vindicator, an enderman and a falling block that drop nothing.
# Last, 5 cows in a chunk no player loads: they leave the count when it unloads and come back when
# it loads; over a limit of 2 while it is unloaded, with a pass every hour, loading the chunk again
# removes 3 of them at once.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

function Get-SmokeRemovalRules {
    param([bool]$Remove, [int]$Seconds = 2, [int]$CowLimit = 30, [int]$Recount = 2)
    $on = if ($Remove) { 'true' } else { 'false' }
    # With the removals on, neither the cooldown nor the cap may hold back their staff lines.
    $alerts = if ($Remove) { '"cooldownSeconds": 300, "maxLinesPerMinute": 1' } else { '"cooldownSeconds": 0, "maxLinesPerMinute": 1000' }
    # A pass shares its entity cap over the whole server, and the minecarts rule also removes the chest
    # minecarts of the mineshafts: with many of them, the default of 50 runs out before the last cow.
    return @"
{
  "alerts": {$alerts},
  "incidents": {"closeAfterSeconds": 1},
  "recount": {"seconds": $Recount},
  "actions": {
    "maxPerMinute": 1000,
    "removeEntities": {"enabled": $on, "seconds": $Seconds, "maxPerPass": 1000},
    "removeBlocks": {"enabled": $on, "maxPerPass": 50}
  },
  "rules": [
    {"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hopper"], "limit": 32},
    {"name": "glass", "kind": "blocks", "targets": ["minecraft:glass"], "limit": 32},
    {"name": "cows", "kind": "entities", "targets": ["minecraft:cow"], "limit": $CowLimit},
    {"name": "minecarts", "kind": "entities", "targets": ["minecraft:chest_minecart"], "limit": 0},
    {"name": "zombies", "kind": "entities", "targets": ["minecraft:zombie"], "limit": 0},
    {"name": "withers", "kind": "entities", "targets": ["minecraft:wither"], "limit": 0},
    {"name": "water", "kind": "blocks", "targets": ["minecraft:water"], "limit": 2, "dimensions": ["minecraft:the_end"]}
  ]
}
"@
}

function Get-SmokeGroundItems {
    # The items lying in a box, as /cqtest items answers them: 'items minecraft:glass=8 ...'.
    param([string]$From, [string]$To)
    return Invoke-SmokeRcon -Command "cqtest items $From $To" -Pattern '^items'
}

function Invoke-SmokeRemovals {
    # Chunk 264 250, loaded by the two clients standing two chunks west. Built with the removals off,
    # then a reload turns them on: the next pass removes the excess.
    $x0 = 4224
    $z0 = 4000
    # The floor goes 4 blocks past the chunk: the drops of a block at its edge would fall off it.
    $from = "$($x0 - 4)", "$($z0 - 4)"
    $to = "$($x0 + 19)", "$($z0 + 19)"
    Wait-SmokeLoaded @("$($from[0]) 199 $($from[1])", "$($to[0]) 199 $($to[1])")
    Invoke-SmokeRcon -Command "fill $($from[0]) 199 $($from[1]) $($to[0]) 199 $($to[1]) minecraft:stone" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Invoke-SmokeRcon -Command "fill $($from[0]) 200 $($from[1]) $($to[0]) 210 $($to[1]) minecraft:air" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Invoke-SmokeRcon -Command "kill @e[type=!minecraft:player,x=$($from[0]),y=190,z=$($from[1]),dx=24,dy=40,dz=24]" | Out-Null
    Clear-SmokeWildEntities -X $x0 -Z $z0 -Around -Types 'minecraft:cow', 'minecraft:chest_minecart', 'minecraft:zombie'
    Clear-SmokeWildHoppers -X $x0 -Z $z0
    Set-SmokeConfig (Get-SmokeRemovalRules -Remove $false) | Out-Null

    # 32 hoppers and 32 glass blocks on the ground, far from the 8 of each placed one block higher,
    # whose drops would otherwise fall into a hopper.
    $ingots = "{Items:[$(Get-SmokeItemNbt $versionSettings 'minecraft:iron_ingot' -Count 3 -Slot 0)]}"
    Invoke-SmokeRcon -Command "fill $x0 200 $z0 $($x0 + 15) 200 $($z0 + 1) minecraft:hopper" -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command "fill $x0 200 $($z0 + 4) $($x0 + 15) 200 $($z0 + 5) minecraft:glass" -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command "fill $x0 201 $($z0 + 15) $($x0 + 7) 201 $($z0 + 15) minecraft:hopper$ingots" -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command "fill $($x0 + 8) 201 $($z0 + 11) $($x0 + 15) 201 $($z0 + 11) minecraft:glass" -Pattern 'Successfully filled' | Out-Null
    # The lowest UUIDs come first in the removal order: the first pass takes the first 10 cows, which
    # leaves the next 3 at the front for the step that names them.
    for ($i = 0; $i -lt 40; $i++) {
        $x = $x0 + 1 + ($i % 10)
        $z = $z0 + 6 + [math]::Floor($i / 10)
        $uuid = if ($i -lt 10) { ",UUID:[I;-2147483648,0,0,$($i + 1)]" } elseif ($i -lt 13) { ",UUID:[I;-2147483648,0,1,$($i - 9)]" } else { '' }
        Invoke-SmokeRcon -Command "summon minecraft:cow $x.5 200 $z.5 {NoAI:1b$uuid}" -Pattern 'Summoned' | Out-Null
    }
    Invoke-SmokeRcon -Command "summon minecraft:chest_minecart $($x0 + 13).5 200 $($z0 + 8).5 {Items:[$(Get-SmokeItemNbt $versionSettings 'minecraft:diamond' -Count 5 -Slot 0)]}" -Pattern 'Summoned' | Out-Null
    # The sword was picked up (drop chance above 1); the helmet keeps it from burning, and never drops.
    $zombieItems = Get-SmokeEquipmentNbt $versionSettings @{ mainhand = Get-SmokeItemNbt $versionSettings 'minecraft:iron_sword'; head = Get-SmokeItemNbt $versionSettings 'minecraft:leather_helmet' } -Chances @{ mainhand = 2; head = 0 }
    Invoke-SmokeRcon -Command "summon minecraft:zombie $($x0 + 13).5 200 $($z0 + 14).5 {NoAI:1b,$zombieItems}" -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'hoppers' -Count 40
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'glass' -Count 40
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 40
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'minecarts' -Count 1
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'zombies' -Count 1
    $overworld = [regex]::Match((Invoke-SmokeRcon -Command 'chunklimits list'), '#(\d+) \S+ \d+/\d+ [^#]*minecraft:overworld').Groups[1].Value
    if (-not $overworld) { throw 'No open incident of the overworld in the first page of the list.' }
    # Above the ground hoppers, away from the drops checked below; its nether star falls into a hopper.
    Invoke-SmokeRcon -Command "summon minecraft:wither $($x0 + 13).5 203 $($z0 + 1).5 {NoAI:1b}" -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'withers' -Count 1
    # 4 water sources over a limit of 2, in a pit of stone in the End, which has no water of its own:
    # the level cannot break a source.
    $end = 'execute in minecraft:the_end'
    Invoke-SmokeRcon -Command "$end run forceload add 1000 1000" -Pattern '^Marked chunk' | Out-Null
    $deadline = (Get-Date).AddSeconds(60)
    while ((Invoke-SmokeRcon -Command "$end if loaded 1000 64 1000") -notmatch '^Test passed') {
        if ((Get-Date) -gt $deadline) { throw 'The End chunk at 1000 1000 is not loaded after 60 s.' }
        Start-Sleep -Milliseconds 500
    }
    Invoke-SmokeRcon -Command "$end run fill 1000 63 1000 1005 64 1002 minecraft:stone" -Pattern 'Successfully filled' | Out-Null
    $waterOffset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command "$end run fill 1001 64 1001 1004 64 1001 minecraft:water" -Pattern 'Successfully filled' | Out-Null
    $water = (Wait-SmokeLog -Offset $waterOffset -Pattern '\[Chunk Limits\] #(\d+) water 3/2 at minecraft:the_end ').Groups[1].Value
    # The test mod cancels the loader's teleport event of an entity with this tag.
    Invoke-SmokeRcon -Command 'tag StaffBot add cq_stay' -Pattern 'Added tag' | Out-Null
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits tp $water"
    Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat: The server refused the teleport to incident #$water in minecraft:the_end"
    if ((Get-JoinBotLog $serverDir 'StaffBot') -match "Teleported to incident #$water ") { throw 'StaffBot was told that a cancelled teleport succeeded.' }
    Write-Host '  a tp to another dimension that another mod cancels was answered as refused'
    # From 1.21.2, Forge and NeoForge ask other mods about a teleport inside a dimension too.
    if ($Loader -ne 'fabric' -and $versionSettings.TeleportEventInDimension) {
        $here = Invoke-SmokeRcon -Command 'data get entity StaffBot Pos' -Pattern 'entity data'
        Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits tp $overworld"
        Wait-JoinBotLog -Name 'StaffBot' -Pattern "chat: The server refused the teleport to incident #$overworld in minecraft:overworld"
        if ((Invoke-SmokeRcon -Command 'data get entity StaffBot Pos' -Pattern 'entity data') -ne $here) { throw 'StaffBot moved during a teleport told as refused.' }
        Write-Host '  so was a tp inside the dimension'
    }
    Invoke-SmokeRcon -Command 'tag StaffBot remove cq_stay' -Pattern 'Removed tag' | Out-Null

    Add-SmokeExpectedError '/WARN\].*could not break minecraft:water at minecraft:the_end '
    $offset = Get-SmokeLogOffset
    $removalOffset = $offset
    $staffOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Set-SmokeConfig (Get-SmokeRemovalRules -Remove $true) | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'hoppers' -Count 32
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'glass' -Count 32
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 30
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'minecarts' -Count 0
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'zombies' -Count 0
    $log = (Get-ServerLogText $serverDir).Substring($offset)
    $broken = [regex]::Matches($log, "broke minecraft:hopper at minecraft:overworld (42[23]\d) (\d+) (\d+), over the limit of 32")
    if ($broken.Count -ne 8) { throw "The pass broke $($broken.Count) hoppers, expected 8." }
    foreach ($line in $broken) {
        if ($line.Groups[2].Value -ne '201' -or $line.Groups[3].Value -ne "$($z0 + 15)") { throw "A hopper was broken out of the top row: $($line.Value)" }
    }
    $removedCows = [regex]::Matches($log, 'removed minecraft:cow at minecraft:overworld 42[23]\d ').Count
    if ($removedCows -ne 10) { throw "The pass removed $removedCows cows, expected 10." }
    Wait-SmokeLog -Offset $offset -Pattern 'withers: removal skipped, 1 over the limit of 0 in minecraft:overworld chunk 264 250, the ender dragon and the wither are never removed' | Out-Null
    $wither = Invoke-SmokeRcon -Command "execute if entity @e[type=minecraft:wither,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16]" -Pattern '^Test (passed|failed)'
    if ($wither -notmatch '^Test passed') { throw 'The wither was removed.' }
    Invoke-SmokeRcon -Command 'kill @e[type=minecraft:wither]' -Pattern 'Killed' | Out-Null
    for ($x = $x0; $x -le $x0 + 7; $x++) { Assert-SmokeBlock -X $x -Y 201 -Z ($z0 + 15) -Block 'minecraft:air' }
    Assert-SmokeBlock -X ($x0 + 8) -Y 201 -Z ($z0 + 11) -Block 'minecraft:air'

    $deadline = (Get-Date).AddSeconds(15)
    # All the drops at once, since they scatter; the ground hoppers are left out, with the nether star of
    # the wither. The cows drop no loot.
    $expected = 'items minecraft:chest_minecart=1 minecraft:diamond=5 minecraft:glass=8 minecraft:hopper=8 minecraft:iron_ingot=24 minecraft:iron_sword=1'
    while (($items = Get-SmokeGroundItems -From "$($from[0]) 199 $($z0 + 3)" -To "$($to[0]) 203 $($to[1])") -ne $expected) {
        if ((Get-Date) -gt $deadline) { throw "The removals dropped '$items', expected '$expected'." }
        Start-Sleep -Milliseconds 500
    }
    $staff = (Get-JoinBotLog $serverDir 'StaffBot').Substring($staffOffset)
    foreach ($pattern in 'hoppers 32/32: broke 8 blocks at', 'glass 32/32: broke 8 blocks at', 'cows 30/30: removed 10 entities at', 'minecarts 0/0: removed 1 entity at', 'zombies 0/0: removed 1 entity at') {
        if ($staff -notmatch "chat: \[Chunk Limits\] #\d+ $pattern") { throw "StaffBot got no '$pattern' line." }
    }
    Write-Host '  the removals broke the 8 top hoppers and glass blocks with their drops and contents, removed 10 of 40 cows without loot, a chest minecart with its items and a zombie with its picked-up sword, and left the wither, each pass with one staff line'

    # Named after the reload's recount, with the next recount an hour away: the 3 cows at the front
    # of the order still count, and 3 more put the chunk over. The pass meets the named ones first
    # and takes them out of the count, which ends the excess without removing a cow.
    Set-SmokeConfig (Get-SmokeRemovalRules -Remove $true -Recount 3600) | Out-Null
    $offset = Get-SmokeLogOffset
    for ($i = 1; $i -le 3; $i++) {
        Invoke-SmokeRcon -Command "data merge entity 80000000-0000-0000-0000-00010000000$i {CustomName:$(Get-SmokeTextNbt $versionSettings 'kept')}" -Pattern 'Modified entity data' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:cow $($x0 + $i).5 200 $($z0 + 10).5 {NoAI:1b}" -Pattern 'Summoned' | Out-Null
    }
    # Only a pass brings the count back to 30, at once or one cow at a time between the summons.
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 30
    $log = (Get-ServerLogText $serverDir).Substring($offset)
    if ($log -match 'removed minecraft:cow') { throw "The pass removed a cow in place of the named ones: $($matches[0])" }
    $kept = Invoke-SmokeRcon -Command "execute if entity @e[type=minecraft:cow,name=kept,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16]" -Pattern '^Test (passed|failed)'
    if ($kept -notmatch '^Test passed[,.] count: 3\b') { throw "The named cows did not all stay: $kept" }
    # The water sources were tried once, on the first pass, and passed over on every pass since.
    $failedWater = [regex]::Matches((Get-ServerLogText $serverDir).Substring($removalOffset), 'could not break minecraft:water').Count
    if ($failedWater -ne 4) { throw "The passes tried the water sources $failedWater times, expected 4." }
    for ($x = 1001; $x -le 1004; $x++) {
        Invoke-SmokeRcon -Command "$end if block $x 64 1001 minecraft:water" -Pattern '^Test passed' | Out-Null
    }
    Invoke-SmokeRcon -Command "$end run forceload remove 1000 1000" -Pattern '^Unmarked chunk' | Out-Null
    Write-Host '  cows named since the last recount left the count at the pass, which removed no other cow in their place; the water sources it could not break were tried once'

    # Items named cq-throw throw as they drop (the test mod). A zombie holding one throws before it
    # leaves: it stays, tried once. A hopper holding one throws once it is air: it counts as broken,
    # still drops its own item, and the log says part of what it held may be lost. NeoForge, and Forge
    # before 1.21.6, also log the exception where the test mod throws it.
    Add-SmokeExpectedError "/ERROR\].* zombies: could not remove minecraft:zombie at minecraft:overworld $($x0 + 3) 200 $($z0 + 3): an error was thrown"
    Add-SmokeExpectedError "/ERROR\].* hoppers: broke minecraft:hopper at minecraft:overworld $($x0 + 13) 201 $($z0 + 13), .*but an error was thrown"
    if ($Loader -eq 'neoforge' -or ($Loader -eq 'forge' -and $versionSettings.ForgeEventBusLogs)) { Add-SmokeExpectedError '/EVENTBUS\]: Exception caught during firing event: The test item cq-throw was dropped$' }
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:item,x=$($x0 + 12),y=199,z=$($z0 + 12),dx=2,dy=4,dz=2]" | Out-Null
    $zombieItems = Get-SmokeEquipmentNbt $versionSettings @{ mainhand = Get-SmokeItemNbt $versionSettings 'minecraft:stick' -Name 'cq-throw'; head = Get-SmokeItemNbt $versionSettings 'minecraft:leather_helmet' } -Chances @{ mainhand = 2; head = 0 }
    Invoke-SmokeRcon -Command "summon minecraft:zombie $($x0 + 3).5 200 $($z0 + 3).5 {NoAI:1b,$zombieItems}" -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command "setblock $($x0 + 13) 201 $($z0 + 13) minecraft:hopper{Items:[$(Get-SmokeItemNbt $versionSettings 'minecraft:stick' -Slot 0 -Name 'cq-throw')]}" -Pattern 'Changed the block' | Out-Null
    $zombieLine = "could not remove minecraft:zombie at minecraft:overworld $($x0 + 3) 200 $($z0 + 3)"
    Wait-SmokeLog -Offset $offset -Pattern ([regex]::Escape($zombieLine)) | Out-Null
    $zombie = "@e[type=minecraft:zombie,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16,limit=1]"
    Invoke-SmokeRcon -Command "data get entity $zombie $(Get-SmokeEquipmentPath $versionSettings Hand)" -Pattern 'minecraft:stick' | Out-Null
    Wait-SmokeLog -Offset $offset -Pattern ([regex]::Escape("broke minecraft:hopper at minecraft:overworld $($x0 + 13) 201 $($z0 + 13), over the limit of 32, but an error was thrown, so part of what it held may be lost")) | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'hoppers' -Count 32
    $brokenHoppers = [regex]::Matches((Get-ServerLogText $serverDir).Substring($offset), 'broke minecraft:hopper at minecraft:overworld 42[23]\d ').Count
    if ($brokenHoppers -ne 1) { throw "The pass broke $brokenHoppers hoppers for one over the limit." }
    Assert-SmokeBlock -X ($x0 + 13) -Y 201 -Z ($z0 + 13) -Block 'minecraft:air'
    # The game skips the removal of the block entity when the hopper throws while dropping.
    Invoke-SmokeRcon -Command "data get block $($x0 + 13) 201 $($z0 + 13)" -Pattern 'not a block entity' | Out-Null
    $deadline = (Get-Date).AddSeconds(15)
    while (($items = Get-SmokeGroundItems -From "$($x0 + 12) 199 $($z0 + 12)" -To "$($x0 + 14) 203 $($z0 + 14)") -ne 'items minecraft:hopper=1') {
        if ((Get-Date) -gt $deadline) { throw "The hopper that threw dropped '$items', expected its own item." }
        Start-Sleep -Milliseconds 500
    }
    # Two more passes, 2 s apart, pass over the zombie.
    Start-Sleep -Seconds 5
    $tries = [regex]::Matches((Get-ServerLogText $serverDir).Substring($offset), [regex]::Escape($zombieLine)).Count
    if ($tries -ne 1) { throw "The passes tried the zombie that throws $tries times, expected 1." }
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'zombies' -Count 1
    Invoke-SmokeRcon -Command "item replace entity @e[type=minecraft:zombie,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16] weapon.mainhand with minecraft:air" -Pattern '^Replaced (a|1) slot' | Out-Null
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:zombie,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16]" -Pattern 'Killed' | Out-Null
    Write-Host '  a zombie whose drop threw stayed with its item and was tried once; a hopper whose contents threw was broken with its own item, the log saying part of its contents may be lost'
}

$smokeBoat = Get-SmokeBoatType $versionSettings
$smokeChestBoat = Get-SmokeBoatType $versionSettings -Chest
$smokeCarrierTypes = $smokeChestBoat, 'tnt_minecart', 'item_frame', 'armor_stand', 'villager', 'donkey', $smokeBoat, 'vindicator', 'allay',
    'chest_minecart', 'strider', 'enderman', 'falling_block'
if ($versionSettings.DriedGhast) { $smokeCarrierTypes += 'happy_ghast' }
if ($versionSettings.CopperGolem) { $smokeCarrierTypes += 'copper_golem' }
if ($versionSettings.SulfurCube) { $smokeCarrierTypes += 'sulfur_cube' }
$smokeCarrierTypes = $smokeCarrierTypes | ForEach-Object { "minecraft:$_" }

function Get-SmokeCarrierRules {
    param([bool]$Remove)
    $on = if ($Remove) { 'true' } else { 'false' }
    $targets = ($smokeCarrierTypes | ForEach-Object { "`"$_`"" }) -join ', '
    return @"
{
  "alerts": {"cooldownSeconds": 0, "maxLinesPerMinute": 1000},
  "actions": {"maxPerMinute": 1000, "removeEntities": {"enabled": $on, "seconds": 2, "maxPerPass": 1000}},
  "rules": [
    {"name": "carriers", "kind": "entities", "targets": [$targets], "limit": 0}
  ]
}
"@
}

function Add-SmokeFramedMaps {
    # Puts a new map in the item frame at each 'x z', then waits for its marker on the map, within 10
    # ticks. The maps of earlier frames must have lost theirs.
    param([string[]]$Frames)
    foreach ($frame in $Frames) {
        $x, $z = $frame -split ' '
        Invoke-SmokeRcon -Command "cqtest framemap @e[type=minecraft:item_frame,x=$x.5,y=200,z=$z.5,distance=..1,limit=1]" -Pattern '^framemap set' | Out-Null
    }
    $deadline = (Get-Date).AddSeconds(10)
    while (($markers = Invoke-SmokeRcon -Command 'cqtest mapmarkers' -Pattern '^mapmarkers \d') -ne "mapmarkers $($Frames.Count)") {
        if ((Get-Date) -gt $deadline) { throw "The framed maps show '$markers', expected $($Frames.Count)." }
        Start-Sleep -Milliseconds 250
    }
}

function Invoke-SmokeCarrierRemovals {
    # Chunk 265 250, loaded by the two clients: one entity of each kind EntityDrops treats in its own
    # way, 5 blocks apart, which drops itself or what it carries, and the item frames that differ.
    $x0 = 4240
    $z0 = 4000
    Wait-SmokeLoaded @("$x0 199 $($z0 - 4)", "$($x0 + 19) 199 $($z0 + 19)")
    Invoke-SmokeRcon -Command "fill $x0 199 $($z0 - 4) $($x0 + 19) 199 $($z0 + 19) minecraft:stone" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Invoke-SmokeRcon -Command "fill $x0 200 $z0 $($x0 + 15) 210 $($z0 + 15) minecraft:air" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Invoke-SmokeRcon -Command "kill @e[type=!minecraft:player,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16]" | Out-Null
    Clear-SmokeWildEntities -X $x0 -Z $z0 -Around -Types $smokeCarrierTypes
    Set-SmokeConfig (Get-SmokeCarrierRules -Remove $false) | Out-Null

    $helmet = Get-SmokeItemNbt $versionSettings 'minecraft:iron_helmet'
    $sword = Get-SmokeItemNbt $versionSettings 'minecraft:iron_sword'
    $emerald = Get-SmokeItemNbt $versionSettings 'minecraft:emerald'
    $gold = Get-SmokeItemNbt $versionSettings 'minecraft:gold_ingot' -Count 4 -Slot 2
    $cursed = Get-SmokeItemNbt $versionSettings 'minecraft:iron_sword' -Slot 3 -Enchantment 'minecraft:vanishing_curse'
    $frames = @{}
    foreach ($spot in @(13, 3), @(2, 8), @(7, 8), @(13, 8)) {
        $fx = $x0 + $spot[0]
        $fz = $z0 + $spot[1]
        $frames["$spot"] = Get-SmokeFrameNbt $versionSettings $fx 200 $fz
    }
    $frame = $frames['13 3']
    $carriers = @(
        @{ Type = $smokeChestBoat; X = 2; Z = 3; Drops = 'minecraft:diamond=5 minecraft:oak_chest_boat=1'
            Nbt = "Items:[$(Get-SmokeItemNbt $versionSettings 'minecraft:diamond' -Count 5 -Slot 0)]" }
        @{ Type = 'tnt_minecart'; X = 7; Z = 3; Drops = 'minecraft:tnt_minecart=1'; Nbt = '' }
        @{ Type = 'item_frame'; X = 13; Z = 3; Drops = 'minecraft:emerald=1 minecraft:item_frame=1'
            Nbt = "$frame,Item:$emerald" }
        @{ Type = 'item_frame'; X = 2; Z = 8; Drops = ''; Nbt = "$($frames['2 8']),Fixed:1b" }
        @{ Type = 'item_frame'; X = 7; Z = 8; Drops = 'minecraft:item_frame=1'; Nbt = "$($frames['7 8']),ItemDropChance:0.0f,Item:$emerald" }
        @{ Type = 'item_frame'; X = 13; Z = 8; Drops = 'minecraft:filled_map=1 minecraft:item_frame=1'; Nbt = $frames['13 8'] }
        @{ Type = 'armor_stand'; X = 2; Z = 13; Drops = 'minecraft:armor_stand=1 minecraft:iron_helmet=1 minecraft:iron_sword=1'
            Nbt = Get-SmokeEquipmentNbt $versionSettings @{ mainhand = $sword; head = $helmet } }
        @{ Type = 'villager'; X = 7; Z = 13; Drops = 'minecraft:bread=3'
            Nbt = "NoAI:1b,Inventory:[$(Get-SmokeItemNbt $versionSettings 'minecraft:bread' -Count 3)]" }
        @{ Type = 'donkey'; X = 13; Z = 13; Drops = 'minecraft:chest=1 minecraft:gold_ingot=4 minecraft:iron_sword=1 minecraft:saddle=1'
            Nbt = "NoAI:1b,ChestedHorse:1b,$(Get-SmokeEquipmentNbt $versionSettings -Saddle horse),Items:[$gold,$cursed]" }
    )
    # Four more on a platform above the first two rows. A falling block without gravity stays where it is,
    # and its negative age keeps the game from dropping it.
    Invoke-SmokeRcon -Command "fill $x0 205 $($z0 + 1) $($x0 + 15) 205 $($z0 + 10) minecraft:stone" -Pattern 'Successfully filled' | Out-Null
    $enderman = "NoAI:1b,carriedBlockState:$(Get-SmokeBlockStateNbt $versionSettings 'minecraft:grass_block')"
    $falling = "NoGravity:1b,Time:-10000,BlockState:$(Get-SmokeBlockStateNbt $versionSettings 'minecraft:sand')"
    $carriers += @(
        @{ Type = 'enderman'; X = 2; Y = 206; Z = 3; Drops = 'minecraft:grass_block=1'; Nbt = $enderman }
        @{ Type = 'falling_block'; X = 7; Y = 206; Z = 3; Drops = 'minecraft:sand=1'; Nbt = $falling }
        @{ Type = 'falling_block'; X = 13; Y = 206; Z = 3; Drops = ''; Nbt = "$falling,CancelDrop:1b" }
        @{ Type = 'falling_block'; X = 13; Y = 206; Z = 8; Drops = ''; Nbt = "$falling,DropItem:0b" }
    )
    # What players put on newer mobs: a harness on a happy ghast, on a platform of its own as it is 4 blocks
    # wide, an item and a flower on a copper golem, a block in a sulfur cube.
    if ($versionSettings.DriedGhast) {
        Invoke-SmokeRcon -Command "fill $($x0 + 5) 211 $($z0 + 5) $($x0 + 11) 211 $($z0 + 11) minecraft:stone" -Pattern 'Successfully filled' | Out-Null
        $carriers += @{ Type = 'happy_ghast'; X = 8; Y = 212; Z = 8; Drops = 'minecraft:white_harness=1'
            Nbt = "NoAI:1b,$(Get-SmokeEquipmentNbt $versionSettings @{ body = Get-SmokeItemNbt $versionSettings 'minecraft:white_harness' } -Chances @{ body = 2 })" }
    }
    if ($versionSettings.CopperGolem) {
        $worn = @{ mainhand = $emerald; saddle = Get-SmokeItemNbt $versionSettings 'minecraft:poppy' }
        $carriers += @{ Type = 'copper_golem'; X = 2; Y = 206; Z = 8; Drops = 'minecraft:emerald=1 minecraft:poppy=1'
            Nbt = "NoAI:1b,$(Get-SmokeEquipmentNbt $versionSettings $worn -Chances @{ mainhand = 2; saddle = 2 })" }
    }
    if ($versionSettings.SulfurCube) {
        $carriers += @{ Type = 'sulfur_cube'; X = 7; Y = 206; Z = 8; Drops = 'minecraft:dirt=1'
            Nbt = "NoAI:1b,$(Get-SmokeEquipmentNbt $versionSettings @{ body = Get-SmokeItemNbt $versionSettings 'minecraft:dirt' } -Chances @{ body = 2 })" }
    }
    foreach ($carrier in $carriers) {
        if (-not $carrier.Y) { $carrier.Y = 200 }
        Invoke-SmokeRcon -Command "summon minecraft:$($carrier.Type) $($x0 + $carrier.X).5 $($carrier.Y) $($z0 + $carrier.Z).5 {$($carrier.Nbt)}" -Pattern 'Summoned' | Out-Null
    }
    Add-SmokeFramedMaps @("$($x0 + 2) $($z0 + 8)", "$($x0 + 13) $($z0 + 8)")
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'carriers' -Count $carriers.Count
    $offset = Get-SmokeLogOffset
    Set-SmokeConfig (Get-SmokeCarrierRules -Remove $true) | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'carriers' -Count 0
    $log = (Get-ServerLogText $serverDir).Substring($offset)
    foreach ($carrier in $carriers) {
        $x = $x0 + $carrier.X
        $y = $carrier.Y
        $z = $z0 + $carrier.Z
        if ($log -notmatch "removed minecraft:$($carrier.Type) at minecraft:overworld $x $y $z\b") { throw "No removal of the $($carrier.Type) at $x $y $z is logged." }
        $items = Get-SmokeGroundItems -From "$($x - 2) $($y - 1) $($z - 2)" -To "$($x + 2) $($y + 3) $($z + 2)"
        if ($items -ne "items $($carrier.Drops)".Trim()) { throw "The removed $($carrier.Type) dropped '$items', expected '$($carrier.Drops)'." }
    }
    Invoke-SmokeRcon -Command 'cqtest mapmarkers' -Pattern '^mapmarkers 0\b' | Out-Null
    $tnt = Invoke-SmokeRcon -Command "execute if entity @e[type=minecraft:tnt,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16]" -Pattern '^Test (passed|failed)'
    if ($tnt -notmatch '^Test failed') { throw 'Removing the TNT minecart primed its TNT.' }

    $box = "x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16"
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:item,$box]" -Pattern 'Killed' | Out-Null
    Invoke-SmokeRcon -Command "fill $x0 205 $($z0 + 1) $($x0 + 15) 205 $($z0 + 10) minecraft:air" -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command "fill $($x0 + 5) 211 $($z0 + 5) $($x0 + 11) 211 $($z0 + 11) minecraft:air" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    # The second item of each throws as it drops: the first one is on the ground and no longer on the
    # entity, which stays with the other two.
    Add-SmokeExpectedError '/ERROR\].* carriers: could not remove minecraft:\w+ at minecraft:overworld 42[45]\d 200 40[01]\d: an error was thrown'
    $offset = Get-SmokeLogOffset
    $throwing = Get-SmokeItemNbt $versionSettings 'minecraft:stick' -Name 'cq-throw'
    $bread = Get-SmokeItemNbt $versionSettings 'minecraft:bread'
    $slots = @{}
    foreach ($first in 0, 2) {
        $slots[$first] = "$(Get-SmokeItemNbt $versionSettings 'minecraft:diamond' -Slot $first),$(Get-SmokeItemNbt $versionSettings 'minecraft:stick' -Slot ($first + 1) -Name 'cq-throw'),$(Get-SmokeItemNbt $versionSettings 'minecraft:emerald' -Slot ($first + 2))"
    }
    $throwers = @(
        @{ Type = $smokeChestBoat; X = 2; Z = 3; Path = 'Items'; First = 'diamond'; Nbt = "Items:[$($slots[0])]" }
        @{ Type = 'armor_stand'; X = 7; Z = 3; Path = Get-SmokeEquipmentPath $versionSettings Armor; First = 'iron_boots'
            Nbt = Get-SmokeEquipmentNbt $versionSettings @{ feet = Get-SmokeItemNbt $versionSettings 'minecraft:iron_boots'; chest = $throwing; head = $emerald } }
        @{ Type = 'item_frame'; X = 13; Z = 3; Path = 'Item'; Nbt = "$frame,Item:$throwing" }
        @{ Type = 'villager'; X = 2; Z = 8; Path = 'Inventory'; First = 'diamond'
            Nbt = "NoAI:1b,Inventory:[$(Get-SmokeItemNbt $versionSettings 'minecraft:diamond'),$throwing,$emerald]" }
        @{ Type = 'donkey'; X = 7; Z = 8; Path = 'Items'; First = 'diamond'; Nbt = "NoAI:1b,ChestedHorse:1b,Items:[$($slots[2])]" }
        @{ Type = 'allay'; X = 13; Z = 8; Path = 'Inventory'; Nbt = "NoAI:1b,Inventory:[$throwing]" }
        @{ Type = 'vindicator'; X = 2; Z = 13; Path = Get-SmokeEquipmentPath $versionSettings Hand; First = 'bread'
            Nbt = "NoAI:1b,$(Get-SmokeEquipmentNbt $versionSettings @{ mainhand = $bread; offhand = $throwing } -Chances @{ mainhand = 2; offhand = 2 })" }
        # Its saddle drops after its equipment, so it is not on the ground when the equipment throws.
        @{ Type = 'strider'; X = 8; Z = 13; Path = Get-SmokeEquipmentPath $versionSettings Hand
            Nbt = "NoAI:1b,$(Get-SmokeEquipmentNbt $versionSettings @{ mainhand = $throwing } -Chances @{ mainhand = 2 } -Saddle strider)" }
    )
    foreach ($thrower in $throwers) {
        Invoke-SmokeRcon -Command "summon minecraft:$($thrower.Type) $($x0 + $thrower.X).5 200 $($z0 + $thrower.Z).5 {$($thrower.Nbt)}" -Pattern 'Summoned' | Out-Null
    }
    foreach ($thrower in $throwers) {
        $type = $thrower.Type
        Wait-SmokeLog -Offset $offset -Pattern "could not remove minecraft:$type at minecraft:overworld .*: an error was thrown, and part of what it held may be on the ground" | Out-Null
        $kept = Invoke-SmokeRcon -Command "data get entity @e[type=minecraft:$type,$box,limit=1] $($thrower.Path)" -Pattern 'cq-throw'
        $x = $x0 + $thrower.X
        $z = $z0 + $thrower.Z
        $items = Get-SmokeGroundItems -From "$($x - 2) 199 $($z - 2)" -To "$($x + 2) 203 $($z + 2)"
        $expected = if ($thrower.First) { "items minecraft:$($thrower.First)=1" } else { 'items' }
        if ($items -ne $expected) { throw "The $type whose item threw dropped '$items', expected '$expected'." }
        if ($thrower.First -and $kept -match "minecraft:$($thrower.First)\b") { throw "The $type still holds what it dropped: $kept" }
        if ($thrower.Nbt.Contains('minecraft:emerald') -and $kept -notmatch 'minecraft:emerald') { throw "The $type lost the item after the one that threw: $kept" }
    }
    $saddlePath, $saddleKept = if ($versionSettings.Nbt1215) { 'equipment.saddle.id', '"minecraft:saddle"$' } else { 'Saddle', ': 1b$' }
    $saddle = Invoke-SmokeRcon -Command "data get entity @e[type=minecraft:strider,$box,limit=1] $saddlePath"
    if ($saddle -notmatch $saddleKept) { throw "The strider whose item threw lost its saddle: $saddle" }
    # The game drops their items as they are killed: the item is renamed first, to throw no more.
    foreach ($thrower in $throwers) {
        $selector = "@e[type=minecraft:$($thrower.Type),$box,limit=1]"
        Invoke-SmokeRcon -Command "data merge entity $selector {$($thrower.Nbt.Replace('cq-throw', 'cq-kept'))}" -Pattern 'Modified entity data' | Out-Null
        Invoke-SmokeRcon -Command "kill $selector" -Pattern 'Killed' | Out-Null
    }
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'carriers' -Count 0
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:item,$box]" -Pattern 'Killed' | Out-Null

    # The contents of a chest boat and of a chest minecart drop whatever doEntityDrops says.
    Set-SmokeGameRule doEntityDrops false
    try {
        Set-SmokeConfig (Get-SmokeCarrierRules -Remove $false) | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:item_frame $($x0 + 13).5 200 $($z0 + 8).5 {$($frames['13 8'])}" -Pattern 'Summoned' | Out-Null
        Add-SmokeFramedMaps "$($x0 + 13) $($z0 + 8)"
        Invoke-SmokeRcon -Command "summon minecraft:armor_stand $($x0 + 7).5 200 $($z0 + 7).5 {$(Get-SmokeEquipmentNbt $versionSettings @{ head = $helmet })}" -Pattern 'Summoned' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:tnt_minecart $($x0 + 2).5 200 $($z0 + 3).5" -Pattern 'Summoned' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:$smokeBoat $($x0 + 12).5 200 $($z0 + 3).5" -Pattern 'Summoned' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:vindicator $($x0 + 12).5 200 $($z0 + 12).5 {NoAI:1b,$(Get-SmokeEquipmentNbt $versionSettings @{ mainhand = $sword } -Chances @{ mainhand = 2 })}" -Pattern 'Summoned' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:enderman $($x0 + 2).5 200 $($z0 + 8).5 {$enderman}" -Pattern 'Summoned' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:falling_block $($x0 + 7).5 200 $($z0 + 3).5 {$falling}" -Pattern 'Summoned' | Out-Null
        $diamonds = "Items:[$(Get-SmokeItemNbt $versionSettings 'minecraft:diamond' -Count 5 -Slot 0)]"
        Invoke-SmokeRcon -Command "summon minecraft:$smokeChestBoat $($x0 + 7).5 200 $($z0 + 12).5 {$diamonds}" -Pattern 'Summoned' | Out-Null
        Invoke-SmokeRcon -Command "summon minecraft:chest_minecart $($x0 + 2).5 200 $($z0 + 12).5 {$($diamonds.Replace('diamond', 'emerald'))}" -Pattern 'Summoned' | Out-Null
        $offset = Get-SmokeLogOffset
        Set-SmokeConfig (Get-SmokeCarrierRules -Remove $true) | Out-Null
        # With the position: the limit of 0 also removes the falling blocks of the world generation.
        $removed = @{
            item_frame = @(13, 8); armor_stand = @(7, 7); tnt_minecart = @(2, 3); $smokeBoat = @(12, 3); vindicator = @(12, 12)
            enderman = @(2, 8); falling_block = @(7, 3); $smokeChestBoat = @(7, 12); chest_minecart = @(2, 12)
        }
        foreach ($type in $removed.Keys) {
            $at = "$($x0 + $removed[$type][0]) 200 $($z0 + $removed[$type][1])"
            Wait-SmokeLog -Offset $offset -Pattern "removed minecraft:$type at minecraft:overworld $at\b" | Out-Null
        }
        Wait-SmokeCount -X $x0 -Z $z0 -Rule 'carriers' -Count 0
        $items = Get-SmokeGroundItems -From "$x0 199 $z0" -To "$($x0 + 15) 203 $($z0 + 15)"
        if ($items -ne 'items minecraft:diamond=5 minecraft:emerald=5') { throw "With doEntityDrops off, the removed entities dropped '$items', expected only what the chest vehicles held." }
        Invoke-SmokeRcon -Command 'cqtest mapmarkers' -Pattern '^mapmarkers 0\b' | Out-Null
    } finally {
        Set-SmokeGameRule doEntityDrops true
    }
    Write-Host '  a chest boat, a TNT minecart, an item frame, an armor stand, a villager, a donkey, an enderman and a falling block were removed with what they carried on the ground, once each; two falling blocks the game would not drop dropped nothing; a fixed frame dropped nothing, a frame with a drop chance of 0 kept its item off the ground, and the maps of a fixed frame and of a plain one lost their markers'
    Write-Host '  eight kinds of entities stayed when their second item, or their only one, threw as it dropped: each item was once on the ground or still on the entity; with doEntityDrops off, a chest boat and a chest minecart dropped their contents alone, and an item frame, an armor stand, a TNT minecart, a boat, a vindicator, an enderman and a falling block nothing'
}

function Invoke-SmokeLoadRemoval {
    # Chunk 270 240, far from the two clients: only forceload loads it.
    $x = 4320
    $z = 3840
    Set-SmokeConfig (Get-SmokeRemovalRules -Remove $false -CowLimit 2) | Out-Null
    Invoke-SmokeRcon -Command "forceload add $x $z" -Pattern '^Marked chunk' | Out-Null
    Wait-SmokeLoaded @("$x 200 $z")
    Clear-SmokeWildEntities -X $x -Z $z
    for ($i = 0; $i -lt 5; $i++) {
        Invoke-SmokeRcon -Command "summon minecraft:cow $($x + 2 + 2 * $i).5 200 $($z + 8).5 {NoAI:1b}" -Pattern 'Summoned' | Out-Null
    }
    Wait-SmokeCount -X $x -Z $z -Rule 'cows' -Count 5
    Invoke-SmokeRcon -Command "forceload remove $x $z" -Pattern '^Unmarked chunk' | Out-Null
    # Selectors stop finding the cows as soon as the chunk loses its ticket, while they stay in memory
    # until the chunk unloads; the count only drops when they leave memory.
    Wait-SmokeCount -X $x -Z $z -Rule 'cows' -Count 0 -Seconds 60
    Invoke-SmokeRcon -Command "forceload add $x $z" -Pattern '^Marked chunk' | Out-Null
    Wait-SmokeCount -X $x -Z $z -Rule 'cows' -Count 5 -Seconds 30
    Write-Host '  the cows of a chunk left the count when it unloaded and came back when it loaded'
    Invoke-SmokeRcon -Command "forceload remove $x $z" -Pattern '^Unmarked chunk' | Out-Null
    Wait-SmokeCount -X $x -Z $z -Rule 'cows' -Count 0 -Seconds 60
    $offset = Get-SmokeLogOffset
    Set-SmokeConfig (Get-SmokeRemovalRules -Remove $true -Seconds 3600 -CowLimit 2) | Out-Null
    try {
        Invoke-SmokeRcon -Command "forceload add $x $z" -Pattern '^Marked chunk' | Out-Null
        Wait-SmokeLoaded @("$x 200 $z")
        Wait-SmokeCount -X $x -Z $z -Rule 'cows' -Count 2
        # By their exact height and z: wild cows of the next chunk can be removed too.
        $removed = [regex]::Matches((Get-ServerLogText $serverDir).Substring($offset), 'removed minecraft:cow at minecraft:overworld 43[23]\d 200 3848,').Count
        if ($removed -ne 3) { throw "Loading the chunk removed $removed cows, expected 3." }
    } finally {
        Invoke-SmokeRcon -Command "forceload remove $x $z" | Out-Null
    }
    Write-Host '  loading a chunk over a limit removed its excess cows at once, with the next pass an hour away'
}

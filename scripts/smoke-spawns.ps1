# Spawn scenarios of the production-JAR smoke test, dot-sourced by smoke-scenarios.ps1 with the same
# variables, in the chunk of Invoke-SmokeDenialSources of smoke-actions.ps1, with PlainBot in it.
# With the rules of that function, over limits of 0: a trial spawner (from 1.21) spawns its breeze, a
# ghastling leaves its dried ghast (from 1.21.6), and PlainBot frees a copper golem from its statue
# with an axe (from 1.21.9).
# With rules of their own: a slime that dies over a limit of 0 splits into none, a cow egg used on a
# cow at the limit gives no baby and stays in the hand, PlainBot shears a mooshroom into a cow over the
# limit, an allay that dances to a jukebox is duplicated with an amethyst shard over a limit of 0, a
# sniffer egg, a turtle egg and frogspawn hatch and a bee leaves its hive over limits of 0, and RiderBot,
# which left the game on a pig that carries another one, comes back riding it over a limit of 0.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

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

function Wait-SmokeSparedSpawn {
    # Waits for a mob in the chunk of Invoke-SmokeSpawns, kills it, and checks none of the rule was
    # refused after $Offset. The box starts at the platform: wild mobs can live on the ground below.
    param([string]$Rule, [string]$Type, [int]$Offset, [string]$What)
    Wait-Smoke -Milliseconds 250 -Otherwise "Not there after 15 s: $What." -Until {
        $killed = Invoke-SmokeRcon -Command "kill @e[type=$Type,x=4192,y=190,z=4000,dx=16,dy=40,dz=16]" -Pattern '^Killed|^No entity was found'
        if ((Get-ServerLogText $serverDir).Substring($Offset) -match "Refused \d+ $Rule") { throw "Refused: $What." }
        $killed -match '^Killed'
    } | Out-Null
}

function Invoke-SmokeHatching {
    # The block is gone when its young is added. A command would let it through: the test mod gives the
    # ticks outside of one.
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'setblock 4198 200 4003 minecraft:sniffer_egg[hatch=2]' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest blocktick 4198 200 4003' -Pattern '^block tick asked$' | Out-Null
    Wait-SmokeSparedSpawn -Rule 'sniffers' -Type 'minecraft:sniffer' -Offset $offset -What 'the sniffer of an egg'
    # Turtle eggs only crack on sand.
    Invoke-SmokeRcon -Command 'setblock 4198 200 4003 minecraft:sand' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4198 201 4003 minecraft:turtle_egg[hatch=2]' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest randomticks 4198 201 4003' -Pattern '^random ticks asked$' | Out-Null
    Wait-SmokeSparedSpawn -Rule 'turtles' -Type 'minecraft:turtle' -Offset $offset -What 'the turtle of an egg'
    # Frogspawn lies on water, here in a stone pit.
    Invoke-SmokeRcon -Command 'fill 4197 200 4002 4199 200 4004 minecraft:stone' -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4198 200 4003 minecraft:water' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4198 201 4003 minecraft:frogspawn' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest blocktick 4198 201 4003' -Pattern '^block tick asked$' | Out-Null
    Wait-SmokeSparedSpawn -Rule 'tadpoles' -Type 'minecraft:tadpole' -Offset $offset -What 'the tadpoles of frogspawn'
    Invoke-SmokeRcon -Command 'fill 4197 200 4002 4199 201 4004 minecraft:air' -Pattern 'Successfully filled' | Out-Null
    Write-Host '  a sniffer egg, a turtle egg and frogspawn hatched over limits of 0'
}

function Set-SmokeBeehive {
    # A hive with one bee in it, which leaves after $Ticks.
    param([string]$Bee, [int]$Ticks, [int]$Honey)
    $bees = if ($versionSettings.ItemComponents) { "bees:[{entity_data:$Bee,ticks_in_hive:0,min_ticks_in_hive:$Ticks}]" } else { "Bees:[{EntityData:$Bee,TicksInHive:0,MinOccupationTicks:$Ticks}]" }
    Invoke-SmokeRcon -Command "setblock 4198 201 4004 minecraft:beehive[facing=north,honey_level=$Honey]{$bees}" -Pattern 'Changed the block' | Out-Null
}

function Invoke-SmokeBeehive {
    # Bees stay in at night.
    Invoke-SmokeRcon -Command 'time set day' -Pattern '^Set ' | Out-Null
    $offset = Get-SmokeLogOffset
    Set-SmokeBeehive -Bee '{id:"minecraft:bee",HasNectar:1b}' -Ticks 0 -Honey 0
    Wait-SmokeSparedSpawn -Rule 'bees' -Type 'minecraft:bee' -Offset $offset -What 'the bee of a hive'
    # The nectar gives one or, rarely, two of honey, once.
    $honey = 1, 2 | Where-Object { (Invoke-SmokeRcon -Command "execute if block 4198 201 4004 minecraft:beehive[honey_level=$_]" -Pattern '^Test (passed|failed)') -match '^Test passed' }
    if (-not $honey) { throw 'The hive does not have the honey of one trip.' }
    Invoke-SmokeRcon -Command 'setblock 4198 201 4004 minecraft:air' -Pattern 'Changed the block' | Out-Null

    # Taking honey without a campfire lets all the bees out at once.
    Set-SmokeBeehive -Bee '{id:"minecraft:bee",NoAI:1b}' -Ticks 99999 -Honey 5
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:glass_bottle' -Pattern '^Replaced (a|1) slot' | Out-Null
    Send-SmokeBotUse -Name 'PlainBot' -X 4198 -Y 201 -Z 4004
    Wait-SmokeSparedSpawn -Rule 'bees' -Type 'minecraft:bee' -Offset $offset -What 'the bee of an emptied hive'
    Invoke-SmokeRcon -Command 'clear PlainBot' -Pattern '^Removed' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4198 201 4004 minecraft:air' -Pattern 'Changed the block' | Out-Null
    Write-Host '  a bee left its hive over a limit of 0, and brought its honey once; another left a hive a player emptied'
}

function Invoke-SmokeTrialSpawner {
    # In the chunk of Invoke-SmokeDenialSources, with its rules.
    $x0 = 4192
    $z0 = 4000
    # A trial spawner refused its mob would count it as beaten and give its reward: the breeze it
    # spawns over the limit of 0 is let through. Breezes never spawn on their own.
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'fill 4203 200 4003 4207 202 4005 minecraft:air' -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    Set-SmokeGameRule doMobSpawning true
    $breeze = '{id:"minecraft:breeze",Pos:[4206.5d,200.0d,4004.5d],NoAI:1b}'
    Invoke-SmokeRcon -Command "setblock 4204 200 4004 minecraft:trial_spawner{spawn_data:{entity:$breeze},normal_config:{total_mobs:1.0f,simultaneous_mobs:1.0f}}" -Pattern 'Changed the block' | Out-Null
    try {
        Wait-SmokeCount -X $x0 -Z $z0 -Rule 'breezes' -Count 1 -Seconds 20
    } finally {
        Invoke-SmokeRcon -Command 'setblock 4204 200 4004 minecraft:air' -Pattern 'Changed the block' | Out-Null
        Set-SmokeGameRule doMobSpawning false
    }
    if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ breezes') { throw 'The mob of a trial spawner was refused.' }
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:breeze,x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16]" -Pattern 'Killed' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'breezes' -Count 0
    Write-Host '  a trial spawner spawned its breeze over a limit of 0'
}

function Invoke-SmokeDriedGhast {
    # In the chunk of Invoke-SmokeDenialSources, with its rules. A command would let the ghastling through: the
    # test mod gives the soaked block its tick outside of one.
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'setblock 4198 200 4003 minecraft:dried_ghast[hydration=3,waterlogged=true]' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'cqtest blocktick 4198 200 4003' -Pattern '^block tick asked$' | Out-Null
    Wait-SmokeCount -X 4192 -Z 4000 -Rule 'ghastlings' -Count 1
    if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ ghastlings') { throw 'The ghastling was refused.' }
    Invoke-SmokeRcon -Command 'kill @e[type=minecraft:happy_ghast]' -Pattern 'Killed' | Out-Null
    Invoke-SmokeRcon -Command 'fill 4196 200 4001 4200 201 4005 minecraft:air replace minecraft:water' | Out-Null
    Write-Host '  a ghastling that left its dried ghast was let through over a limit of 0'
}

function Invoke-SmokeCopperGolem {
    # In the chunk of Invoke-SmokeDenialSources, with its rules and PlainBot at 4200 4008.
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'setblock 4201 200 4010 minecraft:copper_golem_statue' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:iron_axe' -Pattern '^Replaced (a|1) slot' | Out-Null
    Send-SmokeBotUse -Name 'PlainBot' -X 4201 -Y 200 -Z 4010
    Wait-SmokeCount -X 4192 -Z 4000 -Rule 'coppers' -Count 1
    Assert-SmokeBlock -X 4201 -Y 200 -Z 4010 -Block 'minecraft:air'
    if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ coppers') { throw 'The copper golem was refused.' }
    Invoke-SmokeRcon -Command 'kill @e[type=minecraft:copper_golem]' -Pattern 'Killed' | Out-Null
    Write-Host '  a copper golem freed from its statue by a player was let through over a limit of 0'
}

$spawnRules = @'
{
  "alerts": {"cooldownSeconds": 0, "maxLinesPerMinute": 1000},
  "actions": {"denyEntities": {"enabled": true}},
  "rules": [
    {"name": "cows", "kind": "entities", "targets": ["minecraft:cow"], "limit": 2},
    {"name": "slimes", "kind": "entities", "targets": ["minecraft:slime"], "limit": 0},
    {"name": "allays", "kind": "entities", "targets": ["minecraft:allay"], "limit": 0},
    {"name": "sniffers", "kind": "entities", "targets": ["minecraft:sniffer"], "limit": 0},
    {"name": "turtles", "kind": "entities", "targets": ["minecraft:turtle"], "limit": 0},
    {"name": "tadpoles", "kind": "entities", "targets": ["minecraft:tadpole"], "limit": 0},
    {"name": "bees", "kind": "entities", "targets": ["minecraft:bee"], "limit": 0}
  ]
}
'@

function Invoke-SmokeSpawns {
    # The 3 cows of Invoke-SmokeDenials are still there, over the limit of 2.
    $x0 = 4192
    $z0 = 4000
    $chunk = 'minecraft:overworld, chunk 262 250'
    $box = "x=$x0,y=190,z=$z0,dx=16,dy=40,dz=16"
    Set-SmokeConfig $spawnRules | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 3

    # From 1.21.2 a slime splits through the method that converts a mob, whose results are let through.
    # Size 1 is the second smallest: it splits.
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'summon minecraft:slime 4204.5 200 4005.5 {NoAI:1b,Size:1,Tags:["cq_split"]}' -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'slimes' -Count 1
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_split]' -Pattern 'Killed' | Out-Null
    Wait-SmokeRefusal -Rule 'slimes' -Chunk $chunk -Offset $offset -What 'the slimes of a split'
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'slimes' -Count 0
    Invoke-SmokeRcon -Command "execute if entity @e[type=minecraft:slime,$box]" -Pattern '^Test failed' | Out-Null
    Write-Host '  a slime that died over a limit of 0 split into none'

    $offset = Get-SmokeLogOffset
    $botOffset = (Get-JoinBotLog $serverDir 'PlainBot').Length
    Invoke-SmokeRcon -Command 'summon minecraft:cow 4200.5 200 4010.5 {NoAI:1b,Tags:["cq_parent"]}' -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 4
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:cow_spawn_egg' -Pattern '^Replaced (a|1) slot' | Out-Null
    Send-SmokeBotUseOnEntity -Name 'PlainBot' -Offset $botOffset -Type 'minecraft:cow' -At '4200.5 200.0 4010.5'
    Wait-SmokeRefusal -Rule 'cows' -Chunk $chunk -Offset $offset -What 'the baby of a cow egg used on a cow'
    Assert-SmokeHolds -Name 'PlainBot' -Item 'minecraft:cow_spawn_egg' -Count 1
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 4
    Invoke-SmokeRcon -Command 'kill @e[tag=cq_parent]' -Pattern 'Killed' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 3
    Write-Host '  a cow egg used on a cow at the limit gave no baby and stayed in the hand'

    # A player's shears take another path than a dispenser's on Forge up to 1.21.1 and on NeoForge 1.20.2.
    $offset = Get-SmokeLogOffset
    $botOffset = (Get-JoinBotLog $serverDir 'PlainBot').Length
    Invoke-SmokeRcon -Command 'summon minecraft:mooshroom 4200.5 200 4010.5 {NoAI:1b}' -Pattern 'Summoned' | Out-Null
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:shears' -Pattern '^Replaced (a|1) slot' | Out-Null
    Send-SmokeBotUseOnEntity -Name 'PlainBot' -Offset $botOffset -Type 'minecraft:mooshroom' -At '4200.5 200.0 4010.5'
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 4
    if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ cows') { throw 'The cow of a mooshroom sheared by a player was refused.' }
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:cow,$box,tag=!cq_still]" -Pattern 'Killed' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'cows' -Count 3
    Write-Host '  a mooshroom sheared by a player became a cow over the limit'

    # The allay needs its AI to dance: a glass box keeps it within reach. A shard it is given before it
    # dances goes to its hand, and the next one is for the duplication.
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'fill 4199 200 4004 4201 202 4006 minecraft:glass hollow' -Pattern 'Successfully filled' | Out-Null
    $botOffset = (Get-JoinBotLog $serverDir 'PlainBot').Length
    Invoke-SmokeRcon -Command 'summon minecraft:allay 4200.5 201 4005.5' -Pattern 'Summoned' | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'allays' -Count 1
    Invoke-SmokeRcon -Command 'setblock 4202 200 4008 minecraft:jukebox' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:music_disc_cat' -Pattern '^Replaced (a|1) slot' | Out-Null
    Send-SmokeBotUse -Name 'PlainBot' -X 4202 -Y 200 -Z 4008
    Wait-Smoke -Milliseconds 250 -Otherwise 'PlainBot did not put its disc in the jukebox in 15 s.' -Until {
        (Invoke-SmokeRcon -Command 'data get block 4202 200 4008 RecordItem') -match 'music_disc_cat'
    } | Out-Null
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:amethyst_shard 64' -Pattern '^Replaced (a|1) slot' | Out-Null
    Wait-Smoke -Seconds 30 -Milliseconds 0 -Otherwise 'The allay was not duplicated in 30 s.' -Until {
        Send-SmokeBotUseOnEntity -Name 'PlainBot' -Offset $botOffset -Type 'minecraft:allay' -At '4200.5 201.0 4005.5'
        Start-Sleep -Milliseconds 500
        $allays = Invoke-SmokeRcon -Command "execute if entity @e[type=minecraft:allay,$box]" -Pattern '^Test (passed|failed)'
        if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ allays') { throw 'The duplicated allay was refused.' }
        $allays -match 'count: 2\b'
    } | Out-Null
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'allays' -Count 2
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:allay,$box]" -Pattern 'Killed' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4202 200 4008 minecraft:air' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'fill 4199 200 4004 4201 202 4006 minecraft:air' -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:air' -Pattern '^Replaced (a|1) slot' | Out-Null
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:item,$box]" | Out-Null
    Write-Host '  a dancing allay was duplicated over a limit of 0'

    Invoke-SmokeHatching
    Invoke-SmokeBeehive
}

function Invoke-SmokeMountBack {
    # The game saves the mount of a player who leaves with the player, and adds it back when they return.
    param([string]$JavaExe)
    $name = 'RiderBot'
    $bot = $null
    Clear-SmokeWildEntities -X 4192 -Z 4000 -Types 'minecraft:pig'
    Set-SmokeConfig ($spawnRules -replace '"minecraft:slime"', '"minecraft:pig"' -replace '"slimes"', '"pigs"') | Out-Null
    $offset = Get-SmokeLogOffset
    try {
        foreach ($visit in 1, 2) {
            $visitOffset = Get-SmokeLogOffset
            $bot = Start-JoinBotProcess -JavaExe $JavaExe -ClassDir 'join-bot' -WorkDir $serverDir -Port $ServerPort `
                -Protocol $versionSettings.Protocol -Name $name -StaySeconds 120 -ViewDistance 2
            Wait-SmokeLog -Offset $visitOffset -Pattern "$name\[[^\]]*\] logged in" -Seconds 60 | Out-Null
            if ($visit -eq 1) {
                Move-SmokeBot -Name $name -Position '4203.5 200.0 4005.5'
                Invoke-SmokeRcon -Command 'summon minecraft:pig 4203.5 200 4005.5 {NoAI:1b,Tags:["cq_mount"],Passengers:[{id:"minecraft:pig",NoAI:1b,Tags:["cq_passenger"]}]}' -Pattern 'Summoned' | Out-Null
                Invoke-SmokeRcon -Command "ride $name mount @e[tag=cq_mount,limit=1]" -Pattern 'started riding' | Out-Null
            } else {
                Invoke-SmokeRcon -Command "execute as $name on vehicle if entity @s[tag=cq_mount] on passengers if entity @s[tag=cq_passenger]" -Pattern '^Test passed' | Out-Null
            }
            Wait-JoinBotLog -Name $name -Pattern 'joined the world'
            Invoke-SmokeRcon -Command "tellraw $name `"joinbot:leave`"" -Pattern '^$' | Out-Null
            Assert-JoinBotLeft -Process $bot -WorkDir $serverDir -Name $name -Seconds 15
            Wait-SmokeLog -Offset $visitOffset -Pattern "$name left the game" | Out-Null
            # Gone with the player: the next visit is the game adding it back.
            Invoke-SmokeRcon -Command 'execute if entity @e[tag=cq_mount]' -Pattern '^Test failed' | Out-Null
            Wait-SmokeCount -X 4192 -Z 4000 -Rule 'pigs' -Count 0
        }
    } finally {
        if ($bot) { Stop-ProcessTree $bot }
    }
    if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ pigs') { throw 'The mount of a player who came back was refused.' }
    Write-Host '  the pig a player had left the game on came back with them and its passenger over a limit of 0'
}

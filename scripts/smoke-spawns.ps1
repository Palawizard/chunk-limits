# Spawn scenarios of the production-JAR smoke test, dot-sourced by smoke-scenarios.ps1 with the same
# variables, in the chunk of Invoke-SmokeDenialSources of smoke-actions.ps1, with PlainBot in it.
# With the rules of that function, over limits of 0: a trial spawner (from 1.21) spawns its breeze, a
# ghastling leaves its dried ghast (from 1.21.6), and PlainBot frees a copper golem from its statue
# with an axe (from 1.21.9).
# With rules of their own: a slime that dies over a limit of 0 splits into none, a cow egg used on a
# cow at the limit gives no baby and stays in the hand, and an allay that dances to a jukebox is
# duplicated with an amethyst shard over a limit of 0.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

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
    {"name": "allays", "kind": "entities", "targets": ["minecraft:allay"], "limit": 0}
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
    $deadline = (Get-Date).AddSeconds(15)
    while ((Invoke-SmokeRcon -Command 'data get block 4202 200 4008 RecordItem') -notmatch 'music_disc_cat') {
        if ((Get-Date) -gt $deadline) { throw 'PlainBot did not put its disc in the jukebox in 15 s.' }
        Start-Sleep -Milliseconds 250
    }
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:amethyst_shard 64' -Pattern '^Replaced (a|1) slot' | Out-Null
    $deadline = (Get-Date).AddSeconds(30)
    do {
        if ((Get-Date) -gt $deadline) { throw 'The allay was not duplicated in 30 s.' }
        Send-SmokeBotUseOnEntity -Name 'PlainBot' -Offset $botOffset -Type 'minecraft:allay' -At '4200.5 201.0 4005.5'
        Start-Sleep -Milliseconds 500
        $allays = Invoke-SmokeRcon -Command "execute if entity @e[type=minecraft:allay,$box]" -Pattern '^Test (passed|failed)'
        if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Refused \d+ allays') { throw 'The duplicated allay was refused.' }
    } until ($allays -match 'count: 2\b')
    Wait-SmokeCount -X $x0 -Z $z0 -Rule 'allays' -Count 2
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:allay,$box]" -Pattern 'Killed' | Out-Null
    Invoke-SmokeRcon -Command 'setblock 4202 200 4008 minecraft:air' -Pattern 'Changed the block' | Out-Null
    Invoke-SmokeRcon -Command 'fill 4199 200 4004 4201 202 4006 minecraft:air' -Pattern 'Successfully filled' | Out-Null
    Invoke-SmokeRcon -Command 'item replace entity PlainBot weapon.mainhand with minecraft:air' -Pattern '^Replaced (a|1) slot' | Out-Null
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:item,$box]" | Out-Null
    Write-Host '  a dancing allay was duplicated over a limit of 0'
}

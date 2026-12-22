# What differs between Minecraft versions for the smoke test, dot-sourced by prod-smoke.ps1: Java, the
# protocol the headless client speaks, the datapack format, and how a command writes an item, a text,
# the equipment of a mob or a game rule. Works on Windows PowerShell 5.1 and on PowerShell 7.

# Java and DataPackFormat are the java_version and the data pack_version of the version.json in the
# server JAR.
$minecraftVersions = @{
    '1.20' = @{ Java = 17; Protocol = 763; DataPackFormat = 15 }
    '1.20.1' = @{ Java = 17; Protocol = 763; DataPackFormat = 15 }
    '1.20.2' = @{ Java = 17; Protocol = 764; DataPackFormat = 18 }
    '1.20.3' = @{ Java = 17; Protocol = 765; DataPackFormat = 26 }
    '1.20.4' = @{ Java = 17; Protocol = 765; DataPackFormat = 26 }
    '1.20.5' = @{ Java = 21; Protocol = 766; DataPackFormat = 41 }
    '1.20.6' = @{ Java = 21; Protocol = 766; DataPackFormat = 41 }
    '1.21' = @{ Java = 21; Protocol = 767; DataPackFormat = 48 }
    '1.21.1' = @{ Java = 21; Protocol = 767; DataPackFormat = 48 }
    '1.21.2' = @{ Java = 21; Protocol = 768; DataPackFormat = 57 }
    '1.21.3' = @{ Java = 21; Protocol = 768; DataPackFormat = 57 }
    '1.21.4' = @{ Java = 21; Protocol = 769; DataPackFormat = 61 }
    '1.21.5' = @{ Java = 21; Protocol = 770; DataPackFormat = 71 }
    '1.21.6' = @{ Java = 21; Protocol = 771; DataPackFormat = 80 }
    '1.21.7' = @{ Java = 21; Protocol = 772; DataPackFormat = 81 }
    '1.21.8' = @{ Java = 21; Protocol = 772; DataPackFormat = 81 }
    '1.21.9' = @{ Java = 21; Protocol = 773; DataPackFormat = 88 }
    '1.21.10' = @{ Java = 21; Protocol = 773; DataPackFormat = 88 }
    '1.21.11' = @{ Java = 21; Protocol = 774; DataPackFormat = 94 }
    '26.1' = @{ Java = 25; Protocol = 775; DataPackFormat = 101 }
    '26.1.1' = @{ Java = 25; Protocol = 775; DataPackFormat = 101 }
    '26.1.2' = @{ Java = 25; Protocol = 775; DataPackFormat = 101 }
    '26.2' = @{ Java = 25; Protocol = 776; DataPackFormat = 107 }
    '26.3' = @{ Java = 25; Protocol = 777; DataPackFormat = 121 }
}

function Get-MinecraftVersionSettings {
    param([string]$Minecraft)
    if (-not $minecraftVersions.ContainsKey($Minecraft)) {
        throw "No smoke settings for Minecraft $Minecraft. Known versions: $($minecraftVersions.Keys -join ', ')."
    }
    $settings = $minecraftVersions[$Minecraft].Clone()
    $protocol = $settings.Protocol
    $settings.TickFreeze = $protocol -ge 765 # 1.20.3
    $settings.ItemComponents = $protocol -ge 766 # 1.20.5
    $settings.TrialSpawner = $protocol -ge 767 # 1.21, with its breeze
    $settings.BlockTagFolder = if ($protocol -ge 767) { 'block' } else { 'blocks' }
    $settings.FunctionFolder = if ($protocol -ge 767) { 'function' } else { 'functions' }
    $settings.BoatPerWood = $protocol -ge 768 # 1.21.2: one entity type per wood
    $settings.TeleportEventInDimension = $protocol -ge 768 # 1.21.2
    $settings.PauseWhenEmpty = $protocol -ge 768 # 1.21.2: a server without players stops its levels
    $settings.Nbt1215 = $protocol -ge 770 # 1.21.5: equipment and texts as compounds, frames by block_pos
    $settings.DriedGhast = $protocol -ge 771 # 1.21.6
    $settings.ForgeEventBusLogs = $protocol -lt 771 # Forge 1.21.6 has a new event bus, which logs no exception of a listener
    $settings.CopperGolem = $protocol -ge 773 # 1.21.9
    $settings.ForgeSilentRcon = $protocol -ge 766 # Forge 1.20.6 and later send no RCON packet for a command without output
    $settings.SulfurCube = $protocol -ge 776 # 26.2
    $settings.PackFormatRange = $protocol -ge 773 # 1.21.9
    $settings.SnakeCaseGameRules = $protocol -ge 774 # 1.21.11
    $settings.BlockStateId = $protocol -ge 777 # 26.3: the block of a block state is its id, not its Name
    # 26.3 no longer logs that the dimensions are saved: RCON stops after the save, thrown errors included,
    # which the smoke test looks for on their own.
    $settings.SavedPattern = if ($protocol -ge 777) { 'Saving chunks for level [\s\S]*Thread RCON Listener stopped' } else { 'All dimensions are saved' }
    return $settings
}

function Get-SmokePackMeta {
    param([hashtable]$Settings, [string]$Description)
    $format = $Settings.DataPackFormat
    $range = if ($Settings.PackFormatRange) { "`"min_format`": $format, `"max_format`": $format" } else { "`"pack_format`": $format" }
    return "{`"pack`": {$range, `"description`": `"$Description`"}}"
}

function Get-SmokeTextNbt {
    # A plain text as the NBT of a name: a JSON string before 1.21.5.
    param([hashtable]$Settings, [string]$Text)
    if ($Settings.Nbt1215) { return "`"$Text`"" }
    return "'`"$Text`"'"
}

function Get-SmokeItemNbt {
    # An item stack as the NBT of this version's commands, in a slot, with a name and with a level 1
    # enchantment when given.
    param([hashtable]$Settings, [string]$Id, [int]$Count = 1, [int]$Slot = -1, [string]$Name, [string]$Enchantment)
    $fields = @("id:`"$Id`"")
    if ($Slot -ge 0) { $fields = @("Slot:${Slot}b") + $fields }
    $extra = @()
    if ($Settings.ItemComponents) {
        $fields += "count:$Count"
        if ($Name) { $extra += "`"minecraft:custom_name`":$(Get-SmokeTextNbt $Settings $Name)" }
        if ($Enchantment) {
            $level = "{`"$Enchantment`":1}"
            if (-not $Settings.Nbt1215) { $level = "{levels:$level}" }
            $extra += "`"minecraft:enchantments`":$level"
        }
        if ($extra) { $fields += "components:{$($extra -join ',')}" }
    } else {
        $fields += "Count:${Count}b"
        if ($Name) { $extra += "display:{Name:$(Get-SmokeTextNbt $Settings $Name)}" }
        if ($Enchantment) { $extra += "Enchantments:[{id:`"$Enchantment`",lvl:1s}]" }
        if ($extra) { $fields += "tag:{$($extra -join ',')}" }
    }
    return "{$($fields -join ',')}"
}

function Get-SmokeEquipmentNbt {
    # What an entity wears and holds, by slot (mainhand, offhand, feet, legs, chest, head, and from
    # 1.21.5 body and saddle), and its saddle, with the drop chances given by slot. Before 1.21.5: two lists of items, two lists of
    # chances (0 for a slot without one), and the saddle as an item for a horse, as a flag for a
    # strider, kept whatever the chances.
    param([hashtable]$Settings, [hashtable]$Items = @{}, [hashtable]$Chances = @{}, [ValidateSet('', 'horse', 'strider')][string]$Saddle)
    $saddleItem = Get-SmokeItemNbt $Settings 'minecraft:saddle'
    $fields = @()
    if ($Settings.Nbt1215) {
        $worn = @($Items.Keys | Sort-Object | ForEach-Object { "${_}:$($Items[$_])" })
        $drops = @($Chances.Keys | Sort-Object | ForEach-Object { "${_}:$($Chances[$_])f" })
        if ($Saddle) {
            $worn += "saddle:$saddleItem"
            $drops += 'saddle:2f'
        }
        if ($worn) { $fields += "equipment:{$($worn -join ',')}" }
        if ($drops) { $fields += "drop_chances:{$($drops -join ',')}" }
        return $fields -join ','
    }
    foreach ($group in @{ Name = 'Hand'; Slots = 'mainhand', 'offhand' }, @{ Name = 'Armor'; Slots = 'feet', 'legs', 'chest', 'head' }) {
        if ($group.Slots | Where-Object { $Items.ContainsKey($_) }) {
            $worn = $group.Slots | ForEach-Object { if ($Items.ContainsKey($_)) { $Items[$_] } else { '{}' } }
            $fields += "$($group.Name)Items:[$($worn -join ',')]"
        }
        if ($group.Slots | Where-Object { $Chances.ContainsKey($_) }) {
            $drops = $group.Slots | ForEach-Object { if ($Chances.ContainsKey($_)) { "$($Chances[$_])f" } else { '0f' } }
            $fields += "$($group.Name)DropChances:[$($drops -join ',')]"
        }
    }
    if ($Saddle -eq 'horse') { $fields += "SaddleItem:$saddleItem" }
    if ($Saddle -eq 'strider') { $fields += 'Saddle:1b' }
    return $fields -join ','
}

function Get-SmokeEquipmentPath {
    # Where the entity data holds the items Get-SmokeEquipmentNbt gave: of the hands, of the armor.
    param([hashtable]$Settings, [ValidateSet('Hand', 'Armor')][string]$Group)
    if ($Settings.Nbt1215) { return 'equipment' }
    return "${Group}Items"
}

function Get-SmokeFrameNbt {
    # An item frame on the top of a block, at the position of the block above it.
    param([hashtable]$Settings, [int]$X, [int]$Y, [int]$Z)
    $block = if ($Settings.Nbt1215) { "block_pos:[I;$X,$Y,$Z]" } else { "TileX:$X,TileY:$Y,TileZ:$Z" }
    return "Facing:1b,Pos:[$X.5d,$Y.0d,$Z.5d],$block"
}

function Get-SmokeBlockStateNbt {
    param([hashtable]$Settings, [string]$Block)
    $tag = if ($Settings.BlockStateId) { 'id' } else { 'Name' }
    return "{${tag}:`"$Block`"}"
}

function Get-SmokeBoatType {
    param([hashtable]$Settings, [switch]$Chest)
    $type = if ($Chest) { 'chest_boat' } else { 'boat' }
    if ($Settings.BoatPerWood) { return "oak_$type" }
    return $type
}

function Get-SmokeGameRule {
    # The name of a game rule, given as it was before 1.21.11.
    param([hashtable]$Settings, [ValidateSet('doMobSpawning', 'doEntityDrops', 'doWeatherCycle')][string]$Rule)
    if (-not $Settings.SnakeCaseGameRules) { return $Rule }
    return @{ doMobSpawning = 'spawn_mobs'; doEntityDrops = 'entity_drops'; doWeatherCycle = 'advance_weather' }[$Rule]
}

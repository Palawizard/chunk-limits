# Marker scenarios of the production-JAR smoke test (CMD-04), dot-sourced by smoke-scenarios.ps1 with
# the same variables; Invoke-SmokeLimits runs them after the removal scenarios of smoke-removals.ps1.
# StaffBot alone gets a glass box around each of the top 3 hoppers and the outline on 3 of the cows,
# plus a label with its text. The boxes go after their lifetime of 3 s, then, with a lifetime of
# 60 s, on show off; the outlines when a new show replaces them and on show off, with one cow killed
# in between. StaffBot then sends PlainBot to an incident with execute as: the command node is
# checked on StaffBot. Last, StaffBot leaves the game with outlines on: no later scenario may use it.
# Works on Windows PowerShell 5.1 and on PowerShell 7.

function Get-SmokeMarkerRules {
    param([int]$Lifetime)
    return @"
{
  "alerts": {"cooldownSeconds": 0, "maxLinesPerMinute": 1000},
  "markers": {"lifetimeSeconds": $Lifetime, "maxPerShow": 3},
  "rules": [
    {"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hopper"], "limit": 2},
    {"name": "cows", "kind": "entities", "targets": ["minecraft:cow"], "limit": 2}
  ]
}
"@
}

function Get-SmokeMarkers {
    # The entities of one type a client got after $Offset of its log: id and position of each.
    param([string]$Name, [int]$Offset, [int]$Type)
    $text = (Get-JoinBotLog $serverDir $Name).Substring($Offset)
    return @([regex]::Matches($text, "(?m)entity add (\d+) type $Type at (\S+ \S+ \S+)\r?$") | ForEach-Object {
        [pscustomobject]@{ Id = $_.Groups[1].Value; At = $_.Groups[2].Value }
    })
}

function ConvertTo-SmokeVarIntHex {
    param([int]$Value)
    $hex = ''
    while ($Value -ge 0x80) {
        $hex += ($Value -band 0x7f -bor 0x80).ToString('x2')
        $Value = $Value -shr 7
    }
    return $hex + $Value.ToString('x2')
}

function Wait-SmokeMarkers {
    # Waits for the answer of show, then returns the markers: boxes first, the label last.
    param([string]$Answer, [int]$Offset, [int]$Box, [int]$Label, [int]$Boxes, [string]$LabelText)
    $labelBytes = -join ([System.Text.Encoding]::UTF8.GetBytes($LabelText) | ForEach-Object { $_.ToString('x2') })
    $glassBytes = ConvertTo-SmokeVarIntHex (Get-SmokeProtocolId -Kind block -Id 'minecraft:glass')
    # The same answer may be earlier in the log: only the part after the offset counts.
    Wait-SmokeBotLine -Name 'StaffBot' -Offset $Offset -Pattern ([regex]::Escape("chat: [Chunk Limits] $Answer")) -Seconds 30 -Otherwise "StaffBot got no '$Answer' after 30 s."
    $gotBoxes = @(Get-SmokeMarkers -Name 'StaffBot' -Offset $Offset -Type $Box)
    $gotLabels = @(Get-SmokeMarkers -Name 'StaffBot' -Offset $Offset -Type $Label)
    if ($gotBoxes.Count -ne $Boxes -or $gotLabels.Count -ne 1) {
        throw "StaffBot got $($gotBoxes.Count) box(es) and $($gotLabels.Count) label(s) for '$Answer', expected $Boxes and 1."
    }
    $text = (Get-JoinBotLog $serverDir 'StaffBot').Substring($Offset)
    foreach ($marker in @($gotBoxes) + @($gotLabels)) {
        if ($text -notmatch "(?m)entity data $($marker.Id) ([0-9a-f]+)\r?$") { throw "StaffBot got no data for marker $($marker.Id)." }
        # The box shows glass, by the protocol id of its block state, and the label its text.
        $want = if ($gotLabels -contains $marker) { $labelBytes } else { $glassBytes }
        if (-not $matches[1].Contains($want)) { throw "The data of marker $($marker.Id) lacks $want`: $($matches[1])" }
    }
    return @($gotBoxes) + @($gotLabels)
}

function Wait-SmokeMarkersRemoved {
    # Waits for the removal of the markers in StaffBot's log after $Offset.
    param([object[]]$Markers, [int]$Offset, [int]$Seconds = 10)
    $ids = ($Markers | ForEach-Object { $_.Id }) -join ' '
    Wait-SmokeBotLine -Name 'StaffBot' -Offset $Offset -Pattern "(?m)entity remove $ids\r?$" -Seconds $Seconds -Otherwise "StaffBot got no removal of markers $ids after $Seconds s."
}

function Wait-SmokeSharedFlags {
    # Waits until the server sent a client these shared flags for an entity, alone in their packet:
    # value 0 of the entity, of type 0 (a byte), and the end of the list.
    param([string]$Name, [int]$Offset, [string]$Id, [string]$Flags)
    Wait-SmokeBotLine -Name $Name -Offset $Offset -Pattern "(?m)entity data $Id 0000${Flags}ff\r?$" -Seconds 5 -Otherwise "$Name did not get the flags $Flags for entity $Id after 5 s."
}

function Wait-SmokeOutlines {
    # Waits for the answer of show, then returns the 3 outlined cows of $Seen. The team that colours
    # the outlines holds $Members of them: a cow already in a team stays in its own.
    param([string]$Answer, [int]$Offset, [object[]]$Seen, [int]$Members)
    Wait-SmokeBotLine -Name 'StaffBot' -Offset $Offset -Pattern ([regex]::Escape("chat: [Chunk Limits] $Answer")) -Seconds 30 -Otherwise "StaffBot got no '$Answer' after 30 s."
    $text = (Get-JoinBotLog $serverDir 'StaffBot').Substring($Offset)
    $outlined = @($Seen | Where-Object { $text -match "(?m)entity data $($_.Id) 00004[01]ff\r?$" })
    if ($outlined.Count -ne 3) { throw "StaffBot got the outline of $($outlined.Count) cow(s), expected 3." }
    # The team's members are written as the 36 characters of their UUID each.
    $team = [regex]::Match($text, '(?m)team chunklimits\.show method 0 ([0-9a-f]+)\r?$')
    $got = [regex]::Matches($team.Groups[1].Value, '24(?:(?:3[0-9]|6[1-6]|2d){36})').Count
    if ($got -ne $Members) { throw "The team of the outlines has $got cow(s), expected $Members." }
    return $outlined
}

function Get-SmokeCowSelector {
    param([object]$Cow)
    $spot = $Cow.At -split ' '
    return "@e[type=minecraft:cow,limit=1,x=$($spot[0]),y=$($spot[1]),z=$($spot[2]),distance=..0.5]"
}

function Invoke-SmokeMarkers {
    # Chunk 275 240: 5 hoppers over a limit of 2 at rising heights, and 5 cows over 2.
    $x = 4400
    $z = 3840
    # No rule on cows until the wild ones are gone: an incident they opened would still be open.
    Set-SmokeConfig (Get-SmokeCarrierRules -Remove $false) | Out-Null
    # It ends by dropping the forced chunks of its area, so this one is forced after it.
    Clear-SmokeWildEntities -X $x -Z $z -Around
    Invoke-SmokeRcon -Command "forceload add $x $z" -Pattern '^Marked chunk' | Out-Null
    Wait-SmokeLoaded @("$x 200 $z")
    Clear-SmokeWildHoppers -X $x -Z $z
    Set-SmokeConfig (Get-SmokeMarkerRules -Lifetime 3) | Out-Null
    $offset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command "fill $x 199 $z $($x + 15) 199 $($z + 15) minecraft:stone" -Pattern 'Successfully filled|No blocks were filled' | Out-Null
    for ($i = 0; $i -lt 5; $i++) {
        Invoke-SmokeRcon -Command "setblock $($x + 2 + $i) $(200 + $i) $($z + 4) minecraft:hopper" -Pattern 'Changed the block' | Out-Null
    }
    for ($i = 0; $i -lt 5; $i++) {
        Invoke-SmokeRcon -Command "summon minecraft:cow $($x + 2 + 2 * $i).5 200 $($z + 10).5 {NoAI:1b}" -Pattern 'Summoned' | Out-Null
    }
    $hoppers = [int](Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) hoppers 3/2 at minecraft:overworld \d+ \d+ \d+, chunk 275 240').Groups[1].Value
    $cows = [int](Wait-SmokeLog -Offset $offset -Pattern '\[Chunk Limits\] #(\d+) cows 3/2 at minecraft:overworld \d+ \d+ \d+, chunk 275 240').Groups[1].Value
    Wait-SmokeCount -X $x -Z $z -Rule 'cows' -Count 5
    $box = Get-SmokeProtocolId -Kind entity -Id 'minecraft:block_display'
    $label = Get-SmokeProtocolId -Kind entity -Id 'minecraft:text_display'

    # Blocks: the three top hoppers, a box around each, then the label; all gone after 3 s.
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    $plainOffset = (Get-JoinBotLog $serverDir 'PlainBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits show $hoppers"
    $first = Wait-SmokeMarkers -Answer "Showing 3 of 5 hoppers of incident #$hoppers for 3 s [Hide]" -Offset $botOffset -Box $box -Label $label -Boxes 3 -LabelText "#$hoppers hoppers 5/2"
    $expected = @(4, 3, 2) | ForEach-Object { "$($x + 2 + $_).5 $(200 + $_).0 $($z + 4).5" }
    $got = @($first | Select-Object -First 3 | ForEach-Object { $_.At })
    if (($got -join ', ') -ne ($expected -join ', ')) { throw "The hopper boxes are at $($got -join ', '), expected the top three at $($expected -join ', ')." }
    $shown = Get-Date
    Wait-SmokeMarkersRemoved -Markers $first -Offset $botOffset
    $kept = ((Get-Date) - $shown).TotalSeconds
    if ($kept -lt 2) { throw "The hopper markers went after $([math]::Round($kept, 1)) s, expected their lifetime of 3 s." }
    $plainText = (Get-JoinBotLog $serverDir 'PlainBot').Substring($plainOffset)
    foreach ($marker in $first) {
        if ($plainText -match "entity add $($marker.Id) ") { throw "PlainBot got marker $($marker.Id), sent to StaffBot only." }
    }

    # Entities: the outline on three of the cows, both clients near them. The lifetime of 60 s keeps
    # the expiry out of these checks.
    Set-SmokeConfig (Get-SmokeMarkerRules -Lifetime 60) | Out-Null
    $cowType = Get-SmokeProtocolId -Kind entity -Id 'minecraft:cow'
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    $plainOffset = (Get-JoinBotLog $serverDir 'PlainBot').Length
    Move-SmokeBot -Name 'StaffBot' -Position "$($x + 12).5 200.0 $($z + 14).5"
    Move-SmokeBot -Name 'PlainBot' -Position "$($x + 14).5 200.0 $($z + 14).5"
    Wait-SmokeBotLine -Name 'StaffBot' -Offset $botOffset -Pattern "(?s)(entity add \d+ type $cowType .*){5}" -Otherwise 'StaffBot did not get the 5 cows after 15 s.'
    Wait-SmokeBotLine -Name 'PlainBot' -Offset $plainOffset -Pattern "(?s)(entity add \d+ type $cowType .*){5}" -Otherwise 'PlainBot did not get the 5 cows after 15 s.'
    $seen = Get-SmokeMarkers -Name 'StaffBot' -Offset $botOffset -Type $cowType
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits show $cows"
    $answer = "Showing 3 of 5 cows of incident #$cows for 60 s [Hide]"
    $cowLabel = Wait-SmokeMarkers -Answer $answer -Offset $botOffset -Box $box -Label $label -Boxes 0 -LabelText "#$cows cows 5/2"
    $burning, $teamed, $killed = Wait-SmokeOutlines -Answer $answer -Offset $botOffset -Seen $seen -Members 3

    # The game sends the cow's own flags to both clients when it catches fire: the outline comes back.
    Invoke-SmokeRcon -Command "data merge entity $(Get-SmokeCowSelector $burning) {HasVisualFire:1b}" -Pattern 'Modified entity data' | Out-Null
    Wait-SmokeSharedFlags -Name 'PlainBot' -Offset $plainOffset -Id $burning.Id -Flags '01'
    Wait-SmokeSharedFlags -Name 'StaffBot' -Offset $botOffset -Id $burning.Id -Flags '41'

    # A new show replaces the set; a cow that joined a team of the server is outlined and keeps it.
    Invoke-SmokeRcon -Command 'team add cq_cows' -Pattern 'Created team' | Out-Null
    Invoke-SmokeRcon -Command "team join cq_cows $(Get-SmokeCowSelector $teamed)" -Pattern 'Added' | Out-Null
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits show $cows"
    Wait-SmokeOutlines -Answer $answer -Offset $botOffset -Seen $seen -Members 2 | Out-Null
    Wait-SmokeMarkersRemoved -Markers $cowLabel -Offset $botOffset -Seconds 2

    # An outlined cow dies, then show off takes the outlines and their team off, and none comes back.
    Invoke-SmokeRcon -Command "kill $(Get-SmokeCowSelector $killed)" -Pattern 'Killed' | Out-Null
    Wait-SmokeBotLine -Name 'StaffBot' -Offset $botOffset -Pattern "(?m)entity remove (\d+ )*$($killed.Id)( \d+)*\r?$" -Otherwise "StaffBot got no removal of the killed cow after 15 s."
    Start-Sleep -Seconds 1
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits show off'
    Wait-SmokeBotLine -Name 'StaffBot' -Offset $botOffset -Pattern 'team chunklimits\.show method 1' -Otherwise 'The team of the outlines was not removed after 15 s.'
    $offOffset = $botOffset + (Get-JoinBotLog $serverDir 'StaffBot').Substring($botOffset).IndexOf('team chunklimits.show method 1')
    Wait-SmokeSharedFlags -Name 'StaffBot' -Offset $offOffset -Id $burning.Id -Flags '01'
    Wait-SmokeSharedFlags -Name 'StaffBot' -Offset $offOffset -Id $teamed.Id -Flags '00'
    Start-Sleep -Seconds 1
    $late = [regex]::Match((Get-JoinBotLog $serverDir 'StaffBot').Substring($offOffset), 'entity data \d+ 00004[0-9a-f]')
    if ($late.Success) { throw "StaffBot got an outline after show off: $($late.Value)" }
    $plainText = (Get-JoinBotLog $serverDir 'PlainBot').Substring($plainOffset)
    if ($plainText -match 'team chunklimits|entity data \d+ 00004') { throw "PlainBot got an outline, sent to StaffBot only: $($matches[0])" }

    # Boxes and show off.
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits show $hoppers"
    $second = Wait-SmokeMarkers -Answer "Showing 3 of 5 hoppers of incident #$hoppers for 60 s [Hide]" -Offset $botOffset -Box $box -Label $label -Boxes 3 -LabelText "#$hoppers hoppers 5/2"
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits show off'
    Wait-JoinBotLog -Name 'StaffBot' -Offset $botOffset -Pattern ([regex]::Escape('chat: [Chunk Limits] Markers removed'))
    Wait-SmokeMarkersRemoved -Markers $second -Offset $botOffset -Seconds 2
    Send-SmokeBotRun -Name 'StaffBot' -Command 'chunklimits show off'
    Wait-JoinBotLog -Name 'StaffBot' -Pattern ([regex]::Escape('chat: [Chunk Limits] No markers to remove'))

    if ((Get-ServerLogText $serverDir).Substring($offset) -match 'Display entity') { throw "The server log has a display error: $($matches[0])" }

    # Brigadier checks a node's requirement on the source that typed the command: StaffBot may send
    # PlainBot, who has no command node, to the incident; PlainBot is the one teleported.
    $plainOffset = (Get-JoinBotLog $serverDir 'PlainBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command "execute as PlainBot run chunklimits tp $hoppers"
    Wait-JoinBotLog -Name 'PlainBot' -Offset $plainOffset -Pattern ('at 44\d\d\.5 \d+\.0 384\d\.5')
    $position = Invoke-SmokeRcon -Command 'data get entity PlainBot Pos' -Pattern 'entity data'
    $coordinates = [regex]::Match($position, '\[(-?[\d.]+)d, (-?[\d.]+)d, (-?[\d.]+)d\]')
    $px = [int][Math]::Floor([double]::Parse($coordinates.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture))
    $pz = [int][Math]::Floor([double]::Parse($coordinates.Groups[3].Value, [Globalization.CultureInfo]::InvariantCulture))
    if ($px -lt $x -or $px -gt $x + 15 -or $pz -lt $z -or $pz -gt $z + 15) { throw "PlainBot was not sent to incident #$hoppers in chunk 275 240: $position" }

    # StaffBot leaves with outlines on: the server goes on ticking.
    $botOffset = (Get-JoinBotLog $serverDir 'StaffBot').Length
    Send-SmokeBotRun -Name 'StaffBot' -Command "chunklimits show $cows"
    Wait-SmokeOutlines -Answer "Showing 3 of 4 cows of incident #$cows for 60 s [Hide]" -Offset $botOffset -Seen $seen -Members 2 | Out-Null
    $leaveOffset = Get-SmokeLogOffset
    Invoke-SmokeRcon -Command 'tellraw StaffBot "joinbot:leave"' -Pattern '^$' | Out-Null
    Assert-JoinBotLeft -Process $script:joinBots['StaffBot'] -WorkDir $serverDir -Name 'StaffBot' -Seconds 15
    Wait-SmokeLog -Offset $leaveOffset -Pattern 'StaffBot left the game' | Out-Null
    Start-Sleep -Seconds 1
    Invoke-SmokeRcon -Command 'chunklimits status' -Pattern 'Chunk Limits' | Out-Null

    Invoke-SmokeRcon -Command 'team remove cq_cows' -Pattern 'Removed team' | Out-Null
    Invoke-SmokeRcon -Command "kill @e[type=minecraft:cow,x=$x,y=190,z=$z,dx=16,dy=30,dz=16]" -Pattern 'Killed' | Out-Null
    Invoke-SmokeRcon -Command "forceload remove $x $z" -Pattern '^Unmarked chunk' | Out-Null
    Write-Host '  show sent StaffBot alone boxes around the top hoppers with a label, removed after their lifetime and by show off'
    Write-Host '  show outlined 3 cows for StaffBot alone, again after one caught fire, one in its own team, one killed, until show off'
    Write-Host '  the server went on after StaffBot left with outlines on'
    Write-Host '  StaffBot sent PlainBot to an incident with execute as, the command node checked on StaffBot'
}

param(
    # Folder holding the built release JARs, searched recursively, as for check-release-artifacts.ps1.
    [Parameter(Mandatory)]
    [string]$ArtifactsRoot
)

# Tests check-release-artifacts.ps1 against broken copies of the real release JARs: each copy
# lacks one required entry or carries a test class, and the check must refuse it. The check ends
# with 'exit', so it runs in a child process of the same PowerShell edition.

. (Join-Path $PSScriptRoot 'common.ps1')
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$modProps = Get-ModProperties
$modId = $modProps['mod_id']
$packagePath = ($modProps['mod_group'] -replace '\.', '/') + "/$modId"
$checkScript = Join-Path $PSScriptRoot 'check-release-artifacts.ps1'
$shell = (Get-Process -Id $PID).Path
$testSources = Join-Path $ProjectRoot 'core/src/test/java'
$testClass = (Get-ChildItem -LiteralPath $testSources -Recurse -Filter '*.java' -File | Select-Object -First 1).FullName
$testClass = ($testClass.Substring($testSources.Length + 1) -replace '\\', '/') -replace '\.java$', '.class'

$failures = 0
function Assert-That {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "ok   $Name" } else { Write-Host "FAIL $Name" -ForegroundColor Red; $script:failures++ }
}

function Invoke-Check {
    param([string]$Root)
    $output = & { $ErrorActionPreference = 'Continue'; & $shell -NoProfile -File $checkScript -ArtifactsRoot $Root 2>&1 | Out-String }
    return @{ Code = $LASTEXITCODE; Output = $output }
}

function Edit-Jar {
    # Copies every release JAR into a new folder and applies $Change to each copy.
    param([string]$Root, [scriptblock]$Change)
    New-Item -ItemType Directory -Path $Root | Out-Null
    foreach ($jar in $sourceJars) {
        $copy = Join-Path $Root $jar.Name
        Copy-Item -LiteralPath $jar.FullName -Destination $copy
        $zip = [System.IO.Compression.ZipFile]::Open($copy, [System.IO.Compression.ZipArchiveMode]::Update)
        try { & $Change $zip } finally { $zip.Dispose() }
    }
}

function Remove-JarEntry {
    param([System.IO.Compression.ZipArchive]$Zip, [string]$Entry)
    $found = $Zip.GetEntry($Entry)
    if (-not $found) { throw "The release JAR has no $Entry to remove; the test no longer matches the check." }
    $found.Delete()
}

function Add-JarEntry {
    param([System.IO.Compression.ZipArchive]$Zip, [string]$Entry)
    $stream = $Zip.CreateEntry($Entry).Open()
    try { $stream.WriteByte(0) } finally { $stream.Dispose() }
}

function Test-ForgeJar {
    param([System.IO.Compression.ZipArchive]$Zip)
    return [bool]$Zip.GetEntry("$packagePath/forge/$($modProps['mod_name'] -replace '[^A-Za-z]', '')Forge.class")
}

function Set-JarText {
    # Replaces a text of one entry, which must hold it.
    param([System.IO.Compression.ZipArchive]$Zip, [string]$Entry, [string]$Pattern, [string]$New)
    $found = $Zip.GetEntry($Entry)
    $reader = New-Object System.IO.StreamReader($found.Open())
    try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
    if ($text -notmatch $Pattern) { throw "$Entry has nothing matching $Pattern; the test no longer matches the check." }
    $found.Delete()
    $writer = New-Object System.IO.StreamWriter($Zip.CreateEntry($Entry).Open())
    try { $writer.Write(($text -replace $Pattern, $New)) } finally { $writer.Dispose() }
}

function Set-MinecraftRange {
    # Opens the Minecraft range of a Forge or NeoForge JAR; the range of the loader stays.
    param([System.IO.Compression.ZipArchive]$Zip)
    $toml = @('META-INF/neoforge.mods.toml', 'META-INF/mods.toml' | Where-Object { $Zip.GetEntry($_) })[0]
    Set-JarText $Zip $toml '(modId = "minecraft"[^\[]*versionRange = ")[^"]*' '${1}[1.20,)'
}

$sourceJars = @(Get-ChildItem -LiteralPath $ArtifactsRoot -Recurse -Filter '*.jar' -File |
        Where-Object { $_.Name -like "*-$($modProps['mod_version']).jar" })
if ($sourceJars.Count -eq 0) { throw "No release JAR under $ArtifactsRoot. Build the bands first." }
$jarCounts = @{ All = $sourceJars.Count }
foreach ($name in 'forge', 'neoforge', 'fabric') { $jarCounts[$name] = @($sourceJars | Where-Object { $_.Name -like "*-$name-*" }).Count }
$jarCounts['refmap'] = @($sourceJars | Where-Object {
        $zip = [System.IO.Compression.ZipFile]::OpenRead($_.FullName)
        try { $zip.GetEntry("$modId.refmap.json") } finally { $zip.Dispose() }
    }).Count

$dir = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $dir | Out-Null
try {
    $intact = Join-Path $dir 'intact'
    Edit-Jar $intact {}
    $result = Invoke-Check $intact
    Assert-That ($result.Code -eq 0) 'the untouched JARs pass'
    if ($result.Code -ne 0) { Write-Host $result.Output }

    $cases = @(
        @{ Name = 'a JAR without its loader metadata'; Expect = 'is missing (META-INF/(neoforge\.)?mods\.toml|fabric\.mod\.json)'
            Change = { param($zip) Remove-JarEntry $zip @('fabric.mod.json', 'META-INF/neoforge.mods.toml', 'META-INF/mods.toml' | Where-Object { $zip.GetEntry($_) })[0] } }
        @{ Name = 'a JAR without its mixin config'; Expect = "is missing $modId\.mixins\.json"
            Change = { param($zip) Remove-JarEntry $zip "$modId.mixins.json" } }
        @{ Name = 'a JAR whose mixin config leaves out a mixin'; Expect = "$modId\.mixins\.json does not name ExtraMixin\."
            Change = { param($zip) Add-JarEntry $zip "$packagePath/mixin/ExtraMixin.class" } }
        @{ Name = 'a JAR whose mixin config names a missing mixin'; Expect = "$modId\.mixins\.json names EntityMixin, which"
            Change = { param($zip) Remove-JarEntry $zip "$packagePath/mixin/EntityMixin.class" } }
        @{ Name = 'a JAR without the core classes'; Expect = "is missing $packagePath/core/ModInfo\.class"
            Change = { param($zip) Remove-JarEntry $zip "$packagePath/core/ModInfo.class" } }
        @{ Name = 'a JAR with a core test class'; Expect = 'contains test files'
            Change = { param($zip) Add-JarEntry $zip $testClass } }
        @{ Name = 'a JAR with the join client'; Expect = 'contains test files'
            Change = { param($zip) Add-JarEntry $zip 'JoinBot.class' } }
        @{ Name = 'a JAR with a test mod class'; Expect = 'contains test files'
            Change = { param($zip) Add-JarEntry $zip "$packagePath/testmod/neoforge/CqTestNeoForge.class" } }
        @{ Name = 'a JAR without the refmap its Forge needs'; Expect = "is missing $modId\.refmap\.json"; Only = 'refmap'
            Change = { param($zip) if ($zip.GetEntry("$modId.refmap.json")) { Remove-JarEntry $zip "$modId.refmap.json" } } }
        @{ Name = 'a Fabric JAR that accepts other Minecraft versions'; Expect = 'does not declare Minecraft'; Only = 'fabric'
            Change = { param($zip) if ($zip.GetEntry('fabric.mod.json')) { Set-JarText $zip 'fabric.mod.json' '"minecraft": "' '"minecraft": ">=' } } }
        @{ Name = 'a Forge JAR that accepts other Minecraft versions'; Expect = 'does not declare Minecraft'; Only = 'forge'
            Change = { param($zip) if (Test-ForgeJar $zip) { Set-MinecraftRange $zip } } }
        @{ Name = 'a NeoForge JAR that accepts other Minecraft versions'; Expect = 'does not declare Minecraft'; Only = 'neoforge'
            Change = { param($zip) if (-not (Test-ForgeJar $zip) -and -not $zip.GetEntry('fabric.mod.json')) { Set-MinecraftRange $zip } } }
        @{ Name = 'a Forge JAR whose manifest does not name the mixin config'; Expect = 'manifest has no MixinConfigs'; Only = 'forge'
            Change = { param($zip) if (Test-ForgeJar $zip) { Set-JarText $zip 'META-INF/MANIFEST.MF' '(?m)^MixinConfigs:.*\r?\n' '' } } }
    )
    $index = 0
    foreach ($case in $cases) {
        $index++
        $broken = $jarCounts[$(if ($case.Only) { $case.Only } else { 'All' })]
        if ($broken -eq 0) {
            Write-Host "skip the check refuses $($case.Name): no $($case.Only) JAR under $ArtifactsRoot"
            continue
        }
        $root = Join-Path $dir "case$index"
        Edit-Jar $root $case.Change
        $result = Invoke-Check $root
        # Each broken JAR must be refused, for this reason: one refusal must not hide a JAR let through.
        $refusals = @($result.Output -split "`r?`n" | Where-Object { $_ -match '^\[FAIL\]' -and $_ -match $case.Expect }).Count
        $refused = ($result.Code -ne 0) -and ($refusals -eq $broken)
        Assert-That $refused "the check refuses $($case.Name)"
        if (-not $refused) { Write-Host $result.Output }
    }
} finally {
    Remove-Item -LiteralPath $dir -Recurse -Force
}
if ($failures -gt 0) { throw "$failures release artifact check test(s) failed." }
Write-Host 'The release artifact check refuses every broken JAR.' -ForegroundColor Green
# CI shells end with 'exit $LASTEXITCODE', which still holds the code of the last refused check.
exit 0

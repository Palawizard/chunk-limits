[CmdletBinding()]
param(
    [switch]$SkipBuild,
    [string[]]$OnlyBands,
    # Check already built JARs found (recursively) under this folder instead of each
    # band's build/libs. CI uses it on the downloaded build artifacts.
    [string]$ArtifactsRoot
)

# Checks that every band and loader produced exactly one release JAR with its loader
# metadata, its mixin config, the core classes and the loader entrypoint and no test file,
# that the mixin config names every mixin class of the JAR and no other, and that no metadata
# placeholder was left unexpanded.

. (Join-Path $PSScriptRoot 'common.ps1')
Assert-BandSelection -OnlyBands $OnlyBands
Add-Type -AssemblyName System.IO.Compression.FileSystem

$modProps = Get-ModProperties
$modId = $modProps['mod_id']
$modVersion = $modProps['mod_version']
$packagePath = ($modProps['mod_group'] -replace '\.', '/') + "/$modId"

if (-not $SkipBuild -and -not $ArtifactsRoot) {
    & (Join-Path $PSScriptRoot 'build-all-version-bands.ps1') -SkipSmoke -OnlyBands $OnlyBands
}

function Get-ReleaseJar {
    param([object]$LoaderConfig)
    $name = "$($LoaderConfig.artifact)-$modVersion.jar"
    $root = if ($ArtifactsRoot) { $ArtifactsRoot } else { Join-Path (Get-BandDirectory $LoaderConfig) 'build/libs' }
    $jars = @(Get-ChildItem -LiteralPath $root -Recurse -Filter $name -File -ErrorAction SilentlyContinue)
    if ($jars.Count -ne 1) { throw "Expected one $name under $root, found $($jars.Count)." }
    return $jars[0]
}

function Get-MetadataPath {
    param([string]$Loader, [version]$Minecraft)
    if ($Loader -eq 'fabric') { return 'fabric.mod.json' }
    # NeoForge has a file name of its own since 1.20.5.
    if ($Loader -eq 'neoforge' -and $Minecraft -ge [version]'1.20.5') { return 'META-INF/neoforge.mods.toml' }
    return 'META-INF/mods.toml'
}

function Get-EntrypointClass {
    param([string]$Loader)
    $suffix = switch ($Loader) { 'fabric' { 'Fabric' } 'neoforge' { 'NeoForge' } default { 'Forge' } }
    $className = (($modProps['mod_name'] -replace '[^A-Za-z]', '')) + $suffix
    "$packagePath/$Loader/$className.class"
}

function Read-ZipText {
    param([System.IO.Compression.ZipArchive]$Zip, [string]$Entry)
    $zipEntry = $Zip.GetEntry($Entry)
    if (-not $zipEntry) { throw "the JAR has no $Entry." }
    $reader = New-Object System.IO.StreamReader($zipEntry.Open())
    try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
}

$testSources = Join-Path $ProjectRoot 'core/src/test/java'
$testClassPrefixes = @(Get-ChildItem -LiteralPath $testSources -Recurse -Filter '*.java' -File | ForEach-Object {
        $relative = $_.FullName.Substring($testSources.Length + 1) -replace '\\', '/'
        $relative.Substring(0, $relative.Length - 5)
    })
if ($testClassPrefixes.Count -eq 0) { throw "No test sources found in $testSources." }

$failures = 0
foreach ($band in (Get-VersionMatrix).bands) {
    if ($OnlyBands -and ($band.id -notin $OnlyBands)) { continue }
    foreach ($loaderName in (Get-LoaderNames $band)) {
        $label = "$($band.id)/$loaderName"
        try {
            $jar = Get-ReleaseJar $band.loaders.$loaderName
            $metadataPath = Get-MetadataPath $loaderName $band.compileTarget
            $required = @($metadataPath, "$modId.mixins.json", "$packagePath/core/ModInfo.class", (Get-EntrypointClass $loaderName))
            # Forge runs with SRG names before 1.20.6: its mixins need the refmap written at build time.
            if ($loaderName -eq 'forge' -and [version]$band.compileTarget -lt [version]'1.20.6') { $required += "$modId.refmap.json" }
            $zip = [System.IO.Compression.ZipFile]::OpenRead($jar.FullName)
            try {
                $entries = @($zip.Entries | ForEach-Object { $_.FullName })
                foreach ($entry in $required) {
                    if ($entries -notcontains $entry) { throw "$($jar.Name) is missing $entry." }
                }
                # Test code never ships: any class of core/src/test, the join client and the test mod.
                $testFiles = @($entries | Where-Object {
                        $entry = $_
                        $entry -like '*JoinBot*' -or $entry -like 'testmod/*' -or $entry -like "$packagePath/testmod/*" -or
                        @($testClassPrefixes | Where-Object { $entry -eq "$_.class" -or $entry.StartsWith("$_`$") }).Count -gt 0
                    })
                if ($testFiles.Count -gt 0) { throw "$($jar.Name) contains test files: $($testFiles -join ', ')." }
                # A mixin class left out of the config is never applied, and the game says nothing.
                $mixins = Read-ZipText $zip "$modId.mixins.json" | ConvertFrom-Json
                $listed = @(@($mixins.mixins) + @($mixins.server) + @($mixins.client) | Where-Object { $_ } | ForEach-Object { "$_" })
                $mixinFolder = ($mixins.package -replace '\.', '/') + '/'
                $shipped = @($entries | Where-Object { $_.StartsWith($mixinFolder) -and $_ -match '/[^/$]+\.class$' } |
                        ForEach-Object { $_.Substring($mixinFolder.Length) -replace '\.class$' -replace '/', '.' })
                $unlisted = @($shipped | Where-Object { $listed -notcontains $_ })
                $absent = @($listed | Where-Object { $shipped -notcontains $_ })
                if ($unlisted.Count -gt 0) { throw "$($jar.Name): $modId.mixins.json does not name $($unlisted -join ', ')." }
                if ($absent.Count -gt 0) { throw "$($jar.Name): $modId.mixins.json names $($absent -join ', '), which the JAR does not hold." }
                $metadata = Read-ZipText $zip $metadataPath
                $manifest = Read-ZipText $zip 'META-INF/MANIFEST.MF'
            } finally {
                $zip.Dispose()
            }
            if ($metadata -match '\$\{') { throw "$($jar.Name): $metadataPath still has unexpanded placeholders." }
            if (-not $metadata.Contains($modVersion)) { throw "$($jar.Name): $metadataPath does not declare version $modVersion." }
            # Fabric writes one version without the brackets of a Maven range.
            $declared = if ($loaderName -eq 'fabric') { "`"minecraft`": `"$($band.declaredRange.Trim('[', ']'))`"" } else { $band.declaredRange }
            if (-not $metadata.Contains($declared)) { throw "$($jar.Name): $metadataPath does not declare Minecraft $($band.declaredRange)." }
            if ($manifest -notmatch "(?m)^Loader-Name: $loaderName\s*$") { throw "$($jar.Name): the manifest has no Loader-Name: $loaderName." }
            # Forge applies no mixin unless the manifest names the mixin config.
            if ($loaderName -eq 'forge' -and $manifest -notmatch "(?m)^MixinConfigs: $([regex]::Escape("$modId.mixins.json"))\s*$") {
                throw "$($jar.Name): the manifest has no MixinConfigs: $modId.mixins.json."
            }
            Write-ResultLine -Status 'PASS' -Text "$label - $($jar.Name) ($($jar.Length) bytes)"
        } catch {
            $failures++
            Write-ResultLine -Status 'FAIL' -Text "$label - $($_.Exception.Message)"
        }
    }
}

if ($failures -gt 0) { throw "$failures release artifact check(s) failed." }
Write-Host 'All release artifacts verified.' -ForegroundColor Green
exit 0

# Run only while World of Warcraft is fully closed. Does not execute Lua.
$ErrorActionPreference = 'Stop'
try {
    $folderInput = (Read-Host 'Full Forever WTF\Account\YOUR-ACCOUNT\SavedVariables folder path').Trim('"')
    $folder = (Resolve-Path -LiteralPath $folderInput).Path
    if ((Split-Path -Leaf $folder) -ne 'SavedVariables') { throw 'Choose the account SavedVariables folder.' }
    $target = Join-Path $folder 'BAFO.lua'
    if (Test-Path -LiteralPath $target) { throw 'BAFO.lua already exists. Nothing changed; restore or merge manually from your backup.' }
    $sources = @('WellMet.lua', 'TFTB.lua') | ForEach-Object { Join-Path $folder $_ } | Where-Object { Test-Path -LiteralPath $_ }
    if (-not $sources) { throw 'No WellMet.lua or TFTB.lua found in that folder. Nothing changed.' }
    $contents = @('-- BAFO imported original settings. Original files remain unchanged.')
    foreach ($source in $sources) { $contents += [IO.File]::ReadAllText($source) }
    # CreateNew refuses to overwrite an existing destination, including a race.
    $stream = [IO.File]::Open($target, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
    $writer = New-Object IO.StreamWriter($stream, (New-Object Text.UTF8Encoding($false)))
    try { $writer.Write(($contents -join "`r`n")) } finally { $writer.Dispose() }
    Write-Host 'Settings copied to BAFO.lua. Original files were not changed.'
} catch { Write-Host $_.Exception.Message }
Read-Host 'Press Enter to close'

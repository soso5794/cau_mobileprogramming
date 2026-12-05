param([string]$Workbook)

# Source: KMA short-term forecast guide, administrative coordinates (2610).
# https://www.data.go.kr/data/15084084/openapi.do
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Workbook))
function Read-Part([string]$Name) {
    $reader = [IO.StreamReader]::new($archive.GetEntry($Name).Open())
    try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
}
try {
    [xml]$shared = Read-Part 'xl/sharedStrings.xml'
    $strings = @($shared.sst.si | ForEach-Object { $_.InnerText })
    [xml]$sheet = Read-Part 'xl/worksheets/sheet1.xml'
    $regions = @($sheet.worksheet.sheetData.row | Select-Object -Skip 1 | ForEach-Object {
        $cells = @{}
        foreach ($cell in $_.c) {
            $column = $cell.r -replace '\d', ''
            $cells[$column] = if ($cell.t -eq 's') { $strings[[int]$cell.v] } else { [string]$cell.v }
        }
        if ($cells['A'] -eq 'kor' -and $cells['N'] -and $cells['O'] -and
            [double]::Parse($cells['O'], [cultureinfo]::InvariantCulture) -gt 0 -and
            [double]::Parse($cells['N'], [cultureinfo]::InvariantCulture) -gt 0) {
            $district = $cells['D'] -replace '^(.*?시)(.+구)$', '$1 $2'
            $name = (@($cells['C'], $district, $cells['E']) | Where-Object { $_ }) -join ' '
            @{
                name = $name
                latitude = [double]::Parse($cells['O'], [cultureinfo]::InvariantCulture)
                longitude = [double]::Parse($cells['N'], [cultureinfo]::InvariantCulture)
            }
        }
    })
    # KMA lists cities with non-autonomous districts as city+district only.
    # Add a city representative point using the mean of its district points.
    $cities = $regions | Where-Object { $_.name -match '^\S+ \S+시 \S+구$' } |
        Group-Object { ($_.name -split ' ')[0..1] -join ' ' }
    foreach ($city in $cities) {
        if ($city.Name -notin $regions.name) {
            $regions += @{
                name = $city.Name
                latitude = ($city.Group.latitude | Measure-Object -Average).Average
                longitude = ($city.Group.longitude | Measure-Object -Average).Average
            }
        }
    }
    $destination = Join-Path $PSScriptRoot '../assets/weather/regions.json'
    New-Item -ItemType Directory -Force -Path (Split-Path $destination) | Out-Null
    $regions | ConvertTo-Json -Compress | Set-Content -LiteralPath $destination -Encoding utf8
    Write-Output "Imported $($regions.Count) regions."
} finally { $archive.Dispose() }

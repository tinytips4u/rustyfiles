
$basePath = "$env:USERPROFILE\Desktop"
$sourcePath = Join-Path $basePath "CopyBenchmark_10000"

if (Test-Path $sourcePath) {
    Write-Host "Test folder already exists. Please rename or delete it first." -ForegroundColor Red
    exit
}

$folderCount = 100
$filesPerFolder = 100
$fileSize = 16KB

$random = [System.Random]::new(12345)
$buffer = New-Object byte[] $fileSize

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

New-Item -ItemType Directory -Path $sourcePath | Out-Null

for ($folder = 1; $folder -le $folderCount; $folder++) {

    $folderPath = Join-Path $sourcePath ("Folder_{0:D3}" -f $folder)

    New-Item -ItemType Directory -Path $folderPath | Out-Null

    for ($file = 1; $file -le $filesPerFolder; $file++) {

        $random.NextBytes($buffer)

        $fileName = "File_{0:D4}.bin" -f $file
        $filePath = Join-Path $folderPath $fileName

        [System.IO.File]::WriteAllBytes($filePath, $buffer)
    }

    if ($folder % 10 -eq 0) {
        Write-Host "Created $($folder * $filesPerFolder) files..."
    }
}

$stopwatch.Stop()

Write-Host "`nTest dataset created successfully!" -ForegroundColor Green
Write-Host "Location: $sourcePath"
Write-Host "Total files: $($folderCount * $filesPerFolder)"
Write-Host "Total size: $([math]::Round(($folderCount * $filesPerFolder * $fileSize) / 1MB, 2)) MB"
Write-Host "Generation time: $($stopwatch.Elapsed)"

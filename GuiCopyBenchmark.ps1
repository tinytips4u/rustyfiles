
# ============================================================
# GUI COPY BENCHMARK
# Compare RustyFiles and Windows File Explorer
#
# This script monitors copying. It does NOT copy files.
# SHA-256 verification is performed separately after timing.
# ============================================================

$ErrorActionPreference = "Stop"

function Format-Time([double]$Seconds) {
    if ($Seconds -lt 0 -or [double]::IsNaN($Seconds) -or
        [double]::IsInfinity($Seconds)) {
        $Seconds = 0
    }

    return [TimeSpan]::FromSeconds($Seconds).ToString("d\.hh\:mm\:ss\.fff")
}

try {
    Clear-Host
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "          GUI COPY BENCHMARK" -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan

    # 1. Get source and destination paths
    $source = (Read-Host "`nEnter SOURCE folder path").Trim().Trim('"')
    $destination = (Read-Host "Enter EMPTY DESTINATION folder path").Trim().Trim('"')

    $sourceRoot = [System.IO.Path]::GetFullPath($source)
    $destinationRoot = [System.IO.Path]::GetFullPath($destination)

    if ($sourceRoot.Length -gt 3) {
        $sourceRoot = $sourceRoot.TrimEnd('\')
    }

    if ($destinationRoot.Length -gt 3) {
        $destinationRoot = $destinationRoot.TrimEnd('\')
    }

    # 2. Validate paths
    if (!(Test-Path -LiteralPath $sourceRoot -PathType Container)) {
        throw "Source folder does not exist."
    }

    if (!(Test-Path -LiteralPath $destinationRoot -PathType Container)) {
        throw "Destination folder does not exist. Create it first."
    }

    if ($sourceRoot -eq $destinationRoot) {
        throw "Source and destination cannot be the same folder."
    }

    # Prevent source/destination nesting.
    $sourcePrefix = $sourceRoot.TrimEnd('\') + '\'
    $destinationPrefix = $destinationRoot.TrimEnd('\') + '\'

    if ($destinationRoot.StartsWith($sourcePrefix, [StringComparison]::OrdinalIgnoreCase) -or
        $sourceRoot.StartsWith($destinationPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Source and destination must not be inside one another."
    }

    if (Get-ChildItem -LiteralPath $destinationRoot -Force | Select-Object -First 1) {
        throw "Destination folder must be empty."
    }

    # 3. Build source manifest
    Write-Host "`nScanning source files..." -ForegroundColor Yellow

    $sourceFiles = @(
        Get-ChildItem -LiteralPath $sourceRoot -File -Recurse -Force
    )

    if ($sourceFiles.Count -eq 0) {
        throw "No files found in the source folder."
    }

    $manifest = @(
        foreach ($file in $sourceFiles) {
            $relativePath = $file.FullName.Substring($sourceRoot.Length).TrimStart('\')

            [PSCustomObject]@{
                RelativePath = $relativePath
                Length       = [long]$file.Length
                Destination  = Join-Path $destinationRoot $relativePath
            }
        }
    )

    [long]$totalBytes = 0

    foreach ($item in $manifest) {
        $totalBytes += $item.Length
    }

    Write-Host "`nSource information:" -ForegroundColor Cyan
    Write-Host "Files       : $($manifest.Count)"
    Write-Host "Total size  : $([Math]::Round($totalBytes / 1GB, 3)) GiB"

    # 4. Prepare to monitor
    Write-Host "`nIMPORTANT:" -ForegroundColor Yellow
    Write-Host "Copy the CONTENTS of the source folder into the destination."
    Write-Host "Do not copy the source folder as an extra nested folder."
    Write-Host "`nPress Enter when ready."

    Read-Host

    Write-Host "`nStart the copy NOW in RustyFiles or File Explorer." -ForegroundColor Green
    Write-Host "Monitoring destination folder..." -ForegroundColor Yellow

    $startTime = $null
    $candidateCompleteTime = $null
    $endTime = $null

    [long]$lastBytes = 0
    $lastSampleTime = [DateTime]::UtcNow
    $currentMiBs = 0.0

    # 5. Monitor destination
    while ($true) {

        [long]$copiedBytes = 0
        $completedFiles = 0
        $existingFiles = 0

        foreach ($item in $manifest) {

            if ([System.IO.File]::Exists($item.Destination)) {

                $existingFiles++

                $info = [System.IO.FileInfo]::new($item.Destination)
                $info.Refresh()

                [long]$observedSize = $info.Length

                # Do not count more than the original file size.
                $copiedBytes += [Math]::Min($observedSize, $item.Length)

                if ($observedSize -eq $item.Length) {
                    $completedFiles++
                }
            }
        }

        $now = [DateTime]::UtcNow

        # Start timer when the first expected destination file appears.
        # This also handles zero-byte files.
        if ($null -eq $startTime -and $existingFiles -gt 0) {
            $startTime = $now
            $lastSampleTime = $now
            $lastBytes = $copiedBytes
        }

        if ($null -ne $startTime) {

            $elapsed = ($now - $startTime).TotalSeconds
            $sampleSeconds = ($now - $lastSampleTime).TotalSeconds

            # Current transfer speed
            if ($sampleSeconds -gt 0) {
                $currentMiBs = (($copiedBytes - $lastBytes) / 1MB) / $sampleSeconds

                if ($currentMiBs -lt 0) {
                    $currentMiBs = 0
                }
            }

            # Average transfer speed
            $averageMiBs = 0

            if ($elapsed -gt 0) {
                $averageMiBs = ($copiedBytes / 1MB) / $elapsed
            }

            $lastBytes = $copiedBytes
            $lastSampleTime = $now

            # Progress percentage
            $percent = 0

            if ($totalBytes -gt 0) {
                $percent = [Math]::Min(100, ($copiedBytes / $totalBytes) * 100)
            }

            # Estimated remaining time
            $remainingSeconds = 0

            if ($averageMiBs -gt 0) {
                $remainingSeconds = (($totalBytes - $copiedBytes) / 1MB) / $averageMiBs
            }

            $status = "Files: $completedFiles/$($manifest.Count) | " +
                      "Copied: $([Math]::Round($copiedBytes / 1GB, 2)) / " +
                      "$([Math]::Round($totalBytes / 1GB, 2)) GiB | " +
                      "Current: $([Math]::Round($currentMiBs, 1)) MiB/s | " +
                      "Average: $([Math]::Round($averageMiBs, 1)) MiB/s | " +
                      "ETA: $(Format-Time $remainingSeconds)"

            Write-Progress -Activity "Monitoring file copy" `
                -Status $status `
                -PercentComplete $percent
        }

        # 6. Detect completion
        $allFilesComplete = ($completedFiles -eq $manifest.Count)

        if ($allFilesComplete -and $null -ne $startTime) {

            if ($null -eq $candidateCompleteTime) {
                # Remember the first observation of full-size files.
                $candidateCompleteTime = $now
            }

            # Require all expected files to remain complete for 2 seconds.
            if (($now - $candidateCompleteTime).TotalSeconds -ge 2) {
                $endTime = $candidateCompleteTime
                break
            }
        }
        else {
            $candidateCompleteTime = $null
        }

        Start-Sleep -Milliseconds 200
    }

    Write-Progress -Activity "Monitoring file copy" -Completed

    if ($null -eq $startTime) {
        throw "No destination files were detected. No measurable copy was observed."
    }

    # 7. Display final copy results
    $elapsedSeconds = ($endTime - $startTime).TotalSeconds

    $averageMiBs = 0
    if ($elapsedSeconds -gt 0) {
        $averageMiBs = ($totalBytes / 1MB) / $elapsedSeconds
    }

    Write-Host "`n==========================================" -ForegroundColor Cyan
    Write-Host "              COPY RESULT" -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan

    Write-Host "Files copied : $completedFiles / $($manifest.Count)"
    Write-Host "Total data   : $([Math]::Round($totalBytes / 1GB, 3)) GiB"
    Write-Host "Elapsed time : $(Format-Time $elapsedSeconds)"
    Write-Host "Average speed: $([Math]::Round($averageMiBs, 2)) MiB/s"

    Write-Host "==========================================" -ForegroundColor Cyan

    # 8. Optional SHA-256 verification
    $verify = Read-Host "`nVerify copied file contents using SHA-256? (Y/N)"

    if ($verify -match '^(Y|YES)$') {

        Write-Host "`nVerifying files. This time is NOT included in copy time..." -ForegroundColor Yellow

        $verified = 0
        $mismatched = 0
        $errors = 0
        $checked = 0

        foreach ($item in $manifest) {

            $sourcePath = Join-Path $sourceRoot $item.RelativePath
            $targetPath = $item.Destination

            try {
                $sourceHash = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
                $targetHash = (Get-FileHash -LiteralPath $targetPath -Algorithm SHA256).Hash

                if ($sourceHash -eq $targetHash) {
                    $verified++
                }
                else {
                    $mismatched++
                    Write-Host "MISMATCH: $($item.RelativePath)" -ForegroundColor Red
                }
            }
            catch {
                $errors++
                Write-Host "ERROR: $($item.RelativePath) - $($_.Exception.Message)" -ForegroundColor Red
            }

            $checked++

            $checkPercent = ($checked / $manifest.Count) * 100

            Write-Progress -Activity "SHA-256 verification" `
                -Status "$checked / $($manifest.Count) files checked" `
                -PercentComplete $checkPercent
        }

        Write-Progress -Activity "SHA-256 verification" -Completed

        Write-Host "`n==========================================" -ForegroundColor Cyan
        Write-Host "          VERIFICATION RESULT" -ForegroundColor Cyan
        Write-Host "==========================================" -ForegroundColor Cyan

        Write-Host "Matching files : $verified" -ForegroundColor Green
        Write-Host "Mismatches     : $mismatched" -ForegroundColor Red
        Write-Host "Errors         : $errors" -ForegroundColor Yellow

        Write-Host "==========================================" -ForegroundColor Cyan
    }
}
catch {
    Write-Host "`nERROR: $($_.Exception.Message)" -ForegroundColor Red
}

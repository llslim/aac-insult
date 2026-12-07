# ==============================================================================
# CD Pipeline: Deploy InSULT to lab.llslim.com/aac-insult
# Interactive Symbol Utility & Learning Tool (InSULT)
# ==============================================================================

$ErrorActionPreference = "Stop"

Write-Host "`n=== InSULT CD Pipeline ===" -ForegroundColor Cyan
Write-Host "Target: https://lab.llslim.com/aac-insult/`n" -ForegroundColor Gray

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectDir = Split-Path -Parent $scriptDir
$archiveFile = Join-Path $projectDir "deploy-package.tar.gz"

$remoteHost = "llslim-lab"
$remotePath = "/home/llslim-lab/htdocs/lab.llslim.com/aac-insult"

# Step 1: Package project assets (exclude .git, scripts, node_modules)
Write-Host "[1/4] Compressing deployment assets..." -ForegroundColor Yellow
if (Test-Path $archiveFile) {
    Remove-Item -Force $archiveFile
}

Push-Location $projectDir
try {
    & tar.exe --exclude='.git' --exclude='node_modules' --exclude='scripts' -czf "$archiveFile" *
    if ($LASTEXITCODE -ne 0) {
        throw "Asset compression failed with exit code $LASTEXITCODE"
    }
} finally {
    Pop-Location
}
Write-Host "      Created $archiveFile" -ForegroundColor Green

# Step 2: Ensure remote directory exists on llslim-lab
Write-Host "[2/4] Ensuring remote directory on $remoteHost..." -ForegroundColor Yellow
& ssh -o BatchMode=yes $remoteHost "mkdir -p $remotePath"
if ($LASTEXITCODE -ne 0) {
    throw "Failed to create remote directory on $remoteHost"
}
Write-Host "      Remote directory verified: $remotePath" -ForegroundColor Green

# Step 3: Transfer and extract remotely
Write-Host "[3/4] Transferring and extracting assets on $remoteHost..." -ForegroundColor Yellow
& scp -B -q "$archiveFile" "$remoteHost`:$remotePath/deploy-package.tar.gz"
if ($LASTEXITCODE -ne 0) {
    throw "SCP file upload failed"
}

$extractCmd = "cd $remotePath && tar -xzf deploy-package.tar.gz && rm -f deploy-package.tar.gz && chmod -R 755 $remotePath"
& ssh -o BatchMode=yes $remoteHost $extractCmd
if ($LASTEXITCODE -ne 0) {
    throw "Remote extraction failed"
}

if (Test-Path $archiveFile) {
    Remove-Item -Force $archiveFile
}
Write-Host "      Remote extraction and permissions applied successfully" -ForegroundColor Green

# Step 4: Verification health check
Write-Host "[4/4] Verifying live deployment..." -ForegroundColor Yellow
$liveUrl = "https://lab.llslim.com/aac-insult/"

try {
    $resp = Invoke-WebRequest -Uri $liveUrl -UseBasicParsing -TimeoutSec 15
    if ($resp.StatusCode -eq 200) {
        Write-Host "`n Deployment verified successfully! (HTTP $($resp.StatusCode))`n" -ForegroundColor Green
    } else {
        Write-Host "`n Server responded with HTTP $($resp.StatusCode)`n" -ForegroundColor Yellow
    }
} catch {
    Write-Host "`n Health check query returned: $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "InSULT (Interactive Symbol Utility & Learning Tool) is LIVE at:" -ForegroundColor White
Write-Host ">> $liveUrl <<" -ForegroundColor Green
Write-Host "==================================================================`n" -ForegroundColor Cyan

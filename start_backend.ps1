# ============================================================
# Smart Crop - Backend Server Startup Script
# Run this script BEFORE launching the Flutter app.
# ============================================================

$backendDir = "$PSScriptRoot\backend"
$venvPython = "$backendDir\venv\Scripts\python.exe"
$venvUvicorn = "$backendDir\venv\Scripts\uvicorn.exe"

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  Smart Crop Backend Server" -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Cyan

# --- Step 1: Get local IP ---
$ipv4 = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
    $_.InterfaceAlias -notmatch "Loopback" -and
    $_.IPAddress -notmatch "^169\." -and
    $_.PrefixOrigin -eq "Dhcp"
} | Select-Object -First 1).IPAddress

if (-not $ipv4) {
    # Fallback: try any non-loopback IPv4
    $ipv4 = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
        $_.IPAddress -notmatch "^127\." -and $_.IPAddress -notmatch "^169\."
    } | Select-Object -First 1).IPAddress
}

Write-Host ""
Write-Host "  Local IP Address : $ipv4" -ForegroundColor Yellow
Write-Host "  Backend URL      : http://${ipv4}:8000" -ForegroundColor Yellow
Write-Host ""

# --- Step 2: Check if apiUrl in Flutter matches ---
$mainDart = "$PSScriptRoot\flutter_application_1\lib\main.dart"
if (Test-Path $mainDart) {
    $currentApiUrl = (Select-String -Path $mainDart -Pattern 'const String apiUrl = "(.+)"').Matches.Groups[1].Value
    if ($currentApiUrl -and $currentApiUrl -ne "http://${ipv4}:8000") {
        Write-Host "  [WARNING] Flutter apiUrl mismatch!" -ForegroundColor Red
        Write-Host "    Current  : $currentApiUrl" -ForegroundColor Red
        Write-Host "    Expected : http://${ipv4}:8000" -ForegroundColor Yellow
        Write-Host ""
        $fix = Read-Host "  Auto-fix Flutter apiUrl? (y/n)"
        if ($fix -eq 'y' -or $fix -eq 'Y') {
            $dartContent = Get-Content $mainDart -Raw
            $dartContent = $dartContent -replace 'const String apiUrl = ".+";', "const String apiUrl = `"http://${ipv4}:8000`";"
            Set-Content $mainDart $dartContent -NoNewline
            Write-Host "  [OK] Flutter apiUrl updated to http://${ipv4}:8000" -ForegroundColor Green
        }
    } else {
        Write-Host "  [OK] Flutter apiUrl matches: $currentApiUrl" -ForegroundColor Green
    }
}

Write-Host ""

# --- Step 3: Verify python and venv ---
if (-not (Test-Path $venvPython)) {
    Write-Host "  [ERROR] Python venv not found at: $venvPython" -ForegroundColor Red
    Write-Host "  Please create venv: python -m venv venv" -ForegroundColor Yellow
    exit 1
}

Write-Host "  [OK] Python venv found" -ForegroundColor Green

# --- Step 4: Check if port 8000 is already in use ---
$portInUse = netstat -ano | Select-String ":8000 " | Select-String "LISTENING"
if ($portInUse) {
    Write-Host "  [WARNING] Port 8000 already in use. Killing old process..." -ForegroundColor Yellow
    $pid8000 = ($portInUse -split "\s+")[-1]
    try { Stop-Process -Id $pid8000 -Force -ErrorAction SilentlyContinue } catch {}
    Start-Sleep -Seconds 1
    Write-Host "  [OK] Port 8000 freed" -ForegroundColor Green
}

# --- Step 5: Start server ---
Write-Host ""
Write-Host "  Starting FastAPI server on 0.0.0.0:8000 ..." -ForegroundColor Cyan
Write-Host "  Access locally : http://localhost:8000" -ForegroundColor White
Write-Host "  Access from phone: http://${ipv4}:8000" -ForegroundColor White
Write-Host "  API docs        : http://localhost:8000/docs" -ForegroundColor White
Write-Host ""
Write-Host "  Press Ctrl+C to stop the server." -ForegroundColor Gray
Write-Host "==================================================" -ForegroundColor Cyan

Set-Location $backendDir
& $venvPython -m uvicorn app:app --host 0.0.0.0 --port 8000 --reload

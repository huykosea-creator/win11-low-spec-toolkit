<#
.SYNOPSIS
  Xoa sach cac ung dung ghim (Pinned) mac dinh tren Start Menu Windows 11 bang Registry
  va tu dong GO KHOA Policy + khoi dong lai dong bo Shell (Explorer + StartMenu + SearchHost)
  bang Task Scheduler de khong bao gio mat thanh Taskbar va khong lech cache Pin to Start.
  Ho tro -Restore de khoi phuc Start Menu ve mac dinh ban dau bat cu luc nao.
#>
param(
    [switch]$Restore
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "SilentlyContinue"
$policyPath = "HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start"
$startPkg = Join-Path $env:LOCALAPPDATA "Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState"
$start2Bin = Join-Path $startPkg "start2.bin"

function Restart-Win11ShellSafely {
    Stop-Process -Name "StartMenuExperienceHost","SearchHost","ShellExperienceHost","explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 550
    $tn = "Win11ToolkitRestartShell"
    $created = $false
    try {
        & schtasks.exe /Create /TN $tn /TR "C:\Windows\explorer.exe" /SC ONCE /ST 23:59 /F | Out-Null
        if ($LASTEXITCODE -eq 0) {
            & schtasks.exe /Run /TN $tn | Out-Null
            Start-Sleep -Milliseconds 1500
            & schtasks.exe /Delete /TN $tn /F | Out-Null
            $created = $true
        }
    } catch {}
    if (-not $created) {
        Start-Process "C:\Windows\explorer.exe"
    }
}

if ($Restore) {
    Remove-ItemProperty -Path $policyPath -Name "ConfigureStartPins","ConfigureStartPins_ProviderSet","ConfigureStartPins_WinningProvider" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" -Name "DisableWindowsConsumerFeatures" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKCU:\Software\Policies\Microsoft\Windows\Explorer" -Name "LockedStartLayout" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer" -Name "LockedStartLayout" -ErrorAction SilentlyContinue
    Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 450
    Remove-Item -Path $start2Bin,(Join-Path $startPkg "start.bin") -Force -ErrorAction SilentlyContinue
    Restart-Win11ShellSafely
    Write-Host "[OK] Da khoi phuc Start Menu Windows 11 ve mac dinh va dong bo lai Explorer + SearchHost!"
    exit 0
}

Remove-ItemProperty -Path "HKCU:\Software\Policies\Microsoft\Windows\Explorer" -Name "LockedStartLayout" -ErrorAction SilentlyContinue
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer" -Name "LockedStartLayout" -ErrorAction SilentlyContinue

try {
    # 1. Ghi tam Policy ConfigureStartPins = {"pinnedList":[]}
    if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
    Set-ItemProperty -Path $policyPath -Name "ConfigureStartPins" -Type String -Value '{"pinnedList":[]}'
    Set-ItemProperty -Path $policyPath -Name "ConfigureStartPins_ProviderSet" -Type DWord -Value 1
    Set-ItemProperty -Path $policyPath -Name "ConfigureStartPins_WinningProvider" -Type String -Value "B5292708-1619-419B-9923-E5D9F3925E71"

    # 2. Xoa cache start2.bin cu va cho StartMenuExperienceHost tu sinh start2.bin trong
    Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 400
    if (Test-Path $startPkg) {
        Remove-Item -Path $start2Bin -Force -ErrorAction SilentlyContinue
        Remove-Item -Path (Join-Path $startPkg "start.bin") -Force -ErrorAction SilentlyContinue
    }

    $deadline = (Get-Date).AddSeconds(6)
    while ((Get-Date) -lt $deadline) {
        if ((Test-Path $start2Bin) -and ((Get-Item $start2Bin).Length -gt 0)) {
            break
        }
        Start-Sleep -Milliseconds 350
    }
    Start-Sleep -Milliseconds 500
} finally {
    # 3. BAT BUOC GO BO Policy ConfigureStartPins & dong bo lai Explorer + SearchHost + StartMenu
    Remove-ItemProperty -Path $policyPath -Name "ConfigureStartPins","ConfigureStartPins_ProviderSet","ConfigureStartPins_WinningProvider" -ErrorAction SilentlyContinue
    Restart-Win11ShellSafely
}

Write-Host "[OK] Da xoa sach Pinned tren Start Menu Windows 11, go bo Policy va dong bo lai Explorer + SearchHost!"

<#
.SYNOPSIS
  Nhan dien o cung hien tai va chia them o D an toan tu o C (Windows 11 KTV Toolkit).
.DESCRIPTION
  - Neu o C <= 180GB (vi du 120GB/128GB) hoac da co o dia khac -> thong bao ro va bo qua an toan.
  - Neu chi co duy nhat o C (> 180GB) va du dung luong thu gon an toan -> thu gon o C (Resize-Partition)
    va tao phan vung moi (mac dinh o D:, dinh dang NTFS) khong lam mat du lieu tren o C.
#>
param(
    [switch]$CheckOnly,
    [switch]$OpenDiskMgmt,
    [int]$SizeGB = 0,
    [string]$DriveLetter = "D",
    [string]$Label = "DATA"
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

if ($OpenDiskMgmt) {
    Start-Process "diskmgmt.msc"
    exit 0
}

# Kiem tra quyen Administrator khi thuc hien chia o
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

$fixedVols = @(Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' })
$cVol = $fixedVols | Where-Object { $_.DriveLetter -eq 'C' } | Select-Object -First 1
if (-not $cVol) {
    Write-Error "Khong tim thay phan vung he thong C:!"
    exit 1
}

$otherVols = @($fixedVols | Where-Object { $_.DriveLetter -ne 'C' })
$cSizeGB = [math]::Round($cVol.Size / 1GB, 2)
$cFreeGB = [math]::Round($cVol.SizeRemaining / 1GB, 2)
$cUsedGB = [math]::Round(($cVol.Size - $cVol.SizeRemaining) / 1GB, 2)

$cPart = Get-Partition -DriveLetter C
$sup = Get-PartitionSupportedSize -DriveLetter C
$maxShrinkGB = [math]::Floor(($cPart.Size - $sup.SizeMin) / 1GB)

if ($CheckOnly) {
    Write-Host "=== KIEM TRA O CUNG HIEN TAI ==="
    Write-Host "O C: Tong = $cSizeGB GB | Da dung = $cUsedGB GB | Trong = $cFreeGB GB | Thu gon toi da = $maxShrinkGB GB"
    if ($otherVols.Count -gt 0) {
        $letters = ($otherVols | ForEach-Object { "$($_.DriveLetter): ($([math]::Round($_.Size/1GB,1)) GB)" }) -join ", "
        Write-Host "[BO QUA] May da co o cung/phan vung khac: $letters"
    } elseif ($cSizeGB -le 180) {
        Write-Host "[BO QUA] O C chi co $cSizeGB GB (<= 180 GB, vi du o 120GB) - Khong nen chia them o D!"
    } else {
        Write-Host "[SAN SANG] O C > 180 GB va chua co o nao khac. Co the chia them o ${DriveLetter}: (toi da $maxShrinkGB GB)."
    }
    exit 0
}

if (-not $isAdmin) {
    Write-Error "Can chay Tool bang quyen Administrator (Run as Administrator) de thuc hien chia o cung!"
    exit 1
}

if ($otherVols.Count -gt 0) {
    Write-Error "May da co phan vung co dinh khac ngoai o C:. Tu dong bo qua de tranh trung lap."
    exit 1
}

if ($cSizeGB -le 180) {
    Write-Error "O C chi co $cSizeGB GB (<= 180 GB). Bo qua chia them o D de dam bao dung luong cho Windows."
    exit 1
}

$cleanLetter = ($DriveLetter.Trim().TrimEnd(':').ToUpper())
if ($cleanLetter -notmatch '^[D-Z]$') {
    Write-Error "Ky tu o dia khong hop le: $DriveLetter"
    exit 1
}
if (Get-Volume -DriveLetter $cleanLetter -ErrorAction SilentlyContinue) {
    Write-Error "Ky tu o dia ${cleanLetter}: dang duoc su dung!"
    exit 1
}

$minSafeCGB = [math]::Max(100, [math]::Ceiling($cUsedGB + 25))
$safeMaxDGB = [math]::Min($maxShrinkGB, [math]::Floor($cSizeGB - $minSafeCGB))
if ($SizeGB -lt 20 -or $SizeGB -gt $safeMaxDGB) {
    Write-Error "Dung luong o ${cleanLetter}: yeu cau ($SizeGB GB) vuot muc an toan (cho phep: 20 GB .. $safeMaxDGB GB)."
    exit 1
}

$shrinkBytes = [int64]$SizeGB * 1GB
$newCBytes = [int64]$cPart.Size - $shrinkBytes
if ($newCBytes -lt [int64]$sup.SizeMin) {
    Write-Error "Kich thuoc o C sau khi thu gon nho hon muc SizeMin he thong cho phep."
    exit 1
}

$cleanLabel = ($Label -replace '[^A-Za-z0-9 _\-]', '').Trim()
if (-not $cleanLabel) { $cleanLabel = "DATA" }
if ($cleanLabel.Length -gt 32) { $cleanLabel = $cleanLabel.Substring(0, 32) }

Write-Host "[1/2] Dang thu gon o C: xuong con $([math]::Round($newCBytes/1GB, 2)) GB (khong mat du lieu)..."
Resize-Partition -DriveLetter C -Size $newCBytes

Write-Host "[2/2] Dang tao phan vung moi ${cleanLetter}: ($SizeGB GB, NTFS, Nhan: $cleanLabel)..."
$newPart = New-Partition -DiskNumber $cPart.DiskNumber -UseMaximumSize -DriveLetter $cleanLetter
Format-Volume -Partition $newPart -FileSystem NTFS -NewFileSystemLabel $cleanLabel -Confirm:$false | Out-Null

Write-Host "[OK] Da chia xong thanh cong o ${cleanLetter}: ($SizeGB GB, NTFS - $cleanLabel)!"

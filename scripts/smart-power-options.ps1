<#
.SYNOPSIS
  Cau hinh Power Options, che do Sleep & hanh dong nut vat ly / gap nap Laptop thong minh (Win 11 KTV Toolkit).
.DESCRIPTION
  - Desktop + Wi-Fi: Bat buoc KHONG Sleep (0), Nut nguon = Tat may (3), Nut Sleep = Khong lam gi (0).
  - Desktop + Mang day (LAN): Sleep 1-3 tieng (mac dinh 120 phut), Nut nguon = Tat may (3), Nut Sleep = Sleep (1).
  - Laptop: Dung pin Sleep >= 15p & Gap nap = Sleep (1); Cam sac tat Sleep (0) & Gap nap = Khong lam gi (0).
  - Gia tri nut (powercfg SUB_BUTTONS): 0=Do nothing, 1=Sleep, 2=Hibernate, 3=Shut down, 4=Turn off display (Power/Sleep).
#>
param(
    [ValidateSet("auto", "manual")]
    [string]$Mode = "auto",
    [ValidateSet("auto", "desktop", "laptop")]
    [string]$DeviceType = "auto",
    [ValidateSet("auto", "wifi", "lan")]
    [string]$NetType = "auto",
    [int]$AcSleepMin = -1,
    [int]$DcSleepMin = 15,
    [int]$AcMonitorMin = 15,
    [int]$DcMonitorMin = 10,
    [int]$PowerBtnAc = 3,
    [int]$PowerBtnDc = 3,
    [int]$SleepBtnAc = -1,
    [int]$SleepBtnDc = 1,
    [int]$LidAc = 0,
    [int]$LidDc = 1
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

if ($Mode -eq "manual") {
    Write-Host "[Power Options] Dang mo bang dieu khien Power Options (powercfg.cpl)..."
    Start-Process "powercfg.cpl"
    exit 0
}

# 1. Tu dong nhan dien Laptop vs Desktop (kiem tra pin Win32_Battery)
if ($DeviceType -eq "auto") {
    $bat = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue
    if ($bat) { $DeviceType = "laptop" } else { $DeviceType = "desktop" }
}

# 2. Tu dong nhan dien mang day (LAN) vs Wi-Fi
if ($NetType -eq "auto") {
    $ifaces = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
        Where-Object { $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' }
    $hasLan = $false
    $hasWifi = $false
    foreach ($if in $ifaces) {
        $t = $if.NetworkInterfaceType.ToString().ToLower()
        $n = ($if.Name + " " + $if.Description).ToLower()
        if ($t -like "*wireless*" -or $n -like "*wi-fi*" -or $n -like "*wireless*") {
            $hasWifi = $true
        } elseif ($t -like "*ethernet*" -and $n -notlike "*virtual*" -and $n -notlike "*tailscale*" -and $n -notlike "*bluetooth*") {
            $hasLan = $true
        }
    }
    if ($hasLan) { $NetType = "lan" } elseif ($hasWifi) { $NetType = "wifi" } else { $NetType = "wifi" }
}

# 3. Ap dung quy tac nguon & nut vat ly chuan KTV
if ($DeviceType -eq "desktop") {
    if ($NetType -eq "wifi") {
        $AcSleepMin = 0
        if ($SleepBtnAc -lt 0) { $SleepBtnAc = 0 }
    } else {
        if ($AcSleepMin -lt 60 -or $AcSleepMin -gt 180) { $AcSleepMin = 120 }
        if ($SleepBtnAc -lt 0) { $SleepBtnAc = 1 }
    }
    & powercfg.exe /change standby-timeout-ac $AcSleepMin
    & powercfg.exe /change monitor-timeout-ac $AcMonitorMin
    & powercfg.exe /change hibernate-timeout-ac 0
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_BUTTONS PBUTTONACTION $PowerBtnAc
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_BUTTONS SBUTTONACTION $SleepBtnAc
    & powercfg.exe /setactive SCHEME_CURRENT
    Write-Host "[OK] Desktop ($($NetType.ToUpper())): AC Sleep=$AcSleepMin phut | PowerBtn=$PowerBtnAc | SleepBtn=$SleepBtnAc."
} else {
    if ($DcSleepMin -lt 15) { $DcSleepMin = 15 }
    if ($AcSleepMin -lt 0) { $AcSleepMin = 0 }
    if ($SleepBtnAc -lt 0) { $SleepBtnAc = 1 }
    & powercfg.exe /change standby-timeout-dc $DcSleepMin
    & powercfg.exe /change standby-timeout-ac $AcSleepMin
    & powercfg.exe /change monitor-timeout-dc $DcMonitorMin
    & powercfg.exe /change monitor-timeout-ac $AcMonitorMin
    & powercfg.exe /change hibernate-timeout-ac 0
    & powercfg.exe /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS PBUTTONACTION $PowerBtnDc
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_BUTTONS PBUTTONACTION $PowerBtnAc
    & powercfg.exe /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS SBUTTONACTION $SleepBtnDc
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_BUTTONS SBUTTONACTION $SleepBtnAc
    & powercfg.exe /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION $LidDc
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION $LidAc
    & powercfg.exe /setactive SCHEME_CURRENT
    Write-Host "[OK] Laptop: Pin Sleep=$DcSleepMin p / Sac Sleep=$AcSleepMin p | Lid(DC=$LidDc,AC=$LidAc) | PowerBtn(DC=$PowerBtnDc,AC=$PowerBtnAc) | SleepBtn(DC=$SleepBtnDc,AC=$SleepBtnAc)."
}

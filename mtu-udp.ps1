# ================================
# Auto Optimize UDP & MTU Windows 11
# ================================

# Temukan interface aktif yang bukan loopback
$active = Get-NetIPInterface | Where-Object {
    $_.AddressFamily -eq 'IPv4' -and 
    $_.ConnectionState -eq 'Connected' -and
    $_.InterfaceAlias -notmatch "Loopback"
} | Sort-Object -Property ifIndex | Select-Object -First 1

if (-not $active) {
    Write-Host "Tidak dapat menemukan interface jaringan aktif (bukan loopback). Pastikan adapter terhubung."
    exit 1
}

$alias = $active.InterfaceAlias
# fallback LinkSpeed jika null
$linkSpeed = if ($active.LinkSpeed) { $active.LinkSpeed } else { 100000000 } # default 100Mbps

Write-Host "Interface aktif: $alias"
Write-Host ("LinkSpeed: {0:N0} bps" -f $linkSpeed)

# Tentukan mode otomatis berdasarkan LinkSpeed
if ($linkSpeed -ge 1000000000) {
    $mode = "LAN"
    $mtu = 9000
} else {
    $mode = "WAN"
    $mtu = 1400
}

Write-Host "Mode terdeteksi: $mode"
Write-Host "Mengatur MTU ke $mtu ..."

# Set MTU IPv4 & IPv6
netsh interface ipv4 set subinterface "`"$alias`"" mtu=$mtu store=persistent | Out-Null
netsh interface ipv6 set subinterface "`"$alias`"" mtu=$mtu store=persistent | Out-Null

# Restart adapter
Write-Host "Restarting adapter $alias..."
Disable-NetAdapter -Name $alias -Confirm:$false -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
Enable-NetAdapter -Name $alias -Confirm:$false -ErrorAction SilentlyContinue

# Optimasi NIC untuk UDP low-latency
$nicProps = @(
    "Large Send Offload v2 (IPv4)",
    "Large Send Offload v2 (IPv6)",
    "UDP Checksum Offload (IPv4)",
    "UDP Checksum Offload (IPv6)"
)

foreach ($prop in $nicProps) {
    try {
        Set-NetAdapterAdvancedProperty -Name $alias -DisplayName $prop -DisplayValue "Disabled" -ErrorAction SilentlyContinue
        Write-Host "Disabled $prop"
    } catch {
        Write-Host "Gagal disable $prop (mungkin tidak tersedia pada NIC ini)"
    }
}

Write-Host "======================================"
Write-Host "Optimasi UDP & MTU selesai!"
Write-Host "Interface: $alias"
Write-Host "Mode: $mode"
Write-Host "MTU: $mtu"
Write-Host ("LinkSpeed: {0:N0} bps" -f $linkSpeed)
Write-Host "UDP low-latency optimizations applied."
Write-Host "======================================"

# ============================================================
#  OPTIMIZACION PARA GAMING
#  Compatible con Windows 11 v. 25H2 (y Windows 10, salvo lo que avisa cada opcion).
#  La app Brio.ps1 lee de aca la lista de opciones ($ListaOpciones) y las corre en un hilo aparte,
#  junto con Comun.ps1: S = Si, R = Restaurar al valor por defecto de Windows (o al que tenias), N = no se toca.
#  Cada cambio se verifica y queda anotado en la carpeta "logs".
#  Este archivo solo define cosas: cargarlo no cambia nada en la PC.
# ============================================================

# Opciones que necesitan reiniciar para aplicarse. Solo se pide reiniciar si alguna de estas cambio algo de verdad.
$ReinGaming = @('tk', 'pj', 'notif', 'gf', 'mpo', 'msi', 'gpx', 'pca', 'tr', 'mi', 'vbs', 'md', 'll', 'nag', 'nic', 'dup', 'spc', 'xbt', 'fsm', 'nim', 'bcd', 'dyt', 'qos', 'w5g', 'wro', 'wps', 'msn')
$GameBarProtocolos = @('ms-gamingoverlay', 'ms-gamebar', 'ms-gamebarservices')

# Ajustes del reloj en el arranque que guias viejas y otros optimizadores fuerzan (opcion bcd). Sin ellos decide Windows.
$BcdReloj = @('useplatformclock', 'useplatformtick', 'disabledynamictick', 'tscsyncpolicy')
# Antes de tocar el arranque con bcdedit: BitLocker prendido se suspende un reinicio, asi no pide la clave
function Pausar-BitLocker {
    try {
        $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        if ([string]$bl.ProtectionStatus -eq 'On') { Suspend-BitLocker -MountPoint $env:SystemDrive -RebootCount 1 -ErrorAction Stop | Out-Null; Log 'INFO' 'BitLocker suspendido hasta el proximo reinicio (para que no pida la clave por el cambio en el arranque)' }
    } catch { }
}
# Concentradores y aparatos USB que Windows puede apagar para ahorrar energia (opcion usb). Los HID por Bluetooth no van.
function Usb-Energia {
    return @(Get-CimInstance -Namespace 'root\wmi' -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object { ([string]$_.InstanceName) -match '^(USB\\|HID\\VID_)' })
}

# Aparatos USB y placas de red que elegiste no tocar en la app ("Elegir dispositivos"): usb_excluir.txt (InstanceName) y red_excluir.txt (InterfaceGuid)
function Excluidos([string]$que) {
    $f = Join-Path $env:ProgramData ('Brio\' + $que + '_excluir.txt')
    if (-not (Test-Path -LiteralPath $f)) { return @() }
    return @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
}

# WiFi: cada marca llama distinto a sus opciones avanzadas, asi que se buscan por nombre (ingles o espanol).
# b5 = banda preferida (5 GHz), ro = agresividad de itinerancia (lo mas bajo), mi = ahorro de energia MIMO (sin SMPS)
$WifiOpc = @{
    b5 = '(?i)preferred band|band preference|banda preferida|preferencia de banda'
    ro = '(?i)roaming aggressiveness|roaming sensitivity|agresividad de (la )?itinerancia|sensibilidad de (la )?itinerancia'
    mi = '(?i)mimo power save|smps'
}
function Wifi-Placas { return @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { ($_.NdisPhysicalMedium -eq 9) -and ([string]$_.Status -ne 'Disabled') }) }
function Wifi-Prop($ad, [string]$que) { return (@($ad | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.DisplayName) -match $WifiOpc[$que] }) | Select-Object -First 1) }
# El valor que se quiere poner (el RegistryValue), o $null si la placa no tiene uno que sirva
function Wifi-Objetivo([string]$que, $pr) {
    $vd = @($pr.ValidDisplayValues); $vr = @($pr.ValidRegistryValues)
    if (($vd.Count -eq 0) -or ($vd.Count -ne $vr.Count)) {
        if ($que -ne 'ro') { return $null }
    }
    if ($que -eq 'b5') {
        $c = @(); for ($k = 0; $k -lt $vd.Count; $k++) { if (([string]$vd[$k] -match '(?i)(?<![\d.])5\s*G') -and ([string]$vd[$k] -notmatch '(?i)only|solo|unicamente')) { $c += $k } }
        if ($c.Count -eq 0) { return $null }
        $p = @($c | Where-Object { [string]$vd[$_] -match '(?i)prefer' })
        return [string]$vr[$(if ($p.Count -gt 0) { $p[0] } else { $c[0] })]
    }
    if ($que -eq 'ro') {
        $n = @($vr | Where-Object { ([string]$_) -match '^\d+$' } | ForEach-Object { [int]$_ } | Sort-Object)
        if ($n.Count -eq 0) { return $null }
        return [string]$n[0]
    }
    for ($k = 0; $k -lt $vd.Count; $k++) { if ([string]$vd[$k] -match '(?i)no smps|sin smps|^disabled$|desactivad') { return [string]$vr[$k] } }
    return $null
}

# Planes de energia: algunas opciones se ponen en todos los planes, asi no se pierden si despues cambias de plan
function Planes-Energia { return @([regex]::Matches((& powercfg.exe /list 2>$null | Out-String), '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}') | ForEach-Object { $_.Value.ToLower() } | Sort-Object -Unique) }
function Pc-Poner([string]$sub, [string]$set, $ac, $dc) {
    $ok = $true
    foreach ($g in @(Planes-Energia)) {
        if ($null -ne $ac) { & powercfg.exe /setacvalueindex $g $sub $set ([string]$ac) 2>&1 | Out-Null; if ($LASTEXITCODE -ne 0) { $ok = $false } }
        if ($null -ne $dc) { & powercfg.exe /setdcvalueindex $g $sub $set ([string]$dc) 2>&1 | Out-Null; if ($LASTEXITCODE -ne 0) { $ok = $false } }
    }
    & powercfg.exe /setactive SCHEME_CURRENT 2>&1 | Out-Null
    return $ok
}
# Lo que tiene un plan (el activo si no se dice cual): @(enchufada, a bateria), o $null si Windows no tiene esa opcion
function Pc-Leer([string]$sub, [string]$set, [string]$plan = 'SCHEME_CURRENT') {
    $o = (& powercfg.exe /q $plan $sub $set 2>$null | Out-String)
    $m = @([regex]::Matches($o, ':\s*0x([0-9a-fA-F]{8})\s*$', 'Multiline'))
    if ($m.Count -lt 2) { return $null }
    return @([Convert]::ToInt32($m[$m.Count - 2].Groups[1].Value, 16), [Convert]::ToInt32($m[$m.Count - 1].Groups[1].Value, 16))
}
$PcWifi = @('19cbb8fa-5279-450e-9fac-8a3d5fedd0c1', '12bbebe6-58d6-4636-95bb-3217ef867c1a')

# "Quitar Xbox completo" (xbt): servicios, apps (instaladas y provisionadas) y la tarea de guardado en la nube.
# Las apps que R reinstala van con su Id de la Microsoft Store; las demas se avisan en el log para instalarlas a mano.
$XbtServicios = @('XblAuthManager', 'XblGameSave', 'XboxGipSvc', 'XboxNetApiSvc', 'GamingServices', 'GamingServicesNet')
$XbtApps = @('Microsoft.GamingApp*', 'Microsoft.XboxIdentityProvider*', 'Microsoft.Xbox.TCUI*', 'Microsoft.XboxApp*',
    'Microsoft.XboxSpeechToTextOverlay*', 'Microsoft.GamingServices*')
$XbtGameBar = @('Microsoft.XboxGamingOverlay*', 'Microsoft.XboxGameOverlay*')
$XbtReinstalar = @('Microsoft.GamingServices=9MWPM2CQNLHN', 'Microsoft.GamingApp=9MV0B5HZVK9Z', 'Microsoft.XboxIdentityProvider=9WZDNCRD1HKW', 'Microsoft.XboxGamingOverlay=9NZKPSTSNW4P')
$XbtTarea = '\Microsoft\XblGameSave\XblGameSaveTask'

$dnsCand = [ordered]@{
    'Cloudflare' = @('1.1.1.1', '1.0.0.1')
    'Google'     = @('8.8.8.8', '8.8.4.4')
    'OpenDNS'    = @('208.67.222.222', '208.67.220.220')
}
# Quad9 se saco de la lista en v1.0.17 (se caia seguido). Se sigue reconociendo para pasar a otro a quien lo tenga puesto por Brio.
$dnsViejos = @('9.9.9.9', '149.112.112.112')
# Este DNS lo puso Brio? Desde v1.0.17 son dos proveedores distintos (el mas rapido y, de respaldo, el que le sigue); antes eran
# los dos del mismo
# Los DNS que dan el router o el proveedor por DHCP (de cualquier placa): desde v1.0.17 son uno mas de la lista de "DNS mas rapido"
function Ips-Proveedor {
    $r = @()
    foreach ($k in @(Get-ChildItem -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' -ErrorAction SilentlyContinue)) {
        $pp = Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue
        if ($pp.EnableDHCP -ne 1) { continue }
        foreach ($x in ([string]$pp.DhcpNameServer -split '[,\s]+')) {
            $ip = $null
            if ($x -and [ipaddress]::TryParse($x, [ref]$ip) -and ($ip.AddressFamily -eq 'InterNetwork') -and ($r -notcontains $x)) { $r += $x }
        }
    }
    return $r
}
function Es-DnsBrio($ips) {
    $x = @($ips | Where-Object { $_ })
    if ($x.Count -eq 0) { return $false }
    $mios = @($dnsCand.Values | ForEach-Object { $_ }) + $dnsViejos + @(Ips-Proveedor)
    return (@($x | Where-Object { $mios -notcontains $_ }).Count -eq 0)
}

# ---------- DNS automatico (parte de la opcion dns) ----------
# Una tarea de Windows (corre como SYSTEM, sin ventana ni programa residente) ejecuta este script SOLO cuando Windows avisa que
# cambio la conexion de red (se conecta, se desconecta, pasa a "sin internet"), al arrancar y una vez por hora (v5).
# Solo toca las placas que cambio Brio (tienen su copia dns_*.txt y usan uno de los DNS de la lista).
#  - Si el DNS actual no responde: mide los demas y cambia al mas rapido.
#  - Si ninguno de la lista responde: vuelve al DNS original (el de la copia dns_*.txt) para descartar que el problema sea la lista,
#    y deja una marca dns_*.flag para seguir cuidando esa placa: cuando la lista vuelve a responder, pasa de nuevo al mas rapido.
#  - v4: una placa que se conecta despues (el WiFi si aplicaste con cable, un adaptador USB) y tiene el DNS automatico del router
#    tambien pasa al mas rapido, con su copia. Si tiene un DNS puesto a mano (Pi-hole, el del trabajo), no se toca.
#  - v5: si el DNS anda pero otro de la lista es claramente mas rapido (por lo menos 15 ms y un 25% menos), se pasa a ese.
#    Con un juego de tu lista abierto no se cambia (queda para la revision siguiente). Si el DNS se cae, se cambia igual.
#  - v6: al prender la PC (o al iniciar sesion, tambien con el inicio rapido de Windows) espera a que haya internet y pasa al mas
#    rapido con un margen chico (2 ms y un 10% menos), una sola vez por encendido. Anota el resultado en autodns.log.
#  - v7: los dos DNS de la placa son de proveedores distintos, asi si se cae uno Windows usa el otro al instante, sin esperar a esta
#    tarea. Ademas de paginas grandes prueba Discord y Steam (un DNS puede andar con Google y fallar justo con esos). La tarea se
#    ejecuta tambien cuando Windows anota que un DNS no contesto (evento 1014) y cada 15 minutos; la velocidad, una vez por hora.
#  - v8: el DNS del proveedor (el que da el router por DHCP) es uno mas de la lista: se mide, se vigila y, si es el mas rapido, la placa
#    queda en "DNS automatico" en vez de llevar uno fijo.
$DnsAutoScript = @'
# BrioDNS v8 (la app mira esta linea: si cambia como funciona el script, subir el numero aca y en el chequeo de Brio.ps1)
$ErrorActionPreference = 'SilentlyContinue'
# Windows tarda unos segundos en terminar de acomodar la red despues del aviso
Start-Sleep -Seconds 6
$dir = Join-Path $env:ProgramData 'Brio'
$log = Join-Path $dir 'autodns.log'
$cand = [ordered]@{
__CAND__
}
# DNS que Brio ponia antes y saco de la lista: la placa que los tenga pasa a otro
$viejos = @(__VIEJOS__)
# v8: el DNS del proveedor (el que da el router por DHCP) es uno mas de la lista. Si ya es uno de los de arriba (el router da 1.1.1.1), no se suma
$tcpip = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\'
foreach ($a in @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })) {
    $pp = Get-ItemProperty -Path ($tcpip + $a.InterfaceGuid)
    if ($pp.EnableDHCP -ne 1) { continue }
    $ips = @(([string]$pp.DhcpNameServer -split '[,\s]+') | Where-Object { $ip = $null; $_ -and [ipaddress]::TryParse($_, [ref]$ip) -and $ip.AddressFamily -eq 'InterNetwork' } | Select-Object -First 2)
    if ($ips.Count -gt 0) {
        if (@($cand.Values | Where-Object { $_ -contains $ips[0] }).Count -eq 0) { $cand['Proveedor'] = $ips }
        break
    }
}
# Lo que tiene que encontrar un DNS sano
$criticos = 'google.com', 'discord.com', 'gateway.discord.gg', 'microsoft.com', 'cloudflare.com', 'steampowered.com'
function Anotar([string]$t) {
    try {
        if ((Test-Path -LiteralPath $log) -and ((Get-Item -LiteralPath $log).Length -gt 100KB)) { Remove-Item -LiteralPath $log -Force }
        Add-Content -LiteralPath $log -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $t)
    } catch { }
}
function Resuelve([string]$ip, [string]$d) {
    try { return (@(Resolve-DnsName -Name $d -Server $ip -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Where-Object { $_.IPAddress -and ($_.IPAddress -ne '0.0.0.0') }).Count -gt 0) } catch { return $false }
}
# Lo que un DNS no encuentra en dos intentos. Si falla con los dos primeros esta caido: no se sigue (cada pregunta sin respuesta tarda 7 segundos)
function Fallan([string]$ip) {
    $f = @(); $n = 0
    foreach ($d in $criticos) {
        $n++
        if (-not (Resuelve $ip $d)) { $f += $d }
        if (($n -eq 2) -and ($f.Count -eq 2)) { break }
    }
    if ($f.Count -eq 0) { return }
    Start-Sleep -Seconds 2
    if (($n -eq 2) -and (-not (Resuelve $ip $f[0]))) { return $criticos }
    if ($n -eq 2) { $f = $criticos }
    foreach ($d in $f) { if (-not (Resuelve $ip $d)) { $d } }
}
# Que DNS de la lista andan. Lo que no encuentra ninguno es un problema de esa pagina, no del DNS
function Los-Que-Andan([string]$yaVisto, $susFallas) {
    $f = @{}
    foreach ($k in $cand.Keys) { $f[$k] = $(if ($k -eq $yaVisto) { @($susFallas) } else { @(Fallan $cand[$k][0]) }) }
    $nadie = @($criticos | Where-Object { $d = $_; @($cand.Keys | Where-Object { $f[$_] -notcontains $d }).Count -eq 0 })
    if ($nadie.Count -eq $criticos.Count) { return }
    foreach ($k in $cand.Keys) { if (@($f[$k] | Where-Object { $nadie -notcontains $_ }).Count -eq 0) { $k } }
}
# Los dos DNS que van en la placa: el elegido y, de respaldo, el que le sigue (de otro proveedor)
function Par([string]$n, $medidos) {
    $o = @($medidos | Where-Object { $_.Nombre -ne $n } | Sort-Object Ms)
    if ($o.Count -gt 0) { return @($cand[$n][0], $cand[$o[0].Nombre][0]) }
    return @($cand[$n])
}
function Medir([string]$ip) {
    $doms = 'google.com', 'youtube.com', 'microsoft.com', 'steampowered.com', 'epicgames.com', 'riotgames.com', 'discord.com', 'twitch.tv', 'amazon.com', 'cloudflare.com'
    $t = @(); $fallos = 0
    foreach ($r in 1..3) {
        foreach ($d in $doms) {
            $sw = [Diagnostics.Stopwatch]::StartNew()
            $ok = $true
            try { Resolve-DnsName -Name $d -Server $ip -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Out-Null } catch { $ok = $false }
            $sw.Stop()
            if (-not $ok) { $fallos++ } elseif ($r -gt 1) { $t += $sw.Elapsed.TotalMilliseconds }
            if ($fallos -gt 3) { return $null }
        }
    }
    if ($t.Count -eq 0) { return $null }
    $o = @($t | Sort-Object)
    return [math]::Round($o[[int][math]::Floor(($o.Count - 1) / 2)], 1)
}
# Hay un juego abierto? Se miran tus juegos y los detectados (los mismos de la prioridad alta y la afinidad)
function Jugando {
    $f = Join-Path $dir 'listas_app.txt'
    if (-not (Test-Path -LiteralPath $f)) { return $false }
    $lista = @()
    foreach ($l in @(Get-Content -LiteralPath $f)) {
        if (($l -like 'juegos=*') -or ($l -like 'detectados=*')) { $lista += @(($l -split '=', 2)[1] -split ',' | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ }) }
    }
    if ($lista.Count -eq 0) { return $false }
    foreach ($p in @(Get-Process)) { if ($lista -contains ([string]$p.ProcessName).ToLower()) { return $true } }
    return $false
}
function Hay-Internet {
    foreach ($h in '1.1.1.1', '8.8.8.8', '208.67.222.222') {
        try {
            $c = New-Object Net.Sockets.TcpClient
            $r = $c.BeginConnect($h, 443, $null, $null)
            $ok = ($r.AsyncWaitHandle.WaitOne(2000) -and $c.Connected)
            $c.Close()
            if ($ok) { return $true }
        } catch { }
    }
    return $false
}

# Al prender la PC la red puede tardar en estar lista: se espera hasta 2 minutos a que haya internet
for ($i = 0; ($i -lt 12) -and (-not (Hay-Internet)); $i++) { Start-Sleep -Seconds 10 }
# Recien prendida la PC o recien iniciada la sesion (con el inicio rapido de Windows, prender no reinicia el sistema).
# Se hace una sola vez por encendido: la marca guarda cuando arranco Windows y cuando empezo la sesion.
$alPrender = $false; $marcaPrender = $null
try {
    $arr = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    $ses = $(try { @(Get-Process -Name explorer -ErrorAction Stop | Sort-Object StartTime)[0].StartTime } catch { $null })
    $ahora = Get-Date
    $reciente = (($ahora - $arr).TotalMinutes -lt 10) -or ($ses -and (($ahora - $ses).TotalMinutes -lt 10))
    $marcaPrender = $arr.ToString('o') + '|' + $(if ($ses) { $ses.ToString('o') } else { '' })
    $hecha = [string](Get-Content -LiteralPath (Join-Path $dir 'dns_prender.txt') -TotalCount 1)
    $alPrender = $reciente -and ($hecha -ne $marcaPrender)
} catch { }
function Marcar-Prender { if ($alPrender -and $marcaPrender) { Set-Content -LiteralPath (Join-Path $dir 'dns_prender.txt') -Value $marcaPrender } }

function Original([string]$guid) {
    $b = Join-Path $dir ('dns_' + $guid + '.txt')
    if (-not (Test-Path -LiteralPath $b)) { return $null }
    $l = [string](Get-Content -LiteralPath $b | Select-Object -First 1)
    if ($l -eq 'DHCP') { return ,@() }   # la coma evita que el arreglo vacio se convierta en $null
    if ($l -like 'STATIC=*') {
        $d = @(($l.Substring(7) -split '[,\s]+') | Where-Object { $ip = $null; $_ -and [ipaddress]::TryParse($_, [ref]$ip) -and $ip.AddressFamily -eq 'InterNetwork' })
        if ($d.Count -gt 0) { return $d }
    }
    return $null
}
function Poner-Dns($m, [string[]]$ips) {
    try { Set-DnsClientServerAddress -InterfaceIndex $m.Idx -ServerAddresses $ips -ErrorAction Stop } catch { }
    $n = @((Get-DnsClientServerAddress -InterfaceIndex $m.Idx -AddressFamily IPv4).ServerAddresses)
    return (($n -join ',') -eq ($ips -join ','))
}
# Deja la placa con ese DNS de la lista. El del proveedor es "DNS automatico" (el que da el router); sin DHCP se ponen sus IP fijas
function Aplicar($m, [string]$nombre, $medidos) {
    if ($nombre -ne 'Proveedor') { return (Poner-Dns $m (Par $nombre $medidos)) }
    if ((Get-ItemProperty -Path ($tcpip + $m.Guid)).EnableDHCP -ne 1) { return (Poner-Dns $m @($cand['Proveedor'])) }
    try { Set-DnsClientServerAddress -InterfaceIndex $m.Idx -ResetServerAddresses -ErrorAction Stop } catch { }
    return (-not [string](Get-ItemProperty -Path ($tcpip + $m.Guid)).NameServer)
}

# Placas que cuida Brio: tienen su copia dns_*.txt y usan un DNS de la lista, o estan en su DNS original por una caida (marca .flag)
$mias = @()
foreach ($a in @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })) {
    if (-not (Test-Path -LiteralPath (Join-Path $dir ('dns_' + $a.InterfaceGuid + '.txt')))) { continue }
    $act = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
    $nombre = $null
    $mios = @($cand.Values | ForEach-Object { $_ }) + $viejos
    $flag = Join-Path $dir ('dns_' + $a.InterfaceGuid + '.flag')
    if (($act.Count -gt 0) -and (@($act | Where-Object { $mios -notcontains $_ }).Count -eq 0)) {
        if (@($act | Where-Object { $viejos -contains $_ }).Count -gt 0) {
            $mias += [pscustomobject]@{ Idx = $a.ifIndex; Nombre = $a.Name; Guid = $a.InterfaceGuid; Dns = $null; Flag = $flag; Nueva = $true }
            continue
        }
        foreach ($k in $cand.Keys) { if ($cand[$k] -contains $act[0]) { $nombre = $k } }
    }
    if ($nombre) { $mias += [pscustomobject]@{ Idx = $a.ifIndex; Nombre = $a.Name; Guid = $a.InterfaceGuid; Dns = $nombre; Flag = $flag } }
    elseif (Test-Path -LiteralPath $flag) { $mias += [pscustomobject]@{ Idx = $a.ifIndex; Nombre = $a.Name; Guid = $a.InterfaceGuid; Dns = $null; Flag = $flag } }
}
# Placas que se conectaron despues de aplicar: si usan el DNS automatico, se guarda la copia y se marcan (.flag) para pasarlas al
# mas rapido. La marca hace que, si justo ahora la lista no responde, se sigan cuidando y pasen apenas vuelva.
if (@(Get-ChildItem -LiteralPath $dir -Filter 'dns_*.txt').Count -gt 0) {
    foreach ($a in @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })) {
        $bak = Join-Path $dir ('dns_' + $a.InterfaceGuid + '.txt')
        if (Test-Path -LiteralPath $bak) { continue }
        $ns = [string](Get-ItemProperty -Path ('HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $a.InterfaceGuid)).NameServer
        if ($ns) { continue }
        $flag = Join-Path $dir ('dns_' + $a.InterfaceGuid + '.flag')
        Set-Content -LiteralPath $bak -Value 'DHCP'
        if (-not (Test-Path -LiteralPath $bak)) { continue }
        Set-Content -LiteralPath $flag -Value (Get-Date).ToString('o')
        $mias += [pscustomobject]@{ Idx = $a.ifIndex; Nombre = $a.Name; Guid = $a.InterfaceGuid; Dns = $null; Flag = $flag; Nueva = $true }
        Anotar ($a.Name + ': se conecto despues de aplicar y usa el DNS automatico, se pasa al mas rapido de la lista')
    }
}
if ($mias.Count -eq 0) { exit }
$activas = @($mias | Where-Object { $_.Dns })
$enOriginal = @($mias | Where-Object { -not $_.Dns })

$sano = $true; $andan = $null; $fallas = @()
if ($activas.Count -gt 0) {
    $fallas = @(Fallan $cand[$activas[0].Dns][0])
    if ($fallas.Count -gt 0) {
        $andan = @(Los-Que-Andan $activas[0].Dns $fallas)
        $sano = ($andan -contains $activas[0].Dns)
    }
}
if ($sano -and ($enOriginal.Count -eq 0)) {
    # El DNS anda: se mira si otro de la lista es claramente mas rapido. Jugando no se cambia nada.
    if (Jugando) { exit }
    # La velocidad se compara al prender la PC y una vez por hora; el resto de las veces solo se mira que ande
    $fUlt = Join-Path $dir 'autodns_ultima.txt'
    if ((-not $alPrender) -and (Test-Path -LiteralPath $fUlt) -and (((Get-Date) - (Get-Item -LiteralPath $fUlt).LastWriteTime).TotalMinutes -lt 55)) { exit }
    Set-Content -LiteralPath $fUlt -Value (Get-Date).ToString('o')
    $actual = $activas[0].Dns
    $msAct = Medir $cand[$actual][0]
    if ($null -eq $msAct) { exit }
    $otros = @()
    foreach ($k in $cand.Keys) {
        if ($k -eq $actual) { continue }
        if (@(Fallan $cand[$k][0]).Count -gt 0) { continue }
        $ms = Medir $cand[$k][0]
        if ($null -ne $ms) { $otros += [pscustomobject]@{ Nombre = $k; Ms = $ms } }
    }
    $otros = @($otros | Sort-Object Ms)
    $tiempos = ((@([pscustomobject]@{ Nombre = $actual; Ms = $msAct }) + $otros | Sort-Object Ms | ForEach-Object { $_.Nombre + ' ' + $_.Ms + ' ms' }) -join ', ')
    if ($otros.Count -eq 0) { if ($alPrender) { Anotar ('al prender la PC: ' + $tiempos + '. Sigue ' + $actual); Marcar-Prender }; exit }
    $mejor = $otros[0]
    # Margen para no saltar de uno a otro por diferencias chicas: 15 ms y un 25% menos, como minimo.
    # Al prender la PC alcanza con 2 ms y un 10% menos: es una sola vez y todavia no estas jugando
    $margen = $(if ($alPrender) { [math]::Max(2, $msAct * 0.10) } else { [math]::Max(15, $msAct * 0.25) })
    if (($mejor.Ms + $margen) -ge $msAct) { if ($alPrender) { Anotar ('al prender la PC: ' + $tiempos + '. Sigue ' + $actual); Marcar-Prender }; exit }
    # Se vuelve a mirar justo antes de cambiar: la medicion tarda unos segundos
    if (Jugando) { exit }
    Anotar ($(if ($alPrender) { 'al prender la PC: ' + $tiempos + '. ' } else { '' }) + 'el DNS ' + $actual + ' tarda ' + $msAct + ' ms y ' + $mejor.Nombre + ' ' + $mejor.Ms + ' ms: se pasa a ' + $mejor.Nombre)
    Marcar-Prender
    foreach ($m in $activas) {
        if (Aplicar $m $mejor.Nombre (@($otros) + [pscustomobject]@{ Nombre = $actual; Ms = $msAct })) { Anotar ($m.Nombre + ': ahora usa ' + $mejor.Nombre) }
        else { Anotar ($m.Nombre + ': no se pudo pasar a ' + $mejor.Nombre) }
    }
    Clear-DnsClientCache
    exit
}

# Se prueba cada DNS de la lista y se miden los que responden
$res = @()
if ($null -eq $andan) { $andan = @(Los-Que-Andan '' @()) }
foreach ($k in $andan) {
    $ms = Medir $cand[$k][0]
    if ($null -ne $ms) { $res += [pscustomobject]@{ Nombre = $k; Ms = $ms } }
}
$res = @($res | Sort-Object Ms)

if ($res.Count -eq 0) {
    # Ninguno responde: se devuelve el DNS original para descartar que el problema sea esta lista
    if ($activas.Count -eq 0) { exit }
    $conex = $(if (Hay-Internet) { 'hay conexion por IP, parece que bloquean el DNS' } else { 'tampoco hay conexion por IP' })
    Anotar ('ningun DNS de la lista responde (' + $conex + '): se vuelve al DNS original')
    foreach ($m in $activas) {
        $o = Original $m.Guid
        if ($null -eq $o) { Anotar ($m.Nombre + ': no hay copia del DNS original, no se toca'); continue }
        if ($o.Count -eq 0) { try { Set-DnsClientServerAddress -InterfaceIndex $m.Idx -ResetServerAddresses -ErrorAction Stop } catch { }; $ok = $true }
        else { $ok = Poner-Dns $m $o }
        if ($ok) { Set-Content -LiteralPath $m.Flag -Value (Get-Date).ToString('o'); Anotar ($m.Nombre + ': vuelve a su DNS original') }
        else { Anotar ($m.Nombre + ': no se pudo volver al DNS original') }
    }
    Clear-DnsClientCache
    exit
}

$mejor = $res[0]
foreach ($m in $enOriginal) {
    if (Aplicar $m $mejor.Nombre $res) { Remove-Item -LiteralPath $m.Flag -Force; Anotar ($m.Nombre + $(if ($m.Nueva) { ': ahora usa ' } else { ': la lista volvio a responder, ahora usa ' }) + $mejor.Nombre + ' (' + $mejor.Ms + ' ms)') }
    else { Anotar ($m.Nombre + ': no se pudo pasar a ' + $mejor.Nombre) }
}
# Las que ya usan la lista se cambian solo si su DNS dejo de responder: si respondia, se llego aca por las de enOriginal
if (($activas.Count -gt 0) -and (-not $sano)) {
    $actual = $activas[0].Dns
    $otros = @($res | Where-Object { $_.Nombre -ne $actual })
    if ($otros.Count -eq 0) { Anotar ('el DNS ' + $actual + ' no responde bien pero no hay otro que ande'); exit }
    $elegido = $otros[0]
    Anotar ('el DNS ' + $actual + $(if ($fallas.Count -ge $criticos.Count) { ' dejo de responder' } else { ' no encuentra ' + ($fallas -join ', ') }) + ', se pasa a ' + $elegido.Nombre)
    # El que fallo no queda ni de respaldo
    foreach ($m in $activas) {
        if (Aplicar $m $elegido.Nombre $otros) { Anotar ($m.Nombre + ': ahora usa ' + $elegido.Nombre + ' (' + $elegido.Ms + ' ms)') }
        else { Anotar ($m.Nombre + ': no se pudo cambiar el DNS') }
    }
}
Clear-DnsClientCache
'@
$DnsAutoTarea = 'BrioDNS'
function Dns-Auto-On {
    $dir = Join-Path $env:ProgramData 'Brio'
    $ps1 = Join-Path $dir 'autodns.ps1'
    Proteger-Carpeta $dir
    $lista = (@($dnsCand.Keys | ForEach-Object { "    '" + $_ + "' = @(" + ((@($dnsCand[$_]) | ForEach-Object { "'" + $_ + "'" }) -join ', ') + ')' }) -join "`r`n")
    $txt = $DnsAutoScript.Replace('__CAND__', $lista).Replace('__VIEJOS__', ((@($dnsViejos) | ForEach-Object { "'" + $_ + "'" }) -join ', '))
    try { Set-Content -LiteralPath $ps1 -Value $txt -Encoding ASCII -ErrorAction Stop }
    catch { Log 'FALLO' ('no se pudo guardar el script del DNS automatico: ' + $_.Exception.Message); return 1 }
    # El script nuevo hereda los permisos de la carpeta: solo administradores y SYSTEM pueden cambiarlo
    Proteger-Carpeta $dir
    try {
        # RemoteSigned alcanza: es un archivo local, no hace falta saltarse la politica de scripts
        $acc = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $ps1 + '"')
        $t1 = New-ScheduledTaskTrigger -AtStartup
        # Cuando Windows avisa que cambio la red: se conecta o desconecta (NetworkProfile 10000/10001) o cambia su estado de internet (NlaSvc 4004).
        # v7: tambien cuando anota que los DNS no contestaron (DNS-Client 1014, en el registro Sistema)
        $cls = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace 'Root/Microsoft/Windows/TaskScheduler' -ErrorAction Stop
        $t2 = New-CimInstance -CimClass $cls -ClientOnly
        $t2.Enabled = $true
        $t2.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-NetworkProfile/Operational">' +
            '<Select Path="Microsoft-Windows-NetworkProfile/Operational">*[System[(EventID=10000 or EventID=10001)]]</Select>' +
            '<Select Path="Microsoft-Windows-NlaSvc/Operational">*[System[(EventID=4004)]]</Select>' +
            '<Select Path="System">*[System[Provider[@Name="Microsoft-Windows-DNS-Client"] and (EventID=1014)]]</Select></Query></QueryList>'
        # v5: ademas cada tanto, por si falla sin que Windows avise (v7: cada 15 minutos; la velocidad se compara una vez por hora).
        # Sin duracion = se repite siempre
        $t3 = New-ScheduledTaskTrigger -Once -At ((Get-Date).AddMinutes(15)) -RepetitionInterval (New-TimeSpan -Minutes 15)
        # v6: tambien al iniciar sesion. Con el inicio rapido de Windows, prender la PC no dispara "al iniciar el sistema"
        $t4 = New-ScheduledTaskTrigger -AtLogOn
        $pri = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
        Register-ScheduledTask -TaskName $DnsAutoTarea -Action $acc -Trigger @($t1, $t2, $t3, $t4) -Principal $pri -Settings $set -Force -ErrorAction Stop | Out-Null
    } catch { Log 'FALLO' ('no se pudo crear la tarea del DNS automatico: ' + $_.Exception.Message); return 1 }
    # Recien se eligio el DNS: se borran las marcas de una caida anterior
    Get-ChildItem -LiteralPath $dir -Filter 'dns_*.flag' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    if (Get-ScheduledTask -TaskName $DnsAutoTarea -ErrorAction SilentlyContinue) { Log 'OK' 'verificado: tarea BrioDNS creada (revisa el DNS al prender la PC, cuando Windows avisa que cambio la red o que un DNS no contesta, y cada 15 minutos)'; return 0 }
    Log 'FALLO' 'la tarea BrioDNS no quedo creada'; return 1
}
function Dns-Auto-Off {
    $dir = Join-Path $env:ProgramData 'Brio'
    $t = Get-ScheduledTask -TaskName $DnsAutoTarea -ErrorAction SilentlyContinue
    if ($t) { Stop-ScheduledTask -TaskName $DnsAutoTarea -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $DnsAutoTarea -Confirm:$false -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath (Join-Path $dir 'autodns.ps1'), (Join-Path $dir 'autodns.log'), (Join-Path $dir 'autodns_ultima.txt'), (Join-Path $dir 'dns_prender.txt') -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $dir -Filter 'dns_*.flag' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    if (Get-ScheduledTask -TaskName $DnsAutoTarea -ErrorAction SilentlyContinue) { Log 'FALLO' 'la tarea BrioDNS no se pudo borrar'; return 1 }
    if ($t) { Log 'OK' 'verificado: tarea BrioDNS borrada' }
    return 0
}

# ---------- Red automatica (opciones nag, nic y nim) ----------
# Estas opciones tocan cada conexion o placa por separado, y al aplicarlas solo cuentan las conectadas en ese momento: si despues
# conectabas el WiFi, otra placa o un adaptador USB, esa quedaba sin el ajuste. Una tarea de Windows (BrioRed, corre como SYSTEM,
# sin ventana ni programa residente) ejecuta este script SOLO cuando Windows avisa que se conecto a una red y al arrancar, y le
# pone a lo nuevo los ajustes que tenes aplicados (lista en red_auto.txt). No revisa cada tanto y no toca las placas que elegiste
# no tocar (red_excluir.txt). Si un driver nuevo vuelve una placa a como venia, tambien se lo vuelve a poner.
$RedAutoScript = @'
# BrioRed v1 (la app mira esta linea: si cambia como funciona el script, subir el numero aca y en el chequeo de Brio.ps1)
$ErrorActionPreference = 'SilentlyContinue'
# Windows tarda unos segundos en terminar de acomodar la red despues del aviso
Start-Sleep -Seconds 15
$dir = Join-Path $env:ProgramData 'Brio'
$log = Join-Path $dir 'autored.log'
function Anotar([string]$t) {
    try {
        if ((Test-Path -LiteralPath $log) -and ((Get-Item -LiteralPath $log).Length -gt 100KB)) { Remove-Item -LiteralPath $log -Force }
        Add-Content -LiteralPath $log -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $t)
    } catch { }
}
function Leer-Lista([string]$n) {
    $f = Join-Path $dir $n
    if (-not (Test-Path -LiteralPath $f)) { return @() }
    return @(Get-Content -LiteralPath $f | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
}
$quiero = @(Leer-Lista 'red_auto.txt')
if ($quiero.Count -eq 0) { exit }
$excl = @(Leer-Lista 'red_excluir.txt')
$placas = @(Get-NetAdapter -Physical | Where-Object { ($_.Status -eq 'Up') -and ($excl -notcontains [string]$_.InterfaceGuid) })

# Nagle: los mismos tres valores que pone la opcion, en cada conexion con IP que todavia no los tenga
if ($quiero -contains 'nag') {
    $vals = [ordered]@{ TcpAckFrequency = 1; TCPNoDelay = 1; TcpDelAckTicks = 0 }
    foreach ($k in @(Get-ChildItem -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces')) {
        $pp = Get-ItemProperty -Path $k.PSPath
        $ips = @(@($pp.DhcpIPAddress) + @($pp.IPAddress) | Where-Object { ([string]$_) -match '^\d+\.\d+\.\d+\.\d+$' -and ([string]$_) -ne '0.0.0.0' })
        if ($ips.Count -eq 0) { continue }
        $falta = @($vals.Keys | Where-Object { ($null -eq $pp.$_) -or ([int]$pp.$_ -ne $vals[$_]) })
        if ($falta.Count -eq 0) { continue }
        foreach ($n in $falta) { New-ItemProperty -Path $k.PSPath -Name $n -Value $vals[$n] -PropertyType DWord -Force | Out-Null }
        Anotar ('Nagle apagado en la conexion ' + (Split-Path -Leaf $k.Name) + ' (cuenta desde la proxima vez que se conecte)')
    }
}

# Ahorro de energia de la placa (EEE y parecidas): a 0 donde la placa tenga la opcion
if ($quiero -contains 'nic') {
    foreach ($a in $placas) {
        $todas = @($a | Get-NetAdapterAdvancedProperty -AllProperties)
        foreach ($kw in '*EEE', 'EEE', 'AdvancedEEE', 'GreenEthernet', 'EnableGreenEthernet', 'PowerSavingMode') {
            $pr = @($todas | Where-Object { ([string]$_.RegistryKeyword) -eq $kw }) | Select-Object -First 1
            if ((-not $pr) -or ([string](@($pr.RegistryValue)[0]) -eq '0')) { continue }
            $pr | Set-NetAdapterAdvancedProperty -RegistryValue '0' -NoRestart
            $v = @($a | Get-NetAdapterAdvancedProperty -AllProperties | Where-Object { ([string]$_.RegistryKeyword) -eq $kw }) | Select-Object -First 1
            if ($v -and ([string](@($v.RegistryValue)[0]) -eq '0')) { Anotar ($a.Name + ': ' + $kw + ' apagado (cuenta desde el proximo reinicio)') }
            else { Anotar ($a.Name + ': el driver no dejo cambiar ' + $kw) }
        }
    }
}

# Moderacion de interrupciones: a 0, anotando lo que tenia cada placa (moderacion_red.txt) para que restaurar la deje como estaba
if ($quiero -contains 'nim') {
    $guarda = Join-Path $dir 'moderacion_red.txt'
    $notas = @(Leer-Lista 'moderacion_red.txt')
    $antes = $notas.Count
    foreach ($a in $placas) {
        $pr = @($a | Get-NetAdapterAdvancedProperty -AllProperties | Where-Object { ([string]$_.RegistryKeyword) -eq '*InterruptModeration' }) | Select-Object -First 1
        if (-not $pr) { continue }
        $g = [string]$a.InterfaceGuid
        $act = [string](@($pr.RegistryValue)[0])
        if ($act -eq '0') { continue }
        if (-not @($notas | Where-Object { $_ -like ($g + '|*') })) { $notas += ($g + '|' + $act) }
        $pr | Set-NetAdapterAdvancedProperty -RegistryValue '0' -NoRestart
        $v = @($a | Get-NetAdapterAdvancedProperty -AllProperties | Where-Object { ([string]$_.RegistryKeyword) -eq '*InterruptModeration' }) | Select-Object -First 1
        if ($v -and ([string](@($v.RegistryValue)[0]) -eq '0')) { Anotar ($a.Name + ': moderacion de interrupciones apagada (cuenta desde el proximo reinicio)') }
        else { Anotar ($a.Name + ': el driver no dejo apagar la moderacion de interrupciones') }
    }
    if ($notas.Count -ne $antes) { Set-Content -LiteralPath $guarda -Value @($notas | Select-Object -Unique) -Encoding ASCII }
}
'@
$RedAutoTarea = 'BrioRed'
# Suma o saca una opcion de la lista que sigue BrioRed. Con la lista vacia se borran la tarea y su script.
# Devuelve 0 si cambio algo, 5 si ya estaba asi y 1 si fallo (como Act).
function Red-Auto([string]$pieza, [bool]$prender) {
    $dir = Join-Path $env:ProgramData 'Brio'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $lista = Join-Path $dir 'red_auto.txt'
    $ps1 = Join-Path $dir 'autored.ps1'
    $antes = @(); if (Test-Path -LiteralPath $lista) { $antes = @(Get-Content -LiteralPath $lista -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ }) }
    $nueva = @($antes | Where-Object { $_ -ne $pieza })
    if ($prender) { $nueva += $pieza }
    $tarea = Get-ScheduledTask -TaskName $RedAutoTarea -ErrorAction SilentlyContinue
    if ($nueva.Count -eq 0) {
        if ((-not $tarea) -and (-not (Test-Path -LiteralPath $lista)) -and (-not (Test-Path -LiteralPath $ps1))) { return 5 }
        if ($tarea) { Stop-ScheduledTask -TaskName $RedAutoTarea -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $RedAutoTarea -Confirm:$false -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath $lista, $ps1, (Join-Path $dir 'autored.log') -Force -ErrorAction SilentlyContinue
        if (Get-ScheduledTask -TaskName $RedAutoTarea -ErrorAction SilentlyContinue) { Log 'FALLO' 'la tarea BrioRed no se pudo borrar'; return 1 }
        Log 'OK' 'verificado: tarea BrioRed borrada (no queda ningun ajuste de red que seguir)'
        return 0
    }
    $igual = $tarea -and ((@($antes | Sort-Object) -join ',') -eq (@($nueva | Sort-Object -Unique) -join ',')) -and ([string](Get-Content -LiteralPath $ps1 -TotalCount 1 -ErrorAction SilentlyContinue) -eq ([string](($RedAutoScript -split "`r?`n")[0])))
    if ($igual) { Log 'OK' 'ya estaba: la tarea BrioRed ya sigue este ajuste'; return 5 }
    Proteger-Carpeta $dir
    try {
        Set-Content -LiteralPath $lista -Value @($nueva | Select-Object -Unique) -Encoding ASCII -ErrorAction Stop
        Set-Content -LiteralPath $ps1 -Value $RedAutoScript -Encoding ASCII -ErrorAction Stop
    } catch { Log 'FALLO' ('no se pudo guardar el script de BrioRed: ' + $_.Exception.Message); return 1 }
    # El script nuevo hereda los permisos de la carpeta: solo administradores y SYSTEM pueden cambiarlo
    Proteger-Carpeta $dir
    try {
        $acc = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $ps1 + '"')
        $t1 = New-ScheduledTaskTrigger -AtStartup
        # Solo cuando Windows avisa que se conecto a una red (NetworkProfile 10000)
        $cls = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace 'Root/Microsoft/Windows/TaskScheduler' -ErrorAction Stop
        $t2 = New-CimInstance -CimClass $cls -ClientOnly
        $t2.Enabled = $true
        $t2.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-NetworkProfile/Operational">' +
            '<Select Path="Microsoft-Windows-NetworkProfile/Operational">*[System[(EventID=10000)]]</Select></Query></QueryList>'
        $pri = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
        Register-ScheduledTask -TaskName $RedAutoTarea -Action $acc -Trigger @($t1, $t2) -Principal $pri -Settings $set -Force -ErrorAction Stop | Out-Null
    } catch { Log 'FALLO' ('no se pudo crear la tarea BrioRed: ' + $_.Exception.Message); return 1 }
    if (Get-ScheduledTask -TaskName $RedAutoTarea -ErrorAction SilentlyContinue) {
        Log 'OK' ('verificado: tarea BrioRed lista (cuando conectes otra red o placa le pone: ' + (($nueva | Select-Object -Unique) -join ', ') + ')')
        return 0
    }
    Log 'FALLO' 'la tarea BrioRed no quedo creada'; return 1
}

# ---------- Afinidad de CPU (opcion afi) ----------
# Juegos: ya no hay lista fija. Se detectan los que tenes instalados (ver XUCA-JUEGOS) y se suman los que agregues vos.
$afiJuegosCat = ''
# Programas de fondo: catalogo predeterminado (proceso=Nombre; varios procesos del mismo programa van con |). La app tambien lo lee de aca.
$afiFondoCat = 'discord=Discord; spotify=Spotify; onedrive=OneDrive; whatsapp=WhatsApp; telegram=Telegram; wallpaper32|wallpaper64=Wallpaper Engine'
# Juegos que usan pocos hilos y dependen de la latencia: en los Ryzen con bloques chicos van a un solo bloque.
$afiLivianos = @('javaw', 'minecraft.windows', 'valorant-win64-shipping', 'league of legends', 'rocketleague', 'robloxplayerbeta')
# Nunca se tocan: sistema, audio, antivirus y antitrampas, OBS, editores y compiladores.
$afiProhibidos = @('system', 'idle', 'registry', 'smss', 'csrss', 'wininit', 'winlogon', 'services', 'lsass', 'lsaiso', 'svchost', 'dwm', 'fontdrvhost', 'memory compression', 'audiodg', 'explorer', 'sihost', 'ctfmon', 'taskmgr', 'searchhost', 'startmenuexperiencehost', 'shellexperiencehost', 'textinputhost', 'runtimebroker', 'securityhealthservice', 'msmpeng', 'nissrv', 'vgc', 'vgtray', 'vgk', 'easyanticheat', 'easyanticheat_eos', 'beservice', 'faceit', 'faceitservice', 'devenv', 'msbuild', 'vbcscompiler', 'servicehub.host.dotnet.x64', 'code', 'rider64', 'shadercompileworker', 'resolve', 'blender', 'fmod studio', 'java', 'brioafinidad', 'briotimer', 'brioram')

function Afi-Prohibido([string]$n) { return (($afiProhibidos -contains $n) -or ($n -like 'obs*') -or ($n -like 'unrealeditor*') -or ($n -like 'godot*') -or ($n -like 'unrealinsights*')) }
function Afi-Nombres([string]$txt) {
    $l = New-Object System.Collections.Generic.List[string]
    foreach ($e in ($txt -split ',')) {
        $n = ($e.Trim().Trim('"').Trim() -replace '(?i)\.exe$', '').ToLower()
        if (-not $n) { continue }
        if (($n -notmatch '^[^\\/:*?"<>|=;,\[\]]{1,100}$') -or ($n -match '^[. ]+$')) { Log 'OMITIDO' ('nombre de proceso no valido: "' + $n + '"'); Say ('  "' + $n + '" no es un nombre de proceso valido, se salteo.') 'Yellow'; continue }
        if (Afi-Prohibido $n) { Log 'OMITIDO' ('"' + $n + '" no se toca para no romperlo'); Say ('  "' + $n + '" no se toca (sistema, OBS, editores, servidores Java o antitrampas), se salteo.') 'Yellow'; continue }
        $l.Add($n)
    }
    return @($l | Sort-Object -Unique)
}

# >>> XUCA-PROGRAMAS (la app copia todo lo que esta entre estas dos marcas para saber si el programa instalado es el de esta version)
# Codigo de los programitas de ProgramData\Brio (temporizador, limpiador de RAM, afinidad, destrabador de teclado, modo foco y puntero).
# Al instalarlos se guarda al lado un .ver con la huella del codigo. Si una version nueva del script cambia el codigo,
# la huella no coincide: la app lo muestra como no aplicado y al aplicarlo se vuelve a instalar el nuevo.
$CodTimer = 'using System.Runtime.InteropServices; using System.Threading; public class P { [DllImport("ntdll.dll")] public static extern int NtSetTimerResolution(uint d, bool s, out uint c); public static void Main() { uint c; NtSetTimerResolution(5000, true, out c); global::BrioFondo.Programa.Hizo("timer", "puso", ""); Thread.Sleep(Timeout.Infinite); } }'
$CodRam = 'using System; using System.Runtime.InteropServices; using System.Threading; public class P { [DllImport("ntdll.dll")] public static extern int NtSetSystemInformation(int i, ref int n, int l); [DllImport("advapi32.dll", SetLastError=true)] static extern bool OpenProcessToken(IntPtr p, uint d, out IntPtr t); [DllImport("advapi32.dll")] static extern bool LookupPrivilegeValue(string s, string n, out long l); [DllImport("advapi32.dll")] static extern bool AdjustTokenPrivileges(IntPtr t, bool d, ref TP n, uint b, IntPtr p, IntPtr r); [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess(); [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref MS b); [StructLayout(LayoutKind.Sequential)] struct MS { public uint d; public uint l; public ulong tp; public ulong ap; public ulong tpf; public ulong apf; public ulong tv; public ulong av; public ulong aev; } [StructLayout(LayoutKind.Sequential, Pack=1)] struct TP { public uint c; public long l; public uint a; } public static void Main() { IntPtr t; if (OpenProcessToken(GetCurrentProcess(), 40, out t)) { TP tp = new TP(); tp.c = 1; tp.a = 2; LookupPrivilegeValue(null, "SeProfileSingleProcessPrivilege", out tp.l); AdjustTokenPrivileges(t, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero); } while(true) { MS m = new MS(); m.d = (uint)Marshal.SizeOf(typeof(MS)); if (GlobalMemoryStatusEx(ref m)) { if ((m.ap / 1048576) < 1024) { int c = 4; NtSetSystemInformation(80, ref c, 4); global::BrioFondo.Programa.Hizo("ram", "vacio", ""); } } Thread.Sleep(10000); } } }'
$CodAfi = 'using System; using System.Collections.Generic; using System.Diagnostics; using System.IO; using System.Threading; public class P { static long juego, liviano, fondo, todo; static HashSet<string> juegos = new HashSet<string>(StringComparer.OrdinalIgnoreCase); static HashSet<string> livianos = new HashSet<string>(StringComparer.OrdinalIgnoreCase); static HashSet<string> apps = new HashSet<string>(StringComparer.OrdinalIgnoreCase); static void Lista(HashSet<string> h, string v) { foreach (string n in v.Split((char)44)) { string x = n.Trim(); if (x.Length > 0) h.Add(x); } } static void Leer(string ruta) { foreach (string l in File.ReadAllLines(ruta)) { int i = l.IndexOf((char)61); if (i < 1) continue; string k = l.Substring(0, i).Trim(); string v = l.Substring(i + 1).Trim(); if (k == "juego") juego = long.Parse(v); else if (k == "liviano") liviano = long.Parse(v); else if (k == "fondo") fondo = long.Parse(v); else if (k == "todo") todo = long.Parse(v); else if (k == "juegos") Lista(juegos, v); else if (k == "livianos") Lista(livianos, v); else if (k == "apps") Lista(apps, v); } } static HashSet<int> tocados = new HashSet<int>(); static void Revisar(string juego, bool bloqueado) { try { string at = global::BrioFondo.Programa.Antitrampas(); if (at == null) return; string clave = (bloqueado ? "bloqueado:" : "tocado:") + juego.ToLowerInvariant(); string f = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "avisos_antitrampas.txt"); if (File.Exists(f) && new List<string>(File.ReadAllLines(f)).Contains(clave)) return; File.AppendAllText(f, clave + "\r\n"); bool en = global::BrioFondo.Programa.Ingles(); if (bloqueado) { if (en) global::BrioFondo.Programa.Avisar("Br\u00edo and the anti-cheat", at + " does not let Br\u00edo change the cores " + juego + " uses. The game keeps working normally and Br\u00edo stops trying with it."); else global::BrioFondo.Programa.Avisar("Br\u00edo y el antitrampas", at + " no deja que Br\u00edo cambie los n\u00facleos de " + juego + ". El juego sigue normal y Br\u00edo deja de intentarlo con este juego."); } else { if (en) global::BrioFondo.Programa.Avisar("Br\u00edo and the anti-cheat", "Br\u00edo CPU affinity is changing the cores " + juego + " uses while " + at + " is running. Usually nothing happens, but if the game or the anti-cheat acts up, restore CPU affinity in Br\u00edo."); else global::BrioFondo.Programa.Avisar("Br\u00edo y el antitrampas", "La afinidad de Br\u00edo est\u00e1 cambiando los n\u00facleos de " + juego + " con " + at + " activo. Normalmente no pasa nada, pero si el juego o el antitrampas dan problemas, restablec\u00e9 la afinidad de CPU en Br\u00edo."); } } catch { } } static bool Poner(Process p, long m) { try { if ((long)p.ProcessorAffinity != m) p.ProcessorAffinity = new IntPtr(m); p.Refresh(); return (long)p.ProcessorAffinity == m; } catch { return false; } } public static void Main() { string ruta = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "afinidad.txt"); try { Leer(ruta); } catch { return; } if (liviano == 0) liviano = juego; if (juego == 0 || todo == 0 || (juegos.Count + livianos.Count) == 0) return; try { Thread.CurrentThread.Priority = ThreadPriority.BelowNormal; } catch { } HashSet<int> rendidos = new HashSet<int>(); Dictionary<int, int> fallos = new Dictionary<int, int>(); HashSet<int> hechosF = new HashSet<int>(); while (true) { Process[] ps = Process.GetProcesses(); HashSet<int> vivos = new HashSet<int>(); bool hayJuego = false; foreach (Process p in ps) { string nom; try { nom = p.ProcessName; } catch { continue; } vivos.Add(p.Id); long m = 0; if (livianos.Contains(nom)) m = liviano; else if (juegos.Contains(nom)) m = juego; if (m == 0) continue; hayJuego = true; if (rendidos.Contains(p.Id)) continue; if (Poner(p, m)) { global::BrioFondo.Programa.Hizo("afinidad", "toco", nom); fallos.Remove(p.Id); if (tocados.Add(p.Id)) Revisar(nom, false); } else { global::BrioFondo.Programa.Hizo("afinidad", "intento", nom); int c = 0; fallos.TryGetValue(p.Id, out c); c++; fallos[p.Id] = c; if (c >= 3) { rendidos.Add(p.Id); Revisar(nom, true); } } } if (hayJuego && fondo != 0) { foreach (Process p in ps) { string nom; try { nom = p.ProcessName; } catch { continue; } if (apps.Contains(nom) && Poner(p, fondo)) hechosF.Add(p.Id); } } else if (!hayJuego && hechosF.Count > 0) { foreach (Process p in ps) { if (hechosF.Contains(p.Id)) Poner(p, todo); } hechosF.Clear(); } rendidos.IntersectWith(vivos); hechosF.IntersectWith(vivos); tocados.IntersectWith(vivos); List<int> viejos = new List<int>(); foreach (int k in fallos.Keys) if (!vivos.Contains(k)) viejos.Add(k); foreach (int k in viejos) fallos.Remove(k); foreach (Process p in ps) p.Dispose(); Thread.Sleep(2000); } } }'
function Ver-Codigo([string]$c) {
    $h = [Security.Cryptography.SHA256]::Create()
    try { return (-join @($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($c))[0..7] | ForEach-Object { $_.ToString('x2') })) } finally { $h.Dispose() }
}
function Ver-Igual([string]$exe, [string]$c) {
    $f = $exe + '.ver'
    if (-not (Test-Path -LiteralPath $f)) { return $false }
    return (([string](Get-Content -LiteralPath $f -TotalCount 1)).Trim() -eq (Ver-Codigo $c))
}
function Ver-Guardar([string]$exe, [string]$c) { try { Set-Content -LiteralPath ($exe + '.ver') -Value (Ver-Codigo $c) -Encoding ASCII } catch { } }
$CodBrioTeclado = @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
public class P {
    [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Explicit)] struct UNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public UNION u; }
    [StructLayout(LayoutKind.Sequential)] struct LII { public uint cb, t; }
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
    [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] i, int size);
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LII i);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
    static readonly ushort[] Teclas = { 0xA4, 0xA5, 0xA2, 0xA3, 0xA0, 0xA1, 0x5B, 0x5C };
    static void Soltar(ushort k) {
        INPUT[] e = new INPUT[1];
        uint f = 0x0002;
        if (k == 0xA5 || k == 0xA3 || k == 0x5B || k == 0x5C) f |= 0x0001;
        e[0].type = 1; e[0].u.ki.wVk = k; e[0].u.ki.dwFlags = f;
        SendInput(1, e, Marshal.SizeOf(typeof(INPUT)));
        global::BrioFondo.Programa.Hizo("teclado", "solto", "");
    }
    static void Ctfmon() {
        Process[] ps = Process.GetProcessesByName("ctfmon");
        bool reiniciar = ps.Length == 0;
        foreach (Process p in ps) { try { if (!p.Responding) { p.Kill(); p.WaitForExit(2000); reiniciar = true; global::BrioFondo.Programa.Hizo("teclado", "ctfmon", ""); } } catch { } }
        if (!reiniciar) return;
        try { Process.Start(new ProcessStartInfo("schtasks.exe", "/run /tn \"\\Microsoft\\Windows\\TextServicesFramework\\MsCtfMonitor\"") { CreateNoWindow = true, UseShellExecute = false }).WaitForExit(3000); } catch { }
    }
    // Suelta solo si no hubo NINGUNA entrada (teclado ni mouse) en 30 segundos: una tecla apretada de verdad repite y cuenta como entrada
    static void Vigilar() {
        while (true) {
            Thread.Sleep(2000);
            try {
                LII i = new LII(); i.cb = 8;
                if (!GetLastInputInfo(ref i)) continue;
                if (((uint)Environment.TickCount - i.t) < 30000) continue;
                foreach (ushort k in Teclas) { if ((GetAsyncKeyState(k) & 0x8000) != 0) Soltar(k); }
            } catch { }
        }
    }
    public static void Main() {
        Thread t = new Thread(Vigilar); t.IsBackground = true; t.Start();
        // Ctrl + Alt + K (MOD_ALT 1, MOD_CONTROL 2, MOD_NOREPEAT 0x4000): sin ventana, el mensaje llega a la cola de este hilo
        RegisterHotKey(IntPtr.Zero, 1, 0x4003, 0x4B);
        MSG m;
        while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) {
            if (m.m == 0x0312) { foreach (ushort k in Teclas) Soltar(k); Ctfmon(); }
        }
    }
}
'@
$CodBrioFoco = @'
using System;
using System.Runtime.InteropServices;
public class P {
    delegate IntPtr Gancho(int n, IntPtr w, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
    [DllImport("user32.dll")] static extern IntPtr SetWindowsHookEx(int id, Gancho f, IntPtr m, uint t);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int n, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandle(string n);
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
    [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int s);
    static Gancho cb = Cb;
    static IntPtr hook;
    static volatile bool manual;
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte sc, uint fl, UIntPtr ex);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    static bool[] sostenida = new bool[2];
    static bool[] tragada = new bool[2];
    static bool[] inyectada = new bool[2];
    static bool[] bloqueada = new bool[256];
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int acceso, bool hereda, int pid);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr h, int fl, System.Text.StringBuilder s, ref int n);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    // Juegos elegidos en la app (renglon "foco=" de listas_app.txt), como ",a,b,". null = no hay lista: cualquier juego a pantalla completa
    static string archivo = Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData) + "\\Brio\\listas_app.txt";
    static DateTime leido;
    static string lista;
    // Se vuelve a leer solo si el archivo cambio: asi lo que guardas en la app vale al instante
    static void LeerLista() {
        try {
            DateTime t = System.IO.File.GetLastWriteTimeUtc(archivo);
            if (t == leido) return;
            string n = null;
            if (System.IO.File.Exists(archivo))
                foreach (string l in System.IO.File.ReadAllLines(archivo))
                    if (l.StartsWith("foco=") && l.Length > 5) n = "," + l.Substring(5) + ",";
            lista = n; leido = t;
        } catch { }
    }
    // Nombre (sin .exe) del programa de la ventana que estas usando
    static string Delante() {
        int pid; IntPtr w = GetForegroundWindow();
        if (w == IntPtr.Zero) return null;
        GetWindowThreadProcessId(w, out pid);
        if (pid <= 0) return null;
        IntPtr h = OpenProcess(0x1000, false, pid);
        if (h != IntPtr.Zero) {
            try {
                System.Text.StringBuilder s = new System.Text.StringBuilder(1024); int n = s.Capacity;
                if (QueryFullProcessImageName(h, 0, s, ref n)) return System.IO.Path.GetFileNameWithoutExtension(s.ToString());
            } finally { CloseHandle(h); }
        }
        try { return System.Diagnostics.Process.GetProcessById(pid).ProcessName; } catch { return null; }
    }
    // Con lista: el programa que estas usando es uno de tus juegos (a pantalla completa o en ventana).
    // Sin lista: pantalla completa (2 = ocupado, 3 = Direct3D a pantalla completa), que lo calcula Windows
    static bool Juego() {
        LeerLista();
        if (lista != null) {
            string p = Delante();
            return p != null && lista.IndexOf("," + p + ",", StringComparison.OrdinalIgnoreCase) >= 0;
        }
        int s; return SHQueryUserNotificationState(out s) == 0 && (s == 2 || s == 3);
    }
    static bool Modificadora(int vk) { return (vk >= 0x10 && vk <= 0x12) || (vk >= 0xA0 && vk <= 0xA5); }
    // Los unicos atajos con Windows que andan: Win + Tab (vista de tareas), Win + D (mostrar el escritorio, minimiza todo),
    // Win + Shift + Izquierda / Derecha (pasar la ventana al otro monitor), Win + Shift + S (captura de pantalla de Windows)
    // y Win + Shift + Esc (Windows no lo usa: queda para programas de captura como Flameshot)
    static bool Permitido(int vk) {
        if (vk == 0x09 || vk == 0x44) return true;
        return (vk == 0x25 || vk == 0x27 || vk == 0x53 || vk == 0x1B) && (GetAsyncKeyState(0x10) & 0x8000) != 0;
    }
    static IntPtr Cb(int n, IntPtr w, IntPtr l) {
        if (n >= 0) {
            int vk = Marshal.ReadInt32(l);
            int sc = Marshal.ReadInt32(l, 4);
            int fl = Marshal.ReadInt32(l, 8);
            bool abajo = (fl & 0x80) == 0;
            // Solo teclas reales (no las inyectadas, 0x10: son las que manda este mismo programa)
            if ((fl & 0x10) == 0) {
                if (vk == 0x5B || vk == 0x5C) {
                    // La tecla Windows sola se traga; se decide al apretarla y se repite al soltarla: nunca queda una tecla a medias
                    int i = vk - 0x5B;
                    if (abajo) { if (!sostenida[i]) { sostenida[i] = true; tragada[i] = manual || Juego(); inyectada[i] = false; } }
                    else sostenida[i] = false;
                    bool tragar = tragada[i] && !inyectada[i];
                    if (!abajo) { tragada[i] = false; inyectada[i] = false; }
                    if (tragar) { global::BrioFondo.Programa.Hizo("foco", "bloqueo", ""); return (IntPtr)1; }
                } else if (!abajo && vk < 256 && bloqueada[vk]) {
                    bloqueada[vk] = false; return (IntPtr)1;
                } else if (abajo && vk < 256 && !Modificadora(vk)) {
                    // Otra tecla con la Windows apretada: solo pasan los atajos permitidos (se manda la Windows y despues la tecla)
                    for (int i = 0; i < 2; i++) {
                        if (!sostenida[i] || !tragada[i]) continue;
                        if (!Permitido(vk)) { bloqueada[vk] = true; global::BrioFondo.Programa.Hizo("foco", "bloqueo", ""); return (IntPtr)1; }
                        if (!inyectada[i]) {
                            inyectada[i] = true;
                            global::BrioFondo.Programa.Hizo("foco", "atajo", "");
                            keybd_event((byte)(0x5B + i), 0, 0, UIntPtr.Zero);
                            keybd_event((byte)vk, (byte)sc, (uint)((fl & 1) != 0 ? 1 : 0), UIntPtr.Zero);
                            return (IntPtr)1;
                        }
                        break;
                    }
                }
            }
        }
        return CallNextHookEx(hook, n, w, l);
    }
    public static void Main() {
        hook = SetWindowsHookEx(13, cb, GetModuleHandle(null), 0);
        if (hook == IntPtr.Zero) return;
        // Ctrl + Alt + F: trabar la tecla Windows siempre (sin juego) o volver a lo automatico. Un pitido corto agudo = trabada
        RegisterHotKey(IntPtr.Zero, 1, 0x4003, 0x46);
        MSG m;
        while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) {
            if (m.m == 0x0312) { manual = !manual; try { Console.Beep(manual ? 1000 : 600, 120); } catch { } }
        }
        UnhookWindowsHookEx(hook);
    }
}
'@
# Velocidad del puntero fija: ajusta la velocidad de Windows cada vez que cambias de resolucion
$CodBrioPuntero = @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
public class P {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
        public int dmFields, dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
        public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels;
        public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency, dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
    }
    [DllImport("user32.dll", CharSet = CharSet.Ansi)] static extern bool EnumDisplaySettings(string dev, int modo, ref DEVMODE dm);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint accion, uint param, IntPtr valor, uint flags);
    // MouseSensitivity 1..20 en Windows equivale a estos factores (con la aceleracion apagada)
    static readonly double[] Tabla = { 1 / 32.0, 1 / 16.0, 1 / 8.0, 1 / 4.0, 3 / 8.0, 1 / 2.0, 5 / 8.0, 3 / 4.0, 7 / 8.0, 1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 2.75, 3, 3.25, 3.5 };
    // Paso 1..20 que mantiene la sensacion de la velocidad base a la resolucion nativa: factor base x (ancho actual / ancho nativo), al paso mas cercano
    public static int Paso(int actual, int nativa, int bas) {
        if (bas < 1) bas = 1; if (bas > 20) bas = 20;
        if (actual <= 0 || nativa <= 0) return bas;
        double f = Tabla[bas - 1] * actual / nativa;
        int mejor = 0; double dif = double.MaxValue;
        for (int i = 0; i < Tabla.Length; i++) { double d = Math.Abs(Tabla[i] - f); if (d < dif - 1e-9) { dif = d; mejor = i; } }
        return mejor + 1;
    }
    static DEVMODE Nuevo() { DEVMODE d = new DEVMODE(); d.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); return d; }
    // EnumDisplaySettings da pixeles reales aunque el programa no sea DPI-aware
    static int Actual() { DEVMODE d = Nuevo(); return EnumDisplaySettings(null, -1, ref d) ? d.dmPelsWidth : 0; }
    // Nativa = la resolucion mas grande que ofrece el monitor principal
    static int Nativa() {
        int ancho = 0; long area = 0;
        for (int i = 0; i < 400; i++) {
            DEVMODE d = Nuevo();
            if (!EnumDisplaySettings(null, i, ref d)) break;
            long a = (long)d.dmPelsWidth * d.dmPelsHeight;
            if (a > area) { area = a; ancho = d.dmPelsWidth; }
        }
        return ancho;
    }
    static string Cfg = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "Brio", "puntero.cfg");
    static int Leer(string clave, int def) {
        try {
            foreach (string l in File.ReadAllLines(Cfg)) {
                int i = l.IndexOf('=');
                int v;
                if (i > 0 && l.Substring(0, i).Trim() == clave && int.TryParse(l.Substring(i + 1).Trim(), out v)) return v;
            }
        } catch { }
        return def;
    }
    public static void Main() {
        bool unica;
        using (Mutex m = new Mutex(true, "Local\\BrioPuntero", out unica)) {
            if (!unica) return;
            string ultimo = "";
            while (true) {
                try {
                    int nat = Leer("ancho", 0);
                    if (nat == 0 && File.Exists(Cfg)) { nat = Nativa(); if (nat > 0) File.AppendAllText(Cfg, "ancho=" + nat + "\r\n"); }
                    int p = Paso(Actual(), nat, Leer("base", 10));
                    // Solo se toca al arrancar y cuando cambia la resolucion o la base: no se pelea con quien mueva el control de Windows
                    string clave = p + "|" + nat;
                    if (nat > 0 && clave != ultimo) { if (SystemParametersInfo(0x0071, 0, (IntPtr)p, 0)) { ultimo = clave; global::BrioFondo.Programa.Hizo("puntero", "ajusto", ""); } }
                } catch { }
                Thread.Sleep(2000);
            }
        }
    }
}
'@
# ------------------------------------------------------------
# BrioFondo: todos los programitas juntos en UN solo programa en segundo plano (antes eran BrioTimer, BrioRAM, BrioAfinidad,
# BrioTeclado, BrioFoco y BrioPuntero, cada uno con su proceso). Corre en TU sesion con permisos altos y sin carteles: el
# destrabador, el modo foco y el puntero tienen que ver tu teclado y tu escritorio (un servicio de SYSTEM no los ve), y la
# afinidad tiene que poder tocar los juegos abiertos como administrador. Arranca al iniciar sesion.
# Cada parte queda en su propio espacio de nombres (con sus using adentro) y su Main pasa a llamarse Correr. El Main de
# BrioFondo lee fondo.txt (al lado del programa) y arranca cada parte de la lista en su propio hilo. Si una falla, se anota
# en fondo.log y se vuelve a arrancar (hasta 5 veces): las demas siguen andando.
$FondoModulos = [ordered]@{ timer = $CodTimer; ram = $CodRam; afinidad = $CodAfi; teclado = $CodBrioTeclado; foco = $CodBrioFoco; puntero = $CodBrioPuntero }
$CodFondo = '[assembly: System.Reflection.AssemblyTitle("Br\u00edo en segundo plano")]' + "`r`n" + '[assembly: System.Reflection.AssemblyProduct("Br\u00edo")]' + "`r`n"
foreach ($k in $FondoModulos.Keys) { $CodFondo += 'namespace M_' + $k + " {`r`n" + $FondoModulos[$k].Replace('public static void Main()', 'public static void Correr()') + "`r`n}`r`n" }
$CodFondoMain = @'
namespace BrioFondo {
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
// Tarea v2: arranca al iniciar sesion y, si se cierra, Windows lo vuelve a abrir al minuto (si cambia la tarea, cambiar esta linea)
public class Programa {
    static string Dir = AppDomain.CurrentDomain.BaseDirectory;
    static string Estado = Path.Combine(Dir, "fondo_estado.txt");
    internal static void Anotar(string t) {
        try {
            string f = Path.Combine(Dir, "fondo.log");
            if (File.Exists(f) && new FileInfo(f).Length > 65536) File.Delete(f);
            File.AppendAllText(f, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + t + "\r\n");
        } catch { }
    }
    static void Lanzar(string nombre, ThreadStart f) {
        Thread t = new Thread(delegate () {
            for (int i = 0; i < 5; i++) {
                try { f(); return; }
                catch (Exception e) { Anotar(nombre + ": " + e.GetType().Name + ": " + e.Message); Thread.Sleep(10000); }
            }
            Anotar(nombre + ": fallo 5 veces, queda apagado hasta que se vuelva a abrir BrioFondo");
        });
        t.IsBackground = true; t.Start();
    }
    static Dictionary<string, string> Leer(string f) {
        Dictionary<string, string> d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        try { foreach (string l in File.ReadAllLines(f)) { int i = l.IndexOf('='); if (i > 0) d[l.Substring(0, i).Trim()] = l.Substring(i + 1).Trim(); } } catch { }
        return d;
    }
    // Antitrampas: su servicio corre solo mientras jugas (el driver de Vanguard, vgk, queda cargado siempre y no cuenta)
    static readonly string[,] AT = { { "vgc", "Vanguard" }, { "EasyAntiCheat", "Easy Anti-Cheat" }, { "EasyAntiCheat_EOS", "Easy Anti-Cheat" }, { "BEService", "BattlEye" }, { "BEService_x64", "BattlEye" } };
    internal static string Antitrampas() {
        Process[] ps = Process.GetProcesses();
        try {
            foreach (Process p in ps) {
                string n; try { n = p.ProcessName; } catch { continue; }
                for (int i = 0; i < AT.GetLength(0); i++) { if (string.Equals(n, AT[i, 0], StringComparison.OrdinalIgnoreCase)) return AT[i, 1]; }
            }
        } finally { foreach (Process p in ps) p.Dispose(); }
        try { using (System.ServiceProcess.ServiceController s = new System.ServiceProcess.ServiceController("FACEITService")) { if (s.Status == System.ServiceProcess.ServiceControllerStatus.Running) return "FACEIT"; } } catch { }
        return null;
    }
    // Sesion de Windows (cambia al cerrar sesion) y hora en que prendio la PC: para saber si la vez anterior se cerro en esta misma sesion
    [DllImport("advapi32.dll")] static extern bool GetTokenInformation(IntPtr t, int c, IntPtr b, int l, out int r);
    [DllImport("kernel32.dll")] static extern ulong GetTickCount64();
    static string Sesion() {
        string s = ""; IntPtr b = Marshal.AllocHGlobal(64);
        try { int r; if (GetTokenInformation(System.Security.Principal.WindowsIdentity.GetCurrent().Token, 10, b, 64, out r)) s = Marshal.ReadInt64(b, 8).ToString("X"); }
        catch { } finally { Marshal.FreeHGlobal(b); }
        return s;
    }
    static long Arranque() { return (DateTime.UtcNow.Ticks / 10000000L) - (long)(GetTickCount64() / 1000UL); }
    // Lo que hizo cada parte: si BrioFondo se cierra con un antitrampas activo, sirve para decir cual es la parte mas probable
    static string Actividad = Path.Combine(Dir, "fondo_actividad.txt");
    static readonly object Cerrojo = new object();
    static Dictionary<string, string[]> Act = new Dictionary<string, string[]>();
    static bool Sucio, Urgente;
    // La llaman las partes: rapida y sin tocar el disco (el modo foco la llama desde el gancho del teclado)
    internal static void Hizo(string parte, string que, string sobre) {
        long ahora = DateTime.UtcNow.Ticks / 10000000L;
        lock (Cerrojo) {
            string[] v;
            if (!Act.TryGetValue(parte, out v) || v[1] != que || v[2] != sobre) Urgente = true;
            Act[parte] = new string[] { ahora.ToString(), que, sobre ?? "" };
            Sucio = true;
        }
    }
    // Guarda al segundo lo nuevo; lo que se repite (la afinidad mira el juego cada 2 segundos) solo cada 15 segundos
    static void Escritor() {
        long ultima = 0;
        while (true) {
            Thread.Sleep(1000);
            try {
                string t = null; long ahora = DateTime.UtcNow.Ticks / 10000000L;
                lock (Cerrojo) {
                    if (Urgente || (Sucio && (ahora - ultima >= 15))) {
                        System.Text.StringBuilder sb = new System.Text.StringBuilder();
                        foreach (KeyValuePair<string, string[]> kv in Act) sb.Append(kv.Key + "|" + kv.Value[0] + "|" + kv.Value[1] + "|" + kv.Value[2] + "\r\n");
                        t = sb.ToString(); Sucio = false; Urgente = false; ultima = ahora;
                    }
                }
                if (t != null) File.WriteAllText(Actividad, t);
            } catch { }
        }
    }
    // Primero las partes que tocan el juego o el teclado; solo cuenta lo que hicieron en el minuto y medio antes de volver a abrirse
    static readonly string[] Orden = { "afinidad", "teclado", "foco", "puntero", "ram", "timer" };
    static string Nombre(string p, bool en) {
        switch (p) {
            case "afinidad": return en ? "CPU affinity" : "la afinidad de CPU";
            case "teclado": return en ? "the keyboard unsticker" : "el destrabador de teclado";
            case "foco": return en ? "focus mode" : "el modo foco";
            case "puntero": return en ? "fixed pointer speed" : "la velocidad fija del puntero";
            case "ram": return en ? "the RAM cleaner" : "el limpiador de RAM";
            default: return en ? "the timer" : "el temporizador";
        }
    }
    static string Accion(string q, string s, bool en) {
        switch (q) {
            case "toco": return (en ? "changed the cores of " : "cambi\u00f3 los n\u00facleos de ") + s;
            case "intento": return (en ? "tried to change the cores of " : "intent\u00f3 cambiar los n\u00facleos de ") + s;
            case "solto": return en ? "released stuck keys" : "solt\u00f3 teclas trabadas";
            case "ctfmon": return en ? "restarted text input" : "reinici\u00f3 la entrada de texto";
            case "bloqueo": return en ? "blocked the Windows key" : "bloque\u00f3 la tecla Windows";
            case "atajo": return en ? "sent a Windows key shortcut" : "mand\u00f3 un atajo con la tecla Windows";
            case "ajusto": return en ? "adjusted mouse speed" : "ajust\u00f3 la velocidad del mouse";
            case "vacio": return en ? "emptied standby memory" : "vaci\u00f3 la memoria en espera";
            default: return en ? "set the Windows timer to 0.5 ms" : "puso el reloj de Windows en 0,5 ms";
        }
    }
    static string Culpable(List<string[]> act, long ahora, bool en) {
        foreach (string parte in Orden) {
            foreach (string[] a in act) {
                long t;
                if ((a.Length < 4) || (a[0] != parte) || !long.TryParse(a[1], out t) || (ahora - t > 90)) continue;
                return Nombre(parte, en) + (en ? ", which just before " : ", que justo antes ") + Accion(a[2], a[3], en);
            }
        }
        return null;
    }
    internal static bool Ingles() { string i; return Leer(Path.Combine(Dir, "app_config.txt")).TryGetValue("idioma", out i) && i.StartsWith("en", StringComparison.OrdinalIgnoreCase); }
    // Notificacion de Windows (no se pone adelante del juego)
    internal static void Avisar(string titulo, string texto) {
        if (texto.Length > 250) texto = texto.Substring(0, 247) + "...";
        Anotar("aviso: " + titulo + ": " + texto);
        Thread t = new Thread(delegate () {
            try {
                using (System.Windows.Forms.NotifyIcon n = new System.Windows.Forms.NotifyIcon()) {
                    n.Icon = System.Drawing.SystemIcons.Information; n.Text = "Br\u00edo"; n.Visible = true;
                    n.ShowBalloonTip(15000, titulo, texto, System.Windows.Forms.ToolTipIcon.Info);
                    // Atiende los mensajes de Windows mientras el aviso esta a la vista (sin esto, en algunas PCs no aparece)
                    for (int i = 0; i < 200; i++) { System.Windows.Forms.Application.DoEvents(); Thread.Sleep(100); }
                    n.Visible = false;
                }
            } catch (Exception e) { Anotar("aviso: " + e.Message); }
        });
        t.SetApartmentState(ApartmentState.STA); t.IsBackground = true; t.Start();
    }
    public static void Main() {
        bool unica;
        using (Mutex mx = new Mutex(true, "Local\\BrioFondo", out unica)) {
            if (!unica) return;
            AppDomain.CurrentDomain.UnhandledException += delegate (object o, UnhandledExceptionEventArgs e) { Anotar("error: " + e.ExceptionObject); try { File.AppendAllText(Estado, "falla=1\r\n"); } catch { } };
            // Lo que hicieron las partes la vez anterior (y se empieza a anotar de nuevo)
            List<string[]> actAnt = new List<string[]>();
            try { foreach (string l in File.ReadAllLines(Actividad)) actAnt.Add(l.Split('|')); File.Delete(Actividad); } catch { }
            Thread esc = new Thread(Escritor); esc.IsBackground = true; esc.Start();
            // Se cerro desde afuera: la vez anterior arranco en esta misma sesion y no la paro Brio (parado=1) ni un error (falla=1)
            string ses = Sesion(); long arr = Arranque();
            Dictionary<string, string> ant = Leer(Estado);
            string s0, a0, avisado; long a1;
            bool deAfuera = (ses.Length > 0) && ant.TryGetValue("sesion", out s0) && (s0 == ses) && ant.TryGetValue("arranque", out a0) && long.TryParse(a0, out a1) && (Math.Abs(a1 - arr) < 120) && !ant.ContainsKey("parado") && !ant.ContainsKey("falla");
            if (!deAfuera || !ant.TryGetValue("avisado", out avisado)) avisado = null;
            if (deAfuera) {
                // Nunca se pausa por un antitrampas: vuelve a andar igual y, si habia uno corriendo, avisa una sola vez en la sesion
                string at = Antitrampas();
                if (at == null) Anotar("se cerro desde afuera y Windows lo volvio a abrir");
                else {
                    // Dice cual parte es la mas probable (la que hizo algo justo antes) o que ninguna hizo nada
                    long ahora = DateTime.UtcNow.Ticks / 10000000L;
                    string culEs = Culpable(actAnt, ahora, false);
                    Anotar("se cerro mientras corria " + at + " y Windows lo volvio a abrir. " + (culEs == null ? "Ninguna parte habia hecho nada justo antes" : "Lo mas probable: " + culEs));
                    if (avisado != at) {
                        bool en = Ingles(); string cul = Culpable(actAnt, ahora, en);
                        string tit = en ? "Br\u00edo and the anti-cheat" : "Br\u00edo y el antitrampas";
                        string msg = en
                            ? "Br\u00edo's background programs closed while " + at + " was running and are already running again. " + (cul == null ? "No part had done anything just before, so it is unknown whether it was Br\u00edo. If it happens again, try restoring the background options one at a time." : "Most likely: " + cul + ". If it happens again, restore that option in Br\u00edo.")
                            : "Los programas de Br\u00edo en segundo plano se cerraron con " + at + " activo y ya volvieron a andar. " + (cul == null ? "Ninguna parte hab\u00eda hecho nada justo antes, as\u00ed que no se sabe si fue por Br\u00edo. Si se repite, prob\u00e1 restablecer de a una las opciones de segundo plano." : "Lo m\u00e1s probable: " + cul + ". Si se repite, restablec\u00e9 esa opci\u00f3n en Br\u00edo.");
                        Avisar(tit, msg);
                        // La app lo muestra la proxima vez que se abre (la notificacion puede no verse con el juego en pantalla completa)
                        try { File.WriteAllText(Path.Combine(Dir, "fondo_aviso.txt"), DateTime.Now.ToString("yyyy-MM-dd HH:mm") + "\r\n" + tit + "\r\n" + msg + "\r\n"); } catch { }
                        avisado = at;
                    }
                }
            }
            try { File.WriteAllText(Estado, "sesion=" + ses + "\r\narranque=" + arr + "\r\n" + (string.IsNullOrEmpty(avisado) ? "" : "avisado=" + avisado + "\r\n")); } catch { }
            HashSet<string> m = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            try { foreach (string l in File.ReadAllLines(Path.Combine(Dir, "fondo.txt"))) { string x = l.Trim(); if (x.Length > 0) m.Add(x); } } catch { }
            __LANZAR__
            Thread.Sleep(Timeout.Infinite);
        }
    }
}
}
'@
$CodFondo += $CodFondoMain.Replace('__LANZAR__', ((@($FondoModulos.Keys) | ForEach-Object { 'if (m.Contains("' + $_ + '")) Lanzar("' + $_ + '", M_' + $_ + '.P.Correr);' }) -join "`r`n            "))
# <<< XUCA-PROGRAMAS

# >>> XUCA-CPU (la app copia todo lo que esta entre estas dos marcas para leer el procesador)
function Afi-Bit([long]$m, [int]$i) { return (($m -band ([long]1 -shl $i)) -ne 0) }
function Afi-BitBajo([long]$m) { for ($i = 0; $i -lt 64; $i++) { if (Afi-Bit $m $i) { return $i } }; return 64 }
function Afi-Hilos([long]$m) { $c = 0; for ($i = 0; $i -lt 64; $i++) { if (Afi-Bit $m $i) { $c++ } }; return $c }
# Micrófonos activos (DeviceState 1) y su interruptor de "Mejoras de audio": {1da5d803-...},5 en FxProperties (1 = apagadas, 0 = encendidas).
# Las claves son de SYSTEM y dejan fijar valores pero no crear subclaves: hay que abrirlas pidiendo solo eso. reg add pide las
# dos cosas y le dan "Acceso denegado" (tambien como SYSTEM), asi que Como-Sistema queda solo por si en otra PC los permisos son otros.
function Mic-Endpoints {
    $b = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Capture\'
    return @(Get-ChildItem ('Registry::' + $b) -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue).DeviceState -eq 1 } | ForEach-Object { $b + $_.PSChildName + '\FxProperties' })
}
function Mic-Mejoras([string]$k, [int]$v) {
    $n = '{1da5d803-d492-4edd-8c23-e0c0ffee7f0e},5'
    if (-not (Reg-Existe $k)) { Log 'OMITIDO' ('este microfono no tiene mejoras de audio para cambiar: ' + $k); return }
    if (Reg-Igual (Reg-Leer $k $n) ([string]$v) 'REG_DWORD') { $script:OptS++; Log 'OK' ('ya estaba ' + $k + ' = ' + $v); return }
    $script:OptT++
    $causa = ''; $r = $null
    try {
        $i = $k.IndexOf('\')
        $r = (Reg-Abrir $k.Substring(0, $i) 'leer').OpenSubKey($k.Substring($i + 1), [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [Security.AccessControl.RegistryRights]'QueryValues, SetValue')
        $r.SetValue($n, $v, [Microsoft.Win32.RegistryValueKind]::DWord)
    } catch { $causa = ' | causa: ' + ($_.Exception.Message -replace '\s+', ' ').Trim() } finally { if ($r) { $r.Dispose() } }
    if (-not (Reg-Igual (Reg-Leer $k $n) ([string]$v) 'REG_DWORD')) { Como-Sistema ('reg add "' + $k + '" /v "' + $n + '" /t REG_DWORD /d ' + $v + ' /f') | Out-Null }
    if (Reg-Igual (Reg-Leer $k $n) ([string]$v) 'REG_DWORD') { Log 'OK' ($k + ' = ' + $v) }
    else { $script:OptF++; Log 'FALLO' ('no se pudo cambiar las mejoras de audio de ' + $k + $causa) }
}
function Afi-Lista([long]$m) {
    $idx = @(); for ($i = 0; $i -lt 64; $i++) { if (Afi-Bit $m $i) { $idx += $i } }
    $partes = @(); $i = 0
    while ($i -lt $idx.Count) {
        $j = $i
        while (($j + 1 -lt $idx.Count) -and ($idx[$j + 1] -eq ($idx[$j] + 1))) { $j++ }
        if ($j -eq $i) { $partes += [string]$idx[$i] } else { $partes += ([string]$idx[$i] + '-' + [string]$idx[$j]) }
        $i = $j + 1
    }
    return ('CPU ' + ($partes -join ', '))
}

# Mira como es el procesador por dentro y decide que nucleos van para cada cosa.
#   Juego   = nucleos para los juegos normales.
#   Liviano = nucleos para los juegos de pocos hilos (Minecraft, Valorant...).
#   Fondo   = nucleos para los programas de fondo, solo mientras jugas.
function Afi-Plan {
    $r = [pscustomobject]@{ Ok = $false; Motivo = ''; Cpu = ''; Tipo = ''; Todo = [long]0; Juego = [long]0; Liviano = [long]0; Fondo = [long]0; Clase = ''; Nucleos = 0; Smt = $false; PCores = 0; NBloque = 0; Reserva = 0 }
    $csTopo = 'using System; using System.Collections.Generic; using System.Runtime.InteropServices; public class XucaPieza { public long Mascara; public int Grupo; public int Clase; public int Nivel; public long Cache; } public class XucaTopo { [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetLogicalProcessorInformationEx(int rel, IntPtr buf, ref uint len); public static List<XucaPieza> Leer(int rel) { List<XucaPieza> r = new List<XucaPieza>(); uint len = 0; GetLogicalProcessorInformationEx(rel, IntPtr.Zero, ref len); if (len == 0) return r; IntPtr buf = Marshal.AllocHGlobal((int)len); try { if (!GetLogicalProcessorInformationEx(rel, buf, ref len)) return r; long off = 0; while (off < len) { IntPtr p = new IntPtr(buf.ToInt64() + off); int tipo = Marshal.ReadInt32(p, 0); int size = Marshal.ReadInt32(p, 4); if (size <= 0) break; if (tipo == 0) { int gc = Marshal.ReadInt16(p, 30); if (gc < 1) gc = 1; for (int g = 0; g < gc; g++) { XucaPieza x = new XucaPieza(); x.Mascara = Marshal.ReadInt64(p, 32 + g * 16); x.Grupo = Marshal.ReadInt16(p, 40 + g * 16); x.Clase = Marshal.ReadByte(p, 9); r.Add(x); } } else if (tipo == 2) { int gc = Marshal.ReadInt16(p, 38); if (gc < 1) gc = 1; for (int g = 0; g < gc; g++) { XucaPieza x = new XucaPieza(); x.Mascara = Marshal.ReadInt64(p, 40 + g * 16); x.Grupo = Marshal.ReadInt16(p, 48 + g * 16); x.Nivel = Marshal.ReadByte(p, 8); x.Cache = (long)(uint)Marshal.ReadInt32(p, 12); r.Add(x); } } off += size; } } finally { Marshal.FreeHGlobal(buf); } return r; } }'
    $nucleos = @(); $l3 = @()
    try {
        if (-not ('XucaTopo' -as [type])) { Add-Type -TypeDefinition $csTopo -Language CSharp -ErrorAction Stop }
        $nucleos = @([XucaTopo]::Leer(0))
        $l3 = @([XucaTopo]::Leer(2) | Where-Object { $_.Nivel -eq 3 })
    } catch { Log 'FALLO' ('Leer el procesador: ' + $_.Exception.Message) }
    $r.Cpu = ([string](Get-CimInstance Win32_Processor -Property Name | Select-Object -First 1).Name).Trim()
    if ($nucleos.Count -eq 0) { $r.Motivo = 'no se pudo leer como son los nucleos del procesador'; return $r }
    if (@($nucleos | Where-Object { $_.Grupo -ne 0 }).Count -gt 0) { $r.Motivo = 'el procesador tiene mas de 64 hilos y esta opcion no lo soporta'; return $r }
    $n = $nucleos.Count
    if ($n -lt 4) { $r.Motivo = ('el procesador tiene ' + $n + ' nucleos: no alcanza para separar el juego de lo de fondo'); return $r }
    $todo = [long]0; foreach ($c in $nucleos) { $todo = $todo -bor $c.Mascara }
    $r.Todo = $todo
    $r.Nucleos = $n; $r.Smt = ((Afi-Hilos $todo) -gt $n)
    $ord = @($nucleos | Sort-Object { Afi-BitBajo $_.Mascara })
    # Regla para nucleos iguales: lo de fondo va al ultimo nucleo (a los 2 ultimos con 12 o mas).
    # Con 8 o mas, el juego deja ese nucleo libre. Con menos, el juego igual puede usarlo: nunca pierde potencia.
    $res = 1; if ($n -ge 12) { $res = 2 }
    $ultimo = [long]0; for ($i = $n - $res; $i -lt $n; $i++) { $ultimo = $ultimo -bor $ord[$i].Mascara }
    $clases = @($nucleos | ForEach-Object { $_.Clase } | Sort-Object -Unique)
    if ($clases.Count -gt 1) {
        # Intel hibrido: la clase mas alta son los P-cores (los rapidos).
        $max = ($clases | Measure-Object -Maximum).Maximum
        $pc = @($nucleos | Where-Object { $_.Clase -eq $max })
        $pm = [long]0; foreach ($c in $pc) { $pm = $pm -bor $c.Mascara }
        $r.PCores = $pc.Count
        $r.Fondo = $todo -band (-bnot $pm)
        if ($pc.Count -ge 6) { $r.Clase = 'hib6'; $r.Juego = $pm; $r.Liviano = $pm; $r.Tipo = ('hibrido, ' + $pc.Count + ' P-cores y ' + ($n - $pc.Count) + ' E-cores: juegos en los P-cores') }
        elseif ($pc.Count -ge 4) { $r.Clase = 'hib4'; $r.Juego = $todo; $r.Liviano = $pm; $r.Tipo = ('hibrido, ' + $pc.Count + ' P-cores: los juegos pesados usan todo y los livianos solo los P-cores') }
        else { $r.Clase = 'hib2'; $r.Juego = $todo; $r.Liviano = $todo; $r.Tipo = ('hibrido, solo ' + $pc.Count + ' P-cores: los juegos usan todo y lo de fondo va a los E-cores') }
    } elseif ($l3.Count -gt 1) {
        # Varios bloques con su propia cache L3: el de mas cache (V-Cache en los X3D); si son iguales, el primero.
        $orden = @($l3 | Sort-Object @{ Expression = { $_.Cache }; Descending = $true }, @{ Expression = { Afi-BitBajo $_.Mascara }; Descending = $false })
        $bloque = $orden[0].Mascara -band $todo
        $nb = @($nucleos | Where-Object { ($_.Mascara -band $bloque) -ne 0 }).Count
        $vc = ($orden[0].Cache -gt $orden[1].Cache)
        if ($nb -ge 6) {
            $r.Juego = $bloque; $r.Liviano = $bloque; $r.Fondo = $todo -band (-bnot $bloque)
            $r.NBloque = $nb; $r.Clase = $(if ($vc) { 'x3d' } else { 'bloques' })
            if ($vc) { $r.Tipo = ($l3.Count.ToString() + ' bloques: juegos en el de V-Cache (' + [math]::Round($orden[0].Cache / 1MB) + ' MB de L3)') }
            else { $r.Tipo = ($l3.Count.ToString() + ' bloques de ' + $nb + ' nucleos: juegos en el primero') }
        } else {
            # Bloques chicos (Ryzen 1000, 2000 y 3000): pasar de un bloque a otro es lento.
            # Los juegos livianos van a un solo bloque; los pesados usan todos para no perder FPS.
            $primero = @($l3 | Sort-Object { Afi-BitBajo $_.Mascara })[0].Mascara -band $todo
            $r.Liviano = $primero; $r.Fondo = $ultimo; $r.Clase = 'ccx'
            if ($n -ge 8) { $r.Juego = $todo -band (-bnot $ultimo); $r.Reserva = $res } else { $r.Juego = $todo }
            if (($r.Liviano -band $r.Fondo) -ne 0) { $r.Liviano = $r.Juego }
            $r.Tipo = ($l3.Count.ToString() + ' bloques de ' + $nb + ' nucleos: livianos en el primer bloque, pesados en todos')
        }
    } else {
        $r.Fondo = $ultimo; $r.Liviano = $todo -band (-bnot $ultimo); $r.Clase = 'iguales'
        if ($n -ge 8) { $r.Juego = $todo -band (-bnot $ultimo); $r.Reserva = $res } else { $r.Juego = $todo }
        $r.Tipo = ($n.ToString() + ' nucleos iguales en un solo bloque')
    }
    if (($r.Juego -eq 0) -or ($r.Fondo -eq 0) -or ($r.Liviano -eq 0)) { $r.Motivo = 'no se pudo separar los nucleos del procesador'; return $r }
    $r.Ok = $true
    return $r
}
# Que tanto cambia la afinidad con TU procesador: cuanto se nota, que puede mejorar, que puede empeorar y que conviene.
function Afi-Consejo($pl) {
    $c = [pscustomobject]@{ Nivel = ''; Favor = ''; Contra = ''; Recom = '' }
    if (-not $pl.Ok) { $c.Nivel = 'NO SE PUEDE USAR'; $c.Recom = ('no se puede usar en esta PC: ' + $pl.Motivo + '.'); return $c }
    $n = $pl.Nucleos
    switch ($pl.Clase) {
        'x3d' {
            $c.Nivel = 'GRANDE'
            $c.Favor = ('el juego queda siempre en el bloque con V-Cache (' + $pl.NBloque + ' nucleos). Si cae en el otro bloque pierde muchos FPS, y eso pasa seguido si el driver de AMD o la Game Bar fallan.')
            $c.Contra = ('el juego usa solo ' + $pl.NBloque + ' de tus ' + $n + ' nucleos: los pocos juegos que aprovechan mas nucleos pueden rendir un poco menos.')
            $c.Recom = 'activarla, junto con la Game Bar instalada y el Modo Juego: la Game Bar cubre los juegos que no estan en tu lista y los que tienen antitrampas (Valorant, Fortnite).'
        }
        'bloques' {
            $c.Nivel = 'MEDIANO'
            $c.Favor = 'el juego no salta de un bloque de nucleos al otro (eso suma demora): frametimes mas parejos y menos tirones.'
            $c.Contra = ('el juego usa solo ' + $pl.NBloque + ' de tus ' + $n + ' nucleos: en juegos que usan muchos hilos el FPS promedio puede bajar un poco.')
            $c.Recom = 'probala con y sin, y quedate con la que te de mejores 1% low.'
        }
        'ccx' {
            $c.Nivel = 'MEDIANO'
            $c.Favor = 'Minecraft, Valorant y otros juegos livianos quedan en un solo bloque de nucleos: menos tirones.'
            $c.Contra = $(if ($pl.Reserva -gt 0) { ('los juegos pesados pierden ' + $pl.Reserva + ' de tus ' + $n + ' nucleos y lo de fondo anda mas lento mientras jugas.') } else { 'lo de fondo anda mas lento mientras jugas.' })
            $c.Recom = 'activarla, sobre todo si jugas Minecraft.'
        }
        'hib6' {
            if ($pl.Smt) {
                $c.Nivel = 'MEDIANO'
                $c.Favor = 'el juego nunca cae en los E-cores (los lentos) y lo de fondo va ahi: menos tirones, sobre todo en juegos viejos.'
                $c.Contra = 'el juego no usa los E-cores: en juegos que usan muchos hilos (Cyberpunk, Battlefield) el FPS promedio puede bajar un poco.'
                $c.Recom = 'probarla, en la mayoria de los juegos ayuda.'
            } else {
                $c.Nivel = 'CHICO'
                $c.Favor = 'lo de fondo va a los E-cores y el juego queda solo en los P-cores.'
                $c.Contra = 'en estos procesadores los E-cores ya son rapidos y varios juegos rinden mejor usandolos: el FPS puede bajar.'
                $c.Recom = 'probala con y sin; si no notas mejora, dejala apagada.'
            }
        }
        'hib4' {
            $c.Nivel = 'MEDIANO'
            $c.Favor = 'los juegos livianos quedan en los P-cores y lo de fondo va a los E-cores: el juego tiene los P-cores libres.'
            $c.Contra = 'lo de fondo anda mas lento mientras jugas.'
            $c.Recom = 'dejarla activada.'
        }
        'hib2' {
            $c.Nivel = 'CHICO'
            $c.Favor = 'lo de fondo va a los E-cores y deja libres los P-cores para el juego.'
            $c.Contra = 'casi ninguno: el juego sigue usando todos los nucleos.'
            $c.Recom = 'activarla, no pierde nada.'
        }
        default {
            $c.Nivel = 'CHICO'
            if ($pl.Reserva -gt 0) {
                $c.Favor = 'lo de fondo (Discord, navegador, stream) queda en un nucleo aparte: los 1% low pueden quedar un poco mas parejos si tenes muchas cosas abiertas mientras jugas.'
                $c.Contra = ('el juego pierde ' + $pl.Reserva + ' de tus ' + $n + ' nucleos: en juegos que usan muchos hilos (CS2, Battlefield, Cyberpunk) el FPS promedio puede bajar un poco.')
                $c.Recom = 'la diferencia es chica: probala con y sin y quedate con la que ande mejor. Si jugas sin nada abierto atras, no hace falta.'
            } else {
                $c.Favor = 'lo de fondo queda en el ultimo nucleo y el juego sigue usando todos.'
                $c.Contra = 'casi ninguno: lo de fondo anda un poco mas lento mientras jugas.'
                $c.Recom = 'activarla, no pierde nada.'
            }
        }
    }
    return $c
}
# La Game Bar con TU procesador. Necesaria = $true en los Ryzen X3D de dos bloques: el driver de AMD la usa para mandar el juego al bloque con V-Cache.
function Gb-Consejo($pl) {
    if ($pl.Ok -and ($pl.Clase -eq 'x3d')) {
        return [pscustomobject]@{ Necesaria = $true; Aviso = 'en tu procesador la Game Bar NO se borra: el driver de AMD la usa para saber cuando jugas y mandar el juego al bloque con V-Cache. Solo se apagan sus grabaciones y capturas, asi que queda casi sin uso para vos, pero sigue haciendo ese trabajo de fondo.'; Texto = 'lo mejor es usarla junto con la afinidad de CPU: la afinidad asegura los juegos de tu lista y mueve lo de fondo al otro bloque; la Game Bar cubre los juegos que no estan en la lista y los que tienen antitrampas (Valorant, Fortnite). Deja el Modo Juego activado y el driver de chipset de AMD instalado.' }
    }
    return [pscustomobject]@{ Necesaria = $false; Aviso = ''; Texto = 'la Game Bar no hace falta para el rendimiento: se puede borrar sin perder nada.' }
}
# <<< XUCA-CPU

# >>> XUCA-JUEGOS (la app copia todo lo que esta entre estas dos marcas para detectar los juegos instalados)
# Detecta los juegos que tenes instalados, en TODOS los discos de la PC: Steam, Epic Games, EA app, Battle.net,
# Ubisoft Connect, Riot, Xbox / Microsoft Store, GOG, Rockstar y Minecraft Java. Si no esta instalado, no aparece.
# Para cada juego elige su .exe principal: es el proceso que se ve en el Administrador de tareas.

# Juegos conocidos (proceso = nombre). Sirven para dos cosas: si un juego trae varios .exe, se elige el conocido;
# y si agregas a mano uno de estos procesos, se muestra con su nombre.
$XucaJuegosConocidos = @{
    'marvel-win64-shipping' = 'Marvel Rivals';
    'fortniteclient-win64-shipping' = 'Fortnite';
    'cs2' = 'Counter-Strike 2';
    'valorant-win64-shipping' = 'Valorant';
    'cod' = 'Call of Duty (Warzone, BO6, BO7)';
    'modernwarfare' = 'CoD Modern Warfare (2019)';
    'blackopscoldwar' = 'CoD Black Ops Cold War';
    'blackops4' = 'CoD Black Ops 4';
    'blackops3' = 'CoD Black Ops III';
    't6mp' = 'CoD Black Ops II (multijugador)';
    't6zm' = 'CoD Black Ops II (zombies)';
    't6sp' = 'CoD Black Ops II (historia)';
    'blackops' = 'CoD Black Ops (historia y zombies)';
    'blackopsmp' = 'CoD Black Ops (multijugador)';
    'codwaw' = 'CoD World at War (historia y zombies)';
    'codwawmp' = 'CoD World at War (multijugador)';
    's2_mp64_ship' = 'CoD WWII (multijugador)';
    'r5apex' = 'Apex Legends';
    'r5apex_dx12' = 'Apex Legends (DX12)';
    'overwatch' = 'Overwatch 2';
    'rainbowsix' = 'Rainbow Six Siege';
    'tslgame' = 'PUBG: Battlegrounds';
    'league of legends' = 'League of Legends';
    'dota2' = 'Dota 2';
    'deadlock' = 'Deadlock';
    'rocketleague' = 'Rocket League';
    'bf6' = 'Battlefield 6';
    'warframe.x64' = 'Warframe';
    'hytaleclient' = 'Hytale';
    'javaw' = 'Minecraft Java';
    'minecraft.windows' = 'Minecraft Bedrock';
    'robloxplayerbeta' = 'Roblox';
    'sparkingzero-win64-shipping' = 'Dragon Ball: Sparking! Zero';
    'streetfighter6' = 'Street Fighter 6';
    'devilmaycry5' = 'Devil May Cry 5';
    're2' = 'Resident Evil 2';
    're3' = 'Resident Evil 3';
    're4' = 'Resident Evil 4';
    're7' = 'Resident Evil 7';
    're8' = 'Resident Evil Village';
    'arkascended' = 'ARK: Survival Ascended';
    'shootergame' = 'ARK: Survival Evolved';
    'rustclient' = 'Rust';
    'escapefromtarkov' = 'Escape from Tarkov';
    'helldivers2' = 'Helldivers 2';
    'monsterhunterwilds' = 'Monster Hunter Wilds';
    'eldenring' = 'Elden Ring';
    'b1-win64-shipping' = 'Black Myth: Wukong';
    'genshinimpact' = 'Genshin Impact';
    'starrail' = 'Honkai: Star Rail';
    'zenlesszonezero' = 'Zenless Zone Zero';
    'spider-man' = 'Spider-Man Remastered';
    'milesmorales' = 'Spider-Man: Miles Morales';
    'spider-man2' = 'Spider-Man 2';
    'gta5' = 'GTA V (Legacy)';
    'gta5_enhanced' = 'GTA V (Enhanced)';
    'cyberpunk2077' = 'Cyberpunk 2077';
    'rdr2' = 'Red Dead Redemption 2'
}
$XucaExesConocidos = @($XucaJuegosConocidos.Keys)

# Nombre de un proceso que agregaste a mano: el de la lista de conocidos, el que se guardo antes,
# o el que dice el propio .exe si el juego esta abierto (se guarda para la proxima vez). $null si no se sabe.
function Juego-Nombre([string]$proc) {
    $proc = ([string]$proc).Trim().ToLower()
    if (-not $proc) { return $null }
    if ($XucaJuegosConocidos.ContainsKey($proc)) { return $XucaJuegosConocidos[$proc] }
    $fn = Join-Path (Join-Path $env:ProgramData 'Brio') 'nombres_juegos.txt'
    try {
        if ([IO.File]::Exists($fn)) {
            foreach ($l in [IO.File]::ReadAllLines($fn, [Text.Encoding]::UTF8)) { $c = $l -split "`t"; if (($c.Count -eq 2) -and ($c[0] -eq $proc)) { return $c[1] } }
        }
    } catch { }
    $n = $null
    try {
        foreach ($p in @(Get-Process -Name $proc -ErrorAction SilentlyContinue)) {
            try {
                $vi = $p.MainModule.FileVersionInfo
                foreach ($t in @([string]$vi.ProductName, [string]$vi.FileDescription)) {
                    $t = (($t -replace '[;=|,\t]', ' ') -replace '[\u2122\u00AE\u00A9]', '').Trim()
                    if ($t -and ($t -notmatch '(?i)^(java|microsoft|windows|unreal|unity|bootstrap|launcher)')) { $n = $t; break }
                }
            } catch { }
            if ($n) { break }
        }
    } catch { }
    if ($n) {
        try {
            $d = Split-Path -Parent $fn
            if (-not [IO.Directory]::Exists($d)) { [void][IO.Directory]::CreateDirectory($d) }
            [IO.File]::AppendAllText($fn, ($proc + "`t" + $n + "`r`n"), (New-Object Text.UTF8Encoding($false)))
        } catch { }
    }
    return $n
}

# La raiz de cada disco de la PC (internos y externos). Se mira una vez por busqueda (con discos HDD, IsReady puede tardar).
function Juegos-Discos {
    if ($null -ne $global:XJDiscos) { return $global:XJDiscos }
    $l = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($dv in [IO.DriveInfo]::GetDrives()) {
            try { if ($dv.IsReady -and (([string]$dv.DriveType -eq 'Fixed') -or ([string]$dv.DriveType -eq 'Removable'))) { $l.Add($dv.RootDirectory.FullName) } } catch { }
        }
    } catch { }
    $global:XJDiscos = $l.ToArray()
    return $global:XJDiscos
}

# Las subclaves de una clave del registro, cada una con sus valores y PSChildName (su nombre).
# Lee el registro directo: Get-ChildItem + Get-ItemProperty tardaban mucho con cientos de programas instalados.
function Juegos-RegSub([string]$ruta) {
    $hive = $(if ($ruta -like 'HKCU:*') { [Microsoft.Win32.Registry]::CurrentUser } else { [Microsoft.Win32.Registry]::LocalMachine })
    $k = $null
    try { $k = $hive.OpenSubKey(($ruta -replace '^HK(LM|CU):\\', '')) } catch { }
    if (-not $k) { return }
    try {
        foreach ($n in $k.GetSubKeyNames()) {
            $sk = $null
            try { $sk = $k.OpenSubKey($n) } catch { }
            if (-not $sk) { continue }
            try {
                $v = @{ PSChildName = $n }
                foreach ($vn in $sk.GetValueNames()) { if ($vn -and ($vn -ne 'PSChildName')) { $v[$vn] = $sk.GetValue($vn) } }
                [pscustomobject]$v
            } catch { } finally { $sk.Close() }
        }
    } finally { $k.Close() }
}

# Las subcarpetas de unas rutas fijas, probadas en cada disco (por ejemplo "EA Games" -> D:\EA Games\<juego>)
function Juegos-Carpetas([string[]]$rutas) {
    foreach ($d in @(Juegos-Discos)) {
        foreach ($r in $rutas) {
            try {
                $p = [IO.Path]::Combine($d, $r)
                if ([IO.Directory]::Exists($p)) { [IO.Directory]::GetDirectories($p) }
            } catch { }
        }
    }
}

# Bibliotecas de Steam: las que tiene anotadas Steam (libraryfolders.vdf) y las carpetas tipicas de cada disco
function Steam-Bibliotecas {
    $raices = New-Object System.Collections.Generic.List[string]
    foreach ($k in @(@('HKCU:\Software\Valve\Steam', 'SteamPath'), @('HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'InstallPath'), @('HKLM:\SOFTWARE\Valve\Steam', 'InstallPath'))) {
        try { $v = [string](Get-ItemProperty -LiteralPath $k[0] -ErrorAction Stop).($k[1]); if ($v) { $raices.Add(($v -replace '/', '\')) } } catch { }
    }
    $tipicas = 'Program Files (x86)\Steam', 'Program Files\Steam', 'Steam', 'SteamLibrary', 'Steam Library', 'Games', 'Games\Steam', 'Games\SteamLibrary', 'Juegos', 'Juegos\Steam', 'Juegos\SteamLibrary'
    foreach ($d in @(Juegos-Discos)) { foreach ($t in $tipicas) { $raices.Add([IO.Path]::Combine($d, $t)) } }
    foreach ($r in @($raices)) {
        try {
            $vdf = [IO.Path]::Combine($r, 'steamapps\libraryfolders.vdf')
            if ([IO.File]::Exists($vdf)) {
                foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) { $raices.Add(($m.Groups[1].Value -replace '\\\\', '\')) }
            }
        } catch { }
    }
    $vistas = @{}
    foreach ($r in $raices) {
        try {
            $sa = [IO.Path]::GetFullPath([IO.Path]::Combine($r, 'steamapps'))
            if (-not [IO.Directory]::Exists($sa)) { continue }
            $k = $sa.TrimEnd('\').ToLower()
            if ($vistas.ContainsKey($k)) { continue }
            $vistas[$k] = $true
            $sa
        } catch { }
    }
}

# El .exe principal de un juego: se descartan instaladores, crash reporters, antitrampas, launchers y herramientas.
# Gana el de la lista de conocidos o el que dice la plataforma, despues el de Unreal (-Win64-Shipping),
# despues el que se llama parecido al juego y despues el mas grande.
function Juego-Exe([string]$dir, $pistas, [string]$preferido) {
    $malo = 'unins|setup|install|redist|dxsetup|prereq|crash|report|anticheat|battleye|beservice|cefsharp|qtwebengine|webhelper|helper|updat|patch|config|benchmark|server|editor|sdk|python|ffmpeg|bugsplat|activation|touchup|cleanup|repair|launcher|vcredist|dotnet|directx|uploader|overlay|register|vanguard|riotclient|^7za?$'
    $carpMala = '\\(_?commonredist|redist|redistributables?|directx|dotnet|prereqs?|support|_?installers?|easyanticheat|battleye|thirdparty|extras|tools)\\'
    $ps = @(@($pistas) | ForEach-Object { ([string]$_).ToLower() -replace '[^a-z0-9]', '' } | Where-Object { $_.Length -ge 2 })
    $preferido = ([string]$preferido).ToLower()
    $mejor = $null; $pm = -99999
    $exes = @()
    try { $exes = @(Get-ChildItem -LiteralPath $dir -Filter '*.exe' -File -Recurse -Depth 5 -Force -ErrorAction SilentlyContinue) } catch { }
    foreach ($f in $exes) {
        $rel = $f.FullName.Substring($dir.Length)
        if ($rel -match $carpMala) { continue }
        $b = [IO.Path]::GetFileNameWithoutExtension($f.Name).ToLower()
        if ($b -match $malo) { continue }
        $s = 0
        if ($XucaExesConocidos -contains $b) { $s += 2000 }
        if ($preferido -and ($b -eq $preferido)) { $s += 800 }
        if ($b -match '-win(64|gdk)-shipping$') { $s += 1000 }
        $a = $b -replace '[^a-z0-9]', ''
        if ($a.Length -ge 2) { foreach ($p in $ps) { if ($p.Contains($a) -or $a.Contains($p)) { $s += 300; break } } }
        $s += [math]::Min(200, [int]($f.Length / 1MB))
        $s -= 15 * ($rel.Split('\').Count - 2)
        if ($s -gt $pm) { $pm = $s; $mejor = $b }
    }
    return $mejor
}

# Programas instalados (lo que sale en "Agregar o quitar programas"), para EA, Battle.net, Ubisoft, Riot y Rockstar
function Juegos-Desinstalar {
    foreach ($b in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall') {
        foreach ($p in @(Juegos-RegSub $b)) {
            try { [pscustomobject]@{ Id = [string]$p.PSChildName; Nombre = [string]$p.DisplayName; Editor = [string]$p.Publisher; Dir = ([string]$p.InstallLocation).Trim().Trim('"') } } catch { }
        }
    }
}

# Devuelve los juegos instalados: Proc (proceso sin .exe), Nombre y Plat (plataforma).
# El .exe elegido se guarda en ProgramData\Brio\juegos_detectados.txt y solo se vuelve a buscar si la carpeta cambio.
function Juegos-Detectados {
    # Lo que no es un juego (launchers, herramientas, redistribuibles...)
    $noJuego = '(?i)soundtrack|redistributable|dedicated server|\bsdk\b|steamworks|proton|steam linux runtime|steamvr|wallpaper engine|lossless scaling|blender|aseprite|krita|soundpad|\bobs\b|vtube studio|voicemod|rpg maker|gamemaker|3dmark|benchmark|launcher|battle\.net|^ea app|^ea$|^origin$|ea desktop|ea core|ubisoft connect|^uplay|riot client|vanguard|social club|anti-?cheat|unreal engine|epic online services|directx|visual c\+\+|\.net |microsoft edge|webview|gog galaxy|^xbox$|gaming services|game bar'
    $procNo = '^(blender|resolve|obs(32|64)?|code|devenv|java|godot.*|unrealeditor.*|losslessscaling|aseprite|krita|soundpad|wallpaper(32|64)|steam.*|vtube studio|voicemod|explorer|cmd|powershell|epicgameslauncher|eadesktop|ealauncher|origin|battle\.net|agent|upc|ubisoftconnect|uplay|riotclient.*|rockstarservice|playgtav|socialclub.*|galaxyclient|gamebar|xboxpcapp)$'
    $fuera = @('228980', '1070560', '1391110', '1628350', '1493710', '250820', '431960', '1007', '2180100')
    $global:XJDiscos = $null
    $dirC = Join-Path $env:ProgramData 'Brio'
    $fc = Join-Path $dirC 'juegos_detectados.txt'
    $cache = @{}
    try { if ([IO.File]::Exists($fc)) { foreach ($l in [IO.File]::ReadAllLines($fc, [Text.Encoding]::UTF8)) { $c = $l -split "`t"; if ($c.Count -eq 3) { $cache[$c[0]] = $c } } } } catch { }
    $nuevaC = New-Object System.Collections.Generic.List[string]
    $res = New-Object System.Collections.Generic.List[object]
    $ya = @{}; $dirs = @{}

    # Suma un juego. Con $exeFijo se usa ese .exe; si no, se busca el principal dentro de $dir.
    function Agregar([string]$plat, [string]$id, [string]$nombre, [string]$dir, $pistas, [string]$preferido, [string]$exeFijo, [string]$extra) {
        try {
            $nombre = (($nombre -replace '[;=|,]', ' ') -replace '[\u2122\u00AE\u00A9]', '').Trim()
            if ((-not $nombre) -or ($nombre -match $noJuego)) { return }
            $proc = ''
            if ($exeFijo) {
                $proc = ([IO.Path]::GetFileNameWithoutExtension(($exeFijo -replace '/', '\'))).ToLower()
            } else {
                if ((-not $dir) -or (-not [IO.Directory]::Exists($dir))) { return }
                $dir = [IO.Path]::GetFullPath($dir).TrimEnd('\')
                # La raiz de un disco o carpetas de sistema no son la carpeta de un juego
                if (($dir.Length -le 3) -or ($dir -match '(?i)\\(windows|program files( \(x86\))?|users|programdata)$')) { return }
                if ($dirs.ContainsKey($dir.ToLower())) { return }
                $dirs[$dir.ToLower()] = $true
                $k = $plat + ':' + $id
                $marca = [string]([IO.Directory]::GetLastWriteTimeUtc($dir).Ticks) + '|' + $extra + '|' + $dir
                if ($cache.ContainsKey($k) -and ($cache[$k][1] -eq $marca)) { $proc = [string]$cache[$k][2] }
                else { $proc = [string](Juego-Exe $dir (@($pistas) + @($nombre)) $preferido) }
                $nuevaC.Add((@($k, $marca, $proc) -join "`t"))
            }
            if ((-not $proc) -or ($proc -notmatch '^[^\\/:*?"<>|=;,]+$') -or ($proc -match $procNo) -or $ya.ContainsKey($proc)) { return }
            $ya[$proc] = $true
            $res.Add([pscustomobject]@{ Proc = $proc; Nombre = $nombre; Plat = $plat; Dir = $dir })
        } catch { }
    }

    # Steam: los appmanifest de cada biblioteca
    foreach ($sa in @(Steam-Bibliotecas)) {
        $mans = @()
        try { $mans = @([IO.Directory]::GetFiles($sa, 'appmanifest_*.acf')) } catch { }
        foreach ($mf in $mans) {
            try {
                $txt = [IO.File]::ReadAllText($mf, [Text.Encoding]::UTF8)
                $id = [regex]::Match($txt, '"appid"\s+"(\d+)"').Groups[1].Value
                $nom = [regex]::Match($txt, '"name"\s+"([^"]*)"').Groups[1].Value
                $inst = [regex]::Match($txt, '"installdir"\s+"([^"]*)"').Groups[1].Value
                if ((-not $id) -or (-not $inst) -or ($fuera -contains $id)) { continue }
                Agregar 'Steam' $id $nom ([IO.Path]::Combine([IO.Path]::Combine($sa, 'common'), $inst)) @($inst) '' '' ([string]([IO.File]::GetLastWriteTimeUtc($mf).Ticks))
            } catch { }
        }
    }

    # Epic Games: los manifiestos del launcher (sin DLC ni instalaciones a medias)
    $me = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
    if ([IO.Directory]::Exists($me)) {
        foreach ($f in @([IO.Directory]::GetFiles($me, '*.item'))) {
            try {
                $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json
                if ($j.bIsIncompleteInstall) { continue }
                if ($j.MainGameAppName -and ($j.MainGameAppName -ne $j.AppName)) { continue }
                if ($j.AppCategories -and (@($j.AppCategories) -notcontains 'games')) { continue }
                $pref = [IO.Path]::GetFileNameWithoutExtension(([string]$j.LaunchExecutable -replace '/', '\'))
                Agregar 'Epic' ([string]$j.AppName) ([string]$j.DisplayName) ([string]$j.InstallLocation) @($pref) $pref '' ''
            } catch { }
        }
    }
    # Epic Games sin manifiestos (launcher reinstalado, Windows nuevo con el juego en otro disco, Heroic o Legendary):
    # la lista de instalaciones del launcher y, en cada disco, las carpetas con .egstore (la carpeta que deja Epic en cada juego).
    # Asi aparece por ejemplo Fortnite en E:\Fortnite. Los que ya salieron por los manifiestos no se repiten (misma carpeta).
    $dirsEpic = New-Object System.Collections.Generic.List[string]
    try {
        $li = Join-Path $env:ProgramData 'Epic\UnrealEngineLauncher\LauncherInstalled.dat'
        if ([IO.File]::Exists($li)) {
            foreach ($x in @((ConvertFrom-Json ([IO.File]::ReadAllText($li))).InstallationList)) { if ([string]$x.InstallLocation) { $dirsEpic.Add(([string]$x.InstallLocation -replace '/', '\')) } }
        }
    } catch { }
    foreach ($d in @(Juegos-Discos)) {
        try { foreach ($g in [IO.Directory]::GetDirectories($d)) { $dirsEpic.Add($g) } } catch { }
        foreach ($r in 'Epic Games', 'Program Files\Epic Games', 'Program Files (x86)\Epic Games', 'Games', 'Juegos', 'Games\Epic Games', 'Juegos\Epic Games') {
            try { $p = [IO.Path]::Combine($d, $r); if ([IO.Directory]::Exists($p)) { foreach ($g in [IO.Directory]::GetDirectories($p)) { $dirsEpic.Add($g) } } } catch { }
        }
    }
    foreach ($g in $dirsEpic) {
        try {
            if (-not [IO.Directory]::Exists([IO.Path]::Combine($g, '.egstore'))) { continue }
            $nom = [IO.Path]::GetFileName($g.TrimEnd('\'))
            $antes = $res.Count
            Agregar 'Epic' $nom $nom $g @($nom) '' '' ''
            # El nombre de la carpeta puede venir pegado (RocketLeague): si el .exe es conocido, va su nombre
            if ($res.Count -gt $antes) { $u = $res[$res.Count - 1]; if ($XucaJuegosConocidos.ContainsKey([string]$u.Proc)) { $u.Nombre = $XucaJuegosConocidos[[string]$u.Proc] } }
        } catch { }
    }

    # GOG: el registro dice el .exe de cada juego (sin DLC)
    foreach ($b in 'HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games', 'HKLM:\SOFTWARE\GOG.com\Games') {
        foreach ($p in @(Juegos-RegSub $b)) {
            try {
                if ([string]$p.dependsOn) { continue }
                Agregar 'GOG' ([string]$p.PSChildName) ([string]$p.gameName) '' @() '' ([string]$p.exe) ''
            } catch { }
        }
    }

    # Xbox / Microsoft Store: los juegos traen un MicrosoftGame.config que dice su .exe
    $configs = New-Object System.Collections.Generic.List[object]
    foreach ($g in @(Juegos-Carpetas @('XboxGames'))) {
        try { $cf = [IO.Path]::Combine($g, 'Content\MicrosoftGame.config'); if ([IO.File]::Exists($cf)) { $configs.Add(@($cf, [IO.Path]::GetFileName($g))) } } catch { }
    }
    # Las carpetas de las apps instaladas se leen del registro (Get-AppxPackage tarda en cargar); si no se puede, como antes
    $pkgs = @(Juegos-RegSub 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages' | Where-Object { [string]$_.PackageRootFolder })
    if ($pkgs.Count -gt 0) {
        foreach ($pk in $pkgs) {
            try { $cf = [IO.Path]::Combine([string]$pk.PackageRootFolder, 'MicrosoftGame.config'); if ([IO.File]::Exists($cf)) { $configs.Add(@($cf, ([string]$pk.PSChildName -split '_')[0])) } } catch { }
        }
    } else {
        try {
            foreach ($pk in @(Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { (-not $_.IsFramework) -and $_.InstallLocation })) {
                try { $cf = [IO.Path]::Combine([string]$pk.InstallLocation, 'MicrosoftGame.config'); if ([IO.File]::Exists($cf)) { $configs.Add(@($cf, [string]$pk.Name)) } } catch { }
            }
        } catch { }
    }
    foreach ($c in $configs) {
        try {
            [xml]$x = [IO.File]::ReadAllText($c[0])
            $exe = @($x.Game.ExecutableList.Executable | ForEach-Object { [string]$_.Name } | Where-Object { $_ -and ($_ -notmatch '(?i)launcher|crash|setup') })[0]
            $nom = [string]$x.Game.ShellVisuals.DefaultDisplayName
            if ((-not $nom) -or ($nom -like 'ms-resource*')) { $nom = [string]$c[1] }
            if ($exe) { Agregar 'Xbox' ([string]$c[1]) $nom '' @() '' $exe '' }
        } catch { }
    }

    # EA app, Battle.net, Ubisoft, Riot y Rockstar: lo que figura instalado en Windows, segun quien lo publica
    $editores = @(@('(?i)electronic arts', 'EA'), @('(?i)blizzard', 'Battle.net'), @('(?i)ubisoft', 'Ubisoft'), @('(?i)riot games', 'Riot'), @('(?i)rockstar games', 'Rockstar'))
    $instalados = @(Juegos-Desinstalar)
    foreach ($e in $instalados) {
        if ((-not $e.Dir) -or (-not $e.Nombre)) { continue }
        foreach ($ed in $editores) {
            if ($e.Editor -match $ed[0]) { Agregar $ed[1] $e.Id $e.Nombre $e.Dir @([IO.Path]::GetFileName($e.Dir.TrimEnd('\'))) '' '' ''; break }
        }
    }
    # Registros propios de EA, Ubisoft y Rockstar
    foreach ($b in 'HKLM:\SOFTWARE\WOW6432Node\EA Games', 'HKLM:\SOFTWARE\EA Games', 'HKLM:\SOFTWARE\WOW6432Node\Electronic Arts', 'HKLM:\SOFTWARE\Electronic Arts') {
        foreach ($p in @(Juegos-RegSub $b)) {
            try {
                $d = [string]$p.'Install Dir'; if (-not $d) { $d = [string]$p.InstallDir }
                $n = [string]$p.DisplayName; if (-not $n) { $n = [string]$p.PSChildName }
                if ($d) { Agregar 'EA' ([string]$p.PSChildName) $n $d @([string]$p.PSChildName) '' '' '' }
            } catch { }
        }
    }
    foreach ($b in 'HKLM:\SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs', 'HKLM:\SOFTWARE\Ubisoft\Launcher\Installs') {
        foreach ($p in @(Juegos-RegSub $b)) {
            try {
                $d = [string]$p.InstallDir
                if (-not $d) { continue }
                $d = $d -replace '/', '\'
                $n = [string](@($instalados | Where-Object { $_.Id -eq ('Uplay Install ' + $p.PSChildName) })[0].Nombre)
                if (-not $n) { $n = [IO.Path]::GetFileName($d.TrimEnd('\')) }
                Agregar 'Ubisoft' ([string]$p.PSChildName) $n $d @() '' '' ''
            } catch { }
        }
    }
    foreach ($b in 'HKLM:\SOFTWARE\WOW6432Node\Rockstar Games', 'HKLM:\SOFTWARE\Rockstar Games') {
        foreach ($p in @(Juegos-RegSub $b)) {
            try {
                $d = [string]$p.InstallFolder
                if ($d) { Agregar 'Rockstar' ([string]$p.PSChildName) ([string]$p.PSChildName) $d @() '' '' '' }
            } catch { }
        }
    }
    # Rutas predefinidas de cada plataforma, en todos los discos
    foreach ($par in @(
        @('EA', @('Program Files\EA Games', 'EA Games', 'Program Files (x86)\Origin Games', 'Origin Games')),
        @('Ubisoft', @('Program Files (x86)\Ubisoft\Ubisoft Game Launcher\games', 'Program Files\Ubisoft\Ubisoft Game Launcher\games', 'Ubisoft Game Launcher\games', 'Ubisoft\games')),
        @('Riot', @('Riot Games', 'Program Files\Riot Games')),
        @('Epic', @('Program Files\Epic Games', 'Epic Games')),
        @('Rockstar', @('Program Files\Rockstar Games', 'Rockstar Games')))) {
        foreach ($g in @(Juegos-Carpetas $par[1])) { Agregar $par[0] ([IO.Path]::GetFileName($g)) ([IO.Path]::GetFileName($g)) $g @() '' '' '' }
    }

    # Minecraft Java: si alguna cuenta de la PC tiene la carpeta .minecraft, el juego corre como javaw
    try {
        $hayMc = $false
        foreach ($u in @([IO.Directory]::GetDirectories([IO.Path]::Combine($env:SystemDrive + '\', 'Users')))) {
            if ([IO.Directory]::Exists([IO.Path]::Combine($u, 'AppData\Roaming\.minecraft'))) { $hayMc = $true; break }
        }
        if ($hayMc) { Agregar 'Minecraft' 'java' 'Minecraft Java' '' @() '' 'javaw.exe' '' }
    } catch { }

    try {
        if (-not [IO.Directory]::Exists($dirC)) { [void][IO.Directory]::CreateDirectory($dirC) }
        [IO.File]::WriteAllLines($fc, $nuevaC.ToArray(), (New-Object Text.UTF8Encoding($false)))
    } catch { }
    $res | Sort-Object Nombre
}
# <<< XUCA-JUEGOS

# >>> XUCA-LISTAS (la app copia todo lo que esta entre estas dos marcas: las listas de juegos las usan la app y la tarea BrioJuegos)
# listas_app.txt: una lista de juegos por opcion (pri= prioridad alta, afi= afinidad, qos= prioridad de red), la del Modo foco (foco=),
# la de pantalla completa (fso=), los programas de fondo de la afinidad (fondo=) y los juegos instalados que ya se vieron (detectados=).
# Una lista que no esta = nunca se eligio: van todos los juegos que se detectan (el Modo foco, cualquier juego a pantalla completa).
# "juegos=" lleva los de pri, afi y qos juntos: lo lee el DNS automatico (no cambia el DNS con un juego abierto). Hasta v1.0.16 era
# la unica lista, compartida por las tres.
$ListasArchivo = Join-Path (Join-Path $env:ProgramData 'Brio') 'listas_app.txt'
$ListasJuegos = @('pri', 'afi', 'qos')

# "Juego.EXE", ' "cs2" ' -> "juego", "cs2"
function Normalizar-Procesos([string]$txt) {
    return @(($txt -split ',') | ForEach-Object { ($_.Trim().Trim('"').Trim() -replace '(?i)\.exe$', '').ToLower() } |
        Where-Object { $_ -and ($_ -match '^[^\\/:*?"<>|=;,\[\]]{1,100}$') -and ($_ -notmatch '^[. ]+$') } | Select-Object -Unique)
}
# Un renglon de listas_app.txt ($null si no esta)
function Listas-Renglon([string]$clave) {
    $v = $null
    if (Test-Path -LiteralPath $ListasArchivo) {
        foreach ($lin in @(Get-Content -LiteralPath $ListasArchivo -ErrorAction SilentlyContinue)) { if ($lin.StartsWith($clave + '=')) { $v = @(Normalizar-Procesos $lin.Substring($clave.Length + 1)) } }
    }
    return , $v
}
# Juegos instalados que ya se vieron alguna vez (los nuevos se suman solos a tus listas)
function Leer-Vistos { $v = Listas-Renglon 'detectados'; if ($null -eq $v) { $v = @() }; return , $v }
# Juegos elegidos para "Juegos en pantalla completa y en ventana" ($null = nunca elegiste: van todos los que se detectan)
function Leer-Lista-Fso { return , (Listas-Renglon 'fso') }

# Lo guardado, tal cual: @{ pri; afi; qos; fondo; foco; fso } ($null = nunca se eligio). Mientras ninguna de las tres tenga su
# lista, arrancan con la compartida de antes (juegos=).
function Listas-Leer {
    $r = @{ pri = $null; afi = $null; qos = $null; juegos = $null; fondo = $null; foco = $null; fso = $null }
    if (Test-Path -LiteralPath $ListasArchivo) {
        foreach ($lin in @(Get-Content -LiteralPath $ListasArchivo -ErrorAction SilentlyContinue)) {
            $i = $lin.IndexOf('='); if ($i -lt 1) { continue }
            $k = $lin.Substring(0, $i)
            if ($r.ContainsKey($k)) { $r[$k] = @(Normalizar-Procesos $lin.Substring($i + 1)) }
        }
    }
    if (($null -eq $r.pri) -and ($null -eq $r.afi) -and ($null -eq $r.qos) -and ($null -ne $r.juegos)) { foreach ($k in $ListasJuegos) { $r[$k] = @($r.juegos) } }
    $r.Remove('juegos')
    return $r
}

# Todos los juegos de las tres listas juntos (las que nunca se eligieron no suman: ahi van todos los detectados)
function Juegos-DeTodas($L) {
    $t = @(foreach ($k in $ListasJuegos) { @($L[$k]) })
    return @($t | Where-Object { $_ } | Select-Object -Unique)
}

# Guarda las listas de $L, como las devuelve Listas-Leer ($null = nunca elegida, no se escribe).
# $vistos = juegos instalados ya vistos ($null = deja los que habia). Modo foco vacio = sin lista: cualquier juego a pantalla completa.
# La lista de pantalla completa (fso=) se conserva siempre: la cambia solo Guardar-Lista-Fso.
function Guardar-Listas($L, $vistos = $null) {
    if ($null -eq $vistos) { $vistos = Leer-Vistos }
    $fso = Leer-Lista-Fso
    $dirL = Split-Path -Parent $ListasArchivo
    if (-not (Test-Path -LiteralPath $dirL)) { New-Item -ItemType Directory -Path $dirL -Force | Out-Null }
    # Ojo: PowerShell no distingue mayusculas, asi que los renglones no pueden ir en $l (seria el mismo $L)
    $lin = @()
    foreach ($k in $ListasJuegos) { if ($null -ne $L[$k]) { $lin += ($k + '=' + (@($L[$k]) -join ',')) } }
    if ($lin.Count -gt 0) { $lin += ('juegos=' + ((Juegos-DeTodas $L) -join ',')) }
    if ($null -ne $L.fondo) { $lin += ('fondo=' + (@($L.fondo) -join ',')) }
    $f = @($L.foco | Where-Object { $_ })
    if ($f.Count -gt 0) { $lin += ('foco=' + ($f -join ',')) }
    if ($null -ne $fso) { $lin += ('fso=' + (@($fso) -join ',')) }
    if (@($vistos).Count -gt 0) { $lin += ('detectados=' + (@($vistos | Select-Object -Unique) -join ',')) }
    Set-Content -LiteralPath $ListasArchivo -Value $lin -Encoding ASCII
}
function Guardar-Lista-Fso($sel) {
    $dirL = Split-Path -Parent $ListasArchivo
    if (-not (Test-Path -LiteralPath $dirL)) { New-Item -ItemType Directory -Path $dirL -Force | Out-Null }
    $lin = @()
    if (Test-Path -LiteralPath $ListasArchivo) { $lin = @(Get-Content -LiteralPath $ListasArchivo -ErrorAction SilentlyContinue | Where-Object { -not $_.StartsWith('fso=') }) }
    $lin += ('fso=' + (@($sel | Where-Object { $_ }) -join ','))
    Set-Content -LiteralPath $ListasArchivo -Value $lin -Encoding ASCII
}

# Juegos instalados ($det) que no se habian visto nunca: se suman a cada lista elegida (prioridad alta, afinidad, prioridad de red,
# Modo foco y pantalla completa) y quedan como vistos. Los que ya se vieron y sacaste de una lista no vuelven.
# Devuelve @{ Nuevos = los juegos nuevos; En = a que listas entro cada uno }. Guarda solo si hubo alguno.
function Listas-SumarNuevos($L, [string[]]$det) {
    $vistos = Leer-Vistos
    $nuevos = @($det | Where-Object { $_ -and ($vistos -notcontains $_) } | Select-Object -Unique)
    $en = @{}
    if ($nuevos.Count -eq 0) { return @{ Nuevos = @(); En = $en } }
    foreach ($k in @($ListasJuegos + 'foco', 'fso')) {
        if ($null -eq $L[$k]) { continue }
        $suma = @($nuevos | Where-Object { $L[$k] -notcontains $_ })
        if ($suma.Count -eq 0) { continue }
        $L[$k] = @(@($L[$k]) + $suma); $en[$k] = $suma
    }
    Guardar-Listas $L (@($vistos) + $nuevos)
    if ($en.ContainsKey('fso')) { Guardar-Lista-Fso $L.fso }
    return @{ Nuevos = $nuevos; En = $en }
}
# <<< XUCA-LISTAS

# ---------- Juegos nuevos con Brio cerrado (tarea BrioJuegos) ----------
# Prioridad alta, afinidad, prioridad de red, pantalla completa y Modo foco usan listas de juegos. Mientras alguna este activa, una
# tarea de Windows corre Juegos-Auto al iniciar sesion y cada 30 minutos, sin ventana: si instalaste un juego, lo suma a tus listas y
# vuelve a aplicar las opciones activas con la lista nueva. Con un juego abierto no toca nada: lo hace en la vuelta siguiente.
# Corre con copias de Comun.ps1 y Gaming.ps1 en ProgramData\Brio\juegos, que solo pueden cambiar los administradores: la tarea corre
# como administrador, y los scripts de la carpeta de Brio los puede cambiar cualquier programa tuyo sin pedir permiso.
$JuegosAutoTarea = 'BrioJuegos'
$JuegosAutoScript = @'
# BrioJuegos v1 (la app mira esta linea: si cambia como funciona el script, subir el numero aca y en el chequeo de Brio.ps1)
$ErrorActionPreference = 'SilentlyContinue'
$d = Join-Path (Join-Path $env:ProgramData 'Brio') 'juegos'
. ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $d 'Comun.ps1'))))
. ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $d 'Gaming.ps1'))))
Juegos-Auto $d
'@

# Opciones con lista de juegos que estan activas. El Modo foco cuenta solo si tiene lista: sin lista actua con cualquier juego.
function Juegos-Auto-Activas {
    $a = @()
    $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    foreach ($k in @(Get-ChildItem -LiteralPath $ifeo -ErrorAction SilentlyContinue)) {
        if ((Get-ItemProperty -LiteralPath ($k.PSPath + '\PerfOptions') -ErrorAction SilentlyContinue).BrioPrioridad -eq 1) { $a += 'pri'; break }
    }
    if (@(Get-NetQosPolicy -PolicyStore localhost -ErrorAction SilentlyContinue | Where-Object { ([string]$_.Name) -like 'Brio *' }).Count -gt 0) { $a += 'qos' }
    $fl = @(Fondo-Lista)
    if ($fl -contains 'afinidad') { $a += 'afi' }
    if (($fl -contains 'foco') -and ($null -ne (Listas-Leer).foco)) { $a += 'foc' }
    if (Test-Path -LiteralPath (Join-Path (Join-Path $env:ProgramData 'Brio') 'fso.txt')) { $a += 'fso' }
    return $a
}

# Pone la tarea BrioJuegos ($prender) o la saca. Se saca solo si ya no queda ninguna opcion con lista de juegos activa.
# La llaman al final las opciones pri, afi, qos, fso y foc (al aplicar y al restaurar).
function Juegos-Auto-Tarea([bool]$prender) {
    $dir = Join-Path $env:ProgramData 'Brio'; $d = Join-Path $dir 'juegos'; $ps1 = Join-Path $d 'autojuegos.ps1'
    $tarea = Get-ScheduledTask -TaskName $JuegosAutoTarea -ErrorAction SilentlyContinue
    if (-not $prender) {
        if (@(Juegos-Auto-Activas).Count -gt 0) { Log 'OK' 'la tarea BrioJuegos queda: otra opcion con lista de juegos sigue activa'; return 5 }
        if ((-not $tarea) -and (-not (Test-Path -LiteralPath $d))) { return 5 }
        if ($tarea) { Stop-ScheduledTask -TaskName $JuegosAutoTarea -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $JuegosAutoTarea -Confirm:$false -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath $d -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath (Join-Path $dir 'autojuegos.log') -Force -ErrorAction SilentlyContinue
        if (Get-ScheduledTask -TaskName $JuegosAutoTarea -ErrorAction SilentlyContinue) { Log 'FALLO' 'la tarea BrioJuegos no se pudo borrar'; return 1 }
        Log 'OK' 'verificado: tarea BrioJuegos borrada (no queda ninguna opcion con lista de juegos)'
        return 0
    }
    # Copias de los scripts: solo las que cambiaron (cuando corre la tarea, la carpeta de origen es la de las copias)
    $origen = [string]$script:XCarpeta
    $copiar = @()
    foreach ($c in 'Comun.ps1', 'Gaming.ps1') {
        $o = Join-Path $origen $c; $x = Join-Path $d $c
        if (-not (Test-Path -LiteralPath $o)) { Log 'FALLO' ('no se encontro ' + $o + ' para la tarea BrioJuegos'); return 1 }
        if ((-not (Test-Path -LiteralPath $x)) -or ((Get-FileHash -LiteralPath $o).Hash -ne (Get-FileHash -LiteralPath $x).Hash)) { $copiar += $c }
    }
    $prim = [string](($JuegosAutoScript -split "`r?`n")[0])
    if ($tarea -and ($copiar.Count -eq 0) -and ([string](Get-Content -LiteralPath $ps1 -TotalCount 1 -ErrorAction SilentlyContinue) -eq $prim)) {
        Log 'OK' 'ya estaba: la tarea BrioJuegos ya suma tus juegos nuevos'; return 5
    }
    try {
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
        foreach ($c in $copiar) { Copy-Item -LiteralPath (Join-Path $origen $c) -Destination (Join-Path $d $c) -Force -ErrorAction Stop }
        Set-Content -LiteralPath $ps1 -Value $JuegosAutoScript -Encoding ASCII -ErrorAction Stop
    } catch { Log 'FALLO' ('no se pudieron copiar los scripts de BrioJuegos: ' + $_.Exception.Message); return 1 }
    # Las copias heredan los permisos de la carpeta: solo administradores y SYSTEM pueden cambiarlas
    Proteger-Carpeta $dir
    $yo = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    try {
        $acc = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "' + $ps1 + '"')
        $t1 = New-ScheduledTaskTrigger -AtLogOn -User $yo
        $t1.Delay = 'PT2M'
        $t2 = New-ScheduledTaskTrigger -Once -At ((Get-Date).AddMinutes(30)) -RepetitionInterval (New-TimeSpan -Minutes 30)
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 15) -Priority 7
        # S4U: corre sin ninguna ventana mientras usas la PC. Si Windows no lo deja con tu cuenta, corre en tu sesion con la ventana oculta
        try {
            $pri = New-ScheduledTaskPrincipal -UserId $yo -LogonType S4U -RunLevel Highest
            Register-ScheduledTask -TaskName $JuegosAutoTarea -Action $acc -Trigger @($t1, $t2) -Principal $pri -Settings $set -Force -ErrorAction Stop | Out-Null
        } catch {
            Log 'INFO' ('BrioJuegos sin S4U (' + ($_.Exception.Message -replace '\s+', ' ') + '): corre en tu sesion')
            $pri = New-ScheduledTaskPrincipal -UserId $yo -LogonType Interactive -RunLevel Highest
            Register-ScheduledTask -TaskName $JuegosAutoTarea -Action $acc -Trigger @($t1, $t2) -Principal $pri -Settings $set -Force -ErrorAction Stop | Out-Null
        }
    } catch { Log 'FALLO' ('no se pudo crear la tarea BrioJuegos: ' + $_.Exception.Message); return 1 }
    if (Get-ScheduledTask -TaskName $JuegosAutoTarea -ErrorAction SilentlyContinue) {
        Log 'OK' 'verificado: tarea BrioJuegos lista (los juegos que instales se suman solos a tus listas, con Brio cerrado)'
        return 0
    }
    Log 'FALLO' 'la tarea BrioJuegos no quedo creada'; return 1
}

# Lo que corre la tarea BrioJuegos. $carpeta = donde estan las copias de los scripts (ahi quedan tambien sus logs).
function Juegos-Auto([string]$carpeta) {
    $log = Join-Path (Join-Path $env:ProgramData 'Brio') 'autojuegos.log'
    $anotar = {
        param([string]$t)
        try {
            if ((Test-Path -LiteralPath $log) -and ((Get-Item -LiteralPath $log).Length -gt 100KB)) { Remove-Item -LiteralPath $log -Force }
            Add-Content -LiteralPath $log -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $t)
        } catch { }
    }
    $det = @(Juegos-Detectados | ForEach-Object { ([string]$_.Proc).ToLower() } | Where-Object { $_ } | Select-Object -Unique)
    $vistos = Leer-Vistos
    $nuevos = @($det | Where-Object { $vistos -notcontains $_ })
    if ($nuevos.Count -eq 0) { return }
    $L = Listas-Leer
    # Con un juego abierto no se toca nada (se vuelve a aplicar la afinidad y eso reinicia BrioFondo): queda para la vuelta siguiente
    $abiertos = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_.ProcessName).ToLower() })
    $mios = @(@($det) + @(Juegos-DeTodas $L) + @($L.foco) + @($L.fso) | Where-Object { $_ } | Select-Object -Unique)
    $abierto = @($mios | Where-Object { $abiertos -contains $_ } | Select-Object -First 1)
    if ($abierto.Count -gt 0) { & $anotar ('Juegos nuevos: ' + ($nuevos -join ', ') + '. Hay un juego abierto (' + $abierto[0] + '): queda para la vuelta siguiente.'); return }
    [void](Listas-SumarNuevos $L $det)
    & $anotar ('Juegos nuevos sumados a tus listas: ' + ($nuevos -join ', '))
    # Se vuelven a aplicar las opciones activas, cada una con su lista
    $act = @(Juegos-Auto-Activas)
    # Igual que en la app: la lista que nunca elegiste lleva los juegos conocidos del catalogo y todos los que se detectan
    $catJ = @(($afiJuegosCat -split ';') | ForEach-Object { $i = $_.IndexOf('='); if ($i -gt 0) { $_.Substring(0, $i) -split '\|' } } | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
    $de = { param($lista) if ($null -eq $lista) { @(@($catJ) + @($det) | Select-Object -Unique) } else { @($lista | Where-Object { $_ }) } }
    $v = @{}
    if ($act -contains 'pri') { $j = @(& $de $L.pri); if ($j.Count -gt 0) { $v['XR_pri'] = 'S'; $v['PRIOJ'] = ($j -join ','); $v['PRIOSYNC'] = '1' } }
    if ($act -contains 'qos') { $j = @(& $de $L.qos); if ($j.Count -gt 0) { $v['XR_qos'] = 'S'; $v['QOSJ'] = ($j -join ',') } }
    if ($act -contains 'afi') {
        $j = @(& $de $L.afi)
        if ($j.Count -gt 0) {
            $v['XR_afi'] = 'S'; $v['AFIAPP'] = '1'; $v['AFIJ'] = ($j -join ',')
            $fon = $(if ($null -eq $L.fondo) { @(($afiFondoCat -split ';') | ForEach-Object { $i = $_.IndexOf('='); if ($i -gt 0) { $_.Substring(0, $i) -split '\|' } } | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ }) } else { @($L.fondo) })
            if (@($fon).Count -gt 0) { $v['AFIF'] = (@($fon) -join ',') }
        }
    }
    if ($act -contains 'fso') { $v['XR_fso'] = 'S'; if ($null -ne $L.fso) { $v['FSOSEL'] = '1'; $v['FSOJ'] = (@($L.fso) -join ',') } }
    $ids = @($v.Keys | Where-Object { $_ -like 'XR_*' } | ForEach-Object { $_.Substring(3) })
    if ($ids.Count -eq 0) { return }
    foreach ($k in @($v.Keys)) { [Environment]::SetEnvironmentVariable($k, [string]$v[$k]) }
    Correr-Gaming '' $carpeta
    & $anotar ('Aplicado de nuevo con tus listas: ' + ($ids -join ', ') + ' (el detalle esta en ' + (Join-Path $carpeta 'logs') + ')')
}

# Juegos detectados (una vez por corrida) y la lista para elegir: nombre (plataforma) y abajo el proceso
function Afi-Detectados {
    if ($null -eq $global:XAfiDet) { $global:XAfiDet = @(Juegos-Detectados | Where-Object { -not (Afi-Prohibido $_.Proc) }) }
    return $global:XAfiDet
}
function Afi-DetectadosProcs { return @(Afi-Detectados | ForEach-Object { $_.Proc }) }
function Afi-Mostrar($pl) {
    Say ('  Procesador: ' + $pl.Cpu + ' - ' + $pl.Tipo) 'Cyan'
    Say ('    Juegos:           ' + (Afi-Lista $pl.Juego) + ' (' + (Afi-Hilos $pl.Juego) + ' hilos)') 'Cyan'
    if ($pl.Liviano -ne $pl.Juego) { Say ('    Juegos livianos:  ' + (Afi-Lista $pl.Liviano) + ' (' + (Afi-Hilos $pl.Liviano) + ' hilos) - ' + ($afiLivianos -join ', ')) 'Cyan' }
    Say ('    Fondo:            ' + (Afi-Lista $pl.Fondo) + ' (' + (Afi-Hilos $pl.Fondo) + ' hilos), solo mientras jugas') 'Cyan'
}

# >>> XUCA-SPEC (la app copia todo lo que esta entre estas dos marcas para saber si la opcion de Spectre sirve en esta PC)
# Protecciones contra Spectre (variante 2) y Meltdown que Windows tiene activas ahora. Se leen del kernel con
# NtQuerySystemInformation, igual que el modulo SpeculationControl de Microsoft:
#   clase 196 (KVA shadow, contra Meltdown): bit 0x01 = activa
#   clase 201 (control de especulacion): bit 0x01 = proteccion contra Spectre variante 2 (BTI) activa
# Devuelve @{ Meltdown; Spectre; Activas } o $null si no se pudo leer.
function Spec-Activas {
    try {
        if (-not ('XucaSpec' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class XucaSpec {
    [DllImport("ntdll.dll")]
    static extern int NtQuerySystemInformation(int clase, byte[] info, int largo, out int devuelto);
    public static long Leer(int clase) {
        byte[] b = new byte[64];
        int r;
        int st = NtQuerySystemInformation(clase, b, b.Length, out r);
        if (st != 0) { b = new byte[4]; st = NtQuerySystemInformation(clase, b, b.Length, out r); }
        if (st != 0) return -1;
        return (long)BitConverter.ToUInt32(b, 0);
    }
}
'@
        }
        $kva = [XucaSpec]::Leer(196)
        $scf = [XucaSpec]::Leer(201)
        if (($kva -lt 0) -and ($scf -lt 0)) { return $null }
        $m = ($kva -ge 0) -and (($kva -band 1) -ne 0)
        $s = ($scf -ge 0) -and (($scf -band 1) -ne 0)
        return @{ Meltdown = $m; Spectre = $s; Activas = ($m -or $s) }
    } catch { return $null }
}
# <<< XUCA-SPEC

# ------------------------------------------------------------
# Apps de la Store: se borran para todos los usuarios y se desprovisionan (asi no vuelven en usuarios nuevos ni con
# actualizaciones de Windows). Devuelve 0 = borradas, 1 = alguna quedo, 5 = no habia ninguna.
# ------------------------------------------------------------
function Appx-Quitar([string[]]$nombres) {
    $code = 5
    $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    foreach ($n in $nombres) {
        $pk = @(Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | Where-Object { -not $_.NonRemovable })
        $pv = @($prov | Where-Object { $_.DisplayName -like $n })
        if (($pk.Count -eq 0) -and ($pv.Count -eq 0)) { Log 'OK' ('ya estaba: ' + $n + ' no esta instalada'); continue }
        if ($code -eq 5) { $code = 0 }
        foreach ($p in $pk) {
            try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop }
            catch { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { } }
        }
        foreach ($p in $pv) { try { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null } catch { } }
        $quedan = @(Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | Where-Object { -not $_.NonRemovable }).Count
        $quedanP = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like $n }).Count
        if (($quedan -eq 0) -and ($quedanP -eq 0)) { Log 'OK' ('verificado: ' + $n + ' borrada y desprovisionada') }
        else { Log 'FALLO' ($n + ' sigue instalada (' + $quedan + ') o provisionada (' + $quedanP + ')'); $code = 1 }
    }
    return $code
}

# "Nombre=IdDeLaStore": instala con winget (fuente msstore) lo que falte y verifica. 0 = instaladas, 1 = alguna falta, 5 = ya estaban.
function Appx-Poner([string[]]$pares) {
    $code = 5
    $wg = [bool](Get-Command winget -ErrorAction SilentlyContinue)
    foreach ($par in $pares) {
        $n, $id = $par -split '='
        if (@(Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue).Count -gt 0) { Log 'OK' ('ya estaba: ' + $n + ' esta instalada'); continue }
        if ($code -eq 5) { $code = 0 }
        if ($wg) {
            Say ('  Instalando ' + $n + ' con winget...')
            & winget install --id $id --source msstore --accept-package-agreements --accept-source-agreements | Out-Null
            Log 'INFO' ('winget install ' + $n + ' (' + $id + ') termino con codigo ' + $LASTEXITCODE)
        } else { Log 'FALLO' 'winget no esta disponible en esta PC' }
        if (@(Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue).Count -gt 0) { Log 'OK' ('verificado: ' + $n + ' esta instalada') }
        else { Log 'FALLO' ($n + ' no quedo instalada: instalala desde la Microsoft Store (id ' + $id + ')'); $code = 1 }
    }
    return $code
}

# ------------------------------------------------------------
# Acciones: lo que antes hacia la parte de PowerShell del .bat (una por cada ACT).
# Devuelven 0 = hecho, 1 = fallo, 2 = no aplica en esta PC, 5 = ya estaba, 6 = queda un paso para despues, 10 = caso especial.
# $XDato: los valores para SPI (mouse) y DX (graficos), y en PWR_OFF/PWR_ON el grupo (usb, pcie o disco).
# ------------------------------------------------------------
function Prog-Usuario-On([string]$tn, [string]$cs, [string]$cuando) {
    $dir = Join-Path $env:ProgramData 'Brio'; $exe = Join-Path $dir ($tn + '.exe')
    Proteger-Carpeta $dir
    $yo = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $t = Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue
    if ($t -and ($t.State -eq 'Running') -and (Test-Path $exe) -and (Ver-Igual $exe $cs)) { Log 'OK' ('ya estaba: ' + $cuando + ' corriendo'); return 5 }
    if ($t) { Stop-ScheduledTask -TaskName $tn; Unregister-ScheduledTask -TaskName $tn -Confirm:$false }
    Get-Process -Name $tn -ErrorAction SilentlyContinue | Stop-Process -Force
    Esperar-Cierre $tn
    if ((-not (Test-Path $exe)) -or (-not (Ver-Igual $exe $cs))) {
        Remove-Item -LiteralPath $exe, ($exe + '.ver') -Force -ErrorAction SilentlyContinue
        try { Add-Type -TypeDefinition $cs -Language CSharp -OutputAssembly $exe -OutputType WindowsApplication } catch { Log 'FALLO' ('Compilar ' + $tn + ': ' + $_.Exception.Message); return 1 }
    }
    if (-not (Test-Path $exe)) { return 1 }
    $acc = New-ScheduledTaskAction -Execute $exe; $trg = New-ScheduledTaskTrigger -AtLogOn -User $yo
    $pri = New-ScheduledTaskPrincipal -UserId $yo -LogonType Interactive -RunLevel Highest
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero)
    Register-ScheduledTask -TaskName $tn -Action $acc -Trigger $trg -Principal $pri -Settings $set -Force | Out-Null
    Start-ScheduledTask -TaskName $tn
    if (Esperar-Tarea $tn) { Ver-Guardar $exe $cs; Log 'OK' ('verificado: ' + $cuando + ' corriendo'); return 0 }
    Log 'FALLO' ('la tarea ' + $tn + ' no quedo corriendo'); return 1
}
function Prog-Usuario-Off([string]$tn, [string]$cuando) {
    $exe = Join-Path (Join-Path $env:ProgramData 'Brio') ($tn + '.exe')
    $t = Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue
    $p = Get-Process -Name $tn -ErrorAction SilentlyContinue
    if ((-not $t) -and (-not $p) -and (-not (Test-Path $exe))) { Log 'OK' ('ya estaba: sin ' + $cuando); return 5 }
    if ($t) { Stop-ScheduledTask -TaskName $tn; Unregister-ScheduledTask -TaskName $tn -Confirm:$false }
    # Al cerrar el programa Windows saca su gancho del teclado solo: no queda ninguna tecla bloqueada
    Get-Process -Name $tn -ErrorAction SilentlyContinue | Stop-Process -Force
    Esperar-Cierre $tn
    Remove-Item -LiteralPath $exe, ($exe + '.ver') -Force -ErrorAction SilentlyContinue
    if ((Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue) -or (Get-Process -Name $tn -ErrorAction SilentlyContinue)) { Log 'FALLO' ($cuando + ' no se pudo borrar del todo'); return 1 }
    Log 'OK' ('verificado: ' + $cuando + ' borrado'); return 0
}

# --- BrioFondo: el unico programa de Brio en segundo plano (el codigo esta en el bloque XUCA-PROGRAMAS) ---
# fondo.txt dice que partes corre. Cada opcion suma o saca la suya y BrioFondo se reinicia para tomarla; sin partes, se borra.
# Los programas sueltos de versiones anteriores (BrioTimer, BrioRAM...) se borran al aplicar o restaurar su opcion.
$FondoTarea = 'BrioFondo'
# Para el aviso (notificacion) y para ver si corre un antitrampas (FACEIT es un servicio)
$FondoRefs = @('System.Windows.Forms', 'System.Drawing', 'System.ServiceProcess')
$FondoSuelto = @{ timer = 'BrioTimer'; ram = 'BrioRAM'; afinidad = 'BrioAfinidad'; teclado = 'BrioTeclado'; foco = 'BrioFoco'; puntero = 'BrioPuntero' }
function Fondo-Lista {
    $f = Join-Path (Join-Path $env:ProgramData 'Brio') 'fondo.txt'
    if (-not (Test-Path -LiteralPath $f)) { return }
    # Sale de a uno por el pipeline: quien la usa la junta con @(Fondo-Lista)
    @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue) | ForEach-Object { $_.Trim() } | Where-Object { $FondoModulos.Contains($_) } | Select-Object -Unique
}
function Fondo-Guardar([string[]]$l) {
    $f = Join-Path (Join-Path $env:ProgramData 'Brio') 'fondo.txt'
    Set-Content -LiteralPath $f -Value @(@($FondoModulos.Keys) | Where-Object { $l -contains $_ }) -Encoding ASCII
}
# Borra el programa suelto que puso una version anterior de Brio. Devuelve $true si habia algo
function Quitar-Suelto([string]$tn) {
    $exe = Join-Path (Join-Path $env:ProgramData 'Brio') ($tn + '.exe')
    $t = Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue
    if ((-not $t) -and (-not (Get-Process -Name $tn -ErrorAction SilentlyContinue)) -and (-not (Test-Path -LiteralPath $exe))) { return $false }
    if ($t) { Stop-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $tn -Confirm:$false -ErrorAction SilentlyContinue }
    Get-Process -Name $tn -ErrorAction SilentlyContinue | Stop-Process -Force
    Esperar-Cierre $tn
    Remove-Item -LiteralPath $exe, ($exe + '.ver') -Force -ErrorAction SilentlyContinue
    if ((Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue) -or (Get-Process -Name $tn -ErrorAction SilentlyContinue)) { Log 'ATENCION' ('no se pudo borrar del todo el programa suelto ' + $tn) }
    else { Log 'OK' ('el programa suelto ' + $tn + ' (de una version anterior) se borro: ahora es parte de BrioFondo') }
    return $true
}
# Cierra BrioFondo y lo vuelve a abrir con lo que diga fondo.txt (lo compila de nuevo si el codigo cambio)
# Para BrioFondo avisando que fue Brio (asi no lo toma como cerrado desde afuera) y deshabilita la tarea para que la repeticion de cada minuto no lo abra en el medio
function Fondo-Parar {
    $est = Join-Path (Join-Path $env:ProgramData 'Brio') 'fondo_estado.txt'
    if (Test-Path -LiteralPath $est) { Add-Content -LiteralPath $est -Value 'parado=1' -ErrorAction SilentlyContinue }
    if (Get-ScheduledTask -TaskName $FondoTarea -ErrorAction SilentlyContinue) { Disable-ScheduledTask -TaskName $FondoTarea -ErrorAction SilentlyContinue | Out-Null; Stop-ScheduledTask -TaskName $FondoTarea -ErrorAction SilentlyContinue }
    Get-Process -Name 'BrioFondo' -ErrorAction SilentlyContinue | Stop-Process -Force
    Esperar-Cierre 'BrioFondo'
}
function Fondo-Arrancar {
    $dir = Join-Path $env:ProgramData 'Brio'; $exe = Join-Path $dir 'BrioFondo.exe'
    Proteger-Carpeta $dir
    Fondo-Parar
    if ((-not (Test-Path $exe)) -or (-not (Ver-Igual $exe $CodFondo))) {
        Remove-Item -LiteralPath $exe, ($exe + '.ver') -Force -ErrorAction SilentlyContinue
        try { Add-Type -TypeDefinition $CodFondo -Language CSharp -OutputAssembly $exe -OutputType WindowsApplication -ReferencedAssemblies $FondoRefs } catch { Log 'FALLO' ('Compilar BrioFondo: ' + $_.Exception.Message); return 1 }
    }
    if (-not (Test-Path $exe)) { Log 'FALLO' 'no se pudo crear BrioFondo.exe'; return 1 }
    $yo = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    # Al iniciar sesion, y una vez por minuto: si ya esta corriendo no pasa nada (IgnoreNew); si se cerro, lo vuelve a abrir
    $acc = New-ScheduledTaskAction -Execute $exe
    $trg = @((New-ScheduledTaskTrigger -AtLogOn -User $yo), (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1)))
    $pri = New-ScheduledTaskPrincipal -UserId $yo -LogonType Interactive -RunLevel Highest
    # Si no arranca por un error, Windows lo reintenta al minuto (hasta 5 veces)
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 5 -RestartInterval (New-TimeSpan -Minutes 1)
    Register-ScheduledTask -TaskName $FondoTarea -Action $acc -Trigger $trg -Principal $pri -Settings $set -Force | Out-Null
    Start-ScheduledTask -TaskName $FondoTarea
    if (Esperar-Tarea $FondoTarea) { Ver-Guardar $exe $CodFondo; return 0 }
    Log 'FALLO' 'la tarea BrioFondo no quedo corriendo'; return 1
}
# Suma una parte a BrioFondo. $forzar: reiniciarlo aunque ya la tenga (la parte cambio su lista, como la afinidad)
function Fondo-On([string]$mod, [string]$cuando, [bool]$forzar = $false) {
    $dir = Join-Path $env:ProgramData 'Brio'; $exe = Join-Path $dir 'BrioFondo.exe'
    if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }
    Proteger-Carpeta $dir
    $suelto = Quitar-Suelto $FondoSuelto[$mod]
    # Marca de que venia de un programa de una version muy vieja (la deja Brio.ps1 al borrarlo): ya queda puesta
    Remove-Item -LiteralPath (Join-Path $dir ('pasar_' + $mod + '.txt')) -Force -ErrorAction SilentlyContinue
    $l = @(Fondo-Lista)
    $t = Get-ScheduledTask -TaskName $FondoTarea -ErrorAction SilentlyContinue
    if ((-not $forzar) -and (-not $suelto) -and ($l -contains $mod) -and $t -and ($t.State -eq 'Running') -and (Test-Path $exe) -and (Ver-Igual $exe $CodFondo)) {
        Log 'OK' ('ya estaba: ' + $cuando + ' corriendo en BrioFondo'); return 5
    }
    if ($l -notcontains $mod) { Fondo-Guardar (@($l) + $mod) }
    $r = Fondo-Arrancar
    if ($r -eq 0) { Log 'OK' ('verificado: ' + $cuando + ' corriendo en BrioFondo (partes: ' + (@(Fondo-Lista) -join ', ') + ')') }
    return $r
}
# Saca una parte de BrioFondo. Si era la ultima, BrioFondo se borra entero
function Fondo-Off([string]$mod, [string]$cuando) {
    $dir = Join-Path $env:ProgramData 'Brio'; $exe = Join-Path $dir 'BrioFondo.exe'
    $suelto = Quitar-Suelto $FondoSuelto[$mod]
    Remove-Item -LiteralPath (Join-Path $dir ('pasar_' + $mod + '.txt')) -Force -ErrorAction SilentlyContinue
    $l = @(Fondo-Lista)
    if ($l -notcontains $mod) {
        if ($suelto) { Log 'OK' ('verificado: ' + $cuando + ' borrado'); return 0 }
        Log 'OK' ('ya estaba: sin ' + $cuando); return 5
    }
    $resto = @($l | Where-Object { $_ -ne $mod })
    if ($resto.Count -gt 0) {
        Fondo-Guardar $resto
        $r = Fondo-Arrancar
        if ($r -ge 1) { return $r }
        Log 'OK' ('verificado: ' + $cuando + ' borrado (BrioFondo sigue con: ' + ($resto -join ', ') + ')'); return 0
    }
    Fondo-Parar
    Unregister-ScheduledTask -TaskName $FondoTarea -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $exe, ($exe + '.ver'), (Join-Path $dir 'fondo.txt'), (Join-Path $dir 'fondo.log'), (Join-Path $dir 'fondo_estado.txt'), (Join-Path $dir 'avisos_antitrampas.txt'), (Join-Path $dir 'fondo_actividad.txt'), (Join-Path $dir 'fondo_aviso.txt') -Force -ErrorAction SilentlyContinue
    if ((Get-ScheduledTask -TaskName $FondoTarea -ErrorAction SilentlyContinue) -or (Get-Process -Name 'BrioFondo' -ErrorAction SilentlyContinue)) { Log 'FALLO' ($cuando + ' no se pudo borrar del todo'); return 1 }
    Log 'OK' ('verificado: ' + $cuando + ' borrado (no quedo nada mas en segundo plano: BrioFondo se borro)'); return 0
}

# Velocidad del puntero fija (parte de BrioFondo): guarda lo que tenias, apaga la aceleracion y deja corriendo el programa que ajusta la velocidad al cambiar de resolucion
function Puntero-Cfg {
    $cfg = Join-Path (Join-Path $env:ProgramData 'Brio') 'puntero.cfg'; $v = @{}
    if (Test-Path -LiteralPath $cfg) { foreach ($l in @(Get-Content -LiteralPath $cfg -ErrorAction SilentlyContinue)) { if ($l -match '^(\w+)=(\d+)\s*$') { $v[$Matches[1]] = [int]$Matches[2] } } }
    return $v
}
function Puntero-On([int]$base) {
    if (($base -lt 1) -or ($base -gt 20)) { $base = 10 }
    $dir = Join-Path $env:ProgramData 'Brio'; $cfg = Join-Path $dir 'puntero.cfg'
    Proteger-Carpeta $dir
    $v = Puntero-Cfg
    $mk = 'HKCU:\Control Panel\Mouse'
    $leer = { param($n, $d) $x = (Get-ItemProperty -Path $mk -Name $n -ErrorAction SilentlyContinue).$n; if ($x -match '^\d+$') { [int]$x } else { $d } }
    # Lo que tenias antes se guarda una sola vez: si volves a aplicar con otra base no se pierde
    $orig = $(if ($v.ContainsKey('orig')) { $v.orig } else { & $leer 'MouseSensitivity' 10 })
    $vel = $(if ($v.ContainsKey('origvel')) { $v.origvel } else { & $leer 'MouseSpeed' 0 })
    $t1 = $(if ($v.ContainsKey('origt1')) { $v.origt1 } else { & $leer 'MouseThreshold1' 0 })
    $t2 = $(if ($v.ContainsKey('origt2')) { $v.origt2 } else { & $leer 'MouseThreshold2' 0 })
    # La compensacion asume una curva lineal: sin aceleracion (igual que Mouse competitivo, pero sin tocar la velocidad)
    if ((Act 'SPI' 'M:0:0:0;U:0x0060:0;U:0x005D:0;P:0x1021:0;') -ge 1) { Log 'FALLO' 'no se pudo apagar la aceleracion del mouse'; return 1 }
    Set-Content -LiteralPath $cfg -Value @(('base=' + $base), ('orig=' + $orig), ('origvel=' + $vel), ('origt1=' + $t1), ('origt2=' + $t2)) -Encoding ASCII
    $code = Fondo-On 'puntero' 'velocidad del puntero fija'
    if ($code -ge 1) { return $code }
    # El programa anota la resolucion nativa (la mas grande del monitor principal) en el mismo archivo
    $nat = 0
    for ($i = 0; ($i -lt 16) -and ($nat -eq 0); $i++) { $nat = [int](Puntero-Cfg).ancho; if ($nat -eq 0) { Start-Sleep -Milliseconds 500 } }
    if ($nat -gt 0) { Log 'OK' ('verificado: resolucion nativa ' + $nat + ' px de ancho, velocidad base ' + $base) }
    else { Log 'FALLO' 'el programa no pudo leer la resolucion nativa del monitor'; return 1 }
    return $code
}
function Puntero-Off {
    $cfg = Join-Path (Join-Path $env:ProgramData 'Brio') 'puntero.cfg'
    $v = Puntero-Cfg
    $code = Fondo-Off 'puntero' 'velocidad del puntero fija'
    if ($code -ge 1) { return $code }
    if ($v.ContainsKey('orig')) {
        # Devuelve lo que tenias antes (el programa ya no corre, nadie lo vuelve a cambiar)
        $r = Act 'SPI' ('P:0x0071:' + $v.orig + ';M:' + [int]$v.origt1 + ':' + [int]$v.origt2 + ':' + [int]$v.origvel + ';')
        if ($r -ge 1) { Log 'FALLO' 'no se pudo devolver la velocidad del puntero'; return 1 }
        Reg-Chk 'HKCU\Control Panel\Mouse' 'MouseSensitivity' ([string]$v.orig)
        $code = 0
    }
    Remove-Item -LiteralPath $cfg -Force -ErrorAction SilentlyContinue
    return $code
}

# fsm: las dos teclas Windows apagadas con el Scancode Map del registro (lo lee el driver del teclado al arrancar). Hoy solo se restauran.
# No queda ningun programa ni gancho de teclado. El mapa que ya tengas (por ejemplo Bloq Mayus -> Ctrl) se respeta: solo se agregan o quitan estas dos entradas.
# Formato: 8 bytes en 0, cantidad de entradas + 1 (DWORD), entradas de 4 bytes (scancode nuevo y de origen, 2 bytes cada uno) y 4 bytes en 0.
$ScmClave = 'HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layout'
$ScmWin = [uint32[]]@((0xE05B * 65536), (0xE05C * 65536))   # Windows izquierda y derecha -> nada (bytes 00 00 5B E0 y 00 00 5C E0)
# Entradas del mapa como UInt32 (nuevo en los 2 bytes bajos, origen en los altos). Sin mapa: lista vacia. $null = formato que no se entiende (no se toca).
function Scm-Entradas($m) {
    if ($null -eq $m) { return , ([uint32[]]@()) }
    if ($m -isnot [byte[]]) { return $null }
    if (($m.Count -lt 16) -or (($m.Count % 4) -ne 0) -or ((12 + 4 * [int64][BitConverter]::ToUInt32($m, 8)) -ne $m.Count) -or ([BitConverter]::ToUInt32($m, $m.Count - 4) -ne 0)) { return $null }
    return , ([uint32[]]@(for ($i = 12; $i -lt ($m.Count - 4); $i += 4) { [BitConverter]::ToUInt32($m, $i) }))
}
function Scm-Armar([uint32[]]$e) {
    $b = New-Object System.Collections.Generic.List[byte]
    $b.AddRange([byte[]]::new(8)); $b.AddRange([BitConverter]::GetBytes([uint32]($e.Count + 1)))
    foreach ($x in $e) { $b.AddRange([BitConverter]::GetBytes([uint32]$x)) }
    $b.AddRange([byte[]]::new(4))
    return , $b.ToArray()
}
# Agrega las teclas Windows que falten. Si una ya esta cambiada en tu mapa (a otra tecla o a nada), se respeta y no se duplica.
function Scm-Con([uint32[]]$e) {
    $r = @($e)
    foreach ($w in $ScmWin) { if (@($r | Where-Object { [math]::Floor($_ / 65536) -eq [math]::Floor($w / 65536) }).Count -eq 0) { $r += $w } }
    return , ([uint32[]]$r)
}
function Scm-Leer {
    $k = $null
    try { $k = Reg-Abrir $ScmClave 'leer'; if ($k) { $v = $k.GetValue('Scancode Map', $null); if ($null -ne $v) { return , $v } } } catch { } finally { if ($k) { $k.Dispose() } }
    return $null
}
# Escribe el mapa (sin entradas: borra el valor) y lo verifica leyendo el registro
function Scm-Escribir([uint32[]]$n) {
    $k = $null
    try {
        $k = Reg-Abrir $ScmClave 'borrar'
        if ($n.Count -eq 0) { $k.DeleteValue('Scancode Map', $false) } else { $k.SetValue('Scancode Map', (Scm-Armar $n), [Microsoft.Win32.RegistryValueKind]::Binary) }
    } catch { Log 'FALLO' ('no se pudo escribir el Scancode Map - ' + ($_.Exception.Message -replace '\s+', ' ')); return $false } finally { if ($k) { $k.Dispose() } }
    $l = Scm-Leer
    if ($n.Count -eq 0) { $ok = ($null -eq $l); $txt = '(borrado)' } else { $txt = [BitConverter]::ToString((Scm-Armar $n)); $ok = (($l -is [byte[]]) -and ([BitConverter]::ToString($l) -eq $txt)) }
    if ($ok) { Log 'OK' ('verificado: Scancode Map = ' + $txt) } else { Log 'FALLO' ('el Scancode Map no quedo como se esperaba: ' + $txt) }
    return $ok
}
function Scm-Archivo { return (Join-Path (Join-Path $env:ProgramData 'Brio') 'scancode_orig.txt') }
function Scm-On {
    $m = Scm-Leer
    $e = Scm-Entradas $m
    if ($null -eq $e) { Log 'FALLO' 'ya hay un Scancode Map que Brio no entiende: no se toca (revisalo a mano en HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layout)'; return 1 }
    $n = Scm-Con $e
    if ($n.Count -eq $e.Count) { Log 'OK' 'ya estaba: las teclas Windows ya estan cambiadas en el Scancode Map'; return 5 }
    # Como estaba antes se anota UNA sola vez (si existia el mapa y que entradas agrego Brio): R quita solo esas
    $f = Scm-Archivo
    if (-not (Test-Path -LiteralPath $f)) {
        $dir = Split-Path -Parent $f; if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Set-Content -LiteralPath $f -Encoding ASCII -Value @(('existia=' + [int]($null -ne $m)), ('orig=' + $(if ($null -ne $m) { [BitConverter]::ToString($m) } else { '' })), ('agregadas=' + (@($n | Where-Object { $e -notcontains $_ }) -join ',')))
    }
    if ($null -ne $m) { Log 'INFO' ('Scancode Map que ya tenias (se respeta): ' + [BitConverter]::ToString($m)) }
    if (-not (Scm-Escribir $n)) { return 1 }
    return 0
}
function Scm-Off {
    $f = Scm-Archivo
    $e = Scm-Entradas (Scm-Leer)
    if ($null -eq $e) { Log 'FALLO' 'hay un Scancode Map que Brio no entiende: no se toca (revisalo a mano en HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layout)'; return 1 }
    $v = @{}; if (Test-Path -LiteralPath $f) { foreach ($l in @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue)) { if ($l -match '^(\w+)=(.*)$') { $v[$Matches[1]] = $Matches[2].Trim() } } }
    # Con lo anotado se quita solo lo que agrego Brio; sin anotar (se borro el archivo), las dos teclas Windows
    $quitar = $(if ($v.ContainsKey('agregadas')) { [uint32[]]@($v.agregadas -split ',' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [uint32]$_ }) } else { $ScmWin })
    $n = [uint32[]]@($e | Where-Object { $quitar -notcontains $_ })
    if ($n.Count -eq $e.Count) { Log 'OK' 'ya estaba: las teclas Windows no estan apagadas por Brio en el Scancode Map'; Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue; return 5 }
    if ($v.orig) { Log 'INFO' ('Scancode Map que tenias antes de Brio: ' + $v.orig) }
    if (-not (Scm-Escribir $n)) { return 1 }
    Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    return 0
}

# Escala de Windows segun la resolucion (BrioEscala): sube la escala (DPI por monitor) cuando usas una resolucion mayor que tu base, para que todo se vea del mismo tamano.
# Nunca baja de lo que ya tenias y nunca pasa del maximo que Windows ofrece para ese monitor.
$CodEscalaApi = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Mon { public uint Lo; public int Hi; public uint SrcId; public uint TgtId; public string Dev; public int W; public int X; public int Y; public int Min; public int Cur; public int Max; }
public static class Esc {
    [StructLayout(LayoutKind.Sequential)] struct LUID { public uint Lo; public int Hi; }
    [StructLayout(LayoutKind.Sequential)] struct HDR { public int type; public int size; public LUID adapterId; public uint id; }
    [StructLayout(LayoutKind.Sequential)] struct DPI_GET { public HDR h; public int minScaleRel; public int curScaleRel; public int maxScaleRel; }
    [StructLayout(LayoutKind.Sequential)] struct DPI_SET { public HDR h; public int scaleRel; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct SRCNAME { public HDR h; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string name; }
    [StructLayout(LayoutKind.Sequential)] struct PATHSRC { public LUID adapterId; public uint id; public uint modeInfoIdx; public uint statusFlags; }
    [StructLayout(LayoutKind.Sequential)] struct RATIONAL { public uint n; public uint d; }
    [StructLayout(LayoutKind.Sequential)] struct PATHTGT { public LUID adapterId; public uint id; public uint modeInfoIdx; public int outputTechnology; public int rotation; public int scaling; public RATIONAL refresh; public int scanLineOrdering; public int targetAvailable; public uint statusFlags; }
    [StructLayout(LayoutKind.Sequential)] struct PATHINFO { public PATHSRC src; public PATHTGT tgt; public uint flags; }
    [StructLayout(LayoutKind.Sequential, Size = 64)] struct MODEINFO { public int infoType; public uint id; public LUID adapterId; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public ushort dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra; public uint dmFields;
        public int dmPositionX, dmPositionY; public uint dmDisplayOrientation, dmDisplayFixedOutput;
        public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public ushort dmLogPixels; public uint dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency, dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
    }
    [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint f, out uint np, out uint nm);
    [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint f, ref uint np, [Out] PATHINFO[] p, ref uint nm, [Out] MODEINFO[] m, IntPtr t);
    [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(ref DPI_GET p);
    [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(ref SRCNAME p);
    [DllImport("user32.dll")] static extern int DisplayConfigSetDeviceInfo(ref DPI_SET p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string dev, int n, ref DEVMODE dm);
    public static readonly int[] Pasos = { 100, 125, 150, 175, 200, 225, 250, 300, 350, 400, 450, 500 };
    // Indice (en Pasos) al que corresponde la escala ancho actual / ancho base; 0 (100%) si la resolucion no supera a la base. En el empate gana el paso de abajo.
    public static int Idx(int actual, int bas) {
        if (bas <= 0 || actual <= bas) return 0;
        double t = 100.0 * actual / bas; int mejor = 0; double dif = double.MaxValue;
        for (int i = 0; i < Pasos.Length; i++) { double d = Math.Abs(Pasos[i] - t); if (d < dif - 1e-9) { dif = d; mejor = i; } }
        return mejor;
    }
    // Desplazamiento (relativo al recomendado, como lo pide Windows) a aplicar: nunca menos que lo original, nunca mas que el maximo del monitor
    public static int Rel(int actual, int bas, int orig, int rec, int max) {
        int a = Math.Max(orig, Idx(actual, bas));
        if (a > rec + max) a = rec + max;
        if (a < 0) a = 0;
        return a - rec;
    }
    static PATHINFO[] Paths() {
        uint np, nm; if (GetDisplayConfigBufferSizes(2, out np, out nm) != 0) return new PATHINFO[0];
        PATHINFO[] p = new PATHINFO[np]; MODEINFO[] m = new MODEINFO[nm];
        if (QueryDisplayConfig(2, ref np, p, ref nm, m, IntPtr.Zero) != 0) return new PATHINFO[0];
        return p;
    }
    // Monitores activos con su resolucion real (EnumDisplaySettings da pixeles reales) y los limites de escala que informa Windows
    public static List<Mon> Lista() {
        List<Mon> r = new List<Mon>();
        foreach (PATHINFO p in Paths()) {
            Mon m = new Mon(); m.Lo = p.src.adapterId.Lo; m.Hi = p.src.adapterId.Hi; m.SrcId = p.src.id; m.TgtId = p.tgt.id;
            SRCNAME sn = new SRCNAME(); sn.h.type = 1; sn.h.size = Marshal.SizeOf(typeof(SRCNAME)); sn.h.adapterId = p.src.adapterId; sn.h.id = p.src.id;
            if (DisplayConfigGetDeviceInfo(ref sn) != 0) continue;
            m.Dev = sn.name;
            DEVMODE dm = new DEVMODE(); dm.dmSize = (ushort)Marshal.SizeOf(typeof(DEVMODE));
            if (!EnumDisplaySettings(m.Dev, -1, ref dm) || dm.dmPelsWidth == 0) continue;
            m.W = (int)dm.dmPelsWidth; m.X = dm.dmPositionX; m.Y = dm.dmPositionY;
            DPI_GET q = new DPI_GET(); q.h.type = -3; q.h.size = Marshal.SizeOf(typeof(DPI_GET)); q.h.adapterId = p.src.adapterId; q.h.id = p.src.id;
            if (DisplayConfigGetDeviceInfo(ref q) != 0) continue;
            m.Min = q.minScaleRel; m.Cur = q.curScaleRel; m.Max = q.maxScaleRel;
            r.Add(m);
        }
        return r;
    }
    public static int Poner(Mon m, int rel) {
        DPI_SET q = new DPI_SET(); q.h.type = -4; q.h.size = Marshal.SizeOf(typeof(DPI_SET)); q.h.adapterId.Lo = m.Lo; q.h.adapterId.Hi = m.Hi; q.h.id = m.SrcId; q.scaleRel = rel;
        return DisplayConfigSetDeviceInfo(ref q);
    }
}
'@
$CodBrioEscala = $CodEscalaApi + @'
public class E {
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint p, IntPtr v, uint f);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    static string Dir = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "Brio");
    static string Cfg = System.IO.Path.Combine(Dir, "escala.cfg");
    static string Reg = System.IO.Path.Combine(Dir, "escala.log");
    static void Anotar(string t) {
        try {
            if (System.IO.File.Exists(Reg) && new System.IO.FileInfo(Reg).Length > 100000) System.IO.File.Delete(Reg);
            System.IO.File.AppendAllText(Reg, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + " " + t + "\r\n");
        } catch { }
    }
    static int Leer(string clave, int def) {
        try {
            foreach (string l in System.IO.File.ReadAllLines(Cfg)) {
                int i = l.IndexOf('=');
                int v;
                if (i > 0 && l.Substring(0, i).Trim() == clave && int.TryParse(l.Substring(i + 1).Trim(), out v)) return v;
            }
        } catch { }
        return def;
    }
    static void Escribir(string clave, int val) {
        try {
            List<string> ls = new List<string>();
            foreach (string l in System.IO.File.ReadAllLines(Cfg)) { int i = l.IndexOf('='); if (i > 0 && l.Substring(0, i).Trim() == clave) continue; ls.Add(l); }
            ls.Add(clave + "=" + val);
            System.IO.File.WriteAllLines(Cfg, ls.ToArray());
        } catch { }
    }
    // Un juego a pantalla completa (ventana sin borde que cubre el monitor, que no sea el escritorio): no se toca nada mientras tanto
    static bool JuegoEnPrimerPlano() {
        try {
            IntPtr h = GetForegroundWindow(); if (h == IntPtr.Zero) return false;
            RECT r; if (!GetWindowRect(h, out r)) return false;
            System.Text.StringBuilder c = new System.Text.StringBuilder(64); GetClassName(h, c, 64);
            string cl = c.ToString(); if (cl == "Progman" || cl == "WorkerW" || cl == "Shell_TrayWnd") return false;
            if ((GetWindowLong(h, -16) & 0xC00000) != 0) return false;
            return (r.R - r.L) >= 640 && (r.B - r.T) >= 480 && IgualAMonitor(r.R - r.L, r.B - r.T);
        } catch { return false; }
    }
    static bool IgualAMonitor(int w, int h) {
        foreach (Mon m in Esc.Lista()) { if (m.W == w) return true; }
        return false;
    }
    static int CursorOrig = 0;
    static int CursorAct = 0;
    static void Cursor(int pct, int pctOrig) {
        if (pctOrig <= 0) pctOrig = 100;
        if (CursorOrig == 0) CursorOrig = Leer("cur", 0);
        if (CursorOrig == 0) return;
        int t = (int)(Math.Round(CursorOrig * (double)pct / pctOrig / 8.0) * 8);
        if (t < CursorOrig) t = CursorOrig; if (t > 256) t = 256;
        if (t == CursorAct) return;
        try {
            Microsoft.Win32.Registry.SetValue("HKEY_CURRENT_USER\\Control Panel\\Cursors", "CursorBaseSize", t, Microsoft.Win32.RegistryValueKind.DWord);
            SystemParametersInfo(0x57, 0, IntPtr.Zero, 2);
            CursorAct = t; Anotar("cursor " + t);
        } catch { }
    }
    public static void Main() {
        bool unica;
        using (System.Threading.Mutex mx = new System.Threading.Mutex(true, "Local\\BrioEscala", out unica)) {
            if (!unica) return;
            Dictionary<uint, int> ancho = new Dictionary<uint, int>(), estable = new Dictionary<uint, int>(), puesto = new Dictionary<uint, int>(), fallo = new Dictionary<uint, int>();
            while (true) {
                try {
                    int bas = Leer("base", 0);
                    if (bas > 0) {
                        foreach (Mon m in Esc.Lista()) {
                            if (!ancho.ContainsKey(m.TgtId) || ancho[m.TgtId] != m.W) { ancho[m.TgtId] = m.W; estable[m.TgtId] = 0; continue; }
                            estable[m.TgtId]++;
                            // Resolucion estable unos segundos y sin juego a pantalla completa: si no, se espera
                            if (estable[m.TgtId] < 3 || JuegoEnPrimerPlano()) continue;
                            int rec = -m.Min, cur = rec + m.Cur;
                            string clave = "o" + m.TgtId;
                            int orig = Leer(clave, -1);
                            // Si alguien cambio la escala a mano, eso pasa a ser lo tuyo
                            if (orig < 0 || (puesto.ContainsKey(m.TgtId) && puesto[m.TgtId] != cur)) { orig = cur; Escribir(clave, orig); puesto.Remove(m.TgtId); }
                            int rel = Esc.Rel(m.W, bas, orig, rec, m.Max), meta = rec + rel;
                            if (meta != cur) {
                                int tope = m.W * 1000 + bas;
                                if (fallo.ContainsKey(m.TgtId) && fallo[m.TgtId] == tope) continue;
                                int rr = Esc.Poner(m, rel);
                                System.Threading.Thread.Sleep(700);
                                int nuevo = -1;
                                foreach (Mon n in Esc.Lista()) { if (n.TgtId == m.TgtId) nuevo = rec + n.Cur; }
                                if (rr == 0 && nuevo == meta) { puesto[m.TgtId] = meta; Anotar(m.Dev + " " + m.W + " px, base " + bas + ": escala " + Esc.Pasos[cur] + "% -> " + Esc.Pasos[meta] + "%"); }
                                else { Esc.Poner(m, cur - rec); fallo[m.TgtId] = tope; Anotar(m.Dev + ": no se pudo poner " + Esc.Pasos[meta] + "% (codigo " + rr + "), se vuelve a " + Esc.Pasos[cur] + "%"); }
                            } else if (cur != orig || puesto.ContainsKey(m.TgtId)) { puesto[m.TgtId] = cur; }
                            if (m.X == 0 && m.Y == 0) { int ab = rec + m.Cur; foreach (Mon n in Esc.Lista()) { if (n.TgtId == m.TgtId) ab = rec + n.Cur; } Cursor(Esc.Pasos[ab], Esc.Pasos[orig]); }
                        }
                    }
                } catch { }
                System.Threading.Thread.Sleep(2000);
            }
        }
    }
}
'@
function Escala-Cfg {
    $cfg = Join-Path (Join-Path $env:ProgramData 'Brio') 'escala.cfg'; $v = @{}
    if (Test-Path -LiteralPath $cfg) { foreach ($l in @(Get-Content -LiteralPath $cfg -ErrorAction SilentlyContinue)) { if ($l -match '^(\w+)=(-?\d+)\s*$') { $v[$Matches[1]] = [int]$Matches[2] } } }
    return $v
}
function Escala-Api { if (-not ('Esc' -as [type])) { Add-Type -TypeDefinition $CodEscalaApi -Language CSharp } }
function Escala-Cursor([int]$t) {
    Set-ItemProperty -Path 'HKCU:\Control Panel\Cursors' -Name 'CursorBaseSize' -Value $t -Type DWord
    Add-Type -Namespace Brio -Name EscSpi -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint p, IntPtr v, uint f);' -ErrorAction SilentlyContinue
    [void][Brio.EscSpi]::SystemParametersInfo(0x57, 0, [IntPtr]::Zero, 2)
}
# base = ancho de la resolucion base (por ejemplo 1920)
function Escala-On([int]$base) {
    if (($base -lt 640) -or ($base -gt 15360)) { Log 'FALLO' ('resolucion base no valida: ' + $base); return 1 }
    Escala-Api
    $dir = Join-Path $env:ProgramData 'Brio'; $cfg = Join-Path $dir 'escala.cfg'
    Proteger-Carpeta $dir
    $v = Escala-Cfg
    $mons = @([Esc]::Lista())
    if ($mons.Count -eq 0) { Log 'FALLO' 'no se pudo leer la escala de los monitores'; return 1 }
    # Lo que tenias (escala de cada monitor y tamano del cursor) se guarda una sola vez: si volves a aplicar con otra base no se pierde
    $lin = @(('base=' + $base))
    foreach ($m in $mons) { $k = 'o' + $m.TgtId; $o = $(if ($v.ContainsKey($k)) { $v[$k] } else { (-$m.Min) + $m.Cur }); $lin += ($k + '=' + $o) }
    $cur = $(if ($v.ContainsKey('cur')) { $v.cur } else { $c = (Get-ItemProperty 'HKCU:\Control Panel\Cursors' -Name CursorBaseSize -ErrorAction SilentlyContinue).CursorBaseSize; if ($c -match '^\d+$') { [int]$c } else { 32 } })
    $lin += ('cur=' + $cur)
    Set-Content -LiteralPath $cfg -Value $lin -Encoding ASCII
    $code = Prog-Usuario-On 'BrioEscala' $CodBrioEscala 'escala segun la resolucion'
    if ($code -ge 1) { return $code }
    foreach ($m in $mons) {
        $rec = -$m.Min; $meta = $rec + [Esc]::Rel($m.W, $base, $(if ($v.ContainsKey('o' + $m.TgtId)) { $v['o' + $m.TgtId] } else { $rec + $m.Cur }), $rec, $m.Max)
        Log 'INFO' ($m.Dev + ': ' + $m.W + ' px, base ' + $base + ', escala ahora ' + [Esc]::Pasos[$rec + $m.Cur] + '%, con la base elegida quedara en ' + [Esc]::Pasos[$meta] + '% (maximo que ofrece Windows en este monitor: ' + [Esc]::Pasos[$rec + $m.Max] + '%)')
    }
    return $code
}
function Escala-Off {
    $v = Escala-Cfg
    $code = Prog-Usuario-Off 'BrioEscala' 'escala segun la resolucion'
    if ($code -ge 1) { return $code }
    if ($v.Count -gt 0) {
        Escala-Api
        $mal = 0
        foreach ($m in @([Esc]::Lista())) {
            $k = 'o' + $m.TgtId
            if (-not $v.ContainsKey($k)) { continue }
            $rec = -$m.Min; $meta = [math]::Min([math]::Max($v[$k], 0), $rec + $m.Max)
            if (($rec + $m.Cur) -eq $meta) { continue }
            [void][Esc]::Poner($m, $meta - $rec); Start-Sleep -Milliseconds 700
            $n = @([Esc]::Lista() | Where-Object { $_.TgtId -eq $m.TgtId })[0]
            if ($n -and (($rec + $n.Cur) -eq $meta)) { Log 'OK' ('verificado: ' + $m.Dev + ' escala devuelta a ' + [Esc]::Pasos[$meta] + '%') } else { Log 'FALLO' ('no se pudo devolver la escala de ' + $m.Dev); $mal++ }
        }
        if ($v.ContainsKey('cur')) { try { Escala-Cursor $v.cur; Log 'OK' ('verificado: cursor devuelto a ' + $v.cur) } catch { Log 'FALLO' 'no se pudo devolver el tamano del cursor'; $mal++ } }
        if ($mal -gt 0) { return 1 }
    }
    Remove-Item -LiteralPath (Join-Path (Join-Path $env:ProgramData 'Brio') 'escala.cfg') -Force -ErrorAction SilentlyContinue
    return $code
}

function Gaming-Act([string]$XAct, [string]$XDato) {
    $code = 0
    . {
    switch ($XAct) {

    'GB_CHECK' {
        # 10 = Ryzen X3D de dos bloques: la app Game Bar se deja instalada.
        $pl = Afi-Plan
        $g = Gb-Consejo $pl
        if ($g.Necesaria) {
            $code = 10
            Log 'INFO' ('Game Bar: no se borra la app porque ' + $pl.Cpu + ' es un X3D de dos bloques')
            if (@(Get-AppxPackage -AllUsers -Name 'Microsoft.XboxGamingOverlay*').Count -eq 0) {
                Say '  La Game Bar no esta instalada: en tu procesador conviene tenerla. Reinstalala con R en esta opcion o desde la Microsoft Store.' 'Yellow'
                Log 'ATENCION' 'la Game Bar no esta instalada y este procesador la necesita para el driver de V-Cache de AMD'
            }
        }
    }

    # Game Bar nueva y el paquete viejo (XboxGameOverlay), instalados y provisionados
    'GAMEBAR_OFF' { $code = Appx-Quitar @('Microsoft.XboxGamingOverlay*', 'Microsoft.XboxGameOverlay*') }

    'GAMEBAR_ON' { $code = Appx-Poner @('Microsoft.XboxGamingOverlay=9NZKPSTSNW4P') }

    # $XDato: nombres separados por coma (APPX_OFF) o "Nombre=IdDeLaStore" separados por coma (APPX_ON)
    'APPX_OFF' { $code = Appx-Quitar @($XDato -split ',') }

    'APPX_ON' { $code = Appx-Poner @($XDato -split ',') }

    'DX' {
        $k = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
        if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
        $actual = (Get-ItemProperty -Path $k -Name DirectXUserGlobalSettings).DirectXUserGlobalSettings
        $falta = $false
        foreach ($e in ($XDato -split ';')) {
            if ($e -match '^(.+?)=(.*)$') {
                $nombre = $Matches[1]
                $valor = $Matches[2]
                $hay = (([string]$actual -split ';') -contains ($nombre + '=' + $valor))
                $existe = ((([string]$actual -split ';') | Where-Object { $_ -like ($nombre + '=*') }) | Measure-Object).Count -gt 0
                if ($valor -eq 'DEL') { if ($existe) { $falta = $true } }
                else { if (-not $hay) { $falta = $true } }
            }
        }
        if (-not $falta) {
            Log 'OK' 'ya estaba asi en DirectXUserGlobalSettings'
            $code = 5
        } else {
            $mapa = [ordered]@{}
            foreach ($e in (([string]$actual + ';' + $XDato) -split ';')) {
                if ($e -match '^(.+?)=(.*)$') {
                    if ($Matches[2] -eq 'DEL') { $mapa.Remove($Matches[1]) } else { $mapa[$Matches[1]] = $Matches[2] }
                }
            }
            $nuevo = ($mapa.GetEnumerator() | ForEach-Object { '{0}={1};' -f $_.Key, $_.Value }) -join ''
            New-ItemProperty -Path $k -Name DirectXUserGlobalSettings -Value $nuevo -PropertyType String -Force | Out-Null
            $leido = (Get-ItemProperty -Path $k -Name DirectXUserGlobalSettings).DirectXUserGlobalSettings
            foreach ($e in ($XDato -split ';')) {
                if ($e -match '^(.+?)=(.*)$') {
                    $nombre = $Matches[1]
                    $valor = $Matches[2]
                    $hay = (([string]$leido -split ';') -contains ($nombre + '=' + $valor))
                    $existe = ((([string]$leido -split ';') | Where-Object { $_ -like ($nombre + '=*') }) | Measure-Object).Count -gt 0
                    if ($valor -eq 'DEL') {
                        if (-not $existe) { Log 'OK' ('verificado: ' + $nombre + ' ya no esta en DirectXUserGlobalSettings') }
                        else { Log 'FALLO' ($nombre + ' sigue en DirectXUserGlobalSettings'); $code = 1 }
                    } else {
                        if ($hay) { Log 'OK' ('verificado: ' + $nombre + '=' + $valor + ' en DirectXUserGlobalSettings') }
                        else { Log 'FALLO' ($nombre + ' no quedo en DirectXUserGlobalSettings'); $code = 1 }
                    }
                }
            }
        }
    }

    { $_ -eq 'PWR_OFF' -or $_ -eq 'PWR_ON' } {
        $g = [regex]::Match((& powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}').Value
        if (-not $g) {
            Log 'FALLO' 'no se pudo leer el plan de energia activo'
            $code = 1
        } else {
            $on = ($XAct -eq 'PWR_ON')
            $usb = 0
            $pcie = 0
            if ($on) {
                $usb = 1
                $pcie = 1
                if ($g -in '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c', 'e9a42b02-d5df-448d-aa00-03f14749eb61') { $pcie = 0 }
            }
            # Ac / Dc = valor con corriente / con bateria ($null = no se toca). Opc = si no existe en esta PC, se saltea.
            # Grupo: cada opcion toca solo lo suyo (pe = usb, pci = pcie, dsk = disco). Sin dato se tocan los tres, como antes de v1.0.13.
            $cfg = @(
                @{ Grupo = 'usb'; Nom = 'suspension selectiva USB'; Sub = '2a737441-1930-4402-8d77-b2bebba308a3'; Cfg = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'; Ac = $usb; Dc = $usb },
                @{ Grupo = 'pcie'; Nom = 'ahorro de energia PCI Express'; Sub = '501a4d13-42af-4429-9fd1-a8218c268e20'; Cfg = 'ee12f906-d277-404b-b6da-e5fa1a576df5'; Ac = $pcie; Dc = $pcie },
                @{ Grupo = 'usb'; Nom = 'ahorro de energia de USB 3 (0 = apagado, 2 = moderado)'; Sub = '2a737441-1930-4402-8d77-b2bebba308a3'; Cfg = 'd4e98f31-5ffe-4ce1-be31-1b38b384c009'; Ac = $(if ($on) { 2 } else { 0 }); Dc = $(if ($on) { 2 } else { 0 }); Opc = $true },
                @{ Grupo = 'disco'; Nom = 'apagar el disco con corriente (segundos, 0 = nunca)'; Sub = '0012ee47-9041-4b5d-9b77-535fba8b1442'; Cfg = '6738e2c4-e8a5-4a42-b16a-e040e769756e'; Ac = $(if ($on) { 1200 } else { 0 }); Dc = $null; Opc = $true }
            )
            if ($XDato) { $cfg = @($cfg | Where-Object { $_.Grupo -eq $XDato }) }
            $hizo = $false
            foreach ($c in $cfg) {
                if ($c.Opc) {
                    & powercfg /query $g $c.Sub $c.Cfg *> $null
                    if ($LASTEXITCODE -ne 0) { Log 'OMITIDO' ('no existe en esta PC: ' + $c.Nom); continue }
                }
                $rk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $g + '\' + $c.Sub + '\' + $c.Cfg
                $ac = (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue).ACSettingIndex
                $dc = (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue).DCSettingIndex
                $txt = 'corriente ' + $c.Ac + $(if ($null -ne $c.Dc) { ', bateria ' + $c.Dc } else { '' })
                if (($ac -eq $c.Ac) -and (($null -eq $c.Dc) -or ($dc -eq $c.Dc))) {
                    Log 'OK' ('ya estaba: ' + $c.Nom + ' = ' + $txt + ' en el plan ' + $g)
                    continue
                }
                $hizo = $true
                & powercfg /setacvalueindex $g $c.Sub $c.Cfg $c.Ac
                $a = $LASTEXITCODE
                $d = 0
                if ($null -ne $c.Dc) { & powercfg /setdcvalueindex $g $c.Sub $c.Cfg $c.Dc; $d = $LASTEXITCODE }
                $v = (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue).ACSettingIndex
                if ($a -eq 0 -and $d -eq 0 -and $v -eq $c.Ac) { Log 'OK' ('verificado: ' + $c.Nom + ' = ' + $txt + ' en el plan ' + $g) }
                else { Log 'FALLO' ('no se pudo verificar ' + $c.Nom); $code = 1 }
            }
            if ($hizo) { & powercfg /setactive $g }
            elseif ($code -eq 0) { $code = 5 }
        }
    }

    { $_ -eq 'NAGLE_OFF' -or $_ -eq 'NAGLE_ON' } {
        # NAGLE_OFF: TcpAckFrequency 1, TCPNoDelay 1 y TcpDelAckTicks 0 en cada conexion con IP.
        # NAGLE_ON: se borran esos valores y Windows vuelve a su comportamiento normal.
        $base = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
        $vals = [ordered]@{ TcpAckFrequency = 1; TCPNoDelay = 1; TcpDelAckTicks = 0 }
        $ifs = @(Get-ChildItem -Path $base -ErrorAction SilentlyContinue | Where-Object {
            $pp = Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue
            $ips = @(@($pp.DhcpIPAddress) + @($pp.IPAddress) | Where-Object { ([string]$_) -match '^\d+\.\d+\.\d+\.\d+$' -and ([string]$_) -ne '0.0.0.0' })
            $ips.Count -gt 0
        })
        if ($ifs.Count -eq 0) {
            Log 'OMITIDO' 'no se encontro ninguna conexion de red con IP'
            $code = 2
        } else {
            $hizo = $false
            foreach ($k in $ifs) {
                $id = Split-Path -Leaf $k.Name
                foreach ($n in @($vals.Keys)) {
                    $act = (Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue).$n
                    if ($XAct -eq 'NAGLE_OFF') {
                        if (($null -ne $act) -and ([int]$act -eq $vals[$n])) { Log 'OK' ('ya estaba: ' + $id + ' ' + $n + ' = ' + $vals[$n]); continue }
                        $hizo = $true
                        try { New-ItemProperty -Path $k.PSPath -Name $n -Value $vals[$n] -PropertyType DWord -Force -ErrorAction Stop | Out-Null } catch { }
                        $v = (Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue).$n
                        if (($null -ne $v) -and ([int]$v -eq $vals[$n])) { Log 'OK' ('verificado: ' + $id + ' ' + $n + ' = ' + $vals[$n]) }
                        else { Log 'FALLO' ('no se pudo poner ' + $id + ' ' + $n); $code = 1 }
                    } else {
                        if ($null -eq $act) { Log 'OK' ('ya no existia: ' + $id + ' ' + $n); continue }
                        $hizo = $true
                        try { Remove-ItemProperty -Path $k.PSPath -Name $n -ErrorAction Stop } catch { }
                        if ($null -eq (Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue).$n) { Log 'OK' ('borrado: ' + $id + ' ' + $n) }
                        else { Log 'FALLO' ('no se pudo borrar ' + $id + ' ' + $n); $code = 1 }
                    }
                }
            }
            if ((-not $hizo) -and ($code -eq 0)) { $code = 5 }
        }
    }

    # Cable a 1 Gbps: "Speed & Duplex" (*SpeedDuplex) de las placas de cable de 2.5 Gbps o mas.
    # Lo que tenia cada placa se anota en velocidad_cable.txt para que R lo deje como estaba.
    { $_ -eq 'DUP_ON' -or $_ -eq 'DUP_R' } {
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir 'velocidad_cable.txt'
        $notas = @()
        if (Test-Path -LiteralPath $guarda) { $notas = @(Get-Content -LiteralPath $guarda) }
        $hay = 0
        $hizo = $false
        foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { ($_.NdisPhysicalMedium -eq 14) -and ([string]$_.Status -ne 'Disabled') })) {
            # Se busca por nombre exacto: con -RegistryKeyword Windows toma el * como comodin
            $pr = @($a | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.RegistryKeyword) -eq '*SpeedDuplex' }) | Select-Object -First 1
            if (-not $pr) { continue }
            $nom = @($pr.ValidDisplayValues); $val = @($pr.ValidRegistryValues)
            $mas = $false; $uno = $null; $auto = $null
            for ($k = 0; $k -lt [math]::Min($nom.Count, $val.Count); $k++) {
                $t = [string]$nom[$k]
                if ($t -match '(?<![\d.])(2\.5|5|10)\s*Gbps') { $mas = $true }
                if (($t -match '(?<![\d.])(1(\.0)?\s*Gbps|1000\s*Mbps)') -and ($t -match '(?i)full|complet')) { $uno = [string]$val[$k] }
                if ($t -match '(?i)auto') { $auto = [string]$val[$k] }
            }
            if (-not ($mas -and $uno)) { continue }
            $hay++
            $antes = [string](@($pr.RegistryValue)[0])
            if ($a.Status -eq 'Up') { Log 'INFO' ($a.Name + ' conectado a ' + $a.LinkSpeed) }
            if ($XAct -eq 'DUP_ON') {
                if ($antes -eq $uno) { Log 'OK' ('ya estaba: ' + $a.Name + ' a 1 Gbps'); continue }
                # Si el cable hoy negocia menos de 1 Gbps (router o switch de 100 Mbps), forzar 1 Gbps dejaria la placa sin conexion
                if (([string]$a.Status -eq 'Up') -and ([int64]$a.Speed -lt 1000000000)) { Log 'OMITIDO' ($a.Name + ': el cable negocia a ' + $a.LinkSpeed + ', forzar 1 Gbps te dejaria sin internet'); continue }
                if (-not ($notas | Where-Object { $_ -like ('dup|' + $a.InterfaceGuid + '|*') })) { $notas += ('dup|' + $a.InterfaceGuid + '|' + $antes) }
                $nuevo = $uno
            } else {
                $nota = @($notas | Where-Object { $_ -like ('dup|' + $a.InterfaceGuid + '|*') }) | Select-Object -First 1
                $nuevo = $(if ($nota) { ($nota -split '\|')[2] } elseif ($antes -eq $uno) { $auto } else { $null })
                if ((-not $nuevo) -or ($nuevo -eq $antes)) { Log 'OK' ('ya estaba: ' + $a.Name + ' sin limite de velocidad'); continue }
            }
            try {
                $pr | Set-NetAdapterAdvancedProperty -RegistryValue $nuevo -NoRestart -ErrorAction Stop
                Log 'OK' ($a.Name + ': Speed & Duplex = ' + $nuevo + ' (se aplica al reiniciar)')
                $hizo = $true
            } catch { Log 'FALLO' ('no se pudo cambiar Speed & Duplex en ' + $a.Name + ': ' + $_.Exception.Message); $code = 1 }
        }
        if ($XAct -eq 'DUP_ON') { if ($notas.Count) { Set-Content -LiteralPath $guarda -Value @($notas | Select-Object -Unique) } }
        elseif ($code -eq 0) { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
        if ($hay -eq 0) {
            Log 'OMITIDO' 'no hay placa de cable de 2.5 Gbps o mas'
            Say '  Tu placa de cable es de 1 Gbps o menos: no hace falta.' 'Yellow'
            $code = 2
        } elseif ((-not $hizo) -and ($code -eq 0)) { $code = 5 }
    }

    # WiFi y cable a la vez. Lo que se cambia de cada placa se anota en wifi_lan.txt para que R lo deje como estaba.
    { $_ -eq 'WIFILAN_ON' -or $_ -eq 'WIFILAN_R' } {
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir 'wifi_lan.txt'
        $placas = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
        $wifi = @($placas | Where-Object { $_.NdisPhysicalMedium -eq 9 })
        $lan = @($placas | Where-Object { $_.NdisPhysicalMedium -eq 14 })
        # Plan de energia: "Configuracion de adaptador inalambrico" (0 = Rendimiento maximo)
        $subW = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'; $setW = '12bbebe6-58d6-4636-95bb-3217ef867c1a'

        if ($XAct -eq 'WIFILAN_ON') {
            if (($wifi.Count -eq 0) -or ($lan.Count -eq 0)) { Log 'OMITIDO' 'esta PC no tiene placa WiFi y de cable a la vez'; $code = 2; break }
            $notas = @()
            if (Test-Path -LiteralPath $guarda) { $notas = @(Get-Content -LiteralPath $guarda) }
            # Prioridad: el cable primero (numero mas bajo = se usa primero)
            foreach ($a in $lan) {
                try { Set-NetIPInterface -InterfaceIndex $a.ifIndex -AutomaticMetric Disabled -InterfaceMetric 10 -ErrorAction Stop; Log 'OK' ('prioridad 10 para el cable: ' + $a.Name) }
                catch { Log 'INFO' ('no se pudo poner la prioridad de ' + $a.Name + ': ' + $_.Exception.Message) }
            }
            foreach ($a in $wifi) {
                try { Set-NetIPInterface -InterfaceIndex $a.ifIndex -AutomaticMetric Disabled -InterfaceMetric 20 -ErrorAction Stop; Log 'OK' ('prioridad 20 para el WiFi: ' + $a.Name) }
                catch { Log 'INFO' ('no se pudo poner la prioridad de ' + $a.Name + ': ' + $_.Exception.Message) }
                # "Disable Upon Wired Connect" del driver (solo existe con el driver de la marca, por ejemplo Intel)
                foreach ($pr in @($a | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.DisplayName) -match '(?i)wired connect' })) {
                    $apagado = @($pr.ValidDisplayValues | Where-Object { $_ -match '(?i)^(disabled?|deshabilitad|desactivad)' }) | Select-Object -First 1
                    if (-not $apagado) { continue }
                    if ([string]$pr.DisplayValue -eq [string]$apagado) { Log 'OK' ('ya estaba: ' + $a.Name + ' ' + $pr.DisplayName + ' = ' + $apagado); continue }
                    $notas += ('adv|' + $a.InterfaceGuid + '|' + $pr.RegistryKeyword + '|' + [string](@($pr.RegistryValue)[0]))
                    try { $pr | Set-NetAdapterAdvancedProperty -DisplayValue $apagado -NoRestart -ErrorAction Stop; Log 'OK' ($a.Name + ': ' + $pr.DisplayName + ' = ' + $apagado) }
                    catch { Log 'FALLO' ('no se pudo cambiar ' + $pr.DisplayName + ' en ' + $a.Name); $code = 1 }
                }
                # Que Windows no apague la placa WiFi para ahorrar energia
                try {
                    $pm = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction Stop
                    if ([string]$pm.AllowComputerToTurnOffDevice -eq 'Enabled') {
                        $notas += ('pm|' + $a.InterfaceGuid)
                        Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -NoRestart -ErrorAction Stop
                        Log 'OK' ('Windows ya no apaga ' + $a.Name + ' para ahorrar energia')
                    } else { Log 'OK' ('ya estaba: Windows no apaga ' + $a.Name) }
                } catch { Log 'INFO' ('ahorro de energia de ' + $a.Name + ': ' + $_.Exception.Message) }
            }
            # Plan de energia: WiFi a Rendimiento maximo (se guarda lo que habia, enchufado y con bateria)
            $q = (& powercfg /query SCHEME_CURRENT $subW $setW | Out-String)
            $hx = @([regex]::Matches($q, '0x[0-9a-fA-F]{8}') | ForEach-Object { $_.Value })
            if ($hx.Count -ge 2) {
                if (-not ($notas | Where-Object { $_ -like 'plan|*' })) { $notas += ('plan|' + [Convert]::ToInt32($hx[-2], 16) + '|' + [Convert]::ToInt32($hx[-1], 16)) }
                & powercfg /setacvalueindex SCHEME_CURRENT $subW $setW 0 | Out-Null
                & powercfg /setdcvalueindex SCHEME_CURRENT $subW $setW 0 | Out-Null
                & powercfg /setactive SCHEME_CURRENT | Out-Null
                Log 'OK' 'plan de energia: WiFi en Rendimiento maximo'
            } else { Log 'INFO' 'el plan de energia no tiene la opcion del adaptador inalambrico' }
            Set-Content -LiteralPath $guarda -Value @($notas | Select-Object -Unique)
        } else {
            foreach ($a in @($lan + $wifi)) {
                try { Set-NetIPInterface -InterfaceIndex $a.ifIndex -AutomaticMetric Enabled -ErrorAction Stop; Log 'OK' ('prioridad automatica otra vez: ' + $a.Name) } catch { }
            }
            $notas = @()
            if (Test-Path -LiteralPath $guarda) { $notas = @(Get-Content -LiteralPath $guarda) }
            foreach ($n in $notas) {
                $c = $n -split '\|'
                try {
                    if ($c[0] -eq 'adv') {
                        $a = @($placas | Where-Object { [string]$_.InterfaceGuid -eq $c[1] }) | Select-Object -First 1
                        if ($a) { Set-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $c[2] -RegistryValue $c[3] -NoRestart -ErrorAction Stop; Log 'OK' ($a.Name + ': ' + $c[2] + ' vuelve a ' + $c[3]) }
                    } elseif ($c[0] -eq 'pm') {
                        $a = @($placas | Where-Object { [string]$_.InterfaceGuid -eq $c[1] }) | Select-Object -First 1
                        if ($a) { Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Enabled -NoRestart -ErrorAction Stop; Log 'OK' ('Windows puede volver a apagar ' + $a.Name) }
                    } elseif ($c[0] -eq 'plan') {
                        & powercfg /setacvalueindex SCHEME_CURRENT $subW $setW ([int]$c[1]) | Out-Null
                        & powercfg /setdcvalueindex SCHEME_CURRENT $subW $setW ([int]$c[2]) | Out-Null
                        & powercfg /setactive SCHEME_CURRENT | Out-Null
                        Log 'OK' 'plan de energia del WiFi como estaba'
                    }
                } catch { Log 'FALLO' ('no se pudo restaurar: ' + $n); $code = 1 }
            }
            Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue
        }
    }

    # usb: la casilla "Permitir que el equipo apague este dispositivo para ahorrar energia" de cada concentrador y aparato USB
    # (Administrador de dispositivos, pestana Administracion de energia). Es MSPower_DeviceEnable de WMI.
    # Los que apaga Brio se anotan en usb_energia.txt: R prende solo esos (los que ya tenias apagados quedan como estaban).
    { $_ -eq 'USBPM_OFF' -or $_ -eq 'USBPM_ON' } {
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir 'usb_energia.txt'
        $hayNotas = Test-Path -LiteralPath $guarda
        $notas = @(); if ($hayNotas) { $notas = @(Get-Content -LiteralPath $guarda | Where-Object { $_ }) }
        $lista = @(Usb-Energia)
        if ($lista.Count -eq 0) {
            Log 'OMITIDO' 'no hay aparatos USB con ahorro de energia que se pueda cambiar'
            Say '  Ningun aparato USB deja cambiar su ahorro de energia, no se cambio nada.' 'Yellow'
            $code = 2
        } else {
            $hizo = $false
            $excl = @(Excluidos 'usb')
            foreach ($d in $lista) {
                $nom = [string]$d.InstanceName
                # Los que elegiste no tocar: si Brio los habia cambiado, vuelven a como estaban
                if (($XAct -eq 'USBPM_OFF') -and ($excl -contains $nom)) {
                    if ((-not $d.Enable) -and ($notas -contains $nom)) {
                        try { Set-CimInstance -InputObject $d -Property @{ Enable = $true } -ErrorAction Stop } catch { Log 'INFO' ('MSPower_DeviceEnable ' + $nom + ': ' + ($_.Exception.Message -replace '\s+', ' ')) }
                        $v = @(Usb-Energia | Where-Object { [string]$_.InstanceName -eq $nom }) | Select-Object -First 1
                        if ($v -and $v.Enable) { $hizo = $true; $notas = @($notas | Where-Object { $_ -ne $nom }); Log 'OK' ('elegiste no tocarlo, vuelve a como estaba: ' + $nom) }
                    } else { Log 'INFO' ('elegiste no tocarlo: ' + $nom) }
                    continue
                }
                if ($XAct -eq 'USBPM_OFF') {
                    if (-not $d.Enable) { Log 'OK' ('ya estaba apagado: ' + $nom); continue }
                    $quiero = $false
                } else {
                    if ($d.Enable) { Log 'OK' ('ya estaba prendido: ' + $nom); continue }
                    if ($hayNotas -and ($notas -notcontains $nom)) { Log 'INFO' ('no lo apago Brio, queda como estaba: ' + $nom); continue }
                    $quiero = $true
                }
                try { Set-CimInstance -InputObject $d -Property @{ Enable = $quiero } -ErrorAction Stop } catch { Log 'INFO' ('MSPower_DeviceEnable ' + $nom + ': ' + ($_.Exception.Message -replace '\s+', ' ')) }
                $v = @(Usb-Energia | Where-Object { [string]$_.InstanceName -eq $nom }) | Select-Object -First 1
                if ($v -and ([bool]$v.Enable -eq $quiero)) {
                    $hizo = $true
                    if ((-not $quiero) -and ($notas -notcontains $nom)) { $notas += $nom }
                    Log 'OK' ('verificado: ' + $nom + $(if ($quiero) { ' puede volver a apagarse para ahorrar energia' } else { ' ya no se apaga para ahorrar energia' }))
                } else {
                    Log 'OMITIDO' ('el driver de ' + $nom + ' no deja cambiar su ahorro de energia (no es un error del script)')
                }
            }
            if ($XAct -eq 'USBPM_OFF') { if (($notas.Count -gt 0) -or $hayNotas) { Set-Content -LiteralPath $guarda -Value @($notas | Select-Object -Unique) -Encoding ASCII } }
            else { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
            if ((-not $hizo) -and ($code -eq 0)) { $code = 5 }
        }
    }

    # nim: moderacion de interrupciones de la placa de red (*InterruptModeration). Apagada, la placa avisa cada paquete
    # al instante en vez de juntar varios. Lo que tenia cada placa se anota en moderacion_red.txt (guid|valor) para que R lo deje igual.
    { $_ -eq 'NIM_OFF' -or $_ -eq 'NIM_R' } {
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir 'moderacion_red.txt'
        $notas = @(); if (Test-Path -LiteralPath $guarda) { $notas = @(Get-Content -LiteralPath $guarda | Where-Object { $_ }) }
        $hay = 0
        $hizo = $false
        $excl = @(Excluidos 'red')
        foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
            # Por nombre exacto: con -RegistryKeyword Windows toma el * como comodin
            $pr = @($a | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.RegistryKeyword) -eq '*InterruptModeration' }) | Select-Object -First 1
            if (-not $pr) { continue }
            $g = [string]$a.InterfaceGuid
            $act = [string](@($pr.RegistryValue)[0])
            $nota = @($notas | Where-Object { $_ -like ($g + '|*') }) | Select-Object -First 1
            # Placa que elegiste no tocar: si Brio la habia cambiado, vuelve a como estaba
            if (($XAct -eq 'NIM_OFF') -and ($excl -contains $g)) {
                if ($nota -and ($act -ne ($nota -split '\|')[1])) {
                    try { $pr | Set-NetAdapterAdvancedProperty -RegistryValue (($nota -split '\|')[1]) -NoRestart -ErrorAction Stop; $hizo = $true; Log 'OK' ('elegiste no tocarla, vuelve a como estaba: ' + $a.Name) }
                    catch { Log 'INFO' ('Set-NetAdapterAdvancedProperty *InterruptModeration: ' + ($_.Exception.Message -replace '\s+', ' ')) }
                } else { Log 'INFO' ('elegiste no tocarla: ' + $a.Name) }
                $notas = @($notas | Where-Object { $_ -notlike ($g + '|*') })
                continue
            }
            $hay++
            if ($XAct -eq 'NIM_OFF') {
                if ($act -eq '0') { Log 'OK' ('ya estaba: ' + $a.Name + ' sin moderacion de interrupciones'); continue }
                if (-not $nota) { $notas += ($g + '|' + $act) }
                $quiero = '0'
            } else {
                # Sin nota (la aplico otra cosa): queda en 1, el valor de fabrica de casi todas las placas
                $quiero = $(if ($nota) { ($nota -split '\|')[1] } else { '1' })
                if ($act -eq $quiero) { Log 'OK' ('ya estaba: ' + $a.Name + ' moderacion de interrupciones = ' + $quiero); continue }
            }
            try { $pr | Set-NetAdapterAdvancedProperty -RegistryValue $quiero -NoRestart -ErrorAction Stop }
            catch { Log 'INFO' ('Set-NetAdapterAdvancedProperty *InterruptModeration: ' + ($_.Exception.Message -replace '\s+', ' ')) }
            $v = @($a | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.RegistryKeyword) -eq '*InterruptModeration' }) | Select-Object -First 1
            if ($v -and ([string](@($v.RegistryValue)[0]) -eq $quiero)) {
                $hizo = $true
                Log 'OK' ('verificado: ' + $a.Name + ' moderacion de interrupciones = ' + $quiero + ' (se aplica al reiniciar)')
            } else { Log 'FALLO' ('no se pudo cambiar la moderacion de interrupciones de ' + $a.Name); $code = 1 }
        }
        if ($XAct -eq 'NIM_OFF') {
            if ($notas.Count -gt 0) { Set-Content -LiteralPath $guarda -Value @($notas | Select-Object -Unique) -Encoding ASCII }
            else { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
        }
        elseif ($code -eq 0) { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
        if ($hay -eq 0) {
            Log 'OMITIDO' 'ninguna placa de red conectada tiene la opcion de moderacion de interrupciones (depende del driver)'
            Say '  Tu placa de red no tiene esa opcion (depende del driver), no se cambio nada.' 'Yellow'
            $code = 2
        } elseif ((-not $hizo) -and ($code -eq 0)) { $code = 5 }
    }

    # bcd: ajustes del reloj que guias viejas y otros optimizadores fuerzan en el arranque. Sin ellos decide Windows (lo normal).
    # useplatformclock = HPET forzado (el reloj que usan los juegos se vuelve mas lento de leer). Lo que habia se anota en
    # bcd_reloj.txt (nombre|valor) para que R lo vuelva a poner. Con BitLocker prendido se suspende un reinicio antes de tocar el arranque.
    { $_ -eq 'BCD_LIMPIO' -or $_ -eq 'BCD_R' } {
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir 'bcd_reloj.txt'
        $txt = (& bcdedit.exe /enum '{current}' 2>$null | Out-String)
        if (-not $txt.Trim()) { Log 'FALLO' 'no se pudo leer el arranque con bcdedit'; $code = 1 }
        else {
            $puestos = @()
            # disabledynamictick puesto por la opcion dyt es a proposito: no se toca
            $mio = Test-Path -LiteralPath (Join-Path $dir 'reloj_fijo.txt')
            foreach ($n in $BcdReloj) { if ($mio -and ($n -eq 'disabledynamictick')) { continue }; if ($txt -match ('(?im)^' + $n + ' +(\S+)')) { $puestos += ($n + '|' + $Matches[1]) } }
            if ($XAct -eq 'BCD_LIMPIO') { $cambiar = $puestos } else { $cambiar = @(); if (Test-Path -LiteralPath $guarda) { $cambiar = @(Get-Content -LiteralPath $guarda | Where-Object { $_ -match '^\w+\|\S+$' }) } }
            if ($cambiar.Count -eq 0) {
                Log 'OK' $(if ($XAct -eq 'BCD_LIMPIO') { 'el arranque no tiene forzado ningun ajuste del reloj' } else { 'no habia ajustes del reloj anotados para volver a poner' })
                $code = 5
            } else {
                Pausar-BitLocker
                if ($XAct -eq 'BCD_LIMPIO') {
                    Set-Content -LiteralPath $guarda -Value $puestos -Encoding ASCII
                    foreach ($p in $puestos) {
                        $n = ($p -split '\|')[0]
                        & bcdedit.exe /deletevalue '{current}' $n 2>&1 | Out-Null
                        if ((& bcdedit.exe /enum '{current}' 2>$null | Out-String) -match ('(?im)^' + $n + ' ')) { Log 'FALLO' ('bcdedit ' + $n + ' sigue puesto'); $code = 1 }
                        else { Log 'OK' ('quitado del arranque: ' + $p + ' (se aplica al reiniciar)') }
                    }
                } else {
                    foreach ($p in $cambiar) {
                        $n, $v = $p -split '\|'
                        # bcdedit muestra Yes/No (o traducido); para escribir hace falta yes/no
                        if ($v -match '^(?i)(yes|s[ií]|oui|ja|sim|on|true)$') { $v = 'yes' } elseif ($v -match '^(?i)(no|non|nein|nao|não|off|false)$') { $v = 'no' }
                        & bcdedit.exe /set '{current}' $n $v 2>&1 | Out-Null
                        if ((& bcdedit.exe /enum '{current}' 2>$null | Out-String) -match ('(?im)^' + $n + ' ')) { Log 'OK' ('vuelto a poner en el arranque: ' + $n + ' ' + $v + ' (se aplica al reiniciar)') }
                        else { Log 'FALLO' ('no se pudo volver a poner ' + $n + ' ' + $v); $code = 1 }
                    }
                    if ($code -eq 0) { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
                }
            }
        }
    }

    # dyt: el reloj de Windows no se frena con el procesador en reposo (disabledynamictick) y no junta temporizadores
    # (CoalescingTimerInterval, sin documentar: el kernel lo lee de Control\Power y sin el usa 1500). Lo que habia queda en
    # reloj_fijo.txt (nombre|valor, "-" = no estaba). Mientras exista ese archivo, la opcion bcd no toca disabledynamictick.
    { $_ -eq 'DYT_ON' -or $_ -eq 'DYT_R' } {
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir 'reloj_fijo.txt'
        $kp = 'HKLM\SYSTEM\CurrentControlSet\Control\Power'
        $txt = (& bcdedit.exe /enum '{current}' 2>$null | Out-String)
        if (-not $txt.Trim()) { Log 'FALLO' 'no se pudo leer el arranque con bcdedit'; $code = 1 }
        else {
            # bcdedit muestra Yes/No traducido: "no" empieza con N en los idiomas latinos
            $tick = '-'
            if ($txt -match '(?im)^disabledynamictick +(\S+)') { $tick = $(if ($Matches[1] -match '^(?i)n') { 'no' } else { 'yes' }) }
            $l = Reg-Leer $kp 'CoalescingTimerInterval'
            $coal = $(if ($l) { [string]$l.Valor } else { '-' })
            $qTick = 'yes'; $qCoal = '0'
            if ($XAct -eq 'DYT_R') {
                # Sin copia (o si no se entiende) se vuelve a lo de fabrica: ninguno de los dos puesto
                $qTick = '-'; $qCoal = '-'
                foreach ($r in @(Get-Content -LiteralPath $guarda -ErrorAction SilentlyContinue)) {
                    if ($r -match '^disabledynamictick\|(yes|no)$') { $qTick = $Matches[1] }
                    elseif ($r -match '^CoalescingTimerInterval\|(\d{1,10})$') { $qCoal = $Matches[1] }
                }
            }
            elseif (-not (Test-Path -LiteralPath $guarda)) { Set-Content -LiteralPath $guarda -Value @(('disabledynamictick|' + $tick), ('CoalescingTimerInterval|' + $coal)) -Encoding ASCII }
            if (($tick -eq $qTick) -and ($coal -eq $qCoal)) { Log 'OK' 'el reloj ya estaba asi'; $code = 5 }
            if ($tick -ne $qTick) {
                Pausar-BitLocker
                if ($qTick -eq '-') { & bcdedit.exe /deletevalue '{current}' disabledynamictick 2>&1 | Out-Null } else { & bcdedit.exe /set '{current}' disabledynamictick $qTick 2>&1 | Out-Null }
                $queda = '-'
                if ((& bcdedit.exe /enum '{current}' 2>$null | Out-String) -match '(?im)^disabledynamictick +(\S+)') { $queda = $(if ($Matches[1] -match '^(?i)n') { 'no' } else { 'yes' }) }
                if ($queda -eq $qTick) { Log 'OK' ('verificado: disabledynamictick ' + $tick + ' -> ' + $qTick + ' (se aplica al reiniciar)') } else { Log 'FALLO' ('disabledynamictick quedo en ' + $queda + ' y tenia que ser ' + $qTick); $code = 1 }
            }
            if ($coal -ne $qCoal) {
                $kps = $kp -replace '^HKLM', 'HKLM:'
                if ($qCoal -eq '-') { Remove-ItemProperty -Path $kps -Name 'CoalescingTimerInterval' -ErrorAction SilentlyContinue }
                else { New-ItemProperty -Path $kps -Name 'CoalescingTimerInterval' -Value ([BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$qCoal), 0)) -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null }
                $l = Reg-Leer $kp 'CoalescingTimerInterval'
                $queda = $(if ($l) { [string]$l.Valor } else { '-' })
                if ($queda -eq $qCoal) { Log 'OK' ('verificado: CoalescingTimerInterval ' + $coal + ' -> ' + $qCoal + ' (se aplica al reiniciar)') } else { Log 'FALLO' ('CoalescingTimerInterval quedo en ' + $queda + ' y tenia que ser ' + $qCoal); $code = 1 }
            }
            if (($XAct -eq 'DYT_R') -and ($code -ne 1)) { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
        }
    }

    # qos: una politica de QoS de Windows por juego marca sus paquetes con DSCP 46 (la prioridad mas alta: "Expedited Forwarding").
    # El router o el WiFi (WMM) los atienden primero si respetan esa marca. No toca el juego: no es baneable.
    { $_ -eq 'QOS_ON' -or $_ -eq 'QOS_R' } {
        $viejas = @(Get-NetQosPolicy -PolicyStore localhost -ErrorAction SilentlyContinue | Where-Object { ([string]$_.Name) -like 'Brio *' })
        foreach ($q in $viejas) { try { Remove-NetQosPolicy -Name $q.Name -PolicyStore localhost -Confirm:$false -ErrorAction Stop } catch { Log 'INFO' ('Remove-NetQosPolicy ' + $q.Name + ': ' + ($_.Exception.Message -replace '\s+', ' ')) } }
        if ($XAct -eq 'QOS_R') {
            $quedan = @(Get-NetQosPolicy -PolicyStore localhost -ErrorAction SilentlyContinue | Where-Object { ([string]$_.Name) -like 'Brio *' }).Count
            if ($quedan -eq 0) { Log 'OK' ('verificado: sin politicas de QoS de Brio (' + $viejas.Count + ' borradas)') } else { Log 'FALLO' ('quedaron ' + $quedan + ' politicas de QoS de Brio'); $code = 1 }
            if ($viejas.Count -eq 0) { $code = 5 }
        } else {
            $exes = @()
            foreach ($e in (([string]$env:QOSJ) -split ',')) {
                $txt = ($e.Trim().Trim('"').Trim()) -replace '(?i)\.exe$', ''
                if ((-not $txt) -or ($txt -notmatch '^[^\\/:*?"<>|=;,\[\]]{1,100}$') -or ($txt -match '^[. ]+$')) { continue }
                $exes += ($txt + '.exe')
            }
            $exes = @($exes | Sort-Object -Unique)
            if ($exes.Count -eq 0) {
                Log 'OMITIDO' 'no hay juegos en tu lista'
                Say '  No hay juegos en tu lista: elegilos con "Editar mis juegos".' 'Yellow'
                $code = 2
            } else {
                foreach ($x in $exes) {
                    try { New-NetQosPolicy -Name ('Brio ' + $x) -AppPathNameMatchCondition $x -DSCPAction 46 -NetworkProfile All -IPProtocolMatchCondition Both -PolicyStore localhost -ErrorAction Stop | Out-Null }
                    catch { Log 'INFO' ('New-NetQosPolicy ' + $x + ': ' + ($_.Exception.Message -replace '\s+', ' ')) }
                }
                $hay = @(Get-NetQosPolicy -PolicyStore localhost -ErrorAction SilentlyContinue | Where-Object { ([string]$_.Name) -like 'Brio *' }).Count
                if ($hay -eq $exes.Count) { Log 'OK' ('verificado: ' + $hay + ' juegos con prioridad de red (DSCP 46): ' + ($exes -join ', ')) }
                elseif ($hay -gt 0) { Log 'ATENCION' ('solo ' + $hay + ' de ' + $exes.Count + ' juegos quedaron con prioridad de red') }
                else { Log 'FALLO' 'no se pudo crear ninguna politica de QoS'; $code = 1 }
            }
        }
    }

    # w5g / wro / wps: opciones avanzadas de la placa WiFi. Lo que tenia cada placa se anota en wifi_<que>.txt (guid|valor) y R lo deja igual.
    { $_ -in 'WB5_ON', 'WB5_R', 'WRO_ON', 'WRO_R', 'WMI_ON', 'WMI_R' } {
        $que = @{ WB5 = 'b5'; WRO = 'ro'; WMI = 'mi' }[($XAct -split '_')[0]]
        $poner = ($XAct -like '*_ON')
        $dir = Join-Path $env:ProgramData 'Brio'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $guarda = Join-Path $dir ('wifi_' + $que + '.txt')
        $notas = @(); if (Test-Path -LiteralPath $guarda) { $notas = @(Get-Content -LiteralPath $guarda | Where-Object { $_ }) }
        $hay = 0; $hizo = $false
        foreach ($a in @(Wifi-Placas)) {
            $pr = Wifi-Prop $a $que
            if (-not $pr) { continue }
            $g = [string]$a.InterfaceGuid
            $act = [string](@($pr.RegistryValue)[0])
            $nota = @($notas | Where-Object { $_ -like ($g + '|*') }) | Select-Object -First 1
            if ($poner) {
                $quiero = Wifi-Objetivo $que $pr
                if ($null -eq $quiero) { Log 'OMITIDO' ('la placa ' + $a.Name + ' no tiene un valor para ' + $pr.DisplayName); continue }
                $hay++
                if ($act -eq $quiero) { Log 'OK' ('ya estaba: ' + $a.Name + ' ' + $pr.DisplayName + ' = ' + $pr.DisplayValue); continue }
                if (-not $nota) { $notas += ($g + '|' + $act) }
            } else {
                $hay++
                if (-not $nota) { Log 'INFO' ('no lo cambio Brio, queda como estaba: ' + $a.Name + ' ' + $pr.DisplayName); continue }
                $quiero = ($nota -split '\|')[1]
                if ($act -eq $quiero) { continue }
            }
            try { $pr | Set-NetAdapterAdvancedProperty -RegistryValue $quiero -NoRestart -ErrorAction Stop }
            catch { Log 'INFO' ('Set-NetAdapterAdvancedProperty ' + $pr.DisplayName + ': ' + ($_.Exception.Message -replace '\s+', ' ')) }
            $v = Wifi-Prop $a $que
            if ($v -and ([string](@($v.RegistryValue)[0]) -eq $quiero)) {
                $hizo = $true
                Log 'OK' ('verificado: ' + $a.Name + ' ' + $v.DisplayName + ' = ' + $v.DisplayValue + ' (se aplica al reconectar el WiFi o al reiniciar)')
            } else { Log 'FALLO' ('no se pudo cambiar ' + $pr.DisplayName + ' en ' + $a.Name); $code = 1 }
        }
        # El ahorro de energia del WiFi en los planes de energia (Maximo rendimiento = 0). Lo que tenia el plan activo queda en wifi_plan.txt
        if ($que -eq 'mi') {
            $gp = Join-Path $dir 'wifi_plan.txt'
            $antes = Pc-Leer $PcWifi[0] $PcWifi[1]
            if ($null -ne $antes) {
                $hay++
                if ($poner) {
                    if (($antes[0] -eq 0) -and ($antes[1] -eq 0)) { Log 'OK' 'ya estaba: WiFi en maximo rendimiento en el plan de energia' }
                    else {
                        if (-not (Test-Path -LiteralPath $gp)) { Set-Content -LiteralPath $gp -Value ([string]$antes[0] + '|' + [string]$antes[1]) -Encoding ASCII }
                        [void](Pc-Poner $PcWifi[0] $PcWifi[1] 0 0)
                        $d = Pc-Leer $PcWifi[0] $PcWifi[1]
                        if ($d -and ($d[0] -eq 0) -and ($d[1] -eq 0)) { $hizo = $true; Log 'OK' 'verificado: WiFi en maximo rendimiento en todos los planes de energia' } else { Log 'FALLO' 'no se pudo poner el WiFi en maximo rendimiento en el plan de energia'; $code = 1 }
                    }
                } elseif (-not (Test-Path -LiteralPath $gp)) {
                    Log 'INFO' 'el ahorro de energia del WiFi en el plan no lo cambio Brio: queda como esta'
                } else {
                    $vv = @(0, 2)
                    $t = ([string](Get-Content -LiteralPath $gp -TotalCount 1)) -split '\|'; if ($t.Count -eq 2) { $vv = @([int]$t[0], [int]$t[1]) }
                    [void](Pc-Poner $PcWifi[0] $PcWifi[1] $vv[0] $vv[1])
                    $d = Pc-Leer $PcWifi[0] $PcWifi[1]
                    if ($d -and ($d[0] -eq $vv[0]) -and ($d[1] -eq $vv[1])) { $hizo = $true; Remove-Item -LiteralPath $gp -Force -ErrorAction SilentlyContinue; Log 'OK' 'verificado: ahorro de energia del WiFi como estaba' } else { Log 'FALLO' 'no se pudo devolver el ahorro de energia del WiFi'; $code = 1 }
                }
            }
        }
        if ($poner) { if ($notas.Count -gt 0) { Set-Content -LiteralPath $guarda -Value @($notas | Select-Object -Unique) -Encoding ASCII } }
        elseif ($code -eq 0) { Remove-Item -LiteralPath $guarda -Force -ErrorAction SilentlyContinue }
        if ($hay -eq 0) {
            Log 'OMITIDO' 'la placa WiFi no tiene esa opcion (depende del driver)'
            Say '  Tu placa WiFi no tiene esa opcion (depende del driver), no se cambio nada.' 'Yellow'
            $code = 2
        } elseif ((-not $hizo) -and ($code -eq 0)) { $code = 5 }
    }

    # lid / abr / slp: opciones de los planes de energia, en todos los planes. Devuelve 5 si ya estaba.
    { $_ -in 'LID_ON', 'LID_R', 'ABR_ON', 'ABR_R', 'SLP_ON', 'SLP_R', 'WAK_ON', 'WAK_R' } {
        $def = @{ LID = @('SUB_BUTTONS', 'LIDACTION', 0, $null, 1, $null); ABR = @('SUB_VIDEO', 'ADAPTBRIGHT', 0, 0, 1, 1); SLP = @('SUB_SLEEP', 'STANDBYIDLE', 0, $null, 1800, $null); WAK = @('SUB_SLEEP', 'RTCWAKE', 0, 0, 1, 0) }[($XAct -split '_')[0]]
        $ac = $(if ($XAct -like '*_ON') { $def[2] } else { $def[4] }); $dc = $(if ($XAct -like '*_ON') { $def[3] } else { $def[5] })
        $antes = Pc-Leer $def[0] $def[1]
        if ($null -eq $antes) {
            Log 'OMITIDO' ('este Windows no tiene la opcion ' + $def[1])
            $code = 2
        } else {
            # Se revisan todos los planes, no solo el activo: si el activo ya estaba (Alto rendimiento viene sin suspenderse)
            # antes se daba por hecho y los otros planes (Economizador...) quedaban como estaban
            $faltan = @(foreach ($g in @(Planes-Energia)) { $v = Pc-Leer $def[0] $def[1] $g; if (-not ($v -and ($v[0] -eq $ac) -and (($null -eq $dc) -or ($v[1] -eq $dc)))) { $g } })
            if ($faltan.Count -eq 0) {
                Log 'OK' ('ya estaba: ' + $def[1] + ' = ' + $ac + ' en todos los planes de energia')
                $code = 5
            } else {
                [void](Pc-Poner $def[0] $def[1] $ac $dc)
                $mal = @(foreach ($g in @(Planes-Energia)) { $v = Pc-Leer $def[0] $def[1] $g; if (-not ($v -and ($v[0] -eq $ac) -and (($null -eq $dc) -or ($v[1] -eq $dc)))) { $g } })
                if ($mal.Count -eq 0) { Log 'OK' ('verificado: ' + $def[1] + ' = ' + $ac + ' en todos los planes de energia (' + $faltan.Count + ' estaban distintos)') }
                else { Log 'FALLO' ('no se pudo cambiar ' + $def[1] + ' en ' + $mal.Count + ' plan(es): ' + ($mal -join ', ')); $code = 1 }
            }
        }
    }

    { $_ -eq 'NIC_OFF' -or $_ -eq 'NIC_ON' } {
        $val = 0
        if ($XAct -eq 'NIC_ON') { $val = 1 }
        $claves = '*EEE', 'EEE', 'AdvancedEEE', 'GreenEthernet', 'EnableGreenEthernet', 'PowerSavingMode'
        $existen = 0
        $cambio = $false
        $omitio = $false
        # Las opciones se buscan por nombre exacto. Con -RegistryKeyword '*EEE' Windows toma el * como comodin y trae
        # tambien EEE y AdvancedEEE juntas: la comparacion fallaba siempre y la app quedaba en "Sin aplicar".
        function Nic-Prop($ad, [string]$kw) { return (@($ad | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.RegistryKeyword) -eq $kw }) | Select-Object -First 1) }
        function Nic-Valor($p) { if (-not $p) { return $null }; return [string](@($p.RegistryValue)[0]) }
        $excl = @(Excluidos 'red')
        foreach ($a in @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })) {
            if (($XAct -eq 'NIC_OFF') -and ($excl -contains [string]$a.InterfaceGuid)) { Log 'INFO' ('elegiste no tocarla: ' + $a.Name); continue }
            $clase = $null
            try {
                $clase = Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}' -ErrorAction Stop |
                    Where-Object { (Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue).NetCfgInstanceId -eq $a.InterfaceGuid } |
                    Select-Object -First 1
            } catch { }
            $todas = @($a | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue)
            foreach ($kw in $claves) {
                $pr = @($todas | Where-Object { ([string]$_.RegistryKeyword) -eq $kw }) | Select-Object -First 1
                if (-not $pr) { continue }
                $existen++
                if ((Nic-Valor $pr) -eq ([string]$val)) {
                    Log 'OK' ('ya estaba: ' + $a.Name + ' ' + $kw + ' = ' + $val)
                    continue
                }
                try { $pr | Set-NetAdapterAdvancedProperty -RegistryValue ([string]$val) -NoRestart -ErrorAction Stop }
                catch { Log 'INFO' ('Set-NetAdapterAdvancedProperty ' + $kw + ': ' + $_.Exception.Message) }
                if ((Nic-Valor (Nic-Prop $a $kw)) -eq ([string]$val)) {
                    Log 'OK' ('verificado: ' + $a.Name + ' ' + $kw + ' = ' + $val + ' (se aplica al reiniciar)')
                    $cambio = $true
                    continue
                }
                if ($clase) {
                    try { Set-ItemProperty -Path $clase.PSPath -Name $kw -Value ([string]$val) -ErrorAction Stop }
                    catch { Log 'INFO' ('registro directo ' + $kw + ': ' + $_.Exception.Message) }
                    $leido = (Get-ItemProperty -Path $clase.PSPath -ErrorAction SilentlyContinue).PSObject.Properties[$kw].Value
                    if (([string]$leido) -eq ([string]$val)) {
                        Log 'OK' ('verificado por registro: ' + $a.Name + ' ' + $kw + ' = ' + $val + ' (se aplica al reiniciar)')
                        $cambio = $true
                        continue
                    }
                }
                $omitio = $true
                Log 'OMITIDO' ('el driver de ' + $a.Name + ' no deja cambiar ' + $kw + ' (no es un error del script)')
            }
        }
        if ($existen -eq 0) {
            Log 'OMITIDO' 'la placa de red activa no tiene opciones de ahorro de energia que cambiar'
            Say '  Tu placa de red no tiene esas opciones, no se cambio nada.' 'Yellow'
            $code = 2
        } elseif (-not $cambio) {
            if ($omitio) { Say '  Tu driver no deja cambiar alguna opcion; el resto ya estaba como lo pedis.' 'Yellow' }
            if ($code -eq 0) { $code = 5 }
        }
    }

    'DNS_ON' {
        $dir = Join-Path $env:ProgramData 'Brio'
        $rk0 = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\'
        $adaps = @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })
        if (-not (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue)) {
            Log 'OMITIDO' 'Resolve-DnsName no existe en esta PC, no se puede medir'
            Say '  Esta PC no puede medir DNS, no se cambio nada.' 'Yellow'
            $code = 2
        } elseif ($adaps.Count -eq 0) {
            Log 'OMITIDO' 'no hay ninguna placa de red conectada'
            Say '  No hay una placa de red conectada, no se cambio nada.' 'Yellow'
            $code = 2
        } else {
            $dominios = 'google.com', 'youtube.com', 'microsoft.com', 'steampowered.com', 'epicgames.com', 'riotgames.com', 'discord.com', 'gateway.discord.gg', 'twitch.tv', 'cloudflare.com'
            $res = @()
            # La lista: los publicos y el DNS del proveedor (el que da el router por DHCP), si lo hay y no es uno de los publicos
            $lista = [ordered]@{}
            foreach ($n in $dnsCand.Keys) { $lista[$n] = $dnsCand[$n] }
            $prov = @()
            foreach ($a in $adaps) {
                $pa = Get-ItemProperty -Path ($rk0 + $a.InterfaceGuid) -ErrorAction SilentlyContinue
                if ($pa.EnableDHCP -ne 1) { continue }
                $prov = @(([string]$pa.DhcpNameServer -split '[,\s]+') | Where-Object { $ip = $null; $_ -and [ipaddress]::TryParse($_, [ref]$ip) -and $ip.AddressFamily -eq 'InterNetwork' } | Select-Object -First 2)
                if ($prov.Count -gt 0) { break }
            }
            if (($prov.Count -gt 0) -and (@($lista.Values | Where-Object { $_ -contains $prov[0] }).Count -eq 0)) { $lista['Proveedor'] = $prov }
            else { Say '    Proveedor: no disponible'; Log 'INFO' 'prueba DNS Proveedor: no hay DNS por DHCP o ya es uno de la lista' }
            foreach ($n in $lista.Keys) {
                Say ('  Probando ' + $n + '...')
                $tiempos = @()
                $fallos = 0
                foreach ($ronda in 1..3) {
                    foreach ($d in $dominios) {
                        $sw = [Diagnostics.Stopwatch]::StartNew()
                        $ok = $true
                        try { Resolve-DnsName -Name $d -Server $lista[$n][0] -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Out-Null } catch { $ok = $false }
                        $sw.Stop()
                        if (-not $ok) { $fallos++ }
                        elseif ($ronda -gt 1) { $tiempos += $sw.Elapsed.TotalMilliseconds }
                        if ($fallos -gt 3) { break }
                    }
                    if ($fallos -gt 3) { break }
                }
                $med = 99999
                if ($tiempos.Count -gt 0) { $ord = @($tiempos | Sort-Object); $med = $ord[[int][math]::Floor(($ord.Count - 1) / 2)] }
                $med = [math]::Round($med, 1)
                $res += [pscustomobject]@{ Nombre = $n; Ms = $med; Fallos = $fallos; Ips = $lista[$n] }
                if ($fallos -gt 3) {
                    Say ('    ' + $n + ': no responde bien, se descarta') 'Yellow'
                    Log 'INFO' ('prueba DNS ' + $n + ': descartado por fallos')
                } else {
                    Say ('    ' + $n + ': ' + $med + ' ms')
                    Log 'INFO' ('prueba DNS ' + $n + ': ' + $med + ' ms (mediana), ' + $fallos + ' fallos')
                }
            }
            # 3 fallos pueden ser siempre la misma pagina (una por vuelta): ese queda ultimo
            $validos = @($res | Where-Object { $_.Fallos -le 3 -and $_.Ms -lt 99999 } | Sort-Object @{ Expression = { $_.Fallos -ge 3 } }, Ms)
            if ($validos.Count -eq 0) {
                Log 'OMITIDO' 'ningun DNS respondio a la prueba (sin internet o bloqueados)'
                Say '  Ningun DNS respondio a la prueba, no se cambio nada.' 'Yellow'
                # Pausa para que se vean los resultados (en la app se muestran en la pantalla de carga)
                Start-Sleep -Milliseconds 1500
                $code = 2
            } else {
                $mejor = $validos[0]
                # El segundo DNS es de otro proveedor (el que le sigue): si se cae el primero, Windows usa el otro al instante
                # Si gana el del proveedor, la placa queda en DNS automatico (usa los dos que da el router): no lleva uno de respaldo aparte
                $auto = ($mejor.Nombre -eq 'Proveedor')
                $deseado = $(if ($auto -or ($validos.Count -eq 1)) { @($mejor.Ips) } else { @($mejor.Ips[0], $validos[1].Ips[0]) })
                Say ('  El mas rapido para tu conexion: ' + $mejor.Nombre + ' (' + ($deseado -join ', ') + ')') 'Green'
                if ($auto) { Say '  Queda en DNS automatico: los dos que da tu router' }
                elseif ($validos.Count -gt 1) { Say ('  De respaldo: ' + $validos[1].Nombre + ', por si el primero se cae') }
                # Pausa para que se vean los ms de cada DNS (en la app se muestran en la pantalla de carga)
                Start-Sleep -Milliseconds 1500
                Log 'INFO' ('DNS elegido: ' + $mejor.Nombre + ' ' + ($deseado -join ', '))
                if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }
                Proteger-Carpeta $dir
                $cambio = $false
                foreach ($a in $adaps) {
                    $act = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
                    $ns = [string](Get-ItemProperty -Path ($rk0 + $a.InterfaceGuid) -ErrorAction SilentlyContinue).NameServer
                    $bak = Join-Path $dir ('dns_' + $a.InterfaceGuid + '.txt')
                    $esNuestro = Es-DnsBrio $act
                    # La copia de como estaba se guarda SIEMPRE, tambien si ya usaba el DNS mas rapido (puesto a mano o por el
                    # router): sin copia no se crea la tarea automatica y la tarjeta quedaba en "Sin aplicar" para siempre
                    if ((-not (Test-Path $bak)) -or (-not $esNuestro)) {
                        if ($ns) { Set-Content -Path $bak -Value ('STATIC=' + $ns) } else { Set-Content -Path $bak -Value 'DHCP' }
                    }
                    if (-not (Test-Path $bak)) {
                        Log 'FALLO' ('no se pudo guardar la copia del DNS anterior de ' + $a.Name + ', no se cambio')
                        $code = 1
                        continue
                    }
                    # El del proveedor es el DNS automatico: la placa se deja en DHCP (si no tiene DHCP, se le ponen sus IP fijas mas abajo)
                    if ($auto -and ((Get-ItemProperty -Path ($rk0 + $a.InterfaceGuid) -ErrorAction SilentlyContinue).EnableDHCP -eq 1)) {
                        if (-not $ns) { Log 'OK' ('ya estaba: ' + $a.Name + ' usa el DNS automatico del proveedor'); continue }
                        try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction Stop }
                        catch { Log 'INFO' ('ResetServerAddresses ' + $a.Name + ': ' + $_.Exception.Message) }
                        if (-not [string](Get-ItemProperty -Path ($rk0 + $a.InterfaceGuid) -ErrorAction SilentlyContinue).NameServer) {
                            Log 'OK' ('verificado: ' + $a.Name + ' usa el DNS automatico del proveedor (' + ($deseado -join ', ') + ')')
                            $cambio = $true
                        } else {
                            Log 'FALLO' ('el DNS de ' + $a.Name + ' sigue fijo en ' + $ns)
                            $code = 1
                        }
                        continue
                    }
                    # Ya lo tenia puesto en la placa: no hace falta cambiarlo. Si lo daba el router (DHCP), se pone igual en la
                    # placa, asi no cambia si el router da otro.
                    if ((($act -join ',') -eq ($deseado -join ',')) -and $ns) {
                        Log 'OK' ('ya estaba: ' + $a.Name + ' usa ' + ($deseado -join ', '))
                        continue
                    }
                    try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $deseado -ErrorAction Stop }
                    catch { Log 'INFO' ('Set-DnsClientServerAddress ' + $a.Name + ': ' + $_.Exception.Message) }
                    $nuevo = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
                    if (($nuevo -join ',') -eq ($deseado -join ',')) {
                        Log 'OK' ('verificado: ' + $a.Name + ' usa ' + ($deseado -join ', '))
                        $cambio = $true
                    } else {
                        Log 'FALLO' ('el DNS de ' + $a.Name + ' quedo en ' + ($nuevo -join ', '))
                        $code = 1
                    }
                }
                if ($cambio) { Clear-DnsClientCache; & ipconfig /flushdns | Out-Null }
                elseif ($code -eq 0) { $code = 5 }
                # DNS automatico: si hay una placa con DNS de Brio, la tarea la cuida (cambia sola si el DNS deja de responder)
                if (@(Get-ChildItem -LiteralPath $dir -Filter 'dns_*.txt' -ErrorAction SilentlyContinue).Count -gt 0) {
                    $teniaTarea = [bool](Get-ScheduledTask -TaskName $DnsAutoTarea -ErrorAction SilentlyContinue)
                    if ((Dns-Auto-On) -ne 0) { $code = 1 }
                    else {
                        Say '  Cambio automatico activado: cuando Windows avisa que un DNS no contesta o que cambio la red, Brio revisa el DNS: si se cayo pasa al mas rapido, y si ninguno responde vuelve al tuyo.' 'Green'
                        if (($code -eq 5) -and (-not $teniaTarea)) { $code = 0 }
                    }
                }
            }
        }
    }

    'DNS_OFF' {
        $dir = Join-Path $env:ProgramData 'Brio'
        # Primero se saca la tarea, asi no vuelve a cambiar el DNS mientras se restaura
        if ((Dns-Auto-Off) -ne 0) { $code = 1 }
        $rk0 = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\'
        $adaps = @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })
        if ($adaps.Count -eq 0) {
            Log 'OMITIDO' 'no hay ninguna placa de red conectada'
            Say '  No hay una placa de red conectada, no se cambio nada.' 'Yellow'
            $code = 2
        } else {
            $cambio = $false
            $sinCopia = $false
            foreach ($a in $adaps) {
                $act = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
                $ns = [string](Get-ItemProperty -Path ($rk0 + $a.InterfaceGuid) -ErrorAction SilentlyContinue).NameServer
                $bak = Join-Path $dir ('dns_' + $a.InterfaceGuid + '.txt')
                $dest = $null
                if (Test-Path $bak) {
                    $l = [string](Get-Content $bak | Select-Object -First 1)
                    if ($l -eq 'DHCP') { $dest = @() }
                    elseif ($l -like 'STATIC=*') {
                        $dest = @(($l.Substring(7) -split '[,\s]+') | Where-Object { $ip = $null; $_ -and [ipaddress]::TryParse($_, [ref]$ip) -and $ip.AddressFamily -eq 'InterNetwork' })
                        if ($dest.Count -eq 0) { $dest = $null }
                    }
                } else {
                    $esNuestro = Es-DnsBrio $act
                    if ($esNuestro -or (-not $ns)) { $dest = @() }
                }
                if ($null -eq $dest) {
                    Log 'OMITIDO' ('no hay copia del DNS anterior de ' + $a.Name + ' y el DNS actual no lo puso este script, no se toco')
                    $sinCopia = $true
                    continue
                }
                if ($dest.Count -eq 0) {
                    if (-not $ns) {
                        Log 'OK' ('ya estaba: ' + $a.Name + ' usa DNS automatico')
                        Remove-Item -Path $bak -Force -ErrorAction SilentlyContinue
                        continue
                    }
                    try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction Stop }
                    catch { Log 'INFO' ('ResetServerAddresses ' + $a.Name + ': ' + $_.Exception.Message) }
                    $ns2 = [string](Get-ItemProperty -Path ($rk0 + $a.InterfaceGuid) -ErrorAction SilentlyContinue).NameServer
                    if (-not $ns2) {
                        Log 'OK' ('verificado: ' + $a.Name + ' vuelve a DNS automatico')
                        Remove-Item -Path $bak -Force -ErrorAction SilentlyContinue
                        $cambio = $true
                    } else {
                        Log 'FALLO' ('el DNS de ' + $a.Name + ' sigue fijo en ' + $ns2)
                        $code = 1
                    }
                } else {
                    if (($act -join ',') -eq ($dest -join ',')) {
                        Log 'OK' ('ya estaba: ' + $a.Name + ' usa ' + ($dest -join ', '))
                        Remove-Item -Path $bak -Force -ErrorAction SilentlyContinue
                        continue
                    }
                    try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $dest -ErrorAction Stop }
                    catch { Log 'INFO' ('Set-DnsClientServerAddress ' + $a.Name + ': ' + $_.Exception.Message) }
                    $nuevo = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
                    if (($nuevo -join ',') -eq ($dest -join ',')) {
                        Log 'OK' ('verificado: ' + $a.Name + ' vuelve a ' + ($dest -join ', '))
                        Remove-Item -Path $bak -Force -ErrorAction SilentlyContinue
                        $cambio = $true
                    } else {
                        Log 'FALLO' ('no se pudo restaurar el DNS de ' + $a.Name)
                        $code = 1
                    }
                }
            }
            if ($cambio) { Clear-DnsClientCache; & ipconfig /flushdns | Out-Null }
            elseif ($code -eq 0) {
                if ($sinCopia) { Say '  No hay copia de tu DNS anterior, no se cambio nada.' 'Yellow'; $code = 2 }
                else { $code = 5 }
            }
        }
    }

    'TIMER_ON' {
        # En Windows 11 el temporizador es por programa: sin esta clave, el pedido de BrioFondo no llega a los juegos.
        $kk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'
        $glob = (Get-ItemProperty -Path $kk -ErrorAction SilentlyContinue).GlobalTimerResolutionRequests
        $globOk = ($glob -eq 1)
        if (-not $globOk) {
            New-ItemProperty -Path $kk -Name 'GlobalTimerResolutionRequests' -Value 1 -PropertyType DWord -Force | Out-Null
            if ((Get-ItemProperty -Path $kk -ErrorAction SilentlyContinue).GlobalTimerResolutionRequests -eq 1) { Log 'OK' 'verificado: GlobalTimerResolutionRequests = 1 (el temporizador vale para todo el sistema, se aplica al reiniciar)' }
            else { Log 'FALLO' 'no se pudo escribir GlobalTimerResolutionRequests'; $code = 1 }
        }
        # El pedido de 0.5 ms lo hace BrioFondo, el programa de Brio en segundo plano, mientras esta abierto
        $r = Fondo-On 'timer' 'temporizador a 0.5ms'
        if ($r -ge 1) { $code = 1 } elseif (($r -eq 5) -and $globOk -and ($code -ne 1)) { $code = 5 }
    }

    'TIMER_OFF' {
        $kk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'
        $hayGlob = ($null -ne (Get-ItemProperty -Path $kk -ErrorAction SilentlyContinue).GlobalTimerResolutionRequests)
        $r = Fondo-Off 'timer' 'temporizador'
        if ($r -ge 1) { $code = 1 }
        if ($hayGlob) {
            Remove-ItemProperty -Path $kk -Name 'GlobalTimerResolutionRequests' -ErrorAction SilentlyContinue
            if ($null -ne (Get-ItemProperty -Path $kk -ErrorAction SilentlyContinue).GlobalTimerResolutionRequests) { Log 'FALLO' 'no se pudo borrar GlobalTimerResolutionRequests'; $code = 1 }
            else { Log 'OK' 'verificado: GlobalTimerResolutionRequests borrado (Windows vuelve a su valor por defecto)' }
        }
        elseif ($r -eq 5) { $code = 5 }
    }

    'KBD_ON' { $code = Fondo-On 'teclado' 'destrabador de teclado' }

    'KBD_OFF' { $code = Fondo-Off 'teclado' 'destrabador de teclado' }

    'FOCO_ON' { $code = Fondo-On 'foco' 'modo foco' }

    'FOCO_OFF' { $code = Fondo-Off 'foco' 'modo foco' }
    'FSM_ON' { $code = Scm-On }
    'FSM_OFF' { $code = Scm-Off }
    'PTR_ON' { $code = Puntero-On ([int]$XDato) }
    'PTR_OFF' { $code = Puntero-Off }
    'ESC_ON' { $code = Escala-On ([int]$XDato) }
    'ESC_OFF' { $code = Escala-Off }

    'RAM_ON' { $code = Fondo-On 'ram' 'limpiador de RAM (vacia la memoria en espera con menos de 1024 MB libres)' }

    'RAM_OFF' { $code = Fondo-Off 'ram' 'limpiador de RAM' }

    { $_ -eq 'CPU_ON' -or $_ -eq 'CPU_OFF' } {
        # Mismos valores que QuickCPU (modo AC): Core parking 100, Frequency scaling 0, Turbo boost 100, Performance 100
        $g = [regex]::Match((& powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}').Value
        if (-not $g) {
            Log 'FALLO' 'no se pudo leer el plan de energia activo'
            $code = 1
        } else {
            $sub = '54533251-82be-4824-96c1-47b60b740d00'
            $cfg = @(
                @{ Nom = 'nucleos activos (core parking)'; Cfg = '0cc5b647-c1df-4637-891a-dec35c318583'; Val = 100 },
                @{ Nom = 'estado minimo del procesador (frequency scaling)'; Cfg = '893dee8e-2bef-41e0-89c6-b55d0929964c'; Val = 0 },
                @{ Nom = 'turbo boost'; Cfg = '45bcc044-d885-43e2-8605-ee0ec6e96b59'; Val = 100 },
                @{ Nom = 'rendimiento (preferencia energia-rendimiento, 0 = maximo)'; Cfg = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; Val = 0 },
                # Extras: si alguno no existe en esta PC (depende del procesador y de Windows) se saltea sin dar error
                @{ Nom = 'estado maximo del procesador'; Cfg = 'bc5038f7-23e0-4960-96da-33abaf5935ec'; Val = 100; Opc = $true },
                @{ Nom = 'modo del turbo (2 = agresivo)'; Cfg = 'be337238-6d82-4146-a960-4f3749d470c7'; Val = 2; Opc = $true },
                @{ Nom = 'subida de velocidad (2 = rapida, Rocket)'; Cfg = '465e1f50-b610-473a-ab58-00d1077dc418'; Val = 2; Opc = $true },
                @{ Nom = 'enfriamiento (1 = ventiladores primero, activo)'; Cfg = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'; Val = 1; Opc = $true }
            )
            $dir = Join-Path $env:ProgramData 'Brio'
            $bak = Join-Path $dir ('cpu_' + $g + '.txt')
            function LeerAc($id) {
                $o = & powercfg /query $g $sub $id | Out-String
                $m = [regex]::Matches($o, '0x[0-9a-fA-F]{8}')
                if ($m.Count -lt 2) { return $null }
                return [Convert]::ToInt32($m[$m.Count - 2].Value.Substring(2), 16)
            }
            function LeerReg($id) {
                $rk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $g + '\' + $sub + '\' + $id
                return (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue).ACSettingIndex
            }
            # Valor por defecto que Windows trae para este plan (sirve si no hay copia de tu valor anterior)
            function DefPlan($id) {
                $rk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\' + $sub + '\' + $id + '\DefaultPowerSchemeValues\' + $g
                return (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue).ACSettingIndex
            }
            function Actual($id) {
                $x = LeerAc $id
                if ($null -eq $x) { $x = LeerReg $id }
                return $x
            }
            function Poner($c, $val) {
                $antes = Actual $c.Cfg
                $out = (& powercfg /setacvalueindex $g $sub $c.Cfg $val 2>&1 | Out-String).Trim()
                $a = $LASTEXITCODE
                $q = LeerAc $c.Cfg
                $r = LeerReg $c.Cfg
                if (($q -eq $val) -or ($r -eq $val)) { return $true }
                $raw = ''
                if ($null -eq $q) { $raw = ((& powercfg /query $g $sub $c.Cfg 2>&1 | Out-String) -replace '\s+', ' ') }
                if ($raw.Length -gt 300) { $raw = $raw.Substring(0, 300) }
                Log 'INFO' ('detalle ' + $c.Nom + ': codigo de powercfg=' + $a + ', antes=' + $antes + ', pedido=' + $val + ', leido con powercfg=' + $q + ', leido en el registro=' + $r + ', mensaje=' + ($out -replace '\s+', ' ') + ' ' + $raw)
                return $false
            }
            # Los extras que no existen en esta PC se sacan de la lista
            $cfg = @($cfg | Where-Object { (-not $_.Opc) -or ($null -ne (Actual $_.Cfg)) })
            if ($XAct -eq 'CPU_ON') {
                $faltan = @($cfg | Where-Object { (Actual $_.Cfg) -ne $_.Val })
                if ($faltan.Count -eq 0) {
                    Log 'OK' ('ya estaba: Modo Nitro del procesador en el plan ' + $g)
                    # Marca de "aplicado" para que la app lo muestre y Restaurar lo limpie
                    if (-not (Test-Path $bak)) {
                        if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null; Proteger-Carpeta $dir }
                        Set-Content -Path $bak -Value @(foreach ($c in $cfg) { $c.Cfg + '=' + (Actual $c.Cfg) })
                    }
                    $code = 5
                } else {
                    $sinCopia = $false
                    if (Test-Path $bak) {
                        Log 'INFO' ('ya existia una copia de tus valores anteriores, se conserva: ' + $bak)
                        # Si la copia es de una version vieja del script, se le suman los ajustes nuevos con su valor de ahora
                        $tiene = @(Get-Content $bak | ForEach-Object { ($_ -split '=')[0] })
                        $suma = @(foreach ($c in $cfg) { if ($tiene -notcontains $c.Cfg) { $c.Cfg + '=' + (Actual $c.Cfg) } })
                        if ($suma.Count -gt 0) { Add-Content -Path $bak -Value $suma; Log 'INFO' ('se sumaron ' + $suma.Count + ' ajustes nuevos a la copia de tus valores anteriores') }
                    } else {
                        if (-not (Test-Path $dir)) {
                            New-Item -Path $dir -ItemType Directory -Force | Out-Null
                            Proteger-Carpeta $dir
                        }
                        $lineas = @(foreach ($c in $cfg) { $v = Actual $c.Cfg; if ($null -eq $v) { Log 'AVISO' ('no se pudo leer tu valor anterior de ' + $c.Nom + ': al restaurar se usara el valor de fabrica de Windows'); continue }; $c.Cfg + '=' + $v })
                        Set-Content -Path $bak -Value $lineas
                        if (Test-Path $bak) { Log 'INFO' ('copia de tus valores anteriores guardada en ' + $bak) }
                        else { Log 'FALLO' 'no se pudo guardar la copia de tus valores anteriores, no se cambio nada'; $code = 1; $sinCopia = $true }
                    }
                    if (-not $sinCopia) {
                        foreach ($c in $cfg) {
                            if ((Actual $c.Cfg) -eq $c.Val) { Log 'OK' ('ya estaba: ' + $c.Nom + ' = ' + $c.Val); continue }
                            if (Poner $c $c.Val) { Log 'OK' ('verificado: ' + $c.Nom + ' = ' + $c.Val + ' en el plan ' + $g) }
                            else { Log 'FALLO' ('no se pudo verificar ' + $c.Nom); $code = 1 }
                        }
                        & powercfg /setactive $g
                    }
                }
            } else {
                # Sin copia (o con una copia incompleta), cada ajuste que falte vuelve al valor de fabrica de Windows
                if (-not (Test-Path $bak)) { Log 'AVISO' 'no hay copia de tus valores anteriores para este plan: los ajustes de Nitro vuelven a los valores de fabrica de Windows' }
                {
                    $guardado = @{}
                    if (Test-Path $bak) {
                        foreach ($l in (Get-Content $bak)) {
                            $p = $l -split '='
                            if ($p.Count -eq 2 -and $p[1] -match '^\d+$') { $guardado[$p[0]] = [int]$p[1] }
                        }
                    }
                    $hizo = $false
                    foreach ($c in $cfg) {
                        if (-not $guardado.ContainsKey($c.Cfg)) {
                            $def = DefPlan $c.Cfg
                            if ($null -eq $def) { continue }
                            $guardado[$c.Cfg] = [int]$def
                            Log 'AVISO' ('no hay copia de tu valor anterior de ' + $c.Nom + ', lo pongo al valor de fabrica de Windows (' + $def + ')')
                        }
                        $val = $guardado[$c.Cfg]
                        if ((Actual $c.Cfg) -eq $val) { Log 'OK' ('ya estaba: ' + $c.Nom + ' = ' + $val); continue }
                        $hizo = $true
                        if (Poner $c $val) { Log 'OK' ('verificado: ' + $c.Nom + ' = ' + $val + ' (restaurado)') }
                        else { Log 'FALLO' ('no se pudo restaurar ' + $c.Nom); $code = 1 }
                    }
                    foreach ($c in $cfg) { if (-not $guardado.ContainsKey($c.Cfg)) { Log 'AVISO' ('no hay copia de tu valor anterior de ' + $c.Nom + ', queda como esta (ajustalo a mano si hace falta)') } }
                    if ($hizo) { & powercfg /setactive $g }
                    elseif ($code -eq 0) { $code = 5 }
                    if (($code -ne 1) -and (Test-Path $bak)) { Remove-Item -Path $bak -Force }
                }
            }
        }
    }

    { $_ -eq 'IDLE_ON' -or $_ -eq 'IDLE_OFF' } {
        # Estados de reposo del procesador (C-states): ajuste "Processor idle disable" (IDLEDISABLE) del plan activo.
        # 1 = el procesador no entra en reposo, 0 = como viene en Windows. Viene oculto: se destapa con powercfg -attributes.
        # Antes de cambiarlo se guardan los valores de ahora (corriente, bateria y si estaba oculto) en ProgramData\Brio\idle_<plan>.txt
        $g = [regex]::Match((& powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}').Value
        if (-not $g) {
            Log 'FALLO' 'no se pudo leer el plan de energia activo'
            $code = 1
        } else {
            $sub = '54533251-82be-4824-96c1-47b60b740d00'
            $id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'
            $rk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $g + '\' + $sub + '\' + $id
            $ak = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\' + $sub + '\' + $id
            $dir = Join-Path $env:ProgramData 'Brio'
            $bak = Join-Path $dir ('idle_' + $g + '.txt')
            # Valores de ahora: @{ Ac; Dc } (powercfg los muestra al final: primero corriente, despues bateria)
            function LeerIdle {
                $o = & powercfg /query $g $sub $id 2>$null | Out-String
                $m = [regex]::Matches($o, '0x[0-9a-fA-F]{8}')
                if (($LASTEXITCODE -eq 0) -and ($m.Count -ge 2)) {
                    return @{ Ac = [Convert]::ToInt32($m[$m.Count - 2].Value.Substring(2), 16); Dc = [Convert]::ToInt32($m[$m.Count - 1].Value.Substring(2), 16) }
                }
                $p = Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue
                $ac = $(if ($p -and ($null -ne $p.ACSettingIndex)) { [int]$p.ACSettingIndex } else { 0 })
                $dc = $(if ($p -and ($null -ne $p.DCSettingIndex)) { [int]$p.DCSettingIndex } else { 0 })
                return @{ Ac = $ac; Dc = $dc }
            }
            function PonerIdle([int]$ac, [int]$dc) {
                & powercfg /setacvalueindex $g $sub $id $ac 2>&1 | Out-Null
                $a = $LASTEXITCODE
                & powercfg /setdcvalueindex $g $sub $id $dc 2>&1 | Out-Null
                $d = $LASTEXITCODE
                $v = LeerIdle
                return (($a -eq 0) -and ($d -eq 0) -and ($v.Ac -eq $ac) -and ($v.Dc -eq $dc))
            }
            if (-not (Test-Path -LiteralPath $ak)) {
                Log 'OMITIDO' 'este Windows no tiene el ajuste Processor idle disable'
                $code = 2
            } elseif ($XAct -eq 'IDLE_ON') {
                $ahora = LeerIdle
                if (($ahora.Ac -eq 1) -and ($ahora.Dc -eq 1)) {
                    Log 'OK' ('ya estaba: estados de reposo del procesador apagados en el plan ' + $g)
                    $code = 5
                } else {
                    $sinCopia = $false
                    if (Test-Path $bak) { Log 'INFO' ('ya existia una copia de tus valores anteriores, se conserva: ' + $bak) }
                    else {
                        if (-not (Test-Path $dir)) {
                            New-Item -Path $dir -ItemType Directory -Force | Out-Null
                            Proteger-Carpeta $dir
                        }
                        $attr = (Get-ItemProperty -Path $ak -ErrorAction SilentlyContinue).Attributes
                        Set-Content -Path $bak -Value @(('ac=' + $ahora.Ac), ('dc=' + $ahora.Dc), ('attr=' + $(if ($null -ne $attr) { [int]$attr } else { '' })))
                        if (Test-Path $bak) { Log 'INFO' ('copia de tus valores anteriores guardada en ' + $bak + ' (corriente ' + $ahora.Ac + ', bateria ' + $ahora.Dc + ', atributos ' + $attr + ')') }
                        else { Log 'FALLO' 'no se pudo guardar la copia de tus valores anteriores, no se cambio nada'; $code = 1; $sinCopia = $true }
                    }
                    if (-not $sinCopia) {
                        & powercfg -attributes $sub $id -ATTRIB_HIDE 2>&1 | Out-Null
                        Log 'INFO' ('powercfg -attributes -ATTRIB_HIDE termino con codigo ' + $LASTEXITCODE)
                        if (PonerIdle 1 1) { Log 'OK' ('verificado: estados de reposo del procesador apagados (corriente 1, bateria 1) en el plan ' + $g) }
                        else { Log 'FALLO' 'no se pudo verificar el ajuste Processor idle disable'; $code = 1 }
                        & powercfg /setactive $g
                    }
                }
            } else {
                $ac = 0; $dc = 0; $attr = $null
                if (Test-Path $bak) {
                    foreach ($l in (Get-Content $bak)) {
                        if ($l -match '^ac=(\d+)$') { $ac = [int]$Matches[1] }
                        elseif ($l -match '^dc=(\d+)$') { $dc = [int]$Matches[1] }
                        elseif ($l -match '^attr=(\d+)$') { $attr = [int]$Matches[1] }
                    }
                } else { Log 'INFO' 'no hay copia de tus valores anteriores: se pone el valor de Windows (0, el procesador puede entrar en reposo)' }
                $ahora = LeerIdle
                if (($ahora.Ac -eq $ac) -and ($ahora.Dc -eq $dc)) {
                    Log 'OK' ('ya estaba: Processor idle disable = corriente ' + $ac + ', bateria ' + $dc)
                    $code = 5
                } elseif (PonerIdle $ac $dc) {
                    Log 'OK' ('verificado: Processor idle disable = corriente ' + $ac + ', bateria ' + $dc + ' (restaurado)')
                    & powercfg /setactive $g
                } else { Log 'FALLO' 'no se pudo restaurar el ajuste Processor idle disable'; $code = 1 }
                # Si venia oculto (bit 1 de Attributes), se vuelve a ocultar
                if (($null -ne $attr) -and (($attr -band 1) -ne 0)) { & powercfg -attributes $sub $id +ATTRIB_HIDE 2>&1 | Out-Null }
                if (($code -ne 1) -and (Test-Path $bak)) { Remove-Item -Path $bak -Force }
            }
        }
    }

    { $_ -eq 'NB_ON' -or $_ -eq 'NB_OFF' } {
        # Solo cambia los valores "a bateria" (DC) del plan activo: enchufada la notebook rinde igual que antes
        $g = [regex]::Match((& powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}').Value
        $bat = $false
        try { $bat = (@(Get-CimInstance Win32_Battery -ErrorAction Stop).Count -gt 0) } catch { }
        $dir = Join-Path $env:ProgramData 'Brio'
        $bak = Join-Path $dir ('nb_' + $g + '.txt')
        if (-not $g) {
            Log 'FALLO' 'no se pudo leer el plan de energia activo'
            $code = 1
        } elseif (($XAct -eq 'NB_ON') -and (-not $bat)) {
            Log 'OMITIDO' 'esta PC no tiene bateria: es para notebooks'
            Say '  Tu PC no tiene bateria: esto es para notebooks.' 'Yellow'
            $code = 2
        } else {
            $sp = '54533251-82be-4824-96c1-47b60b740d00'
            # Si alguno no existe en esta PC (depende del procesador y de Windows) se saltea sin dar error
            $cfg = @(
                @{ Nom = 'turbo a bateria (3 = eficiente)'; Sub = $sp; Cfg = 'be337238-6d82-4146-a960-4f3749d470c7'; Val = 3 },
                @{ Nom = 'preferencia energia-rendimiento a bateria (70 = prioriza la bateria)'; Sub = $sp; Cfg = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; Val = 70 },
                @{ Nom = 'enfriamiento a bateria (0 = baja la velocidad antes de prender los ventiladores)'; Sub = $sp; Cfg = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'; Val = 0 },
                @{ Nom = 'ahorro de bateria automatico (30 por ciento)'; Sub = 'de830923-a562-41af-a086-e3a2c6bad2da'; Cfg = 'e69653ca-cf7f-4f05-aa73-cb833fa90ad4'; Val = 30 }
            )
            function LeerDc($c) {
                $o = & powercfg /query $g $c.Sub $c.Cfg | Out-String
                $m = [regex]::Matches($o, '0x[0-9a-fA-F]{8}')
                if ($m.Count -lt 2) { return $null }
                return [Convert]::ToInt32($m[$m.Count - 1].Value.Substring(2), 16)
            }
            function LeerRegDc($c) {
                $rk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $g + '\' + $c.Sub + '\' + $c.Cfg
                return (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue).DCSettingIndex
            }
            function ActualDc($c) {
                $x = LeerDc $c
                if ($null -eq $x) { $x = LeerRegDc $c }
                return $x
            }
            function PonerDc($c, $val) {
                & powercfg /setdcvalueindex $g $c.Sub $c.Cfg $val 2>&1 | Out-Null
                return (((LeerDc $c) -eq $val) -or ((LeerRegDc $c) -eq $val))
            }
            $cfg = @($cfg | Where-Object { $null -ne (ActualDc $_) })
            if ($XAct -eq 'NB_ON') {
                $faltan = @($cfg | Where-Object { (ActualDc $_) -ne $_.Val })
                if ($cfg.Count -eq 0) {
                    Log 'OMITIDO' 'este plan de energia no tiene ninguno de estos ajustes'
                    $code = 2
                } elseif ($faltan.Count -eq 0) {
                    Log 'OK' ('ya estaba: bateria priorizada en el plan ' + $g)
                    $code = 5
                } else {
                    $sinCopia = $false
                    if (Test-Path $bak) {
                        Log 'INFO' ('ya existia una copia de tus valores anteriores, se conserva: ' + $bak)
                    } else {
                        if (-not (Test-Path $dir)) {
                            New-Item -Path $dir -ItemType Directory -Force | Out-Null
                            Proteger-Carpeta $dir
                        }
                        Set-Content -Path $bak -Value @(foreach ($c in $cfg) { $c.Cfg + '=' + (ActualDc $c) })
                        if (Test-Path $bak) { Log 'INFO' ('copia de tus valores anteriores guardada en ' + $bak) }
                        else { Log 'FALLO' 'no se pudo guardar la copia de tus valores anteriores, no se cambio nada'; $code = 1; $sinCopia = $true }
                    }
                    if (-not $sinCopia) {
                        foreach ($c in $cfg) {
                            if ((ActualDc $c) -eq $c.Val) { Log 'OK' ('ya estaba: ' + $c.Nom + ' = ' + $c.Val); continue }
                            if (PonerDc $c $c.Val) { Log 'OK' ('verificado: ' + $c.Nom + ' = ' + $c.Val + ' en el plan ' + $g) }
                            else { Log 'FALLO' ('no se pudo verificar ' + $c.Nom); $code = 1 }
                        }
                        & powercfg /setactive $g
                    }
                }
            } else {
                if (-not (Test-Path $bak)) {
                    Log 'OMITIDO' 'no hay copia de tus valores anteriores para este plan, no se cambio nada'
                    Say '  No hay copia de tus valores anteriores, no se cambio nada.' 'Yellow'
                    $code = 2
                } else {
                    $guardado = @{}
                    foreach ($l in (Get-Content $bak)) {
                        $pz = $l -split '='
                        if ($pz.Count -eq 2 -and $pz[1] -match '^\d+$') { $guardado[$pz[0]] = [int]$pz[1] }
                    }
                    $hizo = $false
                    foreach ($c in $cfg) {
                        if (-not $guardado.ContainsKey($c.Cfg)) { continue }
                        $val = $guardado[$c.Cfg]
                        if ((ActualDc $c) -eq $val) { Log 'OK' ('ya estaba: ' + $c.Nom + ' = ' + $val); continue }
                        $hizo = $true
                        if (PonerDc $c $val) { Log 'OK' ('verificado: ' + $c.Nom + ' = ' + $val + ' (restaurado)') }
                        else { Log 'FALLO' ('no se pudo restaurar ' + $c.Nom); $code = 1 }
                    }
                    if ($hizo) { & powercfg /setactive $g }
                    elseif ($code -eq 0) { $code = 5 }
                    if ($code -ne 1) { Remove-Item -Path $bak -Force }
                }
            }
        }
    }

    'SPI' {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SpiNative {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);
}
'@
        $flags = 3
        $M = [System.Runtime.InteropServices.Marshal]
        foreach ($t in ($XDato -split ';')) {
            if (-not $t) { continue }
            $p = $t -split ':'
            $r = $false
            switch ($p[0]) {
                'P' { $r = [SpiNative]::SystemParametersInfo([Convert]::ToUInt32($p[1], 16), 0, [IntPtr][int]$p[2], $flags) }
                'U' { $r = [SpiNative]::SystemParametersInfo([Convert]::ToUInt32($p[1], 16), [uint32]$p[2], [IntPtr]::Zero, $flags) }
                'M' {
                    $buf = $M::AllocHGlobal(12)
                    0..2 | ForEach-Object { $M::WriteInt32($buf, 4 * $_, [int]$p[$_ + 1]) }
                    $r = [SpiNative]::SystemParametersInfo(4, 0, $buf, $flags)
                    $M::FreeHGlobal($buf)
                }
            }
            if ($r) { Log 'OK' ('SystemParametersInfo ' + $t) }
            else { Log 'FALLO' ('SystemParametersInfo ' + $t); $code = 1 }
        }
    }

    'AV_STATUS' {
        if (Test-AvOff) { $code = 10 } else { $code = 0 }
    }

    # Antivirus apagado (opcion avx, v1.0.17): SOLO la directiva oficial "Desactivar la proteccion en tiempo real" (la de gpedit.msc).
    # No toca SmartScreen, la nube ni los analisis a mano, y no intenta saltear la Proteccion contra alteraciones: esa la apaga la
    # persona en Seguridad de Windows. Si esta prendida, Windows ignora la directiva: no se escribe nada.
    'AVX_SI' {
        $rt = 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'
        $s = $null; try { $s = Get-MpComputerStatus -ErrorAction Stop } catch { }
        if ((-not $s) -or ([string]$s.AMRunningMode -match '(?i)passive|pasivo|not running')) {
            Log 'OMITIDO' 'Defender no esta protegiendo esta PC (hay otro antivirus o ya estaba apagado): no se cambio nada'
            Say 'XMSG|Defender no esta activo en esta PC: te protege otro antivirus o ya estaba apagado. No se cambio nada.'
            $code = 2
        } elseif ($s.IsTamperProtected -eq $true) {
            Log 'FALLO' 'la Proteccion contra alteraciones esta encendida: Windows ignora la directiva, no se cambio nada'
            Say 'XMSG|El antivirus sigue encendido: primero apaga la Proteccion contra alteraciones en Seguridad de Windows y volve a aplicar.'
            $script:FalloAnotado = $true
            $code = 1
        } else {
            $ya = (Reg-Igual (Reg-Leer $rt 'DisableRealtimeMonitoring') '1' '') -and ($s.RealTimeProtectionEnabled -eq $false)
            Reg-Set $rt 'DisableRealtimeMonitoring' 'REG_DWORD' '1'
            if ($ya) { $code = 5 }
            elseif (-not (Reg-Igual (Reg-Leer $rt 'DisableRealtimeMonitoring') '1' '')) { $script:FalloAnotado = $true; $code = 1 }
            else {
                # Defender lee la directiva solo, a los pocos segundos. Si no, la toma al reiniciar.
                for ($i = 0; $i -lt 10; $i++) {
                    try { $s = Get-MpComputerStatus -ErrorAction Stop } catch { $s = $null }
                    if ($s -and ($s.RealTimeProtectionEnabled -eq $false)) { break }
                    Start-Sleep -Seconds 2
                }
                if ($s -and ($s.RealTimeProtectionEnabled -eq $false)) { Log 'OK' 'verificado: proteccion en tiempo real apagada' }
                else {
                    Log 'PENDIENTE' 'la directiva quedo puesta: Defender la toma al reiniciar la PC'
                    $script:Reinicio = $true
                    $code = 6
                }
            }
        }
    }

    'AVX_NO' {
        $rt = 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'
        $s = $null; try { $s = Get-MpComputerStatus -ErrorAction Stop } catch { }
        $ya = (-not (Reg-Leer $rt 'DisableRealtimeMonitoring')) -and $s -and ($s.RealTimeProtectionEnabled -eq $true)
        Reg-Del $rt 'DisableRealtimeMonitoring'
        if ($ya) { $code = 5 }
        elseif ($s -and ([string]$s.AMRunningMode -match '(?i)passive|pasivo')) { Log 'OK' 'directiva quitada; ahora te protege otro antivirus y Windows deja Defender en pausa' }
        else {
            try { Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop } catch { Log 'INFO' ('Defender todavia no acepto el cambio: ' + ($_.Exception.Message -replace '\s+', ' ')) }
            for ($i = 0; $i -lt 10; $i++) {
                try { $s = Get-MpComputerStatus -ErrorAction Stop } catch { $s = $null }
                if ($s -and ($s.RealTimeProtectionEnabled -eq $true)) { break }
                Start-Sleep -Seconds 2
            }
            if ($s -and ($s.RealTimeProtectionEnabled -eq $true)) { Log 'OK' 'verificado: proteccion en tiempo real encendida' }
            else {
                Log 'PENDIENTE' 'la directiva ya se quito: Defender se prende al reiniciar la PC'
                $script:Reinicio = $true
                $code = 6
            }
        }
    }

    # Antivirus con menos CPU: analisis con tope de 5 % de CPU y prioridad baja (Defender sigue encendido).
    # 5 es el minimo que acepta Microsoft (de 5 a 100): 0 no es "nada", es SIN tope, y 1 no es un valor valido.
    # Los otros dos hacen que el tope valga tambien para los analisis que pedis vos y para los que corren con la PC quieta
    # (los Defender viejos no los tienen: ahi se ponen los que haya).
    'AV_LIGHT' {
        $marca = Join-Path $env:ProgramData 'Brio\antivirus_liviano.txt'
        $quiero = @{ ScanAvgCPULoadFactor = 5; EnableLowCpuPriority = $true }
        $hay = (Get-Command Set-MpPreference).Parameters
        foreach ($n in 'ThrottleForScheduledScanOnly', 'DisableCpuThrottleOnIdleScans') { if ($hay.ContainsKey($n)) { $quiero[$n] = $false } }
        $faltan = { $m = Get-MpPreference; @($quiero.Keys | Where-Object { $m.$_ -ne $quiero[$_] }) }
        if (@(& $faltan).Count -eq 0) {
            Log 'OK' 'ya estaba: todos los analisis con tope de CPU de 5 por ciento y prioridad baja'
            $code = 5
        } else {
            try { Set-MpPreference @quiero -ErrorAction Stop }
            catch { Log 'FALLO' ('Set-MpPreference: ' + $_.Exception.Message); $code = 1 }
            $f = @(& $faltan)
            if ($f.Count -eq 0) { Log 'OK' 'verificado: todos los analisis con tope de CPU de 5 por ciento y prioridad baja' }
            else { Log 'FALLO' ('no se pudo verificar el limite de CPU del antivirus: ' + ($f -join ', ')); $code = 1 }
        }
        # Con esta marca la app sabe que es la version nueva (sin ella sale "Desactualizada")
        if ($code -ne 1) {
            $dir = Split-Path -Parent $marca
            if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null; Proteger-Carpeta $dir }
            Set-Content -LiteralPath $marca -Value '2'
        }
    }

    'AV_LIGHT_R' {
        $quiero = @{ ScanAvgCPULoadFactor = 50; EnableLowCpuPriority = $false }
        $hay = (Get-Command Set-MpPreference).Parameters
        foreach ($n in 'ThrottleForScheduledScanOnly', 'DisableCpuThrottleOnIdleScans') { if ($hay.ContainsKey($n)) { $quiero[$n] = $true } }
        $faltan = { $m = Get-MpPreference; @($quiero.Keys | Where-Object { $m.$_ -ne $quiero[$_] }) }
        Remove-Item -LiteralPath (Join-Path $env:ProgramData 'Brio\antivirus_liviano.txt') -Force -ErrorAction SilentlyContinue
        if (@(& $faltan).Count -eq 0) {
            Log 'OK' 'ya estaba: limite de CPU del antivirus original'
            $code = 5
        } else {
            try { Set-MpPreference @quiero -ErrorAction Stop }
            catch { Log 'FALLO' ('Set-MpPreference: ' + $_.Exception.Message); $code = 1 }
            if (@(& $faltan).Count -eq 0) { Log 'OK' 'verificado: limite de CPU del antivirus restaurado' }
            else { Log 'FALLO' 'no se pudo verificar el limite de CPU del antivirus'; $code = 1 }
        }
    }

    'VBS_FEATS_OFF' {
        $lista = 'Microsoft-Hyper-V-All', 'Microsoft-Hyper-V', 'VirtualMachinePlatform', 'Microsoft-Windows-Subsystem-Linux', 'HypervisorPlatform', 'Containers'
        $feats = Get-FeatMap
        $activas = @($lista | Where-Object { $feats.ContainsKey($_) -and ([string]$feats[$_] -notlike 'Disable*') })
        foreach ($f in $lista) { if (-not $feats.ContainsKey($f)) { Log 'OMITIDO' ('la caracteristica ' + $f + ' no existe en esta PC') } }
        if ($activas.Count -eq 0) {
            Log 'OK' 'ya estaba: ninguna caracteristica de virtualizacion esta activa'
            $code = 5
        } else {
            foreach ($f in $activas) {
                try { Disable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -ErrorAction Stop | Out-Null }
                catch { Log 'FALLO' ($f + ': ' + $_.Exception.Message); $code = 1 }
            }
            $despues = Get-FeatMap
            foreach ($f in $activas) {
                $y = [string]$despues[$f]
                if ($y -like 'Disable*') { Log 'OK' ($f + ' desactivada (' + $y + ')') }
                else { Log 'FALLO' ($f + ' quedo en estado ' + $y); $code = 1 }
            }
        }
    }

    # Anota cuando se apago VBS. Asi la tarjeta distingue "falta reiniciar" (aplicado hace poco) de "ya reinicie y Windows lo volvio a encender".
    'VBS_MARCA' {
        $dir = Join-Path $env:ProgramData 'Brio'
        try {
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            Set-Content -LiteralPath (Join-Path $dir 'vbs_apagado.txt') -Value ((Get-Date).ToString('o')) -ErrorAction Stop
        } catch { Log 'OMITIDO' ('no se pudo anotar cuando se apago VBS: ' + $_.Exception.Message) }
    }
    'VBS_MARCA_OFF' {
        Remove-Item -LiteralPath (Join-Path (Join-Path $env:ProgramData 'Brio') 'vbs_apagado.txt') -Force -ErrorAction SilentlyContinue
    }

    'PRIO_ON' {
        $ifeo ='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\'
        # Procesos de Windows: cambiarles la prioridad puede trabar o colgar la PC.
        $prioNo = @('system', 'idle', 'registry', 'smss', 'csrss', 'wininit', 'winlogon', 'services', 'lsass', 'lsaiso', 'svchost', 'dwm', 'explorer', 'audiodg', 'fontdrvhost', 'sihost', 'ctfmon', 'conhost', 'taskmgr', 'spoolsv', 'searchindexer', 'msmpeng', 'runtimebroker', 'dllhost', 'rundll32', 'cmd', 'powershell', 'pwsh')
        # Cada nombre es el proceso del juego tal como aparece en el Administrador de tareas, sin el .exe.
        $exes = New-Object System.Collections.Generic.List[string]
        foreach ($e in (([string]$env:PRIOJ) -split ',')) {
            $txt = $e.Trim().Trim('"').Trim()
            if (-not $txt) { continue }
            $txt = $txt -replace '(?i)\.exe$', ''
            if (($txt -notmatch '^[^\\/:*?"<>|=;,\[\]]{1,100}$') -or ($txt -match '^[. ]+$')) { Log 'OMITIDO' ('nombre de proceso no valido: "' + $txt + '"'); Say ('  "' + $txt + '" no es un nombre de proceso valido, se salteo.') 'Yellow' }
            elseif ($prioNo -contains $txt.ToLower()) { Log 'OMITIDO' ('"' + $txt + '" es de Windows, no se toca'); Say ('  "' + $txt + '" es un proceso de Windows, no se toca.') 'Yellow' }
            else { $exes.Add($txt + '.exe') }
        }
        $exes = @($exes | Sort-Object -Unique)
        if ($exes.Count -eq 0) {
            Log 'OMITIDO' 'no se escribio ningun juego valido'
            $code = 2
        } else {
            $hizo = 0
            foreach ($x in $exes) {
                $po = $ifeo + $x + '\PerfOptions'
                $p = Get-ItemProperty -LiteralPath $po -ErrorAction SilentlyContinue
                if ($p -and $p.CpuPriorityClass -eq 3) { Log 'OK' ('ya estaba: ' + $x + ' con prioridad alta'); continue }
                New-Item -Path $po -Force | Out-Null
                New-ItemProperty -LiteralPath $po -Name 'CpuPriorityClass' -Value 3 -PropertyType DWord -Force | Out-Null
                New-ItemProperty -LiteralPath $po -Name 'BrioPrioridad' -Value 1 -PropertyType DWord -Force | Out-Null
                if ((Get-ItemProperty -LiteralPath $po -ErrorAction SilentlyContinue).CpuPriorityClass -eq 3) { $hizo++; Log 'OK' ('verificado: ' + $x + ' arranca con prioridad alta') }
                else { Log 'FALLO' ('no se pudo dar prioridad alta a ' + $x); $code = 1 }
            }
            # Desde la app, la lista de juegos es la que manda: a los que sacaste de la lista se les quita la prioridad.
            if ($env:PRIOSYNC -eq '1') {
                foreach ($k in @(Get-ChildItem -LiteralPath $ifeo -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty -LiteralPath ($_.PSPath + '\PerfOptions') -ErrorAction SilentlyContinue).BrioPrioridad -eq 1 })) {
                    if ($exes -contains $k.PSChildName) { continue }
                    Remove-Item -LiteralPath ($k.PSPath + '\PerfOptions') -Recurse -Force -ErrorAction SilentlyContinue
                    $resto = Get-Item -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
                    if ($resto -and ($resto.SubKeyCount -eq 0) -and ($resto.ValueCount -eq 0)) { Remove-Item -LiteralPath $k.PSPath -Force -ErrorAction SilentlyContinue }
                    if (Test-Path -LiteralPath ($k.PSPath + '\PerfOptions')) { Log 'FALLO' ('no se pudo quitar la prioridad de ' + $k.PSChildName); $code = 1 }
                    else { $hizo++; Log 'OK' ('ya no esta en tu lista: ' + $k.PSChildName + ' vuelve a prioridad normal') }
                }
            }
            if (($hizo -eq 0) -and ($code -eq 0)) { $code = 5 }
        }
    }

    'PRIO_OFF' {
        $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
        $nuestros = @(Get-ChildItem -LiteralPath $ifeo -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty -LiteralPath ($_.PSPath + '\PerfOptions') -ErrorAction SilentlyContinue).BrioPrioridad -eq 1 })
        if ($nuestros.Count -eq 0) {
            Log 'OK' 'ya estaba: ningun juego tenia prioridad alta puesta por este script'
            $code = 5
        } else {
            foreach ($k in $nuestros) {
                Remove-Item -LiteralPath ($k.PSPath + '\PerfOptions') -Recurse -Force -ErrorAction SilentlyContinue
                $resto = Get-Item -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
                if ($resto -and ($resto.SubKeyCount -eq 0) -and ($resto.ValueCount -eq 0)) { Remove-Item -LiteralPath $k.PSPath -Force -ErrorAction SilentlyContinue }
                if (Test-Path -LiteralPath ($k.PSPath + '\PerfOptions')) { Log 'FALLO' ('no se pudo quitar la prioridad de ' + $k.PSChildName); $code = 1 }
                else { Log 'OK' ('verificado: ' + $k.PSChildName + ' vuelve a prioridad normal') }
            }
        }
    }

    'AFI_ON' {
        $dir = Join-Path $env:ProgramData 'Brio'; $cfg = Join-Path $dir 'afinidad.txt'
        $pl = Afi-Plan
        Proteger-Carpeta $dir
        if (-not $pl.Ok) { Log 'OMITIDO' $pl.Motivo; Say ('  No se cambio nada: ' + $pl.Motivo + '.') 'Yellow'; $code = 2 }
        else {
            # La app manda la eleccion completa: AFIJ (juegos) y AFIF (programas de fondo)
            $txtJ = [string]$env:AFIJ; $txtF = [string]$env:AFIF
            $juegos = @(Afi-Nombres $txtJ)
            $apps = @(Afi-Nombres $txtF | Where-Object { $juegos -notcontains $_ })
            $livianos = @($juegos | Where-Object { $afiLivianos -contains $_ })
            $pesados = @($juegos | Where-Object { $afiLivianos -notcontains $_ })
            if ($juegos.Count -eq 0) { Log 'OMITIDO' 'no quedo ningun juego elegido'; Say '  No quedo ningun juego elegido: no se cambio nada.' 'Yellow'; $code = 2 }
            else {
                $desc = ($pl.Cpu + ' (' + $pl.Tipo + '): juegos en ' + (Afi-Lista $pl.Juego) + ', livianos en ' + (Afi-Lista $pl.Liviano) + ', fondo en ' + (Afi-Lista $pl.Fondo))
                Log 'INFO' ('Procesador: ' + $desc)
                Afi-Mostrar $pl
                $txt = (@(('juego=' + $pl.Juego), ('liviano=' + $pl.Liviano), ('fondo=' + $pl.Fondo), ('todo=' + $pl.Todo), ('juegos=' + ($pesados -join ',')), ('livianos=' + ($livianos -join ',')), ('apps=' + ($apps -join ',')), ('desc=' + $desc), ('detectados=' + ((Afi-DetectadosProcs) -join ',')), 'ver=3') -join "`r`n")
                $viejo = ''; if (Test-Path -LiteralPath $cfg) { $viejo = [string](Get-Content -LiteralPath $cfg -Raw) }
                $igual = ($viejo.Trim() -eq $txt.Trim())
                if (-not $igual) {
                    if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }
                    Proteger-Carpeta $dir
                    Set-Content -LiteralPath $cfg -Value $txt -Encoding ASCII
                    Log 'OK' ('juegos: ' + ($pesados -join ', '))
                    if ($livianos.Count -gt 0) { Log 'OK' ('juegos livianos: ' + ($livianos -join ', ')) }
                    Log 'OK' ('programas de fondo: ' + ($apps -join ', '))
                }
                # BrioFondo mira cada 2 segundos que hay abierto y le vuelve a poner sus nucleos a cada juego si se los cambiaron
                # (CS2 y otros los vuelven a poner en todos al arrancar). Si el antitrampas no deja (Valorant, Fortnite), lo saltea.
                # Mientras haya un juego abierto, aunque sea uno protegido, lleva lo de fondo a sus nucleos; al cerrarlo, lo devuelve a todos.
                # Lee afinidad.txt al arrancar: si la lista cambio, se reinicia.
                $code = Fondo-On 'afinidad' ('afinidad - ' + $desc) (-not $igual)
            }
        }
    }

    'AFI_OFF' {
        $dir = Join-Path $env:ProgramData 'Brio'; $cfg = Join-Path $dir 'afinidad.txt'
        $r = Fondo-Off 'afinidad' 'afinidad'
        if ($r -ge 1) { $code = 1 }
        elseif (($r -eq 5) -and (-not (Test-Path -LiteralPath $cfg))) { $code = 5 }
        else {
            # Lo que este abierto ahora vuelve a usar todos los nucleos (BrioFondo ya no los toca).
            if (Test-Path -LiteralPath $cfg) {
                $c = @{}
                foreach ($l in @(Get-Content -LiteralPath $cfg)) { $i = $l.IndexOf('='); if ($i -gt 0) { $c[$l.Substring(0, $i)] = $l.Substring($i + 1) } }
                $todo = [long]0; [void][long]::TryParse([string]$c['todo'], [ref]$todo)
                $nombres = @((([string]$c['juegos']) + ',' + ([string]$c['livianos']) + ',' + ([string]$c['apps'])) -split ',' | Where-Object { $_ })
                if (($todo -ne 0) -and ($nombres.Count -gt 0)) {
                    foreach ($pr in @(Get-Process -Name $nombres -ErrorAction SilentlyContinue)) { try { $pr.ProcessorAffinity = (New-Object IntPtr $todo) } catch { } }
                    Log 'OK' 'lo que estaba abierto vuelve a usar todos los nucleos'
                }
            }
            Remove-Item -LiteralPath $cfg -Force -ErrorAction SilentlyContinue
        }
    }

    'MSI_ON' {
        $dir = Join-Path $env:ProgramData 'Brio'
        $bak = Join-Path $dir 'msi_backup.txt'
        $devs = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { ($_.Class -in 'Display', 'Net') -and ($_.InstanceId -like 'PCI\*') -and ($_.Status -eq 'OK') })
        if ($devs.Count -eq 0) {
            Log 'OMITIDO' 'no se encontro placa de video ni de red PCI'
            $code = 2
        } else {
            if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }
            $guardados = @()
            if (Test-Path $bak) { $guardados = @(Get-Content $bak | ForEach-Object { ($_ -split '\|')[0] }) }
            $hizo = 0
            foreach ($d in $devs) {
                $rk = 'HKLM:\SYSTEM\CurrentControlSet\Enum\' + $d.InstanceId + '\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties'
                $prev = (Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue).MSISupported
                if ($prev -eq 1) { Log 'OK' ('ya estaba: ' + $d.FriendlyName + ' en modo MSI'); continue }
                if (($null -ne $prev) -and ($prev -eq 0)) { Log 'OMITIDO' ('MSI ' + $d.FriendlyName + ': el driver lo tiene apagado a proposito'); continue }
                if ($guardados -notcontains $d.InstanceId) {
                    $v = 'NONE'; if ($null -ne $prev) { $v = [string]$prev }
                    Add-Content -LiteralPath $bak -Value ($d.InstanceId + '|' + $v)
                }
                try {
                    if (-not (Test-Path -LiteralPath $rk)) { New-Item -Path $rk -Force -ErrorAction Stop | Out-Null }
                    New-ItemProperty -LiteralPath $rk -Name 'MSISupported' -Value 1 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
                } catch { Log 'INFO' ('MSI ' + $d.FriendlyName + ': ' + $_.Exception.Message) }
                if ((Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue).MSISupported -eq 1) { $hizo++; Log 'OK' ('verificado: ' + $d.FriendlyName + ' en modo MSI (se aplica al reiniciar)') }
                else { Log 'FALLO' ('no se pudo activar MSI en ' + $d.FriendlyName); $code = 1 }
            }
            if (($hizo -eq 0) -and ($code -eq 0)) { $code = 5; Say '  Tus placas ya usan modo MSI, no hacia falta cambiar nada.' 'Yellow' }
        }
    }

    'MSI_OFF' {
        $bak = Join-Path (Join-Path $env:ProgramData 'Brio') 'msi_backup.txt'
        if (-not (Test-Path $bak)) {
            Log 'OMITIDO' 'no hay copia de como estaba el modo MSI, no se toco nada'
            Say '  No hay copia de como estaba el modo MSI: no se cambio nada.' 'Yellow'
            $code = 2
        } else {
            foreach ($l in @(Get-Content $bak)) {
                $p = $l -split '\|'
                if ($p.Count -ne 2) { continue }
                $rk = 'HKLM:\SYSTEM\CurrentControlSet\Enum\' + $p[0] + '\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties'
                if (-not (Test-Path -LiteralPath $rk)) { Log 'OMITIDO' ('el dispositivo ya no esta: ' + $p[0]); continue }
                if ($p[1] -eq 'NONE') { Remove-ItemProperty -LiteralPath $rk -Name 'MSISupported' -ErrorAction SilentlyContinue; $ok = ($null -eq (Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue).MSISupported) }
                else { New-ItemProperty -LiteralPath $rk -Name 'MSISupported' -Value ([int]$p[1]) -PropertyType DWord -Force | Out-Null; $ok = ((Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue).MSISupported -eq [int]$p[1]) }
                if ($ok) { Log 'OK' ('verificado: ' + $p[0] + ' vuelve a como estaba') } else { Log 'FALLO' ('no se pudo restaurar ' + $p[0]); $code = 1 }
            }
            if ($code -ne 1) { Remove-Item -LiteralPath $bak -Force -ErrorAction SilentlyContinue }
        }
    }

    'LL_ON' {
        # Baja latencia (Low Latency Profile): es lo mismo que "vivetool /enable /id:58989092", escrito directo en el registro
        # (prioridad User = 8). La clave usa el ID ofuscado como lo guarda Windows: 58989092 -> 1213986446.
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $b = [int]$cv.CurrentBuildNumber; $u = [int]$cv.UBR
        if (($b -lt 26100) -or (($b -lt 26300) -and ($u -lt 8655))) {
            Log 'OMITIDO' ('Baja latencia necesita Windows 11 24H2 o 25H2 con la actualizacion de junio de 2026 (build .8655 o mas nueva); esta PC tiene ' + $b + '.' + $u)
            Say ('  Tu Windows todavia no trae Baja latencia: actualiza Windows (necesita build ' + $b + '.8655 o mas nueva, tenes ' + $b + '.' + $u + ').') 'Yellow'
            $code = 2
        } else {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1213986446'
            if ((Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue).EnabledState -eq 2) {
                Log 'OK' 'ya estaba: Baja latencia activada (ID 58989092)'
                $code = 5
            } else {
                New-Item -Path $k -Force | Out-Null
                New-ItemProperty -LiteralPath $k -Name 'EnabledState' -Value 2 -PropertyType DWord -Force | Out-Null
                New-ItemProperty -LiteralPath $k -Name 'EnabledStateOptions' -Value 0 -PropertyType DWord -Force | Out-Null
                if ((Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue).EnabledState -eq 2) { Log 'OK' 'verificado: Baja latencia activada (ID 58989092), se aplica al reiniciar' }
                else { Log 'FALLO' 'no se pudo activar Baja latencia'; $code = 1 }
            }
        }
    }

    'LL_OFF' {
        # Igual que "vivetool /disable /id:58989092": se APAGA a la fuerza. Antes se borraba la clave y Windows decidia solo,
        # pero en las builds nuevas Microsoft la trae prendida por defecto y el CPU seguia subiendo al 100%.
        $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1213986446'
        if ((Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue).EnabledState -eq 1) {
            Log 'OK' 'ya estaba: Baja latencia apagada'
            $code = 5
        } else {
            New-Item -Path $k -Force | Out-Null
            New-ItemProperty -LiteralPath $k -Name 'EnabledState' -Value 1 -PropertyType DWord -Force | Out-Null
            New-ItemProperty -LiteralPath $k -Name 'EnabledStateOptions' -Value 0 -PropertyType DWord -Force | Out-Null
            if ((Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue).EnabledState -eq 1) { Log 'OK' 'verificado: Baja latencia apagada (ID 58989092), se aplica al reiniciar' }
            else { Log 'FALLO' 'no se pudo apagar Baja latencia'; $code = 1 }
        }
    }

    }
    } | Out-Null
    return $code
}

# Corre una accion y devuelve su codigo (si se rompe, queda como PS-ERROR en el log)
function Act([string]$a, [string]$dato = '') { return (Hacer { Gaming-Act $a $dato } $a) }

# Claves de driver de las placas NVIDIA ("HKLM\SYSTEM\...\{4d36e968-...}\0000"). $true: solo las que estan puestas y andan bien.
# $false: todas las que quedaron en el registro, para que restaurar limpie tambien si la placa cambio de ranura.
function Claves-Nvidia([bool]$soloPuestas) {
    $cls = 'SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    if ($soloPuestas) {
        foreach ($d in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { (([string]$_.PNPDeviceID) -like 'PCI\VEN_10DE*') -and ([int]$_.ConfigManagerErrorCode -eq 0) })) {
            $drv = [string](Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Enum\' + $d.PNPDeviceID) -ErrorAction SilentlyContinue).Driver
            if ($drv -match '^\{4d36e968-e325-11ce-bfc1-08002be10318\}\\(\d{4})$') { 'HKLM\' + $cls + '\' + $Matches[1] }
        }
    } else {
        foreach ($s in @(Get-ChildItem -LiteralPath ('HKLM:\' + $cls) -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
            if (([string]$s.GetValue('MatchingDeviceId')) -like 'pci\ven_10de*') { 'HKLM\' + $cls + '\' + $s.PSChildName }
        }
    }
}

# ------------------------------------------------------------
# Las opciones, en el orden en que se aplican. La app arma las casillas con Id, Seccion, Q, Hace, Favor y Contra.
# ------------------------------------------------------------
$ListaOpciones = @(
    @{
        Id = 'ms'; Seccion = 'MOUSE'
        Q = '- Desea mouse competitivo? (Sin aceleracion ni rastro, velocidad media)'
        Hace = 'saca la aceleracion del mouse y el rastro, deja la velocidad en el punto medio y hace que Windows reaccione al instante cuando dejas el puntero quieto sobre algo (MouseHoverTime en 10).'
        Favor = 'el mismo movimiento de mano siempre mueve lo mismo: mejor punteria.'
        Contra = 'en el escritorio el mouse puede sentirse distinto hasta que te acostumbras, y algunos cartelitos saltan apenas pasas por encima. Eso ultimo no cambia nada en los juegos.'
        S = {
            Opt-Ini 'Mouse competitivo'
            $m = 'HKCU\Control Panel\Mouse'
            $dif = (Reg-Dif $m 'MouseSensitivity' '10' 'REG_SZ') -or (Reg-Dif $m 'MouseSpeed' '0' 'REG_SZ') -or (Reg-Dif $m 'MouseThreshold1' '0' 'REG_SZ') -or (Reg-Dif $m 'MouseThreshold2' '0' 'REG_SZ') -or (Reg-Dif $m 'MouseHoverTime' '10' 'REG_SZ')
            if (-not $dif) { Ya-Estaba }
            else {
                Resps (Act 'SPI' 'P:0x0071:10;M:0:0:0;U:0x0060:0;U:0x005D:0;P:0x1021:0;U:0x0067:10;')
                Reg-Chk $m 'MouseSensitivity' '10'
                Reg-Chk $m 'MouseSpeed' '0'
                Reg-Chk $m 'MouseThreshold1' '0'
                Reg-Chk $m 'MouseThreshold2' '0'
                Reg-Chk $m 'MouseHoverTime' '10'
            }
            Opt-Fin 'Mouse en modo competitivo'
        }
        R = {
            Opt-Ini 'Mouse competitivo (restaurar)'
            $m = 'HKCU\Control Panel\Mouse'
            $dif = (Reg-Dif $m 'MouseSensitivity' '10' 'REG_SZ') -or (Reg-Dif $m 'MouseSpeed' '1' 'REG_SZ') -or (Reg-Dif $m 'MouseThreshold1' '6' 'REG_SZ') -or (Reg-Dif $m 'MouseThreshold2' '10' 'REG_SZ') -or (Reg-Dif $m 'MouseHoverTime' '400' 'REG_SZ')
            if (-not $dif) { Ya-Estaba }
            else {
                Resps (Act 'SPI' 'P:0x0071:10;M:6:10:1;U:0x0060:0;U:0x005D:0;P:0x1021:1;U:0x0067:400;')
                Reg-Chk $m 'MouseSensitivity' '10'
                Reg-Chk $m 'MouseSpeed' '1'
                Reg-Chk $m 'MouseThreshold1' '6'
                Reg-Chk $m 'MouseThreshold2' '10'
                Reg-Chk $m 'MouseHoverTime' '400'
            }
            Opt-Fin 'Mouse restaurado a los valores de Windows'
        }
    },
    @{
        Id = 'tk'; Seccion = 'TECLADO'
        Q = '- Desea desactivar los atajos de accesibilidad? (Shift x5, Alt+Shift y otros ya no abren carteles en partida)'
        Hace = 'apaga los atajos de accesibilidad que se activan sin querer jugando: Shift 5 veces, Shift derecho 8 segundos, Bloq Num 5 segundos, Alt+Shift+Bloq Num (teclas del mouse), Alt+Shift+Impr Pant (alto contraste), Win+Ctrl+Enter (Narrador) y Win + "+" (la Lupa).'
        Favor = 'no te saca del juego en medio de una partida ni te cambia los colores de toda la pantalla.'
        Contra = 'si usas alguna de estas funciones por accesibilidad, la activas a mano desde Configuracion.'
        S = {
            Opt-Ini 'Atajos de accesibilidad'
            Reg-Set 'HKCU\Control Panel\Accessibility\StickyKeys' 'Flags' 'REG_SZ' '506'
            Reg-Set 'HKCU\Control Panel\Accessibility\Keyboard Response' 'Flags' 'REG_SZ' '122'
            Reg-Set 'HKCU\Control Panel\Accessibility\ToggleKeys' 'Flags' 'REG_SZ' '58'
            Reg-Set 'HKCU\Control Panel\Accessibility\MouseKeys' 'Flags' 'REG_SZ' '58'
            Reg-Set 'HKCU\Control Panel\Accessibility\HighContrast' 'Flags' 'REG_SZ' '122'
            Reg-Set 'HKCU\Software\Microsoft\Narrator\NoRoam' 'WinEnterLaunchEnabled' 'REG_DWORD' '0'
            # v1.0.16: Win + "+" abre la Lupa (en algunas PCs se abria sola al arrancar un juego)
            Reg-Set 'HKCU\Software\Microsoft\ScreenMagnifier' 'ShortcutKeyEnabled' 'REG_DWORD' '0'
            Opt-Fin 'Atajos de accesibilidad desactivados'
        }
        R = {
            Opt-Ini 'Atajos de accesibilidad (restaurar)'
            Reg-Set 'HKCU\Control Panel\Accessibility\StickyKeys' 'Flags' 'REG_SZ' '510'
            Reg-Set 'HKCU\Control Panel\Accessibility\Keyboard Response' 'Flags' 'REG_SZ' '126'
            Reg-Set 'HKCU\Control Panel\Accessibility\ToggleKeys' 'Flags' 'REG_SZ' '62'
            Reg-Set 'HKCU\Control Panel\Accessibility\MouseKeys' 'Flags' 'REG_SZ' '62'
            Reg-Set 'HKCU\Control Panel\Accessibility\HighContrast' 'Flags' 'REG_SZ' '126'
            Reg-Set 'HKCU\Software\Microsoft\Narrator\NoRoam' 'WinEnterLaunchEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\ScreenMagnifier' 'ShortcutKeyEnabled' 'REG_DWORD' '1'
            Opt-Fin 'Atajos de accesibilidad restaurados'
        }
    },
    @{
        # v1.0.16
        Id = 'kbr'; Seccion = 'TECLADO'
        Q = '- Desea que las teclas se repitan sin demora? (Al mantener una tecla apretada, se repite enseguida)'
        Hace = 'deja al minimo la espera antes de que una tecla que mantenes apretada se empiece a repetir (el "Retraso de repeticion" del teclado en Windows) y la velocidad de repeticion al maximo.'
        Favor = 'moverte con las flechas, borrar texto o escribir en el chat del juego responde mas rapido.'
        Contra = 'si dejas una tecla apretada un poquito de mas, se repite. No cambia los FPS ni el ping.'
        S = {
            Opt-Ini 'Repeticion del teclado'
            $k = 'HKCU\Control Panel\Keyboard'
            if (-not ((Reg-Dif $k 'KeyboardDelay' '0' 'REG_SZ') -or (Reg-Dif $k 'KeyboardSpeed' '31' 'REG_SZ'))) { Ya-Estaba }
            else {
                Resps (Act 'SPI' 'U:0x0017:0;U:0x000B:31;')
                Reg-Chk $k 'KeyboardDelay' '0'
                Reg-Chk $k 'KeyboardSpeed' '31'
            }
            Opt-Fin 'Teclas que se repiten sin demora'
        }
        R = {
            Opt-Ini 'Repeticion del teclado (restaurar)'
            $k = 'HKCU\Control Panel\Keyboard'
            if (-not ((Reg-Dif $k 'KeyboardDelay' '1' 'REG_SZ') -or (Reg-Dif $k 'KeyboardSpeed' '31' 'REG_SZ'))) { Ya-Estaba }
            else {
                Resps (Act 'SPI' 'U:0x0017:1;U:0x000B:31;')
                Reg-Chk $k 'KeyboardDelay' '1'
                Reg-Chk $k 'KeyboardSpeed' '31'
            }
            Opt-Fin 'Repeticion del teclado como viene en Windows'
        }
    },
    @{
        # v1.0.17
        Id = 'num'; Seccion = 'TECLADO'
        Q = '- Desea que Bloq Num arranque prendido? (Los numeros del costado andan apenas prendes la PC)'
        Hace = 'deja prendido Bloq Num al arrancar, tambien en la pantalla donde pones el PIN.'
        Favor = 'escribis el PIN con los numeros del costado sin tocar Bloq Num antes.'
        Contra = 'en notebooks chicas sin teclado de numeros aparte, algunas letras pueden escribir numeros hasta que apagues Bloq Num. Con el Inicio rapido prendido, Windows a veces deja Bloq Num como estaba al apagar.'
        S = {
            Opt-Ini 'Bloq Num al arrancar'
            Reg-Set 'HKCU\Control Panel\Keyboard' 'InitialKeyboardIndicators' 'REG_SZ' '2'
            Reg-Set 'HKU\.DEFAULT\Control Panel\Keyboard' 'InitialKeyboardIndicators' 'REG_SZ' '2147483650'
            Opt-Fin 'Bloq Num prendido al arrancar (lo ves la proxima vez que prendas la PC)'
        }
        R = {
            Opt-Ini 'Bloq Num al arrancar (restaurar)'
            Reg-Set 'HKCU\Control Panel\Keyboard' 'InitialKeyboardIndicators' 'REG_SZ' '0'
            Reg-Set 'HKU\.DEFAULT\Control Panel\Keyboard' 'InitialKeyboardIndicators' 'REG_SZ' '2147483648'
            Opt-Fin 'Bloq Num como viene en Windows'
        }
    },
    @{
        Id = 'du'; Seccion = 'SONIDO'
        Q = '- Desea que Windows no baje el volumen en llamadas? (Sonido, Comunicaciones: No hacer nada)'
        Hace = 'Windows deja de bajar el volumen del juego cuando hay una llamada, por ejemplo en Discord.'
        Favor = 'el juego suena siempre igual.'
        Contra = 'ninguno.'
        S = {
            Opt-Ini 'Comunicaciones de Windows'
            Reg-Set 'HKCU\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference' 'REG_DWORD' '3'
            Opt-Fin 'Windows ya no reduce el volumen de los demas sonidos (si no lo notas, reinicia)'
        }
        R = {
            Opt-Ini 'Comunicaciones de Windows (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference' 'REG_DWORD' '1'
            Opt-Fin 'Windows vuelve a reducir un 80 por ciento el resto de los sonidos'
        }
    },
    @{
        Id = 'mae'; Seccion = 'SONIDO'
        Q = '- Desea apagar las mejoras de audio del microfono? (Configuracion, Sistema, Sonido, tu microfono, Mejoras de audio)'
        Hace = 'apaga las mejoras de audio de Windows en tus microfonos activos (el mismo interruptor de Configuracion, Sistema, Sonido, Propiedades del microfono).'
        Favor = 'tu voz llega sin procesar a Discord, OBS o el juego, sin recortes ni cambios de volumen; es lo mejor si ya usas el filtro de ruido de la app.'
        Contra = 'se pierden la cancelacion de ruido y los efectos de Windows o del fabricante del microfono.'
        S = {
            Opt-Ini 'Mejoras de audio del microfono'
            foreach ($k in (Mic-Endpoints)) { Mic-Mejoras $k 1 }
            Opt-Fin 'Mejoras de audio del microfono apagadas (si no lo notas, reabri la app que usa el micro)'
        }
        R = {
            Opt-Ini 'Mejoras de audio del microfono (restaurar)'
            foreach ($k in (Mic-Endpoints)) { Mic-Mejoras $k 0 }
            Opt-Fin 'Mejoras de audio del microfono encendidas'
        }
    },
    @{
        # v1.0.13: junta "Mas CPU a la ventana activa" (fgb) y "Prioridad para juegos" (mm), las dos de efecto chico
        Id = 'pj'; Seccion = 'CPU Y PRIORIDAD'
        Q = '- Desea darle prioridad al juego? (Mas turno de procesador para la ventana activa y prioridad multimedia MMCSS; efecto chico)'
        Hace = 'le da al juego un poco mas de procesador de dos formas: la ventana en la que estas recibe turnos mas largos y pasa antes que los programas de fondo (Win32PrioritySeparation = 38), y el programador multimedia de Windows (MMCSS) le da mas CPU y prioridad a los juegos. El limite de red queda en 10, el valor de Windows, porque sacarlo puede empeorar la latencia.'
        Favor = 'el juego puede responder un poco mas parejo cuando hay programas abiertos de fondo.'
        Contra = 'el efecto es chico: en muchas PCs no se nota. Los programas en segundo plano (descargas, navegador) van un poco mas lentos mientras jugas.'
        S = {
            Opt-Ini 'Prioridad para juegos'
            $g = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
            $sp = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 'REG_DWORD' '38'
            Reg-Set $g 'GPU Priority' 'REG_DWORD' '8'
            Reg-Set $g 'Priority' 'REG_DWORD' '6'
            Reg-Set $g 'Scheduling Category' 'REG_SZ' 'High'
            Reg-Set $g 'SFIO Priority' 'REG_SZ' 'High'
            Reg-Set $sp 'NetworkThrottlingIndex' 'REG_DWORD' '10'
            Reg-Set $sp 'SystemResponsiveness' 'REG_DWORD' '10'
            Opt-Fin 'Prioridad para juegos aplicada'
        }
        R = {
            Opt-Ini 'Prioridad para juegos (restaurar)'
            $g = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
            $sp = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 'REG_DWORD' '2'
            Reg-Set $g 'GPU Priority' 'REG_DWORD' '8'
            Reg-Set $g 'Priority' 'REG_DWORD' '2'
            Reg-Set $g 'Scheduling Category' 'REG_SZ' 'Medium'
            Reg-Set $g 'SFIO Priority' 'REG_SZ' 'Normal'
            Reg-Set $sp 'NetworkThrottlingIndex' 'REG_DWORD' '10'
            Reg-Set $sp 'SystemResponsiveness' 'REG_DWORD' '20'
            Opt-Fin 'Prioridad para juegos restaurada a los valores de Windows'
        }
    },
    @{
        Id = 'dvr'; Seccion = 'MODO JUEGO Y GAME BAR'
        Q = '- Desea apagar la grabacion de juegos en segundo plano? (Game DVR: libera CPU, GPU y disco mientras jugas)'
        Hace = 'apaga la captura y grabacion de clips de Xbox Game Bar (Game DVR), que graba en segundo plano mientras jugas. No borra la Game Bar ni toca Xbox.'
        Favor = 'si la grabacion en segundo plano estaba activa, deja de usar CPU, GPU y disco mientras jugas (menos tirones); si estaba apagada, casi no cambia.'
        Contra = 'no podes grabar clips con Win+Alt+G ni con la Game Bar.'
        S = {
            Opt-Ini 'Grabacion de juegos (Game DVR)'
            Reg-Set 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 'REG_DWORD' '0'
            Opt-Fin 'Grabacion de juegos apagada'
        }
        R = {
            Opt-Ini 'Grabacion de juegos (restaurar)'
            Reg-Set 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
            Opt-Fin 'Grabacion de juegos restaurada'
        }
    },
    @{
        Id = 'pri'; Seccion = 'CPU Y PRIORIDAD'
        Q = '- Desea dar prioridad alta a tus juegos? (Escribis sus procesos separados por comas; R se la quita a todos)'
        Hace = 'cada vez que abris esos juegos, Windows les da mas tiempo de CPU que a lo que corre de fondo.'
        Favor = 'menos tirones cuando tenes cosas abiertas atras, como Discord, el navegador u OBS.'
        Contra = 'si el CPU llega al 100 por ciento, lo de fondo puede trabarse un poco (por ejemplo, el stream de OBS).'
        S = {
            Opt-Ini 'Prioridad alta para juegos'
            Resps (Act 'PRIO_ON')
            Resps (Juegos-Auto-Tarea $true)
            Opt-Fin 'Prioridad alta aplicada (cerra y abri el juego para que la tome)'
        }
        R = {
            Opt-Ini 'Prioridad alta para juegos (restaurar)'
            Resps (Act 'PRIO_OFF')
            Resps (Juegos-Auto-Tarea $false)
            Opt-Fin 'Los juegos vuelven a la prioridad normal'
        }
    },
    @{
        Id = 'afi'; Seccion = 'CPU Y PRIORIDAD'
        Q = '- Desea usar afinidad de CPU para tus juegos? (Juegos en los mejores nucleos y programas de fondo aparte; se detecta tu procesador)'
        Hace = 'BrioFondo, el unico programa de Brio en segundo plano, pone tus juegos en los mejores nucleos y lleva Discord, Spotify y el navegador a otros.'
        Favor = 'lo de fondo no le roba nucleos al juego: frametimes mas parejos y menos tirones, sobre todo en Minecraft.'
        Contra = 'mientras jugas, lo de fondo anda un poco mas lento.'
        S = {
            Opt-Ini 'Afinidad de CPU para juegos'
            Resps (Act 'AFI_ON')
            Resps (Juegos-Auto-Tarea $true)
            Opt-Fin 'Afinidad activa (si el juego ya estaba abierto, se aplica en unos segundos)'
        }
        R = {
            Opt-Ini 'Afinidad de CPU (restaurar)'
            Resps (Act 'AFI_OFF')
            Resps (Juegos-Auto-Tarea $false)
            Opt-Fin 'Afinidad quitada: todo vuelve a usar todos los nucleos'
        }
    },
    @{
        Id = 'pw'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea usar el plan Alto rendimiento? (Mas consumo y calor en notebook)'
        Hace = 'activa el plan de energia Alto rendimiento.'
        Favor = 'el CPU responde mas rapido y no baja tanto la frecuencia.'
        Contra = 'mas consumo y calor: el procesador no baja su velocidad ni en reposo. En procesadores potentes puede subir bastante la temperatura aunque no estes jugando.'
        S = {
            Opt-Ini 'Plan de energia'
            $alto = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
            if (Plan-Es $alto) { Ya-Estaba }
            else {
                & powercfg.exe -setactive $alto 2>&1 | Out-Null
                if ($LASTEXITCODE -ne 0) {
                    & powercfg.exe -duplicatescheme $alto $alto 2>&1 | Out-Null
                    & powercfg.exe -setactive $alto 2>&1 | Out-Null
                }
                Res (Plan-Es $alto) ('plan de energia activo ' + $alto)
            }
            Opt-Fin 'Plan Alto rendimiento activo'
        }
        R = {
            Opt-Ini 'Plan de energia (restaurar)'
            $equi = '381b4222-f694-41f0-9685-ff5bb260df2e'
            if (Plan-Es $equi) { Ya-Estaba }
            else {
                & powercfg.exe -setactive $equi 2>&1 | Out-Null
                Res (Plan-Es $equi) ('plan de energia activo ' + $equi)
            }
            Opt-Fin 'Plan Equilibrado activo'
        }
    },
    @{
        Id = 'nb'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea priorizar la bateria de la notebook? (Solo a bateria: turbo eficiente, ahorro de energia y ahorro de bateria al 30 por ciento)'
        Hace = 'solo con la notebook a bateria: el turbo se usa cuando hace falta, el procesador prioriza el ahorro de energia, baja la velocidad antes de prender los ventiladores y el ahorro de bateria de Windows se prende solo al 30 por ciento. Enchufada no cambia nada.'
        Favor = 'la bateria dura bastante mas y la notebook calienta y hace menos ruido fuera del cargador.'
        Contra = 'a bateria rinde un poco menos; para jugar, enchufala.'
        S = {
            Opt-Ini 'Bateria de la notebook'
            Resps (Act 'NB_ON')
            Opt-Fin 'Bateria priorizada: turbo eficiente, ahorro de energia y ahorro de bateria al 30 por ciento (solo a bateria)'
        }
        R = {
            Opt-Ini 'Bateria de la notebook (restaurar)'
            Resps (Act 'NB_OFF')
            Opt-Fin 'Bateria de la notebook: vuelven tus valores anteriores'
        }
    },
    @{
        Id = 'fst'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea apagar el Inicio rapido? (Fast Startup: cada apagado es un apagado completo; la hibernacion sigue andando)'
        Hace = 'apaga el Inicio rapido de Windows (HiberbootEnabled = 0): al apagar ya no deja Windows medio hibernado para prender mas rapido. La hibernacion sigue disponible.'
        Favor = 'cada apagado es completo: los drivers y Windows arrancan de cero, como en un reinicio, y se van errores raros que se arrastran de un dia al otro. Tambien evita problemas con el arranque dual y con el BIOS.'
        Contra = 'prender la PC desde apagada tarda unos segundos mas.'
        S = {
            Opt-Ini 'Inicio rapido'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 'REG_DWORD' '0'
            Opt-Fin 'Inicio rapido apagado'
        }
        R = {
            Opt-Ini 'Inicio rapido (restaurar)'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 'REG_DWORD' '1'
            Opt-Fin 'Inicio rapido restaurado'
        }
    },
    @{
        Id = 'lid'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea que la notebook siga andando al cerrar la tapa cuando esta enchufada? (Para jugar con un monitor externo)'
        Hace = 'en todos tus planes de energia, cerrar la tapa con la notebook enchufada no hace nada (en vez de suspenderla). A bateria sigue suspendiendose como siempre.'
        Favor = 'podes jugar con monitor, teclado y mouse externos con la tapa cerrada, y una descarga larga sigue aunque la cierres.'
        Contra = 'si la cerras enchufada y la metes en la mochila, sigue prendida y se calienta: apagala o suspendela antes.'
        S = {
            Opt-Ini 'Tapa cerrada sin suspender'
            Resps (Act 'LID_ON')
            Opt-Fin 'Cerrar la tapa enchufada ya no suspende la notebook'
        }
        R = {
            Opt-Ini 'Tapa cerrada sin suspender (restaurar)'
            Resps (Act 'LID_R')
            Opt-Fin 'Cerrar la tapa enchufada suspende otra vez'
        }
    },
    @{
        Id = 'abr'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea apagar el brillo adaptable de la notebook? (El brillo deja de cambiar solo con la luz o en escenas oscuras)'
        Hace = 'apaga el brillo adaptable en todos tus planes de energia, enchufada y a bateria: la pantalla queda en el brillo que vos elegis. Solo importa si tu notebook tiene sensor de luz.'
        Favor = 'la pantalla no se oscurece sola en escenas oscuras ni cuando cambia la luz del cuarto: ves igual en todo el juego.'
        Contra = 'si la usas mucho a bateria, el brillo ya no baja solo para ahorrar: bajalo vos.'
        S = {
            Opt-Ini 'Brillo adaptable'
            Resps (Act 'ABR_ON')
            Opt-Fin 'Brillo adaptable apagado'
        }
        R = {
            Opt-Ini 'Brillo adaptable (restaurar)'
            Resps (Act 'ABR_R')
            Opt-Fin 'Brillo adaptable restaurado'
        }
    },
    @{
        Id = 'slp'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea que la PC de escritorio no se suspenda sola? (Para descargas largas y servidores de juegos)'
        Hace = 'en todos tus planes de energia, la PC enchufada ya no se suspende sola por estar un rato sin usarse. La pantalla se sigue apagando sola como siempre.'
        Favor = 'una descarga larga de un juego, una actualizacion o un servidor de Minecraft no se cortan porque la PC se durmio.'
        Contra = 'si te olvidas la PC prendida, queda prendida y gasta luz hasta que la apagues o la suspendas vos.'
        S = {
            Opt-Ini 'PC sin suspenderse sola'
            Resps (Act 'SLP_ON')
            Opt-Fin 'La PC ya no se suspende sola'
        }
        R = {
            Opt-Ini 'PC sin suspenderse sola (restaurar)'
            Resps (Act 'SLP_R')
            Opt-Fin 'La PC se suspende sola otra vez a los 30 minutos'
        }
    },
    @{
        # v1.0.17: los temporizadores de reactivacion de todos los planes y la casilla del Mantenimiento automatico
        Id = 'wak'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea que la PC suspendida no se despierte sola? (Windows Update y el mantenimiento ya no la prenden de noche)'
        Hace = 'no deja que Windows Update, el mantenimiento automatico ni otro programa despierten la PC cuando esta suspendida. El teclado, el mouse, el boton de encendido y la red (Wake-on-LAN) la siguen despertando.'
        Favor = 'la PC suspendida queda suspendida: no se prende sola de noche, no hace ruido y gasta menos luz.'
        Contra = 'una alarma del Reloj de Windows, una grabacion o una copia de seguridad programadas no la despiertan: se hacen cuando la prendas vos.'
        S = {
            Opt-Ini 'PC sin despertarse sola'
            Resps (Act 'WAK_ON')
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance' 'WakeUp' 'REG_DWORD' '0'
            Opt-Fin 'La PC suspendida ya no se despierta sola'
        }
        R = {
            Opt-Ini 'PC sin despertarse sola (restaurar)'
            Resps (Act 'WAK_R')
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance' 'WakeUp'
            Opt-Fin 'Los programas pueden despertar la PC otra vez, como viene en Windows'
        }
    },
    @{
        # v1.0.17
        Id = 'msn'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea que la notebook suspendida no use internet? (Gasta menos bateria con la tapa cerrada; pide reiniciar)'
        Hace = 'corta la conexion a internet mientras la PC esta suspendida, enchufada y a bateria. Es para las PCs con suspension moderna, las que siguen conectadas con la tapa cerrada.'
        Favor = 'la bateria dura mas con la notebook cerrada y no se calienta en la mochila bajando cosas.'
        Contra = 'suspendida no baja nada ni recibe mensajes o llamadas, y al abrirla el WiFi tarda unos segundos en volver.'
        S = {
            Opt-Ini 'Sin internet con la PC suspendida'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9' 'ACSettingIndex' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9' 'DCSettingIndex' 'REG_DWORD' '0'
            Opt-Fin 'La PC suspendida ya no usa internet (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Sin internet con la PC suspendida (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9' 'ACSettingIndex'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9' 'DCSettingIndex'
            Opt-Fin 'La PC suspendida usa internet como viene en Windows (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'cpu'; Seccion = 'PROCESADOR'
        Q = '- Desea activar el Modo Nitro del procesador (aka. QuickCPU)? (El procesador siempre a maxima velocidad con la PC enchufada)'
        Hace = 'mantiene el procesador a maxima velocidad cuando la PC esta enchufada: ningun nucleo se duerme, el turbo queda en agresivo y Windows no frena los programas de fondo. Antes guarda tus valores para poder volver atras.'
        Favor = 'el juego responde mas parejo y con menos tirones cuando de golpe necesita mucho procesador.'
        Contra = 'el procesador gasta y se calienta mas, y los ventiladores suenan mas, aunque no estes jugando: en procesadores que ya rinden bien puede subir muchos grados, incluso en reposo. Con undervolt, overclock o una fuente justa la PC puede colgarse o apagarse de golpe en los juegos. Activalo solo si lo necesitas y mira las temperaturas.'
        S = {
            Opt-Ini 'Modo Nitro del procesador'
            Resps (Act 'CPU_ON')
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 'REG_DWORD' '1'
            Opt-Fin 'Modo Nitro activo: nucleos 100, frecuencia 0 a 100, turbo 100 agresivo, subida rapida, ventiladores primero (con corriente) y sin limitar programas de fondo'
        }
        R = {
            Opt-Ini 'Modo Nitro del procesador (restaurar)'
            Resps (Act 'CPU_OFF')
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff'
            Opt-Fin 'Procesador restaurado a tus valores anteriores'
        }
    },
    @{
        Id = 'll'; Seccion = 'PROCESADOR'
        Q = '- Desea activar Baja latencia? (El CPU sube al maximo 1 a 3 segundos al abrir menus y apps; pide reiniciar)'
        Hace = 'activa "Baja latencia", una funcion oculta de Windows 11: al abrir el Inicio, los menus, la busqueda o una app, el procesador sube al maximo por 1 a 3 segundos para que todo responda al instante.'
        Favor = 'el Inicio, los menus y las apps abren mas rapido, sobre todo en PCs de gama baja.'
        Contra = 'picos cortos de consumo y calor; Microsoft todavia la prueba y en PCs potentes casi no se nota. No vale el calor si tu PC ya anda bien.'
        S = {
            Opt-Ini 'Baja latencia'
            Resps (Act 'LL_ON')
            Opt-Fin 'Baja latencia activada (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Baja latencia (restaurar)'
            Resps (Act 'LL_OFF')
            Opt-Fin 'Baja latencia apagada a la fuerza (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'idle'; Seccion = 'PROCESADOR'
        Q = '- Desea impedir que los nucleos del procesador se duerman? (C-states: menos latencia, mucho mas consumo y calor)'
        Hace = 'los nucleos dejan de dormirse cuando no tienen trabajo (ajuste oculto "Processor idle disable" del plan de energia, con corriente y a bateria). Antes guarda tus valores para poder volver atras.'
        Favor = 'el procesador no tarda en despertarse: un poco menos de latencia y de microtirones en juegos competitivos.'
        Contra = 'el procesador nunca descansa: mucho mas consumo y calor aunque no estes jugando, los ventiladores suenan mas, en algunos procesadores baja el turbo por temperatura y en notebook la bateria dura mucho menos.'
        S = {
            Opt-Ini 'Estados de reposo del procesador (C-states)'
            Resps (Act 'IDLE_ON')
            Opt-Fin 'Estados de reposo del procesador desactivados en el plan activo'
        }
        R = {
            Opt-Ini 'Estados de reposo del procesador (restaurar)'
            Resps (Act 'IDLE_OFF')
            Opt-Fin 'Estados de reposo del procesador: vuelven tus valores anteriores'
        }
    },
    @{
        Id = 'gm'; Seccion = 'MODO JUEGO Y GAME BAR'
        Q = '- Desea activar el Modo Juego? (Viene asi en Windows; no toca la Game Bar ni Xbox)'
        Hace = 'activa el Modo Juego de Windows (Configuracion > Juegos > Modo Juego).'
        Favor = 'mientras jugas, Windows le da prioridad al juego y Windows Update no instala drivers ni muestra avisos de reinicio.'
        Contra = 'ninguno: es como viene Windows.'
        S = {
            # El atajo del boton Xbox del joystick ahora lo apaga "Borrar la app Xbox Game Bar" (xb), que avisa antes
            Opt-Ini 'Modo Juego'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'AllowAutoGameMode' 'REG_DWORD' '1'
            Opt-Fin 'Modo Juego activo'
        }
        R = {
            # Tambien vuelve el atajo del joystick a como viene en Windows (versiones viejas de gm lo apagaban)
            Opt-Ini 'Modo Juego (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'AllowAutoGameMode' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'GamepadNexusChordEnabled' 'REG_DWORD' '1'
            Opt-Fin 'Modo Juego y Game Bar restaurados'
        }
    },
    @{
        Id = 'xb'; Seccion = 'MODO JUEGO Y GAME BAR'
        Q = '- Desea borrar la app Xbox Game Bar? (No toca los servicios de Xbox que usan los juegos)'
        Hace = 'borra la app Xbox Game Bar y su paquete viejo (tambien para las cuentas nuevas y despues de actualizar Windows), apaga sus grabaciones y que el boton Xbox del joystick la abra. En los Ryzen X3D de dos bloques (7900X3D, 7950X3D, 9900X3D, 9950X3D) solo apaga las grabaciones y el atajo del joystick: ahi la app hace falta.'
        Favor = 'menos procesos y nada grabando de fondo.'
        Contra = 'perdes las capturas y clips de Windows (podes usar NVIDIA, AMD u OBS), el chat y los widgets de Xbox en partida y el atajo Win + G.'
        S = {
            Opt-Ini 'Xbox Game Bar'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'GamepadNexusChordEnabled' 'REG_DWORD' '0'
            if ((Act 'GB_CHECK') -ge 10) {
                # Ryzen X3D de dos bloques: solo se apagan las grabaciones. Si una version anterior la habia bloqueado, se desbloquea.
                Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled' 'REG_DWORD' '0'
                Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
                foreach ($p in $GameBarProtocolos) { Proto-Del $p }
                Opt-Fin 'Grabaciones de la Game Bar apagadas. La app no se borro: tu Ryzen X3D la usa para mandar los juegos al bloque con V-Cache'
                return
            }
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 'REG_DWORD' '0'
            Resps (Act 'GAMEBAR_OFF')
            # Despues de borrar la app: al desinstalarla Windows saca sus protocolos y volvia el aviso "Get an app to open ms-gamingoverlay"
            foreach ($p in $GameBarProtocolos) { Protocolo $p }
            Opt-Fin 'Xbox Game Bar borrada'
        }
        R = {
            Opt-Ini 'Xbox Game Bar (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'GamepadNexusChordEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
            foreach ($p in $GameBarProtocolos) { Proto-Del $p }
            Resps (Act 'GAMEBAR_ON')
            Opt-Fin 'Xbox Game Bar restaurada. Si no vuelve, instalala desde la Microsoft Store'
        }
    },
    @{
        Id = 'notif'; Seccion = 'MODO JUEGO Y GAME BAR'
        # v1.0.13: solo los avisos. El Centro de notificaciones (DisableNotificationCenter) es de "cal" en Debloat: antes las dos lo tocaban y el restablecer de una deshacia a la otra.
        Q = '- Desea desactivar las notificaciones de Windows? (Apaga los avisos emergentes de Windows y de las apps)'
        Hace = 'apaga los avisos emergentes de Windows y de las apps. No toca el Centro de notificaciones ni el calendario del reloj: eso lo hace "Quitar el calendario del reloj". Para que no salga ninguna, ni las del antivirus, esta "Apagar TODAS las notificaciones".'
        Favor = 'nada te tapa la pantalla en partida.'
        Contra = 'no ves avisos de apps como Discord o el correo, ni las invitaciones de Xbox a partidas o grupos. No sirve si una app se pone al frente por su cuenta (una actualizacion o un cuadro de Discord, Brave o Spotify): eso no es un aviso y puede seguir pasando.'
        S = {
            Opt-Ini 'Notificaciones de Windows'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled' 'REG_DWORD' '0'
            Opt-Fin 'Notificaciones desactivadas (se aplica al reiniciar el Explorador o la PC)'
        }
        R = {
            Opt-Ini 'Notificaciones de Windows (restaurar)'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled'
            Remove-Item -LiteralPath (Join-Path $env:ProgramData 'Brio\ntt_avisos.txt') -Force -ErrorAction SilentlyContinue
            # Hasta v1.0.13 esta opcion tambien apagaba el Centro de notificaciones. En Windows 11 lo devuelve "cal"; en Windows 10 "cal" no existe, asi que se devuelve aca
            if (($script:Build -gt 0) -and ($script:Build -lt 22000)) { Reg-Del 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableNotificationCenter' }
            Opt-Fin 'Notificaciones restauradas (se aplica al reiniciar el Explorador o la PC)'
        }
    },
    @{
        Id = 'xm'; Seccion = 'MODO JUEGO Y GAME BAR'
        Q = '- Desea desactivar el Modo Xbox? (La pantalla completa tipo consola de Windows 11)'
        Hace = 'apaga el Modo Xbox de Windows 11 (la pantalla completa tipo consola con la app de Xbox).'
        Favor = 'no se abre ni te lo ofrece Windows si no lo usas. No cambia los FPS: es solo por comodidad.'
        Contra = 'para usar la PC como consola con el control, lo tenes que volver a prender.'
        S = {
            Opt-Ini 'Modo Xbox'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GamingConfiguration' 'GamingHomeApp' 'REG_SZ' ''
            Opt-Fin 'Modo Xbox desactivado'
        }
        R = {
            Opt-Ini 'Modo Xbox (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GamingConfiguration' 'GamingHomeApp' 'REG_SZ' 'Microsoft.GamingApp_8wekyb3d8bbwe!Microsoft.Xbox.App'
            Opt-Fin 'Modo Xbox restaurado'
        }
    },
    @{
        # Nunca va en un perfil: la app avisa antes de aplicarla (AvisosXbox y Advertencias en Brio.ps1)
        Id = 'xbt'; Seccion = 'MODO JUEGO Y GAME BAR'
        Q = '- Desea quitar Xbox completo? (SOLO si nunca usas Xbox, Game Pass, Minecraft ni juegos de la Microsoft Store)'
        Hace = 'apaga y deshabilita los servicios de Xbox y de Gaming Services, borra y desprovisiona la app de Xbox, Gaming Services, Xbox Identity Provider, Xbox TCUI, la transcripcion del chat de Xbox y la Xbox Game Bar (tambien su paquete viejo), y apaga las grabaciones (GameDVR), el atajo del joystick, el Modo Xbox y la tarea de guardado en la nube. En los Ryzen X3D de dos bloques deja instalada la Game Bar (el driver de V-Cache la usa) y solo apaga sus grabaciones.'
        Favor = 'lo maximo para sacar Xbox: ningun servicio, app ni tarea de Xbox queda cargado ni arranca con Windows.'
        Contra = 'Game Pass, Minecraft Bedrock y el Launcher de Minecraft, y los juegos de la Microsoft Store y de la app de Xbox dejan de funcionar, y no podes jugar online con tu cuenta Xbox. Restablecer reinstala la app de Xbox, Gaming Services, Xbox Identity Provider y la Game Bar con winget (hace falta internet); lo demas lo instala la app de Xbox o la Store. Pide reiniciar.'
        S = {
            Opt-Ini 'Quitar Xbox completo'
            $x3d = ((Act 'GB_CHECK') -ge 10)
            foreach ($n in $XbtServicios) {
                Svc $n 'disabled' '4'
                Svc-Parar $n
            }
            Tarea $XbtTarea 'disable'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'GamepadNexusChordEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GamingConfiguration' 'GamingHomeApp' 'REG_SZ' ''
            $apps = $XbtApps
            if ($x3d) {
                # Igual que "Borrar la app Xbox Game Bar": en estos Ryzen la Game Bar queda y la politica no la bloquea
                Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
                Say '  Tu Ryzen X3D usa la Game Bar para mandar los juegos al bloque con V-Cache: se deja instalada.' 'Yellow'
            } else {
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 'REG_DWORD' '0'
                $apps = @($XbtApps) + @($XbtGameBar)
            }
            Say '  Borrando las apps de Xbox, un momento...'
            Resps (Act 'APPX_OFF' ($apps -join ','))
            # Despues de borrar: sin esto vuelve el aviso "Get an app to open ms-gamingoverlay"
            if (-not $x3d) { foreach ($p in $GameBarProtocolos) { Protocolo $p } }
            Opt-Fin 'Xbox quitado (se termina de aplicar al reiniciar)'
        }
        R = {
            Opt-Ini 'Quitar Xbox completo (restaurar)'
            foreach ($p in $GameBarProtocolos) { Proto-Del $p }
            Say '  Reinstalando la app de Xbox, Gaming Services, Xbox Identity Provider y la Game Bar desde la Store...'
            Resps (Act 'APPX_ON' ($XbtReinstalar -join ','))
            # Inicio como viene en Windows. Si Gaming Services no se pudo reinstalar, sus servicios no existen y quedan OMITIDO.
            foreach ($n in 'XblAuthManager', 'XblGameSave', 'XboxGipSvc', 'XboxNetApiSvc') { Svc $n 'demand' '3' }
            foreach ($n in 'GamingServices', 'GamingServicesNet') { Svc $n 'auto' '2'; Svc-Arrancar $n }
            Tarea $XbtTarea 'enable'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' '1'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled'
            Reg-Set 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\GameBar' 'GamepadNexusChordEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\GamingConfiguration' 'GamingHomeApp' 'REG_SZ' 'Microsoft.GamingApp_8wekyb3d8bbwe!Microsoft.Xbox.App'
            Log 'ATENCION' 'reinstalar a mano si hace falta: Xbox TCUI, la transcripcion del chat de Xbox (XboxSpeechToTextOverlay) y la app vieja Xbox Console Companion (XboxApp) no tienen instalador por winget. Xbox TCUI lo instala la app de Xbox o el primer juego que lo pida; los otros, desde la Microsoft Store si los usabas. Minecraft no se habia borrado.'
            Say '  Xbox TCUI y la transcripcion del chat de Xbox no se reinstalan solos: los instala la app de Xbox o la Microsoft Store si hacen falta (mira el log).' 'Yellow'
            Opt-Fin 'Xbox restaurado (reinicia la PC y abri la app de Xbox para terminar)'
        }
    },
    @{
        # v1.0.13: "GPU por hardware y juegos en ventana" se dividio en gf (GPU acelerada por hardware) y wgo (juegos en ventana)
        Id = 'gf'; Seccion = 'GRAFICOS'
        Q = '- Desea activar la GPU acelerada por hardware? (HAGS: hace falta para el Frame Generation; pide reiniciar)'
        Hace = 'activa la "Programacion de GPU acelerada por hardware" (HAGS): la placa de video organiza su propia memoria y su cola de trabajo.'
        Favor = 'un poco menos de latencia, y hace falta para el Frame Generation (DLSS 3 y FSR 3).'
        Contra = 'en algunas PCs viejas puede dar problemas; R lo vuelve atras.'
        S = {
            Opt-Ini 'GPU acelerada por hardware'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 'REG_DWORD' '2'
            Opt-Fin 'GPU acelerada por hardware activada (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'GPU acelerada por hardware (restaurar)'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
            Opt-Fin 'GPU acelerada por hardware como la deja Windows (se aplica al reiniciar)'
        }
    },
    @{
        # v1.0.15: junta "Optimizaciones para juegos en ventana" (wgo) y "Sin optimizacion de pantalla completa" (fso).
        # Los juegos se eligen en la app ("Elegir juegos"): FSOSEL=1 y FSOJ=procesos elegidos (vacio = ninguno). Sin FSOSEL van todos los detectados.
        Id = 'fso'; Seccion = 'GRAFICOS'
        Q = '- Desea optimizar tus juegos en pantalla completa y en ventana? (Ventana y sin bordes con el modo moderno; en los juegos que elijas, pantalla completa real)'
        Hace = 'activa "Optimizaciones para juegos en ventana" (solo Windows 11): los juegos DirectX 10 y 11 en ventana o sin bordes usan el modo moderno de presentacion. Ademas, a los juegos que elijas con "Elegir juegos" les marca "Deshabilitar optimizaciones de pantalla completa" e "Invalidar el escalado de DPI alto: lo hace la Aplicacion" (Propiedades > Compatibilidad). Si nunca elegiste, van todos los juegos que se detectan solos (Steam, Epic, EA, etc.).'
        Favor = 'menos latencia en ventana, sin bordes y en pantalla completa. En ventana tambien andan Auto HDR y la frecuencia variable (G-Sync o FreeSync), y cada juego elegido controla su propio escalado, sin que Windows lo estire.'
        Contra = 'en algun juego viejo puede cambiar como se ve. Si un juego elegido pierde el modo sin bordes moderno o el Alt+Tab tarda, sacalo de la lista. Hay que cerrar y abrir el juego.'
        S = {
            Opt-Ini 'Juegos en pantalla completa y en ventana'
            # Parte 1: juegos en ventana (no existe en Windows 10)
            if (($Build -gt 0) -and ($Build -lt 22000)) { Log 'INFO' ('Juegos en ventana: necesita Windows 11 - build ' + $Build + '; solo se ajusta la pantalla completa') }
            else { Resps (Act 'DX' 'SwapEffectUpgradeEnable=1;') }
            # Parte 2: pantalla completa y DPI de los juegos elegidos
            $lay = 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
            $bak = Join-Path (Join-Path $env:ProgramData 'Brio') 'fso.txt'
            $guardado = [ordered]@{}
            if (Test-Path -LiteralPath $bak) { foreach ($l in (Get-Content -LiteralPath $bak)) { $c = $l -split "`t"; if ($c.Count -ge 1 -and $c[0]) { $guardado[$c[0]] = $(if ($c.Count -ge 2) { $c[1] } else { '' }) } } }
            $conLista = ([string]$env:FSOSEL -eq '1')
            $elegidos = @(([string]$env:FSOJ -split ',') | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
            $hecho = 0; $vuelto = 0
            # Los que tocaste antes y ya no estan en la lista vuelven a como estaban
            if ($conLista) {
                foreach ($ex in @($guardado.Keys)) {
                    $pr = [IO.Path]::GetFileNameWithoutExtension($ex).ToLower()
                    if ($elegidos -contains $pr) { continue }
                    if ($guardado[$ex]) { Reg-Set $lay $ex 'REG_SZ' $guardado[$ex] } else { Reg-Del $lay $ex }
                    $guardado.Remove($ex); $vuelto++
                }
            }
            foreach ($j in @(Juegos-Detectados | Where-Object { $_.Dir -and (-not (Afi-Prohibido $_.Proc)) -and ((-not $conLista) -or ($elegidos -contains ([string]$_.Proc).ToLower())) })) {
                $exes = @(Get-ChildItem -LiteralPath $j.Dir -Filter ($j.Proc + '.exe') -File -Recurse -Depth 5 -Force -ErrorAction SilentlyContinue)
                foreach ($f in $exes) {
                    $ex = $f.FullName
                    $l0 = Reg-Leer $lay $ex
                    $prev = $(if ($l0) { [string]$l0.Valor } else { '' })
                    if (-not $guardado.Contains($ex)) { $guardado[$ex] = $prev }
                    # Se conservan las otras marcas que ya tuviera (por ejemplo RUNASADMIN) y se sacan las de DPI que chocan
                    $otras = @($prev -split '\s+' | Where-Object { $_ -and ($_ -ne '~') -and ($_ -notin 'DPIUNAWARE', 'GDIDPISCALING', 'HIGHDPIAWARE', 'DISABLEDXMAXIMIZEDWINDOWEDMODE') })
                    Reg-Set $lay $ex 'REG_SZ' ((@('~') + $otras + @('DISABLEDXMAXIMIZEDWINDOWEDMODE', 'HIGHDPIAWARE')) -join ' ')
                    $hecho++
                }
            }
            if (($hecho -eq 0) -and (-not $conLista)) { Log 'INFO' 'no se encontro ningun juego instalado para la pantalla completa'; Say '  No se detecto ningun juego instalado: la pantalla completa no se toco.' 'Yellow' }
            # La copia queda aunque este vacia: dice que la opcion esta aplicada y guarda como estaba cada juego
            $d = Split-Path -Parent $bak
            if (-not (Test-Path -LiteralPath $d)) { New-Item -Path $d -ItemType Directory -Force | Out-Null; Proteger-Carpeta $d }
            [IO.File]::WriteAllLines($bak, [string[]]@($guardado.Keys | ForEach-Object { $_ + "`t" + $guardado[$_] }), (New-Object Text.UTF8Encoding $true))
            if ($vuelto -gt 0) { Log 'INFO' ($vuelto.ToString() + ' ejecutables que sacaste de la lista volvieron a como estaban') }
            Resps (Juegos-Auto-Tarea $true)
            Opt-Fin ('Juegos en ventana optimizados y pantalla completa real en ' + $hecho + ' ejecutables (cerra y abri el juego)')
        }
        R = {
            Opt-Ini 'Juegos en pantalla completa y en ventana (restaurar)'
            if (-not (($Build -gt 0) -and ($Build -lt 22000))) { Resps (Act 'DX' 'SwapEffectUpgradeEnable=DEL;') }
            $lay = 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
            $bak = Join-Path (Join-Path $env:ProgramData 'Brio') 'fso.txt'
            if (-not (Test-Path -LiteralPath $bak)) { Log 'OK' 'ya estaba: no hay juegos tocados por este script' }
            else {
                foreach ($l in (Get-Content -LiteralPath $bak)) {
                    $c = $l -split "`t"
                    if (-not $c[0]) { continue }
                    if ($c.Count -ge 2 -and $c[1]) { Reg-Set $lay $c[0] 'REG_SZ' $c[1] } else { Reg-Del $lay $c[0] }
                }
                Remove-Item -LiteralPath $bak -Force -ErrorAction SilentlyContinue
            }
            Resps (Juegos-Auto-Tarea $false)
            Opt-Fin 'Juegos en ventana como los deja Windows y cada juego con sus ajustes de compatibilidad anteriores'
        }
    },
    @{
        Id = 'mpo'; Seccion = 'GRAFICOS'
        Q = '- Desea desactivar MPO? (Evita parpadeos y cursor invisible; pide reiniciar)'
        Hace = 'apaga MPO (Multiplane Overlay), una funcion de Windows que superpone capas de imagen en pantalla y en algunas PCs causa parpadeos.'
        Favor = 'arregla parpadeos, pantallas negras y cursor invisible en algunas PCs.'
        Contra = 'si no tenias esos problemas, puede subir un poco el uso de la GPU en ventana.'
        S = {
            Opt-Ini 'MPO'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode' 'REG_DWORD' '5'
            Opt-Fin 'MPO desactivado (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'MPO (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode'
            Opt-Fin 'MPO restaurado (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'msi'; Seccion = 'GRAFICOS'
        Q = '- Desea activar el modo MSI en la placa de video y la de red? (Menos latencia; pide reiniciar)'
        Hace = 'la placa de video y la de red le avisan al procesador con mensajes directos (MSI) en vez de usar la linea compartida vieja: es una forma mas moderna de comunicarse con el procesador.'
        Favor = 'un poco menos de latencia y de microtirones. Muchas placas nuevas ya vienen asi, en ese caso no cambia nada.'
        Contra = 'si el driver no lo soporta bien, al reiniciar podes ver pantalla negra o quedarte sin internet.'
        S = {
            Opt-Ini 'Modo MSI'
            Resps (Act 'MSI_ON')
            Opt-Fin 'Modo MSI activado (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Modo MSI (restaurar)'
            Resps (Act 'MSI_OFF')
            Opt-Fin 'Modo MSI vuelto a como estaba (se aplica al reiniciar)'
        }
    },
    @{
        # v1.0.17: DisableDynamicPstate no esta documentado por NVIDIA; se comprueba con: nvidia-smi --query-gpu=pstate --format=csv (tiene que decir P0 sin jugar)
        Id = 'gpx'; Seccion = 'GRAFICOS'
        Q = '- Desea que la placa NVIDIA no baje la velocidad? (Mas consumo y calor siempre; pide reiniciar)'
        Hace = 'deja la placa de video NVIDIA siempre en su modo de maximo rendimiento (P0), tambien en el escritorio. Es un ajuste que NVIDIA no documenta.'
        Favor = 'en juegos livianos o viejos, donde la placa trabaja poco y baja la velocidad a cada rato, puede sacar microtirones. En juegos pesados no cambia nada: ahi ya va al maximo.'
        Contra = 'consume y calienta mas todo el tiempo, aunque no juegues. No sube los FPS maximos, y al actualizar el driver puede que tengas que aplicarla de nuevo.'
        S = {
            Opt-Ini 'Placa NVIDIA siempre al maximo'
            $ks = @(Claves-Nvidia $true)
            if ($ks.Count -eq 0) { Resps 2 }
            foreach ($k in $ks) { Reg-Set $k 'DisableDynamicPstate' 'REG_DWORD' '1' }
            Opt-Fin 'Placa NVIDIA siempre al maximo (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Placa NVIDIA siempre al maximo (restaurar)'
            foreach ($k in @(Claves-Nvidia $false)) { Reg-Del $k 'DisableDynamicPstate' }
            Opt-Fin 'La placa NVIDIA vuelve a bajar la velocidad cuando no hace falta (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'pca'; Seccion = 'GRAFICOS'
        Q = '- Desea apagar el Asistente de compatibilidad de programas? (PcaSvc: evita ventanas que roban el foco en partida; pide reiniciar)'
        Hace = 'apaga el Asistente para la compatibilidad de programas (PcaSvc), el servicio que vigila los programas viejos y muestra carteles como "Puede que este programa no se haya instalado correctamente".'
        Favor = 'no salen esos carteles, que pueden aparecer en medio de una partida y sacarte del juego.'
        Contra = 'Windows ya no te avisa ni te ofrece arreglar los programas viejos que fallan.'
        S = {
            Opt-Ini 'Asistente de compatibilidad (PcaSvc)'
            Svc 'PcaSvc' 'disabled' '4'
            Svc-Parar 'PcaSvc'
            Opt-Fin 'Asistente de compatibilidad desactivado (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Asistente de compatibilidad (restaurar)'
            Svc 'PcaSvc' 'delayed-auto' '2'
            Svc-Arrancar 'PcaSvc'
            Opt-Fin 'Asistente de compatibilidad restaurado (inicio automatico retrasado)'
        }
    },
    @{
        Id = 'tr'; Seccion = 'TEMPORIZADOR Y LATENCIA'
        Q = '- Desea que el reloj interno de Windows trabaje al minimo (aka. Timer Resolution)? (Se actualiza cada 0.5 ms: menos tirones y latencia)'
        Hace = 'deja el reloj interno de Windows (el que despierta a los programas) en 0.5 ms fijo para todo el sistema, en vez de los 15.6 ms de siempre: los juegos reciben el tiempo mas seguido y los frames salen mas parejos.'
        Favor = 'menos latencia y tiempos de frame mas parejos.'
        Contra = 'mas consumo y calor, sobre todo en notebook. Lo mantiene BrioFondo, el unico programa de Brio en segundo plano (arranca al iniciar sesion).'
        Saltar = {
            if ((Respuesta 'tr') -ne 'S') { return $false }
            # En Windows 10 (2004 o mas nuevo) cada programa tiene su propio temporizador: uno fijo para todo el sistema no llega a los juegos.
            if (($Build -gt 0) -and ($Build -lt 22000)) { Log 'SALTADO' ('Temporizador: el temporizador global fijo necesita Windows 11 - build ' + $Build); return $true }
            return $false
        }
        S = {
            Opt-Ini 'Temporizador al minimo'
            Resps (Act 'TIMER_ON')
            Opt-Fin 'Temporizador fijo en el minimo para todo el sistema (se aplica del todo al reiniciar)'
        }
        R = {
            Opt-Ini 'Temporizador (restaurar)'
            Resps (Act 'TIMER_OFF')
            Opt-Fin 'Temporizador restaurado al valor por defecto de Windows'
        }
    },
    @{
        # v1.0.16
        Id = 'bcd'; Seccion = 'TEMPORIZADOR Y LATENCIA'
        Q = '- Desea sacar los ajustes forzados del reloj del sistema? (HPET y otros que dejan guias viejas u otros optimizadores; pide reiniciar)'
        Hace = 'revisa el arranque de Windows y saca los ajustes del reloj que guias viejas y otros optimizadores dejan forzados (useplatformclock, que obliga a usar el HPET, useplatformtick, disabledynamictick y tscsyncpolicy), asi Windows usa el reloj que corresponde a tu procesador. Si no hay ninguno, no cambia nada.'
        Favor = 'con el HPET forzado los juegos pierden FPS y tienen mas tirones, porque leer la hora se vuelve lento; sacarlo deja la PC como viene de fabrica.'
        Contra = 'si pusiste alguno a proposito, se pierde hasta que lo restablezcas. Si tenes BitLocker, se suspende hasta el proximo reinicio para que no te pida la clave.'
        S = {
            Opt-Ini 'Reloj del sistema sin ajustes forzados'
            Resps (Act 'BCD_LIMPIO')
            Opt-Fin 'Reloj del sistema como lo maneja Windows (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Reloj del sistema (restaurar)'
            Resps (Act 'BCD_R')
            Opt-Fin 'Ajustes del reloj otra vez como estaban (se aplica al reiniciar)'
        }
    },
    @{
        # v1.0.17. Va despues de bcd: si estan las dos, bcd limpia lo ajeno y esta deja puesto lo suyo. No esta en ningun perfil
        Id = 'dyt'; Seccion = 'TEMPORIZADOR Y LATENCIA'
        Q = '- Desea que el reloj de Windows no haga pausas en reposo (aka. Disable Dynamic Tick)? (Experimental; pide reiniciar)'
        Hace = 'evita que Windows frene su reloj cuando el procesador no tiene nada que hacer (disabledynamictick) y pone en 0 el tiempo para juntar temporizadores (CoalescingTimerInterval). Se puede usar junto con Resolucion del temporizador: esa elige cada cuanto late el reloj y esta hace que no se saltee latidos.'
        Favor = 'en algunas PCs baja un poco la latencia. Es experimental: no hay mediciones serias que lo confirmen y Microsoft no documenta CoalescingTimerInterval.'
        Contra = 'el procesador descansa menos: mas consumo y calor aunque no juegues, y menos bateria en notebook. En algunas PCs el mouse o los juegos andan peor: si no notas mejora, restablecelo. Si tenes BitLocker, se suspende hasta el proximo reinicio para que no te pida la clave.'
        S = {
            Opt-Ini 'Reloj de Windows sin pausas'
            Resps (Act 'DYT_ON')
            Opt-Fin 'Reloj de Windows sin pausas (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Reloj de Windows sin pausas (restaurar)'
            Resps (Act 'DYT_R')
            Opt-Fin 'Reloj de Windows como estaba (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'ram'; Seccion = 'LIMPIEZA DE RAM (STANDBY LIST)'
        Q = '- Desea activar la limpieza automatica de la memoria en espera? (Vacia la cache de la RAM cuando quedan menos de 1024 MB libres)'
        Hace = 'BrioFondo, el unico programa de Brio en segundo plano, vacia la memoria en espera (archivos que Windows guarda en la RAM libre para volver a abrirlos rapido) cuando quedan menos de 1024 MB libres.'
        Favor = 'puede evitar tirones en los juegos que se traban cuando esa cache llena la RAM.'
        Contra = 'lo que estaba en esa cache se vuelve a leer del disco la proxima vez. En la mayoria de las PCs Windows ya libera esa memoria solo cuando un juego la pide.'
        S = {
            Opt-Ini 'Limpieza de RAM automatica'
            Resps (Act 'RAM_ON')
            Opt-Fin 'Limpiador de RAM activado'
        }
        R = {
            Opt-Ini 'Limpieza de RAM (restaurar)'
            Resps (Act 'RAM_OFF')
            Opt-Fin 'Limpiador de RAM desactivado'
        }
    },
    @{
        Id = 'sm'; Seccion = 'LIMPIEZA DE RAM (STANDBY LIST)'
        Q = '- Desea apagar la precarga de programas (SysMain y Prefetch)? (Necesita 16 GB de RAM y Windows en SSD)'
        Hace = 'apaga SysMain (antes llamado Superfetch), el servicio que aprende que programas usas y los deja cargados de antemano en la RAM libre, y Prefetch, que anota como arranca cada programa para abrirlo mas rapido. Tambien queda apagada la compresion de memoria, porque depende de SysMain.'
        Favor = 'Windows deja de leer el disco en segundo plano para precargar programas y la RAM de esa precarga queda libre. Con 16 GB o mas y un SSD, la diferencia en los juegos suele ser chica.'
        Contra = 'los programas que usas seguido abren un poco mas lento la primera vez despues de prender la PC. Sin la compresion de memoria, si la RAM se llena Windows usa antes el disco. No va junto con "Activar la compresion de memoria": si marcas las dos, la app te pregunta cual dejar.'
        Saltar = {
            if ((Respuesta 'sm') -ne 'S') { return $false }
            if (($RamGB -ge 16) -and (-not $EsHdd)) { return $false }
            Say ''
            Say '  SysMain/Prefetch se omite: hace falta 16 GB de RAM o mas y Windows en SSD o NVMe.'
            Log 'SALTADO' ('SysMain/Prefetch: RAM ' + $RamGB + ' GB, disco HDD=' + $(if ($EsHdd) { 1 } else { 0 }))
            return $true
        }
        S = {
            Opt-Ini 'SysMain y Prefetch'
            $pf = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters'
            Svc 'SysMain' 'disabled' '4'
            Reg-Set $pf 'EnablePrefetcher' 'REG_DWORD' '0'
            Reg-Set $pf 'EnableSuperfetch' 'REG_DWORD' '0'
            Svc-Parar 'SysMain'
            Opt-Fin 'SysMain y Prefetch desactivados'
        }
        R = {
            Opt-Ini 'SysMain y Prefetch (restaurar)'
            $pf = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters'
            Svc 'SysMain' 'auto' '2'
            Reg-Set $pf 'EnablePrefetcher' 'REG_DWORD' '3'
            Reg-Set $pf 'EnableSuperfetch' 'REG_DWORD' '3'
            Svc-Arrancar 'SysMain'
            Opt-Fin 'SysMain y Prefetch restaurados'
        }
    },
    @{
        # v1.0.15: vuelven a ser una sola (en v1.0.13 se habian separado en pe, pci y dsk). Con una o dos partes aplicadas sale "Desactualizada".
        Id = 'pe'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea desactivar el ahorro de energia de USB, PCI Express y discos? (Evita microcortes y tirones)'
        Hace = 'en el plan activo apaga la suspension selectiva de USB y el ahorro de energia de USB 3, y la administracion de energia del enlace PCI Express (ASPM), con corriente y a bateria. Ademas, con la PC enchufada, los discos ya no se apagan por inactividad.'
        Favor = 'evita microcortes del mouse, el teclado y los auriculares USB, microtirones con placas de video o SSD que se llevan mal con ese ahorro, y los tirones de unos segundos cuando un disco HDD se vuelve a encender.'
        Contra = 'en reposo la PC gasta unos vatios mas, la placa de video y los SSD NVMe pueden calentar un poco mas y los discos HDD quedan girando; en notebook la bateria dura menos (tambien con la tapa cerrada).'
        S = {
            Opt-Ini 'Ahorro de energia de USB, PCI Express y discos'
            Resps (Act 'PWR_OFF' 'usb')
            Resps (Act 'PWR_OFF' 'pcie')
            Resps (Act 'PWR_OFF' 'disco')
            Opt-Fin 'Ahorro de energia de USB, PCI Express y discos desactivado'
        }
        R = {
            Opt-Ini 'Ahorro de energia de USB, PCI Express y discos (restaurar)'
            Resps (Act 'PWR_ON' 'usb')
            Resps (Act 'PWR_ON' 'pcie')
            Resps (Act 'PWR_ON' 'disco')
            Opt-Fin 'Ahorro de energia de USB, PCI Express y discos como lo deja Windows'
        }
    },
    @{
        # v1.0.16: aparte de pe (que es el plan de energia): esta es la casilla de cada aparato en el Administrador de dispositivos
        Id = 'usb'; Seccion = 'PLAN Y AHORRO DE ENERGIA'
        Q = '- Desea que Windows no apague tus aparatos USB para ahorrar energia? (Mouse, teclado, auriculares y concentradores USB)'
        Hace = 'en cada concentrador y aparato USB conectado (mouse, teclado, auriculares, joystick) desmarca "Permitir que el equipo apague este dispositivo para ahorrar energia", la casilla del Administrador de dispositivos. Es aparte del ahorro de USB del plan de energia.'
        Favor = 'evita que el mouse, el teclado o los auriculares se corten un instante o tarden en responder despues de un rato sin usarlos.'
        Contra = 'en reposo la PC gasta un poco mas y en notebook la bateria dura algo menos. Lo que conectes despues viene con el ahorro prendido: volve a aplicarla.'
        S = {
            Opt-Ini 'Ahorro de energia de cada aparato USB'
            Resps (Act 'USBPM_OFF')
            Opt-Fin 'Windows ya no apaga tus aparatos USB para ahorrar energia'
        }
        R = {
            Opt-Ini 'Ahorro de energia de cada aparato USB (restaurar)'
            Resps (Act 'USBPM_ON')
            Opt-Fin 'Windows puede volver a apagar tus aparatos USB para ahorrar energia'
        }
    },
    @{
        Id = 'nic'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea desactivar el ahorro de energia de la red? (Menos picos de ping; no toca Wake-on-LAN; pide reiniciar)'
        Hace = 'apaga en tus placas de red conectadas las opciones que bajan la potencia del enlace cuando hay poco trafico (Energy Efficient Ethernet, Green Ethernet y Power Saving Mode, segun la placa). Wake-on-LAN no se toca. Si despues te conectas por otra placa (el WiFi, un adaptador USB), se lo pone sola apenas se conecta.'
        Favor = 'evita picos de ping y microcortes cuando la placa sale del modo de ahorro.'
        Contra = 'la placa gasta un poco mas en reposo; en algunas placas puede causar cortes, y R lo vuelve atras. Deja una tarea de Windows (BrioRed) que corre solo cuando te conectas a una red, y se borra al restaurar.'
        S = {
            Opt-Ini 'Ahorro de energia de la placa de red'
            Resps (Act 'NIC_OFF')
            Resps (Red-Auto 'nic' $true)
            Opt-Fin 'Ahorro de energia de la placa de red desactivado (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Ahorro de energia de la placa de red (restaurar)'
            Resps (Act 'NIC_ON')
            Resps (Red-Auto 'nic' $false)
            Opt-Fin 'Ahorro de energia de la placa de red restaurado (se aplica al reiniciar)'
        }
    },
    @{
        # v1.0.16
        Id = 'nim'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea apagar la moderacion de interrupciones de la placa de red? (Cada paquete se procesa al instante; pide reiniciar)'
        Hace = 'apaga "Interrupt Moderation" en tus placas de red conectadas: la placa avisa al procesador por cada paquete que llega, en vez de juntar varios y avisar cada tanto. Si despues te conectas por otra placa (el WiFi, un adaptador USB), se lo pone sola apenas se conecta.'
        Favor = 'los paquetes del juego se procesan apenas llegan: puede bajar un poco la latencia y los picos de ping que se generan dentro de tu PC.'
        Contra = 'el procesador recibe muchos mas avisos: con descargas grandes o internet de mas de 500 Mbps puede subir el uso de CPU. El efecto es chico y depende de la placa; R lo vuelve atras. Deja una tarea de Windows (BrioRed) que corre solo cuando te conectas a una red, y se borra al restaurar.'
        S = {
            Opt-Ini 'Moderacion de interrupciones de la placa de red'
            Resps (Act 'NIM_OFF')
            Resps (Red-Auto 'nim' $true)
            Opt-Fin 'Moderacion de interrupciones apagada (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Moderacion de interrupciones de la placa de red (restaurar)'
            Resps (Act 'NIM_R')
            Resps (Red-Auto 'nim' $false)
            Opt-Fin 'Moderacion de interrupciones como estaba (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'dup'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea limitar el cable a 1 Gbps? (Para placas de cable de 2.5 Gbps o mas que se cortan solas; pide reiniciar)'
        Hace = 'pone la placa de cable en 1 Gbps fijo en vez de automatico (Speed & Duplex = 1.0 Gbps Full Duplex). Solo en placas de 2.5 Gbps o mas, como las Realtek 2.5GbE.'
        Favor = 'arregla los cortes de unos segundos en los que el cable se desconecta y se vuelve a conectar solo. Con internet de 1 Gbps o menos no perdes nada.'
        Contra = 'la placa no pasa de 1 Gbps: si tu internet es de mas de 1 Gbps, o pasas archivos entre PCs de tu casa, va mas lento; R lo vuelve atras.'
        S = {
            Opt-Ini 'Cable a 1 Gbps'
            Resps (Act 'DUP_ON')
            Opt-Fin 'Cable limitado a 1 Gbps (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Cable a 1 Gbps (restaurar)'
            Resps (Act 'DUP_R')
            Opt-Fin 'Velocidad del cable otra vez en automatico (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'wf'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea usar WiFi y cable a la vez sin cortes? (Para PCs con WiFi y cable; el cable queda primero)'
        Hace = 'deja el WiFi y el cable conectados a la vez: Windows ya no corta el WiFi cuando enchufas el cable, el cable queda primero y el WiFi no se apaga por ahorro de energia.'
        Favor = 'el WiFi deja de desconectarse solo en las PCs que tienen WiFi y cable (como las placas madre con WiFi integrado).'
        Contra = 'un poco mas de consumo, porque las dos conexiones quedan prendidas.'
        S = {
            Opt-Ini 'WiFi y cable a la vez'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WcmSvc\GroupPolicy' 'fMinimizeConnections' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WcmSvc\GroupPolicy' 'fSoftDisconnectConnections' 'REG_DWORD' '0'
            Resps (Act 'WIFILAN_ON')
            Opt-Fin 'WiFi y cable a la vez activado'
        }
        R = {
            Opt-Ini 'WiFi y cable a la vez (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WcmSvc\GroupPolicy' 'fMinimizeConnections'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WcmSvc\GroupPolicy' 'fSoftDisconnectConnections'
            Resps (Act 'WIFILAN_R')
            Opt-Fin 'WiFi y cable restaurados'
        }
    },
    @{
        Id = 'w5g'; Seccion = 'WIFI'
        Q = '- Desea que tu WiFi prefiera la banda de 5 GHz? (Solo si te conectas por WiFi; pide reiniciar)'
        Hace = 'en las opciones avanzadas de tu placa WiFi pone la banda preferida en 5 GHz: si tu router tiene las dos redes con el mismo nombre, Windows se conecta a la de 5 GHz antes que a la de 2.4 GHz. No apaga la de 2.4 GHz.'
        Favor = 'la de 5 GHz tiene menos interferencia de los vecinos, microondas y Bluetooth: ping mas parejo y mas velocidad cerca del router.'
        Contra = 'la de 5 GHz atraviesa peor las paredes: si estas lejos del router o con varias paredes en el medio, puede andar peor que la de 2.4 GHz. Si tu router tiene dos redes con nombres distintos, elegi la de 5 GHz a mano: esta opcion no cambia de red.'
        S = {
            Opt-Ini 'WiFi en 5 GHz'
            Resps (Act 'WB5_ON')
            Opt-Fin 'WiFi prefiere 5 GHz (se aplica al reconectar el WiFi o al reiniciar)'
        }
        R = {
            Opt-Ini 'WiFi en 5 GHz (restaurar)'
            Resps (Act 'WB5_R')
            Opt-Fin 'Banda preferida del WiFi como estaba'
        }
    },
    @{
        Id = 'wro'; Seccion = 'WIFI'
        Q = '- Desea que tu WiFi no salte de antena mientras jugas? (Itinerancia al minimo; solo si te conectas por WiFi; pide reiniciar)'
        Hace = 'baja al minimo la agresividad de itinerancia (roaming) de tu placa WiFi: deja de buscar todo el tiempo otra antena o repetidor con mejor senal.'
        Favor = 'menos micro cortes y picos de ping de un segundo cuando la placa busca otra antena en plena partida. Sirve sobre todo con repetidores o redes mesh.'
        Contra = 'si te moves por la casa con la notebook, se queda pegada mas tiempo a la antena lejana antes de pasar a una mas cerca. En una PC que no se mueve no perdes nada.'
        S = {
            Opt-Ini 'WiFi sin saltos de antena'
            Resps (Act 'WRO_ON')
            Opt-Fin 'Itinerancia del WiFi al minimo (se aplica al reconectar el WiFi o al reiniciar)'
        }
        R = {
            Opt-Ini 'WiFi sin saltos de antena (restaurar)'
            Resps (Act 'WRO_R')
            Opt-Fin 'Itinerancia del WiFi como estaba'
        }
    },
    @{
        Id = 'wps'; Seccion = 'WIFI'
        Q = '- Desea apagar el ahorro de energia del WiFi? (Solo si te conectas por WiFi; pide reiniciar)'
        Hace = 'pone el WiFi en maximo rendimiento en todos tus planes de energia (enchufada y a bateria) y, si tu placa lo tiene, apaga el ahorro de energia MIMO (SMPS).'
        Favor = 'la placa WiFi no se adormece entre paquete y paquete: menos picos de ping y respuesta mas pareja en juegos online.'
        Contra = 'en una notebook la bateria dura algo menos cuando usas WiFi. Enchufada no se nota.'
        S = {
            Opt-Ini 'WiFi sin ahorro de energia'
            Resps (Act 'WMI_ON')
            Opt-Fin 'WiFi sin ahorro de energia (se aplica al reconectar el WiFi o al reiniciar)'
        }
        R = {
            Opt-Ini 'WiFi sin ahorro de energia (restaurar)'
            Resps (Act 'WMI_R')
            Opt-Fin 'Ahorro de energia del WiFi como estaba'
        }
    },
    @{
        Id = 'nag'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea mandar los paquetes de red sin esperar? (Algoritmo de Nagle: menos ping en juegos que usan TCP; pide reiniciar)'
        Hace = 'apaga el algoritmo de Nagle en tus conexiones de red: Windows manda cada paquete chico al instante en vez de juntarlos y esperar. Si despues te conectas por otra conexion (el WiFi, un adaptador USB), se lo pone sola apenas se conecta.'
        Favor = 'puede bajar unos milisegundos el ping en juegos que usan TCP, como Minecraft o juegos de MMO y estrategia.'
        Contra = 'la mayoria de los shooters modernos usan UDP y no notan cambio; con conexiones lentas puede subir un poco el uso de red. Deja una tarea de Windows (BrioRed) que corre solo cuando te conectas a una red, y se borra al restaurar.'
        S = {
            Opt-Ini 'Algoritmo de Nagle'
            Resps (Act 'NAGLE_OFF')
            Resps (Red-Auto 'nag' $true)
            Opt-Fin 'Algoritmo de Nagle desactivado (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Algoritmo de Nagle (restaurar)'
            Resps (Act 'NAGLE_ON')
            Resps (Red-Auto 'nag' $false)
            Opt-Fin 'Algoritmo de Nagle restaurado a como viene en Windows (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'qos'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea darle prioridad de red a tus juegos? (QoS: sus paquetes salen marcados como los mas urgentes; usa tu lista de juegos)'
        Hace = 'crea una politica de QoS de Windows para cada juego de tu lista: sus paquetes salen marcados con DSCP 46, la marca de "lo mas urgente". Es lo mismo que hace un router gamer, pero desde Windows, y no toca el juego (no es baneable).'
        Favor = 'si tu router o tu WiFi respetan esa marca (casi todos los WiFi la usan para ordenar el trafico), los paquetes del juego pasan antes que una descarga o un video en tu misma red: menos picos de ping cuando alguien mas usa internet.'
        Contra = 'si tu router ignora la marca no cambia nada, y del router para afuera (tu proveedor de internet) la marca no cuenta. No baja el ping base: no es una VPN ni cambia la ruta hasta el servidor.'
        S = {
            Opt-Ini 'Prioridad de red para tus juegos'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\QoS' 'Do not use NLA' 'REG_SZ' '1'
            Resps (Act 'QOS_ON')
            Resps (Juegos-Auto-Tarea $true)
            Opt-Fin 'Prioridad de red para tus juegos activada (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Prioridad de red para tus juegos (restaurar)'
            Resps (Act 'QOS_R')
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\QoS' 'Do not use NLA'
            Resps (Juegos-Auto-Tarea $false)
            Opt-Fin 'Prioridad de red para tus juegos quitada'
        }
    },
    @{
        Id = 'wub'; Seccion = 'CONEXION Y PLACA DE RED'
        Q = '- Desea que Windows Update no use mas de la mitad de tu internet cuando baja solo? (Menos picos de ping si se pone a bajar mientras jugas)'
        Hace = 'le pone un tope a las descargas que Windows Update y la Microsoft Store hacen solas, de fondo: usan como mucho la mitad de tu internet. Lo que bajas vos a mano (un juego de la Store, una actualizacion que tocaste) no tiene tope.'
        Favor = 'si Windows se pone a bajar una actualizacion grande mientras jugas, le deja lugar al juego: menos picos de ping y menos lag.'
        Contra = 'las actualizaciones que se bajan solas tardan un poco mas. Con un internet muy rapido casi no se nota ninguna de las dos cosas.'
        S = {
            Opt-Ini 'Tope a las descargas de fondo de Windows Update'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DOPercentageMaxBackgroundBandwidth' 'REG_DWORD' '50'
            Opt-Fin 'Las descargas de fondo de Windows Update usan como mucho la mitad de tu internet'
        }
        R = {
            Opt-Ini 'Tope a las descargas de fondo de Windows Update (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DOPercentageMaxBackgroundBandwidth'
            Opt-Fin 'Las descargas de fondo de Windows Update vuelven a usar lo que necesiten'
        }
    },
    @{
        Id = 'dns'; Seccion = 'DNS'
        Q = '- Desea cambiar el DNS por el mas rapido para tu conexion, y que se cambie solo si deja de andar? (R vuelve al DNS que tenias)'
        Hace = 'mide Cloudflare, Google, OpenDNS y el DNS de tu proveedor (el que da el router) desde tu conexion y pone el mas rapido, con el que le sigue de respaldo: si el primero se cae, Windows usa el otro al instante. Si el mas rapido es el de tu proveedor, la placa queda en DNS automatico (los dos que da el router). Ademas deja una tarea de Windows que se ejecuta al prender la PC, cuando la red cambia, cuando Windows avisa que un DNS no contesta y cada 15 minutos. Prueba paginas grandes, Discord y Steam: si el DNS se cayo o no encuentra alguno, cambia al mas rapido de los que andan. Al prender la PC pasa al mas rapido de ese momento; si anda pero hay otro claramente mas rapido, se pasa a ese (nunca con un juego de tu lista abierto); si ninguno responde, vuelve a tu DNS de antes para descartar que sea la lista, y cuando la lista vuelve a andar la retoma.'
        Favor = 'logins, matchmaking y paginas web cargan mas rapido, y si tu DNS se cae no te quedas sin paginas aunque tengas internet.'
        Contra = 'no baja el ping dentro de la partida. Deja una tarea programada de Windows (BrioDNS) que se borra al restaurar. Cuida las placas que cambio Brio y las que se conectan despues con el DNS automatico; si una tiene un DNS puesto a mano, no la toca.'
        S = {
            Opt-Ini 'DNS mas rapido'
            Resps (Act 'DNS_ON')
            Opt-Fin 'DNS cambiado por el mas rapido, con cambio automatico si deja de andar (los tiempos estan en el log)'
        }
        R = {
            Opt-Ini 'DNS (restaurar)'
            Resps (Act 'DNS_OFF')
            Opt-Fin 'DNS restaurado al que tenias antes'
        }
    },
    @{
        Id = 'mi'; Seccion = 'SEGURIDAD (MAS RENDIMIENTO)'
        Q = '- Desea desactivar la Integridad de memoria? (Mas rendimiento, menos proteccion contra drivers maliciosos)'
        Hace = 'apaga la Integridad de memoria (HVCI), que esta en Seguridad de Windows > Seguridad del dispositivo > Aislamiento del nucleo. Con ella prendida, Windows usa la virtualizacion para revisar que cada driver sea confiable antes de dejarlo cargar. Pide reiniciar.'
        Favor = 'en algunos juegos, sobre todo con procesadores viejos, unos FPS mas; en PCs nuevas suele ser poco.'
        Contra = 'un driver malicioso o con fallas de seguridad puede cargarse sin que Windows lo frene. Si tenes Riot Vanguard, se borra: REINICIA LA PC SIN FALTA antes de volver a instalarlo (o abrir VALORANT o LoL), o pueden salir errores y bucles de instalacion.'
        S = {
            Opt-Ini 'Integridad de memoria'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 'REG_DWORD' '0'
            [void](Act 'VBS_MARCA')
            Opt-Fin 'Integridad de memoria desactivada (se aplica al reiniciar)'
            Vanguard-Check
        }
        R = {
            Opt-Ini 'Integridad de memoria (restaurar)'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 'REG_DWORD' '1'
            Opt-Fin 'Integridad de memoria restaurada (se aplica al reiniciar)'
        }
    },
    @{
        # v1.0.17. La app la muestra en rojo, la pregunta 3 veces y no la marca con ningun perfil ni con "Marcar todo". Desde la consola no sale.
        Id = 'avx'; Seccion = 'SEGURIDAD (MAS RENDIMIENTO)'
        Q = '- Desea apagar el antivirus? (La proteccion en tiempo real de Defender; la PC queda sin proteccion contra virus)'
        Hace = 'apaga la proteccion en tiempo real de Defender con la directiva oficial de Windows, para que siga apagada despues de reiniciar (el interruptor de Seguridad de Windows se vuelve a prender solo). Solo cambia esa directiva: no borra Defender ni toca SmartScreen o los analisis que hagas a mano.'
        Favor = 'abrir juegos, copiar archivos grandes y descomprimir puede ir mas rapido, porque nada los revisa. En los FPS casi no se nota.'
        Contra = 'nada frena un virus: puede robarte contrasenas y cuentas o bloquear tus archivos. Windows te va a avisar seguido que esta apagado. Si solo te molesta con un juego, es mejor agregar su carpeta a las exclusiones del antivirus.'
        Saltar = { (Respuesta 'avx') -notin 'S', 'R' }
        S = {
            Opt-Ini 'Antivirus apagado'
            Resps (Act 'AVX_SI')
            Opt-Fin $(if ($script:OptF -gt 0) { 'El antivirus NO se pudo apagar: sigue encendido' } else { 'Antivirus apagado: la PC queda sin proteccion contra virus' })
        }
        R = {
            Opt-Ini 'Antivirus apagado (restaurar)'
            Resps (Act 'AVX_NO')
            Opt-Fin 'Antivirus encendido de nuevo'
        }
    },
    @{
        # v1.0.15: vuelve como opcion (en v1.0.13 y v1.0.14 solo se podia restaurar)
        Id = 'avl'; Seccion = 'SEGURIDAD (MAS RENDIMIENTO)'
        Q = '- Desea que el antivirus use menos CPU? (Limita los analisis y sigue encendido)'
        Hace = 'limita todos los analisis de Defender al 5 por ciento de CPU, lo minimo que deja Microsoft, y con prioridad baja: los programados, los que pedis vos y los que corren con la PC quieta. El antivirus sigue encendido y protegiendo igual.'
        Favor = 'si un analisis arranca mientras jugas, usa menos procesador y no te baja los FPS.'
        Contra = 'los analisis tardan bastante mas en terminar, tambien los que pedis vos.'
        Saltar = {
            if ((Respuesta 'avl') -eq 'N') { return $true }
            if ((Act 'AV_STATUS') -ge 10) {
                Log 'OMITIDO' 'Antivirus con menos CPU: el antivirus esta desactivado'
                Say '  Antivirus con menos CPU se omite: el antivirus esta apagado.'
                return $true
            }
            return $false
        }
        S = {
            Opt-Ini 'Antivirus con menos CPU'
            Resps (Act 'AV_LIGHT')
            Opt-Fin 'Antivirus con menor impacto en la CPU'
        }
        R = {
            Opt-Ini 'Antivirus liviano (restaurar)'
            Resps (Act 'AV_LIGHT_R')
            Opt-Fin 'Antivirus con su limite de CPU original'
        }
    },
    @{
        Id = 'vbs'; Seccion = 'SEGURIDAD (MAS RENDIMIENTO)'
        Q = '- Desea desactivar VBS? (Hasta 5 a 10 por ciento mas en algunos juegos; rompe Docker, WSL y Hyper-V)'
        Hace = 'apaga la seguridad basada en virtualizacion, incluida la que pide el inicio de sesion mejorado de Windows Hello.'
        Favor = 'en algunos juegos, sobre todo con procesadores viejos, hasta 5 a 10 por ciento mas de FPS; en otros casi no cambia.'
        Contra = 'deja de andar WSL, Docker, Hyper-V y las maquinas virtuales. Si usas PIN, huella o cara (Windows Hello), puede que tengas que configurarlos de nuevo: asegurate de saber tu contrasena. Si tenes Riot Vanguard, se borra: REINICIA LA PC SIN FALTA antes de volver a instalarlo (o abrir VALORANT o LoL), o pueden salir errores y bucles de instalacion.'
        S = {
            Opt-Ini 'VBS'
            Say '  Revisando el estado de la virtualizacion, un momento...'
            Resps (Act 'VBS_FEATS_OFF')
            Bcd 'hypervisorlaunchtype' 'off'
            Bcd 'vsmlaunchtype' 'off'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard' 'EnableVirtualizationBasedSecurity' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Lsa' 'LsaCfgFlags' 'REG_DWORD' '0'
            # El inicio de sesion mejorado de Windows Hello deja VBS encendido aunque todo lo de arriba diga apagado.
            # Se anota que estaba activo para que Restaurar lo devuelva.
            if ((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\WindowsHello' -ErrorAction SilentlyContinue).Enabled -eq 1) {
                Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\WindowsHello' 'BrioEnabledAntes' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\WindowsHello' 'Enabled' 'REG_DWORD' '0'
            }
            [void](Act 'VBS_MARCA')
            Opt-Fin 'VBS desactivado (se aplica al reiniciar)'
            Vanguard-Check
        }
        R = {
            Opt-Ini 'VBS (restaurar)'
            Bcd-Del 'hypervisorlaunchtype'
            Bcd-Del 'vsmlaunchtype'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard' 'EnableVirtualizationBasedSecurity'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\Lsa' 'LsaCfgFlags'
            if ((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\WindowsHello' -ErrorAction SilentlyContinue).BrioEnabledAntes -eq 1) {
                Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\WindowsHello' 'Enabled' 'REG_DWORD' '1'
                Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\WindowsHello' 'BrioEnabledAntes'
            }
            [void](Act 'VBS_MARCA_OFF')
            Opt-Fin 'VBS restaurado. Hyper-V y WSL, si los usabas, hay que volver a activarlos a mano'
        }
    },
    @{
        Id = 'spc'; Seccion = 'SEGURIDAD (MAS RENDIMIENTO)'
        Q = '- Desea desactivar las protecciones contra Spectre y Meltdown? (Mas FPS en procesadores viejos; PC mucho menos segura; pide reiniciar)'
        Hace = 'apaga las protecciones de Windows contra Spectre (variante 2) y Meltdown, dos fallas de los procesadores, con el metodo oficial de Microsoft (FeatureSettingsOverride = 3 y FeatureSettingsOverrideMask = 3). Solo se puede si tu procesador tiene esas protecciones activas.'
        Favor = 'en procesadores viejos (Intel de 8va generacion o anteriores) puede dar unos FPS mas y menos tirones en juegos que usan mucho el procesador o el disco. En procesadores nuevos la diferencia suele ser casi nula.'
        Contra = 'tu PC queda expuesta: una pagina web o un programa malicioso podria leer datos de la memoria, como contrasenas. No lo uses en una PC con datos importantes o que comparten varias personas. Algunos antitrampas o programas de trabajo pueden quejarse.'
        Saltar = {
            # Solo se revisa si la marcaste. Si el procesador no tiene activas estas protecciones (no esta afectado), no hay nada que apagar.
            if ((Respuesta 'spc') -ne 'S') { return $false }
            $mm = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
            $sp = Spec-Activas
            if (($null -ne $sp) -and (-not $sp.Activas) -and (Reg-Dif $mm 'FeatureSettingsOverride' '3' 'REG_DWORD')) {
                Say ''
                Say '  Protecciones contra Spectre y Meltdown se omite: tu procesador no las tiene activas (no esta afectado), no hay nada que apagar.'
                Log 'SALTADO' 'Spectre y Meltdown: el procesador no tiene activas esas protecciones'
                return $true
            }
            return $false
        }
        S = {
            Opt-Ini 'Protecciones contra Spectre y Meltdown'
            $mm = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
            # Copia de lo que habia antes (vacio = no existia), para que R lo deje igual
            $dir = Join-Path $env:ProgramData 'Brio'
            $bak = Join-Path $dir 'spectre.txt'
            if (-not (Test-Path -LiteralPath $bak)) {
                if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null; Proteger-Carpeta $dir }
                $lin = foreach ($n in 'FeatureSettingsOverride', 'FeatureSettingsOverrideMask') { $l = Reg-Leer $mm $n; $n + '=' + $(if ($l) { $l.Valor } else { '' }) }
                Set-Content -LiteralPath $bak -Value @($lin)
                Log 'INFO' ('copia de tus valores anteriores guardada en ' + $bak + ': ' + (@($lin) -join ', '))
            } else { Log 'INFO' ('ya existia una copia de tus valores anteriores, se conserva: ' + $bak) }
            $sp = Spec-Activas
            if ($sp) { Log 'INFO' ('protecciones activas ahora: Meltdown (KVA shadow) = ' + $sp.Meltdown + ', Spectre variante 2 (BTI) = ' + $sp.Spectre) }
            Reg-Set $mm 'FeatureSettingsOverride' 'REG_DWORD' '3'
            Reg-Set $mm 'FeatureSettingsOverrideMask' 'REG_DWORD' '3'
            Opt-Fin 'Protecciones contra Spectre y Meltdown desactivadas (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Protecciones contra Spectre y Meltdown (restaurar)'
            $mm = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
            $bak = Join-Path (Join-Path $env:ProgramData 'Brio') 'spectre.txt'
            $orig = @{ FeatureSettingsOverride = ''; FeatureSettingsOverrideMask = '' }
            if (Test-Path -LiteralPath $bak) {
                foreach ($l in (Get-Content -LiteralPath $bak)) { if ($l -match '^(FeatureSettingsOverride(Mask)?)=(\d*)$') { $orig[$Matches[1]] = $Matches[3] } }
            } else { Log 'INFO' 'no hay copia de tus valores anteriores: se borran los dos valores (asi viene Windows)' }
            foreach ($n in 'FeatureSettingsOverride', 'FeatureSettingsOverrideMask') {
                if ($orig[$n]) { Reg-Set $mm $n 'REG_DWORD' $orig[$n] } else { Reg-Del $mm $n }
            }
            if (($script:OptF -eq 0) -and (Test-Path -LiteralPath $bak)) { Remove-Item -LiteralPath $bak -Force }
            Opt-Fin 'Protecciones contra Spectre y Meltdown restauradas (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'wsr'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea apagar el indice de busqueda (Windows Search)? (Windows deja de indexar tus archivos; buscar archivos se vuelve mas lento)'
        Hace = 'apaga el servicio Windows Search (WSearch), que lee tus archivos en segundo plano y arma un indice para encontrarlos al instante. No saca la busqueda: el cuadro del Inicio y el del Explorador siguen estando.'
        Favor = 'Windows deja de leer el disco y usar CPU para mantener el indice al dia (se nota despues de copiar o descargar muchos archivos) y se libera la RAM del servicio.'
        Contra = 'buscar archivos se vuelve mas lento: el Explorador recorre las carpetas una por una y el Inicio puede no mostrar archivos (las apps se siguen encontrando). Outlook clasico y otros programas que usan el indice tambien buscan mas lento.'
        S = {
            Opt-Ini 'Windows Search'
            Svc 'WSearch' 'disabled' '4'
            Svc-Parar 'WSearch'
            Opt-Fin 'Windows Search desactivado'
        }
        R = {
            Opt-Ini 'Windows Search (restaurar)'
            Svc 'WSearch' 'delayed-auto' '2'
            Svc-Arrancar 'WSearch'
            Opt-Fin 'Windows Search restaurado'
        }
    },
    @{
        Id = 'stg'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea apagar el Sensor de almacenamiento (Storage Sense)? (Windows deja de borrar archivos por su cuenta)'
        Hace = 'apaga el Sensor de almacenamiento: Windows deja de borrar por su cuenta los archivos temporales y lo viejo de la Papelera y de Descargas (segun como lo tuvieras configurado).'
        Favor = 'Windows no borra nada sin avisarte, por ejemplo algo que dejaste en la Papelera o en Descargas, ni limpia el disco en medio de una partida.'
        Contra = 'la limpieza la haces vos, por ejemplo con Limpiar cache de la app. El Sensor no se puede prender desde Configuracion hasta que restablezcas esta opcion.'
        S = {
            Opt-Ini 'Storage Sense'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense' 'AllowStorageSenseGlobal' 'REG_DWORD' '0'
            Opt-Fin 'Storage Sense desactivado'
        }
        R = {
            Opt-Ini 'Storage Sense (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense' 'AllowStorageSenseGlobal'
            Opt-Fin 'Storage Sense restaurado'
        }
    },
    @{
        # v1.0.17. No se borran las vistas guardadas de cada carpeta: solo cambia la de las que todavia no abriste
        Id = 'exl'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea que el Explorador de archivos abra mas rapido? (Abre en Este equipo, sin buscar en la nube ni mirar cada archivo)'
        Hace = 'el Explorador abre en Este equipo en vez de Inicio, no le pide a la nube tus archivos recientes y no revisa los archivos de cada carpeta para adivinar si es de fotos, musica o videos.'
        Favor = 'el Explorador abre antes y las carpetas con muchos archivos, como Descargas, dejan de quedarse cargando.'
        Contra = 'Inicio y los archivos recientes quedan a un clic, en el panel de la izquierda. Las carpetas de fotos que abras por primera vez salen en lista: la vista se cambia desde Ver.'
        S = {
            Opt-Ini 'Explorador mas rapido'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'LaunchTo' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableGraphRecentItems' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType' 'REG_SZ' 'NotSpecified'
            Refrescar-Explorer
            Opt-Fin 'Explorador mas rapido (se nota en las ventanas nuevas)'
        }
        R = {
            Opt-Ini 'Explorador mas rapido (restaurar)'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'LaunchTo'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableGraphRecentItems'
            Reg-Del 'HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType'
            Refrescar-Explorer
            Opt-Fin 'Explorador como viene en Windows'
        }
    },
    @{
        # v1.0.17. explorer.exe tambien dibuja la barra de tareas, el Inicio y el escritorio: no se puede cerrar, solo dejarlo con menos trabajo.
        # La directiva de la ventana cargada de antemano es la misma de Directivas que alivianan Windows ('exp'): si ya estaba, al restablecer se deja.
        Id = 'exf'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea que el Explorador de Windows gaste lo minimo? (Para los que usan otro explorador, como RustyFiles)'
        Hace = 'Windows no deja una ventana del Explorador cargada de antemano, y el Explorador no arma las listas de archivos recientes, de carpetas frecuentes ni de archivos de la nube. No lo apaga: sigue dibujando la barra de tareas, el Inicio y el escritorio.'
        Favor = 'menos RAM y menos trabajo de fondo de un programa que ya no abris.'
        Contra = 'si volves a usar el Explorador, la primera ventana tarda un poco mas y su pagina de Inicio sale casi vacia.'
        S = {
            Opt-Ini 'Explorador de Windows al minimo'
            $pol = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer'
            $exp = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer'
            if (Reg-Dif $pol 'DisableFileExplorerPrelaunch' '1' 'REG_DWORD') {
                $dir = Join-Path $env:ProgramData 'Brio'
                if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null; Proteger-Carpeta $dir }
                Set-Content -LiteralPath (Join-Path $dir 'explorador_minimo.txt') -Value 'DisableFileExplorerPrelaunch'
            }
            Reg-Set $pol 'DisableFileExplorerPrelaunch' 'REG_DWORD' '1'
            foreach ($n in 'ShowRecent', 'ShowFrequent', 'ShowCloudFilesInQuickAccess') { Reg-Set $exp $n 'REG_DWORD' '0' }
            Refrescar-Explorer
            Opt-Fin 'Explorador de Windows al minimo'
        }
        R = {
            Opt-Ini 'Explorador de Windows al minimo (restaurar)'
            $marca = Join-Path $env:ProgramData 'Brio\explorador_minimo.txt'
            if (Test-Path -LiteralPath $marca) {
                Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableFileExplorerPrelaunch'
                Remove-Item -LiteralPath $marca -Force -ErrorAction SilentlyContinue
            }
            foreach ($n in 'ShowRecent', 'ShowFrequent', 'ShowCloudFilesInQuickAccess') { Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer' $n }
            Refrescar-Explorer
            Opt-Fin 'Explorador de Windows como viene'
        }
    },
    @{
        # v1.0.13: mostrar los elementos ocultos paso a su propia opcion (hid)
        Id = 'ext'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea mostrar las extensiones de los archivos? (Ves .exe, .bat, .txt al final del nombre)'
        Hace = 'muestra el final del nombre de los archivos, como .exe o .txt.'
        Favor = 'ves que tipo de archivo es y detectas virus disfrazados (por ejemplo foto.jpg.exe).'
        Contra = 'al renombrar un archivo tenes que cuidar de no borrarle la extension.'
        S = {
            Opt-Ini 'Extensiones de archivos'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 'REG_DWORD' '0'
            Refrescar-Explorer
            Opt-Fin 'Extensiones de archivos visibles (si una ventana abierta no cambia, apreta F5)'
        }
        R = {
            Opt-Ini 'Extensiones de archivos (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 'REG_DWORD' '1'
            Refrescar-Explorer
            Opt-Fin 'Extensiones de archivos como las deja Windows'
        }
    },
    @{
        Id = 'hid'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea mostrar los archivos y carpetas ocultos? (Ves carpetas como AppData)'
        Hace = 'muestra en el Explorador los archivos y las carpetas ocultos.'
        Favor = 'encontras carpetas como AppData, donde los juegos guardan configs y partidas.'
        Contra = 'ves archivos de sistema ocultos: no los borres si no sabes que son.'
        S = {
            Opt-Ini 'Elementos ocultos'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden' 'REG_DWORD' '1'
            Refrescar-Explorer
            Opt-Fin 'Elementos ocultos visibles (si una ventana abierta no cambia, apreta F5)'
        }
        R = {
            Opt-Ini 'Elementos ocultos (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden' 'REG_DWORD' '2'
            Refrescar-Explorer
            Opt-Fin 'Elementos ocultos como los deja Windows'
        }
    },
    @{
        # v1.0.17
        Id = 'lng'; Seccion = 'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR'
        Q = '- Desea permitir rutas de archivo largas? (Mods y proyectos con muchas carpetas dejan de dar error)'
        Hace = 'saca el limite de 260 letras que tiene Windows para la ruta de un archivo (la carpeta mas el nombre).'
        Favor = 'los mods, los proyectos y los archivos comprimidos con muchas carpetas adentro dejan de fallar al copiarse o descomprimirse.'
        Contra = 'solo anda en los programas preparados para eso. El Explorador de archivos sigue con su limite.'
        S = {
            Opt-Ini 'Rutas de archivo largas'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled' 'REG_DWORD' '1'
            Opt-Fin 'Rutas largas permitidas (en los programas que abras desde ahora)'
        }
        R = {
            Opt-Ini 'Rutas de archivo largas (restaurar)'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled' 'REG_DWORD' '0'
            Opt-Fin 'Rutas de archivo como las deja Windows'
        }
    },
    @{
        Id = 'vpf'; Seccion = 'MOUSE'
        Q = '- Desea fijar la velocidad del puntero de Windows segun la resolucion? (Elegis la velocidad base de 1 a 20; al bajar la resolucion se ajusta sola para que se sienta igual)'
        Hace = 'BrioFondo, el unico programa de Brio en segundo plano, ajusta la velocidad del puntero de Windows cada vez que cambias de resolucion, para que el mouse se mueva lo mismo que en la resolucion nativa de tu monitor. Elegis la velocidad base de 1 a 20 (10 es la de Windows) y apaga la aceleracion del mouse. Solo afecta al puntero de Windows: los juegos con entrada directa (raw input) no se tocan.'
        Favor = 'los juegos viejos, launchers y emuladores que usan el puntero de Windows se sienten parecidos a la resolucion nativa.'
        Contra = 'la velocidad cambia sola al cambiar de resolucion, tambien en el escritorio; no se usa junto con Mouse competitivo.'
        S = {
            Opt-Ini 'Velocidad del puntero fija'
            Resps (Act 'PTR_ON' ([string]$env:PTRBASE))
            Opt-Fin 'Velocidad del puntero fija activa (arranca al iniciar sesion)'
        }
        R = {
            Opt-Ini 'Velocidad del puntero fija (restaurar)'
            Resps (Act 'PTR_OFF')
            Opt-Fin 'Velocidad del puntero como la tenias antes'
        }
    },
    @{
        # "Escala segun la resolucion" (v1.0.13 a v1.0.14) ya no existe: sin tarjeta, solo restaurar.
        # La app la ofrece en Herramientas (arriba, resaltada) solo si quedo el programa BrioEscala de una version anterior.
        Id = 'esc'; Seccion = 'MOUSE'
        Q = '- Escala segun la resolucion: quitar el programa de una version anterior'
        Hace = 'quita el programa BrioEscala y devuelve la escala y el cursor que tenias.'
        Saltar = { (Respuesta 'esc') -ne 'R' }
        R = {
            Opt-Ini 'Escala segun la resolucion (quitar)'
            Resps (Act 'ESC_OFF')
            Opt-Fin 'Escala y cursor como los tenias antes'
        }
    },
    @{
        Id = 'dtk'; Seccion = 'TECLADO'
        Q = '- Desea que el teclado se destrabe solo? (Un programa chico suelta Alt, Ctrl, Shift y Windows si quedan apretados; atajo Ctrl + Alt + K)'
        Hace = 'BrioFondo, el unico programa de Brio en segundo plano, suelta Alt, Ctrl, Shift y Windows cuando quedan apretados sin que toques nada, y deja el atajo Ctrl + Alt + K para soltarlos y reiniciar la entrada de texto (ctfmon) cuando quieras.'
        Favor = 'si el teclado se traba en plena partida (salen atajos al escribir, el mouse selecciona de mas), se arregla solo o con el atajo, sin salir del juego.'
        Contra = 'una tecla apretada mas de 30 segundos sin tocar nada mas se suelta sola.'
        S = {
            Opt-Ini 'Destrabar el teclado'
            Resps (Act 'KBD_ON')
            Opt-Fin 'Destrabador de teclado activo (arranca al iniciar sesion)'
        }
        R = {
            Opt-Ini 'Destrabar el teclado (restaurar)'
            Resps (Act 'KBD_OFF')
            Opt-Fin 'Destrabador de teclado desactivado'
        }
    },
    @{
        Id = 'foc'; Seccion = 'TECLADO'
        Q = '- Desea activar el Modo foco? (Mientras jugas se bloquea la tecla Windows y todos sus atajos, menos Win + Tab, Win + D, Win + Shift + S y Win + Shift + Izquierda/Derecha; Ctrl + Alt + F lo bloquea siempre)'
        Hace = 'BrioFondo, el unico programa de Brio en segundo plano, ignora la tecla Windows sola y TODOS sus atajos mientras hay un juego en pantalla completa. Si armas tu lista con "Editar juegos del Modo foco", actua solo mientras estas en uno de esos juegos, a pantalla completa o en ventana. Solo siguen andando estos atajos: Win + Tab (vista de tareas), Win + D (muestra el escritorio, minimiza todo), Win + Shift + S (captura de pantalla), Win + Shift + Esc (para programas de captura como Flameshot) y Win + Shift + Izquierda o Derecha (pasa la ventana al otro monitor). Con Ctrl + Alt + F lo hace siempre, hasta que repitas el atajo (suena un pitido).'
        Favor = 'un toque sin querer a la tecla Windows ya no te saca de la partida ni abre el menu Inicio. Fuera de los juegos la tecla anda normal.'
        Contra = 'mientras actua no andan los otros atajos con Windows (Win + E, Win + R, Win + G...). Es un programa que mira el teclado: si un juego te da problemas, restablecelo.'
        S = {
            Opt-Ini 'Modo foco'
            # Si una version anterior habia apagado las teclas desde el registro, se devuelven: ahora solo se bloquean en juegos
            Resps (Act 'FSM_OFF')
            Resps (Act 'FOCO_ON')
            Resps (Juegos-Auto-Tarea $true)
            Opt-Fin 'Modo foco activo: bloquea la tecla Windows solo mientras jugas'
        }
        R = {
            Opt-Ini 'Modo foco (restaurar)'
            Resps (Act 'FOCO_OFF')
            Resps (Act 'FSM_OFF')
            Resps (Juegos-Auto-Tarea $false)
            Opt-Fin 'Modo foco desactivado: la tecla Windows vuelve a andar siempre (si habia quedado apagada del todo, vuelve al reiniciar)'
        }
    },
    @{
        # Version anterior que apagaba las teclas desde el registro. Sin tarjeta; solo restaurar.
        Id = 'fsm'; Seccion = 'TECLADO'
        Q = '- Modo foco: teclas apagadas desde el registro'
        Hace = 'devuelve las teclas Windows apagadas desde el registro.'
        Saltar = { (Respuesta 'fsm') -ne 'R' }
        R = {
            Opt-Ini 'Modo foco (devolver teclas)'
            Resps (Act 'FSM_OFF')
            Opt-Fin 'Teclas Windows devueltas (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'md'; Seccion = 'AJUSTES EXTRA'
        Q = '- Desea quitar el retraso de los submenus? (Se abren al instante al pasar el mouse, sin esperar 400 ms)'
        Hace = 'baja de 400 a 0 ms lo que Windows espera antes de abrir un submenu al pasar el mouse (por ejemplo, Enviar a o Abrir con del clic derecho).'
        Favor = 'los submenus se abren al instante y Windows se siente mas rapido.'
        Contra = 'si pasas el mouse rapido por un menu, puede abrirse un submenu que no querias.'
        S = {
            Opt-Ini 'Retraso de menus'
            Reg-Set 'HKCU\Control Panel\Desktop' 'MenuShowDelay' 'REG_SZ' '0'
            Opt-Fin 'Retraso de menus quitado (se aplica al volver a iniciar sesion)'
        }
        R = {
            Opt-Ini 'Retraso de menus (restaurar)'
            Reg-Set 'HKCU\Control Panel\Desktop' 'MenuShowDelay' 'REG_SZ' '400'
            Opt-Fin 'Retraso de menus restaurado'
        }
    }
)

# Lo que llama la app (en otro hilo, con Comun.ps1 cargado). $salida = archivo donde la app lee el progreso.
function Correr-Gaming([string]$salida, [string]$carpeta) {
    Correr-Opciones -Nombre 'gaming' -Titulo 'OPTIMIZACION PARA GAMING' -Lista $ListaOpciones -Rein $ReinGaming -Salida $salida -Carpeta $carpeta
}

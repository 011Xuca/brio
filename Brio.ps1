# ============================================================
#  ACTUALIZACIONES DESDE GITHUB
#  La version se controla con el archivo version.txt del repo.
#  Si el version.txt de GitHub es distinto al de tu PC (al lado de este archivo),
#  al abrir la app sale el cartel celeste de actualizacion.
# ============================================================
$BrioRepo = '011Xuca/brio'
$BrioRama = 'main'
# Nombre visible de la app. La i con tilde se arma con [char] para que el archivo siga en ASCII.
$NombreApp = 'Br' + [string][char]0xED + 'o'
# Cuanto tarda en abrir (queda en ProgramData\Brio\tiempos_inicio.txt)
$TiempoInicio = [Diagnostics.Stopwatch]::StartNew()
$TiemposInicio = New-Object System.Collections.Generic.List[string]
function Marca-Inicio([string]$n) { $TiemposInicio.Add(('{0,7} ms  {1}' -f $TiempoInicio.ElapsedMilliseconds, $n)) }

$ErrorActionPreference = 'Stop'

# Solo Windows 10 y 11: en uno mas viejo avisa y se cierra antes de pedir administrador. La build sale del registro
# (como en el resto de la app); si no se puede leer, sigue de largo para no frenar nunca un Windows 10 u 11.
$bInicio = 0; try { $bInicio = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).CurrentBuildNumber } catch { }
if (($bInicio -gt 0) -and ($bInicio -lt 10240)) {
    try { Add-Type -AssemblyName System.Windows.Forms; [void][Windows.Forms.MessageBox]::Show(($NombreApp + ' necesita Windows 10 u 11.'), $NombreApp, 'OK', 'Error') } catch { Write-Host ($NombreApp + ' necesita Windows 10 u 11.') }
    exit
}

# --- Permisos de administrador ---
$yo = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $yo.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    # Si en el cartel de Windows tocas "No", se cierra sin mostrar un error
    try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $PSCommandPath + '"') } catch { }
    exit
}
# Politica solo para este proceso (no toca la PC): la heredan los powershell.exe que abre la app (reabrirse, herramientas),
# asi no hace falta pasarles -ExecutionPolicy Bypass. Si una directiva de grupo la fija, manda la directiva (igual que con el parametro).
try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction Stop } catch { }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# Grilla de tarjetas: hasta Columns columnas (menos si la ventana es angosta: cada una mide AnchoMin o mas) y cada fila tan alta
# como su tarjeta mas alta (la UniformGrid de WPF hace todas las filas iguales a la mas alta de todas). Es una UniformGrid,
# asi la busqueda y lo demas que pregunta "-is [UniformGrid]" la sigue tratando igual.
if (-not ('XucaWin.Grilla' -as [type])) {
    try {
        Add-Type -ReferencedAssemblies PresentationFramework, PresentationCore, WindowsBase, System.Xaml -TypeDefinition @'
using System; using System.Collections.Generic; using System.Windows; using System.Windows.Controls.Primitives;
namespace XucaWin {
    public class Grilla : UniformGrid {
        public double AnchoMin = 340;
        int Cols(double w) {
            int max = Math.Max(1, Columns);
            if (double.IsInfinity(w) || double.IsNaN(w) || w <= 0) return max;
            return Math.Max(1, Math.Min(max, (int)Math.Floor(w / AnchoMin)));
        }
        List<UIElement> Visibles() {
            var l = new List<UIElement>();
            foreach (UIElement h in InternalChildren) if (h != null && h.Visibility != Visibility.Collapsed) l.Add(h);
            return l;
        }
        protected override Size MeasureOverride(Size disp) {
            int c = Cols(disp.Width);
            double cw = double.IsInfinity(disp.Width) ? double.PositiveInfinity : disp.Width / c;
            var v = Visibles(); double alto = 0, ancho = 0;
            foreach (UIElement h in InternalChildren) if (h != null && h.Visibility == Visibility.Collapsed) h.Measure(new Size(0, 0));
            for (int i = 0; i < v.Count; i += c) {
                double fila = 0;
                for (int j = i; j < Math.Min(i + c, v.Count); j++) { v[j].Measure(new Size(cw, double.PositiveInfinity)); fila = Math.Max(fila, v[j].DesiredSize.Height); ancho = Math.Max(ancho, v[j].DesiredSize.Width); }
                alto += fila;
            }
            return new Size(double.IsInfinity(disp.Width) ? ancho * Math.Min(c, Math.Max(1, v.Count)) : disp.Width, alto);
        }
        protected override Size ArrangeOverride(Size fin) {
            int c = Cols(fin.Width); double cw = fin.Width / c;
            var v = Visibles(); double y = 0;
            foreach (UIElement h in InternalChildren) if (h != null && h.Visibility == Visibility.Collapsed) h.Arrange(new Rect(0, 0, 0, 0));
            for (int i = 0; i < v.Count; i += c) {
                double fila = 0;
                for (int j = i; j < Math.Min(i + c, v.Count); j++) fila = Math.Max(fila, v[j].DesiredSize.Height);
                for (int j = i; j < Math.Min(i + c, v.Count); j++) v[j].Arrange(new Rect((j - i) * cw, y, cw, fila));
                y += fila;
            }
            return fin;
        }
    }
}
'@
    } catch { }
}
# Si por algo no compila, se usa la UniformGrid de siempre
function Nueva-Grilla([int]$cols, [double]$anchoMin = 340) {
    if ('XucaWin.Grilla' -as [type]) { $g = New-Object XucaWin.Grilla; $g.AnchoMin = $anchoMin } else { $g = New-Object Windows.Controls.Primitives.UniformGrid; if ($cols -gt 2) { $cols = 2 } }
    $g.Columns = $cols
    return $g
}

# Si a la PC le falta System32 en el PATH, icacls, reg, sc y los demas no se encontrarian
$s32 = Join-Path $env:SystemRoot 'System32'
if ((';' + $env:Path + ';') -notlike ('*;' + $s32 + ';*')) { $env:Path = $s32 + ';' + $env:Path }

function Mostrar-Error($msg) {
    [Windows.MessageBox]::Show($msg, $NombreApp, 'OK', 'Error') | Out-Null
}

# La app corre como administrador: las paginas y los archivos se abren con explorer.exe para que el navegador
# o el visor arranquen como usuario normal (abrirlos como admin les da permisos que no necesitan).
function Abrir-Normal([string]$que) {
    if (-not $que) { return }
    try { Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"' + ($que -replace '"', '%22') + '"') -ErrorAction Stop }
    catch { try { Start-Process $que } catch { } }
}

try {

$AppPath = $PSCommandPath
$Root = Split-Path -Parent $AppPath
$Redes = 'https://xuca.app/links/'
$Scripts = Join-Path $Root 'scripts'
$Rutas = [ordered]@{
    Debloat  = Join-Path $Scripts 'Debloat.ps1'
    Gaming   = Join-Path $Scripts 'Gaming.ps1'
    Limpieza = Join-Path $Scripts 'Limpieza.ps1'
    # Lo que comparten las partes que ya estan en PowerShell (registro, servicios, logs, Vanguard...)
    Comun    = Join-Path $Scripts 'Comun.ps1'
}
# Archivos que se bajan al actualizar (Remoto = donde esta cada uno dentro del repo). El version.txt se baja ultimo.
# Si agregas un archivo nuevo al repo que la app necesita, sumalo a esta lista para que les llegue a todos.
# Brio.bat abre la app con "start" y termina enseguida: cuando se reemplaza, cmd ya no lo esta leyendo.
$VersionLocal = Join-Path $Root 'version.txt'
$ArchivosUpd = @(
    [pscustomobject]@{ Nombre = 'Brio.ps1'; Local = $AppPath; Remoto = 'Brio.ps1' },
    [pscustomobject]@{ Nombre = 'Brio.bat'; Local = (Join-Path $Root 'Brio.bat'); Remoto = 'Brio.bat' },
    [pscustomobject]@{ Nombre = 'Brio.ico'; Local = (Join-Path $Root 'Brio.ico'); Remoto = 'Brio.ico'; Opc = $true },
    [pscustomobject]@{ Nombre = 'CHANGELOG.md'; Local = (Join-Path $Root 'CHANGELOG.md'); Remoto = 'CHANGELOG.md'; Opc = $true },
    [pscustomobject]@{ Nombre = 'LEEME.txt'; Local = (Join-Path $Root 'LEEME.txt'); Remoto = 'LEEME.txt'; Opc = $true },
    [pscustomobject]@{ Nombre = 'Debloat.ps1'; Local = $Rutas.Debloat; Remoto = 'scripts/Debloat.ps1' },
    [pscustomobject]@{ Nombre = 'Edge.txt'; Local = (Join-Path $Scripts 'Edge.txt'); Remoto = 'scripts/Edge.txt' },
    [pscustomobject]@{ Nombre = 'Gaming.ps1'; Local = $Rutas.Gaming; Remoto = 'scripts/Gaming.ps1' },
    [pscustomobject]@{ Nombre = 'Comun.ps1'; Local = $Rutas.Comun; Remoto = 'scripts/Comun.ps1' },
    [pscustomobject]@{ Nombre = 'Limpieza.ps1'; Local = $Rutas.Limpieza; Remoto = 'scripts/Limpieza.ps1' },
    [pscustomobject]@{ Nombre = 'lang/en-en/textos.txt'; Local = (Join-Path $Root 'lang\en-en\textos.txt'); Remoto = 'lang/en-en/textos.txt'; Opc = $true },
    [pscustomobject]@{ Nombre = 'lang/en-en/CHANGELOG.md'; Local = (Join-Path $Root 'lang\en-en\CHANGELOG.md'); Remoto = 'lang/en-en/CHANGELOG.md'; Opc = $true },
    [pscustomobject]@{ Nombre = 'lang/en-en/opciones.txt'; Local = (Join-Path $Root 'lang\en-en\opciones.txt'); Remoto = 'lang/en-en/opciones.txt'; Opc = $true },
    [pscustomobject]@{ Nombre = 'lang/es-mx/textos.txt'; Local = (Join-Path $Root 'lang\es-mx\textos.txt'); Remoto = 'lang/es-mx/textos.txt'; Opc = $true }
)

# ------------------------------------------------------------
# Preferencias de la app (idioma y mensaje de Ko-fi). Se guardan en ProgramData\Brio\app_config.txt
# ------------------------------------------------------------
$ConfigArchivo = Join-Path (Join-Path $env:ProgramData 'Brio') 'app_config.txt'
# En esa carpeta quedan programas que Windows corre como SYSTEM: solo admins y SYSTEM pueden escribir ahi.
# Si un usuario comun la habia creado antes (y era el duenio), se le saca ese control.
try {
    $dXuca = Join-Path $env:ProgramData 'Brio'
    if (-not (Test-Path -LiteralPath $dXuca)) { New-Item -ItemType Directory -Path $dXuca -Force | Out-Null }
    $aclX = Get-Acl -LiteralPath $dXuca
    $malX = (@('S-1-5-32-544', 'S-1-5-18') -notcontains $aclX.GetOwner([Security.Principal.SecurityIdentifier]).Value) -or (-not $aclX.AreAccessRulesProtected)
    if ($malX) {
        & icacls.exe $dXuca /setowner '*S-1-5-32-544' /T /C /Q 2>&1 | Out-Null
        & icacls.exe $dXuca /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /C /Q 2>&1 | Out-Null
        if (@(Get-ChildItem -LiteralPath $dXuca -Force -ErrorAction SilentlyContinue).Count -gt 0) { & icacls.exe (Join-Path $dXuca '*') /reset /T /C /Q 2>&1 | Out-Null }
    }
} catch { }
function Leer-Config {
    $c = @{}
    try {
        if (Test-Path -LiteralPath $ConfigArchivo) {
            foreach ($l in @(Get-Content -LiteralPath $ConfigArchivo -ErrorAction Stop)) { $i = $l.IndexOf('='); if ($i -gt 0) { $c[$l.Substring(0, $i).Trim()] = $l.Substring($i + 1).Trim() } }
        }
    } catch { }
    return $c
}
function Guardar-Config([string]$clave, [string]$valor) {
    try {
        $c = Leer-Config
        $c[$clave] = $valor
        $d = Split-Path -Parent $ConfigArchivo
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
        Set-Content -LiteralPath $ConfigArchivo -Value @($c.Keys | Sort-Object | ForEach-Object { $_ + '=' + $c[$_] }) -Encoding ASCII
    } catch { }
}

# ------------------------------------------------------------
# Tema (Sistema, Claro u Oscuro). La app esta hecha en oscuro: en claro solo cambian el fondo, sus tonos y las letras;
# los colores de acento (botones, bordes, iconos) quedan iguales. Se guarda en app_config.txt como tema=...
# ------------------------------------------------------------
$script:TemaCfg = [string](Leer-Config)['tema']
if ($script:TemaCfg -notin 'sistema', 'claro', 'oscuro') { $script:TemaCfg = 'sistema' }
function Windows-EnClaro {
    try { return ([int](Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme -eq 1) } catch { return $false }
}
$script:Claro = ($script:TemaCfg -eq 'claro') -or (($script:TemaCfg -eq 'sistema') -and (Windows-EnClaro))
# Fondos y sus tonos (oscuro -> claro)
$MapaClaro = @{
    '#14161B' = '#F2F4F7'; '#111318' = '#FFFFFF'; '#2B2B31' = '#FFFFFF'; '#181B21' = '#F6F7F9'; '#303037' = '#E3E6EC'
    '#35353C' = '#E8EAEE'; '#3B3B43' = '#D5D9E0'; '#46464F' = '#C2C8D1'
    '#3A4052' = '#C2C8D1'; '#1E2129' = '#E1E4EA'; '#26262C' = '#F6F7F9'; '#223454' = '#DBEAFE'; '#18243A' = '#EFF6FF'
    '#0F2119' = '#E3F7EF'; '#163A2B' = '#C9EFDD'
    '#1E3A2C' = '#DDF3E6'; '#1E3A2B' = '#DDF3E6'; '#3A1E1E' = '#FBE3E3'; '#3A1F1F' = '#FBE3E3'
    '#16291F' = '#E5F6EC'; '#2F5A40' = '#A9DCBC'; '#2A1F17' = '#FFF4EA'
    '#14FFFFFF' = '#0F000000'; '#0AFFFFFF' = '#08000000'; '#30FFFFFF' = '#22000000'
    # El celeste #60A5FA de fondos/bordes queda igual en claro; '#60A5FB' (casi igual) es solo el celeste de las LETRAS de los XAML (el "OP")
    '#60A5FB' = '#1D4ED8'
    # Letras
    '#FFFFFF' = '#15181E'; '#C3C8D0' = '#3E4451'; '#C9CDD4' = '#374151'; '#9AA0A6' = '#5F6672'; '#7D8590' = '#6B7280'
    '#5C6370' = '#8A919C'; '#A9B0BD' = '#4B5260'; '#9AA6C4' = '#5A6684'; '#E6E8EB' = '#1F2937'
    '#9AC7A8' = '#3F7A52'; '#E8C4C0' = '#8A2A1E'
}
# Letras de color: en claro se oscurecen un poco para que se lean sobre el fondo blanco (solo en textos)
$MapaLetraClara = @{
    '#60A5FA' = '#1D4ED8'; '#81C995' = '#1E7F45'; '#F28B82' = '#C5352A'; '#E5B567' = '#A86A12'
}
function Tema-Hex([string]$hex) {
    if ((-not $script:Claro) -or (-not $hex) -or (-not $hex.StartsWith('#'))) { return $hex }
    $v = $MapaClaro[$hex]
    if ($v) { return $v }
    return $hex
}
function Tema-Letra([string]$hex) {
    if ($script:Claro -and $hex) { $v = $MapaLetraClara[$hex]; if ($v) { return $v } }
    return (Tema-Hex $hex)
}
function Color-Tema([string]$hex) { return [Windows.Media.ColorConverter]::ConvertFromString((Tema-Hex $hex)) }
# Para los XAML: cambia cada color por el del tema
function Tema-Texto([string]$x) {
    if (-not $script:Claro) { return $x }
    return [regex]::Replace($x, '#[0-9A-Fa-f]{6,8}\b', [Text.RegularExpressions.MatchEvaluator] { param($m) Tema-Hex $m.Value })
}

# ------------------------------------------------------------
# Idioma (por defecto ingles). Cada idioma tiene su carpeta en lang\<idioma>:
#   opciones.txt: las opciones de Debloat, Gaming y Limpieza por su Id (bloques "[Gaming ms]" con Titulo/Hace/Favor/Contra).
#                 Si cambias el texto en espanol de una opcion, la traduccion sigue andando.
#   textos.txt:   el resto de los textos de la app, en pares "es: texto en espanol tal cual esta en la app" / "en: texto a mostrar".
# El espanol viene adentro de la app: lang\es-mx\textos.txt sirve para corregir textos sin tocar el codigo.
# Si falta el archivo de ingles, la app se muestra en espanol.
# ------------------------------------------------------------
$LangDir = Join-Path $Root 'lang'
$script:Idioma = [string](Leer-Config)['idioma']
if ($script:Idioma -notmatch '^[a-z]{2}-[a-z]{2}$') { $script:Idioma = 'en-en' }
$script:Trad = $null
$script:TradRx = $null
$script:TradCache = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
$script:TradOpc = @{}       # 'Gaming|ms' -> @{ Titulo; Hace; Favor; Contra } (de opciones.txt)
$script:TradPorTexto = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)   # texto en espanol de una opcion -> su traduccion
function Cargar-Idioma([string]$id) {
    $script:Trad = $null; $script:TradRx = $null; $script:TradCache.Clear(); $script:TradOpc = @{}; $script:TradPorTexto.Clear()
    $fo = Join-Path (Join-Path $LangDir $id) 'opciones.txt'
    if (Test-Path -LiteralPath $fo) {
        $cur = $null
        foreach ($l in [IO.File]::ReadAllLines($fo, [Text.Encoding]::UTF8)) {
            if ((-not $l.Trim()) -or $l.StartsWith('#')) { continue }
            if ($l -match '^\[(\w+)\s+(\w+)\]\s*$') { $cur = @{}; $script:TradOpc[$Matches[1] + '|' + $Matches[2]] = $cur }
            elseif ($cur -and ($l -match '^(Titulo|Hace|Favor|Contra):\s*(.*?)\s*$')) { $cur[$Matches[1]] = $Matches[2] }
        }
    }
    $f = Join-Path (Join-Path $LangDir $id) 'textos.txt'
    if (-not (Test-Path -LiteralPath $f)) { return ($id -eq 'es-mx') }
    $d = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
    # Pares "es: texto" / "en: traduccion" (entre comillas si empieza o termina con espacios)
    $es = $null
    foreach ($l in [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8)) {
        if ((-not $l) -or $l.StartsWith('#')) { continue }
        if ($l -match '^(es|en):\s?(.*)$') {
            $v = $Matches[2].TrimEnd()
            if (($v.Length -ge 2) -and $v.StartsWith('"') -and $v.EndsWith('"')) { $v = $v.Substring(1, $v.Length - 2) }
            if ($Matches[1] -eq 'es') { $es = $v }
            elseif ($es) { $d[$es] = $v; $es = $null }
            continue
        }
        # Formato viejo: espanol TAB traduccion
        $i = $l.IndexOf([char]9)
        if ($i -gt 0) { $d[$l.Substring(0, $i)] = $l.Substring($i + 1) }
    }
    if ($d.Count -eq 0) { return ($id -eq 'es-mx') }
    $script:Trad = $d
    # Para textos armados con partes (por ejemplo "Tenes " + version), se traducen los pedazos que esten en el archivo
    $pats = foreach ($k in @($d.Keys | Where-Object { $_.Length -ge 5 } | Sort-Object Length -Descending)) {
        $p = [regex]::Escape($k)
        if ($k -match '^\w') { $p = '(?<!\w)' + $p }
        if ($k -match '\w$') { $p = $p + '(?!\w)' }
        $p
    }
    if ($pats) { $script:TradRx = New-Object Text.RegularExpressions.Regex (($pats -join '|')) }
    return $true
}
function Traducir([string]$t) {
    if ((-not $t) -or (-not $script:Trad)) { return $t }
    $v = $null
    if ($script:TradPorTexto.TryGetValue($t, [ref]$v)) { return $v }
    if ($script:Trad.TryGetValue($t, [ref]$v)) { return $v }
    if ($script:TradCache.TryGetValue($t, [ref]$v)) { return $v }
    $r = $t
    if ($script:TradRx) { $r = $script:TradRx.Replace($t, [Text.RegularExpressions.MatchEvaluator] { param($m) $script:Trad[$m.Value] }) }
    $script:TradCache[$t] = $r
    return $r
}
if (-not (Cargar-Idioma $script:Idioma)) { $script:Idioma = 'es-mx'; Cargar-Idioma 'es-mx' | Out-Null }
# Una opcion ($it con Id, Titulo, Hace, Favor y Contra en espanol) toma su traduccion de opciones.txt por el Id
function Traducir-Opcion([string]$pag, $it) {
    $o = $script:TradOpc[$pag + '|' + $it.Id]
    if (-not $o) { return }
    foreach ($c in 'Titulo', 'Hace', 'Favor', 'Contra') { if ($o[$c] -and $it.$c) { $script:TradPorTexto[[string]$it.$c] = $o[$c]; if ($script:EnieCache) { [void]$script:EnieCache.Remove([string]$it.$c) } } }
}

# Los .bat y este archivo van sin acentos (para que cmd y PowerShell no los rompan segun la PC);
# al mostrar el texto en la app se ponen las palabras con enie. La enie se arma con [char] para que el archivo siga en ASCII.
$Enie = [string][char]0xF1
$ConEnie = @(
    @('\bcontrasenas\b', ('contrase' + $Enie + 'as')),
    @('\bcontrasena\b', ('contrase' + $Enie + 'a')),
    @('\bContrasena\b', ('Contrase' + $Enie + 'a')),
    @('\bpestana\b', ('pesta' + $Enie + 'a')),
    @('\bpestanas\b', ('pesta' + $Enie + 'as')),
    @('\banos\b', ('a' + $Enie + 'os')),
    @('\btamano\b', ('tama' + $Enie + 'o')),
    @('\bBrio\b', ('Br' + [string][char]0xED + 'o'))
)
# Para buscar sin mayusculas ni acentos: "optimizacion" encuentra "Optimizacion"
function Sin-Acentos([string]$t) {
    if (-not $t) { return '' }
    return ([regex]::Replace($t.Normalize([Text.NormalizationForm]::FormD), '\p{Mn}', '')).ToLowerInvariant()
}

# ------------------------------------------------------------
# Motor de la barra de busqueda: cada tarjeta recibe un puntaje segun cuanto se parece a lo escrito.
# Pesa mas una coincidencia en el titulo que en la categoria o la descripcion, y mas la palabra entera que el comienzo
# o un pedazo. Si una palabra no aparece en ningun lado, se buscan las que se le parecen (errores de tipeo).
# ------------------------------------------------------------
$BuscaVacias = @('a', 'al', 'con', 'de', 'del', 'el', 'en', 'la', 'las', 'lo', 'los', 'mi', 'o', 'para', 'por', 'que', 'un', 'una', 'y', 'an', 'and', 'for', 'in', 'my', 'of', 'the', 'to')
# Palabras que quieren decir lo mismo (sin acentos ni enie): escribir una tambien encuentra las otras de su renglon,
# un poco mas abajo que la palabra escrita. Van las de los dos idiomas juntas.
$BuscaSinonimos = @(
    'mouse raton', 'teclado keyboard', 'audio sonido sound', 'pantalla monitor screen display',
    'gpu grafica graficos graphics', 'cpu procesador processor', 'ram memoria memory', 'disco ssd hdd disk',
    'internet red network conexion connection', 'wifi inalambrico inalambrica wireless',
    'borrar eliminar quitar sacar desinstalar delete remove uninstall', 'apagar desactivar deshabilitar disable',
    'activar prender encender habilitar enable', 'actualizar actualizacion actualizaciones update',
    'antivirus defender', 'telemetria rastreo espionaje seguimiento telemetry tracking', 'privacidad privacy',
    'juego juegos game gaming', 'lag latencia retraso demora lento lenta latency delay slow', 'fps rendimiento performance',
    'bateria energia battery power', 'notificacion notificaciones aviso avisos notification', 'navegador browser',
    'ia ai copilot', 'basura temporales cache junk', 'anuncio anuncios publicidad propaganda ads',
    'impresora imprimir printer', 'grabar grabacion record recording', 'arranque arrancar boot startup'
)
$script:SinonimosDe = $null
# Los sinonimos de una palabra escrita (tambien si va en plural), cada uno con sus plurales
function Sinonimos-De([string]$q) {
    if ($null -eq $script:SinonimosDe) {
        $script:SinonimosDe = @{}
        foreach ($renglon in $BuscaSinonimos) {
            $g = $renglon -split ' '
            foreach ($w in $g) { $script:SinonimosDe[$w] = @(@($script:SinonimosDe[$w]) + @($g | Where-Object { $_ -ne $w }) | Where-Object { $_ }) }
        }
    }
    $formas = @($q)
    if (($q.Length -ge 4) -and $q.EndsWith('s')) { $formas += $q.Substring(0, $q.Length - 1); if ($q.EndsWith('es')) { $formas += $q.Substring(0, $q.Length - 2) } }
    foreach ($f in $formas) { if ($script:SinonimosDe.ContainsKey($f)) { foreach ($s in $script:SinonimosDe[$f]) { $s; $s + 's'; $s + 'es' } } }
}
# Lo que se guarda en cada tarjeta ($titulo, $seccion y $cuerpo ya traducidos); las palabras se separan en la primera busqueda
function Datos-Busqueda([string]$titulo, [string]$seccion, [string]$cuerpo) {
    return @{ T = (Sin-Acentos $titulo); S = (Sin-Acentos $seccion); C = (Sin-Acentos $cuerpo); PT = $null; PS = $null; PC = $null }
}
# Palabras sueltas de un texto; las que van con guion tambien juntas ("wi-fi" se encuentra como "wifi")
function Palabras-De([string]$t) {
    $h = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($w in [regex]::Split($t, '[^a-z0-9]+')) { if ($w) { [void]$h.Add($w) } }
    foreach ($m in [regex]::Matches($t, '[a-z0-9]+(?:-[a-z0-9]+)+')) { [void]$h.Add($m.Value.Replace('-', '')) }
    return , ([string[]]@($h))
}
# Coincidencia directa de lo escrito ($q) con una palabra: de 0 (nada) a 1 (la misma palabra)
function Calidad-Directa([string]$q, [string]$w) {
    if ($w -eq $q) { return 1.0 }
    if (($q.Length -ge 4) -and $q.EndsWith('s') -and (($w -eq $q.Substring(0, $q.Length - 1)) -or ($q.EndsWith('es') -and ($w -eq $q.Substring(0, $q.Length - 2))))) { return 0.9 }
    if ($w.StartsWith($q, [StringComparison]::Ordinal)) { return (0.75 + 0.15 * $q.Length / $w.Length) }
    # En el medio de otra palabra solo desde 4 letras ("ram" no tiene que encontrar "programa")
    if (($q.Length -ge 4) -and $w.Contains($q)) { return (0.4 + 0.15 * $q.Length / $w.Length) }
    return 0.0
}
# Parecido por letras: cuantas hay que cambiar, agregar, sacar o dar vuelta para llegar de $q a la palabra (o a su comienzo)
function Calidad-Parecida([string]$q, [string]$w) {
    $n = $q.Length
    if (($n -lt 4) -or ($q -match '\d')) { return 0.0 }
    $max = $(if ($n -le 6) { 1 } elseif ($n -le 10) { 2 } else { 3 })
    if ($w.Length -lt ($n - $max)) { return 0.0 }
    # Filtro rapido: sin la primera letra igual ni dos letras seguidas en comun no vale la pena comparar
    if ($q[0] -ne $w[0]) {
        $comun = $false
        for ($i = 0; $i -lt ($n - 1); $i++) { if ($w.Contains($q.Substring($i, 2))) { $comun = $true; break } }
        if (-not $comun) { return 0.0 }
    }
    $m = [math]::Min($w.Length, $n + $max)
    $ant2 = $null
    $ant = New-Object int[] ($m + 1)
    for ($j = 0; $j -le $m; $j++) { $ant[$j] = $j }
    for ($i = 1; $i -le $n; $i++) {
        $act = New-Object int[] ($m + 1)
        $act[0] = $i; $menor = $i
        for ($j = 1; $j -le $m; $j++) {
            $c = $(if ($q[$i - 1] -eq $w[$j - 1]) { 0 } else { 1 })
            $v = $ant[$j - 1] + $c
            if (($ant[$j] + 1) -lt $v) { $v = $ant[$j] + 1 }
            if (($act[$j - 1] + 1) -lt $v) { $v = $act[$j - 1] + 1 }
            if (($i -gt 1) -and ($j -gt 1) -and ($q[$i - 1] -eq $w[$j - 2]) -and ($q[$i - 2] -eq $w[$j - 1]) -and (($ant2[$j - 2] + 1) -lt $v)) { $v = $ant2[$j - 2] + 1 }
            $act[$j] = $v
            if ($v -lt $menor) { $menor = $v }
        }
        if ($menor -gt $max) { return 0.0 }
        $ant2 = $ant; $ant = $act
    }
    if (($m -eq $w.Length) -and ($ant[$m] -le $max)) { return (0.6 * (1 - $ant[$m] / $n)) }
    # Todavia escribiendo (con error): se parece al comienzo de una palabra mas larga
    if ($n -ge 5) {
        $pre = $n
        for ($j = 1; $j -le $m; $j++) { if ($ant[$j] -lt $pre) { $pre = $ant[$j] } }
        if ($pre -le $max) { return (0.45 * (1 - $pre / $n)) }
    }
    return 0.0
}
# Puntua cada elemento de $datos (los de Datos-Busqueda) contra la consulta. Puntos[i] = 0 es que no se muestra.
# Aproximada: hubo que corregir alguna palabra, o ninguna tarjeta tiene todas (ahi quedan las que mas tienen).
function Puntuar-Busqueda($datos, [string]$consulta) {
    $datos = @($datos)
    $puntos = New-Object double[] $datos.Count
    $frase = ((Sin-Acentos $consulta).Trim() -replace '(?<=[a-z0-9])-(?=[a-z0-9])', '') -replace '\s+', ' '
    $pal = @([regex]::Split($frase, '[^a-z0-9]+') | Where-Object { $_ } | Select-Object -Unique)
    $utiles = @($pal | Where-Object { $BuscaVacias -notcontains $_ })
    if ($utiles.Count -gt 0) { $pal = $utiles }
    if (($pal.Count -eq 0) -or ($datos.Count -eq 0)) { return @{ Puntos = $puntos; Aproximada = $false } }
    $vocab = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($d in $datos) {
        if ($null -eq $d.PT) { $d.PT = Palabras-De $d.T; $d.PS = Palabras-De $d.S; $d.PC = Palabras-De $d.C }
        $vocab.UnionWith([string[]]$d.PT); $vocab.UnionWith([string[]]$d.PS); $vocab.UnionWith([string[]]$d.PC)
    }
    # Para cada palabra escrita, que palabras del texto le corresponden y cuanto
    $aprox = $false
    $mapas = @(foreach ($q in $pal) {
        $mapa = New-Object 'System.Collections.Generic.Dictionary[string,double]' ([StringComparer]::Ordinal)
        foreach ($w in $vocab) { if ($w.Contains($q) -or ($q.Length -ge 4)) { $c = Calidad-Directa $q $w; if ($c -gt 0) { $mapa[$w] = $c } } }
        # Sinonimos: valen un poco menos que lo que se escribio
        foreach ($w in @(Sinonimos-De $q)) { if ($vocab.Contains($w) -and ((-not $mapa.ContainsKey($w)) -or ($mapa[$w] -lt 0.8))) { $mapa[$w] = 0.8 } }
        # Dos palabras escritas juntas ("gamebar" por "game bar")
        $junta = $null; $hayJunta = $false
        if ($q.Length -ge 6) {
            $junta = New-Object regex ('\b(?:' + (@(for ($k = 2; $k -le ($q.Length - 2); $k++) { $q.Substring(0, $k) + ' ' + $q.Substring($k) }) -join '|') + ')')
            foreach ($d in $datos) { if ($junta.IsMatch($d.T) -or $junta.IsMatch($d.C)) { $hayJunta = $true; break } }
        }
        if (($mapa.Count -eq 0) -and (-not $hayJunta)) {
            foreach ($w in $vocab) { $c = Calidad-Parecida $q $w; if ($c -gt 0) { $mapa[$w] = $c; $aprox = $true } }
            # Un sinonimo mal escrito ("ratn") tambien vale, aunque esa palabra no este en ningun texto
            Sinonimos-De $q | Out-Null
            foreach ($k in @($script:SinonimosDe.Keys)) {
                $c = Calidad-Parecida $q $k
                if ($c -le 0) { continue }
                foreach ($w in @(Sinonimos-De $k)) { if ($vocab.Contains($w) -and ((-not $mapa.ContainsKey($w)) -or ($mapa[$w] -lt ($c * 0.8)))) { $mapa[$w] = $c * 0.8; $aprox = $true } }
            }
        }
        @{ Mapa = $mapa; Junta = $(if ($hayJunta) { $junta } else { $null }) }
    })
    # La frase tal cual en un titulo, desde el comienzo de una palabra (si es muy corta, entera: "red" no es "reducir")
    $fraseRx = New-Object regex ('\b' + [regex]::Escape($frase) + $(if ($frase.Length -le 3) { '\b' } else { '' }))
    $tiene = New-Object int[] $datos.Count
    $mejor = 0
    for ($i = 0; $i -lt $datos.Count; $i++) {
        $d = $datos[$i]; $total = 0.0
        foreach ($m in $mapas) {
            $p = 0.0; $c = 0.0
            if ($m.Junta) { if ($m.Junta.IsMatch($d.T)) { $p = 7.0 } elseif ($m.Junta.IsMatch($d.C)) { $p = 1.4 } }
            if ($m.Mapa.Count -gt 0) {
                foreach ($w in $d.PT) { if ($m.Mapa.TryGetValue($w, [ref]$c) -and (($c * 10) -gt $p)) { $p = $c * 10 } }
                foreach ($w in $d.PS) { if ($m.Mapa.TryGetValue($w, [ref]$c) -and (($c * 4) -gt $p)) { $p = $c * 4 } }
                foreach ($w in $d.PC) { if ($m.Mapa.TryGetValue($w, [ref]$c) -and (($c * 2) -gt $p)) { $p = $c * 2 } }
            }
            if ($p -gt 0) { $total += $p; $tiene[$i]++ }
        }
        if ($total -gt 0) {
            # La frase tal cual en el titulo (y mas si empieza asi) va primero
            $en = $fraseRx.Match($d.T)
            if ($en.Success) { $total += 8; if ($en.Index -eq 0) { $total += 4 } }
            elseif ($d.C.Contains($frase) -and ($pal.Count -gt 1)) { $total += 2 }
        }
        $puntos[$i] = $total
        if ($tiene[$i] -gt $mejor) { $mejor = $tiene[$i] }
    }
    # Se muestran las que tienen todas las palabras; si ninguna las tiene, las que mas tienen (al menos la mitad)
    $minimo = [math]::Max($mejor, [int][math]::Ceiling($pal.Count / 2.0))
    for ($i = 0; $i -lt $datos.Count; $i++) { if ($tiene[$i] -lt $minimo) { $puntos[$i] = 0 } }
    if (($mejor -gt 0) -and ($mejor -lt $pal.Count)) { $aprox = $true }
    return @{ Puntos = $puntos; Aproximada = $aprox }
}

$script:EnieCache = New-Object 'System.Collections.Generic.Dictionary[string,string]'
function Con-Enie([string]$t) {
    if (-not $t) { return $t }
    $v = $null
    if ($script:EnieCache.TryGetValue($t, [ref]$v)) { return $v }
    $o = $t
    if ($script:Trad) { $t = Traducir $t }
    if ($script:Idioma -eq 'es-mx') { foreach ($par in $ConEnie) { $t = [regex]::Replace($t, $par[0], $par[1]) } }
    # Solo textos cortos o medianos: los armados con numeros que cambian (contadores) no llenan la memoria
    if (($o.Length -le 600) -and ($script:EnieCache.Count -lt 6000)) { $script:EnieCache[$o] = $t }
    return $t
}

# Si falta algun archivo de la lista (por ejemplo, venis de una version que todavia usaba los .bat), se baja ahora de GitHub.
# Los .ps1 se revisan antes de guardarlos.
function Bajar-Faltantes {
    $falta = @($ArchivosUpd | Where-Object { (-not $_.Opc) -and (-not (Test-Path -LiteralPath $_.Local)) })
    if ($falta.Count -eq 0) { return }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    $latinB = [Text.Encoding]::GetEncoding(28591)
    foreach ($a in $falta) {
        try {
            $rq = [Net.HttpWebRequest]::Create('https://raw.githubusercontent.com/' + $BrioRepo + '/' + $BrioRama + '/' + $a.Remoto + '?nc=' + [DateTime]::UtcNow.Ticks)
            $rq.Timeout = 15000; $rq.ReadWriteTimeout = 15000; $rq.UserAgent = 'Brio'
            $rs = $rq.GetResponse()
            try {
                $ms = New-Object IO.MemoryStream
                $rs.GetResponseStream().CopyTo($ms)
                if (($rs.ContentLength -gt 0) -and ($ms.Length -ne $rs.ContentLength)) { continue }
                $txt = $latinB.GetString($ms.ToArray())
            } finally { $rs.Close() }
            if ($txt.Length -lt 100) { continue }
            if ($a.Remoto -match '(?i)\.ps1$') {
                $errPs = $null
                [void][Management.Automation.Language.Parser]::ParseInput($txt, [ref]$null, [ref]$errPs)
                if (@($errPs).Count -gt 0) { continue }
            }
            $dd = Split-Path -Parent $a.Local
            if (-not (Test-Path -LiteralPath $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
            [IO.File]::WriteAllText($a.Local, ($txt -replace '\r?\n', "`r`n"), $latinB)
        } catch { }
    }
}
Bajar-Faltantes
Marca-Inicio 'archivos revisados'

$faltan = @($Rutas.Values | Where-Object { -not (Test-Path -LiteralPath $_) })
if ($faltan.Count -gt 0) {
    Mostrar-Error ("Faltan estos archivos:`n`n" + ($faltan -join "`n") + "`n`nVan en la carpeta 'scripts', al lado de Brio.ps1. Si no tenes internet, bajalos de GitHub o reinstala la app.")
    exit
}
# Los .bat viejos ya no se usan (ahora son Gaming.ps1, Debloat.ps1 y Limpieza.ps1): si quedaron de una version anterior, se borran.
foreach ($viejo in 'optimizacion_gaming.bat', 'windows_debloat.bat', 'limpiar_cache.bat') { Remove-Item -LiteralPath (Join-Path $Scripts $viejo) -Force -ErrorAction SilentlyContinue }

# Los .bat necesitan saltos de linea de Windows (CRLF). Si vienen con los de Linux (LF),
# cmd salta a etiquetas equivocadas: preguntas repetidas, "Fin" varias veces y PowerShell sin datos.
$latin = [Text.Encoding]::GetEncoding(28591)
foreach ($r in $Rutas.Values) {
    try {
        $txt = $latin.GetString([IO.File]::ReadAllBytes($r))
        if ($txt -match '(^|[^\r])\n') { [IO.File]::WriteAllText($r, ($txt -replace '\r?\n', "`r`n"), $latin) }
    } catch { }
}

# Opciones que te piden datos en la consola: van en la pagina Herramientas, no como casillas.
# 'av' y 'avl' solo restauran el antivirus y el limite de CPU de sus analisis que cambiaban las versiones viejas (boton en Herramientas).
# 'hst' solo quita del archivo hosts las lineas que agregaban las versiones viejas (boton en Herramientas y Actualizar Windows).
# 'fsm' solo devuelve las teclas Windows que una version anterior apagaba desde el registro (sin tarjeta; lo hace tambien Modo foco).
$SoloScript = @('ver', 'rep', 'ms_acc', 'al', 'cta', 'drv', 'rp', 'av', 'hst', 'esc', 'fsm', 'edge')

# "- Desea mouse competitivo? (Sin aceleracion...)" -> "Mouse competitivo"
function Titulo-Corto([string]$q) {
    $t = (($q -replace '^\s*-\s*Desea\s+', '' -replace '\s*\(.*$', '') -replace '\?\s*$', '').Trim()
    if ($t.Length -gt 0) { $t = $t.Substring(0, 1).ToUpper() + $t.Substring(1) }
    return $t
}

# Nombres cortos y claros en la app (la pregunta larga de los scripts se sigue usando en la consola y en los logs).
# El ingles de cada uno esta en lang\en-en\opciones.txt (Titulo), por el Id.
$TitulosCortos = @{
    'Debloat|ini' = 'Limpiar arranque'; 'Debloat|db' = 'Apps del Sistema'; 'Debloat|eb' = 'Reducir bloat del navegador'; 'Debloat|rsv' = 'Servicios del Sistema'
    'Debloat|sv' = 'Apagar servicios poco usados'; 'Debloat|apps' = 'Bloquear apps en segundo plano'
    'Debloat|tel' = 'Reducir la telemetria'
    'Debloat|ofb' = 'Apagar la precarga de Office'; 'Debloat|do' = 'No compartir actualizaciones'; 'Debloat|wud' = 'Sin drivers por Windows Update'
    'Debloat|wup' = 'Pausar actualizaciones por mas tiempo'; 'Debloat|wus' = 'Apagar Windows Update'; 'Debloat|str' = 'Apagar instalaciones de la Store'
    'Debloat|nvx' = 'Apagar extras y telemetria de NVIDIA'; 'Debloat|nvt' = 'Quitar el icono de NVIDIA'; 'Debloat|upd' = 'Actualizadores de navegadores en manual'
    'Debloat|tsk' = 'Apagar tareas de diagnostico'; 'Debloat|fsb' = 'Menos escrituras en disco'; 'Debloat|resv' = 'Apagar el almacenamiento reservado'; 'Debloat|sud' = 'Programas de inicio sin espera'
    'Debloat|thm' = 'Iconos en vez de miniaturas'; 'Debloat|old' = 'Quitar componentes viejos'; 'Debloat|usv' = 'Apagar servicios de usuario'
    'Debloat|tkb' = 'Apagar cuentas web'; 'Debloat|cdps' = 'Apagar Dispositivos conectados'
    'Debloat|dold' = 'Borrar apps antiguas'; 'Debloat|dball' = 'Borrar apps modernas'; 'Debloat|rbs' = 'Borrar respaldos de actualizaciones'
    'Debloat|drs' = 'Borrar drivers viejos'; 'Debloat|wre' = 'Borrar el entorno de recuperacion'; 'Debloat|lang' = 'Borrar idiomas sin usar'
    'Debloat|acc' = 'Borrar accesibilidad y voz'; 'Debloat|svh' = 'Juntar procesos de servicios'
    'Debloat|su' = 'Frenar actualizaciones de la Store'; 'Debloat|cam' = 'Camara compartida'
    'Debloat|et' = 'Finalizar tarea en la barra'; 'Debloat|cmc' = 'Clic derecho clasico'
    'Gaming|pe' = 'Apagar suspension selectiva (USB, PCIe y discos)'; 'Gaming|avl' = 'Antivirus con menos CPU'; 'Gaming|cpu' = 'Modo Nitro'; 'Gaming|tr' = 'Resolucion del temporizador'; 'Gaming|mi' = 'Desactivar integridad de memoria'
    'Gaming|pj' = 'Prioridad para juegos (efecto chico)'; 'Gaming|afi' = 'Afinidad de CPU'
    'Gaming|idle' = 'Nucleos siempre despiertos (Disable Idle)'; 'Gaming|fso' = 'Juegos en pantalla completa y en ventana'; 'Gaming|msi' = 'Modo MSI'
    'Gaming|pca' = 'Apagar el Asistente de compatibilidad'; 'Gaming|ram' = 'Limpieza automatica de RAM (Standby List)'; 'Gaming|dsk' = 'Discos siempre encendidos'
    'Gaming|nag' = 'Desactivar el algoritmo de Nagle'; 'Gaming|dns' = 'DNS mas rapido'
    'Gaming|spc' = 'Desactivar Spectre y Meltdown'; 'Gaming|wsr' = 'Apagar el indice de busqueda (Windows Search)'; 'Gaming|sm' = 'Apagar la precarga de programas (SysMain)'; 'Gaming|stg' = 'Apagar el Sensor de almacenamiento'; 'Gaming|du' = 'Volumen fijo en llamadas'; 'Gaming|mae' = 'Mejoras de audio del microfono'; 'Gaming|tk' = 'Sin atajos de accesibilidad'
    'Gaming|md' = 'Submenus sin retraso'; 'Gaming|dtk' = 'Destrabar teclado'; 'Gaming|foc' = 'Modo foco'; 'Gaming|vpf' = 'Velocidad del puntero fija'
    'Gaming|kbr' = 'Teclas que se repiten sin demora'; 'Gaming|bcd' = 'Quitar HPET y relojes forzados (BCD)'
    'Gaming|usb' = 'Apagar el ahorro de energia de cada USB'; 'Gaming|nim' = 'Desactivar moderacion de interrupciones (red)'
    'Debloat|llm' = 'Apagar LLMNR y NetBIOS'
    'Gaming|ms' = 'Mouse competitivo (sin aceleracion)'; 'Gaming|nic' = 'Desactivar ahorro de energia de la red (EEE)'
    'Gaming|qos' = 'Prioridad de red para tus juegos (QoS)'; 'Gaming|wub' = 'Tope a las descargas de fondo de Windows Update'; 'Gaming|w5g' = 'WiFi en 5 GHz'; 'Gaming|wro' = 'WiFi sin saltos de antena (roaming)'
    'Gaming|wps' = 'WiFi sin ahorro de energia'; 'Gaming|fst' = 'Apagar el Inicio rapido (Fast Startup)'; 'Gaming|lid' = 'Tapa cerrada sin suspender'
    'Gaming|abr' = 'Apagar el brillo adaptable'; 'Gaming|slp' = 'PC sin suspenderse sola'
    'Debloat|dfe' = 'Borrar caracteristicas apagadas'; 'Debloat|dvm' = 'Borrar maquinas virtuales'
}
# Favoritas de la comunidad: llevan una estrella y el nombre con el que se las conoce
$Favoritas = @{
    'Gaming|cpu' = 'aka QuickCPU'; 'Gaming|tr' = 'aka TimerResolution'
    'Gaming|mi' = 'aka Core Isolation / HVCI'; 'Gaming|vbs' = 'aka Virtualization-Based Security'
}
$Estrella = [string][char]0x2B50

# En la consola se restablece con la letra R; en la app eso no existe (esta el boton Restablecer)
function Sin-R([string]$t) {
    $t = $t -replace ',? y R lo vuelve atras', '' -replace ';\s*R lo vuelve atras', '' -replace '^no tiene R:', 'no se puede restablecer:'
    return $t
}

# ------------------------------------------------------------
# Leer las opciones de Debloat.ps1 y Gaming.ps1 (vienen en $ListaOpciones). El archivo se carga en un bloque aparte
# (sus funciones no quedan en la app) y solo define cosas: no cambia nada en la PC.
# ------------------------------------------------------------
function Leer-Opciones([string]$ruta, [string]$pag) {
    $items = New-Object System.Collections.Generic.List[object]
    $txt = [IO.File]::ReadAllText($ruta)
    $errPs = $null
    [void][Management.Automation.Language.Parser]::ParseInput($txt, [ref]$null, [ref]$errPs)
    if (@($errPs).Count -gt 0) { throw ((Split-Path -Leaf $ruta) + ' tiene un error en la linea ' + $errPs[0].Extent.StartLineNumber + ': ' + $errPs[0].Message) }
    $def = & { . ([scriptblock]::Create($args[0])); @{ Lista = $ListaOpciones; Elegibles = $Elegibles; Keep = $KeepModernas } } $txt
    if ($def.Elegibles) { $script:Elegibles = $def.Elegibles; $script:KeepModernas = $def.Keep }
    foreach ($o in @($def.Lista)) {
        if ((-not $o) -or ($SoloScript -contains $o.Id)) { continue }
        $qc = Titulo-Corto $o.Q
        $tc = $TitulosCortos[$pag + '|' + $o.Id]
        $it = [pscustomobject]@{ Id = $o.Id; Titulo = $(if ($tc) { $tc } else { $qc }); Hace = (Sin-R $o.Hace); Favor = (Sin-R $o.Favor); Contra = (Sin-R $o.Contra); ConR = [bool]$o.R; Seccion = $o.Seccion }
        $fav = $Favoritas[$pag + '|' + $o.Id]
        if ($fav) { $it.Hace = $it.Hace.TrimEnd('.') + ' (' + $fav + ').' }
        Traducir-Opcion $pag $it
        # El progreso de la carga lee la pregunta del script: asi muestra el nombre corto
        $script:TituloPorQ[$qc] = $it.Titulo
        $items.Add($it)
    }
    return , $items
}
$script:TituloPorQ = @{}
$script:Elegibles = $null

$Opciones = @{
    Debloat = Leer-Opciones $Rutas.Debloat 'Debloat'
    Gaming  = Leer-Opciones $Rutas.Gaming 'Gaming'
}

# ------------------------------------------------------------
# Funciones para leer Windows. Se usan aca y en la lectura de fondo (otro hilo),
# por eso van como texto: el hilo de fondo las vuelve a crear.
# ------------------------------------------------------------
$FuncLectura = @'
function Leer-Reg([string]$path, [string]$name) {
    try { return (Get-ItemProperty -LiteralPath $path -Name $name -ErrorAction Stop).$name } catch { return $null }
}
function Leer-Svc([string]$svc) { return (Leer-Reg ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $svc) 'Start') }
# Lo que Windows tiene corriendo AHORA (el registro solo dice lo que se pidio para el proximo arranque).
# Devuelve $null si no se puede leer, y en ese caso se confia en el registro.
function Dg-Vivo {
    try { return (Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop | Select-Object -First 1) } catch { return $null }
}
# $true si el ajuste se pidio, Windows lo sigue teniendo corriendo y NO esta pendiente de un reinicio
# (Brio lo apago despues del ultimo arranque: entonces solo falta reiniciar)
function Dg-Reencendido([bool]$esVbs) {
    $dg = Dg-Vivo
    if ($null -eq $dg) { return $false }
    if ($esVbs) { $corre = ($dg.VirtualizationBasedSecurityStatus -eq 2) } else { $corre = (@($dg.SecurityServicesRunning) -contains 2) }
    if (-not $corre) { return $false }
    $marca = Join-Path (Join-Path $env:ProgramData 'Brio') 'vbs_apagado.txt'
    if (Test-Path -LiteralPath $marca) {
        $arranque = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).LastBootUpTime
        if ($arranque -and ((Get-Item -LiteralPath $marca).LastWriteTime -gt $arranque)) { return $false }
    }
    return $true
}
function HasAppx([string]$n) { return ($global:XAppx -contains $n) }
function Prio-Actuales {
    $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    return @(Get-ChildItem -LiteralPath $ifeo -ErrorAction SilentlyContinue |
        Where-Object { (Leer-Reg ($_.PSPath + '\PerfOptions') 'BrioPrioridad') -eq 1 } |
        ForEach-Object { $_.PSChildName -replace '(?i)\.exe$', '' })
}
# Opciones de red que sigue la tarea BrioRed (para las conexiones que aparecen despues de aplicar). $true si esa opcion esta en la
# lista, la tarea existe y su script es el de esta version. Si la aplico una version anterior (sin la tarea), la opcion sale "Desactualizada".
function Red-Auto-Ok([string]$pieza) {
    if ($null -eq $global:XRedAuto) {
        $d = Join-Path $env:ProgramData 'Brio'
        $l = @(Get-Content -LiteralPath (Join-Path $d 'red_auto.txt') -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
        $v = ([string](Get-Content -LiteralPath (Join-Path $d 'autored.ps1') -TotalCount 1 -ErrorAction SilentlyContinue)) -like '# BrioRed v1*'
        $t = Hay-Tarea 'BrioRed'
        $global:XRedAuto = @{ Lista = $l; Ok = ($v -and $t) }
    }
    return ($global:XRedAuto.Ok -and ($global:XRedAuto.Lista -contains $pieza))
}
# Opciones con lista de juegos (prioridad alta, afinidad, prioridad de red, pantalla completa y Modo foco con lista): aplicadas sin la
# tarea BrioJuegos, o con un script anterior, salen "Desactualizada" (las puso una version que no sumaba sola los juegos nuevos).
function Con-JuegosAuto($est) {
    if ($est -ne $true) { return $est }
    if ($null -eq $global:XJuegosAuto) {
        $l = [string](Get-Content -LiteralPath (Join-Path $env:ProgramData 'Brio\juegos\autojuegos.ps1') -TotalCount 1 -ErrorAction SilentlyContinue)
        $global:XJuegosAuto = ((Hay-Tarea 'BrioJuegos') -and ($l -like '# BrioJuegos v1*'))
    }
    if ($global:XJuegosAuto) { return $true }
    return 'vieja'
}
# Aparatos USB y placas de red que elegiste no tocar ("Elegir dispositivos"; igual que en Gaming.ps1)
function Excluidos([string]$que) {
    $f = Join-Path $env:ProgramData ('Brio\' + $que + '_excluir.txt')
    if (-not (Test-Path -LiteralPath $f)) { return @() }
    return @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
}
# Ahorro de energia de la placa de red. Se busca cada opcion por nombre exacto: con -RegistryKeyword '*EEE'
# Windows toma el * como comodin, junta varias opciones y la comparacion nunca daba "Ya aplicado".
function Leer-Nic {
    if ($global:XNicLeido) { return $global:XNic }
    $claves = '*EEE', 'EEE', 'AdvancedEEE', 'GreenEthernet', 'EnableGreenEthernet', 'PowerSavingMode'
    # Mod = la moderacion de interrupciones de cada placa (opcion nim), leida en la misma pasada
    $r = @{ Placas = 0; Vals = @(); Mod = @() }
    $excl = @(Excluidos 'red')
    foreach ($ad in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { ($_.Status -eq 'Up') -and ($excl -notcontains [string]$_.InterfaceGuid) })) {
        $r.Placas++
        foreach ($p in @($ad | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue)) {
            if ($claves -contains ([string]$p.RegistryKeyword)) { $r.Vals += [string](@($p.RegistryValue)[0]) }
            elseif (([string]$p.RegistryKeyword) -eq '*InterruptModeration') { $r.Mod += [string](@($p.RegistryValue)[0]) }
        }
    }
    $global:XNic = $r; $global:XNicLeido = $true
    return $r
}

# Placas WiFi (opciones w5g, wro y wps; igual que en Gaming.ps1): cada marca llama distinto a sus opciones, se buscan por nombre.
# Por cada opcion: Hay = placas que la tienen con un valor que sirve, Ok = las que ya estan en ese valor
$WifiOpc = @{
    b5 = '(?i)preferred band|band preference|banda preferida|preferencia de banda'
    ro = '(?i)roaming aggressiveness|roaming sensitivity|agresividad de (la )?itinerancia|sensibilidad de (la )?itinerancia'
    mi = '(?i)mimo power save|smps'
}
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
function Leer-Wifi {
    if ($global:XWifiLeido) { return $global:XWifi }
    $r = @{ b5 = @{ Hay = 0; Ok = 0 }; ro = @{ Hay = 0; Ok = 0 }; mi = @{ Hay = 0; Ok = 0 } }
    foreach ($ad in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { ($_.NdisPhysicalMedium -eq 9) -and ([string]$_.Status -ne 'Disabled') })) {
        $props = @($ad | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue)
        foreach ($q in 'b5', 'ro', 'mi') {
            $pr = @($props | Where-Object { ([string]$_.DisplayName) -match $WifiOpc[$q] }) | Select-Object -First 1
            if (-not $pr) { continue }
            $obj = Wifi-Objetivo $q $pr
            if ($null -eq $obj) { continue }
            $r[$q].Hay++
            if ([string](@($pr.RegistryValue)[0]) -eq $obj) { $r[$q].Ok++ }
        }
    }
    $global:XWifi = $r; $global:XWifiLeido = $true
    return $r
}
# Un valor del plan de energia activo. Primero lo que guarda el registro (rapido); si el plan nunca se cambio no hay nada
# guardado y usa el valor de fabrica (por ejemplo, Alto rendimiento ya viene sin suspenderse): ese se le pregunta a powercfg.
# Antes quedaba $null y la tarjeta decia "Sin aplicar" aunque el plan ya estuviera como pide la opcion.
function Plan-Valor([string]$sub, [string]$set, [string]$cual) {
    if (-not $global:XPlan) { return $null }
    $v = Leer-Reg ('HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $global:XPlan + '\' + $sub + '\' + $set) $cual
    if ($null -ne $v) { return $v }
    $o = (& powercfg.exe /q $global:XPlan $sub $set 2>$null | Out-String)
    $m = @([regex]::Matches($o, ':\s*0x([0-9a-fA-F]{8})\s*$', 'Multiline'))
    if ($m.Count -lt 2) { return $null }
    return [Convert]::ToInt64($m[$(if ($cual -eq 'DCSettingIndex') { $m.Count - 1 } else { $m.Count - 2 })].Groups[1].Value, 16)
}

# Concentradores y aparatos USB que Windows puede apagar para ahorrar energia (opcion usb; igual que en Gaming.ps1)
function Usb-Energia {
    return @(Get-CimInstance -Namespace 'root\wmi' -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object { ([string]$_.InstanceName) -match '^(USB\\|HID\\VID_)' })
}

# Placas de cable de 2.5 Gbps o mas: su "Speed & Duplex" y cual de sus valores es 1 Gbps Full Duplex
function Leer-Dup {
    if ($global:XDupLeido) { return $global:XDup }
    $r = @()
    foreach ($ad in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { ($_.NdisPhysicalMedium -eq 14) -and ([string]$_.Status -ne 'Disabled') })) {
        $p = @($ad | Get-NetAdapterAdvancedProperty -AllProperties -ErrorAction SilentlyContinue | Where-Object { ([string]$_.RegistryKeyword) -eq '*SpeedDuplex' }) | Select-Object -First 1
        if (-not $p) { continue }
        $nom = @($p.ValidDisplayValues); $val = @($p.ValidRegistryValues)
        $mas = $false; $uno = $null
        for ($k = 0; $k -lt [math]::Min($nom.Count, $val.Count); $k++) {
            $t = [string]$nom[$k]
            if ($t -match '(?<![\d.])(2\.5|5|10)\s*Gbps') { $mas = $true }
            if (($t -match '(?<![\d.])(1(\.0)?\s*Gbps|1000\s*Mbps)') -and ($t -match '(?i)full|complet')) { $uno = [string]$val[$k] }
        }
        if ($mas -and $uno) { $r += @{ Actual = [string](@($p.RegistryValue)[0]); Uno = $uno } }
    }
    $global:XDup = $r; $global:XDupLeido = $true
    return $r
}

# Contadores para las opciones que borran o apagan varias cosas: "50/62 borradas" en vez de "Ya aplicado".
# Total = todo lo que la opcion borra o apaga; Hechas = lo que ya no esta (o esta apagado), sea por el script o porque nunca vino.
# Paquete que Windows ya marco para quitar (para el sistema figura "pending removal"; al usuario le llega al reiniciar)
function Appx-PendienteQuitar($p) {
    foreach ($u in @($p.PackageUserInformation)) { if (([string]$u.InstallState -match 'Pending|Staged') -or ([string]$u -match 'pending removal')) { return $true } }
    return $false
}
# Restos de OneDrive cuando el programa ya no esta (solo lectura): paquete OneDriveSync, carpetas tecnicas y accesos del menu Inicio
function Od-Restos($inst) {
    $r = @()
    if (@($inst) -contains 'Microsoft.OneDriveSync') { $r += 'paquete' }
    foreach ($p in @((Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive'), (Join-Path $env:ProgramData 'Microsoft OneDrive'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\OneDrive.lnk'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\OneDrive.lnk'))) { if (Test-Path -LiteralPath $p) { $r += $p } }
    return $r
}
function Apps-Estado($basura, $inst, $fijas, $extras, $protOk, $pend) {
    # UNA sola fuente para la lista de "Apps del Sistema" y para su contador. La verdad es lo instalado (Get-AppxPackage):
    # 'pendiente' = sigue instalada y se puede quitar; 'borrada' = ya no esta y la app anoto que la borro (apps_borradas.txt);
    # 'reinicio' = Windows ya la marco para quitar y termina al reiniciar (cuenta como borrada, no se ofrece de nuevo).
    # Lo protegido solo cuenta si esta en la lista blanca ($protOk); lo que nunca vino, es parte fija de Windows o se borro por otro medio sin quedar anotado, no se cuenta ni se muestra.
    $reg = @(); $arch = Join-Path $env:ProgramData 'Brio\apps_borradas.txt'
    if (Test-Path -LiteralPath $arch) { $reg = @(Get-Content -LiteralPath $arch -ErrorAction SilentlyContinue | Where-Object { $_ }) }
    $r = @()
    $pats = @($basura) + @($extras | Where-Object { (@('OneDrive', 'EDGE', 'WEBVIEW2') -notcontains $_) -and ($basura -notcontains $_) })
    foreach ($n in $pats) {
        $esta = @($inst | Where-Object { ($_ -like $n) -and (($fijas -notcontains $_) -or ($protOk -contains $n)) }).Count -gt 0
        if ($esta -and (@($inst | Where-Object { ($_ -like $n) -and ($pend -contains $_) }).Count -gt 0)) { $r += @{ Id = $n; Estado = 'reinicio' } }
        elseif ($esta) { $r += @{ Id = $n; Estado = 'pendiente' } }
        elseif (@($reg | Where-Object { ($_ -like $n) -and ($inst -notcontains $_) }).Count -gt 0) { $r += @{ Id = $n; Estado = 'borrada' } }
        elseif (@($inst | Where-Object { $_ -like $n }).Count -gt 0) { }   # esta instalada pero es parte fija de Windows: ni se ofrece ni se cuenta
        else { $r += @{ Id = $n; Estado = 'noinst' } }   # ya no esta en la PC (la quito Brio sin anotarlo, otra version o vos): cuenta como fuera de tu PC
    }
    # El programa es OneDrive.exe: si solo quedo OneDrive.App.exe, es un resto (Od-Restos ve su carpeta)
    $od = @((Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive\OneDrive.exe'), ($env:ProgramFiles + '\Microsoft OneDrive\OneDrive.exe'), (${env:ProgramFiles(x86)} + '\Microsoft OneDrive\OneDrive.exe'))
    if (@($od | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0) { $r += @{ Id = 'OneDrive'; Estado = 'pendiente' } }
    elseif (@(Od-Restos $inst).Count -gt 0) { $r += @{ Id = 'OneDrive'; Estado = 'pendiente' } }   # el programa ya no esta pero quedan restos: se puede marcar para limpiarlos
    elseif ($reg -contains 'OneDrive') { $r += @{ Id = 'OneDrive'; Estado = 'borrada' } }
    else { $r += @{ Id = 'OneDrive'; Estado = 'noinst' } }
    if ($extras -contains 'EDGE') {
        if (Test-Path -LiteralPath (${env:ProgramFiles(x86)} + '\Microsoft\Edge\Application\msedge.exe')) { $r += @{ Id = 'EDGE'; Estado = 'pendiente' } }
        elseif ($reg -contains 'EDGE') { $r += @{ Id = 'EDGE'; Estado = 'borrada' } }
        else { $r += @{ Id = 'EDGE'; Estado = 'noinst' } }
    }
    # WebView2 Runtime no es Appx: esta si existe su programa (instalacion del sistema)
    if ($extras -contains 'WEBVIEW2') {
        if (Test-Path -Path (${env:ProgramFiles(x86)} + '\Microsoft\EdgeWebView\Application\*\msedgewebview2.exe')) { $r += @{ Id = 'WEBVIEW2'; Estado = 'pendiente' } }
        elseif ($reg -contains 'WEBVIEW2') { $r += @{ Id = 'WEBVIEW2'; Estado = 'borrada' } }
        else { $r += @{ Id = 'WEBVIEW2'; Estado = 'noinst' } }
    }
    return $r
}
function Apps-Conteo($extras, $protOk) {
    if (-not $AppsBasura) { return $null }
    $est = @(Apps-Estado $AppsBasura $global:XAppx $global:XAppxFijas $extras $protOk $global:XAppxPend)
    $q = @($est | Where-Object { $_.Estado -eq 'pendiente' })
    # Hechas = todo lo conocido que YA NO esta en la PC (borrado por Brio o que ya no estaba): la verdad es lo instalado, sin afirmar quien la quito
    $h = @($est | Where-Object { $_.Estado -ne 'pendiente' }).Count
    return @{ Hechas = $h; Total = ($h + $q.Count); Que = 'fuera de tu PC'; Celeste = $true; Nota = 'Incluye las que ya no estaban instaladas.'; Quedan = $q.Count; Nombres = @($q | ForEach-Object { ([string]$_.Id) -replace '^\*|\*$', '' -replace '^Microsoft\.', '' }) }
}
# Programitas de Gaming (tarea + .exe en ProgramData\Brio): $false si no esta, $true si es el de esta version,
# 'vieja' si lo instalo una version anterior del script (la app lo muestra como "Desactualizada").
# Si existe una tarea en la raiz del Programador de tareas. Por COM: Get-ScheduledTask tarda mas de 1 s la primera vez (carga su modulo).
function Hay-Tarea([string]$tn) {
    $s = $null
    try { $s = New-Object -ComObject Schedule.Service; $s.Connect() } catch { return [bool](Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue) }
    try { [void]$s.GetFolder('\').GetTask($tn); return $true } catch { return $false }
}
function Prog-Estado([string]$tarea, [string]$exe, [string]$cod) {
    if (-not (Hay-Tarea $tarea)) { return $false }
    if ((-not $cod) -or (-not (Get-Command Ver-Igual -ErrorAction SilentlyContinue))) { return $true }
    if (Ver-Igual (Join-Path $env:ProgramData ('Brio\' + $exe)) $cod) { return $true }
    return 'vieja'
}
# BrioFondo, el unico programa de Brio en segundo plano: $true si la parte esta en fondo.txt y BrioFondo es el de esta version,
# 'vieja' si quedo el programa suelto de una version anterior ($suelto, por ejemplo BrioTimer) o BrioFondo es viejo, $false si no esta
function Fondo-Estado([string]$mod, [string]$suelto) {
    $f = Join-Path $env:ProgramData 'Brio\fondo.txt'
    $en = (Test-Path -LiteralPath $f) -and (@(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue | ForEach-Object { $_.Trim() }) -contains $mod)
    if ($en -and (Hay-Tarea 'BrioFondo')) {
        if ($suelto -and (Hay-Tarea $suelto)) { return 'vieja' }
        if ((-not $CodFondo) -or (-not (Get-Command Ver-Igual -ErrorAction SilentlyContinue))) { return $true }
        if (Ver-Igual (Join-Path $env:ProgramData 'Brio\BrioFondo.exe') $CodFondo) { return $true }
        return 'vieja'
    }
    if ($suelto -and (Hay-Tarea $suelto)) { return 'vieja' }
    return $false
}
# Si la parte esta puesta (aunque sea con el programa viejo)
function Fondo-Corre([string]$mod, [string]$suelto) { $e = Fondo-Estado $mod $suelto; if ($e -is [bool]) { return $e }; return [bool]$e }
function Inicio-Conteo {
    if (-not (Get-Command Inicio-Lista -ErrorAction SilentlyContinue)) { return $null }
    $basura = @(Inicio-Lista | Where-Object { -not $_.Dejar })
    $act = @($basura | Where-Object { $_.Activo })
    return @{ Hechas = ($basura.Count - $act.Count); Total = $basura.Count; Que = 'quitadas del arranque'; Quedan = $act.Count; Nombres = @($act | ForEach-Object { [string]$_.Nombre } | Sort-Object -Unique) }
}
# Servicios de una lista ("Servicios del Sistema"): cuenta solo los que existen en esta PC.
# $null = no existe en esta PC; 'dis' = deshabilitado (el UNICO estado "apagado"); 'man' = Manual (Windows lo inicia si hace falta); 'act' = Automatico
function Svc-Estado([string]$s) {
    $v = Leer-Svc $s
    if ($null -eq $v) { return $null }
    if ($v -eq 4) { return 'dis' }
    if ($v -eq 3) { return 'man' }
    return 'act'
}
# Apagado = SOLO deshabilitado (Manual o Automatico, corra o no, no es apagado). N/M = deshabilitados / todos los que ofrece la lista en esta PC.
# Quedan = Seguros sin deshabilitar: es lo que decide el verde ("Ya aplicada").
function Svc-Conteo([string[]]$seg, [string[]]$ext) {
    $hechas = 0; $total = 0; $nom = @()
    foreach ($s in $seg) {
        $e = Svc-Estado $s
        if ($null -eq $e) { continue }
        $total++
        if ($e -eq 'dis') { $hechas++ } else { $nom += $s }
    }
    foreach ($s in $ext) {
        $e = Svc-Estado $s
        if ($null -eq $e) { continue }
        $total++
        if ($e -eq 'dis') { $hechas++ }
    }
    if ($total -eq 0) { return $null }
    return @{ Hechas = $hechas; Total = $total; Que = 'apagados'; Celeste = $true; Quedan = $nom.Count; Nombres = $nom; Tip = 'Todos los Seguros ya estan apagados.' }
}
'@
. ([scriptblock]::Create($FuncLectura))

# ------------------------------------------------------------
# Listas de juegos (una por opcion: prioridad alta, afinidad y prioridad de red) y de programas de fondo
# ------------------------------------------------------------
# Los catalogos se leen del .bat de gaming para no tenerlos repetidos
$AfiJuegosCat = ''; $AfiFondoCat = ''; $FuncCpu = ''; $FuncJuegos = ''
try {
    $tg = [IO.File]::ReadAllText($Rutas.Gaming)
    $AfiJuegosCat = [regex]::Match($tg, "(?m)^\`$afiJuegosCat = '([^']*)'").Groups[1].Value
    $AfiFondoCat = [regex]::Match($tg, "(?m)^\`$afiFondoCat = '([^']*)'").Groups[1].Value
    # Funciones que leen el procesador y dicen cuanto cambia la afinidad y si hace falta la Game Bar
    $FuncCpu = [regex]::Match($tg, '(?s)# >>> XUCA-CPU.*?# <<< XUCA-CPU').Value
    # Funciones que detectan los juegos instalados (Steam, Epic, EA, Battle.net, Ubisoft, Riot, Xbox, GOG, Rockstar, Minecraft)
    $FuncJuegos = [regex]::Match($tg, '(?s)# >>> XUCA-JUEGOS.*?# <<< XUCA-JUEGOS').Value
    # Funciones que leen y guardan las listas de juegos (las mismas que usa la tarea BrioJuegos con Brio cerrado)
    $FuncListas = [regex]::Match($tg, '(?s)# >>> XUCA-LISTAS.*?# <<< XUCA-LISTAS').Value
} catch { }
# Funciones que dicen que apps de inicio son basura (las usa el chequeo de "Apps basura de inicio" en la lectura de fondo)
try {
    $FuncNav = [regex]::Match([IO.File]::ReadAllText($Rutas.Debloat), '(?s)# >>> XUCA-NAV.*?# <<< XUCA-NAV').Value
    if ($FuncNav) { $FuncLectura += ("`n" + $FuncNav); . ([scriptblock]::Create($FuncNav)) }
    $FuncInicio = [regex]::Match([IO.File]::ReadAllText($Rutas.Debloat), '(?s)# >>> XUCA-INICIO.*?# <<< XUCA-INICIO').Value
    if ($FuncInicio) { $FuncLectura += ("`n" + $FuncInicio) }
    # Lista de apps basura (para el contador de "Borrar las apps basura")
    $FuncApps = [regex]::Match([IO.File]::ReadAllText($Rutas.Debloat), '(?s)# >>> XUCA-APPS.*?# <<< XUCA-APPS').Value
    if ($FuncApps) { $FuncLectura += ("`n" + ($FuncApps -replace '(?m)^\s+', '')) }
    # Codigo de los programitas de Gaming (temporizador, RAM, afinidad): para saber si el instalado es el de esta version
    $FuncProg = [regex]::Match([IO.File]::ReadAllText($Rutas.Gaming), '(?s)# >>> XUCA-PROGRAMAS.*?# <<< XUCA-PROGRAMAS').Value
    if ($FuncProg) { $FuncLectura += ("`n" + $FuncProg) }
    # Que protecciones contra Spectre y Meltdown tiene activas el procesador (para la opcion de Gaming)
    $FuncSpec = [regex]::Match([IO.File]::ReadAllText($Rutas.Gaming), '(?s)# >>> XUCA-SPEC.*?# <<< XUCA-SPEC').Value
    if ($FuncSpec) { $FuncLectura += ("`n" + $FuncSpec) }
} catch { }
# Las funciones de juegos tambien se cargan aca, para poner el nombre a los que agregas a mano
try { if ($FuncJuegos) { . ([scriptblock]::Create($FuncJuegos)) } } catch { }
if (-not (Get-Command Juego-Nombre -ErrorAction SilentlyContinue)) { function Juego-Nombre([string]$proc) { return $null } }
# Listas de juegos: Listas-Leer, Guardar-Listas, Listas-SumarNuevos, Normalizar-Procesos... ($ListasArchivo y $ListasJuegos tambien)
. ([scriptblock]::Create($FuncListas))

$BrioDir = Join-Path $env:ProgramData 'Brio'
$script:JuegosDet = @()     # juegos instalados que se detectaron (los carga la lectura de fondo)
$script:JuegosNuevos = 0    # cuantos juegos nuevos se sumaron solos a tu lista

# Lista de juegos para elegir: los instalados que se detectaron, con su plataforma (ya no hay lista fija)
function Cat-Juegos {
    $s = @($script:JuegosDet | ForEach-Object { [string]$_.Proc + '=' + [string]$_.Nombre + ' (' + [string]$_.Plat + ')' })
    if ($AfiJuegosCat) { $s = @($AfiJuegosCat) + $s }
    return ($s -join '; ')
}

# Lo que dejo guardado la afinidad (juegos, programas de fondo y nucleos elegidos)
function Afi-Config {
    $c = @{}
    $f = Join-Path $BrioDir 'afinidad.txt'
    if (-not (Test-Path -LiteralPath $f)) { return $c }
    foreach ($l in @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue)) { $i = $l.IndexOf('='); if ($i -gt 0) { $c[$l.Substring(0, $i)] = $l.Substring($i + 1) } }
    return $c
}

# Opciones con su propia lista de juegos (renglones pri=, afi= y qos= de listas_app.txt). Hasta v1.0.16 compartian una sola (juegos=).
$JuegosOpc = [ordered]@{
    pri = @{ Titulo = 'Juegos con prioridad alta'; Msg = 'Esta lista es solo de "Prioridad alta": cambiarla no toca la de "Afinidad de CPU" ni la de "Prioridad de red".'; Aviso = 'Lista guardada. Se usa cuando apliques "Prioridad alta".'; Vacia = 'No elegiste ningun juego. Elegi al menos uno o desmarca "Prioridad alta".' }
    afi = @{ Titulo = 'Juegos con afinidad de CPU'; Msg = 'Esta lista es solo de "Afinidad de CPU": cambiarla no toca la de "Prioridad alta" ni la de "Prioridad de red".'; Aviso = 'Lista guardada. Se usa cuando apliques "Afinidad de CPU".'; Vacia = 'No elegiste ningun juego. Elegi al menos uno o desmarca "Afinidad de CPU".' }
    qos = @{ Titulo = 'Juegos con prioridad de red'; Msg = 'Esta lista es solo de "Prioridad de red": cambiarla no toca la de "Prioridad alta" ni la de "Afinidad de CPU".'; Aviso = 'Lista guardada. Se usa cuando apliques "Prioridad de red".'; Vacia = 'No elegiste ningun juego. Elegi al menos uno o desmarca "Prioridad de red".' }
}

# Devuelve @{ pri; afi; qos; fondo; foco; fso }: una lista de juegos por opcion, los programas de fondo, la del Modo foco y la de
# pantalla completa. $null = nunca se eligio: en las de juegos y en fondo van todos los del catalogo, y el Modo foco actua con
# cualquier juego a pantalla completa. Los juegos que se instalaron desde la ultima vez se suman solos (Listas-SumarNuevos); con
# Brio cerrado lo hace la tarea BrioJuegos.
function Leer-Listas {
    $r = Listas-Leer
    # Si ninguna tiene lista (ni la compartida de antes), se arma con lo que ya tenias puesto con los scripts
    $c = Afi-Config
    if (($null -eq $r.pri) -and ($null -eq $r.afi) -and ($null -eq $r.qos)) {
        $v = @()
        if ($c.ContainsKey('apps')) { $v += Normalizar-Procesos (([string]$c['juegos']) + ',' + ([string]$c['livianos'])) }
        $v += Normalizar-Procesos ((Prio-Actuales) -join ',')
        $v = @($v | Where-Object { $_ } | Select-Object -Unique)
        if ($v.Count -gt 0) { foreach ($k in $ListasJuegos) { $r[$k] = @($v) } }
    }
    if (($null -eq $r.fondo) -and $c.ContainsKey('apps')) { $r.fondo = @(Normalizar-Procesos ([string]$c['apps'])) }
    $s = $null
    try { $s = Listas-SumarNuevos $r @($script:JuegosDet | ForEach-Object { ([string]$_.Proc).ToLower() } | Where-Object { $_ }) } catch { }
    if ($s -and ($s.Nuevos.Count -gt 0)) {
        $sumados = @(foreach ($k in $s.En.Keys) { if ($k -ne 'foco') { $s.En[$k] } })
        # Pantalla completa sin lista elegida: van todos los detectados, asi que si ya esta aplicada los nuevos tambien cuentan
        if (($null -eq $r.fso) -and (Test-Path -LiteralPath (Join-Path $BrioDir 'fso.txt'))) { $sumados += $s.Nuevos }
        $script:JuegosNuevos += @($sumados | Select-Object -Unique).Count
    }
    return $r
}

# Catalogo de la lista de pantalla completa: solo los juegos que se detectan (el script necesita su carpeta para encontrar el .exe)
function Cat-JuegosFso { return (@($script:JuegosDet | Where-Object { $_.Proc } | ForEach-Object { [string]$_.Proc + '=' + [string]$_.Nombre + ' (' + [string]$_.Plat + ')' }) -join '; ') }

# Arma los items para elegir: el catalogo y, al final, los que agregaste vos.
function Items-De([string]$cat, $actual) {
    $items = @()
    foreach ($e in ($cat -split ';')) {
        $i = $e.IndexOf('='); if ($i -lt 1) { continue }
        $pr = @($e.Substring(0, $i) -split '\|' | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
        $items += [pscustomobject]@{ Procs = $pr; Nombre = $e.Substring($i + 1).Trim(); Marcado = $true }
    }
    if ($null -ne $actual) {
        foreach ($it in $items) { $it.Marcado = (@($it.Procs | Where-Object { $actual -contains $_ }).Count -gt 0) }
        $conocidos = @($items | ForEach-Object { $_.Procs })
        foreach ($pr in $actual) {
            if ($conocidos -notcontains $pr) {
                $nm = Juego-Nombre $pr; if (-not $nm) { $nm = $pr }
                $items += [pscustomobject]@{ Procs = @($pr); Nombre = $nm; Marcado = $true }
            }
        }
    }
    return , $items
}

# Procesos que se usan de verdad (si nunca elegiste, todo el catalogo)
function Procesos-De([string]$cat, $actual) {
    $its = Items-De $cat $actual
    return @($its | Where-Object { $_.Marcado } | ForEach-Object { $_.Procs } | Select-Object -Unique)
}

function Resumen-De([string]$cat, $actual, [string]$etiqueta) {
    $its = Items-De $cat $actual
    $n = @($its | Where-Object { $_.Marcado } | ForEach-Object { $_.Nombre })
    if ($n.Count -eq 0) { return ($etiqueta + ': ninguno elegido.') }
    $t = ($n | Select-Object -First 4) -join ', '
    if ($n.Count -gt 4) { $t += (' ' + (Con-Enie 'y') + ' ' + ($n.Count - 4) + ' ' + (Con-Enie 'mas')) }
    return ($etiqueta + ' (' + $n.Count + '): ' + $t)
}

# ------------------------------------------------------------
# Chequeos para marcar "Ya aplicado". Cada uno devuelve $true (aplicado), $false (sin aplicar) o $null (no se sabe).
# Corren en el hilo de fondo: $global:XAppx (apps instaladas) y $global:XPlan (plan de energia) los carga ese hilo.
# ------------------------------------------------------------
$Chequeos = @{
    'Debloat|rpo'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' 'DisableSR') -eq 1 }
    'Debloat|bl'    = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker' 'PreventDeviceEncryption') -eq 1 }
    'Debloat|hib'   = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled') -eq 0 }
    # El estado lo da DISM (no hay una clave de registro fiable). Sin el comando (Windows 10 viejo) queda sin leer
    'Debloat|resv'  = { ([string](Get-WindowsReservedStorageState -ErrorAction Stop).ReservedStorageState) -eq 'Disabled' }
    'Debloat|rc'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis') -eq 1 }
    # v1.0.13: las opciones que se dividieron leen cada una solo sus claves (si tenias aplicada la opcion grande, salen todas aplicadas)
    # v1.0.15: sonidos y sonido de inicio otra vez juntos. Con los sonidos silenciados y el de inicio todavia prendido (lo aplicaste
    # cuando estaban separados) sale "Desactualizada". Windows 10 viene sin sonido de inicio: ahi cuentan solo los sonidos.
    'Debloat|sch'   = {
        $a = ((Leer-Reg 'HKCU:\AppEvents\Schemes' '(default)') -eq '.None')
        if ([Environment]::OSVersion.Version.Build -lt 22000) { return $a }
        $b = ((Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation' 'DisableStartupSound') -eq 1)
        if ($a -and $b) { return $true }
        if ($a) { return 'vieja' }
        $false
    }
    'Debloat|fx'    = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting') -eq 3 }
    'Debloat|trn'   = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency') -eq 0 }
    'Debloat|cal'   = { (Leer-Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableNotificationCenter') -eq 1 }
    'Debloat|et'    = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask') -eq 1 }
    # Aplicada solo si el valor (predeterminado) existe y esta vacio (asi lo deja la opcion); sin la clave sale sin aplicar
    # Con las dos clases tapadas (la de siempre y la del menu nuevo de noviembre de 2026). Solo la primera = version anterior: "Desactualizada"
    'Debloat|cmc'   = {
        $n = @('{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}', '{51668040-5e31-4023-bbe3-149163bd80f1}' | Where-Object { $v = Leer-Reg ('HKCU:\Software\Classes\CLSID\' + $_ + '\InprocServer32') '(default)'; ($null -ne $v) -and ([string]$v -eq '') }).Count
        if ($n -eq 2) { return $true }
        if ($n -eq 1) { return 'vieja' }
        $false
    }
    # Sin la excepcion de Xbox (versiones viejas) sale sin aplicar, para que al aplicarla de nuevo Xbox y Minecraft vuelvan a andar de fondo
    # Aplicada antes de v1.0.16 (sin Vincular con el telefono en la excepcion): Desactualizada, asi se vuelve a aplicar con la lista nueva
    'Debloat|apps'  = {
        $fa = Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground_ForceAllowTheseApps'
        if (((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground') -ne 2) -or ($null -eq $fa)) { return $false }
        if (@($fa) -notcontains 'Microsoft.YourPhone_8wekyb3d8bbwe') { return 'vieja' }
        $true
    }
    'Debloat|ini'   = { Inicio-Conteo }
    'Debloat|tel'   = { (Leer-Svc 'DiagTrack') -eq 4 }
    'Debloat|wg'    = { if ([Environment]::OSVersion.Version.Build -lt 22000) { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds') -eq 0 } else { -not (HasAppx 'MicrosoftWindows.Client.WebExperience') } }
    'Debloat|tvb'   = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton') -eq 0 }
    'Debloat|do'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode') -eq 0 }
    'Debloat|wud'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate') -eq 1 }
    'Debloat|wup'   = { (Leer-Reg 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'FlightSettingsMaxPauseDays') -eq 7300 }
    # Aplicada antes de v1.0.16 (sin lo que suma tiny11: instalar apps desde la web y los avisos de la cuenta): Desactualizada, asi se pone al dia
    'Debloat|ad'    = {
        if (((Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SystemPaneSuggestionsEnabled') -ne 0) -or ((Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled') -ne 0)) { return $false }
        if (((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\PushToInstall' 'DisablePushToInstall') -ne 1) -or ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent') -ne 1)) { return 'vieja' }
        $true
    }
    'Debloat|bng'   = { ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch') -eq 1) -and ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB') -eq 0) }
    'Debloat|sv'    = { ((Leer-Svc 'MapsBroker') -eq 4) -and ((Leer-Svc 'WerSvc') -eq 4) }
    'Debloat|rmin'  = { (Leer-Svc 'Spooler') -eq 4 }
    'Debloat|bt'    = { $v = Leer-Svc 'bthserv'; if ($null -eq $v) { return $true }; $v -eq 4 }
    'Debloat|str'   = { ((Leer-Svc 'InstallService') -eq 4) -and ((Leer-Svc 'AppReadiness') -eq 4) }
    'Debloat|rsv'   = { Svc-Conteo @('WalletService') @() }   # se reemplaza mas abajo por el contador de la lista
    'Debloat|wus'   = { ((Leer-Svc 'wuauserv') -eq 4) -and ((Leer-Svc 'UsoSvc') -eq 4) }
    'Debloat|thm'   = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'IconsOnly') -eq 1 }
    'Debloat|leg'   = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance' 'fAllowToGetHelp') -eq 0 }
    'Debloat|apl'   = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' 'DisableAutoplay') -eq 1 }
    'Debloat|wer'   = { (Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'Disabled') -eq 1 }
    'Debloat|old'   = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\old_apagado.txt') }
    'Debloat|msx'   = { -not (HasAppx 'Microsoft.WindowsStore') }
    # Hasta v1.0.16 tambien apagaba DevicesFlowUserSvc (emparejar Bluetooth): si sigue apagado, "Desactualizada" para que la vuelvas a aplicar
    # Hasta v1.0.16 tambien apagaba la impresion de las apps modernas: si sigue apagada sin "Apagar la impresion", tambien es "Desactualizada"
    'Debloat|usv'   = {
        if (-not (((Leer-Svc 'UserDataSvc') -eq 4) -and ((Leer-Svc 'OneSyncSvc') -eq 4))) { return $false }
        if ((Leer-Svc 'DevicesFlowUserSvc') -eq 4) { return 'vieja' }
        if (((Leer-Svc 'PrintWorkflowUserSvc') -eq 4) -and ((Leer-Svc 'Spooler') -ne 4)) { return 'vieja' }
        $true
    }
    'Debloat|dold' = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_dold.txt') }
    'Debloat|dball' = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_dball.txt') }
    'Debloat|rbs' = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_rbs.txt') }
    'Debloat|drs' = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_drs.txt') }
    'Debloat|wre' = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_wre.txt') }
    'Debloat|lang' = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_lang.txt') }
    'Debloat|acc'  = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_acc.txt') }
    'Debloat|dfe'  = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_dfe.txt') }
    'Debloat|dvm'  = { Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_dvm.txt') }
    # Junta nvl (contenedor) y tpn (telemetria): sin NVIDIA no hay nada que apagar. Con una sola parte (la opcion vieja) sale "Desactualizada"
    'Debloat|nvx'   = {
        $v = Leer-Svc 'NvContainerLocalSystem'
        $ext = (($null -eq $v) -or ($v -ge 3))
        $tel = ((-not (Test-Path -LiteralPath 'HKLM:\SOFTWARE\NVIDIA Corporation')) -or ((Leer-Reg 'HKLM:\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID44231') -eq 0))
        if ($ext -and $tel) { return $true }
        if ($ext -or $tel) { return 'vieja' }
        $false
    }
    'Debloat|nvt'   = { (Leer-Reg 'HKLM:\SOFTWARE\NVIDIA Corporation\NvTray' 'StartOnLogin') -eq 0 }
    'Debloat|upd'   = {
        $v = @('edgeupdate', 'gupdate', 'brave' | ForEach-Object { Leer-Svc $_ } | Where-Object { $null -ne $_ })
        if ($v.Count -eq 0) { return $true }
        @($v | Where-Object { $_ -lt 3 }).Count -eq 0
    }
    # Las tareas se leen por COM (Schedule.Service): Get-ScheduledTask tarda 10 veces mas
    'Debloat|tsk'   = {
        $s = New-Object -ComObject Schedule.Service; $s.Connect()
        try { -not $s.GetFolder('\Microsoft\Windows\Autochk').GetTask('Proxy').Enabled } catch { $true }
    }
    'Debloat|cdp'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableCdp') -eq 0 }
    'Debloat|clh'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowClipboardHistory') -eq 0 }
    'Debloat|fsb'   = { $v = Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisableLastAccessUpdate'; if ($null -eq $v) { return $false }; (([int64]$v) -band 1) -eq 1 }
    'Debloat|rap'   = { ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control' 'WaitToKillServiceTimeout') -eq '2000') }
    'Debloat|sud'   = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec') -eq 0 }
    'Debloat|xbs'   = { ((Leer-Svc 'XblAuthManager') -eq 4) -and ((Leer-Svc 'XblGameSave') -eq 4) }
    'Debloat|mc'    = { [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression -and ((Leer-Svc 'SysMain') -ne 4) }
    'Debloat|tim'   = { (Leer-Svc 'TextInputManagementService') -eq 4 }
    'Debloat|tkb'   = { (Leer-Svc 'TokenBroker') -eq 4 }
    'Debloat|cdps'  = { (Leer-Svc 'CDPSvc') -eq 4 }
    'Debloat|ofb'   = {
        $s = New-Object -ComObject Schedule.Service; $s.Connect()
        # Sin las tareas (no hay Office o ya no existen) el inicio rapido no corre: cuenta como apagado
        try { $f = $s.GetFolder('\Microsoft\Office') } catch { return $true }
        @($f.GetTasks(1) | Where-Object { ($_.Name -like 'Office Startup Boost*') -and $_.Enabled }).Count -eq 0
    }
    'Debloat|svh'   = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control' 'SvcHostSplitThresholdInKB') -eq 67108864 }
    'Debloat|pv'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed') -eq 0 }
    'Debloat|pvu'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation') -eq 1 }
    'Debloat|pvs'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSync') -eq 2 }
    # v1.0.15: escritura y voz en la nube juntas. La politica de escritura la pone solo Brio: con ella y sin la parte de voz, "Desactualizada"
    'Debloat|pve'   = {
        $e = ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization') -eq 0)
        $v = ((Leer-Reg 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps' 'AgentActivationEnabled') -eq 0) -and ((Leer-Reg 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAccepted') -eq 0)
        if ($e -and $v) { return $true }
        if ($e) { return 'vieja' }
        $false
    }
    'Debloat|pvm'   = { (Leer-Reg 'HKLM:\SYSTEM\Maps' 'AutoUpdateEnabled') -eq 0 }
    'Debloat|ter'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\TCPIP\v6Transition' 'Teredo_State') -eq 'Disabled' }
    # v1.0.15: Office y PowerShell 7 juntas. Con la de Office y sin la de PowerShell 7 (aplicada cuando estaban separadas), "Desactualizada"
    'Debloat|tp'    = {
        $o = ((Leer-Reg 'HKCU:\Software\Policies\Microsoft\office\16.0\common\clienttelemetry' 'DisableTelemetry') -eq 1)
        $p = ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'POWERSHELL_TELEMETRY_OPTOUT') -eq '1')
        if ($o -and $p) { return $true }
        if ($o) { return 'vieja' }
        $false
    }
    # Edge y Brave en una sola opcion: aplicada cuando cada navegador instalado ya tiene sus politicas (lo marcado con las opciones viejas eb y ebb cuenta igual: son las mismas claves)
    'Debloat|eb'    = {
        $nv = @(Navegadores-Instalados)
        $ed = ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'HubsSidebarEnabled') -eq 0)
        $br = ((Leer-Reg 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveRewardsDisabled') -eq 1)
        if ($nv.Count -eq 0) { return ($ed -or $br) }
        $hechas = 0; $nom = @()
        if ($nv -contains 'edge') { if ($ed) { $hechas++ } else { $nom += 'Edge' } }
        if ($nv -contains 'brave') { if ($br) { $hechas++ } else { $nom += 'Brave' } }
        if ($nv.Count -eq 1) { return ($nom.Count -eq 0) }
        return @{ Hechas = $hechas; Total = 2; Que = 'navegadores'; Quedan = $nom.Count; Nombres = $nom }
    }
    'Debloat|cam'   = { (Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows Media Foundation\Platform' 'EnableFrameServerMode') -eq 1 }
    'Debloat|su'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' 'AutoDownload') -eq 2 }
    'Debloat|ia'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo') -eq 1 }
    'Debloat|iap'   = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\WindowsNotepad' 'DisableAIFeatures') -eq 1 }
    'Debloat|iao'   = { (Leer-Reg 'HKCU:\Software\Microsoft\Office\16.0\Word\Options' 'EnableCopilot') -eq 0 }
    'Debloat|db'    = { Apps-Conteo }
    'Debloat|chr'   = { @(@(($env:ProgramFiles + '\Google\Chrome\Application\chrome.exe'), (${env:ProgramFiles(x86)} + '\Google\Chrome\Application\chrome.exe'), ($env:LOCALAPPDATA + '\Google\Chrome\Application\chrome.exe')) | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0 }
    'Gaming|ms'     = { ((Leer-Reg 'HKCU:\Control Panel\Mouse' 'MouseSpeed') -eq '0') -and ((Leer-Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1') -eq '0') }
    # Con los atajos apagados pero el de la Lupa (Win + "+") prendido, es la opcion de antes: sale "Desactualizada"
    'Gaming|tk'     = { if ((Leer-Reg 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags') -ne '506') { $false } elseif ((Leer-Reg 'HKCU:\Software\Microsoft\ScreenMagnifier' 'ShortcutKeyEnabled') -eq 0) { $true } else { 'vieja' } }
    'Gaming|du'     = { (Leer-Reg 'HKCU:\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference') -eq 3 }
    'Gaming|mae'    = { $b = 'Registry::HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Capture\'; $m = @(Get-ChildItem $b -ErrorAction SilentlyContinue | Where-Object { ((Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue).DeviceState -eq 1) -and (Test-Path -LiteralPath ($_.PSPath + '\FxProperties')) }); ($m.Count -gt 0) -and (@($m | Where-Object { (Get-ItemProperty -LiteralPath ($_.PSPath + '\FxProperties') -ErrorAction SilentlyContinue).'{1da5d803-d492-4edd-8c23-e0c0ffee7f0e},5' -ne 1 }).Count -eq 0) }
    # Junta fgb (ventana activa) y mm (MMCSS): con una sola parte (la opcion vieja) sale "Desactualizada"
    'Gaming|pj'     = {
        $fg = ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation') -eq 38)
        $mm = ((Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category') -eq 'High') -and ((Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness') -eq 10)
        if ($fg -and $mm) { return $true }
        if ($fg -or $mm) { return 'vieja' }
        $false
    }
    'Gaming|pri'    = { Con-JuegosAuto ((Prio-Actuales).Count -gt 0) }
    'Gaming|afi'    = { Con-JuegosAuto (Fondo-Estado 'afinidad' 'BrioAfinidad') }
    'Gaming|pw'     = { $global:XPlan -eq '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
    # Con la copia de tus valores, o (si ya estaban asi y no se guardo copia) con los 4 ajustes principales leidos del plan
    'Gaming|cpu'    = {
        if (-not $global:XPlan) { return $null }
        # Solo la copia cuenta: leer los valores del plan marcaba "aplicado" aunque los de fabrica ya coincidan con Nitro
        Test-Path -LiteralPath (Join-Path $env:ProgramData ('Brio\cpu_' + $global:XPlan + '.txt'))
    }
    # v1.0.15: junta juegos en ventana (wgo) y pantalla completa (fso). La copia fso.txt la deja solo Brio: con ella y sin juegos en
    # ventana (la aplicaste cuando estaban separadas) sale "Desactualizada". En Windows 10 no existe lo de ventana: cuenta solo la copia.
    'Gaming|fso'    = {
        $f = Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\fso.txt')
        if ([Environment]::OSVersion.Version.Build -lt 22000) { return (Con-JuegosAuto $f) }
        $w = (([string](Leer-Reg 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings')) -like '*SwapEffectUpgradeEnable=1*')
        if ($f -and $w) { return (Con-JuegosAuto $true) }
        if ($f) { return 'vieja' }
        $false
    }
    'Gaming|nb'     = { if (-not $global:XPlan) { return $null }; Test-Path -LiteralPath (Join-Path $env:ProgramData ('Brio\nb_' + $global:XPlan + '.txt')) }
    'Gaming|ll'     = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1213986446' 'EnabledState') -eq 2 }
    'Gaming|fst'    = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled') -eq 0 }
    'Gaming|lid'    = { (Plan-Valor '4f971e89-eebd-4455-a8de-9e59040e7347' '5ca83367-6e45-459f-a27b-476b1d01c936' 'ACSettingIndex') -eq 0 }
    'Gaming|abr'    = { ((Plan-Valor '7516b95f-f776-4464-8c53-06167f40cc99' 'fbd9aa66-9553-4097-ba44-ed6e9d65eab8' 'ACSettingIndex') -eq 0) -and ((Plan-Valor '7516b95f-f776-4464-8c53-06167f40cc99' 'fbd9aa66-9553-4097-ba44-ed6e9d65eab8' 'DCSettingIndex') -eq 0) }
    'Gaming|slp'    = { (Plan-Valor '238c9fa8-0aad-41ed-83f4-97be242c8f20' '29f6c1db-86da-48c5-9fdb-f2b67b1f44da' 'ACSettingIndex') -eq 0 }
    'Gaming|idle'   = { if (-not $global:XPlan) { return $null }; (Leer-Reg ('HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $global:XPlan + '\54533251-82be-4824-96c1-47b60b740d00\5d76a2ca-e8c0-402f-a133-2158492d58ad') 'ACSettingIndex') -eq 1 }
    'Gaming|dvr'    = { ((Leer-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled') -eq 0) -and ((Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled') -eq 0) }
    'Gaming|gm'     = { ((Leer-Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled') -eq 1) -and ((Leer-Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode') -eq 1) }
    'Gaming|xb'     = { if ($global:XCpuClase -eq 'x3d') { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled') -eq 0 } else { -not (HasAppx 'Microsoft.XboxGamingOverlay') } }
    'Gaming|xbt'    = { (-not (HasAppx 'Microsoft.GamingApp')) -and (-not (HasAppx 'Microsoft.GamingServices')) -and ((Leer-Svc 'XblAuthManager') -eq 4) }
    'Gaming|xm'     = { $v = Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GamingConfiguration' 'GamingHomeApp'; ($null -ne $v) -and ([string]$v -eq '') }
    'Gaming|wf'     = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WcmSvc\GroupPolicy' 'fMinimizeConnections') -eq 0 }
    'Gaming|notif'  = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled') -eq 0 }
    'Gaming|gf'     = { (Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode') -eq 2 }
    'Gaming|mpo'    = { (Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode') -eq 5 }
    'Gaming|msi'    = {
        # Las mismas placas que toca MSI_ON: video y red PCI que andan bien. Se leen por CIM (Get-PnpDevice a veces no
        # devuelve nada en la lectura en paralelo y la tarjeta quedaba sin etiqueta).
        $ids = @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='Display' OR PNPClass='Net'" -ErrorAction SilentlyContinue |
            Where-Object { ([string]$_.PNPDeviceID) -like 'PCI\*' -and ([int]$_.ConfigManagerErrorCode -eq 0) } | ForEach-Object { [string]$_.PNPDeviceID })
        if ($ids.Count -eq 0) { $ids = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { ($_.Class -in 'Display', 'Net') -and ($_.InstanceId -like 'PCI\*') -and ($_.Status -eq 'OK') } | ForEach-Object { [string]$_.InstanceId }) }
        if ($ids.Count -eq 0) { return $null }
        @($ids | Where-Object { (Leer-Reg ('HKLM:\SYSTEM\CurrentControlSet\Enum\' + $_ + '\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties') 'MSISupported') -ne 1 }).Count -eq 0
    }
    'Gaming|pca'    = { (Leer-Svc 'PcaSvc') -eq 4 }
    'Gaming|tr'     = { if ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests') -ne 1) { $false } else { Fondo-Estado 'timer' 'BrioTimer' } }
    'Gaming|ram'    = { Fondo-Estado 'ram' 'BrioRAM' }
    'Gaming|dtk'    = { Fondo-Estado 'teclado' 'BrioTeclado' }
    # Aplicado con el programa, o con las teclas apagadas desde el registro por una version anterior (restaurar saca las dos cosas)
    'Gaming|foc'    = {
        $p = Fondo-Estado 'foco' 'BrioFoco'
        # Con lista de juegos propia, tambien necesita la tarea BrioJuegos (sin lista actua con cualquier juego a pantalla completa)
        if ($p) { if (@(Get-Content -LiteralPath (Join-Path $env:ProgramData 'Brio\listas_app.txt') -ErrorAction SilentlyContinue | Where-Object { $_ -like 'foco=?*' }).Count -gt 0) { return (Con-JuegosAuto $p) }; return $p }
        $m = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout' -ErrorAction SilentlyContinue).'Scancode Map'
        if ($m -isnot [byte[]]) { return $false }
        $o = @(for ($i = 12; $i -lt ($m.Count - 4); $i += 4) { if ([BitConverter]::ToUInt16($m, $i) -eq 0) { [int][BitConverter]::ToUInt16($m, $i + 2) } })
        ($o -contains 0xE05B) -and ($o -contains 0xE05C)
    }
    # Las dos teclas Windows (scancode E05B y E05C) mapeadas a nada en el Scancode Map (entradas de 4 bytes desde el byte 12)
    'Gaming|fsm'    = { $m = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout' -ErrorAction SilentlyContinue).'Scancode Map'; if ($m -isnot [byte[]]) { return $false }; $o = @(for ($i = 12; $i -lt ($m.Count - 4); $i += 4) { if ([BitConverter]::ToUInt16($m, $i) -eq 0) { [int][BitConverter]::ToUInt16($m, $i + 2) } }); ($o -contains 0xE05B) -and ($o -contains 0xE05C) }
    'Gaming|vpf'    = { Fondo-Estado 'puntero' 'BrioPuntero' }
    'Gaming|sm'     = { (Leer-Svc 'SysMain') -eq 4 }
    # v1.0.15: USB, PCI Express y discos otra vez juntos. El ahorro de USB viene prendido en Windows: apagado sin las otras dos partes
    # (las aplicaste cuando estaban separadas) sale "Desactualizada"
    'Gaming|pe'     = {
        if (-not $global:XPlan) { return $null }
        $base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $global:XPlan
        $u = ((Leer-Reg ($base + '\2a737441-1930-4402-8d77-b2bebba308a3\48e6b7a6-50f5-4782-a5d4-53bb8f07e226') 'ACSettingIndex') -eq 0)
        $p = ((Leer-Reg ($base + '\501a4d13-42af-4429-9fd1-a8218c268e20\ee12f906-d277-404b-b6da-e5fa1a576df5') 'ACSettingIndex') -eq 0)
        $d = ((Leer-Reg ($base + '\0012ee47-9041-4b5d-9b77-535fba8b1442\6738e2c4-e8a5-4a42-b16a-e040e769756e') 'ACSettingIndex') -eq 0)
        if ($u -and $p -and $d) { return $true }
        if ($u) { return 'vieja' }
        $false
    }
    # Tope de CPU de los analisis de Defender (Set-MpPreference lo guarda aca; se lee sin cargar el modulo de Defender)
    'Gaming|avl'    = { (Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows Defender\Scan' 'AvgCPULoadFactor') -eq 5 }
    'Gaming|nic'    = {
        $n = Leer-Nic
        if (@($n.Vals).Count -eq 0) { return $null }
        if (@($n.Vals | Where-Object { $_ -ne '0' }).Count -gt 0) { return $false }
        if (-not (Red-Auto-Ok 'nic')) { return 'vieja' }
        $true
    }
    'Gaming|dup'    = {
        $d = @(Leer-Dup)
        if ($d.Count -eq 0) { return $null }
        @($d | Where-Object { $_.Actual -ne $_.Uno }).Count -eq 0
    }
    'Gaming|nag'    = {
        $vals = @()
        foreach ($k in @(Get-ChildItem -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' -ErrorAction SilentlyContinue)) {
            $pp = Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue
            $ips = @(@($pp.DhcpIPAddress) + @($pp.IPAddress) | Where-Object { ([string]$_) -match '^\d+\.\d+\.\d+\.\d+$' -and ([string]$_) -ne '0.0.0.0' })
            if ($ips.Count -gt 0) { $vals += (($pp.TcpAckFrequency -eq 1) -and ($pp.TCPNoDelay -eq 1)) }
        }
        if ($vals.Count -eq 0) { return $null }
        if (@($vals | Where-Object { -not $_ }).Count -gt 0) { return $false }
        if (-not (Red-Auto-Ok 'nag')) { return 'vieja' }
        $true
    }
    # 'vieja' = lo aplico una version anterior de Brio: sin la tarea del cambio automatico, o con un script anterior
    'Gaming|dns'    = {
        $d = Join-Path $env:ProgramData 'Brio'
        if (@(Get-ChildItem -LiteralPath $d -Filter 'dns_*.txt' -ErrorAction SilentlyContinue).Count -eq 0) { return $false }
        if (-not (Hay-Tarea 'BrioDNS')) { return 'vieja' }
        $l = [string](Get-Content -LiteralPath (Join-Path $d 'autodns.ps1') -TotalCount 1 -ErrorAction SilentlyContinue)
        if ($l -notlike '# BrioDNS v6*') { return 'vieja' }
        return $true
    }
    # Ademas del registro se mira lo que Windows tiene corriendo: si ya se reinicio y sigue activo, no esta aplicado
    'Gaming|mi'     = { ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled') -eq 0) -and (-not (Dg-Reencendido $false)) }
    'Gaming|vbs'    = { ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity') -eq 0) -and (-not (Dg-Reencendido $true)) }
    'Gaming|spc'    = { ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'FeatureSettingsOverride') -eq 3) -and ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'FeatureSettingsOverrideMask') -eq 3) }
    'Gaming|wsr'    = { (Leer-Svc 'WSearch') -eq 4 }
    'Gaming|stg'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\StorageSense' 'AllowStorageSenseGlobal') -eq 0 }
    'Gaming|ext'    = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt') -eq 0 }
    'Gaming|hid'    = { (Leer-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden') -eq 1 }
    'Gaming|md'     = { (Leer-Reg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay') -eq '0' }
    'Gaming|kbr'    = { ((Leer-Reg 'HKCU:\Control Panel\Keyboard' 'KeyboardDelay') -eq '0') -and ((Leer-Reg 'HKCU:\Control Panel\Keyboard' 'KeyboardSpeed') -eq '31') }
    # Aplicado = el arranque no tiene forzado ninguno de los ajustes del reloj (los nombres no se traducen en bcdedit)
    'Gaming|bcd'    = {
        $t = (& bcdedit.exe /enum '{current}' 2>$null | Out-String)
        if (-not $t.Trim()) { return $null }
        -not ($t -match '(?im)^(useplatformclock|useplatformtick|disabledynamictick|tscsyncpolicy) ')
    }
    'Gaming|usb'    = { $ex = @(Excluidos 'usb'); $l = @(Usb-Energia | Where-Object { $ex -notcontains [string]$_.InstanceName }); if ($l.Count -eq 0) { return $null }; @($l | Where-Object { $_.Enable }).Count -eq 0 }
    'Gaming|nim'    = { $m = @((Leer-Nic).Mod); if ($m.Count -eq 0) { return $null }; if (@($m | Where-Object { $_ -ne '0' }).Count -gt 0) { return $false }; if (-not (Red-Auto-Ok 'nim')) { return 'vieja' }; $true }
    'Gaming|qos'    = { Con-JuegosAuto (@(Get-NetQosPolicy -PolicyStore localhost -ErrorAction SilentlyContinue | Where-Object { ([string]$_.Name) -like 'Brio *' }).Count -gt 0) }
    'Gaming|wub'    = { (Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DOPercentageMaxBackgroundBandwidth') -eq 50 }
    'Gaming|w5g'    = { $w = (Leer-Wifi).b5; if ($w.Hay -eq 0) { return $null }; $w.Ok -eq $w.Hay }
    'Gaming|wro'    = { $w = (Leer-Wifi).ro; if ($w.Hay -eq 0) { return $null }; $w.Ok -eq $w.Hay }
    'Gaming|wps'    = {
        $w = (Leer-Wifi).mi
        $pl = ((Plan-Valor '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1' '12bbebe6-58d6-4636-95bb-3217ef867c1a' 'ACSettingIndex') -eq 0) -and ((Plan-Valor '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1' '12bbebe6-58d6-4636-95bb-3217ef867c1a' 'DCSettingIndex') -eq 0)
        $pl -and ($w.Ok -eq $w.Hay)
    }
    'Debloat|llm'   = {
        if ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast') -ne 0) { return $false }
        $v = @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Tcpip_*' } | ForEach-Object { Leer-Reg $_.PSPath 'NetbiosOptions' })
        @($v | Where-Object { $_ -ne 2 }).Count -eq 0
    }
}
# Contador "N/M apagados" de "Servicios del Sistema": sale de los servicios que existen en esta PC (lista de Debloat.ps1)
# Contador de "Apps del Sistema": las apps basura + las extras del submenu (Paint, Camara, protegidas opcionales...): lista y contador salen de lo mismo
$ex = @($script:Elegibles.db | ForEach-Object { "'" + $_.Id + "'" })
$exp = @($script:Elegibles.db | Where-Object { $_.Prot } | ForEach-Object { "'" + $_.Id + "'" })
if ($ex.Count -gt 0) { $Chequeos['Debloat|db'] = [scriptblock]::Create('Apps-Conteo @(' + ($ex -join ',') + ') @(' + ($exp -join ',') + ')') }
# Contador de "Servicios del Sistema": apagados / todos los que ofrece la lista; "Ya aplicada" (verde) = todos los Seguros apagados
$ids = @($script:Elegibles.rsv | Where-Object { -not $_.Ext } | ForEach-Object { "'" + $_.Id + "'" })
$idsX = @($script:Elegibles.rsv | Where-Object { $_.Ext } | ForEach-Object { "'" + $_.Id + "'" })
if ($ids.Count -gt 0) { $Chequeos['Debloat|rsv'] = [scriptblock]::Create('Svc-Conteo @(' + ($ids -join ',') + ') @(' + ($idsX -join ',') + ')') }

# Lo que corre en el hilo de fondo: carga las apps y el plan de energia, y despues hace cada chequeo
# avisando por $Sync cuantos lleva, asi la barra avanza mientras la ventana sigue fluida.
$CodigoLectura = @'
param($Funcs, $Lista, $Sync)
$ErrorActionPreference = 'Stop'
# Prioridad baja: se lee mientras se ve la intro y la ventana no se traba
try { [Threading.Thread]::CurrentThread.Priority = [Threading.ThreadPriority]::BelowNormal } catch { }
. ([scriptblock]::Create($Funcs))
$res = @{}
$Sync.Lock = New-Object object
# Lo lento (apps, discos, placas de red, juegos, procesador) corre en varios hilos a la vez:
# cada hilo hace su parte y suma a $Sync.Hecho, asi la barra avanza igual que antes pero termina antes.
$Previo = {
    param($Funcs, $Sync, $Plan)
    $ErrorActionPreference = 'Stop'
    try { [Threading.Thread]::CurrentThread.Priority = [Threading.ThreadPriority]::BelowNormal } catch { }
    . ([scriptblock]::Create($Funcs))
    $global:XPlan = $Plan; $global:XAppx = @(); $global:XAppxFijas = @(); $global:XAppxPend = @(); $global:XCpuClase = ''
    # Cuanto tarda cada parte (queda en ProgramData\Brio\tiempos_lectura.txt para ver que conviene acelerar)
    $global:LapSw = [Diagnostics.Stopwatch]::StartNew()
    function Lap([string]$n) { $Sync.Tiempos[$n] = $global:LapSw.ElapsedMilliseconds; $global:LapSw.Restart() }
    function Sumar { [Threading.Monitor]::Enter($Sync.Lock); try { $Sync.Hecho = $Sync.Hecho + 1 } finally { [Threading.Monitor]::Exit($Sync.Lock) } }
}
$Chequear = {
    param($Items)
    $out = @{}
    foreach ($e in $Items) {
        $Sync.Paso = $e.Titulo
        $Sync.EnCurso[$e.Clave] = $true
        $est = $null
        $swC = [Diagnostics.Stopwatch]::StartNew()
        # Un contador (@{ Hechas; Total }) pasa tal cual; 'vieja' = la puso una version anterior del script; lo demas es si o no
        try { $r = & ([scriptblock]::Create($e.Codigo)); if ($null -ne $r) { $u = @($r)[-1]; if ($u -is [hashtable]) { $est = $u } elseif (($u -is [string]) -and ($u -eq 'vieja')) { $est = 'vieja' } else { $est = [bool]$u } } } catch { $est = $null }
        $out[$e.Clave] = $est
        # Se anota apenas termina: si otro chequeo del mismo hilo no vuelve nunca, este no se pierde
        $Sync.Parcial[$e.Clave] = $est
        $Sync.EnCurso.Remove($e.Clave)
        $Sync.Tiempos[$e.Clave] = $swC.ElapsedMilliseconds
        Sumar
    }
    $out
}
$Compat = {
        $i = @{ Build = 0; Ubr = 0; Display = ''; Edicion = ''; RamGB = 0; Hdd = $false; Recall = $false; BitLocker = $false; Winget = $false }
        try { $i.Build = [int](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'CurrentBuildNumber') } catch { }
        try { $i.Ubr = [int](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'UBR') } catch { }
        $i.Display = [string](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion')
        $i.Edicion = [string](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'EditionID')
        Lap 'Compat: version'
        try { $i.RamGB = [int][math]::Round((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB) } catch { }
        Lap 'Compat: RAM'
        # Disco HDD o SSD y Recall van en sus propios hilos (son lo mas lento de esta parte)
        # BitLocker y winget: se mira si estan los archivos (Get-Command tardaba porque busca en todos los modulos)
        $i.BitLocker = [IO.File]::Exists((Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\Modules\BitLocker\BitLocker.psd1'))
        if (-not $i.BitLocker) { $i.BitLocker = [bool](Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) }
        $i.Winget = [IO.File]::Exists((Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'))
        if (-not $i.Winget) { $i.Winget = [bool](Get-Command winget -ErrorAction SilentlyContinue) }
        Lap 'Compat: BitLocker y winget'
        $i.Chrome = (@(@(($env:ProgramFiles + '\Google\Chrome\Application\chrome.exe'), (${env:ProgramFiles(x86)} + '\Google\Chrome\Application\chrome.exe'), ($env:LOCALAPPDATA + '\Google\Chrome\Application\chrome.exe')) | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0)
        # Notebook = tiene bateria
        $i.Bateria = $false
        try { $i.Bateria = (@(Get-CimInstance Win32_Battery -ErrorAction Stop).Count -gt 0) } catch { }
        Lap 'Compat: bateria'
        # Que PC es: notebook o escritorio (bateria, tipo de PC 2 = movil o chasis de notebook), marca y modelo del equipo y de la placa
        $i.Notebook = $i.Bateria; $i.Equipo = ''; $i.Placa = ''
        try {
            $cs0 = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
            if ([int]$cs0.PCSystemType -eq 2) { $i.Notebook = $true }
            $i.Equipo = ((([string]$cs0.Manufacturer) + ' ' + ([string]$cs0.Model)) -replace '\s+', ' ').Trim()
        } catch { }
        try { if (@(Get-CimInstance Win32_SystemEnclosure -ErrorAction Stop | ForEach-Object { $_.ChassisTypes } | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }).Count -gt 0) { $i.Notebook = $true } } catch { }
        try { $bb0 = @(Get-CimInstance Win32_BaseBoard -ErrorAction Stop)[0]; $i.Placa = ((([string]$bb0.Manufacturer) + ' ' + ([string]$bb0.Product)) -replace '\s+', ' ').Trim() } catch { }
        # Windows ya recortado (Tiny10/Tiny11, AtlasOS, ReviOS, Ghost Spectre, AME...): el debloat de apps seria redundante
        $i.Recortado = ''
        $cv = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $txtId = (@([string](Leer-Reg $cv 'ProductName'), $i.Edicion, [string](Leer-Reg $cv 'RegisteredOwner'), [string](Leer-Reg $cv 'RegisteredOrganization'), [string]$env:COMPUTERNAME) -join ' ').ToLower()
        if ((Test-Path 'HKLM:\SOFTWARE\AtlasOS') -or (Test-Path (Join-Path $env:SystemRoot 'AtlasModules')) -or ($txtId -match 'atlas')) { $i.Recortado = 'AtlasOS' }
        elseif ((Test-Path 'HKLM:\SOFTWARE\Revision') -or ($txtId -match '\brevi')) { $i.Recortado = 'ReviOS' }
        elseif ($txtId -match 'tiny\s*1[01]|tiny1[01]') { $i.Recortado = $(if ($txtId -match 'tiny\s*10') { 'Tiny10' } else { 'Tiny11' }) }
        elseif ($txtId -match 'ghost\s*spectre|superlite|ameliorat|xlite|\blite\b') { $i.Recortado = 'una edicion Lite' }
        elseif (@(Get-Service -Name 'TrustedInstaller', 'wuauserv' -ErrorAction SilentlyContinue).Count -lt 2) { $i.Recortado = 'una edicion recortada' }
        Lap 'Compat: tipo de PC y Windows recortado'
        # Los aparatos Bluetooth conectados se leen en su propio hilo (Get-PnpDevice tarda medio segundo)
        # Placas de red fisicas: 9 = WiFi, 14 = cable (para "WiFi y cable a la vez")
        # Las placas apagadas en el Administrador de dispositivos no cuentan. WifiSinRed = la placa WiFi no ve ninguna red (sin antena, por ejemplo)
        $i.Wifi = 0; $i.Lan = 0; $i.WifiSinRed = $false; $redOk = $false
        try {
            $fis = @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { [string]$_.Status -ne 'Disabled' })
            $redOk = $true
            $wfs = @($fis | Where-Object { $_.NdisPhysicalMedium -eq 9 })
            $i.Wifi = $wfs.Count
            $i.Lan = @($fis | Where-Object { $_.NdisPhysicalMedium -eq 14 }).Count
            # Conectadas ahora: con el cable conectado, Windows usa el cable y las opciones de WiFi no hacen nada
            $i.WifiUp = @($wfs | Where-Object { [string]$_.Status -eq 'Up' }).Count
            $i.LanUp = @($fis | Where-Object { ($_.NdisPhysicalMedium -eq 14) -and ([string]$_.Status -eq 'Up') }).Count
            if (($wfs.Count -gt 0) -and (@($wfs | Where-Object { [string]$_.Status -eq 'Up' }).Count -eq 0)) {
                $o = (& netsh.exe wlan show networks 2>$null | Out-String)
                $m = [regex]::Match($o, '(\d+)\s+(networks?|redes)')
                if ($m.Success -and ([int]$m.Groups[1].Value -eq 0)) { $i.WifiSinRed = $true }
            }
        } catch { }
        Lap 'Compat: placas de red'
        $i.DupPlacas = 0
        try { $i.DupPlacas = @(Leer-Dup).Count } catch { }
        Lap 'Compat: Leer-Dup'
        $i.NicPlacas = 0; $i.NicOpc = 0
        $i.NicMod = 0
        try { $nn = Leer-Nic; $i.NicPlacas = [int]$nn.Placas; $i.NicOpc = @($nn.Vals).Count; $i.NicMod = @($nn.Mod).Count } catch { }
        Lap 'Compat: Leer-Nic'
        # Los chequeos de la placa de red usan esto mismo (asi no vuelven a cargar el modulo de red en otro hilo)
        if ($global:XNicLeido) { $i.NicRaw = $global:XNic }
        if ($global:XDupLeido) { $i.DupRaw = @($global:XDup) }
        if ([int]$i.Wifi -gt 0) { try { $i.WifiRaw = Leer-Wifi } catch { } }
        elseif ($redOk) { $i.WifiRaw = @{ b5 = @{ Hay = 0; Ok = 0 }; ro = @{ Hay = 0; Ok = 0 }; mi = @{ Hay = 0; Ok = 0 } } }
        Lap 'Compat: Leer-Wifi'
        # Opciones que necesitan un driver que no tenes instalado (la app te manda a instalarlo antes de aplicarlas)
        $i.DrvFalta = @{}
        try {
            $gpu = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { ([string]$_.PNPDeviceID) -like 'PCI\*' })
            if (@($gpu | Where-Object { (@('display.inf', 'basicdisplay.inf') -contains ([string]$_.InfFilename).ToLower()) -or ([int]$_.ConfigManagerErrorCode -ne 0) }).Count -gt 0) {
                $i.DrvFalta['Gaming|gf'] = 'tu placa de video usa el driver basico de Windows'
                $i.DrvFalta['Gaming|msi'] = 'tu placa de video usa el driver basico de Windows'
            }
        } catch { }
        Lap 'Compat: driver de video'
        try {
            $fis2 = @(Get-NetAdapter -Physical -ErrorAction Stop)
            if (@($fis2 | Where-Object { ($_.NdisPhysicalMedium -eq 14) -and ([string]$_.Status -ne 'Disabled') -and ([string]$_.DriverProvider -eq 'Microsoft') }).Count -gt 0) {
                $i.DrvFalta['Gaming|nic'] = 'tu placa de red usa el driver generico de Windows'
                $i.DrvFalta['Gaming|dup'] = 'tu placa de red usa el driver generico de Windows'
                if (-not $i.DrvFalta.ContainsKey('Gaming|msi')) { $i.DrvFalta['Gaming|msi'] = 'tu placa de red usa el driver generico de Windows' }
            }
            if ((-not $i.WifiSinRed) -and (@($fis2 | Where-Object { ($_.NdisPhysicalMedium -eq 9) -and ([string]$_.Status -ne 'Disabled') -and ([string]$_.DriverProvider -eq 'Microsoft') }).Count -gt 0)) {
                $i.DrvFalta['Gaming|wf'] = 'tu placa WiFi usa el driver generico de Windows'
            }
        } catch { }
        Lap 'Compat: drivers de red'
        try {
            # Ryzen X3D de dos bloques: sin el driver de chipset de AMD falta el "3D V-Cache Performance Optimizer"
            $cpuN = [string](@(Get-CimInstance Win32_Processor -Property Name -ErrorAction Stop)[0].Name)
            if ($cpuN -match '(7900|7950|9900|9950)X3D') {
                if (@(Get-CimInstance Win32_PnPEntity -Filter "Name LIKE '%3D V-Cache%'" -ErrorAction Stop).Count -eq 0) {
                    $i.DrvFalta['Gaming|afi'] = 'falta el driver de chipset de AMD (3D V-Cache Performance Optimizer)'
                }
            }
        } catch { }
        Lap 'Compat: procesador X3D'
        # Spectre y Meltdown: si el procesador no tiene activas esas protecciones (no esta afectado) la opcion no sirve.
        # Si ya las apago la app (FeatureSettingsOverride = 3), el kernel las muestra apagadas pero la opcion sigue disponible.
        $i.SpecLeido = $false; $i.SpecActivas = $false; $i.SpecApagadas = $false
        try {
            $i.SpecApagadas = ((Leer-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'FeatureSettingsOverride') -eq 3)
            if (Get-Command Spec-Activas -ErrorAction SilentlyContinue) {
                $sp = Spec-Activas
                if ($sp) { $i.SpecLeido = $true; $i.SpecActivas = [bool]$sp.Activas }
            }
        } catch { }
        Lap 'Compat: Spectre y Meltdown'
        # Windows original o modificado (la misma revision que hacen los .bat al arrancar)
        $mot = New-Object System.Collections.Generic.List[string]
        # Windows sin activar no cuenta como no original (es un Windows normal, solo falta la licencia)
        foreach ($sv in 'TrustedInstaller', 'wuauserv', 'WinDefend') {
            if (-not (Get-Service -Name $sv -ErrorAction SilentlyContinue)) { $mot.Add('falta el servicio ' + $sv + ', tipico de versiones recortadas') }
        }
        $editOk = 'Core', 'CoreSingleLanguage', 'Professional', 'ProfessionalN', 'ProfessionalWorkstation', 'ProfessionalEducation', 'Enterprise', 'EnterpriseN', 'Education', 'EducationN', 'ServerStandard', 'ServerDatacenter', 'CloudEdition'
        if ($i.Edicion -and ($editOk -notcontains $i.Edicion)) { $mot.Add('edicion de Windows poco comun: ' + $i.Edicion) }
        # Nombres en clave de versiones modificadas (en el nombre de la edicion, el propietario, la organizacion, el fabricante OEM o carpetas que dejan)
        $cvk = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $txtCv = ((@('RegisteredOwner', 'RegisteredOrganization', 'ProductName', 'BuildLabEx') | ForEach-Object { [string](Leer-Reg $cvk $_) }) + ([string](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation' 'Manufacturer'))) -join ' '
        $nomClave = '(?i)\b(tiny\s*1[01]|nano\s*11|atlas\s*os|atlas|revi\s*os|reviOS|ghost\s*spectre|ghost|x-?lite|lite\s*os|super\s*lite|windows\s*1[01]\s*lite|ameliorated|bloatynosy|nexus\s*os|gamer\s*os|playbook|custom)\b'
        if ($txtCv -match $nomClave) { $mot.Add('el nombre de la edicion, el propietario o la organizacion tiene el nombre de una version modificada (' + $Matches[1] + ')') }
        elseif (@('C:\AtlasModules', 'C:\Windows\AtlasModules', 'C:\Windows\AtlasDesktop', 'C:\ReviOS' | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0) { $mot.Add('hay carpetas de AtlasOS o ReviOS en el disco') }
        $i.Orig = @($mot | Select-Object -Unique)
        Lap 'Compat: Windows original'
    Sumar
    $i
}
# Disco del sistema: HDD o SSD. Por CIM directo (Get-Partition | Get-Disk | Get-PhysicalDisk cargaba el modulo de discos, ~1 s)
$Disco = {
    $r = @{ Hdd = $false }
    try {
        $ns = 'root\Microsoft\Windows\Storage'
        $le = $env:SystemDrive.Substring(0, 1)
        $pa = @(Get-CimInstance -Namespace $ns -ClassName MSFT_Partition -ErrorAction Stop | Where-Object { ([string]$_.DriveLetter) -eq $le })[0]
        $pd = @(Get-CimInstance -Namespace $ns -ClassName MSFT_PhysicalDisk -ErrorAction Stop | Where-Object { ([string]$_.DeviceId) -eq ([string]$pa.DiskNumber) })[0]
        if ($pd) { $r.Hdd = ([int]$pd.MediaType -eq 3) }
        else {
            $dk = Get-Partition -DriveLetter $le -ErrorAction Stop | Get-Disk -ErrorAction Stop | Get-PhysicalDisk -ErrorAction Stop
            $r.Hdd = ([string]$dk.MediaType -eq 'HDD')
        }
    } catch { }
    Lap 'Compat: disco HDD o SSD'
    $r
}
$Recall = {
    $r = @{ Recall = $false }
    if ([int](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'CurrentBuildNumber') -ge 26100) {
        try { $r.Recall = [bool](Get-WindowsOptionalFeature -Online -FeatureName Recall -ErrorAction Stop) } catch { }
    }
    Lap 'Compat: Recall'
    $r
}
# Aparatos Bluetooth conectados ahora (mouse, teclado, auriculares, joystick...). En su propio hilo: Get-PnpDevice carga su modulo
$Bluetooth = {
    $i = @{ BtConectado = @() }
    try { $i.BtConectado = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { ($_.InstanceId -match '^(BTHENUM|BTHLE)\\DEV_') -and ($_.Status -eq 'OK') } | ForEach-Object { $_.FriendlyName } | Where-Object { $_ } | Sort-Object -Unique) } catch { }
    Lap 'Compat: bluetooth'
    $i
}
$Juegos = {
    if ($Sync.FuncJuegos) {
        try { . ([scriptblock]::Create($Sync.FuncJuegos)); $Sync.Juegos = @(Juegos-Detectados) } catch { }
    }
    Lap 'Juegos instalados'
    Sumar
}
$Procesador = {
    $clase = ''
    if ($Sync.FuncCpu) {
        try {
            function Log($a, $b) { }
            . ([scriptblock]::Create($Sync.FuncCpu))
            $pl = Afi-Plan
            $clase = [string]$pl.Clase
            $Sync.Cpu = @{ Nombre = $pl.Cpu; Ok = [bool]$pl.Ok; Motivo = [string]$pl.Motivo; Afi = (Afi-Consejo $pl); Gb = (Gb-Consejo $pl) }
        } catch { }
    }
    Lap 'Procesador'
    try { $Sync.Prio = @(Prio-Actuales) } catch { $Sync.Prio = @() }
    Lap 'Prioridad actual'
    try { $Sync.TareaAfi = (Fondo-Corre 'afinidad' 'BrioAfinidad') } catch { $Sync.TareaAfi = $false }
    Lap 'Tarea de afinidad'
    Sumar
    $clase
}
$pool = $null; $hilos = @()
# Espera lo que corre en otro hilo, pero no para siempre: en algunas PCs una consulta a Windows no vuelve nunca
# (la de Recall pasa por DISM y se traba si el mantenimiento de Windows esta trabado) y la carga quedaba clavada en 93 %.
# El tiempo de espera es uno solo para todos los hilos. Al que no llega se lo deja de lado y se sigue con lo demas.
$espera = @{ Resta = [int]$Sync.EsperaMs }
function Esperar($h, [string]$nombre) {
    if (-not $h) { return $null }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $llego = $h.H.AsyncWaitHandle.WaitOne([math]::Max($espera.Resta, 0))
    $espera.Resta -= [int]$sw.ElapsedMilliseconds
    if (-not $llego) { $h.Colgado = $true; [void]$Sync.SinRespuesta.Add($nombre); return $null }
    try { return @($h.PS.EndInvoke($h.H))[-1] } catch { return $null }
}
$Sync.Tiempos = [hashtable]::Synchronized(@{})
$swTotal = [Diagnostics.Stopwatch]::StartNew()
$swM = [Diagnostics.Stopwatch]::StartNew()
try {
    $Sync.Paso = 'Plan de energia'
    $global:XPlan = ''
    try { $global:XPlan = ([regex]::Match((& powercfg.exe /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}').Value).ToLower() } catch { }
    $Sync.Hecho = $Sync.Hecho + 1
    $Sync.Tiempos['Principal: plan de energia'] = $swM.ElapsedMilliseconds; $swM.Restart()
    # Los chequeos que usan las apps instaladas o el procesador esperan a que esten; el resto arranca ya, repartido en 3 hilos
    # Los de la placa de red esperan a lo que ya leyo "datos de la PC"
    $red = @($Lista | Where-Object { $_.Codigo -match 'Leer-Nic|Leer-Dup|Leer-Wifi' })
    $resto = @($Lista | Where-Object { $_.Codigo -notmatch 'Leer-Nic|Leer-Dup|Leer-Wifi' })
    $tarde = @($resto | Where-Object { $_.Codigo -match 'HasAppx|XAppx|Apps-Conteo|XCpuClase' })
    $ya = @($resto | Where-Object { $_.Codigo -notmatch 'HasAppx|XAppx|Apps-Conteo|XCpuClase' })
    $pool = [runspacefactory]::CreateRunspacePool(1, 8)
    $pool.Open()
    $lanzar = {
        param([scriptblock]$cuerpo, $arg)
        $p = [powershell]::Create(); $p.RunspacePool = $pool
        [void]$p.AddScript(($Previo.ToString() + "`n" + $cuerpo.ToString())).AddArgument($Funcs).AddArgument($Sync).AddArgument($global:XPlan)
        if ($null -ne $arg) { [void]$p.AddArgument($arg) }
        @{ PS = $p; H = $p.BeginInvoke() }
    }
    # El scriptblock de cada hilo recibe sus cosas despues de $Funcs, $Sync y $Plan
    $cuerpoChk = [scriptblock]::Create("param(`$Funcs, `$Sync, `$Plan, `$Items)`n" + ($Previo.ToString() -replace '(?s)^\s*param\([^)]*\)', '') + "`n" + ($Chequear.ToString() -replace '(?s)^\s*param\([^)]*\)', ''))
    $hCompat = & $lanzar $Compat $null
    # Lo que ya no respondio en una lectura anterior no se vuelve a pedir (cada vez habria que esperarlo de nuevo)
    $hDisco = $null; $hRecall = $null
    if ($Sync.Saltar -contains 'Disco') { [void]$Sync.SinRespuesta.Add('Disco') } else { $hDisco = & $lanzar $Disco $null }
    if ($Sync.Saltar -contains 'Recall') { [void]$Sync.SinRespuesta.Add('Recall') } else { $hRecall = & $lanzar $Recall $null }
    $hBt = & $lanzar $Bluetooth $null
    $hJuegos = & $lanzar $Juegos $null
    $hCpu = & $lanzar $Procesador $null
    $hChk = @()
    $n = 3
    for ($k = 0; $k -lt $n; $k++) {
        $parte = @(for ($j = $k; $j -lt $ya.Count; $j += $n) { $ya[$j] })
        if ($parte.Count -eq 0) { continue }
        $p = [powershell]::Create(); $p.RunspacePool = $pool
        [void]$p.AddScript($cuerpoChk.ToString()).AddArgument($Funcs).AddArgument($Sync).AddArgument($global:XPlan).AddArgument($parte)
        $hChk += @{ PS = $p; H = $p.BeginInvoke() }
    }
    $hilos = @($hCompat, $hDisco, $hRecall, $hBt, $hJuegos, $hCpu) + $hChk
    # Mientras tanto, en este hilo: las apps instaladas (lo mas lento en muchas PCs)
    $global:XAppx = @()
    $global:XAppxFijas = @()
    $global:XAppxPend = @()
    try {
        $pkx = @(Get-AppxPackage -AllUsers -ErrorAction Stop)
        $global:XAppxPend = @($pkx | Where-Object { Appx-PendienteQuitar $_ } | ForEach-Object { $_.Name })
        $global:XAppx = @($pkx | ForEach-Object { $_.Name })
        $global:XAppxFijas = @($pkx | Where-Object { $_.NonRemovable } | ForEach-Object { $_.Name })
    } catch { }
    $Sync.Tiempos['Principal: apps instaladas (Get-AppxPackage)'] = $swM.ElapsedMilliseconds; $swM.Restart()
    [Threading.Monitor]::Enter($Sync.Lock); try { $Sync.Hecho = $Sync.Hecho + 1 } finally { [Threading.Monitor]::Exit($Sync.Lock) }
    $global:XCpuClase = ''
    $global:XCpuClase = [string](Esperar $hCpu 'Procesador')
    $Sync.Tiempos['Principal: esperar al procesador'] = $swM.ElapsedMilliseconds; $swM.Restart()
    function Sumar { [Threading.Monitor]::Enter($Sync.Lock); try { $Sync.Hecho = $Sync.Hecho + 1 } finally { [Threading.Monitor]::Exit($Sync.Lock) } }
    $r1 = & $Chequear $tarde
    foreach ($c in $r1.Keys) { $res[$c] = $r1[$c] }
    $Sync.Tiempos['Principal: chequeos que usan las apps'] = $swM.ElapsedMilliseconds; $swM.Restart()
    foreach ($h in $hChk) {
        $r2 = Esperar $h 'Chequeos'
        if ($r2 -is [hashtable]) { foreach ($c in $r2.Keys) { $res[$c] = $r2[$c] } }
    }
    $Sync.Tiempos['Principal: esperar los otros chequeos'] = $swM.ElapsedMilliseconds; $swM.Restart()
    $null = Esperar $hJuegos 'Juegos instalados'
    $Sync.Tiempos['Principal: esperar los juegos'] = $swM.ElapsedMilliseconds; $swM.Restart()
    $Sync.Paso = 'Si tu Windows es original'
    $i = Esperar $hCompat 'Datos de la PC'
    $xd = Esperar $hDisco 'Disco'
    $xr = Esperar $hRecall 'Recall'
    $xb = Esperar $hBt 'Bluetooth'
    if ($i -is [hashtable]) {
        $i.BtConectado = @()
        foreach ($x in $xd, $xr, $xb) { if ($x -is [hashtable]) { foreach ($c in $x.Keys) { $i[$c] = $x[$c] } } }
        # Sin respuesta no es lo mismo que "no tiene Recall"
        $i.RecallSinDato = (-not ($xr -is [hashtable]))
        $Sync.Info = $i
    }
    $Sync.Tiempos['Principal: esperar datos de la PC'] = $swM.ElapsedMilliseconds; $swM.Restart()
    # Si los datos de la PC no llegaron, lo de la placa de red tambien se colgaria: queda sin leer
    if (($red.Count -gt 0) -and (-not $hCompat.Colgado)) {
        if (($i -is [hashtable]) -and $i.ContainsKey('NicRaw')) { $global:XNic = $i.NicRaw; $global:XNicLeido = $true }
        if (($i -is [hashtable]) -and $i.ContainsKey('DupRaw')) { $global:XDup = @($i.DupRaw); $global:XDupLeido = $true }
        if (($i -is [hashtable]) -and $i.ContainsKey('WifiRaw')) { $global:XWifi = $i.WifiRaw; $global:XWifiLeido = $true }
        $r3 = & $Chequear $red
        foreach ($c in $r3.Keys) { $res[$c] = $r3[$c] }
        $Sync.Tiempos['Principal: chequeos de la placa de red'] = $swM.ElapsedMilliseconds; $swM.Restart()
    }
    $Sync.Paso = 'Ultimos detalles'
} finally {
    # Lo que ya se habia chequeado en un hilo que no termino
    try { foreach ($c in @($Sync.Parcial.Keys)) { if (-not $res.ContainsKey($c)) { $res[$c] = $Sync.Parcial[$c] } } } catch { }
    try { foreach ($c in @($Sync.EnCurso.Keys)) { [void]$Sync.SinRespuesta.Add($c) } } catch { }
    # Dispose y Close esperan a que el hilo termine: a uno colgado solo se le pide que corte, sin esperarlo
    $colgado = $false
    foreach ($h in $hilos) {
        if (-not $h) { continue }
        try { if ($h.H.IsCompleted) { $h.PS.Dispose() } else { $colgado = $true; [void]$h.PS.BeginStop($null, $null) } } catch { }
    }
    if ($pool) { try { if ($colgado) { [void]$pool.BeginClose($null, $null) } else { $pool.Close(); $pool.Dispose() } } catch { } }
    try {
        $lin = @('Lectura de Windows: ' + $swTotal.ElapsedMilliseconds + ' ms en total (' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ')', '')
        if ($Sync.SinRespuesta.Count -gt 0) { $lin += @(('Sin respuesta: ' + (@($Sync.SinRespuesta) -join ', ')), '') }
        $lin += @($Sync.Tiempos.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { ('{0,7} ms  {1}' -f $_.Value, $_.Key) })
        [IO.File]::WriteAllLines((Join-Path $env:ProgramData 'Brio\tiempos_lectura.txt'), [string[]]$lin)
    } catch { }
    $Sync.Resultados = $res
    $Sync.Listo = $true
}
'@

# ------------------------------------------------------------
# Ventana
# ------------------------------------------------------------
$XamlTexto = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Br&#237;o" Width="1080" Height="740" MinWidth="420" MinHeight="320"
        WindowStartupLocation="CenterScreen" Background="#14161B" FontFamily="Segoe UI" RenderOptions.ClearTypeHint="Enabled">
  <Window.Resources>
    <Style x:Key="Nav" TargetType="Button">
      <Setter Property="Foreground" Value="#C9CDD4"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Padding" Value="16,10"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Margin" Value="0,0,0,6"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="g" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8"/>
              <!-- Rayita celeste a la izquierda: la pagina en la que estas -->
              <Border x:Name="marca" Width="3" Height="18" CornerRadius="1.5" Background="#60A5FA" HorizontalAlignment="Left" VerticalAlignment="Center" Opacity="0"/>
              <!-- Brillo que aparece suave al pasar el mouse -->
              <Border x:Name="luz" Background="#14FFFFFF" CornerRadius="8" Opacity="0"/>
              <!-- Relleno blanco que se abre desde el centro al tocar (como en Android) -->
              <Border x:Name="onda" Background="White" CornerRadius="6" Opacity="0" RenderTransformOrigin="0.5,0.5" IsHitTestVisible="False">
                <Border.RenderTransform><ScaleTransform ScaleX="0.3" ScaleY="0.3"/></Border.RenderTransform>
              </Border>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Left" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="Tag" Value="sel"><Setter TargetName="marca" Property="Opacity" Value="1"/></Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="luz" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.15"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="luz" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.25"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="0.97" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="0.97" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="Opacity" From="0" To="0.22" Duration="0:0:0.1"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" From="0.3" To="1" Duration="0:0:0.3"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" From="0.3" To="1" Duration="0:0:0.3"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="0:0:0.15"/>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="0:0:0.15"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.45"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Accion" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="Background" Value="#2E2E34"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Margin" Value="8,0,0,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <!-- Estilo Windows 11: esquinas de 6, borde fino claro arriba, sombra suave; se agranda la sombra al pasar el mouse y se achica un poco al tocar -->
            <Grid x:Name="g" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="6">
                <Border.Effect><DropShadowEffect BlurRadius="8" ShadowDepth="2" Direction="270" Opacity="0.35" Color="#000000"/></Border.Effect>
              </Border>
              <Border CornerRadius="6" BorderThickness="1">
                <Border.BorderBrush>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                    <GradientStop Color="#30FFFFFF" Offset="0"/>
                    <GradientStop Color="#0AFFFFFF" Offset="1"/>
                  </LinearGradientBrush>
                </Border.BorderBrush>
              </Border>
              <Border x:Name="luz" Background="White" CornerRadius="6" Opacity="0"/>
              <!-- Relleno blanco que se abre desde el centro al tocar (como en Android) -->
              <Border x:Name="onda" Background="White" CornerRadius="6" Opacity="0" RenderTransformOrigin="0.5,0.5" IsHitTestVisible="False">
                <Border.RenderTransform><ScaleTransform ScaleX="0.3" ScaleY="0.3"/></Border.RenderTransform>
              </Border>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="luz" Storyboard.TargetProperty="Opacity" To="0.08" Duration="0:0:0.15"/>
                  <DoubleAnimation Storyboard.TargetName="b" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.BlurRadius)" To="16" Duration="0:0:0.15"/>
                  <DoubleAnimation Storyboard.TargetName="b" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.ShadowDepth)" To="4" Duration="0:0:0.15"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="luz" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.25"/>
                  <DoubleAnimation Storyboard.TargetName="b" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.BlurRadius)" To="8" Duration="0:0:0.25"/>
                  <DoubleAnimation Storyboard.TargetName="b" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.ShadowDepth)" To="2" Duration="0:0:0.25"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="0.95" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="0.95" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="Opacity" From="0" To="0.22" Duration="0:0:0.1"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" From="0.3" To="1" Duration="0:0:0.3"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" From="0.3" To="1" Duration="0:0:0.3"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="0:0:0.18"/>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="0:0:0.18"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.45"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Cartel celeste de actualizacion -->
    <Style x:Key="Amarillo" TargetType="Button">
      <Setter Property="Padding" Value="16,12"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="g" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border x:Name="b" Background="#60A5FA" CornerRadius="10" Padding="{TemplateBinding Padding}">
                <ContentPresenter HorizontalAlignment="Stretch" VerticalAlignment="Center"/>
              </Border>
              <!-- Relleno blanco que se abre desde el centro al tocar (como en Android) -->
              <Border x:Name="onda" Background="White" CornerRadius="10" Opacity="0" RenderTransformOrigin="0.5,0.5" IsHitTestVisible="False">
                <Border.RenderTransform><ScaleTransform ScaleX="0.3" ScaleY="0.3"/></Border.RenderTransform>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="0.97" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="0.97" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="Opacity" From="0" To="0.22" Duration="0:0:0.1"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" From="0.3" To="1" Duration="0:0:0.3"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" From="0.3" To="1" Duration="0:0:0.3"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="0:0:0.15"/>
                  <DoubleAnimation Storyboard.TargetName="g" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="0:0:0.15"/>
                  <DoubleAnimation Storyboard.TargetName="onda" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.45"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#B5E3FF"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.5"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <!-- Marco = lugar real de la ventana. Raiz = todo el contenido, que se achica con zoom si la ventana queda chica -->
  <Border x:Name="Marco">
  <Grid x:Name="Raiz">
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="268"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>

    <!-- Barra de la izquierda: panel flotante con bordes redondos -->
    <Border x:Name="Barra" Grid.Column="0" Background="#111318" BorderBrush="#1E2129" BorderThickness="1" CornerRadius="8" Margin="12,12,0,12" Padding="14,16">
      <Border.RenderTransform><TranslateTransform/></Border.RenderTransform>
      <DockPanel LastChildFill="False">
        <StackPanel DockPanel.Dock="Top">
          <!-- Logo (el icono de la app) y el nombre -->
          <DockPanel Margin="6,2,0,22">
            <Image x:Name="Logo" DockPanel.Dock="Left" Width="40" Height="40" Margin="0,0,12,0" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality"/>
            <StackPanel VerticalAlignment="Center">
              <TextBlock Foreground="#FFFFFF" FontSize="21" FontWeight="Bold"><Run Text="Br&#237;o"/></TextBlock>
              <TextBlock Text="Optimizador para Windows" Foreground="#9AA6C4" FontSize="11.5" Margin="0,0,0,0"/>
            </StackPanel>
          </DockPanel>
          <!-- Inicio: la bienvenida, para volver cuando quieras -->
          <Button x:Name="NavInicio" Style="{StaticResource Nav}">
            <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE80F;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Inicio" VerticalAlignment="Center"/></StackPanel>
          </Button>
          <!-- A la derecha: cuantas opciones tiene la pagina (lo calcula Actualizar-Insignias) -->
          <Grid>
            <Button x:Name="NavPerfiles" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE77B;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Perfiles" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <Border x:Name="InsPerfiles" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" Visibility="Collapsed">
              <TextBlock x:Name="InsPerfilesTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
          <!-- A la derecha: cuantas opciones tiene la pagina (lo calcula Actualizar-Insignias) -->
          <Grid>
            <Button x:Name="NavDebloat" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE72E;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Debloat y privacidad" VerticalAlignment="Center"/><Border x:Name="VieDebloat" Visibility="Collapsed" Width="19" Height="19" CornerRadius="9.5" Background="#3A3320" BorderBrush="#E5B567" BorderThickness="1.5" Margin="9,0,0,0" VerticalAlignment="Center" Cursor="Hand"><TextBlock Text="!" Foreground="#E5B567" FontSize="12" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,-1,0,0"/></Border></StackPanel>
            </Button>
            <Border x:Name="InsDebloat" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" Visibility="Collapsed">
              <TextBlock x:Name="InsDebloatTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
          <!-- A la derecha: cuantas opciones tiene la pagina (lo calcula Actualizar-Insignias) -->
          <Grid>
            <Button x:Name="NavGaming" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7FC;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Zona gamer" VerticalAlignment="Center"/><Border x:Name="VieGaming" Visibility="Collapsed" Width="19" Height="19" CornerRadius="9.5" Background="#3A3320" BorderBrush="#E5B567" BorderThickness="1.5" Margin="9,0,0,0" VerticalAlignment="Center" Cursor="Hand"><TextBlock Text="!" Foreground="#E5B567" FontSize="12" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,-1,0,0"/></Border></StackPanel>
            </Button>
            <Border x:Name="InsGaming" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" Visibility="Collapsed">
              <TextBlock x:Name="InsGamingTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
          <!-- A la derecha: cuantas opciones tiene la pagina (lo calcula Actualizar-Insignias) -->
          <Grid>
            <Button x:Name="NavLimpieza" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE74D;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Limpiar cache" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <Border x:Name="InsLimpieza" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" Visibility="Collapsed">
              <TextBlock x:Name="InsLimpiezaTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
          <!-- A la derecha: cuantas opciones tiene la pagina (lo calcula Actualizar-Insignias) -->
          <Grid>
            <Button x:Name="NavHerr" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE90F;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Herramientas" VerticalAlignment="Center"/><Border x:Name="VieHerr" Visibility="Collapsed" Width="19" Height="19" CornerRadius="9.5" Background="#3B2414" BorderBrush="#FB923C" BorderThickness="1.5" Margin="9,0,0,0" VerticalAlignment="Center" Cursor="Hand"><TextBlock Text="&#xE81C;" FontFamily="Segoe MDL2 Assets" Foreground="#FB923C" FontSize="10" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border></StackPanel>
            </Button>
            <Border x:Name="InsHerr" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" Visibility="Collapsed">
              <TextBlock x:Name="InsHerrTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
          <!-- Apps recomendadas: programas gratis que se descargan de su pagina oficial -->
          <TextBlock Text="EXTRAS" Foreground="#7D8590" FontSize="11" FontWeight="SemiBold" Margin="16,14,0,8"/>
          <Grid>
            <Button x:Name="NavApps" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7B8;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Apps recomendadas" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <Border x:Name="InsApps" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" Visibility="Collapsed">
              <TextBlock x:Name="InsAppsTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
          <!-- Configs: configs de juegos y apps que se bajan de GitHub -->
          <Grid>
            <Button x:Name="NavAdicional" Style="{StaticResource Nav}">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Configs recomendadas" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <!-- A la derecha: cuantas configs hay subidas (no aparece si no hay ninguna) -->
            <Border x:Name="CfgInsignia" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,6" MinWidth="26" Height="20" CornerRadius="10" Padding="7,0"
                    Background="#26262C" BorderThickness="0" IsHitTestVisible="False" RenderTransformOrigin="0.5,0.5">
              <Border.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Border.RenderTransform>
              <TextBlock x:Name="CfgInsigniaTxt" Text="0" Foreground="#9AA0A6" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </Grid>
        </StackPanel>
        <StackPanel DockPanel.Dock="Bottom">
          <Border Height="1" Background="#1E2129" Margin="6,0,6,12"/>
          <Button x:Name="BtnRefrescar" Style="{StaticResource Nav}" FontSize="13" Padding="16,8" Margin="0,0,0,2" Foreground="#9AA0A6">
            <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE72C;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Volver a leer los ajustes" VerticalAlignment="Center"/></StackPanel>
          </Button>
          <Button x:Name="BtnLogs" Style="{StaticResource Nav}" FontSize="13" Padding="16,8" Margin="0,0,0,2" Foreground="#9AA0A6">
            <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="15" VerticalAlignment="Center" Margin="0,0,12,0"/><TextBlock Text="Abrir carpeta de logs" VerticalAlignment="Center"/></StackPanel>
          </Button>
        </StackPanel>
      </DockPanel>
    </Border>

    <Grid x:Name="Contenido" Grid.Column="1" Margin="28,22,28,18">
      <Grid.RenderTransform><TranslateTransform/></Grid.RenderTransform>
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <StackPanel Grid.Row="0" Margin="0,0,0,14">
        <Button x:Name="BtnUpdBarra" Style="{StaticResource Amarillo}" Padding="14,9" Margin="0,0,0,14" Visibility="Collapsed">
          <DockPanel>
            <TextBlock Text="&#x26A0;" DockPanel.Dock="Left" FontSize="18" Foreground="#0B1B33" VerticalAlignment="Center" Margin="0,0,10,0"/>
            <TextBlock x:Name="UpdBarraTexto" Foreground="#0B1B33" FontSize="13" FontWeight="SemiBold" TextWrapping="Wrap" VerticalAlignment="Center"/>
          </DockPanel>
        </Button>
        <!-- Aviso de Windows no original o modificado (Tiny11, AtlasOS, ReviOS...) -->
        <Border x:Name="OrigBarra" Background="#3A1F1F" BorderBrush="#F28B82" BorderThickness="1" CornerRadius="10" Padding="14,10" Margin="0,0,0,14" Visibility="Collapsed">
          <DockPanel>
            <TextBlock Text="&#x26A0;" DockPanel.Dock="Left" FontSize="18" Foreground="#F28B82" VerticalAlignment="Top" Margin="0,0,10,0"/>
            <StackPanel>
              <TextBlock Text="Esta PC no parece tener un Windows original o estandar" Foreground="#F28B82" FontSize="13.5" FontWeight="SemiBold" TextWrapping="Wrap"/>
              <TextBlock x:Name="OrigTexto" Foreground="#E8C4C0" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
            </StackPanel>
          </DockPanel>
        </Border>
        <!-- Arriba a la derecha: tema, idioma y redes en botones chicos (antes estaban abajo en el menu y lo llenaban) -->
        <DockPanel>
        <StackPanel x:Name="BarraArriba" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Top" Margin="16,4,0,0">
          <Button x:Name="BtnTema" Style="{StaticResource Nav}" FontSize="12.5" Padding="11,6" Margin="0,0,6,0" Foreground="#C9CDD4" Background="#1E2129" BorderBrush="#2B2B31" BorderThickness="1">
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="&#xE706;" FontFamily="Segoe MDL2 Assets" FontSize="13" VerticalAlignment="Center" Margin="0,0,7,0"/>
              <TextBlock x:Name="TemaTxt" VerticalAlignment="Center"/>
            </StackPanel>
          </Button>
          <Button x:Name="BtnIdioma" Style="{StaticResource Nav}" FontSize="12.5" Padding="11,6" Margin="0,0,6,0" Foreground="#C9CDD4" Background="#1E2129" BorderBrush="#2B2B31" BorderThickness="1">
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="&#xE774;" FontFamily="Segoe MDL2 Assets" FontSize="13" VerticalAlignment="Center" Margin="0,0,7,0"/>
              <TextBlock x:Name="IdiomaTxt" VerticalAlignment="Center"/>
            </StackPanel>
          </Button>
          <!-- Redes en celeste, sobre un fondo celeste muy suave -->
          <Button x:Name="BtnRedes" Style="{StaticResource Nav}" FontSize="12.5" Padding="11,6" Margin="0" Foreground="#60A5FB" FontWeight="SemiBold" Background="#18243A" BorderThickness="0">
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="&#xEB51;" FontFamily="Segoe MDL2 Assets" FontSize="13" VerticalAlignment="Center" Margin="0,0,7,0"/>
              <TextBlock Text="Mis redes" VerticalAlignment="Center"/>
            </StackPanel>
          </Button>
        </StackPanel>
        <!-- Titulo de la pagina con el icono de la categoria (sin recuadro: va directo sobre el fondo) -->
        <Border x:Name="TituloCaja" CornerRadius="8" BorderThickness="0" Background="Transparent" Padding="2,2,2,2" RenderTransformOrigin="0.5,0.5">
          <Border.RenderTransform><TranslateTransform X="0" Y="0"/></Border.RenderTransform>
          <DockPanel>
            <Border DockPanel.Dock="Left" Width="46" Height="46" CornerRadius="12" Background="#60A5FA" Margin="0,0,16,0" VerticalAlignment="Center">
              <Border.Effect><DropShadowEffect BlurRadius="18" ShadowDepth="0" Opacity="0.35" Color="#60A5FA"/></Border.Effect>
              <TextBlock x:Name="TituloIcono" FontFamily="Segoe MDL2 Assets" FontSize="20" Foreground="#0B1B33" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <StackPanel VerticalAlignment="Center">
              <TextBlock x:Name="Titulo" Foreground="#FFFFFF" FontSize="24" FontWeight="SemiBold"/>
              <TextBlock x:Name="Descripcion" Foreground="#A9B0BD" FontSize="13" TextWrapping="Wrap" Margin="0,3,0,0"/>
            </StackPanel>
          </DockPanel>
        </Border>
        </DockPanel>
        <!-- Barra de busqueda: en Debloat y Gaming busca en las dos; en Apps y Configs, solo en esa seccion -->
        <Border x:Name="BuscarCaja" Background="#2B2B31" BorderBrush="#3B3B43" BorderThickness="1" CornerRadius="10" Height="34" Margin="0,12,0,0" Padding="12,0" Cursor="IBeam" Visibility="Collapsed">
          <DockPanel>
            <TextBlock x:Name="BuscarLupa" Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="#FFFFFF" Opacity="0.5" VerticalAlignment="Center" Margin="0,0,10,0" DockPanel.Dock="Left"/>
            <TextBlock x:Name="BuscarBorrar" Text="&#xE711;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#9AA0A6" VerticalAlignment="Center" Margin="10,0,0,0" DockPanel.Dock="Right" Cursor="Hand" Visibility="Collapsed"/>
            <Grid>
              <TextBlock x:Name="BuscarPista" Text="Barra de busqueda" Foreground="#FFFFFF" Opacity="0.5" FontSize="13" Margin="2,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
              <TextBox x:Name="Buscar" Background="Transparent" BorderThickness="0" Foreground="#FFFFFF" CaretBrush="#FFFFFF" FontSize="13" Padding="0" VerticalAlignment="Center" FocusVisualStyle="{x:Null}"/>
            </Grid>
          </DockPanel>
        </Border>
        <TextBlock x:Name="BuscarInfo" Foreground="#9AA0A6" FontSize="12" TextWrapping="Wrap" Margin="4,6,0,0" Visibility="Collapsed"/>
      </StackPanel>
      <ScrollViewer x:Name="Scroll" Grid.Row="1" VerticalScrollBarVisibility="Auto" Padding="0,0,8,0"/>
      <StackPanel Grid.Row="2" Margin="0,14,0,0">
        <TextBlock x:Name="Estado" Foreground="#9AA0A6" FontSize="12.5" TextWrapping="Wrap"/>
        <WrapPanel HorizontalAlignment="Right" Margin="0,8,0,0">
          <Button x:Name="BtnSeguras" Style="{StaticResource Accion}" Background="#2E8B57" Content="Marcar solo seguras"/>
          <Button x:Name="BtnTodo" Style="{StaticResource Accion}" Content="Marcar todo"/>
          <Button x:Name="BtnNada" Style="{StaticResource Accion}" Content="Desmarcar todo"/>
          <Button x:Name="BtnRestablecer" Style="{StaticResource Accion}" Background="#7A3326" Content="Restablecer seleccionadas" Visibility="Collapsed"/>
          <Button x:Name="BtnAplicar" Style="{StaticResource Accion}" Background="#60A5FA" Foreground="#0B1B33" Content="Aplicar seleccionadas" Visibility="Collapsed"/>
        </WrapPanel>
      </StackPanel>
    </Grid>

    <!-- Pantalla de carga: tapa todo mientras lee Windows o aplica cambios -->
    <Grid x:Name="Carga" Grid.ColumnSpan="2" Background="#14161B" Panel.ZIndex="10">
      <!-- Resplandor celeste suave detras de la tarjeta -->
      <Ellipse Width="620" Height="420" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False" Opacity="0.55">
        <Ellipse.Fill>
          <RadialGradientBrush>
            <GradientStop Color="#3360A5FA" Offset="0"/>
            <GradientStop Color="#0060A5FA" Offset="1"/>
          </RadialGradientBrush>
        </Ellipse.Fill>
      </Ellipse>
      <!-- Tarjeta de vidrio oscuro con el logo, un aro que gira y la barra de progreso -->
      <Border x:Name="CargaCaja" VerticalAlignment="Center" HorizontalAlignment="Center" CornerRadius="24" BorderThickness="1" Padding="36,30,36,28" RenderTransformOrigin="0.5,0.5" Opacity="0">
        <Border.RenderTransform><ScaleTransform ScaleX="0.6" ScaleY="0.6"/></Border.RenderTransform>
        <Border.BorderBrush>
          <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
            <GradientStop Color="#8060A5FA" Offset="0"/>
            <GradientStop Color="#1060A5FA" Offset="0.55"/>
            <GradientStop Color="#3060A5FA" Offset="1"/>
          </LinearGradientBrush>
        </Border.BorderBrush>
        <Border.Background>
          <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
            <GradientStop Color="#26262C" Offset="0"/>
            <GradientStop Color="#1E2129" Offset="1"/>
          </LinearGradientBrush>
        </Border.Background>
        <Border.Effect><DropShadowEffect BlurRadius="50" ShadowDepth="0" Opacity="0.6" Color="#000000"/></Border.Effect>
      <StackPanel Width="440">
        <!-- Logo con un aro celeste que gira alrededor -->
        <Grid Width="92" Height="92" HorizontalAlignment="Center" Margin="0,0,0,14">
          <Ellipse Stroke="#303037" StrokeThickness="3"/>
          <Ellipse StrokeThickness="3" StrokeDashArray="9 22" StrokeDashCap="Round" RenderTransformOrigin="0.5,0.5">
            <Ellipse.Stroke>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                <GradientStop Color="#60A5FA" Offset="0"/>
                <GradientStop Color="#38BDF8" Offset="1"/>
              </LinearGradientBrush>
            </Ellipse.Stroke>
            <Ellipse.RenderTransform><RotateTransform Angle="0"/></Ellipse.RenderTransform>
            <Ellipse.Triggers>
              <EventTrigger RoutedEvent="FrameworkElement.Loaded">
                <BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:2.4" RepeatBehavior="Forever"/>
                </Storyboard></BeginStoryboard>
              </EventTrigger>
            </Ellipse.Triggers>
          </Ellipse>
          <Image x:Name="CargaLogo" Width="58" Height="58" HorizontalAlignment="Center" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality">
            <Image.Effect><DropShadowEffect BlurRadius="22" ShadowDepth="0" Opacity="0.55" Color="#60A5FA"/></Image.Effect>
          </Image>
        </Grid>
        <TextBlock x:Name="CargaMarca" Foreground="#FFFFFF" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center"><Run Text="Br&#237;o"/></TextBlock>
        <StackPanel x:Name="CargaSplash" Orientation="Horizontal" HorizontalAlignment="Center" Margin="18,8,0,0" Visibility="Collapsed">
          <TextBlock x:Name="CargaSplashTxt" Text="Cargando" Foreground="#7D8590" FontSize="14"/>
          <TextBlock x:Name="CargaSplashPts" Foreground="#7D8590" FontSize="14" Width="18"/>
        </StackPanel>
        <Grid x:Name="CargaSplashZona" Width="240" Height="5" Margin="0,12,0,0" Visibility="Collapsed">
          <Border Background="#303037" CornerRadius="2.5"/>
          <Border x:Name="CargaSplashBarra" HorizontalAlignment="Left" Width="0" CornerRadius="2.5">
            <Border.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                <GradientStop Color="#60A5FA" Offset="0"/>
                <GradientStop Color="#38BDF8" Offset="1"/>
              </LinearGradientBrush>
            </Border.Background>
          </Border>
        </Grid>
        <TextBlock x:Name="CargaTitulo" Text="Leyendo como esta tu Windows" Foreground="#C3C8D0" FontSize="15" HorizontalAlignment="Center" Margin="0,10,0,0"/>
        <Grid x:Name="CargaZona" Margin="0,22,0,0" Height="6">
          <Border Background="#303037" CornerRadius="3"/>
          <Border x:Name="CargaBarra" HorizontalAlignment="Left" Width="0" CornerRadius="3">
            <Border.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                <GradientStop Color="#60A5FA" Offset="0"/>
                <GradientStop Color="#38BDF8" Offset="1"/>
              </LinearGradientBrush>
            </Border.Background>
            <Border.Effect><DropShadowEffect BlurRadius="10" ShadowDepth="0" Opacity="0.6" Color="#60A5FA"/></Border.Effect>
          </Border>
        </Grid>
        <DockPanel x:Name="CargaInfo" Margin="0,10,0,0">
          <TextBlock x:Name="CargaPct" DockPanel.Dock="Right" Foreground="#9AA0A6" FontSize="12.5" Text="0%" Margin="12,0,0,0"/>
          <TextBlock x:Name="CargaDetalle" Foreground="#7D8590" FontSize="12.5" TextTrimming="CharacterEllipsis"/>
        </DockPanel>
        <!-- Prueba de DNS: cada DNS con su tiempo, mientras se aplica esa opcion -->
        <Border x:Name="CargaDns" Margin="0,18,0,0" Padding="16,12" CornerRadius="10" Background="#2B2B31" Visibility="Collapsed">
          <StackPanel>
            <TextBlock x:Name="CargaDnsTitulo" Foreground="#C3C8D0" FontSize="13" FontWeight="SemiBold" Text="Probando los DNS desde tu conexion"/>
            <StackPanel x:Name="CargaDnsLista" Margin="0,6,0,0"/>
          </StackPanel>
        </Border>
        <!-- Aparece al abrir la app si hay una version nueva en GitHub -->
        <StackPanel x:Name="UpdCarga" Margin="0,24,0,0" Visibility="Collapsed">
          <Button x:Name="BtnUpd" Style="{StaticResource Amarillo}">
            <DockPanel>
              <TextBlock Text="&#x26A0;" DockPanel.Dock="Left" FontSize="28" Foreground="#0B1B33" VerticalAlignment="Center" Margin="0,0,14,0"/>
              <StackPanel VerticalAlignment="Center">
                <TextBlock x:Name="UpdTitulo" FontSize="15" FontWeight="SemiBold" Foreground="#0B1B33" TextWrapping="Wrap"/>
                <TextBlock x:Name="UpdTexto" FontSize="12.5" Foreground="#1C4257" TextWrapping="Wrap" Margin="0,4,0,0"/>
              </StackPanel>
            </DockPanel>
          </Button>
          <Button x:Name="BtnUpdNo" Style="{StaticResource Nav}" HorizontalAlignment="Center" Margin="0,12,0,0" Foreground="#9AA0A6" FontSize="13" Content="No, seguir con esta version"/>
          <Button x:Name="BtnUpdGit" Style="{StaticResource Nav}" HorizontalAlignment="Center" Margin="0,2,0,0" Foreground="#60A5FB" FontSize="13" Content="Bajarla a mano desde las Releases de GitHub"/>
        </StackPanel>
      </StackPanel>
      </Border>
    </Grid>

    <!-- Numero de version arriba a la derecha: siempre a la vista, incluso sobre la pantalla de carga. En rojo si esta desactualizada. -->
    <TextBlock x:Name="VersionTxt" Grid.ColumnSpan="2" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,4,12,0"
               Panel.ZIndex="20" FontSize="12" FontWeight="SemiBold" Foreground="#5C6370" IsHitTestVisible="False"/>
  </Grid>
  </Border>
</Window>
'@
# Los textos fijos de la ventana tambien pasan por el idioma elegido
if ($script:Trad) {
    $XamlTexto = [regex]::Replace($XamlTexto, '(?<=\s(?:Text|Content)=")[^"&]*[A-Za-z][^"&]*(?=")', [Text.RegularExpressions.MatchEvaluator] { param($m) [Security.SecurityElement]::Escape((Traducir $m.Value)) })
}
$XamlTexto = Tema-Texto $XamlTexto
[xml]$xaml = $XamlTexto

# Identidad propia para la barra de tareas: sin esto Windows junta la ventana con PowerShell y muestra su icono.
# Tiene que ir antes de crear la ventana.
try {
    Add-Type -Namespace XucaWin -Name Barra -MemberDefinition @'
[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr LoadImage(IntPtr hi, string n, uint t, int cx, int cy, uint f);
[DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
[DllImport("user32.dll", EntryPoint = "SetClassLongPtrW")] static extern IntPtr SetClassLongPtr64(IntPtr h, int i, IntPtr v);
[DllImport("user32.dll", EntryPoint = "SetClassLongW")] static extern int SetClassLong32(IntPtr h, int i, int v);
public static void IconoClase(IntPtr h, IntPtr grande, IntPtr chico) {
    if (IntPtr.Size == 8) { if (grande != IntPtr.Zero) SetClassLongPtr64(h, -14, grande); if (chico != IntPtr.Zero) SetClassLongPtr64(h, -34, chico); }
    else { if (grande != IntPtr.Zero) SetClassLong32(h, -14, grande.ToInt32()); if (chico != IntPtr.Zero) SetClassLong32(h, -34, chico.ToInt32()); }
}
'@
    [void][XucaWin.Barra]::SetCurrentProcessExplicitAppUserModelID('011Xuca.Brio')
} catch { }

Marca-Inicio 'opciones leidas'
$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
Marca-Inicio 'ventana cargada'

# Estilos para todas las ventanas (la principal y los carteles): casillas con tilde moderno y barra de desplazamiento fina
$EstilosXaml = @'
<ResourceDictionary xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
                    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
  <Style TargetType="CheckBox">
    <Setter Property="Cursor" Value="Hand"/>
    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
    <Setter Property="Template">
      <Setter.Value>
        <ControlTemplate TargetType="CheckBox">
          <Grid Background="Transparent">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <Grid x:Name="caja" Width="18" Height="18" VerticalAlignment="{TemplateBinding VerticalContentAlignment}" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border x:Name="fondo" CornerRadius="5" Background="#14161B" BorderBrush="#5C6370" BorderThickness="1.5"/>
              <Border x:Name="lleno" CornerRadius="5" Opacity="0">
                <Border.Background>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                    <GradientStop Color="#60A5FA" Offset="0"/>
                    <GradientStop Color="#60A5FA" Offset="1"/>
                  </LinearGradientBrush>
                </Border.Background>
              </Border>
              <!-- El tilde se "dibuja" solo cuando marcas -->
              <Path x:Name="tilde" Data="M 4.5,9.3 L 7.6,12.4 L 13.5,5.9" Stroke="#0B1B33" StrokeThickness="2"
                    StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"
                    StrokeDashArray="7 9" StrokeDashOffset="8" Opacity="0"/>
            </Grid>
            <ContentPresenter Grid.Column="1" Margin="8,0,0,0" VerticalAlignment="{TemplateBinding VerticalContentAlignment}" RecognizesAccessKey="False"/>
          </Grid>
          <ControlTemplate.Triggers>
            <Trigger Property="IsChecked" Value="True">
              <Setter TargetName="lleno" Property="Opacity" Value="1"/>
              <Setter TargetName="tilde" Property="StrokeDashOffset" Value="0"/>
              <Setter TargetName="tilde" Property="Opacity" Value="1"/>
              <Trigger.EnterActions><BeginStoryboard><Storyboard>
                <DoubleAnimation Storyboard.TargetName="lleno" Storyboard.TargetProperty="Opacity" From="0" To="1" Duration="0:0:0.15"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="StrokeDashOffset" From="8" To="0" BeginTime="0:0:0.05" Duration="0:0:0.22"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                <DoubleAnimation Storyboard.TargetName="caja" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" From="0.8" To="1" Duration="0:0:0.25"><DoubleAnimation.EasingFunction><BackEase EasingMode="EaseOut" Amplitude="0.5"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                <DoubleAnimation Storyboard.TargetName="caja" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" From="0.8" To="1" Duration="0:0:0.25"><DoubleAnimation.EasingFunction><BackEase EasingMode="EaseOut" Amplitude="0.5"/></DoubleAnimation.EasingFunction></DoubleAnimation>
              </Storyboard></BeginStoryboard></Trigger.EnterActions>
              <Trigger.ExitActions><BeginStoryboard><Storyboard>
                <DoubleAnimation Storyboard.TargetName="lleno" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.15"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="StrokeDashOffset" To="8" Duration="0:0:0.1"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="Opacity" To="0" BeginTime="0:0:0.1" Duration="0:0:0"/>
              </Storyboard></BeginStoryboard></Trigger.ExitActions>
            </Trigger>
            <Trigger Property="IsMouseOver" Value="True">
              <Setter TargetName="fondo" Property="BorderBrush" Value="#60A5FA"/>
            </Trigger>
            <Trigger Property="IsPressed" Value="True">
              <Setter TargetName="fondo" Property="Background" Value="#303037"/>
            </Trigger>
            <Trigger Property="IsEnabled" Value="False">
              <Setter Property="Opacity" Value="0.45"/>
            </Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value>
    </Setter>
  </Style>

  <!-- Interruptor de las tarjetas de opciones: el titulo a la izquierda y el interruptor a la derecha -->
  <!-- Casilla de las tarjetas: un cuadrado redondeado que se llena de celeste con un tilde (marcada = se aplica al tocar Aplicar) -->
  <Style x:Key="Interruptor" TargetType="CheckBox">
    <Setter Property="Cursor" Value="Hand"/>
    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
    <Setter Property="Template">
      <Setter.Value>
        <ControlTemplate TargetType="CheckBox">
          <Grid Background="Transparent">
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <ContentPresenter Margin="0,0,12,0" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            <Grid x:Name="sw" Grid.Column="1" Width="24" Height="24" VerticalAlignment="Top">
              <Border x:Name="pista" CornerRadius="7" Background="#26262C" BorderBrush="#5A5A63" BorderThickness="1.5"/>
              <Border x:Name="lleno" CornerRadius="7" Opacity="0">
                <Border.Background>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                    <GradientStop Color="#60A5FA" Offset="0"/>
                    <GradientStop Color="#38BDF8" Offset="1"/>
                  </LinearGradientBrush>
                </Border.Background>
                <Border.Effect><DropShadowEffect BlurRadius="12" ShadowDepth="0" Opacity="0.5" Color="#60A5FA"/></Border.Effect>
              </Border>
              <Path x:Name="tilde" Data="M 6.5,12.5 L 10.5,16.5 L 17.5,8.5" Stroke="#0B1B33" StrokeThickness="2.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Opacity="0" RenderTransformOrigin="0.5,0.5">
                <Path.RenderTransform><ScaleTransform ScaleX="0.5" ScaleY="0.5"/></Path.RenderTransform>
              </Path>
            </Grid>
          </Grid>
          <ControlTemplate.Triggers>
            <Trigger Property="IsChecked" Value="True">
              <Trigger.EnterActions><BeginStoryboard><Storyboard>
                <DoubleAnimation Storyboard.TargetName="lleno" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.15"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.12"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="0:0:0.22"><DoubleAnimation.EasingFunction><BackEase EasingMode="EaseOut" Amplitude="0.5"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="0:0:0.22"><DoubleAnimation.EasingFunction><BackEase EasingMode="EaseOut" Amplitude="0.5"/></DoubleAnimation.EasingFunction></DoubleAnimation>
              </Storyboard></BeginStoryboard></Trigger.EnterActions>
              <Trigger.ExitActions><BeginStoryboard><Storyboard>
                <DoubleAnimation Storyboard.TargetName="lleno" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.15"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.1"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="0.5" Duration="0:0:0.15"/>
                <DoubleAnimation Storyboard.TargetName="tilde" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="0.5" Duration="0:0:0.15"/>
              </Storyboard></BeginStoryboard></Trigger.ExitActions>
              <Setter TargetName="pista" Property="BorderBrush" Value="#00000000"/>
            </Trigger>
            <Trigger Property="IsMouseOver" Value="True">
              <Setter TargetName="pista" Property="BorderBrush" Value="#60A5FA"/>
            </Trigger>
            <Trigger Property="IsEnabled" Value="False">
              <Setter Property="Opacity" Value="0.45"/>
            </Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value>
    </Setter>
  </Style>
  <!-- Boton que parece un enlace (Ver detalles) -->
  <Style x:Key="Enlace" TargetType="Button">
    <Setter Property="Cursor" Value="Hand"/>
    <Setter Property="Foreground" Value="#60A5FB"/>
    <Setter Property="FontSize" Value="12"/>
    <Setter Property="FontWeight" Value="SemiBold"/>
    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
    <Setter Property="Template">
      <Setter.Value>
        <ControlTemplate TargetType="Button">
          <Border x:Name="b" Background="Transparent" CornerRadius="6" Padding="6,2">
            <ContentPresenter VerticalAlignment="Center"/>
          </Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#14FFFFFF"/></Trigger>
            <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="Background" Value="#14FFFFFF"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value>
    </Setter>
  </Style>

  <Style x:Key="BarraVacia" TargetType="RepeatButton">
    <Setter Property="Focusable" Value="False"/>
    <Setter Property="IsTabStop" Value="False"/>
    <Setter Property="Template">
      <Setter.Value>
        <ControlTemplate TargetType="RepeatButton"><Border Background="Transparent"/></ControlTemplate>
      </Setter.Value>
    </Setter>
  </Style>
  <Style x:Key="BarraThumb" TargetType="Thumb">
    <Setter Property="Template">
      <Setter.Value>
        <ControlTemplate TargetType="Thumb">
          <Border x:Name="t" Background="#46464F" CornerRadius="3" Width="6" HorizontalAlignment="Center"/>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True">
              <Setter TargetName="t" Property="Background" Value="#5C6370"/>
              <Setter TargetName="t" Property="Width" Value="8"/>
              <Setter TargetName="t" Property="CornerRadius" Value="4"/>
            </Trigger>
            <Trigger Property="IsDragging" Value="True">
              <Setter TargetName="t" Property="Background" Value="#60A5FA"/>
              <Setter TargetName="t" Property="Width" Value="8"/>
              <Setter TargetName="t" Property="CornerRadius" Value="4"/>
            </Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value>
    </Setter>
  </Style>
  <!-- Barra de desplazamiento vertical: fina, redondeada y oscura (sin flechas) -->
  <Style TargetType="ScrollBar">
    <Style.Triggers>
      <Trigger Property="Orientation" Value="Vertical">
        <Setter Property="Width" Value="10"/>
        <Setter Property="MinWidth" Value="10"/>
        <Setter Property="Template">
          <Setter.Value>
            <ControlTemplate TargetType="ScrollBar">
              <Grid Background="Transparent">
                <Track x:Name="PART_Track" IsDirectionReversed="True">
                  <Track.DecreaseRepeatButton><RepeatButton Command="ScrollBar.PageUpCommand" Style="{StaticResource BarraVacia}"/></Track.DecreaseRepeatButton>
                  <Track.IncreaseRepeatButton><RepeatButton Command="ScrollBar.PageDownCommand" Style="{StaticResource BarraVacia}"/></Track.IncreaseRepeatButton>
                  <Track.Thumb><Thumb Style="{StaticResource BarraThumb}"/></Track.Thumb>
                </Track>
              </Grid>
            </ControlTemplate>
          </Setter.Value>
        </Setter>
      </Trigger>
    </Style.Triggers>
  </Style>
</ResourceDictionary>
'@
function Nuevos-Estilos { return [Windows.Markup.XamlReader]::Parse((Tema-Texto $EstilosXaml)) }
$win.Resources.MergedDictionaries.Add((Nuevos-Estilos))

# Icono propio (Brio.ico, al lado de la app) en la ventana, la barra de tareas y el acceso directo del escritorio.
# Si falta el archivo (por ejemplo, una version vieja que todavia no lo bajo) se usa el del Administrador de tareas.
$IconoArchivo = Join-Path $Root 'Brio.ico'
$IconoExe = Join-Path $env:SystemRoot 'System32\Taskmgr.exe'
$quiero = $null
if (Test-Path -LiteralPath $IconoArchivo) {
    # Se lee a memoria: abierto por Uri, WPF deja el .ico bloqueado y el actualizador no lo puede reemplazar
    try { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create((New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($IconoArchivo))), [Windows.Media.Imaging.BitmapCreateOptions]::None, [Windows.Media.Imaging.BitmapCacheOption]::OnLoad) } catch { }
    $quiero = $IconoArchivo + ',0'
} elseif (Test-Path -LiteralPath $IconoExe) {
    try {
        Add-Type -AssemblyName System.Drawing
        $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($IconoExe)
        $win.Icon = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ico.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
    } catch { }
    $quiero = $IconoExe + ',0'
}
# La barra de tareas le pide el icono a la ventana; si la app esta ocupada en ese momento (por ejemplo, armandose al abrir)
# no contesta a tiempo y Windows pone el icono generico. Con el icono tambien en la clase de la ventana, la barra lo lee
# sin tener que preguntarle. LoadImage lee el .ico y lo suelta: no lo deja bloqueado para el actualizador.
$script:IconoClase = @([IntPtr]::Zero, [IntPtr]::Zero)
try {
    if (Test-Path -LiteralPath $IconoArchivo) {
        $script:IconoClase = @(
            [XucaWin.Barra]::LoadImage([IntPtr]::Zero, $IconoArchivo, 1, [XucaWin.Barra]::GetSystemMetrics(11), [XucaWin.Barra]::GetSystemMetrics(12), 0x10),
            [XucaWin.Barra]::LoadImage([IntPtr]::Zero, $IconoArchivo, 1, [XucaWin.Barra]::GetSystemMetrics(49), [XucaWin.Barra]::GetSystemMetrics(50), 0x10))
    } elseif ($ico) { $script:IconoClase = @($ico.Handle, $ico.Handle) }
} catch { }
$win.Add_SourceInitialized({ try { [XucaWin.Barra]::IconoClase((New-Object Windows.Interop.WindowInteropHelper($win)).Handle, $script:IconoClase[0], $script:IconoClase[1]) } catch { } })
# Si el acceso directo del escritorio quedo con otro icono, se le pone el de la app
if ($quiero) {
    try {
        $ws = New-Object -ComObject WScript.Shell
        $lnkNuevo = Join-Path ([Environment]::GetFolderPath('Desktop')) ($NombreApp + '.lnk')
        if (Test-Path -LiteralPath $lnkNuevo) {
            $acc = $ws.CreateShortcut($lnkNuevo)
            if (($acc.TargetPath -like '*Brio.bat') -and ($acc.IconLocation -ne $quiero)) { $acc.IconLocation = $quiero; $acc.Save() }
        }
    } catch { }
}

$ui = @{}
foreach ($n in 'NavPerfiles', 'NavDebloat', 'NavGaming', 'NavLimpieza', 'NavHerr', 'NavApps', 'NavAdicional', 'CfgInsignia', 'CfgInsigniaTxt', 'InsPerfiles', 'InsPerfilesTxt', 'InsDebloat', 'InsDebloatTxt', 'InsGaming', 'InsGamingTxt', 'InsLimpieza', 'InsLimpiezaTxt', 'InsHerr', 'InsHerrTxt', 'InsApps', 'InsAppsTxt', 'VieDebloat', 'VieGaming', 'VieHerr', 'BtnRefrescar', 'BtnLogs', 'BtnRedes', 'Titulo', 'Descripcion', 'TituloCaja', 'TituloIcono', 'Scroll', 'BtnSeguras', 'BtnTodo', 'BtnNada', 'BtnRestablecer', 'BtnAplicar', 'Estado', 'Carga', 'CargaTitulo', 'CargaBarra', 'CargaPct', 'CargaDetalle', 'CargaZona', 'CargaInfo', 'UpdCarga', 'BtnUpd', 'BtnUpdNo', 'BtnUpdGit','UpdTitulo', 'UpdTexto', 'BtnUpdBarra', 'UpdBarraTexto', 'VersionTxt', 'OrigBarra', 'OrigTexto', 'BtnIdioma', 'IdiomaTxt', 'BtnTema', 'TemaTxt', 'Marco', 'Raiz', 'Barra', 'Contenido', 'CargaDns', 'CargaDnsTitulo', 'CargaDnsLista', 'CargaCaja', 'CargaMarca', 'CargaSplash', 'CargaSplashTxt', 'CargaSplashPts', 'CargaSplashZona', 'CargaSplashBarra', 'BuscarCaja', 'BuscarLupa', 'BuscarBorrar', 'BuscarPista', 'Buscar', 'BuscarInfo', 'Logo', 'CargaLogo', 'NavInicio') { $ui[$n] = $win.FindName($n) }
# Logo de arriba a la izquierda: el mismo icono de la app, en el tamano del .ico que mejor se achica a 40 px
try {
    if (Test-Path -LiteralPath $IconoArchivo) {
        $decIco = New-Object Windows.Media.Imaging.IconBitmapDecoder((New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($IconoArchivo))), [Windows.Media.Imaging.BitmapCreateOptions]::None, [Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $frIco = @($decIco.Frames | Where-Object { $_.PixelWidth -ge 80 } | Sort-Object PixelWidth)
        if ($frIco.Count -eq 0) { $frIco = @($decIco.Frames | Sort-Object PixelWidth -Descending) }
        if ($frIco.Count -gt 0) { $ui.Logo.Source = $frIco[0]; $ui.CargaLogo.Source = $frIco[0] }
    }
} catch { }
if (-not $ui.Logo.Source) { $ui.Logo.Visibility = 'Collapsed'; $ui.CargaLogo.Visibility = 'Collapsed' }

# Numero de version (sale del version.txt de tu PC)
function Poner-Version([bool]$vieja, [bool]$distinta) {
    $v = ''
    try { if (Test-Path -LiteralPath $VersionLocal) { $v = (([IO.File]::ReadAllText($VersionLocal) -replace '^\uFEFF', '') -split "`r?`n")[0].Trim() } } catch { }
    if (-not $v) { $v = 'sin version' } elseif ($v -notmatch '^[vV]') { $v = 'v' + $v }
    if ($vieja) { $v += (Con-Enie $(if ($distinta) { ' (distinta)' } else { ' (desactualizada)' })) }
    $ui.VersionTxt.Text = (Con-Enie $v)
    $ui.VersionTxt.Foreground = $(if ($vieja) { (New-Object Windows.Media.BrushConverter).ConvertFromString('#F28B82') } else { (New-Object Windows.Media.BrushConverter).ConvertFromString('#5C6370') })
}
Poner-Version $false

foreach ($b in @($ui.BtnAplicar, $ui.BtnRestablecer)) { [Windows.Controls.ToolTipService]::SetShowOnDisabled($b, $true) }

$bc = New-Object Windows.Media.BrushConverter
function Pincel([string]$hex) { return $script:bc.ConvertFromString((Tema-Hex $hex)) }

# Si un titulo tiene "OP" suelto, va en el color de la app
function Marcar-OP($tb) {
    $txt = [string]$tb.Text
    if ($txt -cnotmatch 'OPtimiz') { return }
    $tb.Inlines.Clear()
    foreach ($pz in ($txt -csplit '(OP)(?=timiz)')) {
        if (-not $pz) { continue }
        $r = [Windows.Documents.Run]::new($pz)
        if ($pz -ceq 'OP') { $r.Foreground = (Pincel '#60A5FB'); $r.FontWeight = 'Bold' }
        $tb.Inlines.Add($r)
    }
}

function Nuevo-Texto([string]$t, [double]$tam, [string]$color, [bool]$negrita) {
    $tb = [Windows.Controls.TextBlock]::new()
    $tb.Text = (Con-Enie $t); $tb.FontSize = $tam; $tb.Foreground = $script:bc.ConvertFromString((Tema-Letra $color)); $tb.TextWrapping = 'Wrap'
    if ($negrita) { $tb.FontWeight = 'SemiBold' }
    Marcar-OP $tb
    return $tb
}

function Agregar-Linea($tb, [string]$etiqueta, [string]$color, [string]$texto) {
    if (-not $texto) { return }
    if ($tb.Inlines.Count -gt 0) { $tb.Inlines.Add(([Windows.Documents.LineBreak]::new())) }
    $r1 = [Windows.Documents.Run]::new((Con-Enie $etiqueta)); $r1.Foreground = $script:bc.ConvertFromString((Tema-Letra $color)); $r1.FontWeight = 'SemiBold'
    $r2 = [Windows.Documents.Run]::new((Con-Enie $texto))
    $tb.Inlines.Add($r1); $tb.Inlines.Add($r2)
}

# Animaciones suaves (arrancan rapido y frenan al final)
$script:Suave = New-Object Windows.Media.Animation.CubicEase
$script:Suave.EasingMode = 'EaseOut'
function Animar($obj, $prop, [double]$a, [int]$ms) {
    $an = [Windows.Media.Animation.DoubleAnimation]::new($a, [Windows.Duration]::new([TimeSpan]::FromMilliseconds($ms)))
    $an.EasingFunction = $script:Suave
    $obj.BeginAnimation($prop, $an)
}
# $st = ScaleTransform; si $desde es negativo arranca desde donde esta
function Escalar($st, [double]$desde, [double]$hasta, [int]$ms) {
    foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $an = [Windows.Media.Animation.DoubleAnimation]::new($hasta, [Windows.Duration]::new([TimeSpan]::FromMilliseconds($ms)))
        if ($desde -ge 0) { $an.From = $desde }
        $an.EasingFunction = $script:Suave
        $st.BeginAnimation($pr, $an)
    }
}

# Los eventos que se repiten en cada tarjeta y caja se arman una sola vez y se reusan: convertir un bloque en evento
# cada vez tardaba un cuarto de ms, y con unas 150 tarjetas de varios eventos cada una demoraba la apertura de la app
$script:HCajaEntra = [Windows.Input.MouseEventHandler]{ Caja-Mouse $this $true }
$script:HCajaSale = [Windows.Input.MouseEventHandler]{ Caja-Mouse $this $false }
function Nueva-Caja {
    $card = [Windows.Controls.Border]::new()
    $card.CornerRadius = 8; $card.Background = (Pincel '#2B2B31'); $card.Padding = '16,12'; $card.Margin = '0,0,0,10'
    # Borde invisible que se prende en celeste al pasar el mouse
    $card.BorderThickness = 1
    $card.BorderBrush = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb(0, 0x9A, 0xD7, 0xFF))
    $card.Tag = @{ Color = [Windows.Media.Color]::FromRgb(0x9A, 0xD7, 0xFF); Reposo = 0; Encima = 150 }
    # Escala (para el mouse) y desplazamiento (para cuando se despliega la pagina)
    $card.RenderTransformOrigin = '0.5,0.5'
    $tg = [Windows.Media.TransformGroup]::new()
    $tg.Children.Add(([Windows.Media.ScaleTransform]::new(1, 1)))
    $tg.Children.Add(([Windows.Media.TranslateTransform]::new(0, 0)))
    $card.RenderTransform = $tg
    $card.Add_MouseEnter($script:HCajaEntra)
    $card.Add_MouseLeave($script:HCajaSale)
    return $card
}

# Borde de color fijo (mas fuerte al pasar el mouse)
function Caja-Borde($c, [string]$hex) {
    $col = Color-Tema($hex)
    # Se cambia el color sin perder lo demas que guarda la caja (por ejemplo su casilla)
    if ($c.Tag -is [hashtable]) { $c.Tag.Color = $col; $c.Tag.Reposo = 120; $c.Tag.Encima = 255 }
    else { $c.Tag = @{ Color = $col; Reposo = 120; Encima = 255 } }
    $c.BorderThickness = 1
    $c.BorderBrush = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb(120, $col.R, $col.G, $col.B))
}

function Caja-Mouse($c, [bool]$encima) {
    if ($encima -and ($c.Opacity -lt 0.99)) { return }
    $ms = $(if ($encima) { 160 } else { 240 })
    # Las no compatibles no se agrandan: solo se les prende el borde rojo
    $bloq = ($c.Tag -is [hashtable]) -and $c.Tag.Bloq
    if (-not $bloq) {
        $f = 1 + [math]::Min(0.012, 8 / [math]::Max([double]$c.ActualWidth, 1))
        Escalar $c.RenderTransform.Children[0] -1 $(if ($encima) { $f } else { 1.0 }) $ms
    }
    if ($c.Tag -is [hashtable]) {
        $b = $c.Tag.Color
        $col = [Windows.Media.Color]::FromArgb($(if ($encima) { $c.Tag.Encima } else { $c.Tag.Reposo }), $b.R, $b.G, $b.B)
        $ca = [Windows.Media.Animation.ColorAnimation]::new($col, [Windows.Duration]::new([TimeSpan]::FromMilliseconds($ms)))
        $c.BorderBrush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $ca)
    }
}

# Al cambiar de pagina, las cajas aparecen una atras de otra bajando un poco (como si se desplegara el menu)
function Desplegar($panel) {
    $i = 0
    foreach ($h in @($panel.Children)) {
        if ($h.Visibility -ne 'Visible') { continue }
        $tt = $null
        if ($h.RenderTransform -is [Windows.Media.TransformGroup]) { $tt = $h.RenderTransform.Children[1] }
        elseif ($h.RenderTransform -is [Windows.Media.TranslateTransform]) { $tt = $h.RenderTransform }
        else { $tt = New-Object Windows.Media.TranslateTransform; $h.RenderTransform = $tt }
        $espera = [TimeSpan]::FromMilliseconds([math]::Min($i, 14) * 30)
        $fin = $espera + [TimeSpan]::FromMilliseconds(280)
        # Opacidad: queda en 0 hasta su turno y sube hasta la que tiene (las grises siguen grises)
        $op = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $op.FillBehavior = 'Stop'
        [void]$op.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)))
        [void]$op.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($espera)))
        [void]$op.KeyFrames.Add([Windows.Media.Animation.EasingDoubleKeyFrame]::new([double]$h.GetAnimationBaseValue([Windows.UIElement]::OpacityProperty), [Windows.Media.Animation.KeyTime]::FromTimeSpan($fin), $script:Suave))
        $h.BeginAnimation([Windows.UIElement]::OpacityProperty, $op)
        $y = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $y.FillBehavior = 'Stop'
        [void]$y.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(-18.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)))
        [void]$y.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(-18.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($espera)))
        [void]$y.KeyFrames.Add([Windows.Media.Animation.EasingDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($fin), $script:Suave))
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $y)
        $i++
    }
}

function Nuevo-Boton([string]$texto, [string]$color) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.FindResource('Accion'); $b.Content = (Con-Enie $texto); $b.Margin = '0,10,8,0'
    if ($color) { $b.Background = (Pincel $color) }
    if (($color -eq '#60A5FA') -or ($color -eq $ColorDrv) -or ($color -eq $ColorViejo)) { $b.Foreground = (Pincel '#0B1B33') }   # texto oscuro sobre el celeste
    return $b
}

# ------------------------------------------------------------
# Ventanitas propias (oscuras, sin el marco de Windows)
# ------------------------------------------------------------
# ------------------------------------------------------------
# Scroll suave con la rueda del mouse: en vez de saltar de golpe, la pagina se desliza hasta donde tiene que llegar.
# Se mueve un poquito en cada cuadro que dibuja la pantalla (60, 144, 240 Hz...), asi se ve fluido.
# ------------------------------------------------------------
$script:Suaves = New-Object 'System.Collections.Generic.Dictionary[object,object]'   # ScrollViewer -> @{ Pos; Dest }
$script:SuaveRender = $false
$script:SuaveUlt = [DateTime]::UtcNow
$script:SuavePaso = [EventHandler] {
    $ahora = [DateTime]::UtcNow
    $dt = [math]::Min(0.05, ($ahora - $script:SuaveUlt).TotalSeconds)
    $script:SuaveUlt = $ahora
    # Cuanto se acerca en este cuadro (igual a cualquier Hz): mas chico = mas suave y mas lento
    $k = 1 - [math]::Exp(-$dt / 0.07)
    foreach ($sv in @($script:Suaves.Keys)) {
        $m = $script:Suaves[$sv]
        $dest = [math]::Max(0, [math]::Min($sv.ScrollableHeight, $m.Dest))
        if ((-not $sv.IsVisible) -or ([math]::Abs($dest - $m.Pos) -lt 0.5)) { $sv.ScrollToVerticalOffset($dest); [void]$script:Suaves.Remove($sv); continue }
        $m.Pos = $m.Pos + ($dest - $m.Pos) * $k
        $sv.ScrollToVerticalOffset($m.Pos)
    }
    if ($script:Suaves.Count -eq 0) { [Windows.Media.CompositionTarget]::remove_Rendering($script:SuavePaso); $script:SuaveRender = $false }
}
# Corta el deslizamiento (por ejemplo, al cambiar de pagina, que vuelve arriba de golpe)
function Frenar-Scroll($sv) { if ($sv -and $script:Suaves.ContainsKey($sv)) { [void]$script:Suaves.Remove($sv) } }
function Scroll-Suave([Windows.Controls.ScrollViewer]$sv) {
    $sv.Add_PreviewMouseWheel({
        param($o, $e)
        if ($e.Handled) { return }
        if (([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -ne 0) { return }
        # Si la rueda esta sobre otra lista con su propia barra (dentro de esta), se mueve esa
        $d = $e.OriginalSource -as [Windows.DependencyObject]
        while ($d -and (-not [object]::ReferenceEquals($d, $o))) {
            if (($d -is [Windows.Controls.ScrollViewer]) -and ($d.ScrollableHeight -gt 0)) { return }
            $d = $(if ($d -is [Windows.Media.Visual]) { [Windows.Media.VisualTreeHelper]::GetParent($d) } else { [Windows.LogicalTreeHelper]::GetParent($d) })
        }
        if ($o.ScrollableHeight -le 0) { return }
        $e.Handled = $true
        # Lo mismo que se movia antes por cada "clic" de la rueda, un poco mas largo
        $paso = [math]::Max(1, [Windows.SystemParameters]::WheelScrollLines) * 20 * ($e.Delta / 120.0)
        if ($script:Suaves.ContainsKey($o)) { $m = $script:Suaves[$o] }
        else { $m = @{ Pos = $o.VerticalOffset; Dest = $o.VerticalOffset }; $script:Suaves[$o] = $m }
        $m.Dest = [math]::Max(0, [math]::Min($o.ScrollableHeight, $m.Dest - $paso))
        if (-not $script:SuaveRender) {
            $script:SuaveRender = $true
            $script:SuaveUlt = [DateTime]::UtcNow
            [Windows.Media.CompositionTarget]::add_Rendering($script:SuavePaso)
        }
    })
}

function Nuevo-Dialogo([double]$ancho) {
    $w = New-Object Windows.Window
    $w.Width = $ancho; $w.SizeToContent = 'Height'; $w.ResizeMode = 'NoResize'
    $w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.Background = [Windows.Media.Brushes]::Transparent
    $w.WindowStartupLocation = 'CenterOwner'; $w.Owner = $win; $w.FontFamily = 'Segoe UI'; $w.ShowInTaskbar = $false
    $w.Resources.MergedDictionaries.Add((Nuevos-Estilos))
    $borde = New-Object Windows.Controls.Border
    $borde.CornerRadius = 16; $borde.BorderThickness = 1.5
    $fondo = New-Object Windows.Media.LinearGradientBrush (Color-Tema('#2B2B31')), (Color-Tema('#26262C')), 45
    $borde.Background = $fondo
    $linea = New-Object Windows.Media.LinearGradientBrush (Color-Tema('#9960A5FA')), (Color-Tema('#9960A5FA')), 45
    $borde.BorderBrush = $linea
    $borde.Padding = '24,20,24,18'; $borde.Margin = 12
    $sombra = New-Object Windows.Media.Effects.DropShadowEffect
    $sombra.BlurRadius = 22; $sombra.ShadowDepth = 0; $sombra.Opacity = 0.6
    $borde.Effect = $sombra
    $w.Content = $borde
    # Se abre creciendo con un pequeno rebote y se cierra achicandose (como en Android)
    $borde.RenderTransformOrigin = '0.5,0.5'
    $borde.RenderTransform = New-Object Windows.Media.ScaleTransform 0.9, 0.9
    $borde.Opacity = 0
    $w.Tag = @{ Listo = $false; Saliendo = $false; Res = $null }
    $w.Add_Loaded({ Dialogo-Entrar $this })
    $w.Add_Closing({ param($s, $e) Dialogo-Salir $s $e })
    # Se arrastra tocando cualquier parte vacia
    $borde.Add_MouseLeftButtonDown({ try { [Windows.Window]::GetWindow($this).DragMove() } catch { } })
    return $w
}

function Dialogo-Entrar($w) {
    $b = $w.Content
    $a = [Windows.Media.Animation.DoubleAnimation]::new(0, 1, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(180)))
    $a.EasingFunction = $script:Suave
    $b.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    $be = New-Object Windows.Media.Animation.BackEase
    $be.EasingMode = 'EaseOut'; $be.Amplitude = 0.35
    foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $sa = [Windows.Media.Animation.DoubleAnimation]::new(0.9, 1, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(300)))
        $sa.EasingFunction = $be
        $b.RenderTransform.BeginAnimation($pr, $sa)
    }
}
# Al cerrar: se frena el cierre, se achica y se desvanece, y recien ahi se cierra con la misma respuesta
function Dialogo-Salir($w, $e) {
    if ($w.Tag.Listo) { return }
    $e.Cancel = $true
    if ($w.Tag.Saliendo) { return }
    $w.Tag.Saliendo = $true
    $w.Tag.Res = $w.DialogResult
    $b = $w.Content
    $ce = New-Object Windows.Media.Animation.CubicEase
    $ce.EasingMode = 'EaseIn'
    foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $sa = [Windows.Media.Animation.DoubleAnimation]::new(0.94, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(140)))
        $sa.EasingFunction = $ce
        $b.RenderTransform.BeginAnimation($pr, $sa)
    }
    $a = [Windows.Media.Animation.DoubleAnimation]::new(0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(140)))
    $a.EasingFunction = $ce
    $fin = {
        $w.Tag.Listo = $true
        if ($null -ne $w.Tag.Res) { $w.DialogResult = $w.Tag.Res } else { $w.Close() }
    }.GetNewClosure()
    $a.Add_Completed($fin)
    $b.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
}

function Fila-Botones($izq, $der) {
    $fila = New-Object Windows.Controls.DockPanel
    $fila.Margin = '0,14,0,0'; $fila.LastChildFill = $false
    $pd = New-Object Windows.Controls.StackPanel; $pd.Orientation = 'Horizontal'
    [Windows.Controls.DockPanel]::SetDock($pd, 'Right')
    foreach ($b in $der) { $b.Margin = '8,0,0,0'; $pd.Children.Add($b) | Out-Null }
    $fila.Children.Add($pd) | Out-Null
    $pi = New-Object Windows.Controls.StackPanel; $pi.Orientation = 'Horizontal'
    [Windows.Controls.DockPanel]::SetDock($pi, 'Left')
    foreach ($b in $izq) { $b.Margin = '0,0,8,0'; $pi.Children.Add($b) | Out-Null }
    $fila.Children.Add($pi) | Out-Null
    return $fila
}

# Circulito de color con un icono, que entra con un rebote (lo usan los carteles)
function Icono-Dialogo([int]$icono, [string]$color, [double]$tam) {
    $col = Color-Tema($color)
    $b = New-Object Windows.Controls.Border
    $b.Width = $tam; $b.Height = $tam; $b.CornerRadius = $tam / 2; $b.VerticalAlignment = 'Top'
    $b.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(48, $col.R, $col.G, $col.B))
    $b.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(110, $col.R, $col.G, $col.B))
    $b.BorderThickness = 1.5
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = [string][char]$icono; $t.FontFamily = 'Segoe MDL2 Assets'; $t.FontSize = [math]::Round($tam * 0.42)
    $t.Foreground = (Pincel $color); $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'
    $b.Child = $t
    $b.RenderTransformOrigin = '0.5,0.5'
    $st = New-Object Windows.Media.ScaleTransform 1, 1
    $b.RenderTransform = $st
    $re = New-Object Windows.Media.Animation.BackEase
    $re.EasingMode = 'EaseOut'; $re.Amplitude = 0.6
    foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $an = [Windows.Media.Animation.DoubleAnimation]::new(0.3, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(480)))
        $an.BeginTime = [TimeSpan]::FromMilliseconds(90); $an.EasingFunction = $re
        $st.BeginAnimation($pr, $an)
    }
    return $b
}

# Que icono y color lleva cada cartel, segun el boton principal o el titulo
function Tipo-Dialogo([string]$titulo, [string]$colorSi, [bool]$pregunta) {
    if ($colorSi -eq '#B3412F') { return @(0xE7BA, '#F28B82') }
    if ($titulo -like 'Primero instala*') { return @(0xE896, $ColorDrv) }
    if ($titulo -match '(?i)^no se pudo|error|fallo') { return @(0xE783, '#F28B82') }
    if ($titulo -match '(?i)listo|terminad|descargad|aplicad') { return @(0xE73E, '#81C995') }
    if ($Aviso -and $titulo.StartsWith($Aviso)) { return @(0xE7BA, '#E5B567') }
    if ($pregunta) { return @(0xE897, '#60A5FA') }
    return @(0xE946, '#60A5FA')
}

# Pregunta Si/No. Devuelve $true si tocas el boton principal. Sin $textoNo es solo un aviso con un boton.
function Confirmar([string]$titulo, [string]$mensaje, [string]$textoSi, [string]$colorSi, [string]$textoNo, [string]$textoMedio, [bool]$enterCancela = $false) {
    if (-not $textoSi) { $textoSi = 'Seguir' }
    if (-not $colorSi) { $colorSi = '#60A5FA' }
    $w = Nuevo-Dialogo 480
    $sp = New-Object Windows.Controls.StackPanel
    $tipo = Tipo-Dialogo $titulo $colorSi ([bool]$textoNo)
    $cab = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $cab.ColumnDefinitions.Add($c0); $cab.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $ic = Icono-Dialogo $tipo[0] $tipo[1] 42
    $ic.Margin = '0,0,14,0'
    $cab.Children.Add($ic) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $tx.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($tx, 1)
    $tx.Children.Add((Nuevo-Texto ($titulo -replace ('^' + [regex]::Escape($Aviso) + '\s*'), '') 17 '#FFFFFF' $true)) | Out-Null
    $m = Nuevo-Texto $mensaje 13 '#C3C8D0' $false
    $m.Margin = '0,6,0,0'; $m.LineHeight = 20
    $tx.Children.Add($m) | Out-Null
    $cab.Children.Add($tx) | Out-Null
    $sp.Children.Add($cab) | Out-Null
    $bSi = Nuevo-Boton $textoSi $colorSi; $bSi.IsDefault = $true
    $bSi.Add_Click({ $script:Res3 = 'aplicar'; [Windows.Window]::GetWindow($this).DialogResult = $true })
    $der = @()
    if ($textoNo) { $bNo = Nuevo-Boton $textoNo; $bNo.IsCancel = $true; $der += $bNo } else { $bSi.IsCancel = $true }
    # Tercer boton (entre Cancelar y el principal): lo usa Confirmar-Tres. El predeterminado (Enter) pasa a ser el del medio, que es el seguro.
    if ($textoMedio) {
        $bMe = Nuevo-Boton $textoMedio; $bMe.IsDefault = $true; $bSi.IsDefault = $false
        $bMe.Add_Click({ $script:Res3 = 'menos'; [Windows.Window]::GetWindow($this).DialogResult = $true })
        $der += $bMe
    }
    if ($enterCancela -and $textoNo) { $bNo.IsDefault = $true; $bSi.IsDefault = $false }
    $der += $bSi
    $sp.Children.Add((Fila-Botones @() $der)) | Out-Null
    $w.Content.Child = $sp
    return ($w.ShowDialog() -eq $true)
}
# Cartel de 3 botones. Devuelve 'cancelar' (Esc o la X: no se aplica nada), 'menos' (todo menos lo del cartel) o 'aplicar' (todo, con lo del cartel).
function Confirmar-Tres([string]$titulo, [string]$mensaje, [string]$textoSi = 'Aplicar', [string]$colorSi = '#60A5FA', [string]$textoMedio = 'Todo menos esto') {
    $script:Res3 = 'cancelar'
    # Sin "Todo menos esto" Enter cancela: antes Enter era ese boton, que con solo esto marcado no aplicaba nada
    [void](Confirmar $titulo $mensaje $textoSi $colorSi 'Cancelar' $textoMedio (-not $textoMedio))
    return $script:Res3
}
$TxtTres = 'Cancelar no aplica nada y vuelve a la pantalla. "Todo menos esto" aplica todo lo demas y desmarca solo estos ajustes. "Aplicar" los aplica junto con el resto.'
$TxtDos = 'Cancelar no aplica nada y vuelve a la pantalla. "Aplicar" lo aplica.'
# Si lo marcado en toda la pantalla es solo lo del cartel, "Todo menos esto" no deja nada para aplicar: sobra el boton
function Unico-Aviso([string[]]$claves) {
    if ($claves.Count -eq 0) { return $false }
    $n = 0
    foreach ($p in 'Debloat', 'Gaming') { foreach ($cb in $Casillas[$p].Values) { if ($cb.IsChecked) { $n++ } } }
    return ($n -le $claves.Count)
}
# Pregunta con 3 botones por un grupo de opciones ('Pagina|id'). Devuelve 'salir' (Cancelar: no se aplica nada), 'menos' (ya desmarco esas) o 'aplicar'.
function Preguntar-Tres([string]$titulo, [string]$q, [string[]]$claves, [string]$perfil, [string]$colorSi = '#B3412F') {
    if (Unico-Aviso $claves) { $r = Confirmar-Tres $titulo ($q + "`n`n" + (Con-Enie $TxtDos)) 'Aplicar' $colorSi '' }
    else { $r = Confirmar-Tres $titulo ($q + "`n`n" + (Con-Enie $TxtTres)) 'Aplicar' $colorSi }
    if ($r -eq 'cancelar') {
        # Con un perfil de 1 clic las marcas las puso el perfil: Cancelar las saca para no dejar la pantalla con un perfil a medias
        if ($perfil) { foreach ($p in 'Debloat', 'Gaming') { foreach ($cb in $Casillas[$p].Values) { $cb.IsChecked = $false } }; Actualizar-Contador }
        return 'salir'
    }
    if ($r -eq 'menos') {
        foreach ($k in $claves) { $p0, $id0 = $k -split '\|'; $Casillas[$p0][$id0].IsChecked = $false }
        Actualizar-Contador
    }
    return $r
}
function Avisar([string]$titulo, [string]$mensaje) { Confirmar $titulo $mensaje 'Entendido' '#60A5FA' '' | Out-Null }

# Cartel de "Limpieza terminada": tilde verde grande y los GB liberados bien a la vista
function Resultado-Limpieza([string]$liberado, [string]$winOld) {
    $w = Nuevo-Dialogo 400
    $sp = New-Object Windows.Controls.StackPanel
    $ic = Icono-Dialogo 0xE73E '#81C995' 60
    $ic.HorizontalAlignment = 'Center'
    $sp.Children.Add($ic) | Out-Null
    $t = Nuevo-Texto 'Limpieza terminada' 18 '#FFFFFF' $true
    $t.HorizontalAlignment = 'Center'; $t.Margin = '0,12,0,0'
    $sp.Children.Add($t) | Out-Null
    if ($liberado) {
        # Numero grande en degradado verde, con su cajita
        $caja = New-Object Windows.Controls.Border
        $caja.CornerRadius = 14; $caja.Padding = '18,10,18,12'; $caja.Margin = '0,14,0,0'; $caja.HorizontalAlignment = 'Center'
        $caja.Background = (Pincel '#16291F'); $caja.BorderBrush = (Pincel '#2F5A40'); $caja.BorderThickness = 1
        $cs = New-Object Windows.Controls.StackPanel
        $num = New-Object Windows.Controls.TextBlock
        $num.Text = $liberado; $num.FontSize = 34; $num.FontWeight = 'Bold'; $num.HorizontalAlignment = 'Center'
        $num.Foreground = New-Object Windows.Media.LinearGradientBrush (Color-Tema('#81C995')), (Color-Tema('#A8E6BC')), 0
        $cs.Children.Add($num) | Out-Null
        $sub = Nuevo-Texto 'de espacio liberado en tu disco' 12.5 '#9AC7A8' $false
        $sub.HorizontalAlignment = 'Center'
        $cs.Children.Add($sub) | Out-Null
        $caja.Child = $cs
        $sp.Children.Add($caja) | Out-Null
    } else {
        $m = Nuevo-Texto 'La cache quedo limpia.' 13 '#C3C8D0' $false
        $m.HorizontalAlignment = 'Center'; $m.Margin = '0,6,0,0'
        $sp.Children.Add($m) | Out-Null
    }
    if ($winOld) {
        # Windows.old no se dejo borrar: se aviso y la limpieza siguio con lo demas
        $wt = $(if ($winOld -eq 'programado') { 'Windows.old no se pudo borrar ahora (algo lo tenia en uso). Se borra solo la proxima vez que reinicies la PC.' } else { 'Windows.old no se pudo borrar (algo lo tenia en uso o Windows no dio permiso). Proba de nuevo despues de reiniciar la PC.' })
        $wo = Nuevo-Texto $wt 12.5 '#E5B567' $false
        $wo.HorizontalAlignment = 'Center'; $wo.TextAlignment = 'Center'; $wo.Margin = '0,12,0,0'; $wo.MaxWidth = 340
        $sp.Children.Add($wo) | Out-Null
    }
    $n = Nuevo-Texto 'Los detalles quedaron en la carpeta de logs.' 12 '#7D8590' $false
    $n.HorizontalAlignment = 'Center'; $n.Margin = '0,12,0,0'
    $sp.Children.Add($n) | Out-Null
    $b = Nuevo-Boton 'Genial' '#1F8A5B'; $b.IsDefault = $true; $b.IsCancel = $true
    $b.HorizontalAlignment = 'Center'; $b.MinWidth = 140; $b.Margin = '0,16,0,0'
    $b.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $sp.Children.Add($b) | Out-Null
    $w.Content.Child = $sp
    [void]$w.ShowDialog()
}

# Ventana con casillas para elegir juegos o programas, y un campo para agregar otros.
# Devuelve la lista de procesos elegidos ('' si ninguno) o $null si cancelas.
$script:Lst = $null
# Icono real de un paquete de la Store: Square44x44Logo (o Logo) del manifiesto, eligiendo entre las variantes scale-/targetsize-
function Icono-Paquete([string]$loc) {
    if (-not $loc) { return $null }
    try {
        $m = New-Object Xml.XmlDocument; $m.Load((Join-Path $loc 'AppxManifest.xml'))
        $rels = @(@($m.SelectNodes("//*[local-name()='VisualElements']/@Square44x44Logo") | ForEach-Object { $_.Value }) + @($m.SelectNodes("//*[local-name()='Properties']/*[local-name()='Logo']") | ForEach-Object { $_.InnerText }))
        foreach ($rel in $rels) {
            $p = Join-Path $loc ($rel -replace '/', '\'); $dir = Split-Path -Parent $p
            if (-not (Test-Path -LiteralPath $dir)) { continue }
            $b = [IO.Path]::GetFileNameWithoutExtension($p); $ext = [IO.Path]::GetExtension($p)
            $best = $null; $bs = 99999
            foreach ($f in [IO.Directory]::GetFiles($dir, $b + '*' + $ext)) {
                $n = [IO.Path]::GetFileName($f)
                if (($n -notlike ($b + '.*')) -and ($n -ne ($b + $ext))) { continue }
                if ($n -match 'contrast|lightunplated') { continue }
                $sz = 44
                if ($n -match 'targetsize-(\d+)') { $sz = [int]$Matches[1] } elseif ($n -match 'scale-(\d+)') { $sz = 44 * [int]$Matches[1] / 100 }
                $sc = $(if ($sz -ge 40) { $sz } else { 1000 - $sz })
                if ($sc -lt $bs) { $bs = $sc; $best = $f }
            }
            if ($best) { return $best }
        }
    } catch { }
    return $null
}
$script:CacheIconos = @{}
function Cargar-Icono($it) {
    $k = [string]$it.Loc + '|' + [string]$it.Exe
    if ($script:CacheIconos.ContainsKey($k)) { return $script:CacheIconos[$k] }
    $src = $null
    $f = Icono-Paquete ([string]$it.Loc)
    if ($f) { try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.DecodePixelWidth = 44; $bi.UriSource = [Uri]::new($f); $bi.EndInit(); $bi.Freeze(); $src = $bi } catch { $src = $null } }
    if ((-not $src) -and $it.Exe) { $src = Icono-Exe ('"' + $it.Exe + '"') }
    $script:CacheIconos[$k] = $src
    return $src
}
# Pone un icono por turno (prioridad de fondo) para que la ventana abra y se mueva sin trabarse
function Iconos-Siguiente {
    if ((-not $script:IconosPend) -or ($script:IconosPend.Count -eq 0)) { return }
    $ho = $script:IconosPend.Dequeue()
    $src = Cargar-Icono $ho.Tag
    if ($src) { $im = New-Object Windows.Controls.Image; $im.Source = $src; $im.Width = 22; $im.Height = 22; $ho.Child = $im }
    if ($script:IconosPend.Count -gt 0) { $ho.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action] { Iconos-Siguiente }) | Out-Null }
}

function Elegir-Lista([string]$titulo, [string]$mensaje, $items, [string]$ayudaExtra, $defecto, [bool]$sinAgregar = $false, [bool]$columnas = $false) {
    $w = Nuevo-Dialogo 700
    $w.SizeToContent = 'Manual'; $w.Height = 680
    # Modo columnas (lo usa "Apps del Sistema"): ventana grande, 80-90 % del area de trabajo, y la lista en columnas que bajan primero
    $colW = 300; $ncol = 2
    if ($columnas) {
        $wa = $(if ($script:AreaTrabajo) { $script:AreaTrabajo } else { [Windows.SystemParameters]::WorkArea })
        $aw = [math]::Min([math]::Max($wa.Width * 0.86, 720), $wa.Width - 24)
        $ah = [math]::Min([math]::Max($wa.Height * 0.88, 520), $wa.Height - 24)
        $w.Width = $aw; $w.Height = $ah
        $ncol = [int][math]::Max(2, [math]::Min(5, [math]::Floor(($aw - 160) / $colW)))
        $colW = [math]::Floor(($aw - 160) / $ncol)
    }
    $dock = New-Object Windows.Controls.DockPanel
    $cab = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($cab, 'Top')
    $cab.Children.Add((Nuevo-Texto $titulo 17 '#FFFFFF' $true)) | Out-Null
    $msg = Nuevo-Texto $mensaje 12.5 '#C3C8D0' $false
    $msg.Margin = '0,6,0,12'; $msg.LineHeight = 19
    $cab.Children.Add($msg) | Out-Null
    $dock.Children.Add($cab) | Out-Null

    $abajo = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($abajo, 'Bottom')
    $lx = Nuevo-Texto $ayudaExtra 12 '#9AA0A6' $false
    $lx.Margin = '0,12,0,6'
    $abajo.Children.Add($lx) | Out-Null
    $filaAg = New-Object Windows.Controls.DockPanel
    $bAg = Nuevo-Boton 'Agregar'; $bAg.Margin = '8,0,0,0'
    [Windows.Controls.DockPanel]::SetDock($bAg, 'Right')
    $filaAg.Children.Add($bAg) | Out-Null
    $tx = New-Object Windows.Controls.TextBox
    $tx.Padding = '6,6'; $tx.FontSize = 13.5; $tx.VerticalContentAlignment = 'Center'
    $tx.Background = (Pincel '#111318'); $tx.Foreground = (Pincel '#FFFFFF'); $tx.BorderBrush = (Pincel '#46464F'); $tx.CaretBrush = (Pincel '#FFFFFF')
    $filaAg.Children.Add($tx) | Out-Null
    $abajo.Children.Add($filaAg) | Out-Null
    $bTodo = Nuevo-Boton 'Marcar todo'; $bNada = Nuevo-Boton 'Desmarcar todo'; $bDef = Nuevo-Boton 'Lista por defecto'
    $bDef.ToolTip = (Con-Enie 'Vuelve a la lista de fabrica: todos los del catalogo marcados y sin los que agregaste vos.')
    $bc1 = Nuevo-Boton 'Cancelar'; $bc1.IsCancel = $true
    $bok = Nuevo-Boton 'Guardar' '#60A5FA'
    if ($sinAgregar) { $lx.Visibility = 'Collapsed'; $filaAg.Visibility = 'Collapsed'; $bok.Content = (Con-Enie 'Confirmar') }
    if (-not $defecto) { $bDef.Visibility = 'Collapsed' }
    $abajo.Children.Add((Fila-Botones @($bTodo, $bNada, $bDef) @($bc1, $bok))) | Out-Null
    $dock.Children.Add($abajo) | Out-Null

    if ($columnas) { $grilla = New-Object Windows.Controls.StackPanel; $grilla.VerticalAlignment = 'Top' }
    else { $grilla = New-Object Windows.Controls.Primitives.UniformGrid; $grilla.Columns = 2; $grilla.VerticalAlignment = 'Top' }
    $caja = New-Object Windows.Controls.Border
    $caja.CornerRadius = 10; $caja.Background = (Pincel '#14161B'); $caja.Padding = '12,8'
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'; $sv.HorizontalScrollBarVisibility = 'Auto'
    Scroll-Suave $sv
    $sv.Content = $grilla
    $caja.Child = $sv
    $dock.Children.Add($caja) | Out-Null

    $script:Lst = @{ Grilla = $grilla; Texto = $tx; Scroll = $sv; Casillas = (New-Object System.Collections.Generic.List[object]); Defecto = $defecto; Cols = $columnas; ColW = $colW; NCol = $ncol; ItemH = 112; Destino = $null }
    $script:IconosPend = New-Object System.Collections.Queue
    if ($columnas) {
        # Secciones con titulo (fila completa); dentro de cada una, columnas que se llenan de arriba hacia abajo
        $secs = @(@('pend', 'Pendientes (se pueden borrar)', '#81C995'), @('prot', 'Protegidas por Windows (se pueden borrar con cuidado)', '#E5B567'), @('hecha', 'Ya borradas', '#9AA0A6'), @('noinst', 'Ya no estan en tu PC (cuentan en el contador)', '#9AA0A6'), @('seg', 'Seguros de apagar', '#81C995'), @('ext', 'Extremos (se pierde una funcion)', '#E5B567'), @('apag', 'Apagados (marca para volver a prender)', '#9AA0A6'))
        foreach ($sc in $secs) {
            $grp = @($items | Where-Object { $_.Seccion -eq $sc[0] })
            if ($grp.Count -eq 0) { continue }
            Lista-Seccion $sc[1] $grp.Count $sc[2]
            foreach ($it in $grp) { Lista-Agregar $it.Nombre $it.Procs ([bool]$it.Marcado) $it }
        }
    } else { foreach ($it in $items) { Lista-Agregar $it.Nombre $it.Procs ([bool]$it.Marcado) $it } }
    if ($script:IconosPend.Count -gt 0) { $w.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action] { Iconos-Siguiente }) | Out-Null }

    $bAg.Add_Click({ Lista-AgregarTexto })
    $tx.Add_KeyDown({ if ($_.Key -eq 'Return') { Lista-AgregarTexto; $_.Handled = $true } })
    $bTodo.Add_Click({ foreach ($c in $script:Lst.Casillas) { if ($c.IsEnabled -and ($c.Uid -ne 'enc')) { $c.IsChecked = $true } } })
    $bNada.Add_Click({ foreach ($c in $script:Lst.Casillas) { $c.IsChecked = $false } })
    $bDef.Add_Click({ Lista-Defecto })
    $bok.Add_Click({ Lista-AgregarTexto; [Windows.Window]::GetWindow($this).DialogResult = $true })
    $w.Content.Child = $dock
    $ok = $w.ShowDialog()
    $cas = $script:Lst.Casillas
    $script:Lst = $null
    if (-not $ok) { return $null }
    return (@($cas | Where-Object { ($_.IsChecked -eq $true) -and $_.IsEnabled } | ForEach-Object { ([string]$_.Tag) -split ',' }) -join ',')
}

# Titulo de seccion (fila completa) y el panel donde caen sus items: columnas que se llenan de arriba hacia abajo
function Lista-Seccion([string]$titulo, [int]$n, [string]$color) {
    $L = $script:Lst
    $h = Nuevo-Texto ((Con-Enie $titulo) + ' (' + $n + ')') 14 $color $true
    $h.Margin = '4,16,0,6'
    $L.Grilla.Children.Add($h) | Out-Null
    $wp = New-Object Windows.Controls.WrapPanel
    $wp.Orientation = 'Vertical'
    $wp.Height = [math]::Ceiling($n / [double]$L.NCol) * $L.ItemH
    $L.Grilla.Children.Add($wp) | Out-Null
    $L.Destino = $wp
}

# $it (opcional, submenus): Desc = descripcion corta al lado, Icono = imagen o glifo, Etiqueta + EtiColor = cartelito (seguro, driver...)
function Lista-Agregar([string]$nombre, $procs, [bool]$marcado, $it = $null) {
    $cb = New-Object Windows.Controls.CheckBox
    $cb.Margin = '2,4,8,4'; $cb.VerticalContentAlignment = 'Center'; $cb.IsChecked = $marcado
    $cb.Tag = (@($procs) -join ',')
    $cb.ToolTip = ((Con-Enie 'Proceso: ') + (@($procs) -join ', '))
    $t = New-Object Windows.Controls.TextBlock
    $t.TextWrapping = 'Wrap'
    if ($it -and $it.PSObject.Properties['Desc']) {
        $cb.ToolTip = $null
        $fila = New-Object Windows.Controls.DockPanel
        $ic = $null
        if ($it.Img) { $ic = New-Object Windows.Controls.Image; $ic.Source = $it.Img; $ic.Width = 22; $ic.Height = 22 }
        else {
            $ic = Nuevo-Texto ([string][char]$(if ($it.Icono) { [int]$it.Icono } else { 0xE71D })) 18 $(if ($it.Prot) { '#E5B567' } else { '#60A5FA' }) $false; $ic.FontFamily = 'Segoe MDL2 Assets'
            # Apps con paquete o .exe: el glifo queda de respaldo y el icono real se carga despues (ver Iconos-Siguiente)
            if ($it.PSObject.Properties['Loc'] -and ($it.Loc -or $it.Exe)) {
                $ho = New-Object Windows.Controls.Border; $ho.Width = 22; $ho.Height = 22; $ho.Child = $ic; $ho.Tag = $it
                $script:IconosPend.Enqueue($ho); $ic = $ho
            }
        }
        $ic.Margin = '0,2,10,0'; $ic.VerticalAlignment = 'Top'
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left')
        $fila.Children.Add($ic) | Out-Null
        $r1 = New-Object Windows.Documents.Run((Con-Enie $nombre)); $r1.Foreground = (Pincel '#FFFFFF'); $r1.FontSize = 13.5; $r1.FontWeight = 'SemiBold'
        $t.Inlines.Add($r1)
        if ($it.Etiqueta) { $re = New-Object Windows.Documents.Run(('  ' + (Con-Enie $it.Etiqueta))); $re.Foreground = (Pincel (Tema-Letra $it.EtiColor)); $re.FontSize = 11.5; $re.FontWeight = 'SemiBold'; $t.Inlines.Add($re) }
        # Cuanto se usa hoy (Servicios del Sistema): una linea corta de color, antes de la explicacion
        $uso = $(if ($it.PSObject.Properties['Uso'] -and $it.Uso) { Con-Enie $it.Uso } else { '' })
        if ($uso) { $t.Inlines.Add((New-Object Windows.Documents.LineBreak)); $ru = New-Object Windows.Documents.Run($uso); $ru.Foreground = (Pincel (Tema-Letra $it.UsoColor)); $ru.FontSize = 11.5; $ru.FontWeight = 'SemiBold'; $t.Inlines.Add($ru) }
        if ($it.Desc) { $t.Inlines.Add((New-Object Windows.Documents.LineBreak)); $r2 = New-Object Windows.Documents.Run((Con-Enie $it.Desc)); $r2.Foreground = (Pincel '#9AA0A6'); $r2.FontSize = 11.5; $t.Inlines.Add($r2) }
        $fila.Children.Add($t) | Out-Null
        $cb.Content = $fila
        # Ya borrada: queda a la vista pero en gris y sin poder marcarse (no se vuelve a ejecutar)
        if ($it.PSObject.Properties['Hecha'] -and $it.Hecha) { $cb.IsChecked = $false; $cb.IsEnabled = $false; $cb.Opacity = 0.6 }
        if ($it.PSObject.Properties['Enc'] -and $it.Enc) {
            # Ya apagado, se puede marcar para volver a prenderlo: tenue hasta marcarlo, y la etiqueta cambia
            $cb.Uid = 'enc'; $cb.Opacity = 0.6
            $reEnc = $re; $txtOff = (Con-Enie $it.Etiqueta); $colOff = $it.EtiColor; $txtOn = (Con-Enie 'Volver a prender')
            $cb.Add_Checked({ $cb.Opacity = 1; $reEnc.Text = '  ' + $txtOn; $reEnc.Foreground = (Pincel (Tema-Letra '#81C995')) }.GetNewClosure())
            $cb.Add_Unchecked({ $cb.Opacity = 0.6; $reEnc.Text = '  ' + $txtOff; $reEnc.Foreground = (Pincel (Tema-Letra $colOff)) }.GetNewClosure())
        }
        if ($script:Lst.Cols) {
            # Columnas: cada item mide lo mismo; el texto se acomoda en varias lineas (si aun asi no entra, se corta con "...") y el detalle completo esta en el tooltip
            $cb.Width = $script:Lst.ColW - 8; $cb.Height = $script:Lst.ItemH - 8; $cb.VerticalContentAlignment = 'Top'
            $fila.Width = $script:Lst.ColW - 46
            $t.TextTrimming = 'CharacterEllipsis'; $t.MaxHeight = $script:Lst.ItemH - 10
            $tip = (Con-Enie $nombre) + $(if ($it.Etiqueta) { "`n" + (Con-Enie $it.Etiqueta) } else { '' }) + $(if ($uso) { "`n" + $uso } else { '' }) + $(if ($it.Desc) { "`n" + (Con-Enie $it.Desc) } else { '' }) + $(if ($it.PSObject.Properties['Tip'] -and $it.Tip) { "`n" + $it.Tip } else { '' })
            $cb.ToolTip = $tip
        }
        $dest = $(if ($script:Lst.Destino) { $script:Lst.Destino } else { $script:Lst.Grilla })
        $dest.Children.Add($cb) | Out-Null
        $script:Lst.Casillas.Add($cb)
        return
    }
    $r1 = New-Object Windows.Documents.Run($nombre); $r1.Foreground = (Pincel '#FFFFFF'); $r1.FontSize = 13.5
    $t.Inlines.Add($r1)
    if ($nombre -ne (@($procs) -join ', ')) {
        $t.Inlines.Add((New-Object Windows.Documents.LineBreak))
        $r2 = New-Object Windows.Documents.Run((@($procs) -join ', ')); $r2.Foreground = (Pincel '#7D8590'); $r2.FontSize = 11
        $t.Inlines.Add($r2)
    }
    $cb.Content = $t
    $script:Lst.Grilla.Children.Add($cb) | Out-Null
    $script:Lst.Casillas.Add($cb)
}

# Vuelve a la lista de fabrica (se guarda recien cuando tocas Guardar)
function Lista-Defecto {
    if ((-not $script:Lst) -or (-not $script:Lst.Defecto)) { return }
    $script:Lst.Grilla.Children.Clear()
    $script:Lst.Casillas.Clear()
    foreach ($it in $script:Lst.Defecto) { Lista-Agregar $it.Nombre $it.Procs $true }
    Frenar-Scroll $script:Lst.Scroll
    $script:Lst.Scroll.ScrollToTop()
}

# Lo escrito en el campo se suma a la lista ya marcado (si ya estaba, solo se marca)
function Lista-AgregarTexto {
    if (-not $script:Lst) { return }
    $nuevos = @(Normalizar-Procesos $script:Lst.Texto.Text)
    $script:Lst.Texto.Text = ''
    foreach ($n in $nuevos) {
        $ya = @($script:Lst.Casillas | Where-Object { (([string]$_.Tag) -split ',') -contains $n })
        if ($ya.Count -gt 0) { foreach ($c in $ya) { $c.IsChecked = $true } }
        else { $nm = Juego-Nombre $n; if (-not $nm) { $nm = $n }; Lista-Agregar $nm @($n) $true }
    }
    if ($nuevos.Count -gt 0) { Frenar-Scroll $script:Lst.Scroll; $script:Lst.Scroll.ScrollToEnd() }
}

# Abren la lista de una opcion ($id: pri, afi o qos) y la guardan al instante, sin tocar la de las otras. Devuelven $false si cancelaste.
# Con $aplicar, si esa opcion ya esta activa, se vuelve a aplicar sola con la lista nueva.
function Editar-Juegos([string]$id, [bool]$aplicar) {
    $L = Leer-Listas
    $o = $JuegosOpc[$id]
    $r = Elegir-Lista $o.Titulo ($o.Msg + "`n" + 'Si ya esta aplicada, al guardar se actualiza sola con la lista nueva. Los juegos que instales despues se suman solos.' + "`n" + 'La lista se arma sola con los juegos que tenes instalados en cualquier disco: Steam, Epic, EA, Battle.net, Ubisoft, Riot, Xbox, GOG, Rockstar y Minecraft.') (Items-De (Cat-Juegos) $L[$id]) 'Agregar otros juegos: escribi su proceso sin .exe (separados por comas) y toca Agregar. Lo ves con el juego abierto: Administrador de tareas, pestana Detalles.' (Items-De (Cat-Juegos) $null)
    if ($null -eq $r) { return $false }
    $L[$id] = @(Normalizar-Procesos $r)
    Guardar-Listas $L
    Actualizar-Resumenes
    if ($aplicar) { Aplicar-ListaActiva @($id) }
    return $true
}
function Editar-Fondo([bool]$aplicar) {
    $L = Leer-Listas
    $r = Elegir-Lista 'Programas de fondo' ('Mientras jugas, estos programas se van a otros nucleos. Cuando cerras el juego vuelven a usar todos.' + "`n" + 'OBS, Visual Studio, Unreal, Godot, el sistema y los antitrampas nunca se tocan aunque los escribas.') (Items-De $AfiFondoCat $L.fondo) 'Agregar otros programas (separados por comas). No pongas launchers (Steam, Epic, Battle.net): los juegos que abren heredarian esos nucleos.' (Items-De $AfiFondoCat $null)
    if ($null -eq $r) { return $false }
    $L.fondo = @(Normalizar-Procesos $r)
    Guardar-Listas $L
    Actualizar-Resumenes
    if ($aplicar) { Aplicar-ListaActiva @('afi') }
    return $true
}

# Juegos en los que actua el Modo foco. El programa lee el archivo solo: no hace falta volver a aplicar nada.
# La primera vez salen marcados los de las listas de juegos (prioridad alta, afinidad y prioridad de red).
function Editar-Foco {
    $L = Leer-Listas
    $todas = @(Juegos-DeTodas $L)
    $actual = $(if ($null -ne $L.foco) { $L.foco } elseif ($todas.Count -gt 0) { $todas } else { $null })
    $r = Elegir-Lista 'Juegos del Modo foco' ('La tecla Windows se bloquea mientras estas en uno de estos juegos, a pantalla completa o en ventana.' + "`n" + 'Esta lista es solo del Modo foco: no cambia la de "Prioridad alta" ni la de "Afinidad de CPU".' + "`n" + 'Si no marcas ninguno, vuelve a bloquearse con cualquier juego a pantalla completa.') (Items-De (Cat-Juegos) $actual) 'Agregar otros juegos: escribi su proceso sin .exe (separados por comas) y toca Agregar. Lo ves con el juego abierto: Administrador de tareas, pestana Detalles.' (Items-De (Cat-Juegos) $null)
    if ($null -eq $r) { return }
    $sel = @(Normalizar-Procesos $r)
    $L.foco = $sel
    Guardar-Listas $L
    Actualizar-Resumenes
    $aviso = $(if ($sel.Count -eq 0) { 'Sin juegos elegidos: el Modo foco actua con cualquier juego a pantalla completa.' }
        elseif (Fondo-Corre 'foco' 'BrioFoco') { 'Lista guardada. El Modo foco ya la usa.' }
        else { 'Lista guardada. Se usa cuando apliques "Modo foco".' })
    $ui.Estado.Text = (Con-Enie $aviso)
}

# Juegos con pantalla completa real (sin optimizaciones de pantalla completa ni escalado de Windows). Si la opcion ya esta
# aplicada, al guardar se aplica la lista nueva en el momento: los que sacas vuelven a como estaban.
function Editar-Fso {
    if (@($script:JuegosDet).Count -eq 0) {
        if (-not $script:Leido) { Avisar 'Elegir juegos' 'Espera a que termine de leer tu Windows (ahi se detectan tus juegos) y volve a tocar.' }
        else { Avisar 'Elegir juegos' 'No se detecto ningun juego instalado (Steam, Epic, EA, Battle.net, Ubisoft, Riot, Xbox, GOG, Rockstar o Minecraft).' }
        return
    }
    $actual = Leer-Lista-Fso
    $r = Elegir-Lista 'Juegos en pantalla completa' ('A los juegos que marques se les apagan las optimizaciones de pantalla completa y el escalado de Windows (pantalla completa real).' + "`n" + 'Los que desmarques vuelven a como estaban. Los juegos en ventana o sin bordes usan el modo moderno siempre, esten o no en la lista.' + "`n" + 'Si un juego pierde el modo sin bordes moderno o el Alt+Tab tarda, sacalo de la lista. Los juegos que instales despues se suman solos.') (Items-De (Cat-JuegosFso) $actual) '' (Items-De (Cat-JuegosFso) $null) $true
    if ($null -eq $r) { return }
    $sel = @(Normalizar-Procesos $r)
    Guardar-Lista-Fso $sel
    Actualizar-Resumenes
    $ap = (Test-Path -LiteralPath (Join-Path $BrioDir 'fso.txt'))
    if (-not $ap) { $ui.Estado.Text = (Con-Enie 'Lista guardada. Se usa cuando apliques "Juegos en pantalla completa y en ventana".'); return }
    $script:HerrTitulo = 'Juegos en pantalla completa'
    Correr @([pscustomobject]@{ Nombre = 'Juegos en pantalla completa'; Ruta = $Rutas.Gaming; Vars = @{ XR_fso = 'S'; FSOSEL = '1'; FSOJ = ($sel -join ',') }; Cambios = 1; Visible = $false; Tipo = 'lista' }) $false 'Aplicando tu lista de juegos'
}

# ------------------------------------------------------------
# Elegir dispositivos: que aparatos USB y que placas de red tocan las opciones usb, nic y nim.
# Lo que desmarcas queda en usb_excluir.txt o red_excluir.txt; si la opcion ya estaba aplicada, se vuelve a aplicar
# en el momento y lo que sacaste vuelve a como estaba.
# ------------------------------------------------------------
function Tipo-Usb([string]$clase, [string]$nombres) {
    if ($nombres -match '(?i)mouse|raton') { return 'Mouse' }
    if ($nombres -match '(?i)keyboard|teclado') { return 'Teclado' }
    if ($nombres -match '(?i)headset|auricular|headphone|audio|sound|sonido|microphone|microfono|\bmic\b|speaker|parlante') { return 'Audio' }
    if ($nombres -match '(?i)controller|gamepad|joystick|xbox|dualsense|dualshock|mando') { return 'Joystick' }
    if ($nombres -match '(?i)bluetooth') { return 'Bluetooth' }
    if ($nombres -match '(?i)receiver|receptor|dongle|unifying|lightspeed|wireless|inalambric|2\.4\s*g') { return 'Receptor inalambrico' }
    if ($nombres -match '(?i)camera|camara|webcam') { return 'Camara' }
    if ($nombres -match '(?i)fingerprint|huella') { return 'Lector de huellas' }
    if ($nombres -match '(?i)hub|concentrador') { return 'Concentrador USB' }
    switch ($clase) {
        'Mouse' { return 'Mouse' }
        'Keyboard' { return 'Teclado' }
        'HIDClass' { return 'Mouse, teclado o joystick' }
        'MEDIA' { return 'Audio' }
        'AudioEndpoint' { return 'Audio' }
        'Bluetooth' { return 'Bluetooth' }
        'Net' { return 'Red' }
        'Image' { return 'Camara' }
        'Camera' { return 'Camara' }
        'Biometric' { return 'Lector de huellas' }
        'WPD' { return 'Celular o memoria' }
        'DiskDrive' { return 'Disco o pendrive' }
    }
    return 'Aparato USB'
}
function Dispositivos-De([string]$tipo) {
    $r = @()
    if ($tipo -eq 'usb') {
        $l = @(Usb-Energia)
        if ($l.Count -eq 0) { return @() }
        $ids = @($l | ForEach-Object { ([string]$_.InstanceName) -replace '_\d+$', '' })
        $pnp = @{}; $bus = @{}
        try { foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction Stop)) { $pnp[([string]$d.InstanceId).ToUpper()] = $d } } catch { }
        try { foreach ($p in @(Get-PnpDeviceProperty -InstanceId $ids -KeyName 'DEVPKEY_Device_BusReportedDeviceDesc' -ErrorAction SilentlyContinue)) { if ($p.Data) { $bus[([string]$p.InstanceId).ToUpper()] = ([string]$p.Data).Trim() } } } catch { }
        # Nombre que reporta el aparato por cada ID (VID:PID): sirve para las partes que Windows llama "Dispositivo de entrada USB"
        $porId = @{}
        foreach ($k in $bus.Keys) { $m0 = [regex]::Match($k, 'VID_([0-9A-F]{4})&PID_([0-9A-F]{4})'); if ($m0.Success -and (-not $porId.ContainsKey($m0.Value))) { $porId[$m0.Value] = $bus[$k] } }
        $generico = '(?i)^(usb input device|dispositivo de entrada usb|hid-compliant|dispositivo compatible con hid|usb composite device|dispositivo compuesto usb)'
        foreach ($d in $l) {
            $iid = ([string]$d.InstanceName) -replace '_\d+$', ''
            $pd = $pnp[$iid.ToUpper()]
            $fn = $(if ($pd -and $pd.FriendlyName) { ([string]$pd.FriendlyName).Trim() } else { '' })
            $bd = [string]$bus[$iid.ToUpper()]
            $m = [regex]::Match($iid.ToUpper(), 'VID_([0-9A-F]{4})&PID_([0-9A-F]{4})')
            if (((-not $bd) -or ($bd -match $generico)) -and $m.Success -and $porId[$m.Value] -and ($porId[$m.Value] -notmatch $generico)) { $bd = $porId[$m.Value] }
            $nom = $(if ($bd -and ($bd -ne $fn)) { $bd } elseif ($fn) { $fn } else { $iid })
            $det = @()
            if ($fn -and ($fn -ne $nom)) { $det += $fn }
            $mi = [regex]::Match($iid, '(?i)&MI_([0-9A-F]{2})')
            if ($mi.Success) { $det += ('#' + ([Convert]::ToInt32($mi.Groups[1].Value, 16) + 1)) }
            if ($m.Success) { $det += ('ID ' + $m.Groups[1].Value + ':' + $m.Groups[2].Value) }
            $det += $(if ($d.Enable) { 'Windows lo puede apagar para ahorrar energia' } else { 'Windows ya no lo apaga' })
            $r += [pscustomobject]@{ Id = [string]$d.InstanceName; Nombre = $nom; Detalle = ($det -join '  -  '); Tipo = (Tipo-Usb $(if ($pd) { [string]$pd.Class } else { '' }) ($nom + ' ' + $fn)) }
        }
        return @($r | Sort-Object Tipo, Nombre)
    }
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { [string]$_.Status -ne 'Disabled' })) {
        $t = $(switch ([int]$a.NdisPhysicalMedium) { 9 { 'WiFi' } 14 { 'Cable' } default { 'Red' } })
        $est = $(if ([string]$a.Status -eq 'Up') { 'conectada' + $(if ($a.LinkSpeed) { ' a ' + [string]$a.LinkSpeed } else { '' }) } else { 'desconectada (si aplicaste estas opciones, se las pone cuando se conecte)' })
        $r += [pscustomobject]@{ Id = [string]$a.InterfaceGuid; Nombre = [string]$a.InterfaceDescription; Detalle = ([string]$a.Name + '  -  ' + $est); Tipo = $t }
    }
    return @($r | Sort-Object Tipo, Nombre)
}
$script:NotasDisp = @{ usb = (New-Object System.Collections.Generic.List[object]); red = (New-Object System.Collections.Generic.List[object]) }
function Actualizar-NotasDisp {
    foreach ($q in 'usb', 'red') {
        $n = @(Excluidos $q).Count
        $t = $(if ($n -eq 0) { $(if ($q -eq 'usb') { 'Toca todos los aparatos USB. Con "Elegir dispositivos" podes dejar alguno sin tocar.' } else { 'Toca todas las placas de red conectadas. Con "Elegir placas de red" podes dejar alguna sin tocar.' }) }
            elseif ($q -eq 'usb') { 'Elegiste dejar sin tocar: ' + $n + $(if ($n -eq 1) { ' aparato USB.' } else { ' aparatos USB.' }) }
            else { 'Elegiste dejar sin tocar: ' + $n + $(if ($n -eq 1) { ' placa de red.' } else { ' placas de red.' }) })
        foreach ($tb in $script:NotasDisp[$q]) { $tb.Text = (Con-Enie $t) }
    }
}
function Elegir-Dispositivos([string]$tipo) {
    $items = @(Dispositivos-De $tipo)
    if ($items.Count -eq 0) {
        Avisar 'Elegir dispositivos' $(if ($tipo -eq 'usb') { 'Ningun aparato USB deja cambiar su ahorro de energia en esta PC.' } else { 'Esta PC no tiene placas de red prendidas.' })
        return
    }
    $excl = @(Excluidos $tipo)
    $w = Nuevo-Dialogo 640
    $w.SizeToContent = 'Manual'; $w.Height = [math]::Min(640, 250 + 72 * $items.Count)
    $dock = New-Object Windows.Controls.DockPanel
    $cab = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($cab, 'Top')
    $cab.Children.Add((Nuevo-Texto $(if ($tipo -eq 'usb') { 'Elegir aparatos USB' } else { 'Elegir placas de red' }) 17 '#FFFFFF' $true)) | Out-Null
    $msg = Nuevo-Texto $(if ($tipo -eq 'usb') { 'Los marcados dejan de apagarse para ahorrar energia. Desmarca los que quieras dejar como estan (por ejemplo, un mouse inalambrico para que dure mas su bateria). Si la opcion ya esta aplicada, al guardar los que desmarques vuelven a como estaban.' } else { 'Las marcadas reciben "Desactivar ahorro de energia de la red (EEE)" y "Desactivar moderacion de interrupciones (red)". Desmarca las que quieras dejar como estan. Si ya estan aplicadas, al guardar las que desmarques vuelven a como estaban.' }) 12.5 '#C3C8D0' $false
    $msg.Margin = '0,6,0,12'; $msg.LineHeight = 19
    $cab.Children.Add($msg) | Out-Null
    $dock.Children.Add($cab) | Out-Null
    $bTodo = Nuevo-Boton 'Marcar todo'; $bNada = Nuevo-Boton 'Desmarcar todo'
    $bc1 = Nuevo-Boton 'Cancelar'; $bc1.IsCancel = $true
    $bok = Nuevo-Boton 'Guardar' '#60A5FA'; $bok.IsDefault = $true
    $fila = Fila-Botones @($bTodo, $bNada) @($bc1, $bok)
    [Windows.Controls.DockPanel]::SetDock($fila, 'Bottom')
    $dock.Children.Add($fila) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'
    Scroll-Suave $sv
    $sv.Content = $lista
    $dock.Children.Add($sv) | Out-Null
    $cass = New-Object System.Collections.Generic.List[object]
    foreach ($it in $items) {
        $b = New-Object Windows.Controls.Border
        $b.CornerRadius = 10; $b.Background = (Pincel '#1E2129'); $b.Padding = '14,10'; $b.Margin = '0,0,8,6'; $b.Cursor = 'Hand'
        $g = New-Object Windows.Controls.DockPanel
        $cb = New-Object Windows.Controls.CheckBox
        $cb.Style = $win.FindResource('Interruptor'); $cb.VerticalAlignment = 'Center'; $cb.Margin = '12,0,0,0'
        $cb.IsChecked = ($excl -notcontains $it.Id); $cb.Tag = $it.Id
        [Windows.Controls.DockPanel]::SetDock($cb, 'Right')
        $g.Children.Add($cb) | Out-Null
        $tx = New-Object Windows.Controls.StackPanel
        $l1 = New-Object Windows.Controls.WrapPanel
        $n1 = Nuevo-Texto $it.Nombre 13.5 '#FFFFFF' $true
        $n1.Margin = '0,0,8,2'; $n1.TextWrapping = 'NoWrap'; $n1.TextTrimming = 'CharacterEllipsis'; $n1.MaxWidth = 380
        $l1.Children.Add($n1) | Out-Null
        $col = $(switch ($it.Tipo) { 'WiFi' { '#38BDF8' } 'Cable' { '#81C995' } 'Concentrador USB' { '#9AA0A6' } default { '#60A5FA' } })
        $ch = Nuevo-Chip $it.Tipo $col '' ''
        $ch.Margin = '0,0,0,2'
        $l1.Children.Add($ch) | Out-Null
        $tx.Children.Add($l1) | Out-Null
        $d1 = Nuevo-Texto $it.Detalle 12 '#9AA0A6' $false
        $tx.Children.Add($d1) | Out-Null
        $g.Children.Add($tx) | Out-Null
        $b.Child = $g
        $b.Tag = $cb
        $b.Add_MouseLeftButtonUp({ if ($_.OriginalSource -is [Windows.Controls.CheckBox]) { return }; $c = $this.Tag; $c.IsChecked = (-not ($c.IsChecked -eq $true)) })
        $lista.Children.Add($b) | Out-Null
        $cass.Add($cb)
    }
    $script:DispCasillas = $cass
    $bTodo.Add_Click({ foreach ($c in $script:DispCasillas) { $c.IsChecked = $true } })
    $bNada.Add_Click({ foreach ($c in $script:DispCasillas) { $c.IsChecked = $false } })
    $bok.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $w.Content.Child = $dock
    $ok = $w.ShowDialog()
    $script:DispCasillas = $null
    if (-not $ok) { return }
    # Lo desmarcado de esta lista, mas lo que ya estaba excluido y hoy no esta conectado (asi no se pierde)
    $ahora = @($items | ForEach-Object { $_.Id })
    $nuevo = @(@($excl | Where-Object { $ahora -notcontains $_ }) + @($cass | Where-Object { $_.IsChecked -ne $true } | ForEach-Object { [string]$_.Tag }) | Select-Object -Unique)
    if ((@($nuevo | Sort-Object) -join '|') -eq (@($excl | Sort-Object) -join '|')) { return }
    $f = Join-Path $BrioDir ($tipo + '_excluir.txt')
    try {
        if (-not (Test-Path -LiteralPath $BrioDir)) { New-Item -ItemType Directory -Path $BrioDir -Force | Out-Null }
        if ($nuevo.Count -gt 0) { Set-Content -LiteralPath $f -Value $nuevo -Encoding ASCII } else { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
    } catch { Avisar 'Elegir dispositivos' ('No se pudo guardar la lista: ' + $_.Exception.Message); return }
    Actualizar-NotasDisp
    # Si la opcion ya esta aplicada, se aplica de nuevo con la lista nueva (lo que sacaste vuelve a como estaba)
    $v = @{}; $n = 0
    $ids = $(if ($tipo -eq 'usb') { @('usb') } else { @('nic', 'nim') })
    foreach ($x in $ids) { if (($script:Estados['Gaming|' + $x] -eq $true) -or ($script:Estados['Gaming|' + $x] -eq 'vieja')) { $v['XR_' + $x] = 'S'; $n++ } }
    if ($n -eq 0) { $ui.Estado.Text = (Con-Enie 'Lista guardada. Se usa cuando apliques la opcion.'); return }
    Correr @([pscustomobject]@{ Nombre = 'Tus dispositivos'; Ruta = $Rutas.Gaming; Vars = $v; Cambios = $n; Visible = $false; Tipo = 'lista' }) $false 'Aplicando tu lista nueva'
}

# De las opciones con lista de juegos ($ids: pri, afi, qos, fso), las que estan activas. Pantalla completa y prioridad de red, solo
# si estan aplicadas con esta version: si salen Desactualizadas, las pone al dia el que las vuelve a aplicar.
function Listas-Activas([string[]]$ids) {
    $a = @()
    if (($ids -contains 'pri') -and (@(Prio-Actuales).Count -gt 0)) { $a += 'pri' }
    if (($ids -contains 'afi') -and (Fondo-Corre 'afinidad' 'BrioAfinidad')) { $a += 'afi' }
    if (($ids -contains 'qos') -and ($script:Estados['Gaming|qos'] -eq $true)) { $a += 'qos' }
    if (($ids -contains 'fso') -and ($script:Estados['Gaming|fso'] -eq $true)) { $a += 'fso' }
    return $a
}

# Suma a las variables de Gaming ($v, con XR_<id> = 'S') lo que cada opcion necesita para aplicarse: su lista de juegos (pri, afi,
# qos, fso) o la velocidad base guardada (vpf). Si su lista quedo vacia: con $quitar se quita (la lista manda); si no, no se toca.
function Vars-Listas($v, [bool]$quitar) {
    $L = Leer-Listas
    foreach ($id in 'pri', 'qos', 'afi') {
        if ($v['XR_' + $id] -ne 'S') { continue }
        $jug = @(Procesos-De (Cat-Juegos) $L[$id])
        if ($jug.Count -eq 0) { if ($quitar) { $v['XR_' + $id] = 'R' } else { $v.Remove('XR_' + $id) }; continue }
        if ($id -eq 'pri') { $v['PRIOJ'] = ($jug -join ','); $v['PRIOSYNC'] = '1' }
        if ($id -eq 'qos') { $v['QOSJ'] = ($jug -join ',') }
        if ($id -eq 'afi') {
            $v['AFIAPP'] = '1'; $v['AFIJ'] = ($jug -join ',')
            $fon = @(Procesos-De $AfiFondoCat $L.fondo)
            if ($fon.Count -gt 0) { $v['AFIF'] = ($fon -join ',') }
        }
    }
    # Sin lista elegida (FSOSEL vacio) el script toma todos los juegos que detecta, con los nuevos incluidos
    if (($v['XR_fso'] -eq 'S') -and ($null -ne $L.fso)) { $v['FSOSEL'] = '1'; $v['FSOJ'] = (@($L.fso) -join ',') }
    # La velocidad del puntero se vuelve a aplicar con la base que elegiste
    if ($v['XR_vpf'] -eq 'S') {
        $pb = 0; foreach ($lin in @(Get-Content -LiteralPath (Join-Path $BrioDir 'puntero.cfg') -ErrorAction SilentlyContinue)) { if ($lin -match '^base=(\d+)\s*$') { $pb = [int]$Matches[1] } }
        if ($pb -ge 1) { $v['PTRBASE'] = [string]$pb } else { $v.Remove('XR_vpf') }
    }
}

# Vuelve a aplicar las opciones de $ids (pri, afi, qos, fso), cada una con su lista guardada, solo si ya estaban activas.
# Si dejaste su lista de juegos vacia, se quitan (la lista manda).
function Aplicar-ListaActiva([string[]]$ids) {
    $act = @(Listas-Activas $ids)
    if ($act.Count -eq 0) {
        $av = $(if ($ids.Count -eq 1) { $JuegosOpc[$ids[0]].Aviso } else { 'Lista guardada. Se usa cuando apliques "Prioridad alta", "Afinidad" o "Prioridad de red".' })
        $ui.Estado.Text = (Con-Enie $av); return
    }
    $v = @{}
    foreach ($id in $act) { $v['XR_' + $id] = 'S' }
    Vars-Listas $v $true
    Correr @([pscustomobject]@{ Nombre = 'Tu lista de juegos'; Ruta = $Rutas.Gaming; Vars = $v; Cambios = $act.Count; Visible = $false; Tipo = 'lista' }) $false 'Aplicando tu lista nueva'
}

# ------------------------------------------------------------
# Tarjetas
# ------------------------------------------------------------
# Etiqueta "Ya aplicado" / "Sin aplicar" a la derecha de cada tarjeta
$script:Pills = @{}
function Nueva-Pill {
    $pb = [Windows.Controls.Border]::new()
    $pb.CornerRadius = 9; $pb.Padding = '9,2'; $pb.VerticalAlignment = 'Center'; $pb.Visibility = 'Collapsed'
    $pb.Child = (Nuevo-Texto '' 11.5 '#FFFFFF' $true)
    return $pb
}
function Poner-Pill($pb, $estado) {
    $pb.ToolTip = $null
    if ($null -eq $estado) { $pb.Visibility = 'Collapsed'; return }
    $pb.Visibility = 'Visible'
    if ($estado) { $pb.Background = (Pincel '#1E3A2B'); $pb.Child.Foreground = (Pincel (Tema-Letra '#81C995')); $pb.Child.Text = (Con-Enie 'Ya aplicado') }
    else { $pb.Background = (Pincel '#35353C'); $pb.Child.Foreground = (Pincel '#9AA0A6'); $pb.Child.Text = (Con-Enie 'Sin aplicar') }
}

# "Desactualizada" en amarillo: la opcion la puso una version vieja del script
function Poner-Vieja($pb) {
    $pb.Visibility = 'Visible'
    $pb.Background = (Pincel '#3A3320'); $pb.Child.Foreground = (Pincel '#E5B567'); $pb.Child.Text = (Con-Enie 'Desactualizada')
    $pb.ToolTip = (Con-Enie 'La pusiste con una version vieja del script. Aplicala de nuevo para tener la nueva.')
}

# "5/13 borradas": verde si no queda nada, gris si todavia quedan. Los de Apps y Servicios del Sistema (Celeste): verde solo si estan todos, celeste si falta alguno.
function Poner-Conteo($pb, $c) {
    $cel = ($c.ContainsKey('Celeste') -and $c.Celeste)
    $todo = $(if ($cel) { ([int]$c.Hechas -ge [int]$c.Total) } else { ([int]$c.Quedan -eq 0) })
    $pb.Visibility = 'Visible'
    if ($cel -and (-not $todo)) {
        # Celeste bien legible: letra muy clara sobre celeste saturado en el tema oscuro (contraste 7:1) y letra azul oscura sobre celeste claro en el claro
        $pb.Background = (Pincel $(if ($script:Claro) { '#CFE6FA' } else { '#1F4E79' }))
        $pb.Child.Foreground = (Pincel $(if ($script:Claro) { '#0B3A66' } else { '#DCEEFF' }))
    } else {
        $pb.Background = (Pincel $(if ($todo) { '#1E3A2B' } else { '#35353C' }))
        $pb.Child.Foreground = (Pincel (Tema-Letra $(if ($todo) { '#81C995' } else { '#9AA0A6' })))
    }
    $pb.Child.Text = ([string]$c.Hechas + '/' + [string]$c.Total + ' ' + (Con-Enie ([string]$c.Que)))
    $pb.ToolTip = $(if ($todo -and $c.ContainsKey('Tip')) { (Con-Enie ([string]$c.Tip)) } elseif ($todo) { (Con-Enie 'No queda ninguna.') } elseif (@($c.Nombres).Count -gt 0) { (Con-Enie 'Todavia quedan:') + ' ' + (@($c.Nombres) -join ', ') } else { (Con-Enie 'Todavia quedan:') + ' ' + $c.Quedan })
    if ($c.ContainsKey('Nota')) { $pb.ToolTip = ([string]$pb.ToolTip + "`n" + (Con-Enie ([string]$c.Nota))) }
}

function Nota([string]$t, [string]$color, [string]$margen) {
    $n = Nuevo-Texto $t 12 $color $false
    $n.Margin = $margen
    return $n
}

$script:PrioTexto = $null
$script:AfiTexto = $null
$script:CpuTxt = @{}        # 'afi' / 'xb' -> texto con lo que cambia con tu procesador
$script:XbIcono = $null     # icono de advertencia de la Game Bar (solo se ve en los Ryzen X3D de dos bloques)
$script:TxtJuegos = @{}      # 'pri' / 'afi' / 'qos' -> resumen de la lista de juegos de esa opcion
$script:TxtFondo = $null
$script:TxtFoco = $null
$script:TxtFso = $null
$script:Tarjetas = @{}      # 'Pagina|id' -> @{ Card; Cb; Nota }
$script:NoDisp = @{}        # 'Pagina|id' -> motivo por el que no es compatible con tu Windows
$script:Estados = @{}       # 'Pagina|id' -> $true (ya aplicado), $false o $null
$Aviso = [string][char]0x26A0

# Opciones que se sabe que en algunas PCs pueden dar problemas: llevan el icono de advertencia
$Advertencias = @{
    'Gaming|w5g' = 'Lejos del router o con paredes en el medio, la de 5 GHz puede andar peor que la de 2.4 GHz. Si pasa, restablecela.'
    'Gaming|wro' = 'Si te moves por la casa con la notebook, tarda mas en pasar a la antena mas cercana.'
    'Gaming|wps' = 'En una notebook la bateria dura algo menos cuando usas WiFi.'
    'Gaming|lid' = 'Si cerras la notebook enchufada y la guardas en la mochila, sigue prendida y se calienta.'
    'Debloat|tim' = 'Puede que no puedas escribir en el Inicio, Configuracion ni apps de la Store, ni usar emojis, Win+V o IME. Proba Win+L antes de reiniciar.'
    'Debloat|tkb' = 'No podes iniciar sesion con cuenta de Microsoft en Store, Office, OneDrive ni Xbox.'
    'Debloat|cdps' = 'Sin Vincular con el telefono ni Compartir cerca.'
    # Las que pueden impedir que Windows Update te ofrezca la 26H2 (evaluan si tu PC es compatible con la version nueva)
    'Debloat|tsk'  = 'Puede impedir actualizar a Windows 11 26H2: apaga las tareas de diagnostico, inventario de dispositivos y configuracion de funciones (Flighting) que Windows usa para ofrecer la version nueva. Restablecelo antes de actualizar.'
    'Debloat|wup'  = 'Mientras tengas las actualizaciones en pausa no llega Windows 11 26H2.'
    'Debloat|rpo'  = 'Ya no vas a poder volver atras con un punto de restauracion.'
    'Debloat|bl'   = 'Descifrar el disco puede tardar bastante en segundo plano. Si cambia algo, borra Riot Vanguard. REINICIA LA PC SIN FALTA antes de volver a instalar Vanguard (o abrir VALORANT o LoL): si lo instalas sin reiniciar pueden salir errores y bucles de instalacion.'
    'Debloat|db'   = 'No tiene restablecimiento las apps borradas se reinstalan a mano desde la Store.'
    'Debloat|ter'  = 'Puede romper el chat de grupo de Xbox y el NAT en juegos de Xbox en PC.'
    'Debloat|xbs'  = 'Game Pass, Minecraft y el guardado en la nube de los juegos de la Store dejan de andar hasta que la restablezcas.'
    'Debloat|bt'   = 'Auriculares, mouse, teclado y joysticks Bluetooth dejan de andar hasta que lo restablezcas.'
    'Debloat|str'  = 'No se instalan ni actualizan apps de la Microsoft Store (ni de Game Pass) hasta que lo restablezcas.'
    'Debloat|wus'  = 'PELIGRO: la PC deja de recibir parches de seguridad y de drivers, y no podes actualizar a Windows 11 26H2 hasta restablecerlo.'
    'Debloat|thm'  = 'No ves la vista previa de imagenes ni videos en el Explorador.'
    # leg, rmin, gf y pe se dividieron en v1.0.13: cada parte conserva su aviso (asi "Marcar solo seguras" sigue sin marcarlas)
    'Debloat|leg'  = 'La Asistencia remota deja de andar.'
    'Debloat|apl'  = 'La Reproduccion automatica deja de andar: al enchufar un USB no aparece el menu de que hacer.'
    'Debloat|wer'  = 'Si un programa se cuelga seguido, no queda el informe que sirve para encontrar la causa.'
    'Debloat|dold' = 'Si ademas borras las apps modernas, te quedas sin Bloc de notas ni Paint. Para volver a tener las antiguas hace falta internet.'
    'Debloat|old'  = 'Los juegos muy viejos que piden DirectPlay no andan y no podes compartir archivos con equipos que solo usan SMBv1. SMBv1 no se reactiva al restablecer.'
    'Debloat|msx'  = 'PELIGRO: sin la Store no instalas ni actualizas apps de la Store, Game Pass ni Minecraft. Se reinstala con wsreset -i (hace falta internet).'
    'Debloat|usv'  = 'Correo, Calendario y Contactos dejan de sincronizar y Compartir cerca no anda. La captura de pantalla (Recortes y Win+Shift+S) sigue andando: el portapapeles ya no se apaga.'
    'Debloat|rmin' = 'No vas a poder imprimir ni guardar en PDF desde Imprimir hasta que lo restablezcas.'
    'Debloat|nvx'  = 'El overlay, ShadowPlay y los filtros de la NVIDIA App dejan de andar. Si la NVIDIA App no abre bien, restablecelo.'
    'Gaming|xbt'   = 'BORRA XBOX ENTERO, Gaming Services incluido: Game Pass, Minecraft Bedrock y su Launcher y los juegos de la Microsoft Store dejan de funcionar y no podes jugar online con tu cuenta Xbox. Restablecer reinstala lo principal con winget, pero algunas cosas se reinstalan a mano.'
    'Gaming|afi'   = 'Algunos antitrampas (Valorant, Fortnite) no dejan cambiar la afinidad: ese juego usa todos los nucleos, pero lo de fondo igual se mueve aparte.'
    'Gaming|pw'    = 'Con undervolt, overclock o una fuente justa, la PC puede colgarse o reiniciarse al abrir juegos. Si tenes un Ryzen X3D de dos bloques (7900X3D, 7950X3D, 9900X3D o 9950X3D), dejala sin marcar: el driver de AMD necesita el plan Equilibrado para estacionar el bloque sin V-Cache.'
    'Gaming|cpu'   = 'Mas consumo y calor; con undervolt u overclock puede volverse inestable. Si tenes un Ryzen X3D de dos bloques (7900X3D, 7950X3D, 9900X3D o 9950X3D), dejala sin marcar: el driver de AMD necesita el plan Equilibrado para estacionar el bloque sin V-Cache.'
    'Gaming|gf'    = 'En algunas PCs viejas puede dar problemas.'
    'Gaming|fso'   = 'En algun juego viejo puede cambiar como se ve la imagen. Si un juego elegido pierde el modo sin bordes moderno, sacalo de la lista.'
    'Gaming|ll'    = 'Es una funcion oculta que Microsoft todavia esta probando: si notas algo raro, restablecelo.'
    'Gaming|idle'  = 'Mucho mas consumo y calor todo el tiempo, no solo jugando. En notebooks o con mala refrigeracion el procesador puede bajar el turbo por temperatura y rendir menos. Si no notas mejora, restablecelo. Si tenes un Ryzen X3D de dos bloques (7900X3D, 7950X3D, 9900X3D o 9950X3D), dejala sin marcar: el driver de AMD necesita el plan Equilibrado para estacionar el bloque sin V-Cache.'
    'Gaming|msi'   = 'Si el driver no lo soporta, al reiniciar podes ver pantalla negra o quedarte sin internet (se arregla restableciendolo desde Modo seguro).'
    'Gaming|tr'    = 'Mas consumo y calor; con undervolt u overclock puede colgarse en juegos.'
    'Gaming|pe'    = 'Con mouse o auriculares inalambricos sin driver propio, la bateria puede durar menos. En notebooks la bateria baja mas rapido, incluso suspendida.'
    'Gaming|pci'   = 'La placa de video y los SSD NVMe pueden calentar un poco mas en reposo. En notebooks la bateria baja mas rapido, incluso suspendida.'
    'Gaming|dsk'   = 'Los discos HDD quedan girando mientras la PC esta prendida: un poco mas de ruido y consumo.'
    'Gaming|nic'   = 'En placas madre de baja calidad puede cortar el internet.'
    'Gaming|nim'   = 'Con descargas grandes o internet muy rapido puede subir el uso de CPU. En algunas placas no cambia nada.'
    'Debloat|llm'  = 'Una impresora, un NAS o una PC muy vieja que encontrabas por nombre puede dejar de aparecer: entra con su IP.'
    'Gaming|dup'   = 'Si tu internet es de mas de 1 Gbps vas a tener menos velocidad. Con 1 Gbps o menos (casi todos los planes) no cambia nada.'
    'Gaming|mi'    = 'Si cambia algo, borra Riot Vanguard y cierra Riot (lo reinstalas abriendo el cliente de Riot). REINICIA LA PC SIN FALTA antes de volver a instalar Vanguard (o abrir VALORANT o LoL): si lo instalas sin reiniciar pueden salir errores y bucles de instalacion.'
    'Gaming|vbs'   = 'Deja de andar WSL, Docker, Hyper-V y las maquinas virtuales. Puede que tengas que configurar de nuevo el PIN, la huella o la cara: asegurate de saber tu contrasena. Si cambia algo, borra Riot Vanguard. REINICIA LA PC SIN FALTA antes de volver a instalar Vanguard (o abrir VALORANT o LoL): si lo instalas sin reiniciar pueden salir errores y bucles de instalacion.'
    'Gaming|spc'   = 'BAJA MUCHO LA SEGURIDAD: un programa o una pagina web maliciosa podria leer contrasenas y otros datos de la memoria. Usalo solo en una PC para jugar, sin datos importantes, y restablecelo si la vas a usar para otra cosa.'
    'Debloat|resv' = 'Si el disco se llena, una actualizacion grande puede no entrar hasta que liberes espacio.'
}

# Avisos de la tarjeta para opciones que pueden dar problemas con aparatos conectados (no impiden "Marcar solo seguras"):
# al aplicar, la app mira que tenes conectado y avisa con el nombre del aparato.
$AdvDisp = @{
    'Gaming|pj'   = 'Con interfaces de audio o instrumentos MIDI puede cambiar la latencia. Al aplicar, la app te avisa si detecta uno.'
    'Gaming|tr'   = 'Con interfaces de audio o instrumentos MIDI puede cambiar la latencia. Al aplicar, la app te avisa si detecta uno.'
    'Debloat|drs' = 'Borra los drivers de impresoras, joysticks, camaras o interfaces de audio desenchufados. Al aplicar, la app te avisa si detecta alguno.'
}

# Opciones que tocan Xbox, Game Bar, Game Pass o Minecraft: muestran el aviso en la tarjeta, "Marcar solo seguras" no las marca
# y antes de aplicarlas (a mano o con un perfil) la app pregunta. Si no confirmas, se aplica todo lo demas sin ellas.
# Opciones que BORRAN partes de Windows y no tienen restablecimiento: muestran el aviso en la tarjeta, "Marcar solo seguras" no las marca
# y antes de aplicarlas la app pregunta. Si no confirmas, se aplica todo lo demas sin ellas.
$SinVuelta = [ordered]@{
    'Debloat|dball' = 'borra Bloc de notas, Paint, Fotos y las demas apps modernas (se quedan la Calculadora, la Store, Xbox, la captura de pantalla, los codecs de video/imagen y los paneles de audio y video de tu fabricante). No se pueden restablecer desde la app.'
    'Debloat|rbs'   = 'ya no podes desinstalar las actualizaciones de Windows. Si una actualizacion rompe algo, hay que reinstalar Windows.'
    'Debloat|drs'   = 'borra los drivers de dispositivos que no estan en uso (impresoras, joysticks desconectados). Hay que bajarlos de nuevo.'
    'Debloat|wre'   = 'sin el entorno de recuperacion, si Windows no arranca la unica salida es reinstalar Windows.'
    'Debloat|lang'  = 'quita los paquetes de idioma que no usas. Lo borrado no vuelve solo.'
    'Debloat|acc'   = 'quita voz, dictado, escritura a mano, OCR y Braille de Windows. Lo borrado no vuelve solo.'
    'Debloat|dfe'   = 'borra del disco las caracteristicas de Windows que estan apagadas. Para volver a activarlas, Windows las baja de internet.'
    'Debloat|dvm'   = 'borra Hyper-V, Windows Sandbox y WSL: dejan de andar Docker, las maquinas virtuales y los emuladores que los usan.'
}

$AvisosXbox = [ordered]@{
    'Debloat|msx' = 'quita la Microsoft Store: no se pueden instalar ni actualizar Xbox, Game Pass ni Minecraft hasta que la restablezcas.'
    'Debloat|xbs' = 'apaga los servicios de Xbox: Game Pass, Minecraft y el guardado en la nube dejan de andar.'
    'Debloat|ter' = 'puede romper el chat de grupo de Xbox y el NAT en juegos de Xbox y Minecraft.'
    'Debloat|su'  = 'los juegos de Game Pass, Minecraft y Gaming Services dejan de actualizarse solos; algunos no dejan jugar online hasta actualizarlos.'
    'Gaming|xb'   = 'borra la Xbox Game Bar (o en Ryzen X3D apaga sus grabaciones) y el boton Xbox del joystick deja de abrirla.'
    'Gaming|xm'   = 'apaga el Modo Xbox (la pantalla completa tipo consola con la app de Xbox).'
    'Gaming|xbt'  = 'borra la app de Xbox, Gaming Services y la Game Bar y apaga todos los servicios de Xbox: Game Pass, Minecraft y los juegos de la Store dejan de funcionar.'
}

# Opciones que cortan o tocan la union del celular con la PC (Vincular con el telefono con iPhone o Android, Compartir cerca):
# muestran el aviso en la tarjeta, "Marcar solo seguras" no las marca y antes de aplicarlas a mano la app pregunta.
# Con un perfil pregunta la lista de "Antes de aplicar" (Celular unido a la PC). "Bloquear apps en segundo plano" no esta:
# deja afuera a Vincular con el telefono.
$AvisosCelular = [ordered]@{
    'Debloat|bt'   = 'Vincular con el telefono usa Bluetooth para los mensajes, las llamadas y los avisos del celular (con un iPhone, para todo): dejan de andar.'
    'Debloat|cdps' = 'dejan de andar Vincular con el telefono (iPhone y Android) y Compartir cerca.'
    'Debloat|usv'  = 'tambien apaga el servicio de Dispositivos conectados de tu usuario: Vincular con el telefono y Compartir cerca pueden dejar de andar.'
    'Debloat|cdp'  = 'Compartir cerca deja de andar y Vincular con el telefono puede fallar al conectar.'
    'Debloat|pvs'  = 'el portapapeles deja de pasar entre la PC y el celular (Android con Vincular con el telefono o SwiftKey).'
    'Gaming|notif' = 'no saltan en la PC los avisos del celular (mensajes y llamadas de Vincular con el telefono).'
}
# Apps de "Apps del Sistema" que usa el celular unido a la PC: salen con su aviso en la lista y la app pregunta antes de borrarlas
$AppsCelular = [ordered]@{
    'Microsoft.YourPhone'          = 'es la app Vincular con el telefono: sin ella no ves los mensajes, las llamadas ni las fotos del celular en la PC.'
    'MicrosoftWindows.CrossDevice' = 'la usa Vincular con el telefono para mostrar el celular en el Inicio y mandarle archivos desde el Explorador.'
}

# Opciones que necesitan un driver para funcionar bien: llevan un icono violeta de descarga y dicen cual bajar
$ColorDrv = '#E879F9'
# Naranja de los restos de versiones viejas de Brio (Herramientas, arriba de todo)
$ColorViejo = '#FB923C'
$Drivers = @{
    'Gaming|wf'  = 'Para apagar "Disable Upon Wired Connect" hace falta el driver de WiFi de la marca (Intel, Realtek o MediaTek), bajado de la pagina de tu placa madre. Con el driver generico de Windows esa opcion no aparece; lo demas se aplica igual.'
    'Gaming|nic' = 'Necesita el driver de red de la pagina de tu placa madre (Realtek, Intel o Killer). Con el driver generico de Windows casi no aparecen estas opciones.'
    'Gaming|dup' = 'Necesita el driver de red de la pagina de tu placa madre (Realtek, Intel o Killer). El driver nuevo ademas arregla muchos de estos cortes por si solo.'
    'Gaming|gf'  = 'Necesita el driver de tu placa de video actualizado (NVIDIA, AMD o Intel), bajado de su pagina oficial.'
    'Gaming|msi' = 'Usa los drivers originales de tus placas (video, red y sonido), no los genericos de Windows: con los genericos es mas probable que no lo soporten.'
    'Gaming|afi' = 'Si tenes un Ryzen X3D de dos bloques (7900X3D, 7950X3D, 9900X3D o 9950X3D), instala el driver de chipset de AMD desde amd.com.'
}

# Al marcar una casilla: si a esa opcion le falta el driver, no se marca y te manda a instalarlo
# Las opciones "Sin vuelta atras" estan cerradas con llave: para marcar la primera hay que aceptar 3 carteles, cada uno mas serio.
# Vale hasta cerrar la app. Igual, antes de aplicarlas la app vuelve a mostrar lo que borra cada una.
$script:SvDesbloqueado = $false
function Desbloquear-SinVuelta {
    if ($script:SvDesbloqueado) { return $true }
    $rojo = '#B3412F'
    $pasos = @(
        @('Sin vuelta atras (1 de 3)', 'Estas por habilitar opciones que BORRAN partes de Windows. Lo que borran no se puede restablecer desde la app. Seguro que queres habilitarlas?', 'Si, seguro'),
        @('Sin vuelta atras (2 de 3)', 'Muy seguro? Si algo deja de andar despues, la unica salida puede ser reinstalar Windows desde un pendrive. Antes conviene guardar una copia de tus archivos.', 'Si, muy seguro'),
        @('Sin vuelta atras (3 de 3)', 'Totalmente seguro? Es la ultima pregunta: hasta que cierres la app vas a poder marcar las opciones de esta seccion. Antes de aplicarlas, la app te vuelve a mostrar lo que borra cada una.', 'Si, totalmente seguro')
    )
    foreach ($q in $pasos) {
        if (-not (Confirmar ($Aviso + ' ' + (Con-Enie $q[0])) (Con-Enie $q[1]) $q[2] $rojo 'Cancelar' '' $true)) { return $false }
    }
    $script:SvDesbloqueado = $true
    return $true
}
function Casilla-Click($cb0) {
    if ($cb0.IsChecked -eq $true) {
        $k = @($script:Tarjetas.Keys | Where-Object { $script:Tarjetas[$_].Cb -eq $cb0 })[0]
        if ($k -and $script:DrvFalta.ContainsKey($k)) { $cb0.IsChecked = $false; Actualizar-Contador; Pedir-Drivers @($k); return }
        if ($k -and $SinVuelta.Contains($k) -and (-not (Desbloquear-SinVuelta))) { $cb0.IsChecked = $false; Actualizar-Contador; return }
        if ($k) { Revisar-Conflictos $k }
    }
    Actualizar-Contador
}

# Un icono pegado al final de un titulo: si el titulo baja de renglon, el icono baja con el
function Icono-EnTitulo($tb, $el) {
    $c = New-Object Windows.Documents.InlineUIContainer($el)
    $c.BaselineAlignment = 'Center'
    $tb.Inlines.Add($c)
}

# Icono al final del titulo pegado a la ultima palabra con espacios sin corte: si el titulo baja de renglon, el icono baja con ella y nunca queda solo en otra linea
function Icono-Pegado($tb, [string]$glifo, [string]$fuente, [string]$color, [string]$tip) {
    $r = New-Object Windows.Documents.Run(([string][char]0x00A0 + [char]0x00A0 + $glifo))
    $r.FontFamily = $fuente; $r.Foreground = $script:bc.ConvertFromString((Tema-Letra $color)); $r.FontWeight = 'Bold'; $r.ToolTip = $tip
    $tb.Inlines.Add($r)
}

# Etiqueta chica de color para el pie de las tarjetas (puede dar problemas, drivers, Xbox, sin vuelta atras...)
function Nuevo-Chip([string]$texto, [string]$color, [string]$tip, [string]$glifo, [string]$fuente = 'Segoe UI Symbol') {
    $col = Color-Tema $color
    $b = [Windows.Controls.Border]::new()
    $b.CornerRadius = 9; $b.Padding = '8,2,9,2'; $b.Margin = '0,0,6,6'; $b.BorderThickness = 1; $b.VerticalAlignment = 'Center'
    $b.Background = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb(28, $col.R, $col.G, $col.B))
    $b.BorderBrush = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb(85, $col.R, $col.G, $col.B))
    $t = [Windows.Controls.TextBlock]::new()
    $t.FontSize = 11; $t.FontWeight = 'SemiBold'; $t.Foreground = $script:bc.ConvertFromString((Tema-Letra $color)); $t.VerticalAlignment = 'Center'
    if ($glifo) {
        $g = [Windows.Documents.Run]::new($glifo); $g.FontFamily = $fuente; $g.BaselineAlignment = 'Center'
        $t.Inlines.Add($g); $t.Inlines.Add(([Windows.Documents.Run]::new(' ')))
    }
    $t.Inlines.Add(([Windows.Documents.Run]::new((Con-Enie $texto))))
    $b.Child = $t
    if ($tip) { $b.ToolTip = (Con-Enie $tip); [Windows.Controls.ToolTipService]::SetInitialShowDelay($b, 150) }
    return $b
}

# Texto de "Ver detalles" de una tarjeta: avisos con su explicacion, a favor y en contra
function Detalles-Tarjeta($it, [string]$clave, $adv, $drv) {
    $d = [Windows.Controls.TextBlock]::new()
    $d.TextWrapping = 'Wrap'; $d.FontSize = 12.5; $d.Foreground = (Pincel '#C3C8D0'); $d.LineHeight = 19
    if ($drv) {
        $ri = [Windows.Documents.Run]::new(([string][char]0xE896)); $ri.FontFamily = 'Segoe MDL2 Assets'; $ri.Foreground = (Pincel $ColorDrv); $ri.BaselineAlignment = 'Center'
        $r1 = [Windows.Documents.Run]::new((' ' + (Con-Enie 'Necesita drivers: '))); $r1.Foreground = (Pincel $ColorDrv); $r1.FontWeight = 'SemiBold'
        $d.Inlines.Add($ri); $d.Inlines.Add($r1); $d.Inlines.Add(([Windows.Documents.Run]::new((Con-Enie $drv))))
    }
    if ($adv) { Agregar-Linea $d 'Puede dar problemas: ' '#E5B567' $adv }
    if ($SinVuelta.Contains($clave)) { Agregar-Linea $d 'SIN VUELTA ATRAS: ' '#F28B82' ($SinVuelta[$clave] + ' ' + 'Antes de aplicarla, la app te pregunta.') }
    if ($AvisosXbox.Contains($clave)) { Agregar-Linea $d 'Xbox, Game Pass y Minecraft: ' '#E5B567' ($AvisosXbox[$clave] + ' ' + 'Antes de aplicarla, la app te pregunta.') }
    if ($AvisosCelular.Contains($clave)) { Agregar-Linea $d 'Celular unido a la PC: ' '#E5B567' ($AvisosCelular[$clave] + ' ' + 'Antes de aplicarla, la app te pregunta.') }
    if (-not $it.ConR) { Agregar-Linea $d 'No tiene restablecimiento: ' '#E5B567' 'lo que haga no se puede volver atras desde la app.' }
    if ($d.Inlines.Count -gt 0) { $d.Inlines.Add(([Windows.Documents.LineBreak]::new())) }
    Agregar-Linea $d 'A favor: ' '#81C995' $it.Favor
    Agregar-Linea $d 'En contra: ' '#F28B82' $it.Contra
    return $d
}

# Eventos de cada tarjeta (armados una sola vez, ver Nueva-Caja)
$script:HTarjCasilla = [Windows.RoutedEventHandler]{ Casilla-Click $this }
# Tocar en cualquier parte de la tarjeta marca o desmarca la opcion (menos en sus botones)
$script:HTarjToque = [Windows.Input.MouseButtonEventHandler]{
    param($s, $e)
    $o = $e.OriginalSource
    while ($o -and ($o -ne $s)) {
        if (($o -is [Windows.Controls.Primitives.ButtonBase]) -or ($o -is [Windows.Controls.Primitives.TextBoxBase])) { return }
        $o = $(if ($o -is [Windows.Media.Visual]) { [Windows.Media.VisualTreeHelper]::GetParent($o) } else { $o.Parent })
    }
    $c = $s.Tag.Cb
    if ((-not $c) -or (-not $c.IsEnabled)) { return }
    $c.IsChecked = -not ($c.IsChecked -eq $true)
    Casilla-Click $c
    $e.Handled = $true
}
$script:HTarjDetalles = [Windows.RoutedEventHandler]{
    $t = $this.Tag
    if ($null -eq $t.Det.Child) { $t.Det.Child = (Detalles-Tarjeta $t.It $t.Clave $t.Adv $t.Drv) }
    $abrir = ($t.Det.Visibility -ne 'Visible')
    $t.Det.Visibility = $(if ($abrir) { 'Visible' } else { 'Collapsed' })
    $t.Res.MaxHeight = $(if ($abrir) { [double]::PositiveInfinity } else { 36 })
    $this.Content = (Con-Enie $(if ($abrir) { 'Ocultar detalles' } else { 'Ver detalles' }))
}
# Tarjeta de una opcion, compacta: titulo con el interruptor a la derecha, lo que hace en dos renglones y abajo las etiquetas
# (estado y avisos). "Ver detalles" despliega lo que ganas, lo que perdes y el detalle de cada aviso.
function Nueva-Tarjeta($it, $casillas, [bool]$marcada, [string]$pagina) {
    $clave = $pagina + '|' + $it.Id
    $adv = $Advertencias[$clave]
    if (-not $adv) { $adv = $AdvDisp[$clave] }
    $drv = $Drivers[$clave]
    $card = Nueva-Caja
    $card.Padding = '16,14,14,10'
    $sp = [Windows.Controls.StackPanel]::new()
    $pb = Nueva-Pill
    $pb.Margin = '0,0,6,6'
    $cb = [Windows.Controls.CheckBox]::new()
    $cb.Style = $win.FindResource('Interruptor')
    # El titulo es un solo texto que baja de renglon; los iconos van al final del texto
    $tit = Nuevo-Texto $it.Titulo 14.5 '#FFFFFF' $true
    $tit.LineHeight = 20
    # Favoritas: estrella antes del nombre (aparte, asi el nombre se sigue traduciendo entero)
    if ($Favoritas.ContainsKey($clave) -and $tit.Inlines.FirstInline) {
        $st = [Windows.Documents.Run]::new(($Estrella + ' ')); $st.FontFamily = 'Segoe UI Emoji'
        $tit.Inlines.InsertBefore($tit.Inlines.FirstInline, $st)
    }
    if ((-not $adv) -and ($pagina -eq 'Gaming') -and ($it.Id -eq 'xb')) {
        $script:XbIcono = Nuevo-Texto $Aviso 14 '#E5B567' $true
        $script:XbIcono.FontFamily = 'Segoe UI Symbol'; $script:XbIcono.Margin = '8,0,0,0'; $script:XbIcono.Visibility = 'Collapsed'
        Icono-EnTitulo $tit $script:XbIcono
    }
    $cb.Content = $tit; $cb.IsChecked = $marcada
    $cb.Tag = $it.Id
    $cb.Add_Click($script:HTarjCasilla)
    # Tocar en cualquier parte de la tarjeta marca o desmarca la opcion (menos en sus botones)
    $card.Cursor = 'Hand'
    $card.Tag.Cb = $cb
    $card.Add_MouseLeftButtonUp($script:HTarjToque)
    $sp.Children.Add($cb) | Out-Null

    # Lo que hace, en dos renglones (entero al abrir los detalles)
    $res = [Windows.Controls.TextBlock]::new()
    # Primero se traduce (la traduccion se busca por el texto tal cual) y despues va la mayuscula del principio
    $hc = [string](Con-Enie ([string]$it.Hace))
    if ($hc) { $hc = $hc.Substring(0, 1).ToUpper() + $hc.Substring(1) }
    $res.Text = $hc
    $res.TextWrapping = 'Wrap'; $res.TextTrimming = 'WordEllipsis'; $res.FontSize = 12.5; $res.LineHeight = 18; $res.MaxHeight = 36
    $res.Foreground = (Pincel '#9AA0A6'); $res.Margin = '0,6,0,0'
    $sp.Children.Add($res) | Out-Null

    # Detalles (cerrados): avisos con su explicacion, a favor y en contra. El texto se arma la primera vez que los abris
    # (casi nunca se abren todos y armarlos para cada tarjeta demoraba la apertura de la app)
    $det = [Windows.Controls.Border]::new()
    $det.Margin = '0,10,0,2'; $det.Padding = '12,9'; $det.CornerRadius = 8; $det.Background = (Pincel '#1E2129'); $det.Visibility = 'Collapsed'
    $sp.Children.Add($det) | Out-Null

    if ($pagina -eq 'Gaming' -and $it.Id -in 'afi', 'xb') {
        $ct = [Windows.Controls.TextBlock]::new()
        $ct.TextWrapping = 'Wrap'; $ct.FontSize = 12.5; $ct.Foreground = (Pincel '#C3C8D0'); $ct.Margin = '0,8,0,0'; $ct.LineHeight = 19; $ct.Visibility = 'Collapsed'
        $script:CpuTxt[$it.Id] = $ct
        $sp.Children.Add($ct) | Out-Null
    }

    # Aviso de "no disponible" (version de Windows, edicion, hardware o el punto de restauracion)
    $nb = Nota '' '#E5B567' '0,6,0,0'
    $nb.Visibility = 'Collapsed'
    $sp.Children.Add($nb) | Out-Null

    if ($pagina -eq 'Gaming' -and $it.Id -in 'usb', 'nic', 'nim') {
        $qd = $(if ($it.Id -eq 'usb') { 'usb' } else { 'red' })
        $tn = Nota '' '#C3C8D0' '0,8,0,0'
        $script:NotasDisp[$qd].Add($tn)
        $sp.Children.Add($tn) | Out-Null
        $bD = Nuevo-Boton $(if ($qd -eq 'usb') { 'Elegir dispositivos' } else { 'Elegir placas de red' })
        $bD.HorizontalAlignment = 'Left'; $bD.Tag = $qd
        $bD.Add_Click({ Elegir-Dispositivos ([string]$this.Tag) })
        $sp.Children.Add($bD) | Out-Null
    }
    if ($pagina -eq 'Gaming' -and $it.Id -eq 'qos') {
        $sp.Children.Add((Nota 'Tiene su propia lista de juegos. Los que instales despues se suman solos. Para que sirva, tu router o tu WiFi tienen que respetar la marca de prioridad (casi todos los WiFi lo hacen con WMM).' '#60A5FA' '0,8,0,0')) | Out-Null
        $tj = Nota '' '#C3C8D0' '0,4,0,0'
        $script:TxtJuegos['qos'] = $tj
        $sp.Children.Add($tj) | Out-Null
        $bJ = Nuevo-Boton 'Editar mis juegos'
        $bJ.HorizontalAlignment = 'Left'; $bJ.Tag = 'qos'
        $bJ.Add_Click({ Editar-Juegos ([string]$this.Tag) $true | Out-Null })
        $sp.Children.Add($bJ) | Out-Null
    }
    if ($pagina -eq 'Gaming' -and $it.Id -in 'pri', 'afi') {
        $txtNota = $(if ($it.Id -eq 'pri') { 'Tiene su propia lista de juegos. Los que instales despues se suman solos.' } else { 'Tiene su propia lista de juegos. Los que instales despues se suman solos. Tu procesador se detecta solo.' })
        $sp.Children.Add((Nota $txtNota '#60A5FA' '0,8,0,0')) | Out-Null
        $tj = Nota '' '#C3C8D0' '0,4,0,0'
        $script:TxtJuegos[$it.Id] = $tj
        $sp.Children.Add($tj) | Out-Null
        if ($it.Id -eq 'afi') {
            $script:TxtFondo = Nota '' '#C3C8D0' '0,2,0,0'
            $sp.Children.Add($script:TxtFondo) | Out-Null
        }
        $fila = [Windows.Controls.WrapPanel]::new()
        $bJ = Nuevo-Boton 'Editar mis juegos'
        $bJ.Tag = $it.Id
        $bJ.Add_Click({ Editar-Juegos ([string]$this.Tag) $true | Out-Null })
        $fila.Children.Add($bJ) | Out-Null
        if ($it.Id -eq 'afi') {
            $bF = Nuevo-Boton 'Editar programas de fondo'
            $bF.Add_Click({ Editar-Fondo $true | Out-Null })
            $fila.Children.Add($bF) | Out-Null
        }
        $sp.Children.Add($fila) | Out-Null
        $estadoTxt = Nota '' '#81C995' '0,8,0,0'
        if ($it.Id -eq 'pri') { $script:PrioTexto = $estadoTxt } else { $script:AfiTexto = $estadoTxt }
        $sp.Children.Add($estadoTxt) | Out-Null
    }

    if ($pagina -eq 'Gaming' -and $it.Id -eq 'fso') {
        $script:TxtFso = Nota '' '#C3C8D0' '0,8,0,0'
        $sp.Children.Add($script:TxtFso) | Out-Null
        $fila = [Windows.Controls.WrapPanel]::new()
        $bE = Nuevo-Boton 'Elegir juegos'
        $bE.Add_Click({ Editar-Fso })
        $fila.Children.Add($bE) | Out-Null
        $sp.Children.Add($fila) | Out-Null
    }

    if ($pagina -eq 'Gaming' -and $it.Id -eq 'foc') {
        $script:TxtFoco = Nota '' '#C3C8D0' '0,8,0,0'
        $sp.Children.Add($script:TxtFoco) | Out-Null
        $fila = [Windows.Controls.WrapPanel]::new()
        $bM = Nuevo-Boton 'Editar juegos del Modo foco'
        $bM.Add_Click({ Editar-Foco })
        $fila.Children.Add($bM) | Out-Null
        $sp.Children.Add($fila) | Out-Null
    }

    # Pie: estado y avisos a la izquierda, "Ver detalles" a la derecha
    $pie = [Windows.Controls.DockPanel]::new()
    $pie.Margin = '0,10,0,0'; $pie.LastChildFill = $true
    $bd = [Windows.Controls.Button]::new()
    $bd.Style = $win.FindResource('Enlace'); $bd.VerticalAlignment = 'Top'; $bd.Margin = '6,0,-4,0'
    $bd.Content = (Con-Enie 'Ver detalles')
    $bd.Tag = @{ Det = $det; Res = $res; It = $it; Clave = $clave; Adv = $adv; Drv = $drv }
    $bd.Add_Click($script:HTarjDetalles)
    [Windows.Controls.DockPanel]::SetDock($bd, 'Right')
    $pie.Children.Add($bd) | Out-Null
    $chips = [Windows.Controls.WrapPanel]::new()
    $chips.Children.Add($pb) | Out-Null
    if ($drv) { $chips.Children.Add((Nuevo-Chip 'Necesita drivers' $ColorDrv $drv ([string][char]0xE896) 'Segoe MDL2 Assets')) | Out-Null }
    if ($adv) { $chips.Children.Add((Nuevo-Chip 'Puede dar problemas' '#E5B567' $adv $Aviso)) | Out-Null }
    if ($SinVuelta.Contains($clave)) { $chips.Children.Add((Nuevo-Chip 'Sin vuelta atras' '#F28B82' $SinVuelta[$clave] $Aviso)) | Out-Null }
    if ($AvisosXbox.Contains($clave)) { $chips.Children.Add((Nuevo-Chip 'Afecta a Xbox' '#E5B567' $AvisosXbox[$clave] '')) | Out-Null }
    if ($AvisosCelular.Contains($clave)) { $chips.Children.Add((Nuevo-Chip 'Afecta al celular' '#E5B567' $AvisosCelular[$clave] '')) | Out-Null }
    if ((-not $it.ConR) -and (-not $SinVuelta.Contains($clave))) { $chips.Children.Add((Nuevo-Chip 'Sin restablecer' '#E5B567' 'Lo que haga no se puede volver atras desde la app.' '')) | Out-Null }
    if ($Favoritas.ContainsKey($clave)) { $chips.Children.Add((Nuevo-Chip $Favoritas[$clave] '#60A5FA' '' '')) | Out-Null }
    $pie.Children.Add($chips) | Out-Null
    $sp.Children.Add($pie) | Out-Null

    # Si tiene las dos cosas gana el color de drivers (es lo mas importante)
    if ($drv) { Caja-Borde $card $ColorDrv } elseif ($adv) { Caja-Borde $card '#E5B567' }
    # Lo que encuentra la barra de busqueda (ya traducido)
    $card.Tag.Busca = Datos-Busqueda (Con-Enie $it.Titulo) (Con-Enie $it.Seccion) ((@($it.Hace, $it.Favor, $it.Contra, $adv, $drv) | Where-Object { $_ } | ForEach-Object { Con-Enie $_ }) -join ' ')
    $card.Child = $sp
    $casillas[$it.Id] = $cb
    if ($pagina) {
        $script:Pills[$clave] = $pb
        $script:Tarjetas[$clave] = @{ Card = $card; Cb = $cb; Nota = $nb; ConR = [bool]$it.ConR }
        [Windows.Controls.ToolTipService]::SetShowOnDisabled($cb, $true)
        [Windows.Controls.ToolTipService]::SetShowOnDisabled($card, $true)
    }
    return $card
}

function Actualizar-Resumenes {
    try { Actualizar-NotasDisp } catch { }
    $L = Leer-Listas
    foreach ($k in $script:TxtJuegos.Keys) { $script:TxtJuegos[$k].Text = (Con-Enie (Resumen-De (Cat-Juegos) $L[$k] 'Tus juegos')) }
    if ($script:TxtFondo) { $script:TxtFondo.Text = (Con-Enie (Resumen-De $AfiFondoCat $L.fondo 'Programas de fondo')) }
    if ($script:TxtFso) {
        $fs = Leer-Lista-Fso
        $nd = @($script:JuegosDet | Where-Object { $_.Proc }).Count
        $script:TxtFso.Text = $(if ($null -eq $fs) { if ($nd -gt 0) { [string]::Format((Con-Enie 'Pantalla completa real en todos los juegos que se detectan ({0}). Toca "Elegir juegos" para elegir cuales.'), $nd) } else { Con-Enie 'Pantalla completa real en todos los juegos que se detectan. Toca "Elegir juegos" para elegir cuales.' } } else { Con-Enie (Resumen-De (Cat-JuegosFso) $fs 'Pantalla completa real en') })
    }
    if ($script:TxtFoco) {
        $tf = $(if ($null -eq $L.foco) { 'Se activa con cualquier juego a pantalla completa.' } else { Resumen-De (Cat-Juegos) $L.foco 'Se activa solo en' })
        $script:TxtFoco.Text = (Con-Enie $tf)
    }
}

# Emoji de cada categoria (va donde antes estaba la barrita vertical). Se arma con el codigo para que el archivo siga en ASCII.
$EmojiSec = @{
    'APPS Y PROCESOS EN SEGUNDO PLANO' = 0x1F504; 'EFECTOS VISUALES Y FLUIDEZ' = 0x2728; 'ALMACENAMIENTO Y MEMORIA' = 0x1F4BE
    'ACTUALIZACIONES Y STORE' = 0x1F4E6; 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA' = 0x1F6E0; 'SEGURIDAD' = 0x1F6E1
    'APPS, NAVEGADORES E IA' = 0x1F310; 'PRIVACIDAD Y TELEMETRIA' = 0x1F512; 'INTERFAZ Y COMODIDAD' = 0x1F3A8
    'PUNTOS DE RESTAURACION' = 0x23EA; 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)' = 0x1F5D1
    'GRAFICOS' = 0x1F5A5; 'MODO JUEGO Y GAME BAR' = 0x1F3AE; 'CPU Y PRIORIDAD' = 0x26A1; 'PROCESADOR' = 0x1F525; 'PLAN DE ENERGIA' = 0x1F50B
    'LIMPIEZA DE RAM (STANDBY LIST)' = 0x1F9F9; 'SEGURIDAD (MAS RENDIMIENTO)' = 0x1F6E1; 'TEMPORIZADOR Y LATENCIA' = 0x23F1
    'ENERGIA Y RED' = 0x1F4F6; 'MOUSE' = 0x1F5B1; 'DNS' = 0x1F9ED; 'TECLADO' = 0x2328; 'SONIDO' = 0x1F50A
    'BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR' = 0x1F50D; 'AJUSTES EXTRA' = 0x2795
    'ESPACIO RAPIDO (SIN RIESGO)' = 0x1F9F9; 'CACHE DE PROGRAMAS' = 0x1F4E6; 'SISTEMA DE WINDOWS' = 0x1FA9F
    'RESTOS Y ARCHIVOS TUYOS (CUIDADO CON LAS PARTIDAS GUARDADAS)' = 0x26A0; 'DEBLOAT Y OPTIMIZACION' = 0x1F680; 'COMPETITIVO' = 0x1F3AF; 'RAM Y CPU AL MINIMO' = 0x1FAB6
}
# Pone el emoji de la categoria al principio de un titulo (en su propia letra, asi se ve igual en todas las PCs)
function Poner-Emoji($tb, [string]$nombre) {
    $cp = $EmojiSec[$nombre.ToUpper()]; if (-not $cp) { $cp = 0x1F539 }
    $r = New-Object Windows.Documents.Run(([char]::ConvertFromUtf32($cp) + '  ')); $r.FontFamily = 'Segoe UI Emoji'
    if ($tb.Inlines.FirstInline) { $tb.Inlines.InsertBefore($tb.Inlines.FirstInline, $r) } else { $tb.Inlines.Add($r) }
}
# Recuadro de una categoria: mismo radio y fondo que las tarjetas, con un tinte muy leve del color de la categoria y borde de ese color.
# Envuelve el encabezado y su grilla; si la categoria se pliega queda solo el encabezado, con las esquinas redondeadas.
function Nuevo-Marco([string]$color) {
    $c = Color-Tema $color
    $f = Color-Tema '#2B2B31'
    $m = New-Object Windows.Controls.Border
    $m.CornerRadius = 8; $m.BorderThickness = 1; $m.Padding = '10,4,2,4'; $m.Margin = '0,0,8,10'; $m.Tag = 'Marco'
    $mez = { param($a, $b) [byte][math]::Round($a * 0.93 + $b * 0.07) }
    $m.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(10, $c.R, $c.G, $c.B))
    $m.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(45, $c.R, $c.G, $c.B))
    return $m
}

function Nueva-Seccion([string]$t, [string]$color) {
    if ($color) { $tb = Nuevo-Texto ((Con-Enie $t).ToUpper()) 13 $color $true; Poner-Emoji $tb $t; $tb.Margin = '2,16,0,8' }
    else { $tb = Nuevo-Texto ((Con-Enie $t).ToUpper()) 12 '#7D8590' $true; $tb.Margin = '2,12,0,8' }
    # La busqueda esconde los titulos de seccion que quedan sin resultados
    $tb.Tag = 'Seccion'
    return $tb
}

# ------------------------------------------------------------
# Categorias que se pliegan (Debloat y Gaming). El encabezado es un ToggleButton: se usa con el mouse o con el teclado
# (Tab para llegar, Espacio o Enter para plegar o desplegar). Muestra una flecha, el nombre, cuantas opciones tiene y
# cuantas marcaste. Su Tag lleva Seccion = $true para que la busqueda lo trate como titulo de seccion.
# Lo plegado se guarda en app_config.txt como plegadas=Debloat|NOMBRE;Gaming|NOMBRE (nombres internos en espanol, no cambian
# con el idioma). Si la clave no esta, o un nombre ya no existe (una categoria renombrada), se ignora: todo arranca desplegado.
# Plegar solo esconde: lo marcado sigue marcado y se aplica igual (el encabezado avisa cuantas marcaste).
# ------------------------------------------------------------
$script:Plegadas = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
foreach ($x in (([string](Leer-Config)['plegadas']) -split ';')) { if ($x.Trim() -match '^(Debloat|Gaming)\|[A-Z0-9 ,()]{1,60}$') { [void]$script:Plegadas.Add($x.Trim()) } }
$script:CabDe = New-Object 'System.Collections.Generic.Dictionary[object,object]'   # casilla -> encabezado de su categoria
function Guardar-Plegadas { Guardar-Config 'plegadas' (@($script:Plegadas | Sort-Object) -join ';') }
function Es-Plegable($h) { return (($h -is [Windows.Controls.Primitives.ToggleButton]) -and ($h.Tag -is [hashtable]) -and $h.Tag.Seccion) }

function Nueva-SeccionPlegable([string]$pagina, [string]$nombre, [string]$color, $grilla) {
    if (-not $script:PlantillaCabeza) {
        $x = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="ToggleButton">
  <Border x:Name="B" Background="Transparent" BorderBrush="Transparent" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
    <ContentPresenter VerticalAlignment="Center"/>
  </Border>
  <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#14FFFFFF"/></Trigger>
    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="FOCO"/></Trigger>
  </ControlTemplate.Triggers>
</ControlTemplate>
'@
        $script:PlantillaCabeza = [Windows.Markup.XamlReader]::Parse(((Tema-Texto $x) -replace 'FOCO', (Tema-Letra '#60A5FA')))
    }
    $b = New-Object Windows.Controls.Primitives.ToggleButton
    $b.Template = $script:PlantillaCabeza
    $b.FocusVisualStyle = $null
    $b.Cursor = 'Hand'
    $b.HorizontalAlignment = 'Stretch'; $b.HorizontalContentAlignment = 'Left'
    $b.Margin = '0,0,8,4'; $b.Padding = '4,5,8,5'
    $fila = New-Object Windows.Controls.WrapPanel
    $chev = Nuevo-Texto '' 11 $color $true
    $chev.FontFamily = 'Segoe MDL2 Assets'; $chev.VerticalAlignment = 'Center'; $chev.Margin = '0,1,8,0'; $chev.TextWrapping = 'NoWrap'
    $tit = Nuevo-Texto ((Con-Enie $nombre).ToUpper()) 13 $color $true
    Poner-Emoji $tit $nombre
    $tit.VerticalAlignment = 'Center'; $tit.TextWrapping = 'NoWrap'
    $cuenta = New-Object Windows.Controls.TextBlock
    $cuenta.FontSize = 12; $cuenta.VerticalAlignment = 'Center'; $cuenta.Margin = '12,1,0,0'; $cuenta.TextWrapping = 'NoWrap'
    foreach ($e in $chev, $tit, $cuenta) { $fila.Children.Add($e) | Out-Null }
    $b.Content = $fila
    $clave = $pagina + '|' + $nombre
    $b.Tag = @{ Seccion = $true; Clave = $clave; Nombre = (Con-Enie $nombre); Grid = $grilla; Chev = $chev; Cuenta = $cuenta; Cbs = (New-Object System.Collections.Generic.List[object]); CuentaTxt = ''; Plegada = [bool]($script:Plegadas -and $script:Plegadas.Contains($clave)); PlegadaBusca = $false }
    # Checked/Unchecked y no Click: asi tambien anda con un lector de pantalla (UI Automation cambia IsChecked sin hacer clic).
    # Cuando la app cambia la flecha por su cuenta (Cabeza-Flecha) se ignora.
    $b.Add_Checked({ if (-not $script:CabezaQuieta) { Cabeza-Click $this } })
    $b.Add_Unchecked({ if (-not $script:CabezaQuieta) { Cabeza-Click $this } })
    return $b
}

# La flecha y lo que lee un lector de pantalla (abajo = desplegada, a la derecha = plegada)
function Cabeza-Flecha($cab, [bool]$abierta) {
    $script:CabezaQuieta = $true
    try { $cab.IsChecked = $abierta } finally { $script:CabezaQuieta = $false }
    $cab.Tag.Chev.Text = [string][char]$(if ($abierta) { 0xE70D } else { 0xE76C })
    $cab.ToolTip = (Con-Enie $(if ($abierta) { 'Plegar categoria' } else { 'Desplegar categoria' }))
    [Windows.Automation.AutomationProperties]::SetName($cab, ($cab.Tag.Nombre + '. ' + $cab.Tag.CuentaTxt))
}

# Fuera de la busqueda manda lo que elegiste (y se guarda); mientras buscas, plegar es solo para esa busqueda
function Cabeza-Mostrar($cab) {
    $pl = $(if ($script:Buscando) { $cab.Tag.PlegadaBusca } else { $cab.Tag.Plegada })
    $cab.Tag.Grid.Visibility = $(if ($pl) { 'Collapsed' } else { 'Visible' })
    Cabeza-Flecha $cab (-not $pl)
}
function Cabeza-Click($cab) {
    $abierta = ($cab.IsChecked -eq $true)
    if ($script:Buscando) { $cab.Tag.PlegadaBusca = -not $abierta }
    else {
        $cab.Tag.Plegada = -not $abierta
        if ($abierta) { [void]$script:Plegadas.Remove($cab.Tag.Clave) } else { [void]$script:Plegadas.Add($cab.Tag.Clave) }
        Guardar-Plegadas
    }
    Cabeza-Mostrar $cab
}

# "12 opciones - 3 marcadas": las marcadas en celeste, para que se vean aunque la categoria este plegada
function Cabeza-Cuenta($cab) {
    if (-not $cab) { return }
    $t = $cab.Tag; $n = $t.Cbs.Count; $m = 0
    foreach ($c in $t.Cbs) { if ($c.IsChecked -eq $true) { $m++ } }
    $tb = $t.Cuenta
    $tb.Inlines.Clear()
    $s1 = $(if ($n -eq 1) { Con-Enie '1 opcion' } else { [string]::Format((Con-Enie '{0} opciones'), $n) })
    $r1 = New-Object Windows.Documents.Run($s1)
    $r1.Foreground = (Pincel '#7D8590')
    $tb.Inlines.Add($r1)
    $t.CuentaTxt = $s1
    if ($m -gt 0) {
        $s2 = $(if ($m -eq 1) { Con-Enie '1 marcada' } else { [string]::Format((Con-Enie '{0} marcadas'), $m) })
        $r2 = New-Object Windows.Documents.Run('  ' + [string][char]0x00B7 + '  ' + $s2)
        $r2.Foreground = $script:bc.ConvertFromString((Tema-Letra '#60A5FA')); $r2.FontWeight = 'SemiBold'
        $tb.Inlines.Add($r2)
        $t.CuentaTxt = $s1 + ', ' + $s2
    }
    # Lo que lee un lector de pantalla: nombre, cuantas opciones y cuantas marcadas
    [Windows.Automation.AutomationProperties]::SetName($cab, ($t.Nombre + '. ' + $t.CuentaTxt))
}

# --- Paginas de opciones (Debloat y Gaming) ---
$Casillas = @{ Debloat = @{}; Gaming = @{} }
$Paginas = @{}
$TitulosChequeo = @{}
# ------------------------------------------------------------
# ORDEN POR IMPACTO (v1.0.13). Arriba va lo que mas rendimiento real da y abajo lo marginal, la comodidad y la privacidad.
# No hay porcentajes: cuanto gana cada ajuste depende de la PC. El criterio, de mas a menos:
#   1. Rendimiento mientras jugas o usas la PC: en Gaming lo que cambia FPS, tirones o frametime (graficos, grabacion y
#      Game Bar, CPU, procesador, plan de energia, RAM, seguridad); en Debloat lo que deja RAM, CPU y disco libres todo
#      el tiempo (procesos de fondo, efectos visuales, memoria, actualizaciones de fondo, servicios).
#   2. Latencia y respuesta: temporizador, red, mouse y DNS (bajan el ping o la demora, no suben los FPS).
#   3. Comodidad, interfaz y privacidad: no cambian el rendimiento (en gris).
#   A igual nivel va primero lo seguro y despues lo que tiene riesgo (seguridad, extremos, sin vuelta atras).
# Las categorias de Debloat VERSION DE WINDOWS, DRIVERS y CUENTA son herramientas: la app no las muestra aca.
# Cada categoria lleva su color: celeste (rendimiento), rojo (riesgo), gris (comodidad o privacidad).
# ------------------------------------------------------------
$OrdenSec = @{
    Debloat = @(
        @('APPS Y PROCESOS EN SEGUNDO PLANO', '#60A5FA'),            # 1: RAM y CPU libres todo el tiempo
        @('EFECTOS VISUALES Y FLUIDEZ', '#60A5FA'),                  # 1: menos trabajo para la placa de video y el Explorador
        @('ALMACENAMIENTO Y MEMORIA', '#60A5FA'),                    # 1: RAM y disco
        @('ACTUALIZACIONES Y STORE', '#60A5FA'),                     # 1: descargas y reinicios en segundo plano
        @('SERVICIOS Y FUNCIONES QUE CASI NADIE USA', '#60A5FA'),    # 1: poca RAM cada uno; los extremos van al final
        @('SEGURIDAD', '#60A5FA'),                                   # 1 con riesgo: BitLocker
        @('APPS, NAVEGADORES E IA', '#60A5FA'),                      # 1-3: apps basura, navegadores e IA
        @('PRIVACIDAD Y TELEMETRIA', '#9AA0A6'),                     # 3
        @('INTERFAZ Y COMODIDAD', '#9AA0A6'),                        # 3
        @('PUNTOS DE RESTAURACION', '#60A5FA'),                      # apagarlos libera disco pero quita la red de seguridad
        @('BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)', '#F28B82'), # sin vuelta atras: siempre al final
        @('VERSION DE WINDOWS', '#60A5FA'), @('DRIVERS', '#60A5FA'), @('CUENTA', '#9AA0A6'), @('CONFIRMAR CAMBIO DE CUENTA', '#9AA0A6'))
    Gaming = @(
        @('GRAFICOS', '#60A5FA'),                          # 1: como la placa de video presenta los cuadros
        @('MODO JUEGO Y GAME BAR', '#60A5FA'),             # 1: grabacion de fondo y Game Bar
        @('CPU Y PRIORIDAD', '#60A5FA'),                   # 1: nucleos y prioridad para el juego
        @('PROCESADOR', '#60A5FA'),                        # 1 con costo: mas calor y consumo
        @('PLAN DE ENERGIA', '#60A5FA'),                   # 1 con costo: mas calor y consumo
        @('LIMPIEZA DE RAM (STANDBY LIST)', '#60A5FA'),    # 1: solo con la RAM justa
        @('SEGURIDAD (MAS RENDIMIENTO)', '#F28B82'),       # 1 con riesgo: VBS e integridad de memoria
        @('TEMPORIZADOR Y LATENCIA', '#60A5FA'),           # 2
        @('ENERGIA Y RED', '#60A5FA'),                     # 2: microcortes y ping
        @('WIFI', '#60A5FA'),                              # 2: ping parejo por WiFi (sin cable)
        @('MOUSE', '#60A5FA'),                             # 2: punteria, no FPS
        @('DNS', '#60A5FA'),                               # 2: no baja el ping en partida
        @('TECLADO', '#9AA0A6'), @('SONIDO', '#9AA0A6'),   # 3: comodidad en partida
        @('BUSQUEDA, ALMACENAMIENTO Y EXPLORADOR', '#9AA0A6'), @('AJUSTES EXTRA', '#9AA0A6'))
}
# Dentro de cada categoria las opciones van en este orden (de mas a menos impacto, con el mismo criterio). La categoria de
# cada una la dice su Seccion en Debloat.ps1 y Gaming.ps1. Si falta una, va al final de su categoria y
# tests\Verificar-Opciones.ps1 avisa. El orden en que se APLICAN no cambia: es el de los scripts.
$OrdenOpc = @{
    Debloat = @(
        # Apps y procesos en segundo plano: primero lo que se abre solo y mas RAM ocupa
        'ini', 'apps', 'svh', 'ofb', 'nvx', 'upd', 'tsk', 'nvt',
        # Efectos visuales y fluidez
        'fx', 'trn', 'thm', 'rap', 'sud',
        # Almacenamiento y memoria
        'mc', 'hib', 'resv', 'fsb',
        # Actualizaciones y Store: lo que descarga en medio de una partida primero; lo peligroso al final
        'do', 'su', 'wud', 'wup', 'wus', 'str', 'msx',
        # Servicios y funciones: lo comun y seguro primero, los extremos al final
        'sv', 'rsv', 'old', 'xbs', 'rmin', 'bt', 'leg', 'apl', 'ter', 'usv', 'cdps', 'tkb', 'tim',
        # Seguridad: LLMNR y NetBIOS suman proteccion; BitLocker la quita
        'llm', 'bl',
        # Apps, navegadores e IA: borrar apps basura es lo que mas libera
        'db', 'eb', 'ia', 'iap', 'iao', 'rc', 'chr',
        # Privacidad y telemetria: primero lo que ademas corre en segundo plano (servicios y tareas)
        'tel', 'tp', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'cdp', 'clh', 'wer',
        # Interfaz y comodidad
        'ad', 'bng', 'wg', 'tvb', 'et', 'cmc', 'cal', 'sch', 'cam',
        # Puntos de restauracion y lo que borra partes de Windows (de mas a menos espacio liberado; el entorno de recuperacion al final)
        'rpo', 'rbs', 'drs', 'dfe', 'dvm', 'lang', 'acc', 'dold', 'dball', 'wre'
    )
    Gaming = @(
        # Graficos: HAGS hace falta para el Frame Generation; MPO solo arregla problemas; PcaSvc es comodidad
        'gf', 'fso', 'msi', 'mpo', 'pca',
        # Modo juego y Game Bar: la grabacion de fondo es la que come FPS; el Modo Xbox no cambia FPS
        'dvr', 'gm', 'xb', 'notif', 'xm', 'xbt',
        # CPU y prioridad: afinidad y prioridad alta antes que los de efecto chico
        'afi', 'pri', 'pj',
        # Procesador y plan de energia
        'cpu', 'idle', 'll', 'pw', 'nb', 'fst', 'slp', 'lid', 'abr',
        # RAM
        'ram', 'sm',
        # Seguridad: VBS e integridad de memoria son las que mas FPS dan; Spectre solo en procesadores viejos y es la mas peligrosa
        'vbs', 'mi', 'spc', 'avl',
        # Latencia, red, mouse y DNS (los ajustes forzados del reloj primero: con HPET forzado se pierden FPS)
        'bcd', 'tr', 'pe', 'usb', 'nic', 'nim', 'dup', 'wf', 'qos', 'wub', 'nag', 'wps', 'wro', 'w5g', 'ms', 'vpf', 'dns',
        # Comodidad
        'tk', 'kbr', 'dtk', 'foc', 'du', 'mae', 'wsr', 'stg', 'ext', 'hid', 'md'
    )
}
$script:HCabCuenta = [Windows.RoutedEventHandler]{ Cabeza-Cuenta $script:CabDe[$this] }
foreach ($k in 'Debloat', 'Gaming') {
    $sp = New-Object Windows.Controls.StackPanel
    $orden = @($OrdenSec[$k])
    $prio = @($OrdenOpc[$k])
    $secs = @($Opciones[$k] | ForEach-Object { $_.Seccion } | Select-Object -Unique)
    $secs = @($secs | ForEach-Object -Begin { $n = 0 } -Process { $pos = -1; for ($q = 0; $q -lt $orden.Count; $q++) { if ($orden[$q][0] -eq $_) { $pos = $q; break } }; [pscustomobject]@{ Nombre = $_; Pos = $(if ($pos -lt 0) { 1000 + $n } else { $pos }); Color = $(if ($pos -ge 0) { $orden[$pos][1] } else { '#7D8590' }) }; $n++ } | Sort-Object Pos)
    foreach ($s in $secs) {
        $ug = Nueva-Grilla 3 380
        $cab = Nueva-SeccionPlegable $k $s.Nombre $s.Color $ug
        $marco = Nuevo-Marco $s.Color
        $dentro = New-Object Windows.Controls.StackPanel
        $dentro.Children.Add($cab) | Out-Null
        $marco.Child = $dentro
        $cab.Tag.Marco = $marco
        $sp.Children.Add($marco) | Out-Null
        # Orden por impacto ($OrdenOpc); las que no estan en la lista quedan al final, en el orden del script
        $its = @($Opciones[$k] | Where-Object { $_.Seccion -eq $s.Nombre } | ForEach-Object -Begin { $n = 0 } -Process { $p = [array]::IndexOf($prio, [string]$_.Id); [pscustomobject]@{ It = $_; Pos = $(if ($p -lt 0) { 1000 + $n } else { $p }) }; $n++ } | Sort-Object Pos | ForEach-Object { $_.It })
        foreach ($it in $its) {
            $tj = Nueva-Tarjeta $it $Casillas[$k] $false $k
            $tj.Margin = '0,0,8,8'
            $ug.Children.Add($tj) | Out-Null
            $TitulosChequeo[$k + '|' + $it.Id] = $it.Titulo
            $cb = $Casillas[$k][$it.Id]
            $cab.Tag.Cbs.Add($cb)
            $script:CabDe[$cb] = $cab
            $cb.Add_Checked($script:HCabCuenta)
            $cb.Add_Unchecked($script:HCabCuenta)
        }
        $dentro.Children.Add($ug) | Out-Null
        Cabeza-Cuenta $cab
        Cabeza-Mostrar $cab
    }
    $Paginas[$k] = $sp
}
# Las apps modernas y las antiguas son opuestas: marcar una desmarca la otra
if ($Casillas.Debloat.ContainsKey('dold') -and $Casillas.Debloat.ContainsKey('dball')) {
    $Casillas.Debloat['dold'].Add_Checked({ $script:Casillas.Debloat['dball'].IsChecked = $false })
    $Casillas.Debloat['dball'].Add_Checked({ $script:Casillas.Debloat['dold'].IsChecked = $false })
}

# Opciones que chocan: con las dos marcadas una anula o contradice a la otra, asi que se pregunta cual dejar.
# Cada una: las dos opciones, por que chocan, 'C' si cuenta tambien cuando la otra ya esta aplicada, y (opcional) cual conviene.
$Conflictos = @(
    @('Debloat|mc',  'Gaming|sm',   'La compresion de memoria necesita SysMain prendido, y "Apagar la precarga de programas" lo apaga.', 'C', 'Con menos de 16 GB de RAM conviene la compresion de memoria. Con 16 GB o mas y un SSD la diferencia es chica: cualquiera de las dos esta bien.'),
    @('Gaming|xb', 'Gaming|dvr', 'Borrar la Game Bar ya apaga las grabaciones en segundo plano.'),
    @('Gaming|ms', 'Gaming|vpf', 'Mouse competitivo deja la velocidad fija en 10 y la otra la ajusta sola segun la resolucion: se pisan.', 'C'),
    @('Gaming|nb', 'Gaming|idle', 'Una prioriza la bateria y la otra impide que los nucleos duerman, tambien a bateria.', 'C'),
    @('Gaming|nb', 'Gaming|tr', 'Una prioriza la bateria y la otra deja el reloj de Windows en 0.5 ms, lo que gasta mas bateria.', 'C'),
    @('Gaming|nb', 'Gaming|pw', 'Una prioriza la bateria y la otra usa el plan Alto rendimiento: objetivos opuestos.', 'C'),
    @('Gaming|nb', 'Gaming|wps', 'Una prioriza la bateria y la otra deja el WiFi sin ahorro de energia, tambien a bateria.', 'C')
)
# Opciones "padre": si apagan algo por completo, sus opciones "hijas" no tienen sentido y quedan en gris (sin cartel).
# Windows Update, Xbox y Microsoft Store. Cuenta si el padre esta marcado o ya aplicado.
$Hijas = [ordered]@{
    'Debloat|wus' = @{ H = @('Debloat|wud', 'Debloat|wup', 'Debloat|do'); M = 'Windows Update esta apagado por completo: esta opcion no hace falta.' }
    'Gaming|xbt'  = @{ H = @('Debloat|xbs', 'Gaming|xm', 'Gaming|xb', 'Gaming|dvr'); M = 'Quitar Xbox completo ya incluye esto.' }
    'Debloat|msx' = @{ H = @('Debloat|str', 'Debloat|su'); M = 'Sin la Microsoft Store esta opcion no hace falta.' }
    'Debloat|hib' = @{ H = @('Gaming|fst'); M = 'Apagar la hibernacion ya apaga el Inicio rapido: esta opcion no hace falta.' }
}
$script:HijasBloq = @{}    # 'Pagina|id' -> motivo (hija de un padre marcado o aplicado)
function Actualizar-Hijas {
    $antes = $script:HijasBloq
    $script:HijasBloq = @{}
    foreach ($pk in $Hijas.Keys) {
        $pp, $pi = $pk -split '\|'
        $cbp = $script:Casillas[$pp][$pi]
        if (-not (($cbp -and ($cbp.IsChecked -eq $true)) -or ($script:Estados[$pk] -eq $true))) { continue }
        foreach ($h in $Hijas[$pk].H) { $script:HijasBloq[$h] = $Hijas[$pk].M }
    }
    foreach ($k in @(@($antes.Keys) + @($script:HijasBloq.Keys) | Select-Object -Unique)) {
        $t0 = $script:Tarjetas[$k]
        if ((-not $t0) -or $script:NoDisp.ContainsKey($k)) { continue }
        if ($script:HijasBloq.ContainsKey($k)) {
            $t0.Cb.IsChecked = $false; $t0.Cb.IsEnabled = $false; $t0.Card.Child.Opacity = 0.5
            $t0.Nota.Text = (Con-Enie $script:HijasBloq[$k]); $t0.Nota.Foreground = (Pincel (Tema-Letra '#E5B567')); $t0.Nota.Visibility = 'Visible'
        } elseif ($antes.ContainsKey($k)) {
            $t0.Cb.IsEnabled = $true; $t0.Card.Child.Opacity = 1; $t0.Nota.Visibility = 'Collapsed'
        }
    }
}

# Opciones que chocan. Un solo cartel por vez: la que ya tenias (marcada o aplicada) contra la nueva, y elegis cual queda.
# Lo que ya elegiste no se vuelve a preguntar (antes el mismo cartel salia otra vez al aplicar y parecia un bucle).
$script:ChoqueOk = New-Object 'System.Collections.Generic.HashSet[string]'
$script:RevisandoChoques = $false
function Revisar-Conflictos([string]$nueva) {
    if ($script:RevisandoChoques) { return }
    $script:RevisandoChoques = $true
    try {
        $pares = @()
        foreach ($c in $script:Conflictos) {
            $a = $c[0]; $b = $c[1]
            if ($nueva -and ($nueva -ne $a) -and ($nueva -ne $b)) { continue }
            if ($nueva -eq $b) { $a, $b = $b, $a }
            if ($script:ChoqueOk.Contains($a + '>' + $b)) { continue }
            $pa, $ia = $a -split '\|'; $pb, $ib = $b -split '\|'
            $ca = $script:Casillas[$pa][$ia]; $cb = $script:Casillas[$pb][$ib]
            if ((-not $ca) -or (-not $cb) -or ($ca.IsChecked -ne $true)) { continue }
            $mb = ($cb.IsChecked -eq $true)
            $ap = (($c.Count -ge 4) -and ($c[3] -eq 'C') -and ($script:Estados[$b] -eq $true))
            if ($mb -or $ap) { $pares += @{ A = $a; B = $b; Cb = $cb; Ca = $ca; Ya = (-not $mb); Motivo = $c[2]; Guia = $(if ($c.Count -ge 5) { $c[4] } else { '' }) } }
        }
        if ($pares.Count -eq 0) { return }
        if (-not $nueva) {
            # Marcar todo o un perfil a mano: queda la primera de cada par y se avisa una sola vez
            foreach ($p in $pares) { if (-not $p.Ya) { $p.Cb.IsChecked = $false } }
            $lin = @($pares | Where-Object { -not $_.Ya } | ForEach-Object { '- ' + (Titulo-De ($_.B -split '\|')[0] ($_.B -split '\|')[1]) + ': ' + (Con-Enie $_.Motivo) })
            if ($lin.Count -gt 0) { Avisar ($Aviso + ' Opciones que chocan') ((Con-Enie 'Se desmarcaron estas opciones porque chocan con otras que marcaste:') + "`n" + ($lin -join "`n")) }
            return
        }
        $pn, $in = $nueva -split '\|'
        $lin = @($pares | ForEach-Object { '- ' + (Titulo-De ($_.B -split '\|')[0] ($_.B -split '\|')[1]) + $(if ($_.Ya) { (Con-Enie ' (ya aplicada)') } else { (Con-Enie ' (marcada)') }) + ': ' + (Con-Enie $_.Motivo) })
        $q = (Con-Enie 'Marcaste:') + ' ' + (Titulo-De $pn $in) + "`n`n" + (Con-Enie 'No puede ir junto con:') + "`n" + ($lin -join "`n")
        $guias = @($pares | Where-Object { $_.Guia } | ForEach-Object { Con-Enie $_.Guia })
        if ($guias.Count -gt 0) { $q += "`n`n" + (Con-Enie 'Que conviene:') + ' ' + ($guias -join ' ') }
        $q += "`n`n" + (Con-Enie 'Si te quedas con la nueva, la otra se desmarca (si ya estaba aplicada, conviene restablecerla). Si te quedas con la que tenias, se desmarca la nueva.')
        if (Confirmar ($Aviso + ' Opciones que no van juntas') $q 'Quedarme con la nueva' '#60A5FA' 'Quedarme con la que tenia') {
            foreach ($p in $pares) { if ($p.Ya) { [void]$script:ChoqueOk.Add($p.A + '>' + $p.B) } else { $p.Cb.IsChecked = $false } }
        } else {
            $pares[0].Ca.IsChecked = $false
        }
    } finally { $script:RevisandoChoques = $false }
}
# Que opciones no se pueden usar en esta PC. $i = datos de la PC que junta la lectura de fondo.
function Calcular-NoDisp($i, $cpu) {
    $r = @{}
    if (-not $i) { return $r }
    $b = [int]$i.Build
    $tuyo = $(if ($b -ge 22000) { 'Windows 11' } else { 'Windows 10' })
    if ($i.Display) { $tuyo += (' ' + $i.Display) }
    $tuyo += (' (build ' + $b + ')')
    $nv = 'Tu Windows no lo soporta: necesita '
    if ($b -lt 26100) { $r['Debloat|rc'] = ($nv + 'Windows 11 24H2 o mas nuevo en una PC Copilot+. Tenes ' + $tuyo + '.') }
    elseif ((-not $i.RecallSinDato) -and (-not $i.Recall)) { $r['Debloat|rc'] = 'Tu PC no tiene Recall: solo viene en las PCs Copilot+ (con NPU).' }
    if ($b -lt 22621) { $r['Debloat|et'] = ($nv + 'Windows 11 22H2 o mas nuevo. Tenes ' + $tuyo + '.') }
    # iap e iao salieron de ia (v1.0.13): mismo requisito, asi los perfiles hacen lo mismo que antes
    if ($b -lt 26100) { foreach ($x in 'ia', 'iap', 'iao') { $r['Debloat|' + $x] = ($nv + 'Windows 11 24H2 o mas nuevo. Tenes ' + $tuyo + '.') } }
    if ($b -lt 22000) { $r['Debloat|cal'] = ($nv + 'Windows 11 (en Windows 10 el calendario del reloj no se puede quitar). Tenes ' + $tuyo + '.') }
    if ($b -lt 22000) { $r['Debloat|cmc'] = ($nv + 'Windows 11 (en Windows 10 el clic derecho ya es el menu clasico). Tenes ' + $tuyo + '.') }
    if (-not $i.BitLocker) { $r['Debloat|bl'] = 'Tu edicion de Windows no tiene BitLocker: viene en Pro, Enterprise y Education.' }
    if (-not $i.Winget) { $r['Debloat|chr'] = 'Falta winget en tu PC: instala o actualiza el "Instalador de aplicaciones" desde la Microsoft Store.' }
    if ($i.Chrome) { $r['Debloat|chr'] = 'Ya tenes Google Chrome instalado.' }
    if ($b -lt 22000) { $r['Gaming|tr'] = ($nv + 'Windows 11 (el temporizador global fijo no existe en Windows 10). Tenes ' + $tuyo + '.') }
    if (($b -lt 26100) -or (($b -lt 26300) -and ([int]$i.Ubr -lt 8655))) { $r['Gaming|ll'] = ('Tu Windows todavia no trae Baja latencia: necesita Windows 11 24H2 o 25H2 con la actualizacion de junio de 2026 (build .8655 o mas nueva). Tenes la build ' + $b + '.' + $i.Ubr + ': actualiza Windows.') }
    if (($b -lt 26100) -or (($b -in 26100, 26200) -and ([int]$i.Ubr -lt 8328)) -or (($b -eq 28000) -and ([int]$i.Ubr -lt 2179))) { $r['Gaming|xm'] = ('Tu Windows todavia no trae el Modo Xbox: llega con Windows 11 24H2 o 25H2 actualizado (build .8328 o mas nueva). Tenes la build ' + $b + '.' + $i.Ubr + '.') }
    if (([int]$i.Wifi -eq 0) -or ([int]$i.Lan -eq 0)) { $r['Gaming|wf'] = 'No hace falta: es para PCs que tienen placa WiFi y de cable a la vez (las placas apagadas no cuentan).' }
    elseif ($i.WifiSinRed) { $r['Gaming|wf'] = 'Tu placa WiFi no ve ninguna red: puede que no tenga la antena puesta. Ponela y toca "Volver a leer los ajustes".' }
    if ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' 'DisableAntiSpyware') -eq 1) { $r['Gaming|avl'] = 'No hace falta: tu antivirus ya esta apagado.' }
    if ($b -lt 19041) { $r['Gaming|gf'] = ($nv + 'Windows 10 2004 o mas nuevo. Tenes ' + $tuyo + '.') }
    if (([int]$i.RamGB -lt 16) -or $i.Hdd) {
        $q = @()
        if ([int]$i.RamGB -lt 16) { $q += ('tenes ' + $i.RamGB + ' GB de RAM') }
        if ($i.Hdd) { $q += 'Windows esta en un disco HDD' }
        $r['Gaming|sm'] = ('Tu PC no cumple los requisitos: necesita 16 GB de RAM o mas y Windows en un SSD o NVMe (' + ($q -join ' y ') + ').')
    }
    # Con poca RAM el limite de 1024 MB libres se alcanza todo el tiempo: vaciaria el cache sin parar y todo se relee del disco (tirones)
    if (([int]$i.RamGB -gt 0) -and ([int]$i.RamGB -lt 12)) { $r['Gaming|ram'] = ('Con poca RAM (tenes ' + $i.RamGB + ' GB) vaciaria el cache todo el tiempo y causaria tirones: hace falta 12 GB o mas.') }
    foreach ($p in @(@('tim', 'TextInputManagementService'), @('tkb', 'TokenBroker'), @('cdps', 'CDPSvc'))) {
        if ($null -eq (Leer-Svc $p[1])) { $r['Debloat|' + $p[0]] = ('No hace falta: tu Windows no tiene el servicio ' + $p[1] + '.') }
    }
    if (-not $i.Bateria) { $r['Gaming|nb'] = 'No hace falta: es para notebooks y tu PC no tiene bateria.' }
    # Opciones de un tipo de PC: en el otro tipo quedan en gris
    if (-not $i.Notebook) { foreach ($x in 'lid', 'abr') { $r['Gaming|' + $x] = 'No hace falta: es para notebooks y tu PC es de escritorio.' } }
    else { $r['Gaming|slp'] = 'No hace falta: es para PCs de escritorio. En una notebook conviene que se suspenda sola para cuidar la bateria.' }
    # WiFi: sin placa WiFi, o conectado por cable (Windows usa el cable y estas opciones no cambian nada)
    $wr = $i.WifiRaw
    foreach ($x in 'w5g', 'wro', 'wps') {
        if ([int]$i.Wifi -eq 0) { $r['Gaming|' + $x] = 'No hace falta: tu PC no tiene placa WiFi (las placas apagadas no cuentan).' }
        elseif ([int]$i.LanUp -gt 0) { $r['Gaming|' + $x] = 'Estas conectado por cable: Windows usa el cable y esto no cambia nada. Si pasas a WiFi, desconecta el cable y toca "Volver a leer los ajustes".' }
        elseif ($i.WifiSinRed) { $r['Gaming|' + $x] = 'Tu placa WiFi no ve ninguna red: puede que no tenga la antena puesta. Ponela y toca "Volver a leer los ajustes".' }
    }
    if ($wr -and (-not $r.ContainsKey('Gaming|w5g')) -and ([int]$wr.b5.Hay -eq 0)) { $r['Gaming|w5g'] = 'Tu placa WiFi no tiene la opcion de banda preferida: puede ser solo de 2.4 GHz o depender del driver de la marca.' }
    if ($wr -and (-not $r.ContainsKey('Gaming|wro')) -and ([int]$wr.ro.Hay -eq 0)) { $r['Gaming|wro'] = 'Tu placa WiFi no tiene la opcion de itinerancia (depende del driver de la marca): no hace falta.' }
    if (@(Navegadores-Instalados).Count -eq 0) { $r['Debloat|eb'] = 'No hace falta: no tenes Edge ni Brave instalados.' }
    if ($i.BtConectado -and @($i.BtConectado).Count -gt 0) { $r['Debloat|bt'] = 'No se puede ahora: tenes conectado por Bluetooth ' + (@($i.BtConectado) -join ', ') + '. Desconectalo (o usa otro) y volve a leer los ajustes.' }
    if ([int]$i.Lan -eq 0) { $r['Gaming|dup'] = 'No hace falta: tu PC no tiene placa de cable.' }
    elseif (([int]$i.DupPlacas -eq 0) -and -not ($i.DrvFalta -and $i.DrvFalta.ContainsKey('Gaming|dup'))) { $r['Gaming|dup'] = 'No hace falta: tu placa de cable es de 1 Gbps o menos.' }
    if (([int]$i.NicPlacas -gt 0) -and ([int]$i.NicOpc -eq 0) -and -not ($i.DrvFalta -and $i.DrvFalta.ContainsKey('Gaming|nic'))) { $r['Gaming|nic'] = 'Tu placa de red no tiene opciones de ahorro de energia para cambiar (depende del driver): no hace falta.' }
    if (([int]$i.NicPlacas -gt 0) -and ($null -ne $i.NicMod) -and ([int]$i.NicMod -eq 0)) { $r['Gaming|nim'] = 'Tu placa de red no tiene la opcion de moderacion de interrupciones (depende del driver): no hace falta.' }
    if ($cpu -and (-not $cpu.Ok)) { $r['Gaming|afi'] = ('Tu procesador no sirve para esto: ' + $cpu.Motivo + '.') }
    # Windows ya recortado: borrar apps y componentes seria redundante (y en esas ediciones suele romper cosas)
    if ($i.Recortado) { foreach ($x in 'db', 'old', 'dold', 'dball', 'msx') { $r['Debloat|' + $x] = ('No hace falta: tu Windows ya viene recortado (' + $i.Recortado + ') y esto ya lo trae quitado.') } }
    if ($i.SpecLeido -and (-not $i.SpecActivas) -and (-not $i.SpecApagadas)) { $r['Gaming|spc'] = 'No hace falta: tu procesador no tiene activas las protecciones contra Spectre y Meltdown (no esta afectado), asi que no hay nada que apagar.' }
    return $r
}

# Deshabilita (gris, sin poder marcar) lo que no es compatible
function Actualizar-Bloqueos {
    foreach ($k in @($script:Tarjetas.Keys)) {
        $t = $script:Tarjetas[$k]
        $motivo = $null
        $noComp = $script:NoDisp.ContainsKey($k)
        if ($noComp) { $motivo = $script:NoDisp[$k] }
        # Sin vuelta atras y ya hecho: queda en gris; si el estado vuelve atras (ej: reinstalas las apps) se habilita de nuevo
        elseif ((-not $t.ConR) -and ($k -in 'Debloat|dball', 'Debloat|rbs', 'Debloat|drs', 'Debloat|wre', 'Debloat|lang', 'Debloat|acc') -and ($script:Estados[$k] -eq $true)) { $motivo = 'Ya esta hecho y no se puede volver atras desde la app.' }
        $c = $t.Card
        # Se guarda el borde que tenia (celeste o amarillo) para devolverselo si vuelve a ser compatible
        if (-not $t.ContainsKey('Borde')) { $t.Borde = @{ Color = $c.Tag.Color; Reposo = $c.Tag.Reposo; Encima = $c.Tag.Encima; Grosor = $c.BorderThickness } }
        if ($motivo) {
            # Gris, con borde rojo y sin poder marcar; al pasar el mouse por encima dice por que
            $t.Cb.IsChecked = $false; $t.Cb.IsEnabled = $false
            $c.Opacity = 1
            $c.Child.Opacity = 0.45
            $c.Background = (Pincel '#181B21')
            $rojo = Color-Tema '#F28B82'
            $c.Tag.Color = $rojo; $c.Tag.Reposo = 150; $c.Tag.Encima = 255; $c.Tag.Bloq = $true
            $c.BorderThickness = 2
            $c.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(150, $rojo.R, $rojo.G, $rojo.B))
            $motivo = Con-Enie $motivo
            $t.Nota.Text = $motivo; $t.Nota.Foreground = (Pincel (Tema-Letra '#F28B82')); $t.Nota.Visibility = 'Visible'
            $tip = (Con-Enie $(if ($noComp) { 'No es compatible con tu PC' } else { 'Ya aplicada' })) + "`n" + $motivo
            $c.ToolTip = $tip; $t.Cb.ToolTip = $tip
            [Windows.Controls.ToolTipService]::SetInitialShowDelay($c, 150)
        } else {
            $t.Cb.IsEnabled = $true
            $c.Opacity = 1
            $c.Child.Opacity = 1
            $c.Background = (Pincel '#2B2B31')
            if ($c.Tag.Bloq) {
                $bo = $t.Borde
                $c.Tag.Color = $bo.Color; $c.Tag.Reposo = $bo.Reposo; $c.Tag.Encima = $bo.Encima; $c.Tag.Bloq = $false
                $c.BorderThickness = $bo.Grosor
                $c.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb($bo.Reposo, $bo.Color.R, $bo.Color.G, $bo.Color.B))
            }
            $t.Nota.Visibility = 'Collapsed'
            $c.ToolTip = $null; $t.Cb.ToolTip = $null
        }
    }
    $script:HijasBloq = @{}
    Actualizar-Hijas
    Actualizar-BotonesAccion
}

# Muestra un boton apareciendo suave, o lo esconde
function Mostrar-Boton($b, [bool]$si) {
    if (-not $si) { $b.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $b.Visibility = 'Collapsed'; return }
    if ($b.Visibility -eq 'Visible') { return }
    $b.Visibility = 'Visible'
    $a = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(200)))
    # Al terminar suelta la opacidad, asi el boton se sigue viendo en gris cuando esta bloqueado
    $a.FillBehavior = 'Stop'
    $b.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
}

# Aplicar y Restablecer no aparecen hasta que marcas algo en Debloat o Gaming (en Limpiar cache Aplicar siempre esta: hay algo que limpiar)
function Actualizar-BotonesAccion {
    if ($script:Ocupado) { return }
    $hay = (@(Elegidas 'Debloat').Count + @(Elegidas 'Gaming').Count) -gt 0
    $opc = ($script:Pagina -in 'Debloat', 'Gaming')
    Mostrar-Boton $ui.BtnAplicar (($opc -and $hay) -or ($script:Pagina -eq 'Limpieza'))
    Mostrar-Boton $ui.BtnRestablecer ($opc -and $hay)
}

# --- Pagina de limpieza ---
$Limp = @(
    [pscustomobject]@{ Id = 'CLEAN_BIN'; Titulo = 'Vaciar la papelera de reciclaje'; Hace = 'vacia la papelera de todos los discos.'; Favor = 'libera el espacio de lo que ya borraste.'; Contra = 'lo que esta en la papelera ya no se puede recuperar.'; ConR = $true },
    [pscustomobject]@{ Id = 'CLEAN_GPU'; Titulo = 'Borrar la cache de shaders'; Hace = 'borra los shaders que los juegos ya compilaron para tu placa de video.'; Favor = 'arregla tirones o graficos raros despues de actualizar el driver de video.'; Contra = 'la primera partida de cada juego va a tener tirones mientras los vuelve a armar.'; ConR = $true },
    [pscustomobject]@{ Id = 'CLEAN_RP'; Titulo = 'Borrar los puntos de restauracion'; Hace = 'borra los puntos de restauracion guardados; la proteccion del sistema sigue encendida.'; Favor = 'libera varios GB del disco.'; Contra = 'si algo sale mal, ya no podes volver a como estaba Windows antes.'; ConR = $true },
    [pscustomobject]@{ Id = 'CLEAN_OLD'; Titulo = 'Borrar la carpeta Windows.old'; Hace = 'borra C:\Windows.old, la copia de tu Windows anterior que queda despues de una actualizacion grande. Tarda de 5 a 20 minutos.'; Favor = 'libera de 10 a 30 GB.'; Contra = 'ya no podes volver a la version anterior de Windows.'; ConR = $false },
    [pscustomobject]@{ Id = 'CLEAN_LAUNCH'; Titulo = 'Borrar la cache de Discord, Steam, Epic y la Store'; Hace = 'borra solo la cache web de Discord, Steam y Epic Games Launcher, y la cache local de la Microsoft Store. No toca tus juegos, tus partidas guardadas ni tus cuentas.'; Favor = 'libera espacio y arregla launchers que cargan mal.'; Contra = 'la primera vez que abras esas apps tardan un poco mas en cargar.'; ConR = $true },
    [pscustomobject]@{ Id = 'CLEAN_BRW'; Titulo = 'Borrar la cache de los navegadores'; Hace = 'borra solo la cache de Chrome, Edge, Brave, Vivaldi, Opera y Firefox (imagenes y archivos de paginas ya visitadas). No toca contrasenas, cookies, historial, marcadores ni sesiones iniciadas.'; Favor = 'libera de cientos de MB a varios GB y arregla paginas que cargan mal.'; Contra = 'las paginas tardan un poco mas en cargar la primera vez.'; ConR = $true },
    [pscustomobject]@{ Id = 'CLEAN_EVT'; Titulo = 'Vaciar el Visor de Eventos'; Hace = 'borra el historial de eventos y errores de Windows (todos los registros).'; Favor = 'saca basura y registros viejos.'; Contra = 'perdes el historial que sirve para encontrar la causa de un pantallazo azul o un error raro.'; ConR = $false },
    [pscustomobject]@{ Id = 'CLEAN_DISM'; Titulo = 'Limpiar los componentes viejos de Windows (DISM)'; Hace = 'corre la limpieza normal del almacen de componentes (WinSxS): saca versiones viejas de componentes que ya no hacen falta. Sigue pudiendo desinstalar actualizaciones.'; Favor = 'libera espacio en disco.'; Contra = 'tarda varios minutos.'; ConR = $false },
    [pscustomobject]@{ Id = 'CLEAN_APPS'; Titulo = 'Borrar los restos de apps desinstaladas'; Hace = 'busca lo que dejaron las apps que ya no estan: datos de apps de la Store desinstaladas, entradas de programas sin archivos (con sus carpetas de AppData y ProgramData y claves de registro del mismo nombre) y carpetas vacias en Archivos de programa.'; Favor = 'libera espacio y saca basura del registro.'; Contra = 'si una carpeta tiene partidas guardadas (Save, Saved, SaveGames) no se toca, pero igual OJO: si desinstalaste un juego y guarda sus partidas en otro lado, copialas antes. Lo borrado no se recupera.'; ConR = $false },
    [pscustomobject]@{ Id = 'CLEAN_DL'; Titulo = 'Vaciar la carpeta Descargas'; Hace = 'borra TODO lo que hay en la carpeta Descargas de cada usuario: instaladores, documentos, fotos y lo que hayas bajado.'; Favor = 'libera el espacio que ocupan las descargas viejas.'; Contra = 'NO VA A LA PAPELERA: lo que haya ahi no se puede recuperar. Mira la carpeta antes.'; ConR = $false }
)
foreach ($it in $Limp) { Traducir-Opcion 'Limpieza' $it }
$Casillas.Limpieza = @{}
$spL = New-Object Windows.Controls.StackPanel
$spL.Children.Add((Nueva-Seccion 'Siempre se limpia')) | Out-Null
$fijo = Nueva-Caja
$fijo.Child = (Nuevo-Texto 'Archivos temporales de Windows y de tus usuarios, cache de Windows Update, volcados y logs de errores, cache de miniaturas, restos de instalaciones (carpetas C:\NVIDIA y C:\AMD de drivers ya instalados, instaladores de actualizaciones y OneDrive), cache de DNS y la cache de la Microsoft Store. Todo lo demas es opcional y esta abajo: lo que no marques no se toca. Nunca se borran documentos, fotos, juegos ni partidas guardadas, salvo que marques Descargas o los restos de apps.' 13 '#C3C8D0' $false)
$spL.Children.Add($fijo) | Out-Null
$catLimp = @(
    @{ T = 'ESPACIO RAPIDO (SIN RIESGO)'; C = '#81C995'; Ids = 'CLEAN_BIN', 'CLEAN_GPU' },
    @{ T = 'CACHE DE PROGRAMAS'; C = '#60A5FA'; Ids = 'CLEAN_LAUNCH', 'CLEAN_BRW' },
    @{ T = 'SISTEMA DE WINDOWS'; C = '#60A5FA'; Ids = 'CLEAN_RP', 'CLEAN_OLD', 'CLEAN_EVT', 'CLEAN_DISM' },
    @{ T = 'RESTOS Y ARCHIVOS TUYOS (CUIDADO CON LAS PARTIDAS GUARDADAS)'; C = '#F28B82'; Ids = 'CLEAN_APPS', 'CLEAN_DL' }
)
foreach ($cat in $catLimp) {
    $spL.Children.Add((Nueva-Seccion $cat.T $cat.C)) | Out-Null
    $gL = Nueva-Grilla 3 380
    foreach ($it in @($Limp | Where-Object { $_.Id -in $cat.Ids })) {
        $tl = Nueva-Tarjeta $it $Casillas.Limpieza $false ''
        $tl.Margin = '0,0,8,8'
        $gL.Children.Add($tl) | Out-Null
    }
    $spL.Children.Add($gL) | Out-Null
}
$Paginas.Limpieza = $spL

# --- Pagina de herramientas (opciones que te piden datos) ---
$spH = New-Object Windows.Controls.StackPanel
$avisoH = Nuevo-Texto 'Herramientas que corren cuando las tocas. Casi todas trabajan solas con la barra de progreso; solo Borrar una cuenta y Entrar sin contrasena abren una ventana aparte para pedirte datos.' 13 '#9AA0A6' $false
$avisoH.Margin = '2,0,0,10'
$spH.Children.Add($avisoH) | Out-Null

function Nueva-Herramienta([string]$titulo, [string]$hace, [string]$favor, [string]$contra, $botones) {
    $card = Nueva-Caja
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto $titulo 15 '#FFFFFF' $true)) | Out-Null
    $d = New-Object Windows.Controls.TextBlock
    $d.TextWrapping = 'Wrap'; $d.FontSize = 12.5; $d.Foreground = (Pincel '#C3C8D0'); $d.Margin = '0,6,0,0'; $d.LineHeight = 19
    Agregar-Linea $d 'Que hace: ' '#60A5FA' $hace
    Agregar-Linea $d 'A favor: ' '#81C995' $favor
    Agregar-Linea $d 'En contra: ' '#F28B82' $contra
    $sp.Children.Add($d) | Out-Null
    $fila = New-Object Windows.Controls.WrapPanel
    foreach ($b in $botones) { $fila.Children.Add($b) | Out-Null }
    $sp.Children.Add($fila) | Out-Null
    $card.Child = $sp
    return $card
}

$script:BtnVer = Nuevo-Boton 'Actualizar a 26H2' '#60A5FA'
$script:BtnVer.Tag = 'ver=S'
$script:VerTexto = Nuevo-Texto '' 12 '#81C995' $false
$script:VerTexto.Margin = '0,8,0,0'
$script:BtnVer.Add_Click({ Actualizar-Windows })
$cardVer = Nueva-Herramienta 'Actualizar a Windows 11 26H2' 'desde Windows 10 (cualquier version) o Windows 11 viejo instala Windows 11 con el ISO oficial aunque tu PC no cumpla los requisitos; desde 24H2 o 25H2 pide la 26H2 por Windows Update. Antes revisa y arregla lo que impide actualizar (Windows danado, Windows Update apagado o en pausa, poco espacio). Todo sin ventanas negras.' 'tenes la version nueva, que usa menos RAM, con sus mejoras y parches.' 'desde una version vieja tarda cerca de una hora y en PCs no compatibles puede fallar. Hace backup antes.' @($script:BtnVer)
$cardVer.Child.Children.Add($script:VerTexto) | Out-Null
$spH.Children.Add($cardVer) | Out-Null

$bDrv = Nuevo-Boton 'Buscar drivers' '#60A5FA'; $bDrv.Tag = 'drv=S'
$bDrv.Add_Click({ $this.Effect = $null })
$script:BtnDrv = $bDrv
$spH.Children.Add(($script:CardDrv = Nueva-Herramienta 'Drivers recomendados' 'revisa tu PC y te recomienda solo los drivers que aportan algo: lo que no tiene driver (sonido, red, Bluetooth...), la placa de video, el chipset de AMD, el programa de tu mouse, teclado o auriculares de marca, de tu SSD y de otros aparatos (impresora, tableta grafica, volante, microfono, Stream Deck, capturadora, webcam, joystick, antena USB), y te abre la pagina oficial de cada uno. Tambien te avisa si la BIOS de tu placa esta vieja.' 'tenes lo que hace falta, en su ultima version, y nada de programas de mas.' 'la BIOS no se actualiza sola: se hace a mano desde la pagina de tu placa.' @($bDrv))) | Out-Null

# Cartel con tres botones. Devuelve 1 (principal), 2 (segundo) o 0 (cancelar / Esc).
function Elegir3([string]$titulo, [string]$mensaje, [string]$b1, [string]$b2) {
    $w = Nuevo-Dialogo 500
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto $titulo 17 '#FFFFFF' $true)) | Out-Null
    $m = Nuevo-Texto $mensaje 13 '#C3C8D0' $false; $m.Margin = '0,8,0,0'; $m.LineHeight = 20
    $sp.Children.Add($m) | Out-Null
    $w.Tag.Op = 0
    $bc = Nuevo-Boton 'Cancelar'; $bc.IsCancel = $true
    $bb = Nuevo-Boton $b2; $bb.Add_Click({ $ww = [Windows.Window]::GetWindow($this); $ww.Tag.Op = 2; $ww.DialogResult = $true })
    $ba = Nuevo-Boton $b1 '#60A5FA'; $ba.IsDefault = $true; $ba.Add_Click({ $ww = [Windows.Window]::GetWindow($this); $ww.Tag.Op = 1; $ww.DialogResult = $true })
    $sp.Children.Add((Fila-Botones @($bc) @($bb, $ba))) | Out-Null
    $w.Content.Child = $sp
    [void]$w.ShowDialog()
    return [int]$w.Tag.Op
}

# Actualizar a Windows 11 26H2 sin ventana negra. Windows 10 (cualquier version) o Windows 11 viejo: con el ISO oficial.
# Windows 11 24H2 o 25H2: por Windows Update. Antes revisa lo que puede impedir la actualizacion (imagen de Windows rota,
# Windows Update apagado o en pausa, opciones de la app que la frenan, poco espacio, reinicio pendiente), lo arregla y recien
# despues actualiza. Todo con la barra de progreso de la app y un cartel al final.
# Lineas de telemetria que agregaban las versiones viejas al archivo hosts (Brio ya no lo toca; "hst" solo las quita)
function Hosts-Viejo {
    try { return ([IO.File]::ReadAllText((Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'))).Contains('# xuca-telemetria') } catch { return $false }
}
function Actualizar-Windows {
    $b = 0
    try { $b = [int](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'CurrentBuildNumber') } catch { }
    if ($b -ge 26300) { Avisar 'Actualizar Windows' 'Ya tenes Windows 11 26H2 o mas nuevo: no hace falta actualizar.'; return }
    if (-not [Environment]::Is64BitOperatingSystem) { Avisar 'Actualizar Windows' 'Tu Windows es de 32 bits: Windows 11 solo existe en 64 bits, asi que no se puede actualizar desde aca.'; return }
    # Opciones de la app que frenan la actualizacion: se restablecen en la misma pasada
    $frenos = @(@('Debloat|wus', 'Debloat|wup', 'Debloat|tsk') | Where-Object { $script:Estados[$_] -eq $true })
    $vR = @{ XR_rep = 'S'; XREP_RAPIDO = '1'; XREP_WU = '1' }
    foreach ($k in $frenos) { $vR['XR_' + ($k -split '\|')[1]] = 'R' }
    $nomF = @($frenos | ForEach-Object { Titulo-De ($_ -split '\|')[0] ($_ -split '\|')[1] })
    # El bloqueo de una version vieja en el archivo hosts tapa el servidor de compatibilidad que consulta Windows Update
    if (Hosts-Viejo) { $vR['XR_hst'] = 'R'; $nomF += (Con-Enie 'el bloqueo de telemetria de una version vieja'); $frenos += 'Debloat|hst' }
    $txtF = $(if ($nomF.Count -gt 0) { "`n`n" + (Con-Enie 'Tambien se restablecen estas opciones que frenan la actualizacion:') + ' ' + ($nomF -join ', ') + '.' } else { '' })
    $pre = 'Primero revisa lo que puede impedir la actualizacion (archivos de Windows rotos, Windows Update apagado o en pausa, poco espacio) y lo arregla.'
    $vU = @{ XR_ver = 'S' }
    if ($b -ge 26100) {
        $m = 'Tenes Windows 11 24H2 o 25H2: la 26H2 llega por Windows Update con un reinicio corto.' + "`n`n" + $pre + ' Despues le pide la 26H2 a Windows Update. Tarda unos minutos.' + $txtF
        if (-not (Confirmar 'Actualizar a Windows 11 26H2' $m 'Actualizar' '#60A5FA' 'Cancelar')) { return }
    } else {
        $ver = $(if ($b -ge 22000) { 'Windows 11 viejo (build ' + $b + ')' } else { 'Windows 10 (build ' + $b + ')' })
        $m = 'Tenes ' + $ver + '. Para pasar a Windows 11 hace falta el ISO oficial de Microsoft (gratis): la app lo instala aunque tu PC no cumpla los requisitos y conserva tus archivos y programas.' + "`n`n" + 'Si ya lo bajaste, elegilo. Si no, bajalo de microsoft.com (Descargar imagen de disco ISO) y volve a tocar Actualizar.'
        $op = Elegir3 'Actualizar a Windows 11' $m 'Elegir el ISO' 'Bajar el ISO'
        if ($op -eq 2) { Abrir-Normal 'https://www.microsoft.com/software-download/windows11'; return }
        if ($op -ne 1) { return }
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = 'ISO de Windows (*.iso)|*.iso'; $dlg.Title = (Con-Enie 'Elegi el ISO de Windows 11')
        if ($dlg.ShowDialog($win) -ne $true) { return }
        $vU['XUPG_ISO'] = $dlg.FileName
        # Procesadores sin SSE4.2 o CMPXCHG16B no arrancan Windows 11 24H2 o mas nuevo
        if (-not ('XucaWin.Cpu' -as [type])) { try { Add-Type -Namespace XucaWin -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint feature);' } catch { } }
        $cpuOk = $true
        try { $cpuOk = [XucaWin.Cpu]::IsProcessorFeaturePresent(38) -and [XucaWin.Cpu]::IsProcessorFeaturePresent(14) } catch { }
        if (-not $cpuOk) {
            if (-not (Confirmar ($Aviso + ' Tu procesador puede no servir') 'Tu procesador no declara SSE4.2 o CMPXCHG16B: sin eso Windows 11 24H2 o mas nuevo no arranca. Si seguis, puede quedar sin arrancar y tener que reinstalar.' 'Seguir igual' '#B3412F' 'Cancelar')) { return }
            $vU['XUPG_FORZAR'] = 'FORZAR'
        }
        $fin = 'Ultimo aviso: hace backup de tus archivos importantes. ' + $pre + ' Despues abre el instalador de Windows 11 sin ventanas: tarda cerca de una hora y reinicia varias veces. No apagues la PC.' + $txtF
        if (-not (Confirmar 'Actualizar a Windows 11' $fin 'Actualizar' '#B3412F' 'Cancelar')) { return }
        $vU['XUPG_OK'] = 'UPGRADE'
    }
    $script:HerrTitulo = 'Actualizar Windows'
    Correr @(
        [pscustomobject]@{ Nombre = 'Revisar y reparar'; Ruta = $Rutas.Debloat; Vars = $vR; Cambios = (1 + $frenos.Count); Visible = $false; Tipo = 'herroculta' },
        [pscustomobject]@{ Nombre = 'Actualizar Windows'; Ruta = $Rutas.Debloat; Vars = $vU; Cambios = 1; Visible = $false; Tipo = 'herroculta' }
    ) $false 'Actualizando Windows'
}

# --- Herramienta: escanear y reparar Windows (DISM + SFC), con tu permiso y sin ventana negra ---
$bRep = Nuevo-Boton 'Escanear y reparar' '#60A5FA'
$bRep.Add_Click({
    if (-not (Confirmar 'Escanear y reparar Windows' ('Revisa la imagen de Windows (DISM) y los archivos del sistema (SFC) y repara lo que este roto. Tarda de 5 a 30 minutos y usa internet. Podes seguir usando la PC, pero no la apagues.' + "`n`n" + 'Repara solo si encuentra errores. Seguir?') 'Escanear y reparar' '#60A5FA' 'Cancelar')) { return }
    $script:HerrTitulo = 'Escanear y reparar Windows'
    Correr @([pscustomobject]@{ Nombre = 'Escanear y reparar'; Ruta = $Rutas.Debloat; Vars = @{ XR_rep = 'S' }; Cambios = 1; Visible = $false; Tipo = 'herroculta' }) $false 'Escaneando y reparando Windows'
})
$spH.Children.Add(($script:CardRep = Nueva-Herramienta 'Escanear y reparar Windows' 'revisa Windows con DISM y SFC y repara los archivos del sistema que esten rotos o faltan.' 'arregla cuelgues, errores raros y actualizaciones que no se instalan.' 'tarda de 5 a 30 minutos y usa internet.' @($bRep))) | Out-Null

# --- Herramienta: cuenta local sin Microsoft ---
# Se bloquea si ya estas en una cuenta local sin cuenta de Microsoft vinculada. Si entras con una cuenta de Microsoft, crea una
# cuenta local de administrador nueva, sin contrasena ni correo (anda en Windows 10 y en todas las versiones de Windows 11,
# tambien 26H2 donde bypassnro ya no existe): New-LocalUser y el grupo Administradores por su SID (sirve en cualquier idioma).
# Tu cuenta actual NO se borra: pasas tus archivos con calma y despues, si queres, la borras con "Borrar una cuenta".
function Leer-CuentaMs {
    $r = @{ Ms = $false; Vinc = 0; Mail = '' }
    try { $yo0 = Get-LocalUser -Name $env:USERNAME -ErrorAction Stop; $r.Ms = ([string]$yo0.PrincipalSource -eq 'MicrosoftAccount') } catch { }
    # Respaldo (Get-LocalUser no existe en Windows 10 viejo): Windows anota el correo de la cuenta que inicia sesion
    if (-not $r.Ms) {
        try {
            $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            $ic = Get-ItemProperty -Path ('HKLM:\SOFTWARE\Microsoft\IdentityStore\Cache\' + $sid + '\IdentityCache\' + $sid) -ErrorAction Stop
            if (([string]$ic.UserName) -like '*@*') { $r.Ms = $true; $r.Mail = [string]$ic.UserName }
        } catch { }
    }
    $r.Vinc = @(Get-ChildItem 'HKCU:\Software\Microsoft\IdentityCRL\StoredIdentities' -ErrorAction SilentlyContinue).Count
    return $r
}
function Actualizar-CuentaLocal {
    $c = Leer-CuentaMs
    $script:BtnLocal.IsEnabled = $c.Ms
    $script:BtnLocal.Content = (Con-Enie $(if ($c.Ms) { 'Crear cuenta local' } else { 'Ya estas usando una cuenta local sin Microsoft' }))
    $script:LocalTxt.Text = (Con-Enie $(if ($c.Ms) { 'Entras con una cuenta de Microsoft' + $(if ($c.Mail) { ' (' + $c.Mail + ')' } else { '' }) + '.' } else { 'Tu cuenta ya es local y no tiene una cuenta de Microsoft para iniciar sesion: no hace falta.' }))
}
function Crear-CuentaLocal {
    $c = Leer-CuentaMs
    if (-not $c.Ms) { Actualizar-CuentaLocal; return }
    # BitLocker o Cifrado de dispositivo encendido: los datos cifrados dependen de la clave guardada en tu cuenta de Microsoft
    $bl = $false
    try { $bl = (@(Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop | Where-Object { [string]$_.ProtectionStatus -eq 'On' }).Count -gt 0) } catch {
        try { $bl = ((& manage-bde.exe -status $env:SystemDrive 2>$null | Out-String) -match '(?i)(Protection On|Proteccion activada|Protecci.n activada)') } catch { }
    }
    $m = 'ANTES DE SEGUIR, LEE ESTO:' + "`n" + '- Se crea una cuenta local de administrador NUEVA, sin contrasena y sin correo. Tu cuenta actual no se borra.' + "`n" + '- La cuenta nueva arranca vacia: tus archivos (Escritorio, Documentos, Descargas), partidas guardadas, sesiones de juegos y navegadores siguen en la cuenta vieja.' + "`n" + '- Si borras o desvinculas la cuenta vieja sin copiar todo antes, lo perdes.'
    if ($bl) { $m += "`n" + '- ' + $Aviso + ' BITLOCKER / CIFRADO DE DISPOSITIVO ESTA ENCENDIDO: la clave de recuperacion esta guardada en tu cuenta de Microsoft. Antes de dejar esa cuenta, anota la clave (aka.ms/myrecoverykey) o apaga el cifrado, o podes perder el acceso a tus datos.' }
    $m += "`n`n" + 'Recomendado: copia tus archivos primero y deja la cuenta vieja hasta que tengas todo en la nueva.'
    if (-not (Confirmar ($Aviso + ' Cuenta local sin Microsoft') $m 'Entendi, seguir' '#B3412F' 'Cancelar')) { return }
    $n = (Pedir-Texto 'Nombre de la cuenta nueva' 'Escribi el nombre de la cuenta local (letras y numeros, sin espacios raros).' 'Jugador')
    if (-not $n) { return }
    $n = $n.Trim()
    if (($n -notmatch '^[A-Za-z0-9 ._-]{1,20}$') -or ($n -match '^\.+$')) { Avisar 'Cuenta local sin Microsoft' 'Ese nombre no sirve: usa hasta 20 letras o numeros (puede llevar espacio, punto, guion o guion bajo).'; return }
    if (Get-LocalUser -Name $n -ErrorAction SilentlyContinue) { Avisar 'Cuenta local sin Microsoft' ('Ya existe una cuenta que se llama "' + $n + '". Elegi otro nombre.'); return }
    $err = ''
    try {
        New-LocalUser -Name $n -NoPassword -AccountNeverExpires -Description 'Cuenta local creada por Brio' -ErrorAction Stop | Out-Null
        Set-LocalUser -Name $n -PasswordNeverExpires $true -ErrorAction SilentlyContinue
        Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $n -ErrorAction Stop
    } catch { $err = $_.Exception.Message }
    if ($err -and -not (Get-LocalUser -Name $n -ErrorAction SilentlyContinue)) {
        # Windows sin el modulo de cuentas locales: net.exe (el grupo de administradores por su nombre real en tu idioma)
        $adm = ([Security.Principal.SecurityIdentifier]'S-1-5-32-544').Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
        & net.exe user $n /add /passwordreq:no /expires:never 2>&1 | Out-Null
        & net.exe localgroup $adm $n /add 2>&1 | Out-Null
    }
    & net.exe user $n /passwordreq:no 2>&1 | Out-Null
    $okU = [bool](Get-LocalUser -Name $n -ErrorAction SilentlyContinue)
    $okA = $false
    try { $okA = [bool](@(Get-LocalGroupMember -SID 'S-1-5-32-544' -ErrorAction Stop | Where-Object { ([string]$_.Name) -like ('*\' + $n) }).Count) } catch { $okA = $okU }
    if (-not ($okU -and $okA)) { Avisar 'No se pudo crear la cuenta' ('Windows no dejo crear la cuenta de administrador. ' + $err); return }
    Avisar 'Cuenta local creada' ('Listo: la cuenta "' + $n + '" es de administrador, local, sin contrasena y sin correo.' + "`n`n" + 'Ahora: cerra sesion (Inicio > tu nombre > Cerrar sesion) y entra con "' + $n + '". Pasa tus archivos desde C:\Users\' + $env:USERNAME + ' y, cuando tengas todo, si queres borra la cuenta vieja con "Borrar una cuenta de esta PC".')
}
$script:BtnLocal = Nuevo-Boton 'Crear cuenta local' '#60A5FA'
$script:BtnLocal.Add_Click({ Crear-CuentaLocal })
$script:LocalTxt = Nuevo-Texto '' 12 '#9AA0A6' $false
$script:LocalTxt.Margin = '0,8,0,0'
$cardLocal = Nueva-Herramienta 'Cuenta local sin Microsoft' 'si entras a Windows con una cuenta de Microsoft, crea una cuenta local de administrador nueva, sin contrasena ni correo, que no depende de Microsoft. Anda en Windows 10 y en cualquier Windows 11 (26H2 incluido).' 'entras sin internet ni correo y Windows deja de sincronizar tu cuenta.' 'la cuenta nueva arranca vacia: tus archivos, partidas y sesiones quedan en la vieja hasta que los pases. Con BitLocker encendido, guarda la clave antes.' @($script:BtnLocal)
$cardLocal.Child.Children.Add($script:LocalTxt) | Out-Null
$spH.Children.Add($cardLocal) | Out-Null

# Cuadro para escribir un texto corto. Devuelve el texto o $null si cancelas.
function Pedir-Texto([string]$titulo, [string]$mensaje, [string]$defecto) {
    $w = Nuevo-Dialogo 440
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto $titulo 17 '#FFFFFF' $true)) | Out-Null
    $m = Nuevo-Texto $mensaje 13 '#C3C8D0' $false; $m.Margin = '0,6,0,10'
    $sp.Children.Add($m) | Out-Null
    $tx = New-Object Windows.Controls.TextBox
    $tx.Padding = '6,6'; $tx.FontSize = 13.5; $tx.Text = $defecto
    $tx.Background = (Pincel '#111318'); $tx.Foreground = (Pincel '#FFFFFF'); $tx.BorderBrush = (Pincel '#46464F'); $tx.CaretBrush = (Pincel '#FFFFFF')
    $sp.Children.Add($tx) | Out-Null
    $bNo = Nuevo-Boton 'Cancelar'; $bNo.IsCancel = $true
    $bSi = Nuevo-Boton 'Aceptar' '#60A5FA'; $bSi.IsDefault = $true
    $bSi.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $sp.Children.Add((Fila-Botones @() @($bNo, $bSi))) | Out-Null
    $w.Content.Child = $sp
    $w.Add_ContentRendered({ $tx.Focus() | Out-Null; $tx.SelectAll() }.GetNewClosure())
    if ($w.ShowDialog() -ne $true) { return $null }
    return $tx.Text
}

# --- Herramienta: ajustes de la BIOS ---
# Lee desde Windows que opciones utiles de la BIOS estan activadas y dice donde activar las que faltan segun la marca de la placa.
# Solo lee: no cambia nada en la PC. Algunas cosas no se pueden leer (el perfil de baja latencia de la RAM) y se marcan para revisar.
# Donde esta cada opcion segun la marca. Si cambia entre AMD e Intel, va @{ amd; intel }.
$BiosMarcas = @{
    ASUS = @{
        Tecla = 'Supr o F2 al prender la PC (F7 abre el modo avanzado)'
        Uefi = 'Boot > CSM (Compatibility Support Module) > Launch CSM: Disabled'
        Seguro = 'Boot > Secure Boot > OS Type: Windows UEFI mode'
        Tpm = @{ amd = 'Advanced > AMD fTPM Configuration > Firmware TPM'; intel = 'Advanced > PCH-FW Configuration > PTT: Enabled' }
        Virt = @{ amd = 'Advanced > CPU Configuration > SVM Mode: Enabled'; intel = 'Advanced > CPU Configuration > Intel Virtualization Technology: Enabled' }
        Rebar = 'Advanced > PCI Subsystem Settings > Above 4G Decoding: Enabled > Re-Size BAR Support: Enabled'
        Ram = @{ amd = 'Ai Tweaker > Ai Overclock Tuner > EXPO (DDR5) o D.O.C.P. (DDR4)'; intel = 'Ai Tweaker > Ai Overclock Tuner > XMP I' }
        Latencia = 'Ai Tweaker: segun el modelo, "Memory Presets" o "AEMP"'
        Uma = 'Advanced > NB Configuration > UMA Frame Buffer Size'
    }
    MSI = @{
        Tecla = 'Supr al prender la PC (F7 abre el modo avanzado)'
        Uefi = 'Settings > Advanced > Windows OS Configuration > BIOS UEFI/CSM Mode: UEFI'
        Seguro = 'Settings > Security > Secure Boot: Enabled'
        Tpm = @{ amd = 'Settings > Security > Trusted Computing > AMD fTPM switch: AMD CPU fTPM'; intel = 'Settings > Security > Trusted Computing > Intel Platform Trust Technology (PTT): Enabled' }
        Virt = @{ amd = 'OC > Advanced CPU Configuration > SVM Mode: Enabled'; intel = 'OC > CPU Features > Intel Virtualization Tech: Enabled' }
        Rebar = 'Settings > Advanced > PCI Subsystem Settings > Above 4G memory: Enabled > Re-Size BAR Support: Enabled'
        Ram = @{ amd = 'OC > A-XMP o EXPO (tambien esta el boton de la pantalla principal)'; intel = 'OC > Extreme Memory Profile (X.M.P.) (tambien esta el boton de la pantalla principal)' }
        Latencia = 'OC > Memory Try It! y Latency Killer'
        Uma = 'Settings > Advanced > AMD CBS > NBIO Common Options > GFX Configuration > UMA Frame buffer Size'
    }
    Gigabyte = @{
        Tecla = 'Supr al prender la PC (F2 cambia al modo avanzado)'
        Uefi = 'Boot > CSM Support: Disabled'
        Seguro = 'Boot > Secure Boot > Secure Boot: Enabled'
        Tpm = @{ amd = 'Settings > Miscellaneous > AMD CPU fTPM: Enabled'; intel = 'Settings > Miscellaneous > Intel Platform Trust Technology (PTT): Enabled' }
        Virt = @{ amd = 'Tweaker > Advanced CPU Settings > SVM Mode: Enabled'; intel = 'Tweaker > Advanced CPU Settings > Intel Virtualization Technology: Enabled' }
        Rebar = 'Settings > IO Ports > Above 4G Decoding: Enabled > Re-Size BAR Support: Enabled'
        Ram = @{ amd = 'Tweaker > Extreme Memory Profile (X.M.P.) / EXPO'; intel = 'Tweaker > Extreme Memory Profile (X.M.P.)' }
        Latencia = 'Tweaker > Advanced Memory Settings > Memory Enhancement Settings (High Bandwidth o Low Latency)'
        Uma = 'Settings > IO Ports > UMA Mode > UMA Frame Buffer Size'
    }
    ASRock = @{
        Tecla = 'F2 o Supr al prender la PC'
        Uefi = 'Boot > CSM (Compatibility Support Module) > CSM: Disabled'
        Seguro = 'Security > Secure Boot: Enabled'
        Tpm = @{ amd = 'Advanced > CPU Configuration > AMD fTPM switch: AMD CPU fTPM'; intel = 'Security > Intel Platform Trust Technology: Enabled' }
        Virt = @{ amd = 'Advanced > CPU Configuration > SVM Mode: Enabled'; intel = 'Advanced > CPU Configuration > Intel Virtualization Technology: Enabled' }
        Rebar = 'Advanced > Chipset Configuration > Above 4G Decoding: Enabled > Re-Size BAR Support: Enabled'
        Ram = @{ amd = 'OC Tweaker > DRAM Configuration > Load XMP/EXPO Setting'; intel = 'OC Tweaker > DRAM Configuration > Load XMP Setting' }
        Latencia = 'OC Tweaker > DRAM Configuration: perfil "Low Latency" o ajuste manual'
        Uma = 'Advanced > AMD CBS > NBIO Common Options > GFX Configuration > UMA Frame buffer size (o Advanced > Chipset Configuration > Share Memory)'
    }
    Biostar = @{
        Tecla = 'Supr al prender la PC'
        Uefi = 'Boot > CSM: Disabled'
        Seguro = 'Security > Secure Boot: Enabled'
        Tpm = @{ amd = 'Advanced > Trusted Computing > AMD fTPM: Enabled'; intel = 'Advanced > Trusted Computing > Intel PTT: Enabled' }
        Virt = @{ amd = 'Advanced > CPU Configuration > SVM Mode: Enabled'; intel = 'Advanced > CPU Configuration > Intel Virtualization Technology: Enabled' }
        Rebar = 'Advanced > PCI Subsystem Settings > Above 4G Decoding: Enabled > Re-Size BAR Support: Enabled'
        Ram = @{ amd = 'Tweaker > Memory Profile: XMP/EXPO'; intel = 'Tweaker > Memory Profile: XMP' }
        Latencia = 'busca un perfil "Low Latency" en Tweaker'
        Uma = 'Chipset > North Bridge > UMA Frame Buffer Size'
    }
    # PC de marca o notebook: casi siempre solo estan estas cuatro
    OEM = @{
        Tecla = 'F2, F10 o Supr al prender (la pantalla de arranque te dice cual)'
        Uefi = 'Boot > Boot Mode: UEFI (Legacy o CSM apagado)'
        Seguro = 'Security o Boot > Secure Boot: Enabled'
        Tpm = @{ amd = 'Security > TPM / AMD fTPM: Enabled'; intel = 'Security > TPM / Intel PTT: Enabled' }
        Virt = @{ amd = 'Advanced, Configuration o Security > SVM / Virtualization Technology: Enabled'; intel = 'Advanced, Configuration o Security > Intel Virtualization Technology (VT-x): Enabled' }
    }
    Generica = @{
        Tecla = 'Supr o F2 al prender la PC (la pantalla de arranque te dice cual)'
        Uefi = 'busca "CSM" y ponelo en Disabled (o "Boot Mode: UEFI")'
        Seguro = 'busca "Secure Boot" (casi siempre en Boot o Security)'
        Tpm = @{ amd = 'busca "fTPM" o "TPM" (casi siempre en Advanced o Security)'; intel = 'busca "PTT" o "TPM" (casi siempre en Advanced o Security)' }
        Virt = @{ amd = 'busca "SVM Mode" (casi siempre en Advanced > CPU Configuration)'; intel = 'busca "Intel Virtualization Technology" o "VT-x" (casi siempre en Advanced > CPU Configuration)' }
        Rebar = 'busca "Above 4G Decoding" y "Re-Size BAR Support" (casi siempre en Advanced > PCI Subsystem o Chipset)'
        Ram = @{ amd = 'busca "EXPO", "XMP" o "DOCP" (casi siempre en la seccion de overclock)'; intel = 'busca "XMP" (casi siempre en la seccion de overclock)' }
        Latencia = 'busca un perfil "Low Latency" en la seccion de la memoria'
        Uma = 'busca "UMA Frame Buffer Size" (casi siempre en Advanced > AMD CBS > NBIO > GFX Configuration)'
    }
}
# Tecla para entrar a la BIOS en PCs de marca y notebooks (por el fabricante de la PC)
$BiosTeclaOem = @(
    @('Dell', 'F2 al prender la PC'),
    @('HP|Hewlett', 'F10 al prender la PC (o Esc y despues F10)'),
    @('Lenovo', 'F1 o F2 al prender la PC (en algunas notebooks, el boton Novo)'),
    @('Acer|ASUS|Gigabyte|Samsung|Toshiba|Dynabook', 'F2 al prender la PC'),
    @('Micro-Star|MSI', 'Supr al prender la PC')
)
$BiosColor = @{ Ok = '#81C995'; Falta = '#F28B82'; Revisar = '#E5B567'; NoCompat = '#9AA0A6'; NoAplica = '#9AA0A6' }
$BiosIcono = @{ Ok = 0xE73E; Falta = 0xE711; Revisar = 0xE897; NoCompat = 0xE7BA; NoAplica = 0xE738 }
$BiosEstadoNombre = @{ Ok = 'Activado'; Falta = 'Falta activarlo'; Revisar = 'Revisalo vos'; NoCompat = 'No compatible con tu PC'; NoAplica = 'No aplica' }

# Texto con datos en el medio: se traduce el molde entero y despues se ponen los datos
function Texto-Bios([string]$molde) { return ((Traducir $molde) -f $args) }

# Firmware de arranque (GetFirmwareType de Windows) y lectura de valores REG_RESOURCE_LIST, que .NET no lee
function Cargar-BiosApi {
    if ('XucaWin.Bios' -as [type]) { return $true }
    try {
        Add-Type -Namespace XucaWin -Name Bios -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool GetFirmwareType(ref uint t); [DllImport("advapi32.dll", CharSet = CharSet.Unicode)] public static extern int RegGetValue(IntPtr k, string sub, string val, uint flags, IntPtr tipo, byte[] datos, ref uint largo);'
        return $true
    } catch { return $false }
}

# 'UEFI', 'Legacy' o $null si no se pudo saber
function Leer-Firmware {
    if (Cargar-BiosApi) {
        try { $t = [uint32]0; if ([XucaWin.Bios]::GetFirmwareType([ref]$t)) { if ($t -eq 2) { return 'UEFI' }; if ($t -eq 1) { return 'Legacy' } } } catch { }
    }
    try { $v = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'PEFirmwareType' -ErrorAction Stop).PEFirmwareType } catch { $v = $null }
    if ($v -eq 2) { return 'UEFI' }
    if ($v -eq 1) { return 'Legacy' }
    return $null
}

# Rangos de memoria que Windows le dio a la placa de video: @{ Inicio; Largo } en bytes.
# Se leen del mapa de recursos del registro (WMI no muestra los rangos grandes de Resizable BAR); si falla, de WMI.
function Rangos-Gpu([string]$pnp) {
    $r = New-Object Collections.ArrayList
    try {
        $pdo = (Get-PnpDeviceProperty -InstanceId $pnp -KeyName 'DEVPKEY_Device_PDOName' -ErrorAction Stop).Data
        if ($pdo -and (Cargar-BiosApi)) {
            $hk = [IntPtr]::new(-2147483646)   # HKEY_LOCAL_MACHINE
            $sub = 'HARDWARE\RESOURCEMAP\PnP Manager\PnpManager'
            $largo = [uint32]0
            [void][XucaWin.Bios]::RegGetValue($hk, $sub, ($pdo + '.Translated'), 0xFFFF, [IntPtr]::Zero, $null, [ref]$largo)
            if ($largo -ge 20) {
                $b = New-Object byte[] $largo
                if ([XucaWin.Bios]::RegGetValue($hk, $sub, ($pdo + '.Translated'), 0xFFFF, [IntPtr]::Zero, $b, [ref]$largo) -eq 0) {
                    # CM_RESOURCE_LIST: cantidad, y por cada bloque bus (8 bytes), version (4), cantidad (4) y descriptores de 20 bytes (16 en 32 bits)
                    $paso = $(if ([Environment]::Is64BitOperatingSystem) { 20 } else { 16 })
                    $p = 4
                    for ($f = 0; $f -lt [BitConverter]::ToUInt32($b, 0); $f++) {
                        $n = [BitConverter]::ToUInt32($b, $p + 12)
                        $p += 16
                        for ($i = 0; ($i -lt $n) -and ($p + $paso -le $b.Length); $i++) {
                            $tipo = $b[$p]; $fl = [BitConverter]::ToUInt16($b, $p + 2)
                            $ini = [BitConverter]::ToUInt64($b, $p + 4); $lar = [uint64][BitConverter]::ToUInt32($b, $p + 12)
                            # 3 = memoria; 7 = memoria grande (el largo viene corrido segun las flags)
                            if ($tipo -eq 7) { if ($fl -band 0x200) { $lar = $lar -shl 8 } elseif ($fl -band 0x400) { $lar = $lar -shl 16 } elseif ($fl -band 0x800) { $lar = $lar -shl 32 } }
                            if (($tipo -eq 3) -or ($tipo -eq 7)) { [void]$r.Add(@{ Inicio = $ini; Largo = $lar }) }
                            $p += $paso
                        }
                    }
                }
            }
        }
    } catch { }
    if ($r.Count -eq 0) {
        try {
            $ent = Get-CimInstance Win32_PnPEntity -Filter ("DeviceID='" + $pnp.Replace('\', '\\') + "'") -ErrorAction Stop
            foreach ($m in @(Get-CimAssociatedInstance -InputObject $ent -ResultClassName Win32_DeviceMemoryAddress -ErrorAction Stop)) {
                [void]$r.Add(@{ Inicio = [uint64]$m.StartingAddress; Largo = [uint64]($m.EndingAddress - $m.StartingAddress + 1) })
            }
        } catch { }
    }
    return , $r
}

# Hasta cuantos MT/s da el kit, sacado del numero de parte (0 si no se reconoce)
function Velocidad-Kit([string]$pn) {
    $pn = ([string]$pn).Trim().ToUpperInvariant()
    $v = 0
    if ($pn -match '^F[45]-(\d{4})') { $v = [int]$Matches[1] }                                  # G.Skill: F4-3600C16-8GVKB
    elseif ($pn -match '^CM[A-Z0-9]*?X[45]M\d[A-Z](\d{4})') { $v = [int]$Matches[1] }           # Corsair: CMK16GX4M2B3200C16
    elseif ($pn -match '^(KF|HX)\d(\d{2})C') { $v = [int]$Matches[2] * 100 }                   # Kingston Fury / HyperX: KF436C17BB/8
    elseif ($pn -match '^(BL|CP)(\d+K)?\d+G(\d{2})C') { $v = [int]$Matches[3] * 100 }          # Crucial Ballistix y Pro: BL8G36C16U4B
    elseif ($pn -match '^BLS(\d+K)?\d+G4D(\d{2})') { $v = [int]$Matches[2] * 100 }             # Ballistix Sport: BLS8G4D32AESBK
    elseif ($pn -match '^(T|FF)[A-Z0-9]*?D[45]\d{1,2}G(\d{4})') { $v = [int]$Matches[2] }      # TeamGroup: TF3D416G3600HC18J
    elseif ($pn -match '^PV[A-Z]?[45]\d{1,2}G(\d{2,3})C') { $v = $(if ($Matches[1].Length -eq 3) { [int]$Matches[1] * 10 } else { [int]$Matches[1] * 100 }) }   # Patriot: PVS416G320C6K
    if (($v -lt 1600) -or ($v -gt 12000)) { return 0 }
    return $v
}

function Item-Bios([string]$id, [string]$titulo, [string]$estado, $lineas, [string]$ruta) {
    return @{ Id = $id; Titulo = $titulo; Estado = $estado; Lineas = @($lineas | Where-Object { $_ }); Ruta = $ruta }
}

# Ruta de una opcion para la marca y el procesador de esta PC
function Ruta-Bios($pl, [string]$op) {
    $m = $BiosMarcas[$pl.Clave]
    $v = $m[$op]
    if (-not $v) { $v = $BiosMarcas.Generica[$op] }
    if ($v -is [hashtable]) { $v = $(if ($pl.Cpu -eq 'intel') { $v.intel } else { $v.amd }) }
    return [string]$v
}

# Que soportan el procesador y el chipset de la placa (sacado de los nombres). $null = no se sabe.
#   CpuGen: generacion de Intel (2 a 14; 99 = Core Ultra) o serie de Ryzen (1 a 9)
#   RebarCpu / TpmCpu: 'si' o 'no'. RebarPlaca: 'si', 'bios' (solo con BIOS nueva), 'quizas' (algunos modelos) o 'no'
function Compat-Bios($pl) {
    $c = @{ CpuGen = $null; Chipset = $null; RebarCpu = $null; RebarPlaca = $null; TpmCpu = $null }
    $n = $pl.CpuNombre
    if ($pl.Cpu -eq 'intel') {
        if ($n -match '(?i)Core\s*Ultra') { $c.CpuGen = 99 }
        elseif ($n -match '(?i)\bi[3579]-(\d{4,5})') { $c.CpuGen = $(if ($Matches[1].Length -eq 5) { [int]$Matches[1].Substring(0, 2) } else { [int]$Matches[1].Substring(0, 1) }) }
        if ($c.CpuGen) {
            $c.RebarCpu = $(if ($c.CpuGen -ge 10) { 'si' } else { 'no' })
            # Intel PTT (el TPM integrado) llego con la 4ta generacion
            $c.TpmCpu = $(if ($c.CpuGen -ge 4) { 'si' } else { 'no' })
        }
    } elseif ($pl.Cpu -eq 'amd') {
        if ($n -match '(?i)Ryzen\s+(?:Threadripper\s+)?(?:\d\s+)?(?:PRO\s+)?(\d)\d{3}([A-Z0-9]*)') {
            $c.CpuGen = [int]$Matches[1]
            # Smart Access Memory: Ryzen 3000 en adelante, menos las APU 3200G y 3400G (que son de la generacion anterior)
            $c.RebarCpu = $(if (($c.CpuGen -le 2) -or (($c.CpuGen -eq 3) -and ($Matches[2] -match '^G'))) { 'no' } else { 'si' })
            $c.TpmCpu = 'si'
        } elseif ($n -match '(?i)\b(FX|Phenom)\b') { $c.RebarCpu = 'no'; $c.TpmCpu = 'no' }
    }
    # Chipset por el modelo de la placa (B450, Z790...): la primera cifra es la serie
    if ($pl.Modelo -match '(?i)(?<![A-Z0-9])([ABHQXZ])([1-9])\d0E?(?![0-9])') {
        $letra = $Matches[1].ToUpper(); $serie = [int]$Matches[2]
        $c.Chipset = ($Matches[0]).ToUpper()
        if ($pl.Cpu -eq 'amd') {
            # AMD: casi ninguna placa (A, B, X de las series 400, 500 y 600) lo tuvo de fabrica: lo agregaron con BIOS nuevas. Recien las series 800 en adelante lo traen.
            $c.RebarPlaca = $(switch ($serie) { 3 { $(if ($letra -eq 'A') { 'no' } else { 'quizas' }) } { $_ -in 4, 5, 6, 7 } { 'bios' } default { $(if ($serie -ge 8) { 'si' } else { $null }) } })
        } elseif ($pl.Cpu -eq 'intel') {
            $c.RebarPlaca = $(if ($serie -le 3) { 'no' } elseif ($serie -le 5) { 'bios' } else { 'si' })
        }
    }
    return $c
}

# Lee todo. Devuelve @{ Pl = datos de la PC; Items = lista de opciones con su estado }
function Leer-Bios {
    $pl = @{ Cpu = ''; CpuNombre = ''; Marca = ''; Modelo = ''; Fabricante = ''; Clave = 'Generica'; Limitada = $false; Notebook = $false; Bios = ''; BiosFecha = $null; Firmware = $null; Tecla = ''; RamTotal = 0; RamTexto = ''; Gpu = '' }
    $items = New-Object Collections.ArrayList
    # --- Plataforma ---
    try {
        $c = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue)[0]
        if ($c) {
            $pl.CpuNombre = (([string]$c.Name) -replace '\((R|TM)\)', '' -replace '\s+', ' ').Trim()
            $pl.Cpu = $(switch -Regex ([string]$c.Manufacturer) { 'AuthenticAMD' { 'amd' } 'GenuineIntel' { 'intel' } default { '' } })
            $pl.VirtCpu = $c.VirtualizationFirmwareEnabled
        }
    } catch { }
    try {
        $bb = @(Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue)[0]
        if ($bb) { $pl.Marca = ([string]$bb.Manufacturer).Trim(); $pl.Modelo = ([string]$bb.Product).Trim() }
    } catch { }
    try {
        $bi = @(Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue)[0]
        if ($bi) { $pl.Bios = ([string]$bi.SMBIOSBIOSVersion).Trim(); try { $pl.BiosFecha = [datetime]$bi.ReleaseDate } catch { } }
    } catch { }
    $cs = $null
    try { $cs = @(Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue)[0] } catch { }
    if ($cs) { $pl.Fabricante = ([string]$cs.Manufacturer).Trim(); $pl.RamTotal = [uint64]$cs.TotalPhysicalMemory; $pl.Hyperv = [bool]$cs.HypervisorPresent }
    try {
        $chasis = @(Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue | ForEach-Object { $_.ChassisTypes })
        # Notebook: bateria, chasis de notebook o tipo de PC movil (asi la BIOS de notebook usa los nombres de menu de marca)
        $pl.Notebook = (@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0) -or (@($chasis | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }).Count -gt 0) -or ($cs -and ([int]$cs.PCSystemType -eq 2))
    } catch { }
    $pl.Clave = $(switch -Regex ($pl.Marca) { 'ASUS' { 'ASUS' } 'Micro-Star|MSI' { 'MSI' } 'Gigabyte' { 'Gigabyte' } 'ASRock' { 'ASRock' } 'Biostar' { 'Biostar' } default { 'Generica' } })
    # PC de marca: la placa la hace el mismo fabricante de la PC
    $oem = ("$($pl.Marca) $($pl.Fabricante)" -match '(?i)\b(Dell|HP|Hewlett|Lenovo|Acer|Toshiba|Dynabook|Fujitsu|Samsung|Huawei|Microsoft|Medion|Sony|Packard|Alienware)\b')
    if ($pl.Notebook -or $oem) {
        $pl.Limitada = $true; $pl.Clave = 'OEM'
        $pl.Tecla = $BiosMarcas.OEM.Tecla
        foreach ($t in $BiosTeclaOem) { if ($pl.Fabricante -match ('(?i)' + $t[0])) { $pl.Tecla = $t[1]; break } }
    } else { $pl.Tecla = $BiosMarcas[$pl.Clave].Tecla }
    $pl.Firmware = Leer-Firmware
    $cp = Compat-Bios $pl
    $pl.Compat = $cp
    $pl.ActualizarBios = $false
    # Pagina de soporte de la placa (como en Buscar drivers): el primer resultado de DuckDuckGo en el sitio de la marca
    $sitio = $(switch ($pl.Clave) { 'ASUS' { 'asus.com' } 'MSI' { 'msi.com' } 'Gigabyte' { 'gigabyte.com' } 'ASRock' { 'asrock.com' } 'Biostar' { 'biostar.com.tw' } default { '' } })
    $pl.BiosLink = $(if ($sitio -and $pl.Modelo) { 'https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky site:' + $sitio + ' ' + $pl.Modelo + ' support BIOS') } elseif ($pl.Modelo) { 'https://www.google.com/search?q=' + [uri]::EscapeDataString($pl.Marca + ' ' + $pl.Modelo + ' BIOS') } else { '' })

    # --- Placa de video aparte (como Leer-Gpu) y graficos integrados ---
    $vids = @()
    try { $vids = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name }) } catch { }
    $gpu = @($vids | Where-Object { $_.Name -match '(?i)nvidia' })[0]
    if (-not $gpu) { $gpu = @($vids | Where-Object { ($_.Name -match '(?i)radeon') -and ($_.Name -match '(?i)\bRX\s*\d{3,4}') })[0] }
    if (-not $gpu) { $gpu = @($vids | Where-Object { $_.Name -match '(?i)\bArc\b.*\b[AB]\d{3}' })[0] }
    $igp = @($vids | Where-Object { ($_ -ne $gpu) -and ($_.Name -match '(?i)Radeon\s*(\(TM\))?\s*(\d{3}M\s*)?Graphics|Radeon.*\b\d{3}M\b|Radeon Vega|\bVega\b|Intel.*(UHD|Iris|HD Graphics)') })[0]
    $gpuNom = $(if ($gpu) { (([string]$gpu.Name) -replace '\((R|TM)\)', '').Trim() } else { '' })
    $pl.Gpu = $gpuNom

    # --- Modo UEFI ---
    $rUefi = Ruta-Bios $pl 'Uefi'
    if ($pl.Firmware -eq 'UEFI') { [void]$items.Add((Item-Bios 'uefi' 'Modo UEFI (CSM apagado)' 'Ok' @('Tu PC arranca en modo UEFI.') '')) }
    elseif ($pl.Firmware -eq 'Legacy') { [void]$items.Add((Item-Bios 'uefi' 'Modo UEFI (CSM apagado)' 'Falta' @('Tu PC arranca en modo Legacy (CSM). Resizable BAR y Secure Boot necesitan UEFI.', 'Ojo: antes de apagar el CSM, el disco de Windows tiene que ser GPT. Si es MBR, convertilo primero con mbr2gpt; si no, Windows no arranca.') $rUefi)) }
    else { [void]$items.Add((Item-Bios 'uefi' 'Modo UEFI (CSM apagado)' 'Revisar' @('No se pudo leer el modo de arranque.') $rUefi)) }

    # --- Secure Boot ---
    $sb = $null
    try { $sb = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -Name 'UEFISecureBootEnabled' -ErrorAction Stop).UEFISecureBootEnabled } catch { }
    $porQue = 'Lo piden Windows 11 y algunos antitrampas (Vanguard de Valorant, el de Battlefield 6). No cambia los FPS.'
    if ($sb -eq 1) { [void]$items.Add((Item-Bios 'seguro' 'Secure Boot' 'Ok' @() '')) }
    elseif (($sb -eq 0) -or ($pl.Firmware -eq 'Legacy')) {
        $l = @($porQue)
        if ($pl.Firmware -eq 'Legacy') { $l += 'Primero tenes que pasar a modo UEFI.' }
        [void]$items.Add((Item-Bios 'seguro' 'Secure Boot' 'Falta' $l (Ruta-Bios $pl 'Seguro')))
    } else { [void]$items.Add((Item-Bios 'seguro' 'Secure Boot' 'Revisar' @('No se pudo leer.', $porQue) (Ruta-Bios $pl 'Seguro'))) }

    # --- TPM 2.0 (Win32_Tpm pide admin y sin admin tarda 5 s en fallar: ahi se mira si esta el dispositivo TPM 2.0, ACPI\MSFT0101) ---
    $tpmNom = $(if ($pl.Cpu -eq 'intel') { 'TPM 2.0 (Intel PTT)' } elseif ($pl.Cpu -eq 'amd') { 'TPM 2.0 (AMD fTPM)' } else { 'TPM 2.0' })
    $tpmPor = 'Lo piden Windows 11 y algunos antitrampas. No cambia los FPS.'
    $tpmEst = $null; $tpmVer = ''
    $esAdmin = $false
    try { $esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) } catch { }
    if ($esAdmin) {
        try {
            $tp = @(Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop)[0]
            if (-not $tp) { $tpmEst = 'Falta' }
            else {
                $tpmVer = (([string]$tp.SpecVersion) -split ',')[0].Trim()
                $tpmEst = $(if ($tp.IsEnabled_InitialValue -and ($tpmVer -like '2.*')) { 'Ok' } else { 'Falta' })
            }
        } catch { }
    }
    if (-not $tpmEst) {
        try { if (@(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='SecurityDevices'" -ErrorAction Stop | Where-Object { [string]$_.PNPDeviceID -match '(?i)MSFT0101' }).Count -gt 0) { $tpmEst = 'Ok'; $tpmVer = '2.0' } } catch { }
    }
    if ($tpmEst -eq 'Ok') { [void]$items.Add((Item-Bios 'tpm' $tpmNom 'Ok' @(Texto-Bios 'Activado (version {0}).' $tpmVer) '')) }
    elseif (($tpmEst -eq 'Falta') -and ($cp.TpmCpu -eq 'no')) {
        [void]$items.Add((Item-Bios 'tpm' 'TPM 2.0' 'NoCompat' @('Tu procesador no tiene TPM 2.0 integrado (en Intel llego con la 4ta generacion; en AMD, con los Ryzen).', 'Algunas placas tienen un conector para un modulo TPM aparte: fijate en el manual de la tuya.') ''))
    } elseif ($tpmEst -eq 'Falta') {
        $l = @($tpmPor)
        if ($tpmVer -and ($tpmVer -notlike '2.*')) { $l = @((Texto-Bios 'Tenes TPM {0}: Windows 11 pide 2.0.' $tpmVer)) + $l }
        [void]$items.Add((Item-Bios 'tpm' $tpmNom 'Falta' $l (Ruta-Bios $pl 'Tpm')))
    } else { [void]$items.Add((Item-Bios 'tpm' $tpmNom 'Revisar' @('No se pudo leer.', $tpmPor) (Ruta-Bios $pl 'Tpm'))) }

    # --- Virtualizacion (con Hyper-V prendido, Windows la oculta pero esta activada) ---
    $vNom = $(if ($pl.Cpu -eq 'intel') { 'Virtualizacion (Intel VT-x)' } elseif ($pl.Cpu -eq 'amd') { 'Virtualizacion (SVM)' } else { 'Virtualizacion' })
    $vPor = 'Activala si usas emuladores de Android (BlueStacks, LDPlayer), WSL o maquinas virtuales. No baja los FPS por si sola.'
    if ($pl.VirtCpu -eq $true) { [void]$items.Add((Item-Bios 'virt' $vNom 'Ok' @() '')) }
    elseif ($pl.Hyperv) { [void]$items.Add((Item-Bios 'virt' $vNom 'Ok' @('Activada: Windows la esta usando (Hyper-V o la seguridad basada en virtualizacion).') '')) }
    elseif ($pl.VirtCpu -eq $false) { [void]$items.Add((Item-Bios 'virt' $vNom 'Falta' @($vPor) (Ruta-Bios $pl 'Virt'))) }
    else { [void]$items.Add((Item-Bios 'virt' $vNom 'Revisar' @('No se pudo leer.', $vPor) (Ruta-Bios $pl 'Virt'))) }

    # --- Resizable BAR y Above 4G Decoding ---
    $rbNom = $(if (($pl.Cpu -eq 'amd') -and ($gpuNom -match '(?i)radeon')) { 'Resizable BAR (Smart Access Memory)' } else { 'Resizable BAR' })
    $a4Nom = 'Above 4G Decoding'
    $limTxt = 'En notebooks y PCs de marca la BIOS casi nunca tiene esta opcion.'
    if ($pl.Limitada) {
        [void]$items.Add((Item-Bios 'rebar' $rbNom 'NoAplica' @($limTxt) ''))
        [void]$items.Add((Item-Bios 'a4g' $a4Nom 'NoAplica' @($limTxt) ''))
    } elseif (-not $gpu) {
        [void]$items.Add((Item-Bios 'rebar' $rbNom 'NoAplica' @('No tenes placa de video aparte: con graficos integrados no hace falta.') ''))
        [void]$items.Add((Item-Bios 'a4g' $a4Nom 'NoAplica' @('Solo hace falta para Resizable BAR, con placa de video aparte.') ''))
    } elseif ($gpuNom -match '(?i)GTX|RTX\s*20\d\d|\bRX\s*(4\d\d|5\d\d|5\d{3}|Vega)\b') {
        [void]$items.Add((Item-Bios 'rebar' $rbNom 'NoAplica' @('Tu placa de video no lo soporta (lo tienen las NVIDIA RTX 30 en adelante, las AMD RX 6000 en adelante y las Intel Arc).') ''))
        [void]$items.Add((Item-Bios 'a4g' $a4Nom 'NoAplica' @('Solo hace falta para Resizable BAR, y tu placa de video no lo soporta.') ''))
    } else {
        $rg = Rangos-Gpu ([string]$gpu.PNPDeviceID)
        $max = [uint64]0; $alto = $false
        foreach ($x in $rg) { if ($x.Largo -gt $max) { $max = $x.Largo }; if ($x.Inicio -ge 0x100000000) { $alto = $true } }
        $bar1 = 0
        if ($gpuNom -match '(?i)nvidia') {
            $q = Correr-Smi '-q -d MEMORY'
            if ($q.Ok -and ($q.Texto -match '(?s)BAR1 Memory Usage\s+Total\s*:\s*(\d+)\s*MiB')) { $bar1 = [int]$Matches[1] }
        }
        # NVIDIA: BAR1 de mas de 256 MiB. Resto: el rango mas grande (1 GB o mas = activado; 256 MB = apagado).
        $rb = $null
        if ($bar1 -gt 0) { $rb = ($bar1 -gt 256) }
        elseif ($max -ge 1GB) { $rb = $true }
        elseif (($max -gt 0) -and ($max -le 512MB)) { $rb = $false }
        $tam = $(if ($bar1 -gt 256) { [math]::Round($bar1 / 1024, 1) } elseif ($max -ge 1GB) { [math]::Round($max / 1GB, 1) } else { 0 })
        $rRebar = Ruta-Bios $pl 'Rebar'
        if ($rb -eq $true) {
            $l = @(Texto-Bios 'Activado: el procesador ve toda la memoria de la placa de video de una vez ({0} GB). Da unos FPS mas en muchos juegos.' $tam)
            if ($gpuNom -match '(?i)nvidia') { $l += 'En NVIDIA, el driver lo usa solo en los juegos que tiene habilitados.' }
            [void]$items.Add((Item-Bios 'rebar' $rbNom 'Ok' $l ''))
        } elseif (($cp.RebarCpu -eq 'no') -or ($cp.RebarPlaca -eq 'no')) {
            # Apagado (o sin leer) y el procesador o el chipset no lo soportan: no hay nada que activar
            $l = $(if ($cp.RebarCpu -eq 'no') { @('Tu procesador no lo soporta: en Intel hace falta un Core de 10ma generacion o mas nuevo, y en AMD un Ryzen 3000 o mas nuevo (menos los 3200G y 3400G).') } else { @((Texto-Bios 'Tu placa (chipset {0}) no lo soporta: en Intel hace falta una placa serie 400 o mas nueva, y en AMD una B350/X370 con BIOS nueva o una serie 400 o mas nueva.' $cp.Chipset)) })
            [void]$items.Add((Item-Bios 'rebar' $rbNom 'NoCompat' $l ''))
        } elseif ($rb -eq $false) {
            $l = @('El procesador ve la memoria de la placa de video de a 256 MB. Activandolo ganas unos FPS en muchos juegos.', 'Necesita Above 4G Decoding y modo UEFI.')
            if ($cp.RebarPlaca -eq 'bios') { $l += (Texto-Bios 'Tu placa (chipset {0}) lo tiene solo con una BIOS nueva: si no ves la opcion, actualiza la BIOS desde la pagina de tu placa.' $cp.Chipset); if ($pl.BiosFecha) { $l += (Texto-Bios 'Tu BIOS es de {0}: si es vieja, seguro no la tiene.' $pl.BiosFecha.ToString('MM/yyyy')) }; $pl.ActualizarBios = $true }
            elseif ($cp.RebarPlaca -eq 'quizas') { $l += (Texto-Bios 'Con tu placa (chipset {0}) depende del modelo: algunas lo agregaron con una BIOS nueva y otras nunca. Fijate en la pagina de tu placa.' $cp.Chipset); $pl.ActualizarBios = $true }
            else { $l += 'Si no ves la opcion, actualiza la BIOS: muchas placas la agregaron despues.'; $pl.ActualizarBios = $true }
            if ($pl.Firmware -eq 'Legacy') { $l += 'Primero tenes que pasar a modo UEFI.' }
            [void]$items.Add((Item-Bios 'rebar' $rbNom 'Falta' $l $rRebar))
        } else { [void]$items.Add((Item-Bios 'rebar' $rbNom 'Revisar' @('No se pudo leer.') $rRebar)) }
        if (($rb -ne $true) -and (($cp.RebarCpu -eq 'no') -or ($cp.RebarPlaca -eq 'no'))) { [void]$items.Add((Item-Bios 'a4g' $a4Nom 'NoAplica' @('Solo hace falta para Resizable BAR, y tu PC no lo soporta.') '')) }
        elseif (($rb -eq $true) -or $alto) { [void]$items.Add((Item-Bios 'a4g' $a4Nom 'Ok' @() '')) }
        elseif ($rg.Count -gt 0) { [void]$items.Add((Item-Bios 'a4g' $a4Nom 'Falta' @('Hace falta para Resizable BAR: activalos juntos.') $rRebar)) }
        else { [void]$items.Add((Item-Bios 'a4g' $a4Nom 'Revisar' @('No se pudo leer.') $rRebar)) }
    }

    # --- Perfil de la RAM (XMP / EXPO / DOCP) ---
    $mods = @()
    try { $mods = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | Where-Object { $_.Capacity -gt 0 }) } catch { }
    $tipoN = $(if ($mods.Count -gt 0) { [int]$mods[0].SMBIOSMemoryType } else { 0 })
    $tipo = $(switch ($tipoN) { 26 { 'DDR4' } 34 { 'DDR5' } 24 { 'DDR3' } default { '' } })
    $actual = [int](@($mods | ForEach-Object { [int]$_.ConfiguredClockSpeed } | Measure-Object -Minimum).Minimum)
    $gbRam = $(if ($pl.RamTotal) { [math]::Round($pl.RamTotal / 1GB) } else { [math]::Round((@($mods | ForEach-Object { [uint64]$_.Capacity }) | Measure-Object -Sum).Sum / 1GB) })
    $pl.RamTexto = ([string]$gbRam + ' GB')
    if ($tipo) { $pl.RamTexto += ' ' + $tipo }
    if ($actual -gt 0) { $pl.RamTexto += ' ' + (Texto-Bios 'a {0} MT/s' $actual) }
    if ($mods.Count -gt 0) { $pl.RamTexto += ', ' + $mods.Count + ' ' + $(if ($mods.Count -eq 1) { 'modulo' } else { 'modulos' }) }
    $perfil = $(if ($pl.Cpu -eq 'intel') { 'XMP' } elseif ($tipo -eq 'DDR5') { 'EXPO' } elseif ($pl.Clave -eq 'ASUS') { 'D.O.C.P.' } elseif ($pl.Clave -eq 'MSI') { 'A-XMP' } else { 'XMP' })
    $ramNom = 'Perfil de la RAM (' + $perfil + ')'
    $extra = @()
    if ($mods.Count -eq 1) { $extra += 'Tenes un solo modulo de RAM: con dos iguales anda en dual channel y se notan los FPS.' }
    $pns = @($mods | ForEach-Object { ([string]$_.PartNumber).Trim() + '|' + [string]$_.Capacity } | Sort-Object -Unique)
    if ($pns.Count -gt 1) { $extra += 'Tus modulos de RAM son distintos: pueden no aguantar el perfil. Lo ideal es un kit de modulos iguales.' }
    if ($pl.Limitada) { [void]$items.Add((Item-Bios 'ram' $ramNom 'NoAplica' (@('En notebooks y PCs de marca la BIOS casi nunca deja elegir el perfil de la RAM.') + $extra) '')) }
    elseif ((-not $tipo) -or ($tipo -eq 'DDR3') -or ($actual -le 0)) { [void]$items.Add((Item-Bios 'ram' $ramNom 'Revisar' (@('No se pudo leer la velocidad de tu RAM.') + $extra) (Ruta-Bios $pl 'Ram'))) }
    else {
        # Velocidades base (JEDEC): si anda en una de estas, el perfil esta apagado
        $jedec = $(if ($tipo -eq 'DDR4') { @(2133, 2400, 2666, 2667, 2933, 3200) } else { @(4000, 4400, 4800, 5200, 5600, 6400) })
        $base = (@($jedec | Where-Object { [math]::Abs($_ - $actual) -le 2 }).Count -gt 0)
        $kit = [int](@($mods | ForEach-Object { Velocidad-Kit $_.PartNumber } | Where-Object { $_ -gt 0 } | Measure-Object -Minimum).Minimum)
        if ($kit -le 0) {
            # Sin numero de parte conocido: Speed sirve si no es una velocidad base (ahi es la del perfil)
            $vel = [int](@($mods | ForEach-Object { [int]$_.Speed } | Measure-Object -Minimum).Minimum)
            if (($vel -gt $actual) -and (@($jedec | Where-Object { [math]::Abs($_ - $vel) -le 2 }).Count -eq 0)) { $kit = $vel }
        }
        if (-not $base) {
            $l = @(Texto-Bios 'Activado: tu RAM anda a {0} MT/s.' $actual)
            if (($kit - $actual) -ge 200) {
                if (($pl.Cpu -eq 'amd') -and ($tipo -eq 'DDR5') -and ($actual -ge 6000)) { $l += (Texto-Bios 'Tu kit da hasta {0} MT/s, pero en los Ryzen 7000 y 9000 6000 es el punto justo: dejalo asi.' $kit) }
                else { $l += (Texto-Bios 'Tu kit da hasta {0} MT/s: si queres, elegi ese perfil.' $kit) }
            }
            [void]$items.Add((Item-Bios 'ram' $ramNom 'Ok' ($l + $extra) ''))
        } elseif ($kit -gt ($actual + 100)) {
            [void]$items.Add((Item-Bios 'ram' $ramNom 'Falta' (@((Texto-Bios 'Tu RAM anda a {0} MT/s y puede ir a {1} MT/s: activa {2}. Es gratis y da FPS.' $actual $kit $perfil)) + $extra) (Ruta-Bios $pl 'Ram')))
        } elseif ($kit -gt 0) {
            [void]$items.Add((Item-Bios 'ram' $ramNom 'Ok' (@((Texto-Bios 'Tu RAM ya anda a la velocidad de su caja ({0} MT/s).' $actual)) + $extra) ''))
        } else {
            [void]$items.Add((Item-Bios 'ram' $ramNom 'Revisar' (@((Texto-Bios 'Anda a la velocidad base ({0} MT/s): si la caja de tu RAM dice mas, activa {1}.' $actual $perfil)) + $extra) (Ruta-Bios $pl 'Ram')))
        }
    }

    # --- Perfil de baja latencia de la RAM: no se puede leer desde Windows ---
    $latNom = 'Perfil de baja latencia de la RAM'
    if ($pl.Limitada) { [void]$items.Add((Item-Bios 'lat' $latNom 'NoAplica' @($limTxt) '')) }
    else {
        $l = @('No se puede leer desde Windows. Si tu placa lo tiene, ajusta los tiempos de la RAM para que responda mas rapido: da unos FPS mas, sobre todo en los minimos.')
        if (@($items | Where-Object { ($_.Id -eq 'ram') -and ($_.Estado -ne 'Ok') }).Count -gt 0) { $l += (Texto-Bios 'Primero activa {0}.' $perfil) }
        $l += (Texto-Bios 'Solo si aguanta: despues de activarlo, proba la estabilidad un rato con TestMem5 u OCCT. Si se cuelga o da errores, volve al perfil {0} comun.' $perfil)
        [void]$items.Add((Item-Bios 'lat' $latNom 'Revisar' $l (Ruta-Bios $pl 'Latencia')))
    }

    # --- Memoria del grafico integrado (UMA Frame Buffer, solo AMD) ---
    $umaNom = 'Memoria del grafico integrado (UMA Frame Buffer)'
    if ($pl.Cpu -eq 'intel') { [void]$items.Add((Item-Bios 'uma' $umaNom 'NoAplica' @('En Intel la memoria del grafico integrado es compartida y se ajusta sola: no hace falta tocarlo.') '')) }
    elseif ($pl.Limitada) { [void]$items.Add((Item-Bios 'uma' $umaNom 'NoAplica' @($limTxt) '')) }
    elseif (-not $igp) {
        $t = $(if ($gpu) { 'El grafico integrado esta apagado o no se usa: no hace falta tocarlo.' } else { 'No se encontro un grafico integrado.' })
        [void]$items.Add((Item-Bios 'uma' $umaNom 'NoAplica' @($t) ''))
    } else {
        # La memoria dedicada se lee de la clave del adaptador (AdapterRAM se corta en 4 GB)
        $mem = [uint64]0
        try {
            foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue)) {
                $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
                if ((-not $p) -or ([string]$p.DriverDesc -ne [string]$igp.Name)) { continue }
                $q = $p.'HardwareInformation.qwMemorySize'
                if ($q) { $mem = [uint64]$q }
                else {
                    $m = $p.'HardwareInformation.MemorySize'
                    if ($m -is [byte[]]) { if ($m.Length -ge 8) { $mem = [BitConverter]::ToUInt64($m, 0) } elseif ($m.Length -ge 4) { $mem = [BitConverter]::ToUInt32($m, 0) } }
                    elseif ($m) { $mem = [uint64]$m }
                }
                if ($mem) { break }
            }
        } catch { }
        if ((-not $mem) -and $igp.AdapterRAM) { $mem = [uint64]$igp.AdapterRAM }
        $mb = [int]($mem / 1MB)
        $mucha = ($pl.RamTotal -gt 8.5GB)
        $rUma = Ruta-Bios $pl 'Uma'
        if ($gpu) {
            # Con placa aparte, lo que tenga reservado el integrado es RAM que Windows no puede usar
            $monitor = 'Si tenes un monitor enchufado a la placa madre, no lo apagues: dejalo en el minimo.'
            if ($mb -le 0) { [void]$items.Add((Item-Bios 'uma' $umaNom 'Revisar' @('No se pudo leer. Tenes placa de video aparte: el integrado deberia estar en el minimo o apagado, porque lo que tenga reservado es RAM que no se usa.', $monitor) $rUma)) }
            elseif ($mb -gt 512) { [void]$items.Add((Item-Bios 'uma' $umaNom 'Falta' @((Texto-Bios 'Tenes placa de video aparte y el integrado tiene {0} MB reservados que no se usan: es RAM que perdes. Ponelo en el minimo o apagalo en la BIOS.' $mb), $monitor) $rUma)) }
            else { [void]$items.Add((Item-Bios 'uma' $umaNom 'Ok' @((Texto-Bios 'Tiene {0} MB, el minimo: con placa de video aparte no le hace falta mas.' $mb)) '')) }
        } elseif ($mb -le 0) {
            [void]$items.Add((Item-Bios 'uma' $umaNom 'Revisar' @($(if ($mucha) { 'No se pudo leer. Con mas de 8 GB de RAM, lo ideal es 2 GB.' } else { 'No se pudo leer. Con 8 GB de RAM o menos, lo ideal es de 512 MB a 1 GB.' })) $rUma))
        } elseif ($mucha) {
            if ($mb -gt 2048) { [void]$items.Add((Item-Bios 'uma' $umaNom 'Falta' @((Texto-Bios 'Tiene {0} MB: bajalo a 2 GB. Mas es inutil y te quita RAM.' $mb)) $rUma)) }
            elseif ($mb -lt 2000) { [void]$items.Add((Item-Bios 'uma' $umaNom 'Falta' @((Texto-Bios 'Tiene {0} MB: con mas de 8 GB de RAM, subilo a 2 GB para que los juegos anden mejor.' $mb)) $rUma)) }
            else { [void]$items.Add((Item-Bios 'uma' $umaNom 'Ok' @('Tiene 2 GB, lo ideal.') '')) }
        } else {
            if ($mb -gt 1024) { [void]$items.Add((Item-Bios 'uma' $umaNom 'Falta' @((Texto-Bios 'Tiene {0} MB: con 8 GB de RAM o menos, bajalo a 1 GB o 512 MB para no quedarte sin RAM.' $mb)) $rUma)) }
            elseif ($mb -lt 500) { [void]$items.Add((Item-Bios 'uma' $umaNom 'Falta' @((Texto-Bios 'Tiene {0} MB: subilo a 512 MB o 1 GB.' $mb)) $rUma)) }
            else { [void]$items.Add((Item-Bios 'uma' $umaNom 'Ok' @((Texto-Bios 'Tiene {0} MB, lo ideal para tu RAM.' $mb)) '')) }
        }
    }
    return @{ Pl = $pl; Items = $items }
}

# Cuantas estan activadas (sin contar las que no aplican ni las que no se pueden leer)
function Contar-Bios($rb) {
    $ok = @($rb.Items | Where-Object { $_.Estado -eq 'Ok' }).Count
    $falta = @($rb.Items | Where-Object { $_.Estado -eq 'Falta' }).Count
    return @{ Ok = $ok; Total = ($ok + $falta) }
}

# Cartel con el resultado: datos de la PC, resumen y una caja por opcion
function Resultado-Bios($rb, $cu) {
    $pl = $rb.Pl
    $w = Nuevo-Dialogo 600
    $sp = New-Object Windows.Controls.StackPanel
    $cab = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $cab.ColumnDefinitions.Add($c0); $cab.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $ic = Icono-Dialogo 0xE950 '#60A5FA' 42
    $ic.Margin = '0,0,14,0'
    $cab.Children.Add($ic) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $tx.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($tx, 1)
    $tx.Children.Add((Nuevo-Texto 'Ajustes de la BIOS' 17 '#FFFFFF' $true)) | Out-Null
    $datos = @()
    # La marca corta (Gigabyte en vez de Gigabyte Technology Co., Ltd.) si es una de las conocidas
    $placa = ($(if ($pl.Clave -in 'ASUS', 'MSI', 'Gigabyte', 'ASRock', 'Biostar') { $pl.Clave } else { $pl.Marca }) + ' ' + $pl.Modelo).Trim()
    if ($placa) {
        $t = 'Placa madre: ' + $placa
        if ($pl.Bios) { $t += ' - BIOS ' + $pl.Bios + $(if ($pl.BiosFecha) { ' (' + $pl.BiosFecha.ToString('dd/MM/yyyy') + ')' } else { '' }) }
        $datos += $t
    }
    if ($pl.CpuNombre) { $datos += ('Procesador: ' + $pl.CpuNombre) }
    if ($pl.RamTexto) { $datos += ('RAM: ' + $pl.RamTexto) }
    $datos += ('Placa de video: ' + $(if ($pl.Gpu) { $pl.Gpu } else { 'solo graficos integrados' }))
    $sub = Nuevo-Texto ($datos -join "`n") 12.5 '#9AA0A6' $false
    $sub.Margin = '0,4,0,0'; $sub.LineHeight = 19
    $tx.Children.Add($sub) | Out-Null
    $cab.Children.Add($tx) | Out-Null
    $sp.Children.Add($cab) | Out-Null
    $colRes = $(if ($cu.Total -gt 0 -and $cu.Ok -eq $cu.Total) { '#81C995' } else { '#E5B567' })
    $res = Nuevo-Texto (Texto-Bios 'Tenes {0} de {1} activadas.' $cu.Ok $cu.Total) 15 $colRes $true
    $res.Margin = '2,14,0,0'
    $sp.Children.Add($res) | Out-Null
    $notas = @()
    if ($pl.Limitada) { $notas += 'Es una notebook o una PC de marca: la mayoria de estas opciones no aparecen en su BIOS. Se revisan solo la virtualizacion, Secure Boot, TPM y el modo UEFI.' }
    $notas += ('Para entrar a la BIOS: ' + $pl.Tecla + '.')
    $notas += 'Los nombres cambian segun el modelo: si no lo encontras, usa la busqueda de la BIOS (F3 en ASUS y MSI).'
    $nt = Nuevo-Texto ($notas -join "`n") 12 '#C3C8D0' $false
    $nt.Margin = '2,4,0,0'; $nt.LineHeight = 18
    $sp.Children.Add($nt) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $lista.Margin = '0,0,6,0'
    # Primero lo que falta, despues lo que hay que revisar, lo activado y lo que no aplica
    foreach ($est in 'Falta', 'Revisar', 'Ok', 'NoCompat', 'NoAplica') {
        foreach ($it in @($rb.Items | Where-Object { $_.Estado -eq $est })) {
            $l = @($it.Lineas)
            if ($it.Ruta -and ($est -in 'Falta', 'Revisar')) { $l += ('Donde: ' + $it.Ruta) }
            $lista.Children.Add((Caja-Gpu ((Con-Enie $it.Titulo) + ': ' + (Con-Enie $BiosEstadoNombre[$est])) $BiosColor[$est] $BiosIcono[$est] $l $false)) | Out-Null
        }
    }
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'; $sv.MaxHeight = 430
    Scroll-Suave $sv
    $sv.Content = $lista
    $sp.Children.Add($sv) | Out-Null
    $izq = @()
    # /fw reinicia directo a la BIOS: solo anda en modo UEFI
    if ($pl.Firmware -eq 'UEFI') {
        $bFw = Nuevo-Boton 'Reiniciar y entrar a la BIOS' '#60A5FA'
        $bFw.Add_Click({
            if (-not (Confirmar 'Entrar a la BIOS' 'La PC se reinicia ya y entra directo a la BIOS. Guarda todo lo que tengas abierto antes de seguir.' 'Reiniciar' '#B3412F' 'Cancelar')) { return }
            try {
                $pr = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\shutdown.exe') -ArgumentList '/r /fw /t 0' -WindowStyle Hidden -PassThru -Wait -ErrorAction Stop
                if ($pr.ExitCode -ne 0) { Avisar 'No se pudo reiniciar' (Texto-Bios 'Windows no dejo reiniciar directo a la BIOS (codigo {0}). Reinicia la PC y entra con: {1}.' $pr.ExitCode $script:BiosTecla) }
            } catch { Avisar 'No se pudo reiniciar' $_.Exception.Message }
        })
        $izq += $bFw
    }
    # Si a algo le hace falta una BIOS nueva, la pagina de soporte de la placa
    if ($pl.ActualizarBios -and $pl.BiosLink) {
        $bPag = Nuevo-Boton 'Pagina de tu placa (BIOS)'
        $bPag.Tag = $pl.BiosLink
        $bPag.Add_Click({ Abrir-Normal ([string]$this.Tag) })
        $izq += $bPag
    }
    $script:BiosTecla = $pl.Tecla
    $bCer = Nuevo-Boton 'Cerrar'; $bCer.IsCancel = $true
    $sp.Children.Add((Fila-Botones $izq @($bCer))) | Out-Null
    $w.Content.Child = $sp
    [void]$w.ShowDialog()
}

function Abrir-Bios {
    $win.Cursor = [Windows.Input.Cursors]::Wait
    try { $rb = Leer-Bios } finally { $win.Cursor = $null }
    $cu = Contar-Bios $rb
    $script:BiosEstado.Foreground = (Pincel (Tema-Letra $(if (($cu.Total -gt 0) -and ($cu.Ok -eq $cu.Total)) { '#81C995' } else { '#E5B567' })))
    $script:BiosEstado.Text = (Con-Enie (Texto-Bios 'Ultima revision: tenes {0} de {1} activadas.' $cu.Ok $cu.Total))
    $script:BiosEstado.Visibility = 'Visible'
    Resultado-Bios $rb $cu
}

$bBios = Nuevo-Boton 'Revisar la BIOS' '#60A5FA'
$bBios.Add_Click({ Abrir-Bios })
$script:BiosEstado = Nuevo-Texto '' 12 '#81C995' $false
$script:BiosEstado.Margin = '0,8,0,0'; $script:BiosEstado.Visibility = 'Collapsed'
$cardBios = Nueva-Herramienta 'Ajustes de la BIOS' 'revisa que opciones utiles de la BIOS tenes activadas (Resizable BAR, Above 4G, perfil de la RAM, virtualizacion, memoria del grafico integrado y mas) y te dice donde activar las que te faltan segun tu placa y tu procesador.' 'sabes que te falta para sacarle todo a tu PC.' 'la app no cambia la BIOS: lo activas vos. Algunas cosas no se pueden leer desde Windows.' @($bBios)
$cardBios.Child.Children.Add($script:BiosEstado) | Out-Null
$spH.Children.Add($cardBios) | Out-Null

# --- Herramienta: undervolt y overclock de la placa de video ---
# Lee la placa (NVIDIA con nvidia-smi, que viene con su driver; AMD e Intel por el nombre) y recomienda valores segun lo que elijas.
# En NVIDIA de escritorio aplica sola lo seguro: limite de consumo y tope de reloj (con el tope baja el voltaje solo),
# y una tarea lo vuelve a poner en cada arranque. La curva no se toca desde aca: no hay forma oficial y cada placa aguanta distinto.
$GpuArchivo = Join-Path $BrioDir 'gpu_ajuste.txt'
$GpuTarea = 'BrioGPU'
$Grado = [string][char]0xB0
$UrlAfterburner = 'https://www.msi.com/Landing/afterburner/graphics-cards'
$RutaAfterburner = Join-Path ${env:ProgramFiles(x86)} 'MSI Afterburner\MSIAfterburner.exe'
$script:GpuMedida = $null
$script:GpuMidiendo = $null

# Valores de partida (NVIDIA): punto de la curva [mV, MHz] para Fresca y Equilibrado, memoria en Equilibrado
# y cuanto subir en Mas FPS. Gana la primera que coincide (3080/3090 antes que el resto de las 30).
$GpuNvidia = @(
    @{ Rx = 'RTX\s*50\d\d'; Fresca = @(850, 2400); Equil = @(900, 2650); Mem = 1000; OcCore = 150; OcMem = 1500 },
    @{ Rx = 'RTX\s*40\d\d'; Fresca = @(875, 2400); Equil = @(925, 2650); Mem = 500; OcCore = 150; OcMem = 1000 },
    @{ Rx = 'RTX\s*30(80|90)'; Fresca = @(800, 1700); Equil = @(850, 1800); Mem = 500; OcCore = 100; OcMem = 700 },
    @{ Rx = 'RTX\s*30\d\d'; Fresca = @(825, 1750); Equil = @(875, 1875); Mem = 500; OcCore = 100; OcMem = 800 },
    @{ Rx = 'RTX\s*20\d\d|GTX\s*16\d\d'; Fresca = @(825, 1750); Equil = @(875, 1850); Mem = 400; OcCore = 100; OcMem = 600 },
    @{ Rx = 'GTX\s*10\d\d'; Fresca = @(850, 1750); Equil = @(900, 1850); Mem = 300; OcCore = 100; OcMem = 400 }
)
# AMD Radeon RX (AMD Software > Rendimiento > Ajuste): [voltaje, limite de energia %] por objetivo.
# Las 9000 usan desfase de voltaje (negativo); las 5000 a 7000, voltaje maximo. 'max' = limite al maximo.
$GpuAmd = @(
    @{ Rx = 'RX\s*9\d{3}'; Desfase = $true; Fresca = @(-70, -15); Equil = @(-50, 0); Fps = @(-40, 'max') },
    @{ Rx = 'RX\s*7\d{3}'; Desfase = $false; Fresca = @(1050, -15); Equil = @(1080, 0); Fps = @(1100, 'max') },
    @{ Rx = 'RX\s*6\d{3}'; Desfase = $false; Fresca = @(1075, -10); Equil = @(1100, 0); Fps = @(1150, 'max') },
    @{ Rx = 'RX\s*5\d{3}'; Desfase = $false; Fresca = @(1000, -10); Equil = @(1050, 0); Fps = @(1100, 'max') }
)

function Ruta-Smi {
    foreach ($r in @((Join-Path $env:SystemRoot 'System32\nvidia-smi.exe'), (Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe'))) {
        if (Test-Path -LiteralPath $r) { return $r }
    }
    return $null
}

# Corre nvidia-smi sin ventana y espera hasta 10 s
function Correr-Smi([string]$argSmi) {
    $rs = Ruta-Smi
    if (-not $rs) { return @{ Ok = $false; Texto = 'No se encontro nvidia-smi.' } }
    try {
        $psi = New-Object Diagnostics.ProcessStartInfo $rs, $argSmi
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
        $pr = [Diagnostics.Process]::Start($psi)
        $so = $pr.StandardOutput.ReadToEndAsync(); $se = $pr.StandardError.ReadToEndAsync()
        if (-not $pr.WaitForExit(10000)) { try { $pr.Kill() } catch { }; return @{ Ok = $false; Texto = 'nvidia-smi no respondio.' } }
        return @{ Ok = ($pr.ExitCode -eq 0); Texto = ($so.Result + "`n" + $se.Result).Trim() }
    } catch { return @{ Ok = $false; Texto = $_.Exception.Message } }
}

function Num-Gpu([string]$s) {
    $v = 0.0
    if ($s -and [double]::TryParse($s.Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { return $v }
    return $null
}

# Que placa hay y como esta ahora. Prioridad: NVIDIA, despues AMD RX y despues Intel Arc de las que van aparte (no la integrada).
function Leer-Gpu {
    $gi = @{ Marca = $null; Nombre = ''; Notebook = $false; Smi = $false; Tabla = $null }
    $vids = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name } | ForEach-Object { [string]$_.Name })
    $nv = @($vids | Where-Object { $_ -match '(?i)nvidia' })
    $rx = @($vids | Where-Object { ($_ -match '(?i)radeon') -and ($_ -match '(?i)\bRX\s*\d{3,4}') })
    $arc = @($vids | Where-Object { $_ -match '(?i)\bArc\b.*\b[AB]\d{3}' })
    if ($nv.Count -gt 0) {
        $gi.Marca = 'nvidia'; $gi.Nombre = $nv[0]
        $q = Correr-Smi '-i 0 --query-gpu=name,power.limit,power.default_limit,power.min_limit,power.max_limit,clocks.max.graphics,temperature.gpu,power.draw,driver_version --format=csv,noheader,nounits'
        if ($q.Ok) {
            $cv = @($q.Texto.Split("`n")[0].Split(',') | ForEach-Object { $_.Trim() })
            if ($cv.Count -ge 9) {
                $gi.Smi = $true; $gi.Nombre = $cv[0]
                $gi.Pl = Num-Gpu $cv[1]; $gi.PlDef = Num-Gpu $cv[2]; $gi.PlMin = Num-Gpu $cv[3]; $gi.PlMax = Num-Gpu $cv[4]
                $gi.RelojMax = Num-Gpu $cv[5]; $gi.Temp = Num-Gpu $cv[6]; $gi.Consumo = Num-Gpu $cv[7]; $gi.Driver = $cv[8]
            }
        }
        foreach ($tb in $GpuNvidia) { if ($gi.Nombre -match ('(?i)' + $tb.Rx)) { $gi.Tabla = $tb; break } }
    } elseif ($rx.Count -gt 0) {
        $gi.Marca = 'amd'; $gi.Nombre = $rx[0]
        foreach ($tb in $GpuAmd) { if ($gi.Nombre -match ('(?i)' + $tb.Rx)) { $gi.Tabla = $tb; break } }
    } elseif ($arc.Count -gt 0) {
        $gi.Marca = 'intel'; $gi.Nombre = $arc[0]
    }
    $gi.Nombre = ($gi.Nombre -replace '\((R|TM)\)', '').Trim()
    # En notebooks el consumo lo maneja el fabricante: se recomienda, pero la app no lo cambia
    $gi.Notebook = ($gi.Nombre -match '(?i)laptop|max-q|mobile|\bRX\s*\d{4}[MS]\b') -or (@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0)
    return $gi
}

# Lo que la app puede poner sola en NVIDIA de escritorio: limite de consumo (W) y tope de reloj (MHz)
function Aplicable-Gpu($gi, [string]$obj) {
    if (($gi.Marca -ne 'nvidia') -or (-not $gi.Smi) -or $gi.Notebook -or (-not $gi.PlDef)) { return $null }
    $min = $(if ($gi.PlMin) { $gi.PlMin } else { 0 })
    $max = $(if ($gi.PlMax) { $gi.PlMax } else { $gi.PlDef })
    $tb = $gi.Tabla
    switch ($obj) {
        'fresca' { $w = [math]::Max($min, [math]::Round($gi.PlDef * 0.75)); $mhz = $(if ($tb) { $tb.Fresca[1] } else { $null }) }
        'equil' { $w = [math]::Max($min, [math]::Round($gi.PlDef * 0.9)); $mhz = $(if ($tb) { $tb.Equil[1] } else { $null }) }
        default { $w = [math]::Round([math]::Max($max, $gi.PlDef)); $mhz = $null }
    }
    return @{ Pl = [int]$w; Lgc = $mhz; PlDef = [int][math]::Round($gi.PlDef) }
}

# Pasos para el programa de la marca, segun lo que elegiste
function Recomendar-Gpu($gi, [string]$obj) {
    $r = @{ Programa = ''; Pasos = New-Object Collections.ArrayList; Probar = '' }
    $tb = $gi.Tabla
    $probarBase = 'Corre 20 minutos la prueba 3D de OCCT (esta en Apps recomendadas) o Unigine Superposition, y despues juga un rato. '
    if ($gi.Marca -eq 'nvidia') {
        $r.Programa = 'MSI Afterburner'
        $plMaxPct = $(if ($gi.PlMax -and $gi.PlDef) { [string][int][math]::Round($gi.PlMax / $gi.PlDef * 100) + ' %' } else { 'al maximo' })
        if ($tb -and ($obj -ne 'fps')) {
            $pt = $(if ($obj -eq 'fresca') { $tb.Fresca } else { $tb.Equil })
            $memTxt = $(if ($obj -eq 'fresca') { 'sin tocar (0)' } else { '+' + $tb.Mem + ' MHz' })
            $plTxt = $(if ($obj -eq 'fresca') { '75 %' } else { '100 %' })
            [void]$r.Pasos.Add('Abri MSI Afterburner y toca Ctrl+F: se abre la curva.')
            [void]$r.Pasos.Add('Baja el Core Clock a -200 y toca Aplicar (el tilde). La curva baja entera.')
            [void]$r.Pasos.Add('En la curva, busca el punto de ' + $pt[0] + ' mV y subilo hasta ' + $pt[1] + ' MHz.')
            [void]$r.Pasos.Add('Selecciona todos los puntos de la derecha (Shift y arrastrar), bajalos por debajo de ese punto y toca Aplicar: tiene que quedar plana desde ahi.')
            [void]$r.Pasos.Add('Memory Clock: ' + $memTxt + '. Power limit: ' + $plTxt + '.')
            [void]$r.Pasos.Add('Guardalo en un perfil (el disquete y un numero) y prende el boton de aplicar al iniciar Windows.')
            $r.Probar = $probarBase + 'Si un juego se cierra, la pantalla parpadea o la PC se cuelga, baja 30 MHz el punto de la curva y proba de nuevo. Si anda perfecto una semana, podes probar 30 MHz mas.'
        } elseif ($tb) {
            [void]$r.Pasos.Add('Abri MSI Afterburner.')
            [void]$r.Pasos.Add('Power limit: ' + $plMaxPct + ' (al maximo) y Temp. limit al maximo.')
            [void]$r.Pasos.Add('Core Clock: +' + $tb.OcCore + ' MHz. Memory Clock: +' + $tb.OcMem + ' MHz. Toca Aplicar (el tilde).')
            [void]$r.Pasos.Add('Guardalo en un perfil (el disquete y un numero) y prende el boton de aplicar al iniciar Windows.')
            $r.Probar = $probarBase + 'Si un juego se cierra o la PC se cuelga, baja 25 MHz el Core Clock. Si los FPS bajan en vez de subir, baja la memoria: la placa esta corrigiendo errores.'
        } else {
            [void]$r.Pasos.Add('Abri MSI Afterburner.')
            switch ($obj) {
                'fresca' { [void]$r.Pasos.Add('Power limit: 75 %. Toca Aplicar (el tilde).') }
                'equil' { [void]$r.Pasos.Add('Power limit: 90 %. Toca Aplicar (el tilde).') }
                default { [void]$r.Pasos.Add('Power limit al maximo. Subi el Core Clock de a 25 MHz y la memoria de a 100 MHz, probando cada vez.') }
            }
            [void]$r.Pasos.Add('Guardalo en un perfil (el disquete y un numero) y prende el boton de aplicar al iniciar Windows.')
            $r.Probar = $probarBase + 'Si un juego se cierra o la PC se cuelga, volve al ultimo valor que andaba bien.'
        }
    } elseif ($gi.Marca -eq 'amd') {
        $r.Programa = 'AMD Software'
        [void]$r.Pasos.Add('Abri AMD Software (clic derecho en el escritorio) y entra a Rendimiento > Ajuste.')
        [void]$r.Pasos.Add('En Control de ajuste elegi Personalizado y prende Ajuste de GPU y Ajuste de energia.')
        if ($tb) {
            $val = $(switch ($obj) { 'fresca' { $tb.Fresca } 'equil' { $tb.Equil } default { $tb.Fps } })
            if ($tb.Desfase) { [void]$r.Pasos.Add('Desfase de voltaje: ' + $val[0] + ' mV.') }
            else { [void]$r.Pasos.Add('Voltaje maximo: ' + $val[0] + ' mV.') }
            if ($val[1] -eq 'max') { [void]$r.Pasos.Add('Limite de energia: al maximo.') }
            elseif ([int]$val[1] -eq 0) { [void]$r.Pasos.Add('Limite de energia: dejalo en 0 %.') }
            else { [void]$r.Pasos.Add('Limite de energia: ' + $val[1] + ' %.') }
        } else {
            switch ($obj) {
                'fresca' { [void]$r.Pasos.Add('Limite de energia: -15 %.') }
                'equil' { [void]$r.Pasos.Add('Limite de energia: -10 %.') }
                default { [void]$r.Pasos.Add('Limite de energia: al maximo.') }
            }
        }
        if ($obj -eq 'fps') { [void]$r.Pasos.Add('En Ajuste de VRAM elegi Temporizacion rapida (Fast Timing).') }
        [void]$r.Pasos.Add('Toca Aplicar cambios, arriba a la derecha.')
        $r.Probar = $probarBase + 'Si un juego se cierra o la PC se cuelga, subi 10 mV el voltaje y proba de nuevo. Si el driver se reinicia solo, AMD vuelve todo a como venia: es la senal de que te pasaste.'
    } else {
        $r.Programa = 'Intel Graphics Software'
        [void]$r.Pasos.Add('Abri Intel Graphics Software y entra a Rendimiento.')
        switch ($obj) {
            'fresca' { [void]$r.Pasos.Add('Limite de energia (Power Limit): bajalo un 20 %.') }
            'equil' { [void]$r.Pasos.Add('Limite de energia (Power Limit): bajalo un 10 %.') }
            default { [void]$r.Pasos.Add('Limite de energia (Power Limit) al maximo y GPU Performance Boost en +10.') }
        }
        [void]$r.Pasos.Add('Toca Aplicar.')
        $r.Probar = $probarBase + 'Si un juego se cierra o la PC se cuelga, volve al ultimo valor que andaba bien.'
    }
    return $r
}

# --- Medir jugando (solo NVIDIA): una muestra cada 2 s durante 1 minuto ---
function Empezar-MedicionGpu {
    if ($script:GpuMidiendo) { return }
    if (-not (Ruta-Smi)) { Avisar 'Medir jugando' 'La medicion en juego solo anda con placas NVIDIA: usa nvidia-smi, que viene con su driver.'; return }
    if (-not (Confirmar 'Medir jugando' 'Toca Empezar, abri un juego y juga normal 1 minuto. La app mide temperatura, consumo, reloj y uso de la placa, y despues te dice que te conviene. Cuando termina suena un aviso.' 'Empezar' '#60A5FA' 'Cancelar')) { return }
    $script:GpuMidiendo = @{ Fin = (Get-Date).AddSeconds(60); Muestras = New-Object Collections.ArrayList; Timer = (New-Object Windows.Threading.DispatcherTimer) }
    $script:GpuMidiendo.Timer.Interval = [TimeSpan]::FromSeconds(2)
    $script:GpuMidiendo.Timer.Add_Tick({ Paso-MedicionGpu })
    $script:GpuMidiendo.Timer.Start()
    $script:BtnGpuMed.IsEnabled = $false
    Paso-MedicionGpu
}

function Paso-MedicionGpu {
    $md = $script:GpuMidiendo
    if (-not $md) { return }
    $q = Correr-Smi '-i 0 --query-gpu=temperature.gpu,power.draw,power.limit,clocks.gr,utilization.gpu --format=csv,noheader,nounits'
    if ($q.Ok) {
        $cv = $q.Texto.Split("`n")[0].Split(',')
        if ($cv.Count -ge 5) { [void]$md.Muestras.Add(@{ Temp = (Num-Gpu $cv[0]); Consumo = (Num-Gpu $cv[1]); Limite = (Num-Gpu $cv[2]); Reloj = (Num-Gpu $cv[3]); Uso = (Num-Gpu $cv[4]) }) }
    }
    $falta = [int][math]::Ceiling(($md.Fin - (Get-Date)).TotalSeconds)
    if ($falta -gt 0) {
        $script:GpuEstado.Foreground = (Pincel (Tema-Letra '#60A5FA'))
        $script:GpuEstado.Text = (Con-Enie ('Midiendo... juga normal. Faltan ' + $falta + ' s.'))
        return
    }
    $md.Timer.Stop()
    $script:GpuMidiendo = $null
    $script:BtnGpuMed.IsEnabled = $true
    $script:GpuMedida = Analizar-MedicionGpu $md.Muestras
    try { [Media.SystemSounds]::Asterisk.Play() } catch { }
    if ($script:GpuMedida.Ok) { $ui.Estado.Text = (Con-Enie 'Medicion lista: toca "Ver recomendacion".') }
    Actualizar-GpuCard
}

# Que conviene segun como anduvo la placa jugando
function Analizar-MedicionGpu($muestras) {
    $jug = @($muestras | Where-Object { ($null -ne $_.Uso) -and ($_.Uso -ge 40) })
    if ($jug.Count -lt 5) { return @{ Ok = $false; Motivo = 'No se detecto ningun juego: la placa casi no se uso. Proba de nuevo con un juego abierto.' } }
    $tMax = [int](($jug | ForEach-Object { $_.Temp } | Where-Object { $null -ne $_ } | Measure-Object -Maximum).Maximum)
    $wProm = [int](($jug | ForEach-Object { $_.Consumo } | Where-Object { $null -ne $_ } | Measure-Object -Average).Average)
    $rProm = [int](($jug | ForEach-Object { $_.Reloj } | Where-Object { $null -ne $_ } | Measure-Object -Average).Average)
    $uProm = [int](($jug | ForEach-Object { $_.Uso } | Where-Object { $null -ne $_ } | Measure-Object -Average).Average)
    $res = @{ Ok = $true; TempMax = $tMax; Consumo = $wProm; Reloj = $rProm; Uso = $uProm }
    if ($tMax -ge 80) { $res.Obj = 'fresca'; $res.Motivo = 'Llego a ' + $tMax + $Grado + 'C: te conviene bajarle la temperatura.' }
    elseif ($uProm -lt 85) { $res.Obj = 'equil'; $res.Motivo = 'La placa no llega al 100 % de uso: la frena el procesador o un limite de FPS, asi que un overclock casi no te daria FPS.' }
    elseif ($tMax -lt 72) { $res.Obj = 'fps'; $res.Motivo = 'Va al maximo y esta fresca: tiene margen para un overclock.' }
    else { $res.Obj = 'equil'; $res.Motivo = 'Va al maximo con temperatura normal: un undervolt le baja el calor sin perder FPS.' }
    return $res
}

# --- Aplicar y volver atras (NVIDIA) ---
function Leer-GpuArchivo {
    $d = @{}
    if (-not (Test-Path -LiteralPath $GpuArchivo)) { return $null }
    foreach ($l in [IO.File]::ReadAllLines($GpuArchivo)) { $k = $l.IndexOf('='); if ($k -gt 0) { $d[$l.Substring(0, $k)] = $l.Substring($k + 1) } }
    return $d
}

function Aplicar-Gpu($ap, [string]$obj) {
    $mal = New-Object Collections.ArrayList
    $q = Correr-Smi ('-i 0 -pl ' + $ap.Pl)
    if (-not $q.Ok) { return @{ Ok = $false; Texto = 'Tu placa no deja cambiar el limite de consumo desde aca (' + $q.Texto + ').' } }
    $lgcOk = $true
    if ($ap.Lgc) {
        $q = Correr-Smi ('-i 0 -lgc 0,' + $ap.Lgc)
        if (-not $q.Ok) { $q = Correr-Smi ('-i 0 -lgc 210,' + $ap.Lgc) }
        if (-not $q.Ok) { $lgcOk = $false; [void]$mal.Add('el tope de reloj no se pudo poner (tu placa o tu driver no lo dejan)') }
    } else { Correr-Smi '-i 0 -rgc' | Out-Null }
    # Tarea que lo vuelve a poner en cada arranque (nvidia-smi lo pierde al reiniciar)
    $rs = Ruta-Smi
    $cmd = '"' + $rs + '" -i 0 -pl ' + $ap.Pl
    if ($ap.Lgc -and $lgcOk) { $cmd += ' & "' + $rs + '" -i 0 -lgc 0,' + $ap.Lgc }
    try {
        $acc = New-ScheduledTaskAction -Execute (Join-Path $env:SystemRoot 'System32\cmd.exe') -Argument ('/c "' + $cmd + '"')
        $trg = New-ScheduledTaskTrigger -AtStartup; $trg.Delay = 'PT30S'
        $pri = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
        Register-ScheduledTask -TaskName $GpuTarea -Action $acc -Trigger $trg -Principal $pri -Settings $set -Force -ErrorAction Stop | Out-Null
    } catch { [void]$mal.Add('no se pudo crear la tarea de inicio: al reiniciar vuelve a como venia') }
    if (-not (Test-Path -LiteralPath $BrioDir)) { New-Item -Path $BrioDir -ItemType Directory -Force | Out-Null }
    $lineas = @('objetivo=' + $obj, 'pl=' + $ap.Pl, 'pldef=' + $ap.PlDef, 'lgc=' + $(if ($ap.Lgc -and $lgcOk) { $ap.Lgc } else { '' }))
    [IO.File]::WriteAllLines($GpuArchivo, $lineas)
    # Se verifica leyendo el limite que quedo puesto
    $v = Correr-Smi '-i 0 --query-gpu=power.limit --format=csv,noheader,nounits'
    $puesto = Num-Gpu ($v.Texto.Split("`n")[0])
    if ($puesto -and ([math]::Abs($puesto - $ap.Pl) -gt 2)) { [void]$mal.Add('el limite quedo en ' + [int]$puesto + ' W en vez de ' + $ap.Pl + ' W') }
    return @{ Ok = $true; Problemas = $mal }
}

function Gpu-Normal {
    $d = Leer-GpuArchivo
    $pl = $null
    if ($d -and $d['pldef']) { $pl = $d['pldef'] }
    else { $q = Correr-Smi '-i 0 --query-gpu=power.default_limit --format=csv,noheader,nounits'; $n = Num-Gpu ($q.Texto.Split("`n")[0]); if ($n) { $pl = [int][math]::Round($n) } }
    if ($pl) { Correr-Smi ('-i 0 -pl ' + $pl) | Out-Null }
    Correr-Smi '-i 0 -rgc' | Out-Null
    try { Unregister-ScheduledTask -TaskName $GpuTarea -Confirm:$false -ErrorAction Stop } catch { }
    Remove-Item -LiteralPath $GpuArchivo -Force -ErrorAction SilentlyContinue
    Actualizar-GpuCard
    Avisar 'Placa de video: listo' 'Volvio a como venia: limite de consumo de fabrica y sin tope de reloj. Si usas una curva en MSI Afterburner, esa sigue igual.'
}

$GpuObjNombre = @{ fresca = 'Mas fresca y silenciosa'; equil = 'Equilibrada'; fps = 'Mas FPS' }

# Linea de estado de la tarjeta: midiendo, medicion lista o lo que quedo aplicado
function Actualizar-GpuCard {
    $d = Leer-GpuArchivo
    $script:BtnGpuNormal.Visibility = $(if ($d) { 'Visible' } else { 'Collapsed' })
    $lin = @()
    $col = '#81C995'
    if ($script:GpuMedida) {
        if ($script:GpuMedida.Ok) { $lin += ('Medicion lista: te conviene ' + $GpuObjNombre[$script:GpuMedida.Obj] + '. Toca "Ver recomendacion".') }
        else { $lin += $script:GpuMedida.Motivo; $col = '#E5B567' }
    }
    if ($d) {
        $t = 'Aplicado: ' + $GpuObjNombre[$d['objetivo']] + ' (limite de ' + $d['pl'] + ' W'
        if ($d['lgc']) { $t += ', tope de ' + $d['lgc'] + ' MHz' }
        $lin += ($t + '). Se vuelve a poner en cada arranque.')
    }
    $script:GpuEstado.Foreground = (Pincel (Tema-Letra $col))
    $script:GpuEstado.Text = (Con-Enie ($lin -join "`n"))
    $script:GpuEstado.Visibility = $(if ($lin.Count -gt 0) { 'Visible' } else { 'Collapsed' })
}

# Cartel 1: tu placa, lo que se midio y que buscas (3 tarjetas, como el del tema)
function Elegir-ObjetivoGpu($gi) {
    $w = Nuevo-Dialogo 500
    $w.Tag.Elegido = $null
    $sp = New-Object Windows.Controls.StackPanel
    $cab = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $cab.ColumnDefinitions.Add($c0); $cab.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $ic = Icono-Dialogo 0xE7F4 '#60A5FA' 42
    $ic.Margin = '0,0,14,0'
    $cab.Children.Add($ic) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $tx.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($tx, 1)
    $nom = Nuevo-Texto '' 17 '#FFFFFF' $true; $nom.Text = $gi.Nombre
    $tx.Children.Add($nom) | Out-Null
    $datos = @()
    if ($gi.Smi) {
        if ($null -ne $gi.Temp) { $datos += ('Ahora: ' + [int]$gi.Temp + $Grado + 'C') }
        if ($gi.PlDef) { $datos += ('limite de consumo ' + [int]$gi.Pl + ' W (de fabrica ' + [int]$gi.PlDef + ' W)') }
        if ($gi.RelojMax) { $datos += ('reloj maximo ' + [int]$gi.RelojMax + ' MHz') }
    }
    if ($datos.Count -gt 0) {
        $sub = Nuevo-Texto ($datos -join ', ') 12.5 '#9AA0A6' $false
        $sub.Margin = '0,4,0,0'
        $tx.Children.Add($sub) | Out-Null
    }
    $cab.Children.Add($tx) | Out-Null
    $sp.Children.Add($cab) | Out-Null
    $med = $script:GpuMedida
    if ($med -and $med.Ok) {
        $mc = New-Object Windows.Controls.Border
        $mc.CornerRadius = 12; $mc.Padding = '12,10'; $mc.Margin = '0,14,0,0'; $mc.Background = (Pincel '#18243A')
        $mt = New-Object Windows.Controls.StackPanel
        $mt.Children.Add((Nuevo-Texto ('Jugando: hasta ' + $med.TempMax + $Grado + 'C, ' + $med.Consumo + ' W, ' + $med.Reloj + ' MHz y ' + $med.Uso + ' % de uso.') 12.5 '#E6E8EB' $true)) | Out-Null
        $mm = Nuevo-Texto $med.Motivo 12.5 '#C3C8D0' $false
        $mm.Margin = '0,2,0,0'
        $mt.Children.Add($mm) | Out-Null
        $mc.Child = $mt
        $sp.Children.Add($mc) | Out-Null
    }
    $pre = Nuevo-Texto 'Que buscas?' 13 '#9AA0A6' $true
    $pre.Margin = '2,14,0,0'
    $sp.Children.Add($pre) | Out-Null
    $ops = @(
        @('fresca', 0xE74F, 'Mas fresca y silenciosa', 'Undervolt fuerte: bastante menos calor, ruido y consumo. Pierde un poco de FPS.'),
        @('equil', 0xEC4A, 'Equilibrada', 'Undervolt: menos calor y consumo con casi los mismos FPS. La que conviene casi siempre.'),
        @('fps', 0xE945, 'Mas FPS', 'Overclock: unos FPS mas a cambio de mas calor, ruido y consumo.')
    )
    foreach ($o in $ops) {
        $rec = ($med -and $med.Ok -and ($med.Obj -eq $o[0]))
        $card = New-Object Windows.Controls.Border
        $card.CornerRadius = 12; $card.Padding = '14,10'; $card.Margin = '0,8,0,0'
        $card.Background = (Pincel $(if ($rec) { '#223454' } else { '#303037' }))
        $card.BorderBrush = (Pincel $(if ($rec) { '#60A5FA' } else { '#3B3B43' })); $card.BorderThickness = $(if ($rec) { 2 } else { 1 })
        $card.Cursor = [Windows.Input.Cursors]::Hand
        $card.Tag = $o[0]
        $g = New-Object Windows.Controls.Grid
        $ca = New-Object Windows.Controls.ColumnDefinition; $ca.Width = 'Auto'
        $g.ColumnDefinitions.Add($ca); $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
        $i1 = Nuevo-Texto ([string][char]$o[1]) 18 '#60A5FA' $false
        $i1.FontFamily = 'Segoe MDL2 Assets'; $i1.VerticalAlignment = 'Center'; $i1.Margin = '2,0,14,0'
        $g.Children.Add($i1) | Out-Null
        $t2 = New-Object Windows.Controls.StackPanel
        [Windows.Controls.Grid]::SetColumn($t2, 1)
        $fila = New-Object Windows.Controls.WrapPanel
        $fila.Children.Add((Nuevo-Texto $o[2] 14 '#FFFFFF' $true)) | Out-Null
        if ($rec) {
            $pl = New-Object Windows.Controls.Border
            $pl.CornerRadius = 8; $pl.Padding = '8,1,8,2'; $pl.Margin = '8,0,0,0'; $pl.VerticalAlignment = 'Center'; $pl.Background = (Pincel '#1E3A2C')
            $pl.Child = (Nuevo-Texto 'Recomendada' 11 '#81C995' $true)
            $fila.Children.Add($pl) | Out-Null
        }
        $t2.Children.Add($fila) | Out-Null
        $d2 = Nuevo-Texto $o[3] 12 '#9AA0A6' $false
        $d2.Margin = '0,2,0,0'
        $t2.Children.Add($d2) | Out-Null
        $g.Children.Add($t2) | Out-Null
        $card.Child = $g
        $card.Add_MouseEnter({ if ($this.BorderThickness.Left -lt 2) { $this.BorderBrush = (Pincel '#60A5FA') } })
        $card.Add_MouseLeave({ if ($this.BorderThickness.Left -lt 2) { $this.BorderBrush = (Pincel '#3B3B43') } })
        # MouseLeftButtonDown con Handled: el borde del cartel tiene DragMove y se come el ButtonUp
        $card.Add_MouseLeftButtonDown({
            param($s, $e)
            $e.Handled = $true
            $ww = [Windows.Window]::GetWindow($s)
            $ww.Tag.Elegido = [string]$s.Tag
            $ww.DialogResult = $true
        })
        $sp.Children.Add($card) | Out-Null
    }
    if ((-not $med) -and $gi.Smi) {
        $nota = Nuevo-Texto 'Si no sabes cual elegir, toca "Medir jugando" en la tarjeta y la app te dice.' 11.5 '#7D8590' $false
        $nota.Margin = '2,12,0,0'
        $sp.Children.Add($nota) | Out-Null
    }
    $bCerrar = Nuevo-Boton 'Cerrar'; $bCerrar.IsCancel = $true
    $sp.Children.Add((Fila-Botones @() @($bCerrar))) | Out-Null
    $w.Content.Child = $sp
    if ($w.ShowDialog() -ne $true) { return $null }
    return [string]$w.Tag.Elegido
}

# Cajita de color con titulo y renglones (numerados si $num)
function Caja-Gpu([string]$titulo, [string]$color, [int]$icono, $lineas, [bool]$num) {
    $col = Color-Tema($color)
    $caja = New-Object Windows.Controls.Border
    $caja.CornerRadius = 12; $caja.Padding = '12,10'; $caja.Margin = '0,12,0,0'; $caja.BorderThickness = 1
    $caja.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x24, $col.R, $col.G, $col.B))
    $caja.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x70, $col.R, $col.G, $col.B))
    $dp = New-Object Windows.Controls.DockPanel
    $ic = New-Object Windows.Controls.Border
    $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 9; $ic.Margin = '0,0,12,0'; $ic.VerticalAlignment = 'Top'
    $ic.Background = New-Object Windows.Media.SolidColorBrush $col
    $gl = Nuevo-Texto ([string][char]$icono) 16 'White' $false
    $gl.FontFamily = 'Segoe MDL2 Assets'; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'
    $ic.Child = $gl
    [Windows.Controls.DockPanel]::SetDock($ic, 'Left')
    $dp.Children.Add($ic) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $tx.Children.Add((Nuevo-Texto $titulo 13.5 '#FFFFFF' $true)) | Out-Null
    $n = 1
    foreach ($l in $lineas) {
        $tl = New-Object Windows.Controls.TextBlock
        $tl.TextWrapping = 'Wrap'; $tl.FontSize = 12.5; $tl.Foreground = (Pincel '#C3C8D0'); $tl.Margin = '0,4,0,0'; $tl.LineHeight = 19
        if ($num) {
            $r1 = New-Object Windows.Documents.Run(([string]$n + '. ')); $r1.Foreground = (Pincel $color); $r1.FontWeight = 'SemiBold'
            $tl.Inlines.Add($r1)
        }
        $tl.Inlines.Add((New-Object Windows.Documents.Run((Con-Enie $l))))
        $tx.Children.Add($tl) | Out-Null
        $n++
    }
    $dp.Children.Add($tx) | Out-Null
    $caja.Child = $dp
    return $caja
}

# Cartel 2: que poner en el programa de la marca, lo que aplica la app y como probarlo. Devuelve $true si tocas Aplicar.
function Resultado-Gpu($gi, [string]$obj, $rec, $ap) {
    $w = Nuevo-Dialogo 560
    $w.Tag.Aplicar = $false
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto ($GpuObjNombre[$obj] + ': ' + $gi.Nombre) 17 '#FFFFFF' $true)) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $lista.Margin = '0,0,6,0'
    $titPro = 'En ' + $rec.Programa
    if ($ap) { $titPro = 'Opcion completa: en ' + $rec.Programa + ' (la que mas rinde)' }
    $lista.Children.Add((Caja-Gpu $titPro '#60A5FA' 0xE70F $rec.Pasos $true)) | Out-Null
    if ($ap) {
        $la = @('Mas simple y sin riesgo, pero rinde menos: el undervolt es menos fino que la curva y no sube los MHz ni la memoria. Para eso esta la opcion completa.')
        $la += ('Limite de consumo: ' + $ap.Pl + ' W (de fabrica ' + $ap.PlDef + ' W).')
        if ($ap.Lgc) { $la += ('Tope de reloj: ' + $ap.Lgc + ' MHz (con el tope, la placa baja el voltaje sola).') }
        $la += 'Se vuelve a poner en cada arranque, y "Volver a la normalidad" lo saca.'
        if (Get-Process -Name 'MSIAfterburner' -ErrorAction SilentlyContinue) { $la += 'Tenes MSI Afterburner abierto: usa una sola de las dos cosas. Si ya pusiste la curva ahi, esto no hace falta.' }
        $lista.Children.Add((Caja-Gpu 'Version lite: la app lo pone sola, sin Afterburner' '#81C995' 0xE73E $la $false)) | Out-Null
    } elseif (($gi.Marca -eq 'nvidia') -and $gi.Notebook) {
        $lista.Children.Add((Caja-Gpu 'Notebook' '#E5B567' 0xE7BA @('En notebooks el consumo de la placa lo maneja el fabricante: la app no lo cambia. La curva de Afterburner si anda.') $false)) | Out-Null
    }
    $lista.Children.Add((Caja-Gpu 'Como probarlo' '#E5B567' 0xE9D9 @($rec.Probar) $false)) | Out-Null
    $ojo = @('Son valores de partida: cada placa aguanta distinto. Nunca subas el voltaje por encima de lo que viene.')
    # La fuente no se puede leer desde Windows: en Mas FPS se avisa cuanto puede llegar a consumir la placa
    if (($obj -eq 'fps') -and $gi.PlMax) {
        $fuente = [int]([math]::Ceiling(($gi.PlMax + 350) / 50) * 50)
        $ojo += ('Mas FPS sube el consumo de la placa hasta ' + [int]$gi.PlMax + ' W. La app no puede saber de cuanto es tu fuente: fijate que sea de al menos ' + $fuente + ' W y de buena marca.')
    }
    $lista.Children.Add((Caja-Gpu 'Ojo' '#F28B82' 0xE7BA $ojo $false)) | Out-Null
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'; $sv.MaxHeight = 470
    Scroll-Suave $sv
    $sv.Content = $lista
    $sp.Children.Add($sv) | Out-Null
    $izq = @()
    if ($gi.Marca -eq 'nvidia') {
        if (Test-Path -LiteralPath $RutaAfterburner) {
            $bAb = Nuevo-Boton 'Abrir Afterburner'
            $bAb.Add_Click({ Abrir-Normal $RutaAfterburner })
        } else {
            $bAb = Nuevo-Boton 'Descargar Afterburner'
            $bAb.Add_Click({ Abrir-Normal $UrlAfterburner })
        }
        $izq += $bAb
    }
    $der = @()
    $bCer = Nuevo-Boton 'Cerrar'; $bCer.IsCancel = $true
    $der += $bCer
    if ($ap) {
        $bAp = Nuevo-Boton 'Aplicar version lite' '#60A5FA'
        $bAp.Add_Click({ $ww = [Windows.Window]::GetWindow($this); $ww.Tag.Aplicar = $true; $ww.DialogResult = $true })
        $der += $bAp
    }
    $sp.Children.Add((Fila-Botones $izq $der)) | Out-Null
    $w.Content.Child = $sp
    [void]$w.ShowDialog()
    return [bool]$w.Tag.Aplicar
}

function Abrir-AjusteGpu {
    if ($script:GpuMidiendo) { Avisar 'Placa de video' 'Espera a que termine la medicion (1 minuto).'; return }
    $win.Cursor = [Windows.Input.Cursors]::Wait
    try { $gi = Leer-Gpu } finally { $win.Cursor = $null }
    if (-not $gi.Marca) { Avisar 'Placa de video' 'No se encontro una placa de video NVIDIA, AMD Radeon RX o Intel Arc. Los graficos integrados del procesador no tienen estos ajustes.'; return }
    if (($gi.Marca -eq 'nvidia') -and (-not $gi.Smi)) { Avisar 'Placa de video' 'No se pudo leer tu placa con nvidia-smi (viene con el driver de NVIDIA). Instala o actualiza el driver y proba de nuevo.'; return }
    $obj = Elegir-ObjetivoGpu $gi
    if (-not $obj) { return }
    $rec = Recomendar-Gpu $gi $obj
    $ap = Aplicable-Gpu $gi $obj
    if (-not (Resultado-Gpu $gi $obj $rec $ap)) { return }
    $res = Aplicar-Gpu $ap $obj
    Actualizar-GpuCard
    if (-not $res.Ok) { Avisar 'No se pudo aplicar' $res.Texto; return }
    $m = 'Listo: limite de consumo en ' + $ap.Pl + ' W'
    if ($ap.Lgc -and ($res.Problemas.Count -eq 0)) { $m += ' y tope de reloj en ' + $ap.Lgc + ' MHz' }
    $m += '. Se vuelve a poner en cada arranque.'
    if ($res.Problemas.Count -gt 0) { $m += "`n`n" + 'Ojo: ' + ($res.Problemas -join '; ') + '.' }
    $m += "`n`n" + 'Proba un rato jugando. Si algo anda mal, toca "Volver a la normalidad".'
    Avisar 'Placa de video: aplicado' $m
}

$bGpu = Nuevo-Boton 'Ver recomendacion' '#60A5FA'
$bGpu.Add_Click({ Abrir-AjusteGpu })
$script:BtnGpuMed = Nuevo-Boton 'Medir jugando (1 min)'
$script:BtnGpuMed.Add_Click({ Empezar-MedicionGpu })
$script:BtnGpuNormal = Nuevo-Boton 'Volver a la normalidad'
$script:BtnGpuNormal.Add_Click({ Gpu-Normal })
$script:GpuEstado = Nuevo-Texto '' 12 '#81C995' $false
$script:GpuEstado.Margin = '0,8,0,0'
$cardGpu = Nueva-Herramienta 'Undervolt y overclock de la placa de video' 'lee tu placa de video (y si queres, la mide mientras jugas) y te recomienda valores segun lo que busques: mas fresca y silenciosa, equilibrada o mas FPS. Hay dos formas: la completa, con MSI Afterburner (o el programa de AMD o Intel), que es la que mas rinde y te explica paso a paso; y en NVIDIA una version lite que la app aplica sola (limite de consumo y tope de reloj), mas simple y sin riesgo pero que rinde menos.' 'menos temperatura, ruido y consumo con casi los mismos FPS, o unos FPS mas.' 'cada placa aguanta distinto: si un juego se cierra o la PC se cuelga, baja un poco los valores. El overclock calienta mas.' @($bGpu, $script:BtnGpuMed, $script:BtnGpuNormal)
$cardGpu.Child.Children.Add($script:GpuEstado) | Out-Null
$spH.Children.Add($cardGpu) | Out-Null
Actualizar-GpuCard

# ---------- Medir el polling de mouse, teclado y joystick ----------
# Cuenta cuantas veces por segundo le avisa a la PC cada mouse y joystick mientras lo moves (el polling, en Hz). Solo mide.
# Mouse y joysticks HID (los de PlayStation y la mayoria de los genericos) por raw input de Windows; los de Xbox por XInput.
# El teclado solo avisa cuando apretas o soltas una tecla: se mide por el momento en que llega cada aviso (ver HzTeclado).
# De los aparatos USB tambien se lee hasta cuanto pueden: lo que le piden a Windows al conectarse.
$CodigoPolling = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Interop;

namespace XucaWin
{
    public class PollInfo
    {
        public string Id;
        public string Ruta;
        public int Tipo;
        public double Hz;
        public int Ventanas;
        public bool Activo;
        // Hasta cuantos Hz puede el aparato: lo que le pide a Windows al conectarse por USB. 0 si no se sabe (Bluetooth, Xbox)
        public int Max;
        // Teclado: cuantos avisos lleva (hacen falta MinTeclado para dar un numero)
        public int Muestras;
    }

    public static class Polling
    {
        class Dev
        {
            public string Id;
            public string Ruta;
            public int Tipo;
            public long Inicio;
            public long Ultimo;
            public long Hueco;
            public int Cuenta;
            public List<double> Tasas = new List<double>();
        }

        // Teclado (tipo 3). No se guarda que tecla apretaste: solo en que momento llego cada aviso, y que teclas siguen
        // apretadas (para no contar la repeticion que hace Windows cuando dejas una tecla apretada).
        class Tec
        {
            public string Id;
            public string Ruta;
            public long Ultimo;
            public long UltimoEvento;
            public List<double> Difs = new List<double>();
            public HashSet<int> Abajo = new HashSet<int>();
        }

        public const int MinTeclado = 50;

        [StructLayout(LayoutKind.Sequential)]
        struct RAWINPUTDEVICE { public ushort UsagePage; public ushort Usage; public uint Flags; public IntPtr Target; }

        [StructLayout(LayoutKind.Sequential)]
        struct XINPUT_STATE { public uint Paquete; public ushort Botones; public byte LT; public byte RT; public short LX; public short LY; public short RX; public short RY; }

        delegate IntPtr WndProcD(IntPtr h, uint m, IntPtr w, IntPtr l);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct WNDCLASSEX { public uint cbSize; public uint style; public WndProcD lpfnWndProc; public int cbClsExtra; public int cbWndExtra; public IntPtr hInstance; public IntPtr hIcon; public IntPtr hCursor; public IntPtr hbrBackground; public string lpszMenuName; public string lpszClassName; public IntPtr hIconSm; }

        [StructLayout(LayoutKind.Sequential)]
        struct MSG { public IntPtr Hwnd; public uint Msg; public IntPtr W; public IntPtr L; public uint Time; public int X; public int Y; }

        [DllImport("user32.dll", SetLastError = true)]
        static extern bool RegisterRawInputDevices(RAWINPUTDEVICE[] d, uint n, uint size);
        [DllImport("user32.dll")]
        static extern uint GetRawInputData(IntPtr h, uint cmd, IntPtr data, ref uint size, uint headerSize);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern uint GetRawInputDeviceInfo(IntPtr h, uint cmd, StringBuilder data, ref uint size);
        [DllImport("xinput1_4.dll")]
        static extern uint XInputGetState(uint slot, out XINPUT_STATE st);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern ushort RegisterClassExW(ref WNDCLASSEX c);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr p);
        [DllImport("user32.dll")]
        static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
        [DllImport("user32.dll")]
        static extern int GetMessageW(out MSG m, IntPtr h, uint a, uint b);
        [DllImport("user32.dll")]
        static extern IntPtr DispatchMessageW(ref MSG m);
        [DllImport("user32.dll")]
        static extern bool DestroyWindow(IntPtr h);
        [DllImport("user32.dll")]
        static extern bool PostThreadMessageW(uint id, uint m, IntPtr w, IntPtr l);
        [DllImport("kernel32.dll")]
        static extern uint GetCurrentThreadId();
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern IntPtr GetModuleHandleW(string n);
        [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)]
        static extern int CM_Locate_DevNodeW(out uint dn, string id, uint flags);
        [DllImport("cfgmgr32.dll")]
        static extern int CM_Get_Parent(out uint parent, uint dn, uint flags);
        [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)]
        static extern int CM_Get_Device_IDW(uint dn, StringBuilder buf, int len, uint flags);
        [DllImport("cfgmgr32.dll")]
        static extern int CM_Get_DevNode_Registry_PropertyW(uint dn, uint prop, out uint type, ref uint val, ref uint len, uint flags);
        [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)]
        static extern int CM_Get_Device_Interface_List_SizeW(out uint len, ref Guid g, string id, uint flags);
        [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)]
        static extern int CM_Get_Device_Interface_ListW(ref Guid g, string id, char[] buf, uint len, uint flags);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr CreateFileW(string p, uint acc, uint share, IntPtr sa, uint disp, uint flags, IntPtr t);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool DeviceIoControl(IntPtr h, uint code, byte[] inb, int inl, byte[] outb, int outl, out int ret, IntPtr ov);
        [DllImport("kernel32.dll")]
        static extern bool CloseHandle(IntPtr h);

        static readonly object Sync = new object();
        static Dictionary<string, Dev> Devs = new Dictionary<string, Dev>();
        static Dictionary<string, Tec> Tecs = new Dictionary<string, Tec>();
        static Dictionary<string, int> Maximos = new Dictionary<string, int>();
        static Dictionary<IntPtr, string> Rutas = new Dictionary<IntPtr, string>();
        static Dictionary<IntPtr, string> RutasTec = new Dictionary<IntPtr, string>();
        static HwndSource Fuente;
        static HwndSourceHook Gancho;
        static IntPtr Buf = IntPtr.Zero;
        static IntPtr BufTec = IntPtr.Zero;
        static Thread Hilo;
        static Thread HiloTec;
        static uint IdHiloTec;
        static WndProcD ProcTec;
        static volatile bool Corriendo;
        // Solo para probar el medidor: lo que manda SendInput llega sin aparato y normalmente se ignora
        public static bool AceptarSinteticos = false;

        static bool Registrar(IntPtr hwnd, uint flags)
        {
            RAWINPUTDEVICE[] r = new RAWINPUTDEVICE[3];
            ushort[] us = new ushort[] { 2, 4, 5 };
            for (int i = 0; i < 3; i++) { r[i].UsagePage = 1; r[i].Usage = us[i]; r[i].Flags = flags; r[i].Target = hwnd; }
            return RegisterRawInputDevices(r, 3, (uint)Marshal.SizeOf(typeof(RAWINPUTDEVICE)));
        }

        // Mouse (uso 2), joystick (4) y gamepad (5), aunque la ventana no este al frente (RIDEV_INPUTSINK).
        // El teclado (uso 6) se escucha en un hilo aparte con prioridad alta: ahi lo que se mide es el momento exacto de cada aviso.
        public static bool Empezar(IntPtr hwnd)
        {
            Parar();
            lock (Sync) { Devs.Clear(); Tecs.Clear(); Maximos.Clear(); }
            Rutas.Clear();
            RutasTec.Clear();
            if (Buf == IntPtr.Zero) Buf = Marshal.AllocHGlobal(64);
            if (BufTec == IntPtr.Zero) BufTec = Marshal.AllocHGlobal(64);
            bool ok = Registrar(hwnd, 0x100);
            Fuente = HwndSource.FromHwnd(hwnd);
            if (Fuente != null) { Gancho = new HwndSourceHook(Hook); Fuente.AddHook(Gancho); }
            Corriendo = true;
            Hilo = new Thread(BucleXInput);
            Hilo.IsBackground = true;
            Hilo.Start();
            ManualResetEvent listo = new ManualResetEvent(false);
            HiloTec = new Thread(BucleTeclado);
            HiloTec.IsBackground = true;
            HiloTec.Priority = ThreadPriority.Highest;
            HiloTec.Start(listo);
            listo.WaitOne(2000);
            return ok && (Fuente != null);
        }

        public static void Parar()
        {
            Corriendo = false;
            if (HiloTec != null)
            {
                if (IdHiloTec != 0) PostThreadMessageW(IdHiloTec, 0x0012, IntPtr.Zero, IntPtr.Zero);
                try { HiloTec.Join(1000); } catch { }
                HiloTec = null; IdHiloTec = 0;
            }
            if ((Fuente != null) && (Gancho != null))
            {
                try { Fuente.RemoveHook(Gancho); } catch { }
                Registrar(IntPtr.Zero, 0x1);
            }
            Fuente = null; Gancho = null;
            if (Hilo != null) { try { Hilo.Join(500); } catch { } Hilo = null; }
        }

        static IntPtr Hook(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
        {
            if (msg != 0x00FF) return IntPtr.Zero;
            long ts = Stopwatch.GetTimestamp();
            uint hs = (uint)(8 + IntPtr.Size * 2);
            uint size = hs;
            if (GetRawInputData(lParam, 0x10000005, Buf, ref size, hs) == uint.MaxValue) return IntPtr.Zero;
            int tipo = Marshal.ReadInt32(Buf, 0);
            IntPtr dev = Marshal.ReadIntPtr(Buf, 8);
            if ((dev == IntPtr.Zero) && !AceptarSinteticos) return IntPtr.Zero;
            if (tipo == 1) return IntPtr.Zero;
            string ruta = RutaDe(dev, Rutas);
            // Los joysticks de Xbox tambien se ven como HID (con IG_ en la ruta): esos los mide XInput
            if ((tipo == 2) && (ruta.IndexOf("IG_", StringComparison.OrdinalIgnoreCase) >= 0)) return IntPtr.Zero;
            Evento("h" + dev.ToInt64().ToString(), ruta, (tipo == 0) ? 0 : 1, ts);
            return IntPtr.Zero;
        }

        static string RutaDe(IntPtr dev, Dictionary<IntPtr, string> cache)
        {
            string r;
            if (cache.TryGetValue(dev, out r)) return r;
            r = "";
            if (dev != IntPtr.Zero)
            {
                uint n = 0;
                GetRawInputDeviceInfo(dev, 0x20000007, null, ref n);
                if ((n > 0) && (n < 4096))
                {
                    StringBuilder sb = new StringBuilder((int)n + 1);
                    if (GetRawInputDeviceInfo(dev, 0x20000007, sb, ref n) != uint.MaxValue) r = sb.ToString();
                }
            }
            cache[dev] = r;
            return r;
        }

        // Ventanas de medio segundo. Vale solo si no hubo pausas de mas de 30 ms (lo moviste todo el tiempo):
        // asi una pausa tuya o un tiron de la PC no bajan el numero.
        static void Evento(string id, string ruta, int tipo, long ts)
        {
            lock (Sync)
            {
                Dev d;
                if (!Devs.TryGetValue(id, out d)) { d = new Dev(); d.Id = id; d.Ruta = ruta; d.Tipo = tipo; Devs[id] = d; }
                if (d.Inicio == 0) { d.Inicio = ts; d.Ultimo = ts; d.Cuenta = 0; d.Hueco = 0; return; }
                long gap = ts - d.Ultimo;
                if (gap > d.Hueco) d.Hueco = gap;
                d.Ultimo = ts;
                d.Cuenta++;
                if ((ts - d.Inicio) >= (Stopwatch.Frequency / 2))
                {
                    if ((d.Hueco <= (Stopwatch.Frequency * 30 / 1000)) && (d.Cuenta >= 10))
                    {
                        d.Tasas.Add(d.Cuenta * (double)Stopwatch.Frequency / (ts - d.Inicio));
                        if (d.Tasas.Count > 20) d.Tasas.RemoveAt(0);
                    }
                    d.Inicio = ts; d.Cuenta = 0; d.Hueco = 0;
                }
            }
        }

        // Ventana invisible (solo de mensajes) que recibe en este hilo las teclas de todos los teclados
        static void BucleTeclado(object o)
        {
            ManualResetEvent listo = (ManualResetEvent)o;
            IntPtr h = IntPtr.Zero;
            try
            {
                IdHiloTec = GetCurrentThreadId();
                if (ProcTec == null)
                {
                    ProcTec = new WndProcD(ProcTeclado);
                    WNDCLASSEX c = new WNDCLASSEX();
                    c.cbSize = (uint)Marshal.SizeOf(typeof(WNDCLASSEX));
                    c.lpfnWndProc = ProcTec;
                    c.hInstance = GetModuleHandleW(null);
                    c.lpszClassName = "XucaPollingTeclado";
                    RegisterClassExW(ref c);
                }
                h = CreateWindowExW(0, "XucaPollingTeclado", "", 0, 0, 0, 0, 0, new IntPtr(-3), IntPtr.Zero, GetModuleHandleW(null), IntPtr.Zero);
                if (h != IntPtr.Zero)
                {
                    RAWINPUTDEVICE[] r = new RAWINPUTDEVICE[1];
                    r[0].UsagePage = 1; r[0].Usage = 6; r[0].Flags = 0x100; r[0].Target = h;
                    RegisterRawInputDevices(r, 1, (uint)Marshal.SizeOf(typeof(RAWINPUTDEVICE)));
                }
            }
            catch { }
            finally { listo.Set(); }
            if (h == IntPtr.Zero) return;
            MSG m;
            while (GetMessageW(out m, IntPtr.Zero, 0, 0) > 0) DispatchMessageW(ref m);
            RAWINPUTDEVICE[] q = new RAWINPUTDEVICE[1];
            q[0].UsagePage = 1; q[0].Usage = 6; q[0].Flags = 1; q[0].Target = IntPtr.Zero;
            RegisterRawInputDevices(q, 1, (uint)Marshal.SizeOf(typeof(RAWINPUTDEVICE)));
            DestroyWindow(h);
        }

        static IntPtr ProcTeclado(IntPtr h, uint msg, IntPtr w, IntPtr l)
        {
            if (msg == 0x00FF)
            {
                long ts = Stopwatch.GetTimestamp();
                try { Tecla(l, ts); } catch { }
            }
            return DefWindowProcW(h, msg, w, l);
        }

        static void Tecla(IntPtr l, long ts)
        {
            int hs = 8 + IntPtr.Size * 2;
            uint size = 64;
            if (GetRawInputData(l, 0x10000003, BufTec, ref size, (uint)hs) == uint.MaxValue) return;
            if (Marshal.ReadInt32(BufTec, 0) != 1) return;
            IntPtr dev = Marshal.ReadIntPtr(BufTec, 8);
            if ((dev == IntPtr.Zero) && !AceptarSinteticos) return;
            int make = Marshal.ReadInt16(BufTec, hs) & 0xFFFF;
            int flags = Marshal.ReadInt16(BufTec, hs + 2) & 0xFFFF;
            int vk = Marshal.ReadInt16(BufTec, hs + 6) & 0xFF;
            int tecla = (vk << 20) | ((flags & 6) << 16) | make;
            string ruta = RutaDe(dev, RutasTec);
            EventoTec("t" + Grupo(ruta, dev), ruta, tecla, (flags & 1) != 0, ts);
        }

        // Las partes de un mismo teclado (teclas comunes, multimedia...) tienen el mismo VID y PID: van juntas
        static string Grupo(string ruta, IntPtr dev)
        {
            int v = ruta.IndexOf("VID_", StringComparison.OrdinalIgnoreCase);
            int p = ruta.IndexOf("PID_", StringComparison.OrdinalIgnoreCase);
            if ((v >= 0) && (p > v) && (p + 8 <= ruta.Length)) return (ruta.Substring(v, 8) + ruta.Substring(p, 8)).ToUpperInvariant();
            return dev.ToInt64().ToString();
        }

        static void EventoTec(string id, string ruta, int tecla, bool suelta, long ts)
        {
            lock (Sync)
            {
                Tec t;
                if (!Tecs.TryGetValue(id, out t)) { t = new Tec(); t.Id = id; t.Ruta = ruta; Tecs[id] = t; }
                // Si dejas una tecla apretada, Windows la repite por su cuenta sin que el teclado avise: eso no cuenta
                if (suelta) t.Abajo.Remove(tecla);
                else if (!t.Abajo.Add(tecla)) return;
                long previo = t.UltimoEvento;
                t.UltimoEvento = ts;
                // Varias teclas en el mismo aviso llegan pegadas, una atras de otra: cuentan como uno solo (el momento de la primera)
                if ((previo != 0) && ((ts - previo) * 1000000.0 / Stopwatch.Frequency < 110)) return;
                if (t.Ultimo != 0)
                {
                    double d = (ts - t.Ultimo) * 1000000.0 / Stopwatch.Frequency;
                    if (d < 100000) { t.Difs.Add(d); if (t.Difs.Count > 800) t.Difs.RemoveAt(0); }
                }
                t.Ultimo = ts;
            }
        }

        // El teclado no avisa todo el tiempo (solo cuando apretas o soltas), pero cuando avisa lo hace en la grilla de su
        // polling: a 1000 Hz cada aviso cae justo en un milisegundo, a 8000 Hz en un octavo de milisegundo. Entonces la
        // distancia entre dos avisos es siempre un multiplo de esa grilla. Se prueba de la grilla mas gruesa (125 Hz) a la mas
        // fina, y la primera en la que caen casi todos es la del teclado. Si no cae en ninguna, avisa mas seguido que cada
        // 0,25 ms: es lo maximo que pide el teclado. Se usan las distancias y no los momentos sueltos porque el reloj de la
        // placa USB y el de Windows se van separando de a poco.
        static readonly int[] Grillas = new int[] { 8000, 4000, 2000, 1000, 500, 250, 125 };

        static int HzTeclado(List<double> difs, int max)
        {
            int n = difs.Count;
            if (n < MinTeclado) return 0;
            // Con la grilla justa casi todos caen en fase (mas de 0,8 en las pruebas); al azar no se pasa de 0,45 con 50 avisos
            double umbral = Math.Max(0.45, 3.0 / Math.Sqrt(n));
            foreach (int p in Grillas)
            {
                double c = 0, s = 0;
                foreach (double d in difs) { double a = 2 * Math.PI * d / p; c += Math.Cos(a); s += Math.Sin(a); }
                if (Math.Sqrt(c * c + s * s) / n > umbral)
                {
                    int hz = 1000000 / p;
                    return ((max > 0) && (hz > max)) ? max : hz;
                }
            }
            return (max > 4000) ? max : 0;
        }

        // Hasta cuantos Hz puede un aparato USB: el intervalo que pide su entrada (bInterval) en el descriptor que le
        // da a Windows al conectarse. Se le pregunta a traves del hub USB donde esta enchufado, igual que USBView. Solo lee.
        static string IdDe(uint dn) { StringBuilder sb = new StringBuilder(512); return (CM_Get_Device_IDW(dn, sb, 512, 0) == 0) ? sb.ToString() : ""; }

        static int Maximo(string ruta)
        {
            if (!ruta.StartsWith(@"\\?\")) return 0;
            string id = ruta.Substring(4);
            int g = id.LastIndexOf("#{");
            if (g > 0) id = id.Substring(0, g);
            id = id.Replace('#', '\\');
            uint dn;
            if (CM_Locate_DevNodeW(out dn, id, 0) != 0) return 0;
            int mi = -1;
            string usb = null;
            for (int n = 0; n < 6; n++)
            {
                uint p;
                if (CM_Get_Parent(out p, dn, 0) != 0) break;
                dn = p;
                string pid = IdDe(dn);
                if (!pid.StartsWith("USB\\", StringComparison.OrdinalIgnoreCase)) continue;
                int m = pid.IndexOf("&MI_", StringComparison.OrdinalIgnoreCase);
                if (m >= 0) { if ((mi < 0) && (m + 6 <= pid.Length)) mi = Convert.ToInt32(pid.Substring(m + 4, 2), 16); continue; }
                usb = pid; break;
            }
            if (usb == null) return 0;
            uint tipo, puerto = 0, largo = 4;
            if (CM_Get_DevNode_Registry_PropertyW(dn, 0x1D, out tipo, ref puerto, ref largo, 0) != 0) return 0;
            uint hub;
            if (CM_Get_Parent(out hub, dn, 0) != 0) return 0;
            Guid gHub = new Guid("f18a0e88-c30c-11d0-8815-00a0c906bed8");
            uint tam;
            if ((CM_Get_Device_Interface_List_SizeW(out tam, ref gHub, IdDe(hub), 0) != 0) || (tam < 2)) return 0;
            char[] lst = new char[tam];
            if (CM_Get_Device_Interface_ListW(ref gHub, IdDe(hub), lst, tam, 0) != 0) return 0;
            string rutaHub = new string(lst).Split('\0')[0];
            IntPtr h = CreateFileW(rutaHub, 0x40000000, 0x2, IntPtr.Zero, 3, 0, IntPtr.Zero);
            if (h == new IntPtr(-1)) return 0;
            try
            {
                int ret;
                byte[] info = new byte[512];
                BitConverter.GetBytes(puerto).CopyTo(info, 0);
                if (!DeviceIoControl(h, 0x220448, info, info.Length, info, info.Length, out ret, IntPtr.Zero)) return 0;
                // Que el puerto sea de este aparato (mismo VID y PID)
                string vp = string.Format("VID_{0:X4}&PID_{1:X4}", BitConverter.ToUInt16(info, 12), BitConverter.ToUInt16(info, 14));
                if (usb.IndexOf(vp, StringComparison.OrdinalIgnoreCase) < 0) return 0;
                int vel = info[23];
                byte[] req = new byte[12 + 4096];
                BitConverter.GetBytes(puerto).CopyTo(req, 0);
                req[4] = 0x80; req[5] = 6; req[7] = 2;
                BitConverter.GetBytes((ushort)4096).CopyTo(req, 10);
                if (!DeviceIoControl(h, 0x220410, req, req.Length, req, req.Length, out ret, IntPtr.Zero) || (ret < 12 + 9)) return 0;
                int fin = 12 + Math.Min(ret - 12, (int)BitConverter.ToUInt16(req, 14));
                int intf = -1, alt = 0, clase = 0, interval = 0;
                for (int i = 12; i + 7 <= fin; )
                {
                    int len = req[i], t = req[i + 1];
                    if (len < 2) break;
                    if (t == 4) { intf = req[i + 2]; alt = req[i + 3]; clase = req[i + 5]; }
                    else if ((t == 5) && (alt == 0) && (interval == 0))
                    {
                        int dir = req[i + 2], attr = req[i + 3];
                        if (((dir & 0x80) != 0) && ((attr & 3) == 3) && ((mi < 0) ? (clase == 3) : (intf == mi))) interval = req[i + 6];
                    }
                    i += len;
                }
                if (interval <= 0) return 0;
                // USB 2.0 o mas rapido: cada 2^(bInterval-1) octavos de milisegundo. USB 1.1: cada bInterval ms (Windows lo
                // redondea para abajo a 1, 2, 4, 8, 16 o 32 ms)
                if (vel >= 2) return (interval > 16) ? 0 : (8000 >> (interval - 1));
                int ms = 1;
                while ((ms * 2 <= interval) && (ms < 32)) ms *= 2;
                return 1000 / ms;
            }
            finally { CloseHandle(h); }
        }

        static int MaxDe(string ruta) { int m; return (!string.IsNullOrEmpty(ruta) && Maximos.TryGetValue(ruta, out m)) ? m : 0; }

        // Joysticks de Xbox: cada estado nuevo del joystick (dwPacketNumber cambia) cuenta como un aviso
        static void BucleXInput()
        {
            uint[] ultimo = new uint[4];
            bool[] hay = new bool[4];
            long proximo = 0;
            XINPUT_STATE st;
            try
            {
                while (Corriendo)
                {
                    long ahora = Stopwatch.GetTimestamp();
                    if (ahora >= proximo)
                    {
                        for (uint i = 0; i < 4; i++) { if (!hay[i] && (XInputGetState(i, out st) == 0)) { hay[i] = true; ultimo[i] = st.Paquete; } }
                        proximo = ahora + Stopwatch.Frequency * 2;
                    }
                    bool alguno = false;
                    for (uint i = 0; i < 4; i++)
                    {
                        if (!hay[i]) continue;
                        if (XInputGetState(i, out st) != 0) { hay[i] = false; continue; }
                        alguno = true;
                        if (st.Paquete != ultimo[i]) { ultimo[i] = st.Paquete; Evento("x" + i.ToString(), "", 2, Stopwatch.GetTimestamp()); }
                    }
                    Thread.Sleep(alguno ? 0 : 50);
                }
            }
            catch { }
        }

        public static PollInfo[] Datos()
        {
            // Hasta cuanto puede cada aparato se lee una sola vez y afuera del lock (le pregunta al aparato por USB)
            List<string> faltan = new List<string>();
            lock (Sync)
            {
                foreach (Dev d in Devs.Values) if (!string.IsNullOrEmpty(d.Ruta) && !Maximos.ContainsKey(d.Ruta) && !faltan.Contains(d.Ruta)) faltan.Add(d.Ruta);
                foreach (Tec t in Tecs.Values) if (!string.IsNullOrEmpty(t.Ruta) && !Maximos.ContainsKey(t.Ruta) && !faltan.Contains(t.Ruta)) faltan.Add(t.Ruta);
            }
            foreach (string ru in faltan) { int m = 0; try { m = Maximo(ru); } catch { } lock (Sync) { Maximos[ru] = m; } }
            lock (Sync)
            {
                long ahora = Stopwatch.GetTimestamp();
                List<PollInfo> r = new List<PollInfo>();
                foreach (Dev d in Devs.Values)
                {
                    PollInfo p = new PollInfo();
                    p.Id = d.Id; p.Ruta = d.Ruta; p.Tipo = d.Tipo; p.Ventanas = d.Tasas.Count; p.Max = MaxDe(d.Ruta);
                    p.Activo = (ahora - d.Ultimo) < (Stopwatch.Frequency / 3);
                    // Uno de los mas altos (percentil 80): moviendolo despacio el aparato no avisa en cada vuelta y da menos de lo real
                    if (d.Tasas.Count > 0) { List<double> o = new List<double>(d.Tasas); o.Sort(); p.Hz = o[o.Count - 1 - o.Count / 5]; }
                    r.Add(p);
                }
                foreach (Tec t in Tecs.Values)
                {
                    PollInfo p = new PollInfo();
                    p.Id = t.Id; p.Ruta = t.Ruta; p.Tipo = 3; p.Max = MaxDe(t.Ruta); p.Muestras = t.Difs.Count;
                    p.Activo = (ahora - t.UltimoEvento) < Stopwatch.Frequency;
                    p.Hz = HzTeclado(t.Difs, p.Max);
                    p.Ventanas = (p.Hz > 0) ? 2 : 0;
                    r.Add(p);
                }
                return r.ToArray();
            }
        }
    }
}
'@

# Nombre del aparato a partir de su ruta de raw input: se sube por sus "padres" en el Administrador de dispositivos hasta
# encontrar un nombre que no sea generico (el que reporta el propio aparato, por ejemplo "USB Receiver" o "Wireless Controller").
function Nombre-Aparato([string]$ruta) {
    $act = ''
    if ($ruta -match '^\\\\\?\\(.+)#\{[0-9a-fA-F-]+\}$') { $act = ($Matches[1] -replace '#', '\') }
    for ($n = 0; ($n -lt 4) -and $act; $n++) {
        $v = @{}
        try { foreach ($p in @(Get-PnpDeviceProperty -InstanceId $act -KeyName 'DEVPKEY_Device_BusReportedDeviceDesc', 'DEVPKEY_NAME', 'DEVPKEY_Device_Parent' -ErrorAction Stop)) { $v[[string]$p.KeyName] = [string]$p.Data } } catch { break }
        foreach ($c in @($v['DEVPKEY_Device_BusReportedDeviceDesc'], $v['DEVPKEY_NAME'])) {
            if ($c -and ($c -notmatch '(?i)\bHID\b|HID-|USB Input Device|entrada USB|compuesto|Composite|Root Hub|concentrador|\bHub\b|^Mouse$')) { return $c.Trim() }
        }
        $act = $v['DEVPKEY_Device_Parent']
    }
    return ''
}

function Polling-Redondo([double]$hz) {
    foreach ($s in 125, 250, 500, 1000, 2000, 4000, 8000) { if (([math]::Abs($hz - $s) / $s) -lt 0.15) { return $s } }
    return [int]([math]::Round($hz / 10) * 10)
}

function Consejo-Polling([int]$tipo, [int]$hz) {
    if ($tipo -eq 3) {
        if ($hz -le 180) { return 'Lento para jugar: si es un teclado gamer, subilo a 1000 Hz en el programa de la marca.' }
        if ($hz -le 700) { return 'Anda bien. Si tu teclado lo permite, 1000 Hz es mejor para jugar (se cambia en el programa de la marca).' }
        if ($hz -le 1500) { return 'Ideal para jugar.' }
        return 'Muy rapido. En el teclado casi no carga el procesador: solo avisa cuando apretas o soltas una tecla.'
    }
    if ($tipo -eq 0) {
        if ($hz -le 180) { return 'Lento para jugar: si es un mouse gamer, subilo a 1000 Hz en el programa de la marca (G Hub, Synapse, iCUE...).' }
        if ($hz -le 700) { return 'Anda bien. Si tu mouse lo permite, 1000 Hz es mejor para jugar (se cambia en el programa de la marca).' }
        if ($hz -le 1500) { return 'Ideal para jugar.' }
        return 'Muy alto: si en algun juego notas tirones o el procesador muy cargado, proba con 1000 Hz.'
    }
    if ($hz -le 180) { return 'Bajo. Si es inalambrico, proba por cable: muchos joysticks avisan mas rapido asi.' }
    return 'Bien para jugar.'
}

function Nueva-FilaPolling($p) {
    $nombre = ''
    if ($p.Tipo -eq 2) { $nombre = 'Joystick de Xbox' + ' ' + ([int]$p.Id.Substring(1) + 1) }
    else {
        $nombre = Nombre-Aparato $p.Ruta
        if (-not $nombre) {
            $nombre = $(switch ($p.Tipo) { 0 { 'Mouse' } 3 { 'Teclado' } default { 'Joystick' } })
            if ($p.Ruta -match '(?i)VID[_&](?:0002)?([0-9a-f]{4})[^#]*?PID[_&]([0-9a-f]{4})') { $nombre += ' (ID ' + ($Matches[1] + ':' + $Matches[2]).ToUpper() + ')' }
        }
    }
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = 10; $b.Background = (Pincel '#1E2129'); $b.Padding = '14,10'; $b.Margin = '0,0,8,6'
    $g = New-Object Windows.Controls.DockPanel
    $hz = Nuevo-Texto '...' 20 '#60A5FA' $true
    $hz.VerticalAlignment = 'Center'; $hz.Margin = '12,0,4,0'; $hz.TextWrapping = 'NoWrap'
    [Windows.Controls.DockPanel]::SetDock($hz, 'Right')
    $g.Children.Add($hz) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $l1 = New-Object Windows.Controls.WrapPanel
    $n1 = Nuevo-Texto $nombre 13.5 '#FFFFFF' $true
    $n1.Margin = '0,0,8,2'; $n1.TextWrapping = 'NoWrap'; $n1.TextTrimming = 'CharacterEllipsis'; $n1.MaxWidth = 330
    $l1.Children.Add($n1) | Out-Null
    $chip = $(switch ($p.Tipo) { 0 { 'Mouse' } 1 { 'Joystick' } 3 { 'Teclado' } default { 'Xbox' } })
    $c1 = Nuevo-Chip $chip '#60A5FA' '' ''
    $c1.Margin = '0,0,6,2'
    $l1.Children.Add($c1) | Out-Null
    if ($p.Ruta -match '(?i)\{00001124|BTHLE') { $c2 = Nuevo-Chip 'Bluetooth' '#38BDF8' '' ''; $c2.Margin = '0,0,6,2'; $l1.Children.Add($c2) | Out-Null }
    $tx.Children.Add($l1) | Out-Null
    $det = Nuevo-Texto '' 12 '#9AA0A6' $false
    $tx.Children.Add($det) | Out-Null
    $g.Children.Add($tx) | Out-Null
    $b.Child = $g
    $script:PollLista.Children.Add($b) | Out-Null
    return @{ Hz = $hz; Det = $det; Ultimo = 0 }
}

# " (puede hasta 8000 Hz)" si el aparato puede mas de lo que se midio
function Hasta-Polling([int]$max, [int]$hz) {
    if ($max -le ($hz * 1.15)) { return '' }
    return ' (' + (Con-Enie 'puede hasta') + ' ' + $max + ' Hz)'
}

function Actualizar-Polling {
    $datos = @()
    try { $datos = @([XucaWin.Polling]::Datos()) } catch { return }
    foreach ($p in $datos) {
        $f = $script:PollFilas[$p.Id]
        if (-not $f) {
            if ($script:PollVacio.Parent) { $script:PollLista.Children.Remove($script:PollVacio) }
            $f = Nueva-FilaPolling $p
            $script:PollFilas[$p.Id] = $f
        }
        # Teclado: hacen falta unos 50 avisos (apretar y soltar) para ver en que grilla caen
        if ($p.Tipo -eq 3) {
            # Una vez que dio un numero no vuelve a "midiendo" por unas teclas dudosas: se queda con el ultimo
            $r = [int]$p.Hz
            if (($r -le 0) -and $f.Ultimo) { $r = $f.Ultimo }
            if ($r -gt 0) {
                $f.Ultimo = $r
                # Si las teclas caen en una grilla mas gruesa que la que pide el teclado, ese es su ritmo de verdad. Si caen en
                # cualquier momento de las preguntas de Windows y el teclado pide mas de 1000 (pasa con un teclado de 8000 Hz puesto
                # en 4000 en su programa), el ritmo lo maneja el teclado por dentro: no se puede medir y no se muestra un numero.
                $tope = $(if ($p.Max -gt 0) { $p.Max } else { 8000 })
                if (($r -ge $tope) -and ($tope -gt 1000)) {
                    $f.Hz.Text = Con-Enie 'No medible'
                    $f.Det.Text = Con-Enie 'Tu teclado maneja por dentro el ritmo que elegiste en su programa (por ejemplo 4000 Hz), y desde Windows no se puede medir. El que vale es el que figura en su programa.'
                } else {
                    $f.Hz.Text = [string]$r + ' Hz'
                    $f.Det.Text = (Con-Enie 'Medido apretando teclas') + (Hasta-Polling $p.Max $r) + '. ' + (Con-Enie (Consejo-Polling 3 $r))
                }
            } elseif ($p.Muestras -ge [XucaWin.Polling]::MinTeclado) { $f.Hz.Text = '...'; $f.Det.Text = (Con-Enie 'No se pudo medir todavia: segui apretando teclas rapido, o proba por cable.') }
            elseif ($p.Muestras -gt 0) { $f.Det.Text = (Con-Enie 'Midiendo: segui apretando muchas teclas rapido.') + ' (' + $p.Muestras + ' ' + (Con-Enie 'de') + ' ' + [XucaWin.Polling]::MinTeclado + ')' }
            else { $f.Det.Text = (Con-Enie 'Apreta muchas teclas rapido, varias a la vez, unos segundos.') }
            continue
        }
        if ($p.Ventanas -ge 2) {
            $r = Polling-Redondo $p.Hz
            $f.Hz.Text = [string]$r + ' Hz'
            $f.Det.Text = (Con-Enie 'Medido:') + ' ' + [string][int][math]::Round($p.Hz) + ' Hz' + (Hasta-Polling $p.Max $r) + '. ' + (Con-Enie (Consejo-Polling $p.Tipo $r))
        } elseif ($p.Activo) { $f.Det.Text = (Con-Enie 'Midiendo: segui moviendolo rapido, sin parar.') }
        else { $f.Det.Text = (Con-Enie 'Movelo rapido y sin parar unos segundos para medirlo.') }
    }
}

function Medir-Polling {
    if (-not ('XucaWin.Polling' -as [type])) {
        $win.Cursor = [Windows.Input.Cursors]::Wait
        try { Add-Type -ReferencedAssemblies PresentationCore, WindowsBase, System.Xaml -TypeDefinition $CodigoPolling -ErrorAction Stop }
        catch { $win.Cursor = $null; Avisar 'Medir el polling' ((Con-Enie 'No se pudo preparar el medidor:') + ' ' + $_.Exception.Message); return }
        $win.Cursor = $null
    }
    $w = Nuevo-Dialogo 620
    $w.SizeToContent = 'Manual'; $w.Height = 560
    $dock = New-Object Windows.Controls.DockPanel
    $cab = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($cab, 'Top')
    $cab.Children.Add((Nuevo-Texto 'Medir el polling' 17 '#FFFFFF' $true)) | Out-Null
    $msg = Nuevo-Texto 'Move el mouse en circulos rapido, las palancas del joystick, o apreta muchas teclas rapido (varias a la vez), sin parar unos segundos. Cada aparato aparece aca con cuantas veces por segundo le avisa a la PC (Hz). Con el teclado, deja esta ventana al frente para no escribir en otro lado.' 12.5 '#C3C8D0' $false
    $msg.Margin = '0,6,0,12'; $msg.LineHeight = 19
    $cab.Children.Add($msg) | Out-Null
    $dock.Children.Add($cab) | Out-Null
    $abajo = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($abajo, 'Bottom')
    $pie = Nuevo-Texto 'El polling lo decide cada aparato y se cambia en el programa de su marca; los programas que lo fuerzan instalan un driver no oficial que puede chocar con los antitrampas (Vanguard, FACEIT).' 11.5 '#9AA0A6' $false
    $pie.Margin = '0,10,0,0'; $pie.LineHeight = 17
    $abajo.Children.Add($pie) | Out-Null
    $bok = Nuevo-Boton 'Listo' '#60A5FA'; $bok.IsDefault = $true; $bok.IsCancel = $true
    $bok.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $abajo.Children.Add((Fila-Botones @() @($bok))) | Out-Null
    $dock.Children.Add($abajo) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'
    Scroll-Suave $sv
    $sv.Content = $lista
    $dock.Children.Add($sv) | Out-Null
    $vacio = Nuevo-Texto 'Esperando que muevas el mouse o el joystick, o que apretes teclas...' 13 '#9AA0A6' $false
    $vacio.Margin = '0,40,0,0'; $vacio.HorizontalAlignment = 'Center'
    $lista.Children.Add($vacio) | Out-Null
    $script:PollLista = $lista; $script:PollVacio = $vacio; $script:PollFilas = @{}
    $script:PollTimer = New-Object Windows.Threading.DispatcherTimer
    $script:PollTimer.Interval = [TimeSpan]::FromMilliseconds(250)
    $script:PollTimer.Add_Tick({ Actualizar-Polling })
    $w.Add_SourceInitialized({
        $h = (New-Object Windows.Interop.WindowInteropHelper $this).Handle
        if (-not [XucaWin.Polling]::Empezar($h)) { $script:PollVacio.Text = (Con-Enie 'Windows no dejo escuchar el mouse, el teclado y los joysticks. Cerra y volve a probar.') }
        $script:PollTimer.Start()
    })
    # Mientras mide, las teclas no hacen nada en esta ventana: si no, aporreando el teclado un Enter o un Esc la cierra.
    # Alt+F4 sigue cerrandola.
    $w.Add_PreviewKeyDown({ param($s, $e) if (-not (($e.Key -eq 'System') -and ($e.SystemKey -eq 'F4'))) { $e.Handled = $true } })
    $w.Add_PreviewKeyUp({ param($s, $e) $e.Handled = $true })
    $w.Content.Child = $dock
    try { [void]$w.ShowDialog() }
    finally {
        $script:PollTimer.Stop()
        try { [XucaWin.Polling]::Parar() } catch { }
        $script:PollLista = $null; $script:PollVacio = $null; $script:PollFilas = $null
    }
}

$bPoll = Nuevo-Boton 'Medir' '#60A5FA'
$bPoll.Add_Click({ Medir-Polling })
$spH.Children.Add((Nueva-Herramienta 'Medir el polling de mouse, teclado y joystick' 'te muestra cuantas veces por segundo le avisa a la PC cada mouse, teclado y joystick que uses (el polling, en Hz) y si conviene subirlo.' 'sabes si tu mouse o tu teclado estan en 125 Hz (lento para jugar) o en 1000 Hz o mas, y hasta cuanto pueden, sin instalar nada. Sirve con joysticks de PlayStation, de Xbox y genericos.' 'solo mide: el polling lo decide cada aparato y se cambia en el programa de su marca.' @($bPoll))) | Out-Null

# ------------------------------------------------------------
# Medir el lag por descargas (bufferbloat): el ping sin nada, mientras baja algo pesado y mientras sube algo pesado.
# Si con la conexion llena el ping se dispara, el router junta paquetes en una cola demasiado grande y eso da lag aunque
# el internet sea rapido (pasa cuando alguien en la casa baja o sube algo). Se arregla en el router con QoS inteligente
# o SQM, no en Windows. La carga usa la prueba de velocidad de Cloudflare: unos 25 segundos y hasta 1 GB.
$CodigoLag = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.NetworkInformation;
using System.Threading;

namespace XucaWin
{
    // Medidor de lag por descargas (bufferbloat): mide el ping sin nada, mientras baja algo pesado y mientras sube algo
    // pesado. Si con la conexion llena el ping se dispara, el router junta paquetes en una cola demasiado grande.
    // La carga usa la prueba de velocidad de Cloudflare (speed.cloudflare.com), la misma de su pagina.
    public static class Lag
    {
        // Fases: 0 sin empezar, 1 sin nada, 2 bajando, 3 subiendo, 4 listo
        public static volatile int Fase = 0;
        public static volatile string Error = "";
        public static string Destino = "";
        public const int Rampa = 2000;                                  // ms del principio de cada carga que no cuentan: la cola recien se llena
        static readonly int[] Duracion = { 0, 6000, 10000, 10000 };
        static readonly long[] Tope = { 0, 0, 600L * 1000 * 1000, 300L * 1000 * 1000 };   // corta antes si ya movio esto
        static readonly int[] Hilos = { 0, 0, 4, 4 };
        const string Url = "https://speed.cloudflare.com/";
        static readonly object Cerrojo = new object();
        static List<double>[] Pings = Nueva();
        static int[] Enviados = new int[4], Perdidos = new int[4];
        static long[] Bytes = new long[4];
        static double[] Segundos = new double[4];
        static long BytesTotal, BytesFase, InicioFase;
        static volatile bool Cortar, Limitado;
        static Thread Hilo;
        static readonly List<HttpWebRequest> Pedidos = new List<HttpWebRequest>();

        static List<double>[] Nueva() { List<double>[] l = new List<double>[4]; for (int i = 0; i < 4; i++) l[i] = new List<double>(); return l; }
        static double Ms(long t) { return t * 1000.0 / Stopwatch.Frequency; }
        static double EnFase() { return Ms(Stopwatch.GetTimestamp() - Interlocked.Read(ref InicioFase)); }

        public static void Empezar()
        {
            Parar();
            lock (Cerrojo) { Pings = Nueva(); Enviados = new int[4]; Perdidos = new int[4]; Bytes = new long[4]; Segundos = new double[4]; }
            BytesTotal = 0; BytesFase = 0; Error = ""; Destino = ""; Cortar = false; Limitado = false; Fase = 0;
            try { ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12; } catch { }
            Hilo = new Thread(Correr);
            Hilo.IsBackground = true;
            Hilo.Start();
        }

        public static void Parar()
        {
            Cortar = true;
            Abortar();
            Thread h = Hilo;
            if (h != null) { h.Join(4000); Hilo = null; }
        }

        static void Abortar()
        {
            List<HttpWebRequest> l;
            lock (Pedidos) { l = new List<HttpWebRequest>(Pedidos); Pedidos.Clear(); }
            foreach (HttpWebRequest r in l) { try { r.Abort(); } catch { } }
        }

        static double Ping1(string ip, int espera)
        {
            try { using (Ping p = new Ping()) { PingReply r = p.Send(ip, espera); return (r.Status == IPStatus.Success) ? (double)Math.Max(1, r.RoundtripTime) : -1; } }
            catch { return -1; }
        }

        static void Correr()
        {
            try
            {
                // A que se le mide el ping: Cloudflare y si no contesta Google (hay redes que bloquean uno)
                foreach (string ip in new string[] { "1.1.1.1", "8.8.8.8" })
                {
                    for (int i = 0; (i < 3) && (Destino == ""); i++) if (Ping1(ip, 1500) > 0) Destino = ip;
                    if (Destino != "") break;
                }
                if (Destino == "") { Error = "ping"; Fase = 4; return; }
                Thread hp = new Thread(Pinguear);
                hp.IsBackground = true;
                Interlocked.Exchange(ref InicioFase, Stopwatch.GetTimestamp());
                Fase = 1;
                hp.Start();
                for (int f = 1; (f <= 3) && !Cortar; f++)
                {
                    Interlocked.Exchange(ref BytesFase, 0);
                    Interlocked.Exchange(ref InicioFase, Stopwatch.GetTimestamp());
                    Fase = f;
                    for (int i = 0; i < Hilos[f]; i++)
                    {
                        Thread t = new Thread((f == 2) ? new ThreadStart(Bajar) : new ThreadStart(Subir));
                        t.IsBackground = true;
                        t.Start();
                    }
                    while (!Cortar && (EnFase() < Duracion[f]) && ((Tope[f] == 0) || (Interlocked.Read(ref BytesFase) < Tope[f]))) Thread.Sleep(50);
                    lock (Cerrojo) { Segundos[f] = Math.Max(0, (EnFase() - Rampa) / 1000.0); }
                    Fase = f + 10;      // entre fases: nadie cuenta nada
                    Abortar();
                    Thread.Sleep(f == 1 ? 0 : 1500);   // que se vacie la cola antes de la fase que sigue
                    // Cloudflare limita su prueba si se hacen muchas seguidas (contesta 429): con la conexion a medio llenar
                    // el resultado daria "bien" sin serlo, asi que se corta y se avisa
                    if (Limitado) { Error = "limite"; break; }
                    if ((f >= 2) && (Interlocked.Read(ref Bytes[f]) == 0) && (Error == "")) Error = "carga";
                }
            }
            catch (Exception e) { Error = e.Message; }
            finally { Fase = 4; }
        }

        static void Pinguear()
        {
            while (!Cortar && (Fase != 4))
            {
                long t0 = Stopwatch.GetTimestamp();
                int f = Fase;
                if ((f >= 1) && (f <= 3))
                {
                    bool cuenta = (f == 1) || (EnFase() >= Rampa);
                    double ms = Ping1(Destino, 1500);
                    if (cuenta && (Fase == f))
                    {
                        lock (Cerrojo)
                        {
                            Enviados[f]++;
                            if (ms > 0) Pings[f].Add(ms); else Perdidos[f]++;
                        }
                    }
                }
                int resto = 150 - (int)Ms(Stopwatch.GetTimestamp() - t0);
                Thread.Sleep(Math.Max(10, resto));
            }
        }

        static void Contar(int f, int n)
        {
            Interlocked.Add(ref BytesTotal, n);
            Interlocked.Add(ref BytesFase, n);
            if (EnFase() >= Rampa) Interlocked.Add(ref Bytes[f], n);
        }

        static HttpWebRequest Pedido(string url)
        {
            HttpWebRequest r = (HttpWebRequest)WebRequest.Create(url);
            r.ServicePoint.ConnectionLimit = 32;
            r.Timeout = 10000; r.ReadWriteTimeout = 10000;
            r.UserAgent = "Brio";
            lock (Pedidos) Pedidos.Add(r);
            return r;
        }

        static void Soltar(HttpWebRequest r)
        {
            if (r == null) return;
            lock (Pedidos) Pedidos.Remove(r);
            try { r.Abort(); } catch { }
        }

        static void Fallo(Exception e)
        {
            WebException w = e as WebException;
            HttpWebResponse h = (w != null) ? (w.Response as HttpWebResponse) : null;
            if ((h != null) && ((int)h.StatusCode == 429)) Limitado = true;
        }

        static void Bajar()
        {
            byte[] buf = new byte[65536];
            while (!Cortar && (Fase == 2))
            {
                HttpWebRequest r = null;
                try
                {
                    r = Pedido(Url + "__down?bytes=25000000");
                    WebResponse resp = r.GetResponse();
                    Stream s = resp.GetResponseStream();
                    int n;
                    while (!Cortar && (Fase == 2) && ((n = s.Read(buf, 0, buf.Length)) > 0)) Contar(2, n);
                }
                catch (Exception e) { Fallo(e); if (!Cortar && (Fase == 2)) Thread.Sleep(300); }
                finally { Soltar(r); }
            }
        }

        static void Subir()
        {
            byte[] buf = new byte[65536];
            new Random().NextBytes(buf);
            const long largo = 25L * 1000 * 1000;
            while (!Cortar && (Fase == 3))
            {
                HttpWebRequest r = null;
                try
                {
                    r = Pedido(Url + "__up");
                    r.Method = "POST";
                    r.ContentType = "application/octet-stream";
                    r.AllowWriteStreamBuffering = false;
                    r.ContentLength = largo;
                    Stream s = r.GetRequestStream();
                    long mandado = 0;
                    while (!Cortar && (Fase == 3) && (mandado < largo))
                    {
                        int n = (int)Math.Min(buf.Length, largo - mandado);
                        s.Write(buf, 0, n);
                        mandado += n;
                        Contar(3, n);
                    }
                    if (mandado >= largo) { s.Close(); r.GetResponse().Close(); }
                }
                catch (Exception e) { Fallo(e); if (!Cortar && (Fase == 3)) Thread.Sleep(300); }
                finally { Soltar(r); }
            }
        }

        static double Mediana(List<double> l)
        {
            if (l.Count == 0) return -1;
            List<double> c = new List<double>(l);
            c.Sort();
            int m = c.Count / 2;
            return (c.Count % 2 == 1) ? c[m] : (c[m - 1] + c[m]) / 2.0;
        }

        // [fase, ping sin nada, ping bajando, ping subiendo (medianas en ms, -1 si no hay),
        //  % perdidos (3), Mbps bajada, Mbps subida, pings contados (3), MB movidos, progreso de la fase 0 a 1]
        public static double[] Resumen()
        {
            double[] r = new double[15];
            int f = Fase;
            r[0] = (f > 10) ? f - 10 : f;
            lock (Cerrojo)
            {
                for (int i = 1; i <= 3; i++)
                {
                    r[i] = Mediana(Pings[i]);
                    r[3 + i] = (Enviados[i] > 0) ? (100.0 * Perdidos[i] / Enviados[i]) : 0;
                    r[8 + i] = Pings[i].Count;
                }
                for (int i = 2; i <= 3; i++)
                {
                    double seg = Segundos[i];
                    if ((seg <= 0) && (f == i)) seg = Math.Max(0, (EnFase() - Rampa) / 1000.0);
                    r[5 + i] = (seg > 0.5) ? (Interlocked.Read(ref Bytes[i]) * 8.0 / 1000000.0 / seg) : 0;
                }
            }
            r[12] = Interlocked.Read(ref BytesTotal) / 1000000.0;
            if ((f >= 1) && (f <= 3))
            {
                double p = EnFase() / Duracion[f];
                if (Tope[f] > 0) p = Math.Max(p, (double)Interlocked.Read(ref BytesFase) / Tope[f]);
                r[13] = Math.Min(1, p);
            }
            else if (f == 4) r[13] = 1;
            return r;
        }
    }
}
'@

function Nueva-FilaLag([string]$titulo) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = 10; $b.Background = (Pincel '#1E2129'); $b.Padding = '14,10'; $b.Margin = '0,0,0,6'
    $g = New-Object Windows.Controls.DockPanel
    $val = Nuevo-Texto '' 20 '#60A5FA' $true
    $val.VerticalAlignment = 'Center'; $val.Margin = '12,0,4,0'; $val.TextWrapping = 'NoWrap'
    [Windows.Controls.DockPanel]::SetDock($val, 'Right')
    $g.Children.Add($val) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $n1 = Nuevo-Texto $titulo 13.5 '#FFFFFF' $true
    $n1.Margin = '0,0,0,2'
    $tx.Children.Add($n1) | Out-Null
    $det = Nuevo-Texto 'Esperando.' 12 '#9AA0A6' $false
    $tx.Children.Add($det) | Out-Null
    $g.Children.Add($tx) | Out-Null
    $b.Child = $g
    $script:LagLista.Children.Add($b) | Out-Null
    return @{ Val = $val; Det = $det }
}

# Cuanto sube el ping con la conexion llena: hasta 30 ms no se nota, hasta 100 se nota un poco, mas es lag
function Color-Lag([double]$d) { if ($d -le 30) { '#81C995' } elseif ($d -le 100) { '#E5B567' } else { '#F28B82' } }

function Actualizar-Lag {
    $r = $null
    try { $r = [XucaWin.Lag]::Resumen() } catch { return }
    $fase = [int]$r[0]
    $err = [string][XucaWin.Lag]::Error
    $base = $r[1]
    for ($i = 1; $i -le 3; $i++) {
        $f = $script:LagFilas[$i]
        if ($fase -lt $i) { continue }
        # Si la prueba se corto, las cargas no dan un numero: con la conexion a medio llenar enganarian
        if (($fase -ge 4) -and $err -and (($i -ge 2) -or ($r[9] -eq 0))) { $f.Val.Text = ''; $f.Det.Text = Con-Enie 'Sin medir.'; continue }
        $ms = $r[$i]
        if ($i -eq 1) {
            if ($ms -gt 0) { $f.Val.Text = [string][int][math]::Round($ms) + ' ms' }
            $f.Det.Text = $(if ($fase -eq 1) { (Con-Enie 'Midiendo tu ping sin usar internet...') } else { (Con-Enie 'Tu ping normal, sin usar internet.') })
            continue
        }
        if (($ms -gt 0) -and ($base -gt 0)) {
            $d = [math]::Max(0, [int][math]::Round($ms - $base))
            $f.Val.Text = '+' + $d + ' ms'
            $f.Val.Foreground = $script:bc.ConvertFromString((Tema-Letra (Color-Lag $d)))
        }
        $mbps = [int][math]::Round($r[5 + $i])
        $acc = $(if ($i -eq 2) { 'baja' } else { 'sube' })
        if ($fase -eq $i) {
            $f.Det.Text = (Con-Enie $(if ($i -eq 2) { 'Bajando algo pesado...' } else { 'Subiendo algo pesado...' })) + ' ' + [int]($r[13] * 100) + '%'
            if ($mbps -gt 0) { $f.Det.Text += ' (' + $mbps + ' Mbps)' }
        } elseif ($ms -gt 0) {
            $f.Det.Text = (Con-Enie 'Ping de') + ' ' + [int][math]::Round($ms) + ' ms ' + (Con-Enie ('mientras ' + $acc + ' a')) + ' ' + $mbps + ' Mbps.'
            if ($r[3 + $i] -ge 2) { $f.Det.Text += ' ' + [int][math]::Round($r[3 + $i]) + (Con-Enie '% de paquetes perdidos.') }
        }
    }
    if ($fase -lt 4) { return }
    $script:LagTimer.Stop()
    $script:LagBoton.IsEnabled = $true
    $script:LagBoton.Content = Con-Enie 'Medir de nuevo'
    $v = $script:LagVeredicto
    $v.Visibility = 'Visible'
    if ($err -eq 'ping') { $v.Text = Con-Enie 'No se pudo medir: tu red no deja hacer ping a Cloudflare ni a Google.'; $v.Foreground = $script:bc.ConvertFromString((Tema-Letra '#F28B82')); return }
    if ($err -eq 'limite') { $v.Text = Con-Enie 'Cloudflare no deja hacer la prueba ahora porque se hicieron muchas seguidas. Volve a probar en unos minutos.'; $v.Foreground = $script:bc.ConvertFromString((Tema-Letra '#E5B567')); return }
    if ($err) { $v.Text = Con-Enie 'No se pudo bajar o subir desde la prueba de velocidad de Cloudflare. Revisa que tengas internet y volve a probar.'; $v.Foreground = $script:bc.ConvertFromString((Tema-Letra '#F28B82')); return }
    $peor = [math]::Max($r[2], $r[3]) - $base
    $perd = [math]::Max($r[5], $r[6])
    $txt = $(if ($peor -le 30) { 'Bien: tu conexion aguanta descargas y subidas sin que suba el ping. No hace falta tocar el router.' }
        elseif ($peor -le 100) { 'Regular: cuando alguien baja o sube algo en tu casa, el ping te sube un poco. Si te molesta, activa en el router el QoS inteligente o SQM (puede llamarse Smart Queue, Cake o fq_codel) con el limite un 10% por debajo de tu velocidad.' }
        else { 'Mal: cuando alguien baja o sube algo en tu casa, el ping se dispara y da lag aunque tu internet sea rapido. Activa en el router el QoS inteligente o SQM (puede llamarse Smart Queue, Cake o fq_codel) con el limite un 10% por debajo de tu velocidad. Si tu router no lo tiene, pausa las descargas mientras jugas.' })
    $v.Text = Con-Enie $txt
    if (($perd -ge 5) -and ($peor -le 100)) { $v.Text += ' ' + (Con-Enie 'Ojo: con la conexion llena se pierden paquetes, y eso tambien da lag.') }
    $v.Foreground = $script:bc.ConvertFromString((Tema-Letra (Color-Lag $peor)))
    $script:LagUso.Text = (Con-Enie 'Datos usados en la prueba:') + ' ' + [int][math]::Round($r[12]) + ' MB.'
}

function Medir-Lag {
    if (-not ('XucaWin.Lag' -as [type])) {
        $win.Cursor = [Windows.Input.Cursors]::Wait
        try { Add-Type -TypeDefinition $CodigoLag -ErrorAction Stop }
        catch { $win.Cursor = $null; Avisar 'Medir el lag por descargas' ((Con-Enie 'No se pudo preparar el medidor:') + ' ' + $_.Exception.Message); return }
        $win.Cursor = $null
    }
    $w = Nuevo-Dialogo 620
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto 'Medir el lag por descargas' 17 '#FFFFFF' $true)) | Out-Null
    $msg = Nuevo-Texto 'Mide tu ping sin nada, despues mientras baja algo muy pesado y despues mientras sube algo muy pesado. Si con la conexion llena el ping se dispara, el lag viene de tu router (bufferbloat). Tarda unos 25 segundos: mientras tanto no uses internet en ninguna PC ni celular de tu casa.' 13 '#C3C8D0' $false
    $msg.Margin = '0,6,0,12'; $msg.LineHeight = 19
    $sp.Children.Add($msg) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $sp.Children.Add($lista) | Out-Null
    $script:LagLista = $lista
    $script:LagFilas = @{ 1 = (Nueva-FilaLag 'Sin nada'); 2 = (Nueva-FilaLag 'Bajando'); 3 = (Nueva-FilaLag 'Subiendo') }
    $v = Nuevo-Texto '' 13 '#81C995' $true
    $v.Margin = '2,8,0,0'; $v.LineHeight = 19; $v.Visibility = 'Collapsed'
    $sp.Children.Add($v) | Out-Null
    $script:LagVeredicto = $v
    $pie = Nuevo-Texto 'Usa la prueba de velocidad de Cloudflare (hasta 1 GB de datos). Mide la cola de tu router, no el camino hasta el servidor del juego.' 11.5 '#9AA0A6' $false
    $pie.Margin = '0,12,0,0'; $pie.LineHeight = 17
    $sp.Children.Add($pie) | Out-Null
    $uso = Nuevo-Texto '' 11.5 '#9AA0A6' $false
    $sp.Children.Add($uso) | Out-Null
    $script:LagUso = $uso
    $bgo = Nuevo-Boton 'Empezar' '#60A5FA'; $bgo.IsDefault = $true
    $script:LagBoton = $bgo
    $bgo.Add_Click({
        $script:LagBoton.IsEnabled = $false
        $script:LagBoton.Content = Con-Enie 'Midiendo...'
        $script:LagVeredicto.Visibility = 'Collapsed'; $script:LagUso.Text = ''
        foreach ($f in $script:LagFilas.Values) { $f.Val.Text = ''; $f.Val.Foreground = $script:bc.ConvertFromString((Tema-Letra '#60A5FA')); $f.Det.Text = Con-Enie 'Esperando.' }
        [XucaWin.Lag]::Empezar()
        $script:LagTimer.Start()
    })
    $bno = Nuevo-Boton 'Cerrar'; $bno.IsCancel = $true
    $bno.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $false })
    $sp.Children.Add((Fila-Botones @($bno) @($bgo))) | Out-Null
    $script:LagTimer = New-Object Windows.Threading.DispatcherTimer
    $script:LagTimer.Interval = [TimeSpan]::FromMilliseconds(250)
    $script:LagTimer.Add_Tick({ Actualizar-Lag })
    $w.Content.Child = $sp
    try { [void]$w.ShowDialog() }
    finally {
        $script:LagTimer.Stop()
        try { [XucaWin.Lag]::Parar() } catch { }
        $script:LagLista = $null; $script:LagFilas = $null; $script:LagVeredicto = $null; $script:LagBoton = $null; $script:LagUso = $null
    }
}

$bLag = Nuevo-Boton 'Medir' '#60A5FA'
$bLag.Add_Click({ Medir-Lag })
$spH.Children.Add((Nueva-Herramienta 'Medir el lag por descargas' 'mide tu ping sin nada, mientras baja algo pesado y mientras sube algo pesado, y te dice si tu router te da lag cuando alguien de tu casa usa internet (bufferbloat).' 'sabes si los picos de ping vienen de tu router y que activar en el para que no pase. Tambien te muestra tu velocidad de bajada y de subida.' 'usa unos 25 segundos de tu internet y hasta 1 GB de datos; no cambia nada en la PC ni en el router.' @($bLag))) | Out-Null

# ------------------------------------------------------------
# Medidor de RAM: que usa la RAM ahora, de mayor a menor, separado en tus programas, Windows y lo compartido.
# Cada programa cuenta su memoria privada (la misma columna que el Administrador de tareas). Lo que no es de ningun
# programa (el nucleo de Windows, los drivers, la cache de archivos y la memoria que comparten los programas) va aparte.
# Ram-Medir tambien la usa Antes y despues (RAM de los procesos de Windows y de tus programas). Solo lee: no cambia nada.
# ------------------------------------------------------------
$FuncRam = @'
# Que es cada proceso: 'win' (Windows, sus apps de fabrica y los drivers) o 'prog' (tus programas). $cache guarda lo ya visto.
function Ram-Clase([string]$nom, [string]$ruta, $cache) {
    $k = $nom.ToLower() + '|' + $ruta.ToLower()
    $v = $cache[$k]
    if ($v) { return $v }
    $win = ([string]$env:SystemRoot).TrimEnd('\') + '\'
    $v = 'prog'
    if ($ruta) {
        if ($ruta.StartsWith($win, [StringComparison]::OrdinalIgnoreCase)) { $v = 'win' }
        elseif ($ruta -match '(?i)\\WindowsApps\\(Microsoft\.Windows\.|MicrosoftWindows\.|Microsoft\.(WindowsCopilot|Copilot|BingSearch|StartExperiencesApp|WidgetsPlatformRuntime|YourPhone|OutlookForWindows)_)|\\Windows Defender( Advanced Threat Protection)?\\|\\Microsoft\\EdgeWebView\\|\\Microsoft\\OneDrive\\|\\Microsoft OneDrive\\') { $v = 'win' }
    } elseif ($nom -notmatch '(?i)^vmmem') {
        # Los protegidos de Windows no dejan leer su ruta ni como administrador; los demas sin ruta, si estan en System32
        if (@('system', 'registry', 'secure system', 'memory compression', 'smss.exe', 'csrss.exe', 'wininit.exe', 'services.exe', 'lsass.exe', 'lsaiso.exe', 'msmpeng.exe', 'nissrv.exe', 'mpdefendercoreservice.exe', 'securityhealthservice.exe', 'sgrmbroker.exe', 'mssense.exe', 'sensendr.exe', 'svchost.exe', 'fontdrvhost.exe', 'winlogon.exe', 'dwm.exe', 'audiodg.exe', 'wmiprvse.exe', 'nvdisplay.container.exe') -contains $nom.ToLower()) { $v = 'win' }
        elseif ($nom -and (Test-Path -LiteralPath ($win + 'System32\' + $nom))) { $v = 'win' }
    }
    $cache[$k] = $v
    return $v
}

# Mide la RAM (en MB). $yo: el proceso de Brio (todo lo que cuelga de el cuenta como Brio). $ini: lo que arranca con
# Windows (Inicio-Lista, solo las activas) o $null. Devuelve los totales y los programas agrupados por nombre.
function Ram-Medir([int]$yo, [string]$brioDir, $ini, $cache) {
    if ($null -eq $cache) { $cache = @{} }
    $os = Get-CimInstance Win32_OperatingSystem -Property TotalVisibleMemorySize, FreePhysicalMemory -ErrorAction Stop
    # FreePhysicalMemory es la disponible: libre mas la cache que Windows suelta cuando hace falta
    $r = @{ Total = [double]$os.TotalVisibleMemorySize / 1KB; Disp = [double]$os.FreePhysicalMemory / 1KB; Cache = $null; Aprox = $false }
    $r.EnUso = $r.Total - $r.Disp
    try {
        $m = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -Property StandbyCacheCoreBytes, StandbyCacheNormalPriorityBytes, StandbyCacheReserveBytes -ErrorAction Stop
        $r.Cache = ([double]$m.StandbyCacheCoreBytes + [double]$m.StandbyCacheNormalPriorityBytes + [double]$m.StandbyCacheReserveBytes) / 1MB
    } catch { }
    # Memoria privada de cada proceso (la columna Memoria del Administrador de tareas)
    $priv = @{}
    try {
        foreach ($p in @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Property IDProcess, WorkingSetPrivate, Name -ErrorAction Stop)) {
            if (($p.Name -ne '_Total') -and ([int]$p.IDProcess -ne 0)) { $priv[[int]$p.IDProcess] = [double]$p.WorkingSetPrivate / 1MB }
        }
    } catch { }
    $pr = @{}
    foreach ($p in @(Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId, Name, ExecutablePath -ErrorAction SilentlyContinue)) { $pr[[int]$p.ProcessId] = $p }
    # Sin los contadores de Windows (apagados o rotos) va la memoria entera de cada proceso, que cuenta de mas lo compartido
    if ($priv.Count -eq 0) {
        $r.Aprox = $true
        foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) { if ($p.Id -ne 0) { $priv[[int]$p.Id] = [double]$p.WorkingSet64 / 1MB } }
    }
    # Brio: su proceso, todo lo que cuelga de el y lo que vive en su carpeta (BrioFondo)
    $esBrio = @{}
    foreach ($id in @($pr.Keys)) {
        $d = $id; $n = 0; $si = $false
        while (($d -gt 4) -and ($n -lt 40)) {
            if ($d -eq $yo) { $si = $true; break }
            if ($esBrio.ContainsKey($d)) { $si = $esBrio[$d]; break }
            $pp = $pr[$d]
            if (-not $pp) { break }
            $d = [int]$pp.ParentProcessId; $n++
        }
        $esBrio[$id] = $si
    }
    $bd = $(if ($brioDir) { $brioDir.TrimEnd('\') + '\' } else { $null })
    # Lo que arranca con Windows: el nombre del .exe de cada entrada (y los paquetes de la Store). $true = Brio lo puede sacar
    $arr = @{}; $pkgs = @()
    foreach ($e in @($ini)) {
        if (-not $e) { continue }
        if ($e.Tipo -eq 'store') { if ($e.Nombre) { $pkgs += , @([string]$e.Nombre, (-not $e.Dejar)) }; continue }
        foreach ($mm in [regex]::Matches([string]$e.Ruta, '(?i)"([^"]+?\.exe)"|([^\s"]+?\.exe)(?![\w.])')) {
            $x = $(if ($mm.Groups[1].Success) { $mm.Groups[1].Value } else { $mm.Groups[2].Value })
            $hoja = ($x -split '[\\/]')[-1].ToLower()
            if ($hoja) { $arr[$hoja] = ([bool]$arr[$hoja] -or (-not $e.Dejar)) }
        }
    }
    # Procesos que trabajan para otro (el navegador que llevan adentro muchas apps y las consolas): su RAM es del que los abrio
    $hijos = @('msedgewebview2.exe', 'conhost.exe', 'cmd.exe', 'openconsole.exe')
    $grupos = @{}
    $tot = @{ win = 0.0; prog = 0.0; brio = 0.0 }
    foreach ($id in @($priv.Keys)) {
        $p = $pr[$id]
        if (-not $p) { continue }   # se cerro entre las dos lecturas
        $mb = [double]$priv[$id]
        $nom = [string]$p.Name; $ruta = [string]$p.ExecutablePath
        if ($esBrio[$id] -or ($bd -and $ruta -and $ruta.StartsWith($bd, [StringComparison]::OrdinalIgnoreCase))) { $clase = 'brio'; $nom = 'Brio'; $ruta = '' }
        else {
            if ($hijos -contains $nom.ToLower()) {
                $d = $id; $n = 0
                while (($n -lt 20) -and $pr[$d] -and ($hijos -contains ([string]$pr[$d].Name).ToLower())) { $d = [int]$pr[$d].ParentProcessId; $n++ }
                $pa = $pr[$d]
                if ($pa -and ($d -ne $id) -and (-not $esBrio[$d])) {
                    $cp = Ram-Clase ([string]$pa.Name) ([string]$pa.ExecutablePath) $cache
                    # El navegador de adentro siempre va con su app; las consolas abiertas desde Windows (el Explorador) quedan solas
                    if (($nom -eq 'msedgewebview2.exe') -or ($cp -ne 'win')) { $nom = [string]$pa.Name; $ruta = [string]$pa.ExecutablePath }
                }
            }
            $clase = Ram-Clase $nom $ruta $cache
        }
        $k = $clase + '|' + $nom.ToLower()
        $g = $grupos[$k]
        if (-not $g) { $g = @{ Clase = $clase; Exe = $nom; Ruta = $ruta; MB = 0.0; N = 0; Desc = ''; Inicio = $false; Sacable = $false }; $grupos[$k] = $g }
        if ((-not $g.Ruta) -and $ruta) { $g.Ruta = $ruta }
        $g.MB += $mb; $g.N++
        $tot[$clase] += $mb
    }
    foreach ($g in $grupos.Values) {
        # El nombre que trae el programa ("Google Chrome" en vez de chrome.exe), leido una sola vez por archivo
        if ($g.Ruta) {
            $kd = 'desc|' + $g.Ruta.ToLower()
            if (-not $cache.ContainsKey($kd)) { $dd = ''; try { $dd = [string][Diagnostics.FileVersionInfo]::GetVersionInfo($g.Ruta).FileDescription } catch { }; $cache[$kd] = $dd.Trim() }
            $g.Desc = $cache[$kd]
        }
        if ($g.Clase -ne 'prog') { continue }
        $x = $g.Exe.ToLower()
        if ($arr.ContainsKey($x)) { $g.Inicio = $true; $g.Sacable = [bool]$arr[$x] }
        foreach ($pk in $pkgs) { if ($g.Ruta -match ('(?i)\\WindowsApps\\' + [regex]::Escape($pk[0]) + '_')) { $g.Inicio = $true; $g.Sacable = ($g.Sacable -or $pk[1]) } }
    }
    $r.Win = $tot.win; $r.Prog = $tot.prog; $r.Brio = $tot.brio
    $r.Resto = [math]::Max(0.0, $r.EnUso - $tot.win - $tot.prog - $tot.brio)
    $r.Grupos = @($grupos.Values | Sort-Object { $_.MB } -Descending)
    return $r
}
'@

# Trabajo de fondo del medidor: mide cada 3 segundos hasta que se cierra la ventana
$CodigoRam = @'
param($sync)
. ([scriptblock]::Create($sync.FuncRam))
$ini = $null; $cache = @{}
while (-not $sync.Parar) {
    try {
        if ($null -eq $ini) {
            $ini = @()
            if ($sync.FuncInicio) { try { . ([scriptblock]::Create($sync.FuncInicio)); $ini = @(Inicio-Lista | Where-Object { $_.Activo }) } catch { } }
        }
        $sync.Res = Ram-Medir $sync.Yo $sync.BrioDir $ini $cache
        $sync.Error = $null
    } catch { $sync.Error = $_.Exception.Message }
    $sync.Vuelta = [int]$sync.Vuelta + 1
    for ($i = 0; ($i -lt 30) -and (-not $sync.Parar); $i++) { Start-Sleep -Milliseconds 100 }
}
'@

$RamColores = @{ prog = '#60A5FA'; win = '#A78BFA'; brio = '#81C995'; resto = '#7D8590' }
# Nombres claros para lo de Windows (el que trae el archivo suele ser tecnico y en ingles)
$RamNombres = @{
    'system' = 'Nucleo de Windows (System)'; 'registry' = 'Registro de Windows'; 'secure system' = 'Seguridad basada en virtualizacion (VBS)'
    'memory compression' = 'Memoria comprimida'; 'svchost.exe' = 'Servicios de Windows (svchost)'; 'msmpeng.exe' = 'Antivirus de Windows (Defender)'
    'mpdefendercoreservice.exe' = 'Antivirus de Windows: servicio central'; 'nissrv.exe' = 'Antivirus de Windows: proteccion de red'
    'explorer.exe' = 'Explorador de Windows y barra de tareas'; 'dwm.exe' = 'Ventanas y efectos de Windows (dwm)'
    'searchhost.exe' = 'Busqueda del Inicio'; 'searchindexer.exe' = 'Indice de busqueda'; 'startmenuexperiencehost.exe' = 'Menu Inicio'
    'shellexperiencehost.exe' = 'Notificaciones, reloj y calendario'; 'textinputhost.exe' = 'Teclado en pantalla y emojis'
    'lockapp.exe' = 'Pantalla de bloqueo'; 'crossdeviceresume.exe' = 'Seguir en otro dispositivo'; 'phoneexperiencehost.exe' = 'Vincular con el telefono'
    'widgets.exe' = 'Widgets'; 'widgetservice.exe' = 'Widgets: servicio'; 'nvdisplay.container.exe' = 'Contenedor de NVIDIA'
    'wmiprvse.exe' = 'Consultas del sistema (WMI)'; 'runtimebroker.exe' = 'Permisos de las apps (Runtime Broker)'; 'audiodg.exe' = 'Audio de Windows'
    'onedrive.exe' = 'OneDrive'; 'vmmem' = 'Maquinas virtuales (WSL, Docker o Hyper-V)'; 'vmmemwsl' = 'Maquinas virtuales (WSL, Docker o Hyper-V)'
    'brio' = 'Brio (esta app)'
}
# La opcion de Brio que baja cada uno (Pagina|Id): el medidor la muestra y, al tocarla, te lleva a su tarjeta
$RamPistas = @{
    'secure system' = 'Gaming|vbs'; 'searchindexer.exe' = 'Gaming|wsr'; 'svchost.exe' = 'Debloat|rsv'; 'nvdisplay.container.exe' = 'Debloat|rsv'
    'widgets.exe' = 'Debloat|wg'; 'widgetservice.exe' = 'Debloat|wg'; 'phoneexperiencehost.exe' = 'Debloat|db'; 'crossdeviceresume.exe' = 'Debloat|db'
    'onedrive.exe' = 'Debloat|db'
}
$RamNotas = @{
    'memory compression' = 'Es RAM ya comprimida: en vez de gastar memoria, la ahorra.'
    'msmpeng.exe' = 'El antivirus. Brio no lo apaga: es lo que protege tu PC.'
    'brio' = 'Se va cuando cerras Brio.'
}

# Lleva a una opcion de Debloat o Zona gamer: despliega su categoria, la muestra y le titila el borde en celeste
function Ir-Tarjeta([string]$k) {
    $t = $script:Tarjetas[$k]
    if ((-not $t) -or $script:Ocupado) { return }
    $p = $k.Split('|')[0]
    if (($script:Pagina -ne $p) -or $script:Buscando -or $ui.Buscar.Text) { Ir-A $p }
    $cab = $script:CabDe[$t.Cb]
    if ($cab -and $cab.Tag.Plegada) {
        $cab.IsChecked = $true; $cab.Tag.Plegada = $false
        [void]$script:Plegadas.Remove($cab.Tag.Clave); Guardar-Plegadas
        Cabeza-Mostrar $cab
    }
    $c = $t.Card
    $viejo = $c.BorderBrush
    $col = Color-Tema '#60A5FA'
    $c.BorderBrush = New-Object Windows.Media.SolidColorBrush $col
    $an = [Windows.Media.Animation.ColorAnimation]::new([Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B), [Windows.Duration]::new([TimeSpan]::FromMilliseconds(420)))
    $an.AutoReverse = $true; $an.RepeatBehavior = New-Object Windows.Media.Animation.RepeatBehavior 4
    # Al terminar vuelve el borde que tenia (el de drivers, el amarillo o el invisible)
    $an.Add_Completed({ $c.BorderBrush = $viejo }.GetNewClosure())
    $c.BorderBrush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $an)
    $script:TarjetaIr = $c
    $win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Loaded, [Action] { $script:TarjetaIr.BringIntoView() }) | Out-Null
}

# 813 MB / 1,2 GB
function Ram-Txt([double]$mb) {
    if ($mb -ge 1000) { return ((Ayd-Num ($mb / 1024) 1) + ' GB') }
    return ([string][int][math]::Round($mb) + ' MB')
}
# Puntito de color y texto, para la leyenda de la barra
function Ram-Leyenda($panel, [string]$color, [string]$texto, [string]$valor) {
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'; $sp.Margin = '0,6,18,0'
    $pt = New-Object Windows.Shapes.Ellipse
    $pt.Width = 9; $pt.Height = 9; $pt.Fill = (Pincel $color); $pt.Margin = '0,0,6,0'; $pt.VerticalAlignment = 'Center'
    $sp.Children.Add($pt) | Out-Null
    $tb = Nuevo-Texto $texto 12.5 '#C3C8D0' $false
    $tb.TextWrapping = 'NoWrap'
    $r = [Windows.Documents.Run]::new('  ' + $valor)
    $r.Foreground = (Pincel '#FFFFFF'); $r.FontWeight = 'SemiBold'
    $tb.Inlines.Add($r)
    $sp.Children.Add($tb) | Out-Null
    $panel.Children.Add($sp) | Out-Null
}
function Ram-Nombre($g) {
    $x = $g.Exe.ToLower()
    $n = $RamNombres[$x]
    if ($n) { return (Con-Enie $n) }
    if ($g.Desc -and ($g.Desc -ne $g.Exe)) { return $g.Desc }
    return ($g.Exe -replace '(?i)\.exe$', '')
}

function Ram-Pintar {
    $A = $script:Ram
    $r = $A.Sync.Res
    if (-not $r) {
        if ($A.Sync.Error) { $A.Estado.Text = ((Con-Enie 'No se pudo medir la RAM:') + ' ' + $A.Sync.Error); $A.Estado.Foreground = (Pincel (Tema-Letra '#F28B82')) }
        return
    }
    # Arriba: cuanto esta en uso de cuanto hay
    $A.Grande.Inlines.Clear()
    $r1 = [Windows.Documents.Run]::new((Ayd-Num ($r.EnUso / 1024) 1) + ' GB')
    $r1.FontSize = 26; $r1.FontWeight = 'SemiBold'; $r1.Foreground = (Pincel '#FFFFFF')
    $pc = [int][math]::Round(100 * $r.EnUso / [math]::Max(1.0, $r.Total))
    $r2 = [Windows.Documents.Run]::new('  ' + (Con-Enie 'en uso de') + ' ' + (Ayd-Num ($r.Total / 1024) 1) + ' GB (' + $pc + ' %)')
    $r2.FontSize = 14; $r2.Foreground = (Pincel '#9AA0A6')
    $A.Grande.Inlines.Add($r1); $A.Grande.Inlines.Add($r2)
    # La barra: tus programas, Windows, Brio, lo compartido y lo disponible
    $partes = @(@('prog', $r.Prog), @('win', $r.Win), @('brio', $r.Brio), @('resto', $r.Resto), @('disp', $r.Disp))
    for ($i = 0; $i -lt 5; $i++) {
        $A.Barra.ColumnDefinitions[$i].Width = New-Object Windows.GridLength ([math]::Max(0.0, [double]$partes[$i][1])), ([Windows.GridUnitType]::Star)
    }
    $A.Leyenda.Children.Clear()
    Ram-Leyenda $A.Leyenda $RamColores.prog 'Tus programas' (Ram-Txt $r.Prog)
    Ram-Leyenda $A.Leyenda $RamColores.win 'Windows' (Ram-Txt $r.Win)
    if ($r.Brio -ge 1) { Ram-Leyenda $A.Leyenda $RamColores.brio 'Brio' (Ram-Txt $r.Brio) }
    Ram-Leyenda $A.Leyenda $RamColores.resto 'Compartida y sistema' (Ram-Txt $r.Resto)
    Ram-Leyenda $A.Leyenda '#3B3B43' 'Disponible' (Ram-Txt $r.Disp)
    $cache = $(if ($null -ne $r.Cache) { [string]::Format((Con-Enie 'De la disponible, {0} es cache: archivos que Windows guarda por si los volves a abrir y suelta sola cuando un programa necesita RAM.'), (Ram-Txt $r.Cache)) } else { '' })
    if ($r.Aprox) { $cache = ((Con-Enie 'Los contadores de memoria de Windows no responden: cada programa cuenta tambien lo que comparte, asi que los numeros dan de mas.') + ' ' + $cache).Trim() }
    $A.Cache.Text = $cache
    # La lista: de mayor a menor
    $A.Lista.Children.Clear()
    $max = 1.0
    foreach ($g in $r.Grupos) { if ($g.MB -gt $max) { $max = $g.MB } }
    $muestra = @($r.Grupos | Select-Object -First 30)
    foreach ($g in $muestra) {
        $fila = New-Object Windows.Controls.Grid
        $fila.Margin = '0,0,0,8'
        foreach ($ancho in '*', '150', '84') {
            $cd = New-Object Windows.Controls.ColumnDefinition
            $cd.Width = $(if ($ancho -eq '*') { New-Object Windows.GridLength 1, ([Windows.GridUnitType]::Star) } else { New-Object Windows.GridLength ([double]$ancho) })
            $fila.ColumnDefinitions.Add($cd)
        }
        $izq = New-Object Windows.Controls.StackPanel
        $nt = New-Object Windows.Controls.TextBlock
        $nt.Text = (Ram-Nombre $g); $nt.FontSize = 13; $nt.FontWeight = 'SemiBold'; $nt.Foreground = (Pincel '#FFFFFF'); $nt.TextTrimming = 'CharacterEllipsis'
        $izq.Children.Add($nt) | Out-Null
        # Debajo: el archivo, cuantos procesos y de quien es
        $sub = New-Object Windows.Controls.TextBlock
        $sub.FontSize = 11.5; $sub.Foreground = (Pincel '#9AA0A6'); $sub.TextTrimming = 'CharacterEllipsis'
        $quien = $(switch ($g.Clase) { 'win' { 'Windows' } 'brio' { Con-Enie 'Brio' } default { Con-Enie 'Tu programa' } })
        $txt = $(if ($g.Clase -eq 'brio') { '' } else { $g.Exe + '  -  ' })
        if ($g.N -gt 1) { $txt += [string]$g.N + ' ' + (Con-Enie 'procesos') + '  -  ' }
        $sub.Inlines.Add([Windows.Documents.Run]::new($txt))
        $rq = [Windows.Documents.Run]::new($quien); $rq.Foreground = (Pincel (Tema-Letra $RamColores[$g.Clase]))
        $sub.Inlines.Add($rq)
        if ($g.Inicio) {
            $ri = [Windows.Documents.Run]::new('  -  ' + (Con-Enie 'Arranca con Windows')); $ri.Foreground = (Pincel (Tema-Letra '#E5B567'))
            $sub.Inlines.Add($ri)
        }
        $izq.Children.Add($sub) | Out-Null
        # Que hacer: la opcion de Brio que lo baja (se toca y te lleva) o una nota
        $x = $g.Exe.ToLower()
        $pista = $(if ($g.Inicio -and $g.Sacable) { 'Debloat|ini' } else { $RamPistas[$x] })
        $nota = $RamNotas[$x]
        if ($pista -and $script:Tarjetas[$pista]) {
            $pp = $pista.Split('|')
            $tit = Titulo-De $pp[0] $pp[1]
            if ($tit) {
                $lk = New-Object Windows.Controls.TextBlock
                $lk.FontSize = 11.5; $lk.Foreground = (Pincel (Tema-Letra '#60A5FA')); $lk.Cursor = [Windows.Input.Cursors]::Hand; $lk.Margin = '0,1,0,0'
                $lk.HorizontalAlignment = 'Left'; $lk.TextTrimming = 'CharacterEllipsis'
                $lk.Text = $(if ($pista -eq 'Debloat|ini') { (Con-Enie 'Lo sacas del arranque con:') } else { (Con-Enie 'Lo bajas con:') }) + ' ' + (Con-Enie $tit) + '  >'
                $lk.Tag = $pista
                $lk.ToolTip = (Con-Enie 'Cierra el medidor y te lleva a esa opcion.')
                $lk.Add_MouseEnter({ $this.TextDecorations = [Windows.TextDecorations]::Underline })
                $lk.Add_MouseLeave({ $this.TextDecorations = $null })
                $lk.Add_MouseLeftButtonDown({ param($s, $e) $e.Handled = $true; $script:Ram.Ir = [string]$this.Tag; [Windows.Window]::GetWindow($this).DialogResult = $true })
                $izq.Children.Add($lk) | Out-Null
                $nota = $null
            }
        }
        if ($nota) {
            $nn = Nuevo-Texto $nota 11.5 '#7D8590' $false
            $nn.Margin = '0,1,0,0'
            $izq.Children.Add($nn) | Out-Null
        }
        $fila.Children.Add($izq) | Out-Null
        # Barrita proporcional al que mas usa
        $pista2 = New-Object Windows.Controls.Border
        $pista2.Height = 8; $pista2.CornerRadius = 4; $pista2.Background = (Pincel '#3B3B43'); $pista2.Margin = '12,0,10,0'; $pista2.VerticalAlignment = 'Center'
        $lleno = New-Object Windows.Controls.Border
        $lleno.Height = 8; $lleno.CornerRadius = 4; $lleno.HorizontalAlignment = 'Left'; $lleno.Background = (Pincel $RamColores[$g.Clase])
        $lleno.Width = [math]::Max(3.0, 128.0 * $g.MB / $max)
        $pista2.Child = $lleno
        [Windows.Controls.Grid]::SetColumn($pista2, 1)
        $fila.Children.Add($pista2) | Out-Null
        $vt = Nuevo-Texto (Ram-Txt $g.MB) 13 '#FFFFFF' $true
        $vt.TextAlignment = 'Right'; $vt.VerticalAlignment = 'Center'; $vt.TextWrapping = 'NoWrap'
        [Windows.Controls.Grid]::SetColumn($vt, 2)
        $fila.Children.Add($vt) | Out-Null
        $A.Lista.Children.Add($fila) | Out-Null
    }
    $resto = @($r.Grupos | Select-Object -Skip 30)
    if ($resto.Count -gt 0) {
        $s = 0.0; foreach ($g in $resto) { $s += $g.MB }
        $mas = Nuevo-Texto ([string]::Format((Con-Enie 'Y {0} programas mas, que juntos usan {1}.'), $resto.Count, (Ram-Txt $s))) 12 '#7D8590' $false
        $mas.Margin = '0,2,0,4'
        $A.Lista.Children.Add($mas) | Out-Null
    }
    $A.Estado.Text = (Con-Enie 'Se actualiza solo cada 3 segundos.')
    $A.Estado.Foreground = (Pincel (Tema-Letra '#9AA0A6'))
}

function Abrir-MedidorRam {
    $sync = [hashtable]::Synchronized(@{ FuncRam = $FuncRam; FuncInicio = $FuncInicio; Yo = $PID; BrioDir = $BrioDir; Parar = $false; Vuelta = 0; Res = $null; Error = $null })
    $script:Ram = @{ Sync = $sync; Visto = 0; Ir = $null; Ayd = $false }
    $A = $script:Ram
    $w = Nuevo-Dialogo 760
    $w.SizeToContent = 'Manual'; $w.Height = [math]::Min(820, [Windows.SystemParameters]::WorkArea.Height - 40)
    $dock = New-Object Windows.Controls.DockPanel
    $cab = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($cab, 'Top')
    $cab.Children.Add((Nuevo-Texto 'Medidor de RAM' 17 '#FFFFFF' $true)) | Out-Null
    $msg = Nuevo-Texto 'Lo que usa tu RAM ahora, de mayor a menor. Cada programa muestra su memoria privada, como el Administrador de tareas. Solo mira: no cierra ni cambia nada.' 13 '#C3C8D0' $false
    $msg.Margin = '0,6,0,10'; $msg.LineHeight = 19
    $cab.Children.Add($msg) | Out-Null
    $grande = New-Object Windows.Controls.TextBlock
    $grande.Text = (Con-Enie 'Midiendo...'); $grande.FontSize = 14; $grande.Foreground = (Pincel '#9AA0A6')
    $cab.Children.Add($grande) | Out-Null
    $A.Grande = $grande
    # Barra apilada: cada parte ocupa lo que usa (columnas proporcionales)
    $fondo = New-Object Windows.Controls.Border
    $fondo.Height = 14; $fondo.CornerRadius = 4; $fondo.Margin = '0,10,0,0'; $fondo.Background = (Pincel '#3B3B43'); $fondo.ClipToBounds = $true
    $barra = New-Object Windows.Controls.Grid
    foreach ($c in @($RamColores.prog, $RamColores.win, $RamColores.brio, $RamColores.resto, '#3B3B43')) {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = New-Object Windows.GridLength 0, ([Windows.GridUnitType]::Star)
        $barra.ColumnDefinitions.Add($cd)
        $seg = New-Object Windows.Controls.Border
        $seg.Background = (Pincel $c)
        [Windows.Controls.Grid]::SetColumn($seg, $barra.Children.Count)
        $barra.Children.Add($seg) | Out-Null
    }
    $fondo.Child = $barra
    $cab.Children.Add($fondo) | Out-Null
    $A.Barra = $barra
    $ley = New-Object Windows.Controls.WrapPanel
    $ley.Margin = '0,2,0,0'
    $cab.Children.Add($ley) | Out-Null
    $A.Leyenda = $ley
    $cache = Nuevo-Texto '' 11.5 '#7D8590' $false
    $cache.Margin = '0,6,0,10'; $cache.LineHeight = 16
    $cab.Children.Add($cache) | Out-Null
    $A.Cache = $cache
    $dock.Children.Add($cab) | Out-Null

    $abajo = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($abajo, 'Bottom')
    $pie = Nuevo-Texto 'Compartida y sistema: lo que usan el nucleo de Windows y los drivers, la cache de archivos abiertos y la memoria que comparten los programas. No es de uno solo y baja cuando cerras programas. Para ver cuanto bajo despues de aplicar opciones, usa Antes y despues.' 11.5 '#7D8590' $false
    $pie.Margin = '0,10,0,0'; $pie.LineHeight = 16
    $abajo.Children.Add($pie) | Out-Null
    $est = Nuevo-Texto '' 12 '#9AA0A6' $false
    $est.Margin = '0,6,0,0'
    $abajo.Children.Add($est) | Out-Null
    $A.Estado = $est
    $bAyd2 = Nuevo-Boton 'Antes y despues'
    $bAyd2.Add_Click({ $script:Ram.Ayd = $true; [Windows.Window]::GetWindow($this).DialogResult = $true })
    $bOk = Nuevo-Boton 'Cerrar' '#60A5FA'; $bOk.IsCancel = $true; $bOk.IsDefault = $true
    $bOk.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $abajo.Children.Add((Fila-Botones @($bAyd2) @($bOk))) | Out-Null
    $dock.Children.Add($abajo) | Out-Null

    $lista = New-Object Windows.Controls.StackPanel
    $lista.Margin = '0,0,8,0'
    $A.Lista = $lista
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'
    Scroll-Suave $sv
    $sv.Content = $lista
    $dock.Children.Add($sv) | Out-Null

    $ps = [powershell]::Create()
    [void]$ps.AddScript($CodigoRam).AddArgument($sync)
    $h = $ps.BeginInvoke()
    $tm = New-Object Windows.Threading.DispatcherTimer
    $tm.Interval = [TimeSpan]::FromMilliseconds(250)
    $tm.Add_Tick({
        $A = $script:Ram
        if ((-not $A) -or ([int]$A.Sync.Vuelta -eq $A.Visto)) { return }
        $A.Visto = [int]$A.Sync.Vuelta
        try { Ram-Pintar } catch { $A.Estado.Text = ((Con-Enie 'No se pudo medir la RAM:') + ' ' + $_.Exception.Message) }
    })
    $tm.Start()
    $w.Content.Child = $dock
    try { [void]$w.ShowDialog() }
    finally {
        $tm.Stop()
        $sync.Parar = $true
        try { if ($h.IsCompleted) { [void]$ps.EndInvoke($h) } else { [void]$ps.BeginStop($null, $null) } } catch { }
        try { $ps.Dispose() } catch { }
        $script:Ram = $null
    }
    if ($A.Ayd) { Abrir-AntesDespues }
    elseif ($A.Ir) { Ir-Tarjeta $A.Ir }
}

$bRam = Nuevo-Boton 'Abrir' '#60A5FA'
$bRam.Add_Click({ Abrir-MedidorRam })
$spH.Children.Add((Nueva-Herramienta 'Medidor de RAM' 'te muestra que usa tu RAM ahora, de mayor a menor: tus programas, Windows y lo compartido, si cada uno arranca con Windows y con que opcion de Brio lo bajas.' 'sabes que programa te come la RAM antes de cerrar o apagar algo a ciegas. Tocas la opcion que lo baja y te lleva a su tarjeta.' 'solo mira: no cierra programas ni cambia nada. Mientras esta abierto mide cada 3 segundos.' @($bRam))) | Out-Null

# ------------------------------------------------------------
# Antes y despues: una foto de como anda la PC antes de aplicar opciones y otra despues, lado a lado.
# Si queres, tambien mide los FPS de un juego con PresentMon de Intel (gratis, codigo abierto). PresentMon lee los
# eventos de Windows (ETW) y no se mete en el juego, asi que los antitrampas no lo marcan. Se baja la primera vez,
# siempre la misma version, y antes de cada uso se revisa que el archivo sea identico al que publico Intel.
# ------------------------------------------------------------
$PmUrl = 'https://github.com/GameTechDev/PresentMon/releases/download/v2.6.1/PresentMon-2.6.1-x64.exe'
$PmSha = '809c339627136cb618b1c702a330045614d90bed42a9a4c74f0d817d8142845a'
$PmRuta = Join-Path $BrioDir 'PresentMon\PresentMon-2.6.1-x64.exe'
$AydArchivo = Join-Path $BrioDir 'antes_despues.json'
$AydEspera = 10; $AydDura = 60

# Abre PresentMon solo para leer (mientras esta abierto nadie lo puede cambiar) y lo devuelve si es identico al de Intel
function Pm-Abrir {
    if (-not (Test-Path -LiteralPath $PmRuta)) { return $null }
    $fs = $null
    try {
        $fs = New-Object IO.FileStream($PmRuta, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
        $h = -join ([Security.Cryptography.SHA256]::Create().ComputeHash($fs) | ForEach-Object { $_.ToString('x2') })
        if ($h -eq $PmSha) { return $fs }
    } catch { }
    if ($fs) { $fs.Close() }
    return $null
}

# Trabajo de fondo: 'foto' mide la PC (y baja PresentMon si hace falta); 'fps' lee el CSV de PresentMon y saca los numeros del juego
$CodigoAyd = @'
param($sync)
$inv = [Globalization.CultureInfo]::InvariantCulture
try {
    if ($sync.Modo -eq 'foto') {
        $r = @{ Fecha = (Get-Date).ToString('yyyy-MM-dd HH:mm') }
        try {
            $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
            $r.RamTotal = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            $r.Ram = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
        } catch { }
        # La RAM separada (la misma medida del Medidor de RAM): la de Windows no depende de los programas que tengas abiertos
        if ($sync.FuncRam) {
            try {
                . ([scriptblock]::Create($sync.FuncRam))
                $mr = Ram-Medir $sync.Yo $sync.BrioDir $null $null
                if (-not $mr.Aprox) { $r.RamWin = [math]::Round($mr.Win / 1KB, 2); $r.RamProg = [math]::Round($mr.Prog / 1KB, 2) }
            } catch { }
        }
        try { $r.Procesos = @(Get-Process -ErrorAction Stop).Count } catch { }
        try { $r.Servicios = @(Get-CimInstance Win32_Service -Filter "State='Running'" -ErrorAction Stop).Count } catch { }
        if ($sync.FuncInicio) { try { . ([scriptblock]::Create($sync.FuncInicio)); $r.Inicio = @(Inicio-Lista | Where-Object { $_.Activo }).Count } catch { } }
        try { $dk = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $env:SystemDrive + "'") -ErrorAction Stop; $r.Disco = [math]::Round($dk.FreeSpace / 1GB, 1) } catch { }
        # Estabilidad: el ultimo numero del historial de confiabilidad de Windows (1 a 10)
        try {
            $m = @(Get-CimInstance Win32_ReliabilityStabilityMetrics -ErrorAction Stop | Sort-Object TimeGenerated -Descending)
            if ($m.Count -gt 0) { $r.Estab = [math]::Round([double]$m[0].SystemStabilityIndex, 2) }
        } catch { }
        # Procesador: el promedio de 8 lecturas en unos 6 segundos
        $cs = @()
        for ($i = 0; $i -lt 8; $i++) {
            try {
                $v = @(Get-CimInstance Win32_Processor -ErrorAction Stop | ForEach-Object { $_.LoadPercentage } | Where-Object { $null -ne $_ })
                if ($v.Count -gt 0) { $cs += ($v | Measure-Object -Average).Average }
            } catch { }
            Start-Sleep -Milliseconds 750
        }
        if ($cs.Count -gt 0) { $r.Cpu = [math]::Round(($cs | Measure-Object -Average).Average, 1) }
        # DNS: el de la conexion con internet; cuanto tarda en contestar (la mediana de la segunda vuelta)
        try {
            $c = @(Get-NetIPConfiguration -ErrorAction Stop | Where-Object { $_.IPv4DefaultGateway -and ($_.NetAdapter.Status -eq 'Up') })[0]
            $ip = @(@($c.DNSServer) | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses })[0]
            if ($ip) {
                $r.DnsIp = [string]$ip
                $t = @()
                foreach ($vuelta in 1..2) {
                    foreach ($dom in 'google.com', 'youtube.com', 'microsoft.com', 'steampowered.com', 'epicgames.com', 'riotgames.com', 'discord.com', 'twitch.tv', 'amazon.com', 'cloudflare.com') {
                        $sw = [Diagnostics.Stopwatch]::StartNew(); $ok = $true
                        try { Resolve-DnsName -Name $dom -Server $ip -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Out-Null } catch { $ok = $false }
                        $sw.Stop()
                        if ($ok -and ($vuelta -eq 2)) { $t += $sw.Elapsed.TotalMilliseconds }
                    }
                }
                if ($t.Count -gt 0) { $o = @($t | Sort-Object); $r.Dns = [math]::Round($o[[int][math]::Floor(($o.Count - 1) / 2)], 1) }
            }
        } catch { }
        $sync.Res = $r
        # PresentMon: se baja solo si hace falta medir jugando y todavia no esta (o no es identico al de Intel)
        if ($sync.BajarPm) {
            $sync.Paso = 'bajar'
            try {
                try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
                $rq = [Net.HttpWebRequest]::Create($sync.PmUrl)
                $rq.Timeout = 30000; $rq.ReadWriteTimeout = 30000; $rq.UserAgent = 'Brio'
                $rs = $rq.GetResponse()
                $ms = New-Object IO.MemoryStream
                try {
                    $len = $rs.ContentLength
                    $st = $rs.GetResponseStream(); $buf = New-Object byte[] 65536
                    while (($n = $st.Read($buf, 0, $buf.Length)) -gt 0) { $ms.Write($buf, 0, $n); if ($len -gt 0) { $sync.Prog = [math]::Min(1.0, $ms.Length / $len) } }
                } finally { $rs.Close() }
                $bytes = $ms.ToArray()
                $h = -join ([Security.Cryptography.SHA256]::Create().ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') })
                if ($h -ne $sync.PmSha) { $sync.PmError = 'distinto' }
                else {
                    $dir = Split-Path -Parent $sync.PmRuta
                    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                    [IO.File]::WriteAllBytes($sync.PmRuta, $bytes)
                }
            } catch { $sync.PmError = $_.Exception.Message }
        }
    } else {
        # Cada fila del CSV es un cuadro. Se agrupa por programa y ventana (swap chain) y se queda con el juego:
        # uno de tu lista o, si no hay, lo que mas tiempo estuvo mostrando cuadros (sin navegadores, Discord ni Windows)
        $ign = @('dwm', 'powershell', 'pwsh', 'explorer', 'chrome', 'msedge', 'firefox', 'brave', 'opera', 'vivaldi', 'msedgewebview2',
            'discord', 'steamwebhelper', 'epicwebhelper', 'obs64', 'obs32', 'textinputhost', 'searchhost', 'searchapp', 'startmenuexperiencehost',
            'shellexperiencehost', 'applicationframehost', 'lockapp', 'widgets', 'systemsettings', 'nvidia overlay', 'nvcontainer', 'gamebar',
            'xboxgamebarwidgets', 'spotify', 'code', 'cursor', 'devenv', 'windowsterminal', 'conhost', 'teams', 'ms-teams', 'slack', 'whatsapp',
            'telegram', 'olk', 'outlook', 'claude', 'wallpaper32', 'wallpaper64', 'lively', 'rtss', 'msiafterburner', 'vlc', 'photos')
        $sr = New-Object IO.StreamReader($sync.Csv)
        $apps = @{}
        try {
            $cab = @($sr.ReadLine() -split ',')
            $iA = [array]::IndexOf($cab, 'Application'); $iS = [array]::IndexOf($cab, 'SwapChainAddress')
            $iT = -1
            foreach ($nom in 'FrameTime', 'MsBetweenPresents', 'MsBetweenAppStart') { if ($iT -lt 0) { $iT = [array]::IndexOf($cab, $nom) } }
            $iL = [array]::IndexOf($cab, 'DisplayLatency'); $iM = [array]::IndexOf($cab, 'PresentMode')
            if (($iA -lt 0) -or ($iT -lt 0)) { throw ('columnas: ' + ($cab -join ',')) }
            while ($null -ne ($l = $sr.ReadLine())) {
                $c = $l.Split(',')
                if ($c.Length -le $iT) { continue }
                $k = $c[$iA].ToLower() + '|' + $(if ($iS -ge 0) { $c[$iS] } else { '' })
                $a = $apps[$k]
                if (-not $a) { $a = @{ Exe = $c[$iA]; T = (New-Object 'Collections.Generic.List[double]'); L = (New-Object 'Collections.Generic.List[double]'); Modos = @{}; Suma = 0.0 }; $apps[$k] = $a }
                $v = 0.0
                if ([double]::TryParse($c[$iT], [Globalization.NumberStyles]::Float, $inv, [ref]$v) -and ($v -gt 0) -and ($v -lt 5000)) { $a.T.Add($v); $a.Suma += $v }
                if (($iL -ge 0) -and ($c.Length -gt $iL) -and [double]::TryParse($c[$iL], [Globalization.NumberStyles]::Float, $inv, [ref]$v) -and ($v -gt 0) -and ($v -lt 1000)) { $a.L.Add($v) }
                if (($iM -ge 0) -and ($c.Length -gt $iM)) { $a.Modos[$c[$iM]] = 1 + [int]$a.Modos[$c[$iM]] }
            }
        } finally { $sr.Close() }
        $mios = @($sync.Juegos); $mejor = $null; $mejorMio = $null
        foreach ($a in $apps.Values) {
            if (($a.T.Count -lt 100) -or ($a.Suma -lt 15000)) { continue }
            $e = ($a.Exe -replace '(?i)\.exe$', '').ToLower()
            if ($mios -contains $e) { if ((-not $mejorMio) -or ($a.Suma -gt $mejorMio.Suma)) { $mejorMio = $a } }
            elseif ($ign -notcontains $e) { if ((-not $mejor) -or ($a.Suma -gt $mejor.Suma)) { $mejor = $a } }
        }
        $a = $(if ($mejorMio) { $mejorMio } else { $mejor })
        if (-not $a) { $sync.Error = 'sinjuego' }
        else {
            # FPS promedio = cuadros / tiempo; 1 % mas lento = el cuadro del percentil 99; tiron = un cuadro que tardo
            # mas de 2,5 veces lo normal (y al menos 10 ms), contado por minuto
            $t = $a.T.ToArray(); [array]::Sort($t)
            $n = $t.Length
            $p99 = $t[[math]::Min($n - 1, [int][math]::Ceiling($n * 0.99) - 1)]
            $med = $t[[int][math]::Floor($n / 2)]
            $umbral = [math]::Max(2.5 * $med, 10.0)
            $tir = 0; for ($i = $n - 1; ($i -ge 0) -and ($t[$i] -gt $umbral); $i--) { $tir++ }
            $res = @{ Exe = ($a.Exe -replace '(?i)\.exe$', ''); Fps = [math]::Round($n * 1000.0 / $a.Suma, 1); Bajo1 = [math]::Round(1000.0 / $p99, 1)
                Tirones = [math]::Round($tir * 60000.0 / $a.Suma, 1); Seg = [math]::Round($a.Suma / 1000.0, 0) }
            if ($a.L.Count -gt 0) { $sl = 0.0; foreach ($x in $a.L) { $sl += $x }; $res.Lat = [math]::Round($sl / $a.L.Count, 1) }
            if ($a.Modos.Count -gt 0) { $res.Modo = [string](@($a.Modos.GetEnumerator() | Sort-Object Value -Descending)[0].Key) }
            $sync.Res = $res
        }
    }
} catch { $sync.Error = $_.Exception.Message }
$sync.Listo = $true
'@

# Que se mide y como se compara. Mejor = 1 si mas es mejor, -1 si menos es mejor.
# Ruido / Rel: diferencias de este tamano (absoluto o relativo al antes) cuentan como "igual".
$AydFilasPC = @(
    @{ K = 'Ram'; N = 'RAM usada'; U = 'GB'; Dec = 1; Mejor = -1; Ruido = 0.25; Rel = 0.03 },
    @{ K = 'RamWin'; N = 'RAM de los procesos de Windows'; U = 'GB'; Dec = 2; Mejor = -1; Ruido = 0.08; Rel = 0.05 },
    @{ K = 'RamProg'; N = 'RAM de tus programas'; U = 'GB'; Dec = 1; Mejor = -1; Ruido = 0.2; Rel = 0.05 },
    @{ K = 'Procesos'; N = 'Procesos abiertos'; Dec = 0; Mejor = -1; Ruido = 3; Rel = 0 },
    @{ K = 'Servicios'; N = 'Servicios corriendo'; Dec = 0; Mejor = -1; Ruido = 2; Rel = 0 },
    @{ K = 'Inicio'; N = 'Programas que arrancan con Windows'; Dec = 0; Mejor = -1; Ruido = 0; Rel = 0 },
    @{ K = 'Cpu'; N = 'Uso del procesador'; U = '%'; Dec = 0; Mejor = -1; Ruido = 2; Rel = 0 },
    @{ K = 'Dns'; N = 'Respuesta del DNS'; U = 'ms'; Dec = 1; Mejor = -1; Ruido = 3; Rel = 0.15 },
    @{ K = 'Disco'; N = 'Espacio libre en el disco'; U = 'GB'; Dec = 1; Mejor = 1; Ruido = 0.5; Rel = 0 },
    @{ K = 'Estab'; N = 'Estabilidad de Windows (1 a 10)'; Dec = 1; Mejor = 1; Ruido = 0.15; Rel = 0 }
)
$AydFilasJuego = @(
    @{ K = 'Fps'; N = 'FPS promedio'; Dec = 0; Mejor = 1; Ruido = 1; Rel = 0.03 },
    @{ K = 'Bajo1'; N = 'FPS del 1 % mas lento'; Dec = 0; Mejor = 1; Ruido = 1; Rel = 0.05 },
    @{ K = 'Tirones'; N = 'Tirones por minuto'; Dec = 1; Mejor = -1; Ruido = 1; Rel = 0.2 },
    @{ K = 'Lat'; N = 'Retraso hasta la pantalla'; U = 'ms'; Dec = 1; Mejor = -1; Ruido = 0.5; Rel = 0.05 },
    @{ K = 'Modo'; N = 'Como llega a la pantalla'; Texto = $true }
)

function Ayd-Leer {
    $d = @{ Antes = $null; Despues = $null }
    try { if (Test-Path -LiteralPath $AydArchivo) { $j = [IO.File]::ReadAllText($AydArchivo) | ConvertFrom-Json; $d.Antes = $j.Antes; $d.Despues = $j.Despues } } catch { }
    return $d
}
function Ayd-Guardar {
    $o = [pscustomobject]@{ Antes = $script:Ayd.D.Antes; Despues = $script:Ayd.D.Despues }
    try { [IO.File]::WriteAllText($AydArchivo, (ConvertTo-Json -Depth 5 -InputObject $o), (New-Object Text.UTF8Encoding $false)) } catch { }
}
function Ayd-Num($v, [int]$dec) {
    $s = ([double]$v).ToString('F' + $dec, [Globalization.CultureInfo]::InvariantCulture)
    if ($script:Idioma -eq 'es-mx') { $s = $s.Replace('.', ',') }
    return $s
}
function Ayd-Modo([string]$m) {
    # Directo = el juego le pasa la imagen a la pantalla sin pasar por el escritorio de Windows (menos retraso)
    if ($m -like 'Hardware*') { return (Con-Enie 'Directo') }
    if ($m -like 'Composed*') { return (Con-Enie 'Por el escritorio') }
    return $m
}
function Ayd-Valor($f, $o) {
    if (-not $o) { return '' }
    $v = $o.($f.K)
    if (($null -eq $v) -or ([string]$v -eq '')) { return '-' }
    if ($f.Texto) { return (Ayd-Modo $v) }
    $t = Ayd-Num $v $f.Dec
    if ($f.U) { $t += ' ' + $f.U }
    return $t
}
# @(texto, color, 1 mejor / -1 peor / 0 igual), o $null si no hay con que comparar
function Ayd-Cambio($f, $a, $b) {
    if ((-not $a) -or (-not $b)) { return $null }
    $va = $a.($f.K); $vb = $b.($f.K)
    if (($null -eq $va) -or ($null -eq $vb) -or ([string]$va -eq '') -or ([string]$vb -eq '')) { return $null }
    if ($f.Texto) {
        $ha = ([string]$va -like 'Hardware*'); $hb = ([string]$vb -like 'Hardware*')
        if ($ha -eq $hb) { return @((Con-Enie 'Igual'), '#9AA0A6', 0) }
        if ($hb) { return @((Con-Enie 'Mejor'), '#81C995', 1) }
        return @((Con-Enie 'Peor'), '#F28B82', -1)
    }
    $d = [double]$vb - [double]$va
    $dr = [math]::Round($d, $f.Dec)
    $txt = $(if ($dr -gt 0) { '+' } else { '' }) + (Ayd-Num $(if ($dr -eq 0) { 0 } else { $d }) $f.Dec) + $(if ($f.U) { ' ' + $f.U } else { '' })
    $ruido = [math]::Max([double]$f.Ruido, [double]$f.Rel * [math]::Abs([double]$va))
    if ([math]::Abs($d) -le $ruido) { return @($txt, '#9AA0A6', 0) }
    if (($d * $f.Mejor) -gt 0) { return @($txt, '#81C995', 1) }
    return @($txt, '#F28B82', -1)
}
function Ayd-Fecha($o) {
    if ((-not $o) -or (-not $o.Fecha)) { return '' }
    try { return ([datetime]::ParseExact([string]$o.Fecha, 'yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture)).ToString('dd/MM HH:mm') } catch { return '' }
}

# Tabla: lo medido | antes | despues | cambio
function Ayd-Celda([string]$t, [int]$col, [string]$color, [bool]$negrita, [double]$tam = 13) {
    $g = $script:Ayd.Grid
    $tb = Nuevo-Texto $t $tam $color $negrita
    $tb.Margin = '0,4,10,4'; $tb.VerticalAlignment = 'Center'
    if ($col -gt 0) { $tb.TextAlignment = 'Right'; $tb.HorizontalAlignment = 'Right' }
    [Windows.Controls.Grid]::SetRow($tb, $g.RowDefinitions.Count - 1); [Windows.Controls.Grid]::SetColumn($tb, $col)
    $g.Children.Add($tb) | Out-Null
    return $tb
}
function Ayd-Fila {
    $rd = New-Object Windows.Controls.RowDefinition; $rd.Height = [Windows.GridLength]::Auto
    $script:Ayd.Grid.RowDefinitions.Add($rd)
}
function Ayd-Seccion([string]$t) {
    Ayd-Fila
    $tb = Ayd-Celda $t 0 '#60A5FA' $true 12.5
    $tb.Margin = '0,14,0,2'
    [Windows.Controls.Grid]::SetColumnSpan($tb, 4)
}
function Ayd-Filas($filas, $a, $b, $comparar) {
    $cuenta = @(0, 0, 0)
    foreach ($f in $filas) {
        Ayd-Fila
        Ayd-Celda $f.N 0 '#C3C8D0' $false | Out-Null
        Ayd-Celda (Ayd-Valor $f $a) 1 '#FFFFFF' $false | Out-Null
        Ayd-Celda (Ayd-Valor $f $b) 2 '#FFFFFF' $false | Out-Null
        if ($comparar) {
            $c = Ayd-Cambio $f $a $b
            if ($c) {
                Ayd-Celda $c[0] 3 $c[1] $true | Out-Null
                if ($c[2] -gt 0) { $cuenta[0]++ } elseif ($c[2] -lt 0) { $cuenta[1]++ } else { $cuenta[2]++ }
            }
        }
    }
    return , $cuenta
}
function Ayd-Tabla {
    $A = $script:Ayd
    $g = $A.Grid
    $g.Children.Clear(); $g.RowDefinitions.Clear()
    $an = $A.D.Antes; $de = $A.D.Despues
    Ayd-Fila
    Ayd-Celda '' 0 '#9AA0A6' $true 12 | Out-Null
    Ayd-Celda ((Con-Enie 'Antes de aplicar') + $(if ($an) { "`n" + (Ayd-Fecha $an) } else { '' })) 1 '#9AA0A6' $true 12 | Out-Null
    Ayd-Celda ((Con-Enie 'Despues de aplicar') + $(if ($de) { "`n" + (Ayd-Fecha $de) } else { '' })) 2 '#9AA0A6' $true 12 | Out-Null
    Ayd-Celda 'Cambio' 3 '#9AA0A6' $true 12 | Out-Null
    Ayd-Seccion 'Tu PC'
    $tot = Ayd-Filas $AydFilasPC $an $de $true
    $ja = $(if ($an) { $an.Juego } else { $null }); $jd = $(if ($de) { $de.Juego } else { $null })
    if ($ja -or $jd) {
        $nombres = @(@($ja, $jd) | Where-Object { $_ } | ForEach-Object { [string]$_.Exe } | Select-Object -Unique)
        Ayd-Seccion ((Con-Enie 'Jugando:') + ' ' + ($nombres -join ' / '))
        $igual = ($ja -and $jd -and ([string]$ja.Exe -eq [string]$jd.Exe))
        $tj = Ayd-Filas $AydFilasJuego $ja $jd $igual
        for ($i = 0; $i -lt 3; $i++) { $tot[$i] += $tj[$i] }
        if ($ja -and $jd -and (-not $igual)) {
            Ayd-Fila
            $tb = Ayd-Celda 'Mediste juegos distintos: los FPS no se pueden comparar. Medi el despues con el mismo juego.' 0 '#E5B567' $false 12.5
            [Windows.Controls.Grid]::SetColumnSpan($tb, 4)
        }
    }
    $A.Total = $tot
}

function Ayd-Botones {
    $A = $script:Ayd
    $corre = [bool]$A.Fase
    $A.BAntes.IsEnabled = -not $corre
    $A.BDesp.IsEnabled = (-not $corre) -and [bool]$A.D.Antes
    $A.BBorrar.IsEnabled = (-not $corre) -and ([bool]$A.D.Antes -or [bool]$A.D.Despues)
    $A.Chk.IsEnabled = -not $corre
    # El boton principal (celeste) es el que toca ahora: el antes si no hay, el despues si ya esta el antes
    foreach ($b in $A.BAntes, $A.BDesp) { $b.ClearValue([Windows.Controls.Control]::BackgroundProperty); $b.ClearValue([Windows.Controls.Control]::ForegroundProperty) }
    $p = $(if ($A.D.Antes) { $A.BDesp } else { $A.BAntes })
    $p.Background = (Pincel '#60A5FA'); $p.Foreground = (Pincel '#0B1B33')
}
function Ayd-Estado([string]$t, [string]$color = '#9AA0A6') {
    $A = $script:Ayd
    $A.Estado.Text = $t
    $A.Estado.Foreground = $script:bc.ConvertFromString((Tema-Letra $color))
}
function Ayd-Resumen {
    $A = $script:Ayd
    if (-not ($A.D.Antes -and $A.D.Despues)) { return '' }
    return ((Con-Enie 'Mejoro:') + ' ' + $A.Total[0] + '    ' + (Con-Enie 'Empeoro:') + ' ' + $A.Total[1] + '    ' + (Con-Enie 'Igual:') + ' ' + $A.Total[2])
}
function Ayd-Pito([int]$hz) { try { [console]::Beep($hz, 180) } catch { } }

function Ayd-Correr($sync) {
    $ps = [powershell]::Create()
    [void]$ps.AddScript($CodigoAyd).AddArgument($sync)
    $script:Ayd.Run = @{ PS = $ps; H = $ps.BeginInvoke(); Sync = $sync }
}
function Ayd-CerrarRun {
    $r = $script:Ayd.Run
    if (-not $r) { return }
    try { if ($r.H.IsCompleted) { [void]$r.PS.EndInvoke($r.H) } else { [void]$r.PS.BeginStop($null, $null) } } catch { }
    try { $r.PS.Dispose() } catch { }
    $script:Ayd.Run = $null
}
# Si PresentMon se corta a la fuerza, su sesion de eventos de Windows queda abierta: se cierra con el mismo PresentMon
function Ayd-CortarPm {
    $A = $script:Ayd
    if ((-not $A.Pm) -or $A.Pm.HasExited) { return }
    try { $A.Pm.Kill() } catch { }
    $fs = Pm-Abrir
    if (-not $fs) { return }
    try {
        $si = New-Object Diagnostics.ProcessStartInfo
        $si.FileName = $PmRuta; $si.UseShellExecute = $false; $si.CreateNoWindow = $true
        $si.Arguments = '--terminate_existing_session --session_name BrioFPS'
        [void][Diagnostics.Process]::Start($si)
    } catch { } finally { $fs.Close() }
}
function Ayd-SacarCsv {
    $A = $script:Ayd
    if ($A.Csv) { Remove-Item -LiteralPath $A.Csv -Force -ErrorAction SilentlyContinue; $A.Csv = $null }
}

function Ayd-Medir([string]$cual) {
    $A = $script:Ayd
    if ($A.Fase) { return }
    if (($cual -eq 'Antes') -and $A.D.Antes) {
        if (-not (Confirmar 'Medir el antes' 'Ya tenes un antes guardado. Si medis de nuevo, se reemplaza y se borra el despues.' 'Medir de nuevo' '#60A5FA' 'Cancelar')) { return }
    }
    $A.Cual = $cual; $A.ConJuego = ($A.Chk.IsChecked -eq $true); $A.ErrJuego = $null; $A.Foto = $null
    $sync = [hashtable]::Synchronized(@{ Modo = 'foto'; FuncInicio = $FuncInicio; FuncRam = $FuncRam; Yo = $PID; BrioDir = $BrioDir; BajarPm = $false; PmUrl = $PmUrl; PmSha = $PmSha; PmRuta = $PmRuta; Listo = $false; Prog = 0.0 })
    if ($A.ConJuego) { $fs = Pm-Abrir; if ($fs) { $fs.Close() } else { $sync.BajarPm = $true } }
    $A.Fase = 'foto'
    Ayd-Botones
    Ayd-Estado 'Midiendo tu PC: no toques nada unos 20 segundos...' '#60A5FA'
    Ayd-Correr $sync
    $A.Timer.Start()
}
function Ayd-EmpezarJuego {
    $A = $script:Ayd
    $A.PanelJuego.Visibility = 'Collapsed'
    $fs = Pm-Abrir
    if (-not $fs) { $A.ErrJuego = 'El PresentMon de esta PC no es identico al de Intel: no se usa.'; Ayd-Terminar; return }
    $A.Csv = Join-Path $env:TEMP ('brio_fps_' + [guid]::NewGuid().ToString('N') + '.csv')
    try {
        # Sin ventana y guardando lo que escribe, para mostrar el motivo si no puede medir
        $si = New-Object Diagnostics.ProcessStartInfo
        $si.FileName = $PmRuta; $si.UseShellExecute = $false; $si.CreateNoWindow = $true
        $si.RedirectStandardError = $true; $si.RedirectStandardOutput = $true
        $si.Arguments = '--output_file "' + $A.Csv + '" --delay ' + $AydEspera + ' --timed ' + $AydDura + ' --terminate_after_timed --v2_metrics --no_console_stats --stop_existing_session --session_name BrioFPS --no_track_input'
        $A.Pm = [Diagnostics.Process]::Start($si)
        $A.PmErr = $A.Pm.StandardError.ReadToEndAsync(); $A.PmOut = $A.Pm.StandardOutput.ReadToEndAsync()
    } catch { $A.ErrJuego = ((Con-Enie 'PresentMon no pudo arrancar:') + ' ' + $_.Exception.Message); $fs.Close(); Ayd-Terminar; return }
    $fs.Close()
    $A.Inicio = Get-Date; $A.Pito = $false
    $A.Fase = 'juego'
    Ayd-Botones
    $A.Timer.Start()
}
function Ayd-SaltearJuego {
    $A = $script:Ayd
    $A.PanelJuego.Visibility = 'Collapsed'
    Ayd-Terminar
}
function Ayd-Terminar {
    $A = $script:Ayd
    $A.Timer.Stop()
    if ($A.Foto) {
        if ($A.Cual -eq 'Antes') { $A.D.Antes = $A.Foto; $A.D.Despues = $null } else { $A.D.Despues = $A.Foto }
        Ayd-Guardar
    }
    $A.Fase = $null
    Ayd-Tabla
    Ayd-Botones
    $t = $(if ($A.Cual -eq 'Antes') { (Con-Enie 'Listo: se guardo el antes. Aplica lo que quieras, reinicia la PC y despues toca Medir el despues.') } else { (Con-Enie 'Listo: se guardo el despues.') + '    ' + (Ayd-Resumen) })
    if ($A.ErrJuego) { Ayd-Estado ((Con-Enie $A.ErrJuego) + "`n" + $t) '#E5B567' } else { Ayd-Estado $t '#81C995' }
}
function Ayd-Tick {
    $A = $script:Ayd
    if ($A.Fase -eq 'foto') {
        $s = $A.Run.Sync
        if (-not $s.Listo) {
            if ($s.Paso -eq 'bajar') { Ayd-Estado ((Con-Enie 'Bajando PresentMon de Intel...') + ' ' + [int](100 * $s.Prog) + ' %') '#60A5FA' }
            return
        }
        Ayd-CerrarRun
        if (-not $s.Res) { $A.Fase = $null; $A.Timer.Stop(); Ayd-Botones; Ayd-Estado ((Con-Enie 'No se pudo medir la PC:') + ' ' + $s.Error) '#F28B82'; return }
        $A.Foto = [pscustomobject]$s.Res
        if (-not $A.ConJuego) { Ayd-Terminar; return }
        if ($s.PmError) {
            $A.ErrJuego = $(if ($s.PmError -eq 'distinto') { 'El PresentMon bajado no es identico al de Intel: no se usa.' } else { (Con-Enie 'No se pudo bajar PresentMon:') + ' ' + $s.PmError })
            Ayd-Terminar; return
        }
        # La PC ya esta medida: ahora el usuario abre el juego y avisa cuando esta jugando
        $A.Timer.Stop()
        $A.Fase = 'esperar'
        $A.PanelJuego.Visibility = 'Visible'
        Ayd-Estado 'Tu PC ya esta medida. Falta el juego.' '#60A5FA'
        return
    }
    if ($A.Fase -eq 'juego') {
        $seg = ((Get-Date) - $A.Inicio).TotalSeconds
        if ($seg -lt $AydEspera) { Ayd-Estado ((Con-Enie 'Volve al juego: empieza a medir en') + ' ' + [int][math]::Ceiling($AydEspera - $seg) + ' s') '#60A5FA' }
        else {
            if (-not $A.Pito) { $A.Pito = $true; Ayd-Pito 880 }
            Ayd-Estado ((Con-Enie 'Midiendo el juego: juga normal. Quedan') + ' ' + [int][math]::Max(0, [math]::Ceiling($AydEspera + $AydDura - $seg)) + ' s') '#60A5FA'
        }
        if ((-not $A.Pm.HasExited) -and ($seg -lt ($AydEspera + $AydDura + 30))) { return }
        Ayd-CortarPm
        Ayd-Pito 1320
        if ((-not $A.Csv) -or (-not (Test-Path -LiteralPath $A.Csv))) {
            # El motivo lo da PresentMon (en ingles): la primera linea que empieza con "error"
            $mot = ''
            try { if ($A.PmErr.Wait(2000)) { $mot = @(([string]$A.PmErr.Result + "`n" + [string]$A.PmOut.Result) -split "`r?`n" | Where-Object { $_ -match '^\s*error' })[0] } } catch { }
            $A.ErrJuego = (Con-Enie 'PresentMon no pudo medir el juego.') + $(if ($mot) { ' ' + $mot.Trim() } else { '' })
            Ayd-SacarCsv; Ayd-Terminar; return
        }
        $juegos = @()
        try { $ls = Leer-Listas; $juegos = @(@(Juegos-DeTodas $ls) + @($ls.foco) + @(Leer-Vistos) | Where-Object { $_ } | Select-Object -Unique) } catch { }
        $A.Fase = 'leer'
        Ayd-Estado 'Leyendo lo que midio PresentMon...' '#60A5FA'
        Ayd-Correr ([hashtable]::Synchronized(@{ Modo = 'fps'; Csv = $A.Csv; Juegos = $juegos; Listo = $false }))
        return
    }
    if ($A.Fase -eq 'leer') {
        $s = $A.Run.Sync
        if (-not $s.Listo) { return }
        Ayd-CerrarRun
        Ayd-SacarCsv
        if ($s.Res) { $A.Foto | Add-Member -NotePropertyName Juego -NotePropertyValue ([pscustomobject]$s.Res) -Force }
        elseif ($s.Error -eq 'sinjuego') { $A.ErrJuego = 'No vi ningun juego: tiene que estar en pantalla al menos 15 segundos del minuto.' }
        else { $A.ErrJuego = (Con-Enie 'No se pudo leer lo que midio PresentMon:') + ' ' + $s.Error }
        Ayd-Terminar
    }
}

function Abrir-AntesDespues {
    $script:Ayd = @{ D = (Ayd-Leer); Fase = $null; Run = $null; Pm = $null; Csv = $null; Total = @(0, 0, 0) }
    $A = $script:Ayd
    $w = Nuevo-Dialogo 720
    # Alto para que entre la tabla entera, sin pasarse de la pantalla
    $w.SizeToContent = 'Manual'; $w.Height = [math]::Min(780, [Windows.SystemParameters]::WorkArea.Height - 40)
    $dock = New-Object Windows.Controls.DockPanel
    $cab = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($cab, 'Top')
    $cab.Children.Add((Nuevo-Texto 'Antes y despues' 17 '#FFFFFF' $true)) | Out-Null
    $msg = Nuevo-Texto '1. Antes de aplicar opciones, toca Medir el antes. 2. Aplica lo que quieras y reinicia la PC. 3. Toca Medir el despues y compara. Para que sea justo, medi las dos veces con lo mismo abierto (mejor, nada).' 13 '#C3C8D0' $false
    $msg.Margin = '0,6,0,8'; $msg.LineHeight = 19
    $cab.Children.Add($msg) | Out-Null
    $chk = New-Object Windows.Controls.CheckBox
    $chk.Margin = '0,2,0,4'; $chk.VerticalContentAlignment = 'Center'; $chk.IsChecked = $true
    $chk.Content = (Nuevo-Texto 'Medir tambien jugando (1 minuto, con PresentMon de Intel)' 12.5 '#C3C8D0' $false)
    $chk.ToolTip = (Con-Enie 'PresentMon es gratis y de Intel: lee los eventos de Windows, no se mete en el juego y los antitrampas no lo marcan. Se baja la primera vez (1 MB).')
    $cab.Children.Add($chk) | Out-Null
    $A.Chk = $chk
    $dock.Children.Add($cab) | Out-Null

    $abajo = New-Object Windows.Controls.StackPanel
    [Windows.Controls.DockPanel]::SetDock($abajo, 'Bottom')
    # Aparece cuando la PC ya esta medida y falta el juego
    $pj = New-Object Windows.Controls.Border
    $pj.CornerRadius = 10; $pj.Padding = '14,10'; $pj.Margin = '0,10,0,0'; $pj.Visibility = 'Collapsed'
    $pj.Background = (Pincel '#18243A'); $pj.BorderBrush = (Pincel '#60A5FA'); $pj.BorderThickness = 1
    $spj = New-Object Windows.Controls.StackPanel
    $tj = Nuevo-Texto 'Ahora abri el juego y entra a la parte que quieras comparar (siempre la misma). Cuando estes jugando, volve aca y toca Empezar: tenes 10 segundos para volver al juego y despues mide 1 minuto. Suena un pitido al empezar y otro al terminar.' 12.5 '#C3C8D0' $false
    $tj.LineHeight = 18
    $spj.Children.Add($tj) | Out-Null
    $bSal = Nuevo-Boton 'Saltear el juego'
    $bSal.Add_Click({ Ayd-SaltearJuego })
    $bEmp = Nuevo-Boton 'Empezar a medir el juego' '#60A5FA'
    $bEmp.Add_Click({ Ayd-EmpezarJuego })
    $spj.Children.Add((Fila-Botones @() @($bSal, $bEmp))) | Out-Null
    $pj.Child = $spj
    $abajo.Children.Add($pj) | Out-Null
    $A.PanelJuego = $pj
    $est = Nuevo-Texto '' 12.5 '#9AA0A6' $false
    $est.Margin = '0,10,0,0'; $est.LineHeight = 18
    $abajo.Children.Add($est) | Out-Null
    $A.Estado = $est
    $pie = Nuevo-Texto 'La estabilidad sale del historial de confiabilidad de Windows: baja cuando algo se cuelga y tarda dias en volver a subir, asi que mirala una semana despues. Los FPS cambian segun la parte del juego: medi siempre en el mismo lugar.' 11.5 '#7D8590' $false
    $pie.Margin = '0,8,0,0'; $pie.LineHeight = 16
    $abajo.Children.Add($pie) | Out-Null
    $bBor = Nuevo-Boton 'Borrar las medidas'
    $bBor.Add_Click({
        if (-not (Confirmar 'Borrar las medidas' 'Se borran el antes y el despues guardados.' 'Borrar' '#B3412F' 'Cancelar')) { return }
        $script:Ayd.D = @{ Antes = $null; Despues = $null }
        Remove-Item -LiteralPath $AydArchivo -Force -ErrorAction SilentlyContinue
        Ayd-Tabla; Ayd-Botones; Ayd-Estado ''
    })
    $bAn = Nuevo-Boton 'Medir el antes'
    $bAn.Add_Click({ Ayd-Medir 'Antes' })
    $bDe = Nuevo-Boton 'Medir el despues'
    $bDe.Add_Click({ Ayd-Medir 'Despues' })
    $bOk = Nuevo-Boton 'Cerrar'; $bOk.IsCancel = $true
    $bOk.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $abajo.Children.Add((Fila-Botones @($bBor) @($bOk, $bAn, $bDe))) | Out-Null
    $A.BAntes = $bAn; $A.BDesp = $bDe; $A.BBorrar = $bBor
    $dock.Children.Add($abajo) | Out-Null

    $g = New-Object Windows.Controls.Grid
    foreach ($ancho in '*', '130', '130', '110') {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = $(if ($ancho -eq '*') { New-Object Windows.GridLength 1, ([Windows.GridUnitType]::Star) } else { New-Object Windows.GridLength ([double]$ancho) })
        $g.ColumnDefinitions.Add($cd)
    }
    $A.Grid = $g
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'
    Scroll-Suave $sv
    $sv.Content = $g
    $dock.Children.Add($sv) | Out-Null

    $A.Timer = New-Object Windows.Threading.DispatcherTimer
    $A.Timer.Interval = [TimeSpan]::FromMilliseconds(250)
    $A.Timer.Add_Tick({ Ayd-Tick })
    Ayd-Tabla
    Ayd-Botones
    if ($A.D.Antes -and $A.D.Despues) { Ayd-Estado (Ayd-Resumen) '#C3C8D0' }
    elseif ($A.D.Antes) { Ayd-Estado ((Con-Enie 'Ya tenes el antes. Aplica lo que quieras, reinicia la PC y toca Medir el despues.')) '#C3C8D0' }
    $w.Content.Child = $dock
    try { [void]$w.ShowDialog() }
    finally {
        # Si cerras en medio de una medida, se corta todo y no se guarda nada a medias
        $A.Timer.Stop()
        Ayd-CortarPm
        Ayd-CerrarRun
        Ayd-SacarCsv
        $script:Ayd = $null
    }
}

$bAyd = Nuevo-Boton 'Abrir' '#60A5FA'
$bAyd.Add_Click({ Abrir-AntesDespues })
$spH.Children.Add((Nueva-Herramienta 'Antes y despues' 'mide como anda tu PC (RAM, procesos, programas de inicio, procesador, DNS y estabilidad) y, si queres, los FPS de un juego, antes de aplicar opciones y despues. Te muestra lado a lado que mejoro y que no.' 'ves con numeros si lo que aplicaste sirvio en tu PC, en vez de creerlo.' 'para medir FPS baja PresentMon de Intel (gratis, 1 MB) la primera vez. Los FPS cambian segun la parte del juego: medi las dos veces en el mismo lugar.' @($bAyd))) | Out-Null


$bAcc = Nuevo-Boton 'Elegir cuenta para borrar' '#B3412F'; $bAcc.Tag = 'ms_acc=S'
# Volver a tener Edge: sale solo si Edge no esta en la PC (lo quitaste con Apps del Sistema o con "Quitar Edge y Bing" de una version vieja).
# Saca el bloqueo de Edge Update que pone Brio y lo instala con winget (la R de "edge", que ya no tiene tarjeta).
function Edge-Falta { return (@(@((${env:ProgramFiles(x86)} + '\Microsoft\Edge\Application\msedge.exe'), ($env:ProgramFiles + '\Microsoft\Edge\Application\msedge.exe')) | Where-Object { Test-Path -LiteralPath $_ }).Count -eq 0) }
$bEdge = Nuevo-Boton 'Instalar Edge' '#60A5FA'
$bEdge.Add_Click({
    if (-not (Confirmar 'Volver a instalar Microsoft Edge' ('Saca el bloqueo que pone Brio para que Edge no vuelva solo y lo instala con winget (hace falta internet). Tarda unos minutos.' + "`n`n" + 'Seguir?') 'Instalar Edge' '#60A5FA' 'Cancelar')) { return }
    $script:HerrTitulo = 'Volver a instalar Microsoft Edge'
    Correr @([pscustomobject]@{ Nombre = 'Volver a instalar Microsoft Edge'; Ruta = $Rutas.Debloat; Vars = @{ XR_edge = 'R' }; Cambios = 1; Visible = $false; Tipo = 'herroculta' }) $false 'Instalando Microsoft Edge'
})
$spH.Children.Add(($script:CardEdge = Nueva-Herramienta 'Volver a instalar Microsoft Edge' 'instala Edge de nuevo y saca el bloqueo que pone Brio para que no vuelva solo. Sale solo si Edge no esta en tu PC.' 'tenes Edge otra vez, por ejemplo si una pagina o un programa te lo pide.' 'Edge vuelve a abrirse solo y a correr de fondo, como viene en Windows.' @($bEdge))) | Out-Null
$script:CardEdge.Visibility = 'Collapsed'
$spH.Children.Add((Nueva-Herramienta 'Borrar una cuenta de esta PC''te muestra las otras cuentas de la PC (usuarios de Windows y cuentas de Microsoft vinculadas) y borras la que elijas. Tu cuenta actual no aparece.' 'limpia cuentas viejas que ya no usas.' 'si tambien borras su carpeta, se pierden sus archivos.' @($bAcc))) | Out-Null

$bSin = Nuevo-Boton 'Quitar la contrasena' '#60A5FA'; $bSin.Tag = 'al=S'
$bCon = Nuevo-Boton 'Volver a usar contrasena'; $bCon.Tag = 'al=R'
$spH.Children.Add(($script:CardSin = Nueva-Herramienta 'Entrar a Windows sin contrasena' 'tu cuenta pasa a ser local y sin contrasena. Si es una cuenta de Microsoft, te guia para pasarla a local.' 'entras directo a Windows.' 'cualquiera que prenda la PC entra, y no anda el Escritorio remoto.' @($bSin, $bCon))) | Out-Null
# --- Restos de versiones viejas de Brio: el antivirus apagado, el bloqueo en el archivo hosts y el programa de escala ---
# Cada uno aparece solo si de verdad queda algo en la PC; si no queda nada, el recuadro entero queda oculto.
# Van arriba de todo, en un recuadro naranja, y Herramientas muestra un relojito naranja en el menu.
function Av-Viejo {
    $d = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'
    if ((Leer-Reg $d 'DisableAntiSpyware') -eq 1) { return $true }
    if ((Leer-Reg ($d + '\Real-Time Protection') 'DisableRealtimeMonitoring') -eq 1) { return $true }
    if ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen') -eq 0) { return $true }
    if ([string](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled') -eq 'Off') { return $true }
    if ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'SmartScreenEnabled') -eq 0) { return $true }
    return $false
}
# "Escala segun la resolucion" (v1.0.13 y v1.0.14): su tarea, su programa o la copia de la escala que tenias
function Escala-Vieja {
    $d = Join-Path $env:ProgramData 'Brio'
    return ((Hay-Tarea 'BrioEscala') -or (Test-Path -LiteralPath (Join-Path $d 'BrioEscala.exe')) -or (Test-Path -LiteralPath (Join-Path $d 'escala.cfg')))
}

$bAv = Nuevo-Boton 'Restaurar el antivirus' $ColorViejo
$bAv.Add_Click({
    if (-not (Confirmar 'Restaurar el antivirus' ('Vuelve a encender Defender y SmartScreen como vienen en Windows y quita las politicas que los apagaban.' + "`n`n" + 'La Proteccion contra alteraciones la encendes vos en Seguridad de Windows. Seguir?') 'Restaurar el antivirus' '#60A5FA' 'Cancelar')) { return }
    $script:HerrTitulo = 'Restaurar el antivirus'
    # El tope de CPU de los analisis no se toca: es la opcion "Antivirus con menos CPU" de Zona gamer
    Correr @([pscustomobject]@{ Nombre = 'Restaurar el antivirus'; Ruta = $Rutas.Debloat; Vars = @{ XR_av = 'R' }; Cambios = 1; Visible = $false; Tipo = 'herroculta' }) $false 'Restaurando el antivirus'
})
$bHst = Nuevo-Boton 'Quitar el bloqueo viejo' $ColorViejo
$bHst.Add_Click({
    if (-not (Confirmar 'Quitar el bloqueo de telemetria viejo' ('Saca del archivo hosts solo las lineas que agrego una version vieja de Brio para bloquear servidores de telemetria. El resto del archivo queda como estaba.' + "`n`n" + 'Seguir?') 'Quitar el bloqueo viejo' '#60A5FA' 'Cancelar')) { return }
    $script:HerrTitulo = 'Quitar el bloqueo de telemetria viejo'
    Correr @([pscustomobject]@{ Nombre = 'Quitar el bloqueo de telemetria viejo'; Ruta = $Rutas.Debloat; Vars = @{ XR_hst = 'R' }; Cambios = 1; Visible = $false; Tipo = 'herroculta' }) $false 'Quitando el bloqueo de telemetria viejo'
})
$bEsc = Nuevo-Boton 'Quitar el programa viejo' $ColorViejo
$bEsc.Add_Click({
    if (-not (Confirmar 'Quitar Escala segun la resolucion' ('Quita el programa BrioEscala que instalo una version vieja de Brio y te devuelve la escala de la pantalla y el tamano del cursor que tenias antes.' + "`n`n" + 'Seguir?') 'Quitar el programa viejo' '#60A5FA' 'Cancelar')) { return }
    $script:HerrTitulo = 'Quitar Escala segun la resolucion'
    Correr @([pscustomobject]@{ Nombre = 'Quitar Escala segun la resolucion'; Ruta = $Rutas.Gaming; Vars = @{ XR_esc = 'R' }; Cambios = 1; Visible = $false; Tipo = 'herroculta' }) $false 'Quitando el programa viejo'
})

$script:CajaViejos = New-Object Windows.Controls.Border
$script:CajaViejos.CornerRadius = 10; $script:CajaViejos.BorderThickness = 1.5; $script:CajaViejos.Padding = '12,12,12,2'; $script:CajaViejos.Margin = '0,0,0,14'
$script:CajaViejos.BorderBrush = (Pincel $ColorViejo)
$script:CajaViejos.Background = (Pincel '#2A1F17')
$script:CajaViejos.Visibility = 'Collapsed'
$spV = New-Object Windows.Controls.StackPanel
$cabV = New-Object Windows.Controls.StackPanel
$cabV.Orientation = 'Horizontal'; $cabV.Margin = '2,0,0,4'
$icV = Nuevo-Texto ([string][char]0xE81C) 16 $ColorViejo $false
$icV.FontFamily = 'Segoe MDL2 Assets'; $icV.VerticalAlignment = 'Center'; $icV.Margin = '0,0,10,0'
$cabV.Children.Add($icV) | Out-Null
$cabV.Children.Add((Nuevo-Texto 'Quedo algo de una version vieja de Brio' 15 $ColorViejo $true)) | Out-Null
$spV.Children.Add($cabV) | Out-Null
$txV = Nuevo-Texto 'Brio ya no hace estos cambios, pero en tu PC siguen puestos. Quitalos con un toque: cuando no quede nada, este recuadro desaparece.' 12.5 '#C3C8D0' $false
$txV.Margin = '2,0,0,12'
$spV.Children.Add($txV) | Out-Null
$script:CardAv = Nueva-Herramienta 'Restaurar el antivirus de Windows' 'vuelve a encender Defender y SmartScreen, que apago una version vieja de Brio.' 'la PC vuelve a estar protegida contra virus.' 'Smart App Control no vuelve sin reinstalar Windows.' @($bAv)
$script:CardHst = Nueva-Herramienta 'Quitar el bloqueo de telemetria de una version vieja' 'saca las lineas que una version vieja de Brio agrego al archivo hosts para bloquear servidores de telemetria. El resto del archivo queda como estaba.' 'Windows Update vuelve a llegar al servidor de compatibilidad (sin eso puede no ofrecerte la version nueva) y Defender deja de avisar por esas lineas.' 'ninguna: la version actual de Brio ya no hace ese bloqueo.' @($bHst)
$script:CardEsc = Nueva-Herramienta 'Quitar Escala segun la resolucion' 'quita el programa BrioEscala, que instalo una version vieja de Brio para cambiar la escala segun la resolucion, y te devuelve la escala y el cursor que tenias.' 'deja de correr un programa de fondo que ya no se usa.' 'ninguna: la opcion ya no existe en Brio.' @($bEsc)
foreach ($cV in @($script:CardAv, $script:CardHst, $script:CardEsc)) {
    Caja-Borde $cV $ColorViejo
    $cV.Tag.Reposo = 200; $cV.BorderThickness = 1.5
    $cV.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(200, $cV.Tag.Color.R, $cV.Tag.Color.G, $cV.Tag.Color.B))
    $cV.Visibility = 'Collapsed'
    $spV.Children.Add($cV) | Out-Null
}
$script:CajaViejos.Child = $spV

# Muestra solo los restos que quedan (y el relojito de Herramientas en el menu). Se llama al abrir y despues de cada lectura de Windows.
function Actualizar-Viejos {
    $hay = 0
    foreach ($par in @(@($script:CardAv, { Av-Viejo }), @($script:CardHst, { Hosts-Viejo }), @($script:CardEsc, { Escala-Vieja }))) {
        $si = $false
        try { $si = [bool](& $par[1]) } catch { }
        $par[0].Visibility = $(if ($si) { 'Visible' } else { 'Collapsed' })
        if ($si) { $hay++ }
    }
    $script:CajaViejos.Visibility = $(if ($hay -gt 0) { 'Visible' } else { 'Collapsed' })
    # No es un resto de version vieja (no cuenta para el recuadro): sale solo mientras falte Edge
    if ($script:CardEdge) { $script:CardEdge.Visibility = $(if (Edge-Falta) { 'Visible' } else { 'Collapsed' }) }
    if ($ui.VieHerr) {
        $ui.VieHerr.Visibility = $script:CajaViejos.Visibility
        $ui.VieHerr.ToolTip = $(if ($hay -eq 1) { Con-Enie 'Quedo algo de una version vieja de Brio. Toca para verlo.' } else { [string]::Format((Con-Enie 'Quedaron {0} cosas de una version vieja de Brio. Toca para verlas.'), $hay) })
    }
}

# Orden en pantalla: primero lo de la cuenta y reparar Windows; el resto queda despues de esas tres
$posH = 1
foreach ($cH in @($script:CardSin, $cardLocal, $script:CardRep)) { $spH.Children.Remove($cH); $spH.Children.Insert($posH, $cH); $posH++ }
# Los restos de versiones viejas, arriba de todo (si no queda nada no se ven)
$spH.Children.Insert(0, $script:CajaViejos)
$Paginas.Herr = $spH

# --- Pagina Configs (por dentro se llama Adicional): configs de juegos y apps que subo a GitHub ---
# Solo cuentan los repos de mi perfil que se llaman "Algo-Config" (por ejemplo Valorant-Config o Marvel-Rivals-Config).
# En la app se ven sin guiones y con mayuscula al principio de cada palabra: "Marvel Rivals Config".
$CfgUsuario = ($BrioRepo -split '/')[0]
$ColorAdic = '#60A5FA'
$spA = New-Object Windows.Controls.StackPanel
$filaA = New-Object Windows.Controls.DockPanel
$filaA.Margin = '2,0,0,12'
$bRecargar = Nuevo-Boton 'Recargar' ''
$bRecargar.Margin = '12,0,0,0'; $bRecargar.VerticalAlignment = 'Center'
$bRecargar.Add_Click({ Cargar-Configs $true })
[Windows.Controls.DockPanel]::SetDock($bRecargar, 'Right')
$filaA.Children.Add($bRecargar) | Out-Null
$avisoA = Nuevo-Texto 'Toca Descargar y se guarda en tu escritorio una carpeta con los archivos y las instrucciones para usarla.' 13 '#9AA0A6' $false
$avisoA.VerticalAlignment = 'Center'
$filaA.Children.Add($avisoA) | Out-Null
$spA.Children.Add($filaA) | Out-Null
$script:CfgFijos = $spA.Children.Count
$script:CfgCargadas = $false
$script:CfgRun = $null
$script:CfgBoton = $null
$Paginas.Adicional = $spA


# Acorta un texto para las tarjetas chicas: corta en el ultimo espacio antes de $n y agrega "..."
function Recortar([string]$s, [int]$n) {
    # Se traduce antes de cortar: el texto cortado ya no coincide con el de lang\ y quedaria en espanol
    $s = Traducir $s
    if ((-not $s) -or ($s.Length -le $n)) { return $s }
    $c = $s.Substring(0, $n)
    $i = $c.LastIndexOf(' ')
    if ($i -gt ($n / 2)) { $c = $c.Substring(0, $i) }
    return ($c.TrimEnd(' ', ',', ';', '.', ':') + '...')
}

# --- Pagina Apps recomendadas: programas gratis que recomiendo, con su descarga oficial ---
$ColorApps = '#60A5FA'
$AppsRec = @(
    [pscustomobject]@{ Sec = 'Juegos y video'; Color = '#60A5FA'; Icono = 0xE7F4; Nombre = 'DDU (Display Driver Uninstaller)'; Critica = $false; Url = 'https://download.wagnardsoft.com/DDU/DDU%20v18.1.6.0_setup.exe'
        Texto = 'borra por completo el driver de tu placa de video. La solucion cuando los juegos dan tirones o hay problemas de video despues de cambiar de driver.' },
    [pscustomobject]@{ Sec = 'Juegos y video'; Color = '#60A5FA'; Icono = 0xE9D2; Nombre = 'MSI Afterburner'; Critica = $false; Url = 'https://www.msi.com/Landing/afterburner/graphics-cards'
        Texto = 'controla tu placa de video: undervolt, overclock, ventiladores y el contador de FPS en pantalla. Anda con NVIDIA y AMD. En Herramientas > Undervolt y overclock te digo que valores ponerle.' },
    [pscustomobject]@{ Sec = 'Juegos y video'; Color = '#60A5FA'; Icono = 0xE7FC; Nombre = 'SCSKiller'; Critica = $false; Url = 'https://github.com/BlueHeisenberg/SCSKiller/releases/'
        Texto = 'compila antes de jugar los shaders del juego que elijas, asi no da tirones ni bajones de FPS en las primeras partidas. Anda con NVIDIA y AMD.' },
    [pscustomobject]@{ Sec = 'Juegos y video'; Color = '#60A5FA'; Icono = 0xE8AF; Nombre = 'Parsec'; Critica = $false; Url = 'https://parsec.app/downloads'
        Texto = 'usa tu PC a distancia y juga desde otra compu con muy poco retraso. Tambien deja que un amigo se sume por internet a tus juegos de a dos en la misma pantalla. Pide crear una cuenta.' },
    [pscustomobject]@{ Sec = 'Hardware y temperaturas'; Color = '#60A5FA'; Icono = 0xE839; Nombre = 'Pulso'; Critica = $false; Url = 'https://xuca.app/pulso/'
        Texto = 'vigila tu PC desde la bandeja: cortes de internet y lag, USB que se desconectan, que te baja los FPS mientras jugas, que tan caliente esta tu PC y errores como pantalla negra o pantallazo azul. Te dice que fue y que probar. Se actualiza sola y casi no gasta nada.' },
    [pscustomobject]@{ Sec = 'Hardware y temperaturas'; Color = '#60A5FA'; Icono = 0xE774; Nombre = 'Hiber'; Critica = $false; Url = 'https://xuca.app/hiber/'
        Texto = 'extension de navegador que duerme las pestanas que no usas, bloquea anuncios (incluido YouTube) y recorta RAM, CPU y red. Anda en Chrome, Edge, Brave, Opera y Firefox.' },
    [pscustomobject]@{ Sec = 'Hardware y temperaturas'; Color = '#60A5FA'; Icono = 0xE9D9; Nombre = 'HWiNFO'; Critica = $false; Url = 'https://www.hwinfo.com/download/'
        Texto = 'muestra en detalle temperaturas, voltajes y ventiladores. Esencial para saber si tu PC se esta calentando de mas.' },
    [pscustomobject]@{ Sec = 'Hardware y temperaturas'; Color = '#60A5FA'; Icono = 0xE946; Nombre = 'CPU-Z'; Critica = $false; Url = 'https://download.cpuid.com/cpu-z/cpu-z_3.01-en.exe'
        Texto = 'te dice el modelo exacto de tu procesador, tu placa madre y tu memoria RAM. Muy util para saber que tenes adentro de la PC.' },
    [pscustomobject]@{ Sec = 'Hardware y temperaturas'; Color = '#60A5FA'; Icono = 0xE945; Nombre = 'OCCT'; Critica = $false; Url = 'https://www.ocbase.com/download/edition:Personal/os:Windows'
        Texto = 'pone al maximo el procesador, la placa de video o la fuente para probarlos. Ideal para saber por que la PC se apaga sola o da pantallazos azules.' },
    [pscustomobject]@{ Sec = 'Hardware y temperaturas'; Color = '#60A5FA'; Icono = 0xEC4A; Nombre = 'Cinebench'; Critica = $false; Url = 'https://www.maxon.net/en/cinebench'
        Texto = 'mide la potencia de tu procesador con un benchmark y te deja comparar tu puntaje con el de otras PCs.' },
    [pscustomobject]@{ Sec = 'Discos y espacio'; Color = '#60A5FA'; Icono = 0xEDA2; Nombre = 'CrystalDiskInfo'; Critica = $false; Url = 'https://sourceforge.net/projects/crystaldiskinfo/files/9.9.2/CrystalDiskInfo9_9_2Ads.exe/download'
        Texto = 'revisa la salud y la temperatura de tus discos y SSD, y te avisa si alguno esta por fallar, antes de que pierdas tus archivos.' },
    [pscustomobject]@{ Sec = 'Discos y espacio'; Color = '#60A5FA'; Icono = 0xE8B7; Nombre = 'WizTree'; Critica = $false; Url = 'https://diskanalyzer.com/files/wiztree_4_33_setup.exe'
        Texto = 'analiza tu disco en segundos y te muestra con colores que archivos y carpetas te estan comiendo el espacio.' },
    [pscustomobject]@{ Sec = 'Limpieza y arranque'; Color = '#60A5FA'; Icono = 0xE74D; Nombre = 'Bulk Crap Uninstaller (BCU)'; Critica = $false; Url = 'https://sourceforge.net/projects/bulk-crap-uninstaller/files/latest/download'
        Texto = 'desinstala programas de forma limpia y borra los archivos basura y las entradas del registro que dejan los desinstaladores normales.' },
    [pscustomobject]@{ Sec = 'Limpieza y arranque'; Color = '#60A5FA'; Icono = 0xE7E8; Nombre = 'Autoruns (Sysinternals)'; Critica = $false; Url = 'https://download.sysinternals.com/files/Autoruns.zip'
        Texto = 'te muestra todo lo que arranca con Windows y te deja apagarlo. Lo mejor para que la PC prenda mas rapido y para encontrar malware escondido.' },
    [pscustomobject]@{ Sec = 'Limpieza y arranque'; Color = '#60A5FA'; Icono = 0xE785; Nombre = 'LockHunter'; Critica = $false; Url = 'https://lockhunter.com/startdownload.htm'
        Texto = 'desbloquea y borra los archivos que Windows no te deja borrar porque "estan siendo usados por otro programa".' },
    [pscustomobject]@{ Sec = 'Limpieza y arranque'; Color = '#60A5FA'; Icono = 0xE785; Nombre = 'IObit Unlocker'; Critica = $false; Url = 'https://www.iobit.com/en/iobit-unlocker.php'
        Texto = 'desbloquea archivos y carpetas que Windows tiene bloqueados o en uso, para que los puedas mover, renombrar o borrar.' },
    [pscustomobject]@{ Sec = 'Windows liviano (ISO recortada)'; Color = '#60A5FA'; Icono = 0xE7B8; Nombre = 'tiny11builder'; Critica = $false; Url = 'https://github.com/ntdevlabs/tiny11builder'
        Texto = 'arma una ISO de Windows 11 recortada (sin Store, Edge ni otras apps) desde tu ISO oficial. Es lo que hace falta para pasar de 2 GB de RAM en reposo, porque saca componentes antes de instalar.' },
    [pscustomobject]@{ Sec = 'Windows liviano (ISO recortada)'; Color = '#60A5FA'; Icono = 0xE713; Nombre = 'NTLite'; Critica = $false; Url = 'https://www.ntlite.com/download/'
        Texto = 'te deja sacar componentes de Windows de una ISO o de una instalacion (Defender, Store, idiomas, drivers) y armar tu propia ISO liviana. La version gratis alcanza para lo basico.' },
    [pscustomobject]@{ Sec = 'Otros'; Color = '#60A5FA'; Icono = 0xE896; Nombre = 'LIII BitTorrent Client'; Critica = $false; Url = 'https://github.com/aliakseis/LIII/releases/download/0.1.1.20/LIII_setup.exe'
        Texto = 'cliente de torrent liviano, minimalista y de codigo abierto, sin publicidad ni programas de mas como uTorrent.' }
)

function Nueva-AppRec($a) {
    $card = Nueva-Caja
    $card.Padding = '12,9'; $card.Margin = '0,0,8,8'
    $col = Color-Tema($a.Color)
    $card.Tag.Color = $col; $card.Tag.Reposo = 40
    $card.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B))
    $g = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $g.ColumnDefinitions.Add($c0); $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    # Cuadradito de color con el icono
    $badge = New-Object Windows.Controls.Border
    $badge.Width = 32; $badge.Height = 32; $badge.CornerRadius = 8; $badge.VerticalAlignment = 'Top'; $badge.Margin = '0,2,10,0'
    $badge.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(46, $col.R, $col.G, $col.B))
    $ic = New-Object Windows.Controls.TextBlock
    $ic.Text = [string][char]$a.Icono; $ic.FontFamily = 'Segoe MDL2 Assets'; $ic.FontSize = 15; $ic.Foreground = (Pincel $a.Color)
    $ic.HorizontalAlignment = 'Center'; $ic.VerticalAlignment = 'Center'
    $badge.Child = $ic
    $g.Children.Add($badge) | Out-Null
    $sp = New-Object Windows.Controls.StackPanel
    [Windows.Controls.Grid]::SetColumn($sp, 1)
    # Nombre con sus etiquetas (Gratis y, si hace falta, Prioridad critica)
    $tit = New-Object Windows.Controls.WrapPanel
    $nom = Nuevo-Texto '' 14 '#FFFFFF' $true; $nom.Text = $a.Nombre; $nom.VerticalAlignment = 'Center'
    $tit.Children.Add($nom) | Out-Null
    $etiquetas = New-Object Collections.ArrayList
    [void]$etiquetas.Add(@('Gratis', '#1E3A2C', '#81C995'))
    if ($a.Critica) { [void]$etiquetas.Add(@('Prioridad critica', '#3A1E1E', '#F28B82')) }
    foreach ($et in $etiquetas) {
        $pl = New-Object Windows.Controls.Border
        $pl.CornerRadius = 8; $pl.Padding = '8,1,8,2'; $pl.Margin = '8,0,0,0'; $pl.VerticalAlignment = 'Center'; $pl.Background = (Pincel $et[1])
        $pl.Child = (Nuevo-Texto $et[0] 11 $et[2] $true)
        $tit.Children.Add($pl) | Out-Null
    }
    $sp.Children.Add($tit) | Out-Null
    # Se traduce entero antes de recortar (el texto cortado ya no coincide con el de lang\); en lang\ esta tal cual o con mayuscula
    $largo = [string]$a.Texto; $v = $null
    if ($script:Trad -and $script:Trad.TryGetValue($largo, [ref]$v)) { $largo = $v }
    $largo = $largo.Substring(0, 1).ToUpper() + $largo.Substring(1)
    $d = Nuevo-Texto (Recortar $largo 115) 12 '#C3C8D0' $false
    $d.Margin = '0,3,0,0'; $d.LineHeight = 17
    $card.ToolTip = (New-Object Windows.Controls.TextBlock -Property @{ Text = (Con-Enie $largo); TextWrapping = 'Wrap'; MaxWidth = 420 })
    $sp.Children.Add($d) | Out-Null
    $fila = New-Object Windows.Controls.WrapPanel
    $b = Nuevo-Boton 'Descargar' '#60A5FA'
    $b.Tag = $a
    $b.Add_Click({
        $x = $this.Tag
        try { Abrir-Normal $x.Url; $ui.Estado.Text = (Con-Enie ('Se abrio la descarga de ' + $x.Nombre + ' en tu navegador.')) }
        catch { Avisar 'Descargar' 'No se pudo abrir el navegador.' }
    })
    $fila.Children.Add($b) | Out-Null
    # De donde se baja (para que se vea que es la pagina oficial)
    $host0 = ''
    try { $host0 = ([Uri]$a.Url).Host -replace '^(www|download|downloads)\.', '' } catch { }
    if ($host0) {
        $de = Nuevo-Texto ('Desde: ' + $host0) 11.5 '#7D8590' $false
        $de.VerticalAlignment = 'Bottom'; $de.Margin = '4,0,0,8'
        $fila.Children.Add($de) | Out-Null
    }
    $sp.Children.Add($fila) | Out-Null
    $g.Children.Add($sp) | Out-Null
    $card.Child = $g
    $card.Tag.Busca = Datos-Busqueda (Con-Enie $a.Nombre) (Con-Enie $a.Sec) (Con-Enie $a.Texto)
    return $card
}

$spApps = New-Object Windows.Controls.StackPanel
$avisoApps = Nuevo-Texto 'Toca Descargar y se abre la descarga oficial en tu navegador. Despues lo instalas como cualquier programa.' 13 '#9AA0A6' $false
$avisoApps.Margin = '2,0,0,4'
$spApps.Children.Add($avisoApps) | Out-Null
# Dos columnas por seccion (la busqueda entra a cada grupo, ver Filtrar-Panel)
$secApp = ''; $gridApp = $null
foreach ($ap in $AppsRec) {
    if ($ap.Sec -ne $secApp) {
        $secApp = $ap.Sec; $spApps.Children.Add((Nueva-Seccion $secApp $ap.Color)) | Out-Null
        $gridApp = Nueva-Grilla 3 340
        $spApps.Children.Add($gridApp) | Out-Null
    }
    $gridApp.Children.Add((Nueva-AppRec $ap)) | Out-Null
}
$Paginas.Apps = $spApps


# --- Pagina de bienvenida: es la que se ve al abrir la app. No tiene boton: desde aca elegis una seccion a la izquierda ---
$spI = New-Object Windows.Controls.StackPanel

function Inicio-Caja([string]$titulo, $hijo) {
    $c = Nueva-Caja
    $sp = New-Object Windows.Controls.StackPanel
    if ($titulo) {
        $t = Nuevo-Texto $titulo 15 '#FFFFFF' $true
        $t.Margin = '0,0,0,10'
        $sp.Children.Add($t) | Out-Null
    }
    $sp.Children.Add($hijo) | Out-Null
    $c.Child = $sp
    return $c
}

# Una fila con un circulito o cuadradito de color a la izquierda y el texto al lado
function Inicio-Fila([string]$marca, [bool]$esIcono, [string]$color, [string]$nombre, [string]$texto) {
    $g = New-Object Windows.Controls.Grid
    $g.Margin = '0,0,0,10'
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $g.ColumnDefinitions.Add($c0); $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $col = Color-Tema($color)
    $b = New-Object Windows.Controls.Border
    $b.Width = 30; $b.Height = 30; $b.VerticalAlignment = 'Top'; $b.Margin = '0,0,12,0'
    $b.CornerRadius = $(if ($esIcono) { 8 } else { 15 })
    $b.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(46, $col.R, $col.G, $col.B))
    $m = New-Object Windows.Controls.TextBlock
    $m.Text = $marca; $m.Foreground = (Pincel $color); $m.HorizontalAlignment = 'Center'; $m.VerticalAlignment = 'Center'
    if ($esIcono) { $m.FontFamily = 'Segoe MDL2 Assets'; $m.FontSize = 14 } else { $m.FontSize = 13; $m.FontWeight = 'Bold' }
    $b.Child = $m
    $g.Children.Add($b) | Out-Null
    $d = New-Object Windows.Controls.TextBlock
    $d.TextWrapping = 'Wrap'; $d.FontSize = 12.5; $d.Foreground = (Pincel '#C3C8D0'); $d.LineHeight = 19; $d.VerticalAlignment = 'Center'
    $r1 = New-Object Windows.Documents.Run((Con-Enie $nombre)); $r1.Foreground = (Pincel '#FFFFFF'); $r1.FontWeight = 'SemiBold'
    $d.Inlines.Add($r1)
    if ($texto) { $d.Inlines.Add((New-Object Windows.Documents.Run((Con-Enie (' ' + $texto))))) }
    [Windows.Controls.Grid]::SetColumn($d, 1)
    $g.Children.Add($d) | Out-Null
    return $g
}

# Presentacion: titulo grande directo sobre el fondo, que hace la app y dos botones para entrar
$hola = New-Object Windows.Controls.StackPanel
$hola.Margin = '0,6,0,22'
$h1 = Nuevo-Texto 'Optimizador gratis para Windows 10 y 11.' 26 '#FFFFFF' $true
$hola.Children.Add($h1) | Out-Null
$h2 = Nuevo-Texto 'Saca lo que sobra de Windows, lo prepara para jugar con menos latencia y libera espacio. Antes de tocar nada, lee tu PC: lo que ya tenes aplicado lo marca, y lo que no es compatible queda en gris y se saltea solo. Cada opcion te explica que hace, que ganas y que perdes.' 13.5 '#A9B0BD' $false
$h2.Margin = '0,8,0,0'; $h2.LineHeight = 21; $h2.MaxWidth = 860; $h2.HorizontalAlignment = 'Left'
$hola.Children.Add($h2) | Out-Null
$filaHola = New-Object Windows.Controls.WrapPanel
$filaHola.Margin = '0,8,0,0'
$bHola1 = Nuevo-Boton 'Empezar con un perfil' '#60A5FA'
$bHola1.FontWeight = 'SemiBold'; $bHola1.Padding = '20,10'
$bHola1.Add_Click({ Ir-A 'Perfiles' })
$filaHola.Children.Add($bHola1) | Out-Null
$bHola2 = Nuevo-Boton 'Elegir opcion por opcion'
$bHola2.Padding = '20,10'
$bHola2.Add_Click({ Ir-A 'Gaming' })
$filaHola.Children.Add($bHola2) | Out-Null
$hola.Children.Add($filaHola) | Out-Null
$spI.Children.Add($hola) | Out-Null

# Accesos: una tarjeta por seccion, que te lleva ahi con un toque
function Inicio-Acceso([string]$pag, [int]$icono, [string]$color, [string]$nombre, [string]$texto) {
    $c = Nueva-Caja
    $c.Padding = '16,14'; $c.Margin = '0,0,10,10'; $c.Cursor = 'Hand'
    $c.Tag.Ir = $pag
    $col = Color-Tema $color
    $sp = New-Object Windows.Controls.StackPanel
    $ic = New-Object Windows.Controls.Border
    $ic.Width = 38; $ic.Height = 38; $ic.CornerRadius = 10; $ic.HorizontalAlignment = 'Left'
    $ic.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(46, $col.R, $col.G, $col.B))
    $g = New-Object Windows.Controls.TextBlock
    $g.Text = [string][char]$icono; $g.FontFamily = 'Segoe MDL2 Assets'; $g.FontSize = 17; $g.Foreground = (Pincel (Tema-Letra $color)); $g.HorizontalAlignment = 'Center'; $g.VerticalAlignment = 'Center'
    $ic.Child = $g
    $sp.Children.Add($ic) | Out-Null
    $t = Nuevo-Texto $nombre 14.5 '#FFFFFF' $true
    $t.Margin = '0,12,0,0'
    $sp.Children.Add($t) | Out-Null
    $d = New-Object Windows.Controls.TextBlock
    $tx = (Con-Enie $texto)
    if ($tx) { $tx = $tx.Substring(0, 1).ToUpper() + $tx.Substring(1) }
    $d.Text = $tx; $d.TextWrapping = 'Wrap'; $d.FontSize = 12.5; $d.LineHeight = 18; $d.Foreground = (Pincel '#9AA0A6'); $d.Margin = '0,4,0,0'
    $sp.Children.Add($d) | Out-Null
    $c.Child = $sp
    $c.Add_MouseLeftButtonUp({ param($sd, $e) $e.Handled = $true; Ir-A $sd.Tag.Ir })
    return $c
}
$tAcc = Nuevo-Texto 'Elegi por donde empezar' 16 '#FFFFFF' $true
$tAcc.Margin = '0,0,0,12'
$spI.Children.Add($tAcc) | Out-Null
$gAcc = Nueva-Grilla 4 230
$gAcc.Margin = '0,0,0,14'
$gAcc.Children.Add((Inicio-Acceso 'Perfiles' 0xE77B '#60A5FA' 'Perfiles' 'combos listos, de Seguro a Full Optimizado, que se aplican con un toque.')) | Out-Null
$gAcc.Children.Add((Inicio-Acceso 'Debloat' 0xE72E '#81C995' 'Debloat y privacidad' 'publicidad, telemetria, IA de Windows, apps basura y apps de inicio que no hacen falta.')) | Out-Null
$gAcc.Children.Add((Inicio-Acceso 'Gaming' 0xE7FC '#60A5FA' 'Zona gamer' 'mouse, prioridad y afinidad para tus juegos, energia, red, DNS y mas.')) | Out-Null
$gAcc.Children.Add((Inicio-Acceso 'Limpieza' 0xE74D '#60A5FA' 'Limpiar cache' 'temporales, cache de Windows Update, shaders y otras cosas que ocupan espacio.')) | Out-Null
$gAcc.Children.Add((Inicio-Acceso 'Herr' 0xE90F '#E5B567' 'Herramientas' 'drivers recomendados, actualizar Windows, entrar sin contrasena y mas.')) | Out-Null
$gAcc.Children.Add((Inicio-Acceso 'Apps' 0xE7B8 '#60A5FA' 'Apps recomendadas' 'programas gratis para revisar, cuidar y limpiar tu PC.')) | Out-Null
$gAcc.Children.Add((Inicio-Acceso 'Adicional' 0xE713 '#60A5FA' 'Configs recomendadas' 'configs de juegos y apps que subo a GitHub, con sus instrucciones.')) | Out-Null
$spI.Children.Add($gAcc) | Out-Null

# Novedades: los cambios de la ultima version, sacados de CHANGELOG.md.
# El changelog esta en espanol y se muestra tal cual (no pasa por la traduccion).
$UrlChangelog = 'https://github.com/011Xuca/brio/blob/main/CHANGELOG.md'
# Tope de caracteres de texto de la version que se muestra en el inicio (lo que pase se corta y se enlaza a GitHub)
$NovedadesTope = 2000
function Leer-Novedades {
    $fc = Join-Path $Root 'CHANGELOG.md'; $urlC = $UrlChangelog
    $ver = ''
    try { $ver = ((([IO.File]::ReadAllText($VersionLocal) -replace '^\uFEFF', '') -split "`r?`n")[0].Trim()) -replace '^[vV]', '' } catch { }
    # En otro idioma: el CHANGELOG traducido de lang\<idioma> (si tiene esta version); si no, el de siempre
    $ft = Join-Path (Join-Path $LangDir $script:Idioma) 'CHANGELOG.md'
    if (($script:Idioma -ne 'es-mx') -and $ver -and (Test-Path -LiteralPath $ft) -and ([IO.File]::ReadAllText($ft) -match ('(?m)^##\s+[vV]?' + [regex]::Escape($ver) + '\s*$'))) { $fc = $ft; $urlC = $UrlChangelog -replace 'CHANGELOG\.md$', ('lang/' + $script:Idioma + '/CHANGELOG.md') }
    if ((-not $ver) -or (-not (Test-Path -LiteralPath $fc))) { return $null }
    # Se muestra SOLO la ultima version (la primera seccion "## v..." con sus "###"). Si pasa del tope, se corta en el ultimo limite de
    # linea o de vineta que entra (nunca a mitad de una vineta ni de una palabra) y se avisa; siempre queda al menos una vineta entera.
    $todas = [IO.File]::ReadAllLines($fc, [Text.Encoding]::UTF8)
    $sec = New-Object Collections.ArrayList
    $dentro = $false
    foreach ($ln in $todas) {
        if ($ln -match '^##\s') { if ($dentro) { break }; $dentro = $true }
        if ($dentro -and $ln.Trim()) { [void]$sec.Add($ln.TrimEnd()) }
    }
    if ($sec.Count -eq 0) { return $null }
    $lineas = New-Object Collections.ArrayList
    $cont = 0; $hayVineta = $false; $parcial = $false
    foreach ($l in $sec) {
        $esVineta = ($l -notmatch '^#{2,3}\s')
        if ((($cont + $l.Length + 1) -gt $NovedadesTope) -and $hayVineta) { $parcial = $true; break }
        [void]$lineas.Add($l); $cont += ($l.Length + 1)
        if ($esVineta) { $hayVineta = $true }
    }
    # Un titulo de seccion ("### Nuevo") sin vinetas debajo no se deja colgado al final
    while (($lineas.Count -gt 1) -and ($lineas[$lineas.Count - 1] -match '^#{3}\s')) { $lineas.RemoveAt($lineas.Count - 1) }
    return @{ Version = $ver; Lineas = $lineas; Parcial = $parcial; Url = $urlC; Largo = $cont }
}

# Texto con las **negritas** del Markdown (sin traducir)
function Texto-Md([string]$t, [double]$tam, [string]$color) {
    $tb = New-Object Windows.Controls.TextBlock
    $tb.TextWrapping = 'Wrap'; $tb.FontSize = $tam; $tb.Foreground = (Pincel $color); $tb.LineHeight = 19
    $partes = [regex]::Split(($t -replace '`', ''), '\*\*')
    for ($k = 0; $k -lt $partes.Count; $k++) {
        if (-not $partes[$k]) { continue }
        $ru = New-Object Windows.Documents.Run($partes[$k])
        if ($k % 2 -eq 1) { $ru.FontWeight = 'SemiBold'; $ru.Foreground = (Pincel '#FFFFFF') }
        $tb.Inlines.Add($ru)
    }
    return $tb
}

$novedades = Leer-Novedades
$cajaNov = $null
if ($novedades) {
    $spNov = New-Object Windows.Controls.StackPanel
    foreach ($ln in $novedades.Lineas) {
        if ($ln -match '^##\s+(.+)$') {
            # Titulo de version, en negrita
            $tVer = Nuevo-Texto $Matches[1].Trim() 15 '#FFFFFF' $true
            $tVer.Margin = $(if ($spNov.Children.Count -gt 0) { '0,18,0,4' } else { '0,0,0,4' })
            $spNov.Children.Add($tVer) | Out-Null
        } elseif ($ln -match '^###\s+(.+)$') {
            # "Nuevo" en verde y "Cambios" en celeste
            $subNov = $Matches[1].Trim()
            $tSub = Nuevo-Texto $subNov 13 $(if ($subNov -match '(?i)nuevo') { '#81C995' } else { '#60A5FA' }) $true
            $tSub.Margin = $(if ($spNov.Children.Count -gt 0) { '0,10,0,2' } else { '0,0,0,2' })
            $spNov.Children.Add($tSub) | Out-Null
        } elseif ($ln -match '^(\s*)[-*]\s+(.+)$') {
            $gNov = New-Object Windows.Controls.Grid
            $gNov.Margin = $(if ($Matches[1].Length -gt 0) { '20,3,0,0' } else { '0,3,0,0' })
            $cNov0 = New-Object Windows.Controls.ColumnDefinition; $cNov0.Width = 'Auto'
            $gNov.ColumnDefinitions.Add($cNov0); $gNov.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
            $punto = New-Object Windows.Controls.TextBlock
            $punto.Text = [string][char]0x2022; $punto.FontSize = 13; $punto.Foreground = (Pincel '#7D8590'); $punto.Margin = '2,0,10,0'
            $gNov.Children.Add($punto) | Out-Null
            $tNov = Texto-Md $Matches[2] 12.5 '#C3C8D0'
            [Windows.Controls.Grid]::SetColumn($tNov, 1)
            $gNov.Children.Add($tNov) | Out-Null
            $spNov.Children.Add($gNov) | Out-Null
        } else {
            $tNov = Texto-Md $ln.Trim() 12.5 '#C3C8D0'
            $tNov.Margin = '0,0,0,4'
            $spNov.Children.Add($tNov) | Out-Null
        }
    }
    $resto = Nuevo-Texto $(if ($novedades.Parcial) { 'El resto de esta version y el historial completo estan en GitHub.' } else { 'Las versiones anteriores estan en GitHub.' }) 12.5 '#7D8590' $false
    $resto.Margin = '0,14,0,0'
    $spNov.Children.Add($resto) | Out-Null
    $verTodo = Nuevo-Texto 'Ver todos los cambios en GitHub' 12.5 '#60A5FA' $true
    $verTodo.Margin = '0,4,0,0'; $verTodo.Cursor = [Windows.Input.Cursors]::Hand; $verTodo.TextDecorations = [Windows.TextDecorations]::Underline
    $verTodo.Add_MouseLeftButtonDown({ param($sd, $e) $e.Handled = $true; Abrir-Normal $novedades.Url })
    $spNov.Children.Add($verTodo) | Out-Null
    $cajaNov = Inicio-Caja ('Novedades de la version ' + $novedades.Version) $spNov
}

# Como se usa y Antes de empezar, uno al lado del otro
$pasos = New-Object Windows.Controls.StackPanel
$pasos.Children.Add((Inicio-Fila '1' $false '#60A5FA' 'Elegi una seccion en la barra de la izquierda.' 'Si no sabes por donde empezar, anda a Perfiles.')) | Out-Null
$pasos.Children.Add((Inicio-Fila '2' $false '#60A5FA' 'Marca lo que quieras.' 'Toca el interruptor o cualquier parte de la opcion. Lo que marques en Debloat y en Gaming se junta.')) | Out-Null
$pasos.Children.Add((Inicio-Fila '3' $false '#81C995' 'Toca Aplicar.' 'Antes te ofrece crear un punto de restauracion. Casi todo se deshace despues con Restablecer.')) | Out-Null
$ojo = New-Object Windows.Controls.StackPanel
$ojo.Children.Add((Inicio-Fila $Aviso $false '#E5B567' 'Las opciones con la etiqueta "Puede dar problemas" pueden fallar en algunas PCs.' 'Toca "Ver detalles" y te dice por que.')) | Out-Null
$ojo.Children.Add((Inicio-Fila ([string][char]0xE896) $true $ColorDrv 'Las opciones con "Necesita drivers" usan drivers que quizas no tengas.' 'Si te faltan, la app te avisa y te lleva a Herramientas a buscarlos.')) | Out-Null
$ojo.Children.Add((Inicio-Fila ([string][char]0xE838) $true '#9AA0A6' 'Todo lo que se cambia queda anotado.' 'Lo ves con "Abrir carpeta de logs", abajo a la izquierda.')) | Out-Null
$gUso = Nueva-Grilla 2 380
$cUso = Inicio-Caja 'Como se usa' $pasos; $cUso.Margin = '0,0,10,10'
$cOjo = Inicio-Caja 'Antes de empezar' $ojo; $cOjo.Margin = '0,0,10,10'
$gUso.Children.Add($cUso) | Out-Null
$gUso.Children.Add($cOjo) | Out-Null
$spI.Children.Add($gUso) | Out-Null
if ($cajaNov) { $cajaNov.Margin = '0,0,10,10'; $spI.Children.Add($cajaNov) | Out-Null }
$Paginas.Inicio = $spI

# Corre aparte para que la ventana no se trabe: 'lista' lee los repos y 'bajar' descarga uno al escritorio
$CodigoCfg = @'
param($sync)
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
function Pedir([string]$url, [int]$espera) {
    $rq = [Net.HttpWebRequest]::Create($url)
    $rq.Timeout = $espera; $rq.ReadWriteTimeout = $espera; $rq.UserAgent = 'Brio'
    return $rq.GetResponse()
}
function Pedir-Texto([string]$url, [int]$espera) {
    $rs = Pedir $url $espera
    try { $sr = New-Object IO.StreamReader($rs.GetResponseStream(), [Text.Encoding]::UTF8); return $sr.ReadToEnd() } finally { $rs.Close() }
}
# Codigo de error segun el tipo de falla de red, para saber que paso sin adivinar.
# PowerShell envuelve el error de .NET ("Excepcion al llamar a GetResponse..."): se busca el WebException de adentro.
function Codigo-Error($ex) {
    $w = $ex
    while ($w -and (-not ($w -is [Net.WebException]))) { $w = $w.InnerException }
    if (-not $w) { return 'CFG-OTRO' }
    switch ($w.Status.ToString()) {
        'ProtocolError' {
            $h = 0; try { $h = [int]$w.Response.StatusCode } catch { }
            $quedan = $null; $reint = $null
            try { $quedan = $w.Response.Headers['X-RateLimit-Remaining']; $reint = $w.Response.Headers['Retry-After'] } catch { }
            # GitHub deja pedir la lista 60 veces por hora por conexion (sin cuenta): con la conexion compartida se gasta rapido
            if ((($h -eq 403) -or ($h -eq 429)) -and (($quedan -eq '0') -or $reint)) { return 'CFG-LIMITE' }
            return ('CFG-HTTP' + $h)
        }
        'Timeout' { return 'CFG-TIMEOUT' }
        'NameResolutionFailure' { return 'CFG-DNS' }
        'ConnectFailure' { return 'CFG-CONEXION' }
        'TrustFailure' { return 'CFG-TLS' }
        'SecureChannelFailure' { return 'CFG-TLS' }
        'ProxyNameResolutionFailure' { return 'CFG-PROXY' }
    }
    return 'CFG-RED'
}
function Mensaje-Error($ex) {
    $w = $ex
    while ($w -and (-not ($w -is [Net.WebException]))) { $w = $w.InnerException }
    if ($w) { return $w.Message }
    return $ex.Message
}
$PatronCfg = '^[A-Za-z0-9]+(-[A-Za-z0-9]+)*-[Cc][Oo][Nn][Ff][Ii][Gg]$'
function Nueva-Cfg([string]$n, [string]$desc, [string]$rama) {
    $partes = foreach ($p in ($n -split '-')) { $p.Substring(0, 1).ToUpper() + $p.Substring(1) }
    return @{ Repo = $n; Nombre = ($partes -join ' '); Desc = $desc; Rama = $rama }
}
try {
    if ($sync.Modo -eq 'lista') {
        $lista = New-Object Collections.ArrayList
        $fallo = $null
        # 1) La API de GitHub (trae la rama de cada repo)
        try {
            $json = Pedir-Texto ('https://api.github.com/users/' + $sync.Usuario + '/repos?per_page=100&nc=' + [DateTime]::UtcNow.Ticks) 8000
            foreach ($r in (ConvertFrom-Json $json)) {
                $n = [string]$r.name
                if ($r.fork -or ($n -notmatch $PatronCfg)) { continue }
                [void]$lista.Add((Nueva-Cfg $n ([string]$r.description) $(if ($r.default_branch) { [string]$r.default_branch } else { '' })))
            }
        } catch { $fallo = $_.Exception }
        # 2) Si la API no deja (limite por hora, bloqueo): la pagina publica de tus repos, que no tiene ese limite
        if ($fallo) {
            try {
                $html = Pedir-Texto ('https://github.com/' + $sync.Usuario + '?tab=repositories&type=source&q=config') 12000
                $vistos = @{}
                foreach ($trozo in ($html -split '(?i)<li\b')) {
                    $m = [regex]::Match($trozo, '(?i)href="/' + [regex]::Escape($sync.Usuario) + '/([^"/?#]+)"[^>]*itemprop="name codeRepository"')
                    if (-not $m.Success) { continue }
                    $n = [Net.WebUtility]::HtmlDecode($m.Groups[1].Value)
                    if (($n -notmatch $PatronCfg) -or $vistos.ContainsKey($n)) { continue }
                    $vistos[$n] = $true
                    $d = [regex]::Match($trozo, '(?is)itemprop="description"[^>]*>(.*?)</p>')
                    $desc = $(if ($d.Success) { ([Net.WebUtility]::HtmlDecode(($d.Groups[1].Value -replace '<[^>]+>', '')) -replace '\s+', ' ').Trim() } else { '' })
                    # Sin la rama: se baja la rama principal del repo (HEAD)
                    [void]$lista.Add((Nueva-Cfg $n $desc ''))
                }
                # La pagina cambio y no se encontro ningun repo: mejor el error de la API que una lista vacia
                if ($lista.Count -eq 0) { throw $fallo }
                $sync.Nota = ((Codigo-Error $fallo) + ': ' + (Mensaje-Error $fallo) + ' (se uso la pagina de GitHub)')
                $fallo = $null
            } catch { if (-not $fallo) { $fallo = $_.Exception } }
        }
        if ($fallo) {
            # 3) Sin GitHub: la ultima lista que se pudo leer, si hay
            $previa = $null
            try { if ($sync.Cache -and [IO.File]::Exists($sync.Cache)) { $previa = @((ConvertFrom-Json ([IO.File]::ReadAllText($sync.Cache, [Text.Encoding]::UTF8))) | ForEach-Object { $_ }) } } catch { }
            if ($previa.Count -gt 0) {
                foreach ($c in $previa) { if ([string]$c.Repo -match $PatronCfg) { [void]$lista.Add((Nueva-Cfg ([string]$c.Repo) ([string]$c.Desc) ([string]$c.Rama))) } }
                $sync.Nota = ((Codigo-Error $fallo) + ': ' + (Mensaje-Error $fallo) + ' (se mostro la ultima lista guardada)')
                $sync.DeCache = $true
            } else { throw $fallo }
        } elseif ($sync.Cache) {
            try {
                $dc = Split-Path -Parent $sync.Cache
                if (-not [IO.Directory]::Exists($dc)) { [void][IO.Directory]::CreateDirectory($dc) }
                [IO.File]::WriteAllText($sync.Cache, (ConvertTo-Json @($lista | ForEach-Object { [pscustomobject]$_ }) -Compress), (New-Object Text.UTF8Encoding($false)))
            } catch { }
        }
        $sync.Lista = @($lista | Sort-Object { $_.Nombre })
    } else {
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('brio_cfg_' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($tmp)
        try {
            $zip = Join-Path $tmp 'repo.zip'
            # Sin rama conocida (la lista salio de la pagina de GitHub): HEAD es la rama principal del repo
            $rama = $(if ([string]$sync.Rama) { 'refs/heads/' + ((@([string]$sync.Rama -split '/') | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/') } else { 'HEAD' })
            $rs = Pedir ('https://github.com/' + $sync.Usuario + '/' + [uri]::EscapeDataString($sync.Repo) + '/archive/' + $rama + '.zip') 20000
            # Tope de 500 MB: una config nunca pesa tanto, asi no se llena el disco si algo sale mal
            $tope = 500MB
            try {
                $st = $rs.GetResponseStream(); $fs = [IO.File]::Create($zip)
                try {
                    $buf = New-Object byte[] 81920; $total = 0
                    while (($n = $st.Read($buf, 0, $buf.Length)) -gt 0) {
                        $total += $n
                        if ($total -gt $tope) { throw 'La config pesa demasiado.' }
                        $fs.Write($buf, 0, $n)
                    }
                } finally { $fs.Close() }
            } finally { $rs.Close() }
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $sale = Join-Path $tmp 'x'
            $za = [IO.Compression.ZipFile]::OpenRead($zip)
            try { $suma = 0; foreach ($en in $za.Entries) { $suma += $en.Length }; if ($suma -gt (2 * $tope)) { throw 'La config pesa demasiado.' } } finally { $za.Dispose() }
            [IO.Compression.ZipFile]::ExtractToDirectory($zip, $sale)
            # El zip de GitHub trae todo adentro de una carpeta "Repo-main"
            $dentro = @(Get-ChildItem -LiteralPath $sale -Force)
            $origen = $(if (($dentro.Count -eq 1) -and $dentro[0].PSIsContainer) { $dentro[0].FullName } else { $sale })
            # Si ya hay una carpeta con ese nombre no se pisa: se agrega (2), (3)...
            $dest = Join-Path $sync.Escritorio $sync.Nombre; $k = 2
            while (Test-Path -LiteralPath $dest) { $dest = Join-Path $sync.Escritorio ($sync.Nombre + ' (' + $k + ')'); $k++ }
            Copy-Item -LiteralPath $origen -Destination $dest -Recurse -Force
            $sync.Carpeta = $dest
        } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    }
} catch {
    $sync.Codigo = (Codigo-Error $_.Exception); $sync.Error = (Mensaje-Error $_.Exception)
}
$sync.Listo = $true
'@

$cfgTimer = New-Object Windows.Threading.DispatcherTimer
$cfgTimer.Interval = [TimeSpan]::FromMilliseconds(100)

function Cfg-Iniciar($sync) {
    $sync.Usuario = $CfgUsuario; $sync.Listo = $false; $sync.Error = $null; $sync.Nota = $null
    # Ultima lista que se pudo leer: se muestra si GitHub no contesta
    $sync.Cache = Join-Path $BrioDir 'configs.json'
    $ps = [powershell]::Create()
    [void]$ps.AddScript($CodigoCfg).AddArgument($sync)
    $script:CfgRun = @{ PS = $ps; Handle = $ps.BeginInvoke(); Sync = $sync }
    $bRecargar.IsEnabled = $false
    $cfgTimer.Start()
}

function Cfg-Limpiar {
    while ($spA.Children.Count -gt $script:CfgFijos) { $spA.Children.RemoveAt($spA.Children.Count - 1) }
}

# Cartel en el medio de la pagina (buscando, vacio o sin internet)
function Cfg-Mensaje([int]$icono, [string]$titulo, [string]$texto, [string]$color) {
    Cfg-Limpiar
    $card = Nueva-Caja
    $sp = New-Object Windows.Controls.StackPanel
    $sp.HorizontalAlignment = 'Center'; $sp.Margin = '0,18,0,18'
    $ic = New-Object Windows.Controls.TextBlock
    $ic.Text = [string][char]$icono; $ic.FontFamily = 'Segoe MDL2 Assets'; $ic.FontSize = 34; $ic.Foreground = (Pincel $color); $ic.HorizontalAlignment = 'Center'
    $sp.Children.Add($ic) | Out-Null
    $t1 = Nuevo-Texto $titulo 16 '#FFFFFF' $true
    $t1.HorizontalAlignment = 'Center'; $t1.TextAlignment = 'Center'; $t1.Margin = '0,10,0,0'
    $sp.Children.Add($t1) | Out-Null
    $t2 = Nuevo-Texto $texto 12.5 '#9AA0A6' $false
    $t2.HorizontalAlignment = 'Center'; $t2.TextAlignment = 'Center'; $t2.Margin = '0,4,0,0'; $t2.MaxWidth = 440
    $sp.Children.Add($t2) | Out-Null
    $card.Child = $sp
    $spA.Children.Add($card) | Out-Null
}

function Nueva-Config($c) {
    $card = Nueva-Caja
    # Borde celeste suave que se prende al pasar el mouse
    $col = Color-Tema($ColorAdic)
    $card.Tag.Color = $col; $card.Tag.Reposo = 50
    $card.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(50, $col.R, $col.G, $col.B))
    $g = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $g.ColumnDefinitions.Add($c0); $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $badge = New-Object Windows.Controls.Border
    $badge.Width = 40; $badge.Height = 40; $badge.CornerRadius = 10; $badge.Background = (Pincel '#2E60A5FA'); $badge.VerticalAlignment = 'Top'; $badge.Margin = '0,2,14,0'
    $ic = New-Object Windows.Controls.TextBlock
    $ic.Text = [string][char]0xE713; $ic.FontFamily = 'Segoe MDL2 Assets'; $ic.FontSize = 18; $ic.Foreground = (Pincel $ColorAdic)
    $ic.HorizontalAlignment = 'Center'; $ic.VerticalAlignment = 'Center'
    $badge.Child = $ic
    $g.Children.Add($badge) | Out-Null
    $sp = New-Object Windows.Controls.StackPanel
    [Windows.Controls.Grid]::SetColumn($sp, 1)
    # El nombre y la descripcion se muestran tal cual estan en GitHub (sin traducir)
    $t1 = Nuevo-Texto '' 15 '#FFFFFF' $true; $t1.Text = $c.Nombre
    $sp.Children.Add($t1) | Out-Null
    if ($c.Desc) { $t2 = Nuevo-Texto '' 12.5 '#C3C8D0' $false; $t2.Text = $c.Desc }
    else { $t2 = Nuevo-Texto 'Sin descripcion.' 12.5 '#7D8590' $false }
    $t2.Margin = '0,4,0,0'; $t2.LineHeight = 19
    $sp.Children.Add($t2) | Out-Null
    $b = Nuevo-Boton 'Descargar en el escritorio' '#60A5FA'
    $b.HorizontalAlignment = 'Left'; $b.Tag = $c
    $b.Add_Click({ Bajar-Config $this })
    $sp.Children.Add($b) | Out-Null
    $g.Children.Add($sp) | Out-Null
    $card.Child = $g
    $card.Tag.Busca = Datos-Busqueda $c.Nombre '' $c.Desc
    return $card
}

function Cargar-Configs([bool]$animar) {
    if ($script:CfgRun) { return }
    $script:CfgCargadas = $true
    Cfg-Mensaje 0xE895 'Buscando configs...' 'Revisando lo que hay subido en GitHub.' $ColorAdic
    if ($animar -and ($script:Pagina -eq 'Adicional')) { Desplegar $spA }
    Cfg-Iniciar ([hashtable]::Synchronized(@{ Modo = 'lista' }))
}

# Circulito celeste del boton: siempre se ve (con 0 si no hay configs) y rebota cuando cambia el numero
function Poner-Insignia([int]$n) {
    if ($n -lt 0) { $n = 0 }
    $nuevo = ($ui.CfgInsigniaTxt.Text -ne [string]$n)
    $ui.CfgInsigniaTxt.Text = $(if ($n -gt 99) { '99+' } else { [string]$n })
    $ui.CfgInsignia.Visibility = 'Visible'
    if ($nuevo) {
        $rebote = New-Object Windows.Media.Animation.BackEase
        $rebote.EasingMode = 'EaseOut'; $rebote.Amplitude = 0.6
        foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
            $an = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(450)))
            $an.EasingFunction = $rebote
            $ui.CfgInsignia.RenderTransform.BeginAnimation($pr, $an)
        }
    }
}

# Circulitos de las demas paginas (mismo estilo que el de Configs). Se cuentan los items que la app cargo, nunca un numero fijo:
#   Perfiles: los perfiles. Debloat y Gaming: las opciones que podes usar en esta PC (no cuentan las que la app muestra en gris
#   como no compatibles: version de Windows, hardware que no tenes). Limpiar cache: las opciones
#   para marcar. Herramientas: las herramientas. Apps recomendadas: las apps. Inicio no tiene.
# Se llama al abrir y cada vez que se termina de leer Windows (ahi se sabe que no es compatible).
function Contar-Tarjetas($panel, [bool]$soloBuscables) {
    $n = 0
    foreach ($h in @($panel.Children)) {
        foreach ($x in @($(if ($h -is [Windows.Controls.Primitives.UniformGrid]) { $h.Children } else { $h }))) {
            if (($x -is [Windows.Controls.Border]) -and ($x.Tag -is [hashtable]) -and ((-not $soloBuscables) -or $x.Tag.ContainsKey('Busca'))) { $n++ }
        }
    }
    return $n
}
function Actualizar-Insignias {
    $c = [ordered]@{ Perfiles = @($Perfiles).Count }
    foreach ($p in 'Debloat', 'Gaming') {
        $c[$p] = @($Opciones[$p] | Where-Object { -not $script:NoDisp.ContainsKey($p + '|' + $_.Id) }).Count
    }
    $c.Limpieza = @($Casillas.Limpieza.Keys).Count
    $c.Herr = Contar-Tarjetas $Paginas.Herr $false
    $c.Apps = Contar-Tarjetas $Paginas.Apps $true
    foreach ($k in $c.Keys) {
        $b = $ui['Ins' + $k]; $t = $ui['Ins' + $k + 'Txt']
        if ((-not $b) -or (-not $t)) { continue }
        $n = [int]$c[$k]
        $t.Text = $(if ($n -gt 99) { '99+' } else { [string]$n })
        $b.Visibility = $(if ($n -gt 0) { 'Visible' } else { 'Collapsed' })
        $b.ToolTip = $null
        [Windows.Automation.AutomationProperties]::SetHelpText($Nav[$k], [string]::Format((Con-Enie '{0} opciones'), $n))
    }
}

function Mostrar-Configs($lista) {
    Cfg-Limpiar
    Poner-Insignia @($lista).Count
    if (@($lista).Count -eq 0) {
        Cfg-Mensaje 0xE8F1 'Vacio por ahora...' 'Todavia no subi ninguna config. Estoy armando las primeras: volve pronto que van a aparecer aca.' $ColorAdic
    } else {
        $gC = Nueva-Grilla 3 340
        foreach ($c in @($lista)) { $cc = Nueva-Config $c; $cc.Margin = '0,0,8,8'; $gC.Children.Add($cc) | Out-Null }
        $spA.Children.Add($gC) | Out-Null
    }
    # Si estabas buscando algo, se vuelve a filtrar con la lista nueva
    if (($script:Pagina -eq 'Adicional') -and $ui.Buscar.Text -and $script:BuscaTimer) { $script:BuscaTimer.Stop(); $script:BuscaTimer.Start() }
    if ($script:Pagina -eq 'Adicional') { Desplegar $spA }
}

function Bajar-Config($b) {
    if ($script:CfgRun) { Avisar 'Descargar config' 'Espera a que termine la descarga que esta en curso.'; return }
    $c = $b.Tag
    $script:CfgBoton = $b
    $b.IsEnabled = $false; $b.Content = (Con-Enie 'Descargando...')
    Cfg-Iniciar ([hashtable]::Synchronized(@{ Modo = 'bajar'; Repo = $c.Repo; Rama = $c.Rama; Nombre = $c.Nombre; Escritorio = [Environment]::GetFolderPath('Desktop') }))
}

$cfgTimer.Add_Tick({
    $u = $script:CfgRun
    if (-not $u) { $cfgTimer.Stop(); return }
    if (-not $u.Handle.IsCompleted) { return }
    $cfgTimer.Stop()
    $s = $u.Sync
    try { $u.PS.EndInvoke($u.Handle) | Out-Null } catch { if (-not $s.Error) { $s.Error = $_.Exception.Message } }
    try { $u.PS.Dispose() } catch { }
    $script:CfgRun = $null
    $bRecargar.IsEnabled = $true
    if ($s.Error -or $s.Nota) {
        # Queda en logs\app_errores.txt con el codigo, para poder pedirselo a quien tenga el problema.
        # Nota = la API de GitHub fallo pero la lista salio igual (de la pagina de GitHub o de la ultima guardada)
        try {
            $d = Join-Path $Scripts 'logs'
            if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
            Add-Content -LiteralPath (Join-Path $d 'app_errores.txt') -Value ('[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] configs (' + $s.Modo + ') ' + $(if ($s.Error) { $s.Codigo + ': ' + $s.Error } else { $s.Nota })) -Encoding UTF8
        } catch { }
    }
    if ($s.Modo -eq 'lista') {
        if ($s.Error) {
            # Si fallo, al volver a entrar a la pagina se prueba de nuevo
            $script:CfgCargadas = $false
            $qhacer = $(if ($s.Codigo -eq 'CFG-LIMITE') { 'GitHub limita cuantas veces por hora se puede pedir la lista desde tu conexion. Proba de nuevo en un rato.' } else { 'Revisa tu internet y toca Recargar.' })
            Cfg-Mensaje 0xE783 'No se pudo conectar con GitHub' ($qhacer + "`n`n" + 'Codigo de error: ' + $s.Codigo + "`n" + $s.Error + "`n" + 'Quedo anotado en la carpeta de logs (app_errores.txt).') '#F28B82'
            if ($script:Pagina -eq 'Adicional') { Desplegar $spA }
        } else {
            # La ultima lista guardada: al volver a entrar a la pagina se prueba GitHub de nuevo
            if ($s.DeCache) { $script:CfgCargadas = $false }
            Mostrar-Configs $s.Lista
        }
        return
    }
    $b = $script:CfgBoton; $script:CfgBoton = $null
    if ($b) { $b.IsEnabled = $true; $b.Content = (Con-Enie 'Descargar en el escritorio') }
    if ($s.Error -or (-not $s.Carpeta)) { Avisar 'No se pudo descargar' ('No se pudo bajar la config. Revisa tu internet y proba de nuevo.' + "`n`n" + 'Codigo de error: ' + $s.Codigo + "`n" + $s.Error + "`n" + 'Quedo anotado en la carpeta de logs (app_errores.txt).'); return }
    Avisar 'Config descargada' ('Se guardo en tu escritorio, en esta carpeta:' + "`n`n" + (Split-Path $s.Carpeta -Leaf) + "`n`n" + 'Adentro estan los archivos y las instrucciones para usarla.')
    # Al tocar OK se abre la carpeta de la config (las instrucciones estan adentro)
    try { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $s.Carpeta + '"') } catch { }
})


function Actualizar-Version {
    $bld = 0
    try { $bld = [int](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'CurrentBuildNumber') } catch { }
    # DisplayVersion dice la version tal cual (ej. 26H2); se usa ademas de la build por si la 26H2 no cambia de build
    $dv = 0
    $mv = [regex]::Match([string](Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion'), '^(\d\d)H([12])$')
    if ($mv.Success) { $dv = [int]$mv.Groups[1].Value * 10 + [int]$mv.Groups[2].Value }
    if (($bld -ge 26300) -or ($dv -ge 262)) {
        $script:BtnVer.Content = (Con-Enie 'Ya tenes la 26H2'); $script:BtnVer.IsEnabled = $false
        $script:VerTexto.Text = (Con-Enie ('Ya tenes la 26H2 o una build mas nueva (build ' + $bld + ').'))
    } elseif ($bld -ge 26100) {
        $script:BtnVer.Content = (Con-Enie 'Actualizar a 26H2'); $script:BtnVer.IsEnabled = $true
        $script:VerTexto.Text = (Con-Enie ('Tu build es ' + $bld + ' (24H2 o 25H2): la 26H2 te llega por Windows Update con un reinicio corto.'))
    } else {
        $script:BtnVer.Content = (Con-Enie 'Actualizar a 25H2'); $script:BtnVer.IsEnabled = $true
        $script:VerTexto.Text = (Con-Enie ('Tu build es ' + $bld + ': primero pasas a la 25H2 desde el ISO oficial; despues la 26H2 te llega por Windows Update.'))
    }
}


Actualizar-Version


# Herramientas: "Borrar una cuenta" sin otra cuenta para borrar, o "Quitar la contrasena" si ya entras sin contrasena, no tienen sentido
function Clave-Vacia([string]$u) {
    # Igual que Test-Blank del debloat: LogonUser con contrasena vacia (1327 = vacia pero la politica no deja usarla)
    if (-not ('XucaWin.Lg' -as [type])) {
        try { Add-Type -Namespace XucaWin -Name Lg -MemberDefinition '[DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern bool LogonUser(string u, string d, string p, int t, int pr, out IntPtr tok); [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);' } catch { return $false }
    }
    $tok = [IntPtr]::Zero
    if ([XucaWin.Lg]::LogonUser($u, '.', '', 2, 0, [ref]$tok)) { [void][XucaWin.Lg]::CloseHandle($tok); return $true }
    return ([Runtime.InteropServices.Marshal]::GetLastWin32Error() -eq 1327)
}
function Actualizar-Cuentas([bool]$denuevo = $false) {
    $cuentas = 2; $vinc = 0; $esMs = $false; $yo = $null
    try {
        # Las cuentas internas de Windows (Administrador, Invitado, DefaultAccount, WDAGUtilityAccount) no cuentan
        $lus = @(Get-LocalUser -ErrorAction Stop)
        $cuentas = @($lus | Where-Object { $_.Enabled -and ([string]$_.SID -notmatch '-(500|501|503|504)$') }).Count
        $yo = @($lus | Where-Object { $_.Name -eq $env:USERNAME })[0]
        $esMs = ($yo -and ([string]$yo.PrincipalSource -eq 'MicrosoftAccount'))
    } catch { }
    # Cuentas de Microsoft vinculadas (sin contar la tuya, si entras con una): esas tambien se pueden borrar
    $vinc = @(Get-ChildItem 'HKCU:\Software\Microsoft\IdentityCRL\StoredIdentities' -ErrorAction SilentlyContinue).Count - $(if ($esMs) { 1 } else { 0 })
    $sola = ($cuentas -le 1) -and ($vinc -le 0)
    $bAcc.IsEnabled = (-not $sola)
    $bAcc.Content = (Con-Enie $(if ($sola) { 'Tenes una sola cuenta' } else { 'Elegir cuenta para borrar' }))
    # La contrasena se prueba una vez por sesion (y despues de usar una herramienta): cada intento fallido cuenta para el bloqueo de Windows
    if ($denuevo -or ($null -eq $script:SinClave)) {
        $script:SinClave = $false
        if ($yo -and ([string]$yo.PrincipalSource -eq 'Local')) { $script:SinClave = Clave-Vacia $env:USERNAME }
    }
    # Un solo boton segun como estes: con contrasena, para quitarla; sin contrasena, para volver a ponerla
    $bSin.Visibility = $(if ($script:SinClave) { 'Collapsed' } else { 'Visible' })
    $bCon.Visibility = $(if ($script:SinClave) { 'Visible' } else { 'Collapsed' })
    try { Actualizar-CuentaLocal } catch { }
}


# --- Pagina de perfiles ---
# Opciones que hasta v1.0.12 eran una sola casilla y en v1.0.13 se dividieron: 'Pagina|id original' -> ids nuevos.
# El id original quedo para la parte principal. Todo perfil que tiene la original tiene tambien las nuevas, asi cada perfil
# aplica exactamente lo mismo que antes (lo revisa tests\Verificar-Opciones.ps1).
# Salvo a proposito: desde v1.0.15 (Perfiles mas seguros) Seguro, Optimizado, RAM liviana y Debloat - Notebook muestran las
# extensiones (ext) pero no los archivos ocultos (hid), para que nadie borre por error algo que Windows esconde. No sumar hid ahi.
$Divididas = [ordered]@{
    'Debloat|pv'   = @('pvu', 'pvs', 'pve', 'pvm')
    'Debloat|ad'   = @('bng')
    'Debloat|fx'   = @('trn')
    'Debloat|wg'   = @('tvb')
    'Debloat|cdp'  = @('clh')
    'Debloat|rap'  = @('sud')
    'Debloat|leg'  = @('apl', 'wer')
    'Debloat|ia'   = @('iap', 'iao')
    'Gaming|ext'   = @('hid')
}
$Perfiles = @(
    [pscustomobject]@{
        Id = 'seguro'; Nombre = 'Seguro (Debloat basico)'; Color = '#60A5FA'
        Hace = 'saca publicidad, sugerencias, Bing, telemetria, rastreo y Widgets, apaga la IA de Windows, borra las apps basura y apaga servicios que casi nadie usa; suma ajustes comodos sin riesgo (sin carteles de Teclas especiales, sin bajar el volumen en llamadas, Modo Juego, submenus sin retraso y las extensiones de los archivos a la vista).'
        Ideal = 'cualquier PC, incluso la de alguien que no sabe de esto.'
        NoToca = 'la seguridad, el procesador, los drivers ni tus programas: solo borra lo que viene de fabrica (WhatsApp, Xbox y la Store quedan).'
        Adv = 'borrar las apps basura no tiene restablecimiento: si queres alguna, la reinstalas desde la Store. Antes de aplicar te pregunta que usas (OneDrive, apps, Copilot, ubicacion) y eso lo deja como esta.'
        D = @('rc', 'et', 'apps', 'tel', 'wg', 'tvb', 'do', 'ad', 'bng', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'tp', 'eb', 'ia', 'iap', 'iao', 'sv', 'db')
        G = @('tk', 'du', 'gm', 'ext', 'md')
    },
    [pscustomobject]@{
        Id = 'opt'; Nombre = 'Optimizado'; Color = '#60A5FA'
        Hace = 'todo lo de Seguro, y ademas deja Windows mas liviano: apaga la hibernacion (solo en PCs de escritorio con SSD), los efectos visuales y las transparencias, los sonidos, las apps basura de inicio, las tareas de diagnostico, el Asistente de compatibilidad, el Sensor de almacenamiento y la grabacion de juegos en segundo plano, saca la espera de los programas de inicio, acelera el apagado y quita los ajustes forzados del reloj que dejan guias viejas.'
        Ideal = 'cualquier PC que queres que ande mas rapida y liviana, sin tocar la seguridad ni los ajustes de juego.'
        NoToca = 'el antivirus, BitLocker, la integridad de memoria ni VBS, los drivers de Windows Update, ni los ajustes de juego competitivo (mouse, procesador, plan de energia, temporizador y red).'
        Adv = 'borrar las apps basura no tiene restablecimiento: si queres alguna, la reinstalas desde la Store. Antes de aplicar te pregunta que usas (OneDrive, apps, Copilot, ubicacion, programas al prender la PC) y eso lo deja como esta.'
        D = @('rc', 'et', 'apps', 'tel', 'wg', 'tvb', 'do', 'ad', 'bng', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'tp', 'eb', 'ia', 'iap', 'iao', 'sv', 'db', 'hib', 'fx', 'trn', 'sch', 'ini', 'tsk', 'fsb', 'upd', 'sud', 'rap')
        G = @('tk', 'du', 'gm', 'ext', 'md', 'pca', 'stg', 'dvr', 'bcd')
    },
    [pscustomobject]@{
        Id = 'comp'; Nombre = 'Competitivo'; Color = '#60A5FA'
        Hace = 'lo que mas FPS y menos latencia da sin tocar la seguridad: mouse sin aceleracion, prioridad de red para tus juegos, la afinidad de CPU (sola si en tu procesador el cambio es grande; si no, te pregunta), juegos en ventana y pantalla completa con el modo moderno, temporizador al minimo, el procesador a maxima velocidad con la PC enchufada (Modo Nitro), sin ajustes forzados del reloj, sin ahorro de energia en USB, PCIe, la placa de red ni el WiFi, sin moderacion de interrupciones en la red, paquetes de red sin espera (Nagle), DNS mas rapido, Windows Update sin comerse tu internet ni repartir actualizaciones, efectos visuales en rendimiento, sin grabacion de juegos ni Game Bar, sin precarga de programas (con 16 GB y SSD), sin apps ni tareas de mantenimiento en segundo plano, sin notificaciones en partida y sin programas de mas al arrancar (el icono de Defender incluido). El antivirus sigue protegiendo igual, pero sus analisis usan menos CPU. No incluye lo que puede molestar al stream (prioridad alta, limpieza de RAM, GPU por hardware); si haces stream con OBS o TikTok LIVE Studio, usa NVENC o AMF. Antes de aplicar te pregunta que queres conservar (tu velocidad del mouse, tu DNS, los avisos, los programas al prender la PC y el Modo Nitro) y antes de borrar la Game Bar.'
        Ideal = 'jugar competitivo (Valorant, CS2, Fortnite, Warzone, Marvel Rivals, LoL y Deadlock) con la PC protegida. Los antitrampas de esos juegos siguen andando.'
        NoToca = 'BitLocker, la integridad de memoria ni VBS (Riot Vanguard y otros antitrampas pueden pedirlas prendidas), ni el plan de energia (nada de Alto rendimiento ni Baja latencia); tampoco apaga el antivirus ni borra apps.'
        Adv = 'el Modo Nitro deja el procesador siempre a maxima velocidad con la PC enchufada: sube la temperatura y el ruido de los ventiladores, incluso sin jugar. Si preferis el procesador fresco o le hiciste undervolt u overclock, marcalo en la pregunta antes de aplicar. En los Ryzen X3D de dos bloques se saltea solo. El plan Alto rendimiento y la Baja latencia no estan incluidos a proposito: suben mucho la temperatura, incluso en reposo. Con las tareas de mantenimiento apagadas puede no llegarte Windows 11 26H2: restablecelas antes de actualizar.'
        D = @('fx', 'trn', 'ini', 'do', 'apps', 'tsk')
        G = @('ms', 'tk', 'du', 'pj', 'afi', 'cpu', 'gm', 'xb', 'notif', 'pca', 'tr', 'sm', 'dns', 'wub', 'md', 'nag', 'qos', 'fso', 'pe', 'usb', 'nic', 'nim', 'wro', 'wps', 'bcd', 'avl')
    },
    [pscustomobject]@{
        Id = 'ramlow'; Nombre = 'RAM liviana'; Color = '#60A5FA'
        Hace = 'baja el uso de RAM de Windows sin tocar la seguridad: saca publicidad, telemetria, rastreo, Widgets y la IA de Windows, borra las apps basura, apaga las apps basura de inicio, las apps en segundo plano, los efectos visuales, la grabacion de juegos en segundo plano, el inicio rapido de Office y servicios que casi nadie usa (Billetera, NFC, zona wifi movil, control parental, diagnostico y mas), deja prendida la compresion de memoria y junta los servicios de Windows en menos procesos.'
        Ideal = 'una PC con poca RAM (4 a 8 GB) que queres que arranque con el menor consumo posible, sin perder el antivirus.'
        NoToca = 'el antivirus, BitLocker, la integridad de memoria ni VBS, ni los ajustes de juego competitivo. Tampoco apaga los servicios de Xbox ni Gaming Services: Game Pass y Minecraft siguen andando.'
        Adv = 'la zona wifi movil deja de andar y Windows deja de buscar problemas solo. Borrar las apps basura no tiene restablecimiento. Juntar los servicios se aplica al reiniciar. En reposo ronda los 2,5 a 3 GB: bajar de ahi solo se logra con una imagen de Windows recortada.'
        Estima = '2,5 a 3,5 GB de RAM y 0 a 2 % de CPU, sin nada abierto en Windows 11 (estimado, no medido; depende del hardware y los drivers).'
        D = @('rc', 'et', 'apps', 'tel', 'wg', 'tvb', 'do', 'ad', 'bng', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'tp', 'eb', 'ia', 'iap', 'iao', 'sv', 'rsv', 'svh', 'mc', 'ofb', 'db', 'fx', 'trn', 'sch', 'ini', 'tsk', 'cdp', 'clh', 'fsb', 'rap', 'sud', 'upd')
        G = @('tk', 'du', 'gm', 'ext', 'md', 'pca', 'stg', 'dvr')
        # "Diagnostico en manual" (dia) paso a ser un servicio de "Servicios del Sistema": el perfil lo sigue apagando
        Rsv = @('dia')
    },
    [pscustomobject]@{
        Id = 'tiny'; Nombre = 'RAM minima'; Color = '#60A5FA'
        Hace = 'lo mas cerca de un Windows recortado sin reinstalar: todo lo de RAM liviana y ademas apaga la hibernacion, Bluetooth, la impresion y el indice de busqueda, quita la Microsoft Store y los componentes viejos (Internet Explorer, WordPad, SMBv1, PowerShell 2), baja los servicios de usuario, de red local y de Xbox, LLMNR y NetBIOS, la grabacion de juegos y el NVIDIA extra, y desactiva la integridad de memoria y VBS. Tambien borra las caracteristicas de Windows que tenes apagadas, las copias de seguridad de las actualizaciones y los drivers viejos (sin vuelta atras: antes te pregunta). Windows Update y BitLocker no se tocan: no liberan RAM y la PC sigue recibiendo parches de seguridad.'
        Ideal = 'una PC vieja o con poca RAM que solo tiene que abrir uno o dos programas con el menor consumo posible, sabiendo lo que haces.'
        NoToca = 'Windows Update, BitLocker, el antivirus, los ajustes de juego competitivo, ni Edge ni Chrome. Crea un punto de restauracion antes de empezar.'
        Adv = 'quedas sin Store, sin Game Pass ni Minecraft, sin impresion y, si no lo usas, sin Bluetooth, y dejan de andar WSL, Docker y las maquinas virtuales. Si tenes Riot Vanguard, se borra: reinicia la PC antes de volver a instalarlo. Para pasar de ahi hace falta una ISO recortada (tiny11 o NTLite): desde una Windows instalada no se llega a 0,5 GB. Las caracteristicas, las copias de las actualizaciones y los drivers viejos no se pueden recuperar: si decis que no a los 3 carteles, se aplica todo lo demas sin eso.'
        Estima = 'alrededor de 3 GB de RAM en uso, sin nada abierto en Windows 11 (medido en una PC real; varia con el hardware y los drivers). Para bajar de ahi hace falta una ISO recortada (tiny11 o NTLite).'
        D = @('rc', 'et', 'apps', 'tel', 'wg', 'tvb', 'do', 'ad', 'bng', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'tp', 'eb', 'ia', 'iap', 'iao', 'sv', 'rsv', 'svh', 'mc', 'ofb', 'db', 'hib', 'fx', 'trn', 'sch', 'ini', 'tsk', 'cdp', 'clh', 'fsb', 'rap', 'sud', 'upd', 'rmin', 'nvx', 'nvt', 'thm', 'leg', 'apl', 'wer', 'bt', 'msx', 'old', 'usv', 'llm', 'xbs', 'dfe', 'rbs', 'drs')
        G = @('tk', 'du', 'gm', 'ext', 'hid', 'md', 'pca', 'stg', 'mi', 'vbs', 'wsr', 'dvr')
        # Opciones sueltas que pasaron a ser servicios de "Servicios del Sistema" (De en $Elegibles.rsv): el perfil los sigue apagando
        Rsv = @('rnet', 'rdp', 'dia')
    },
    [pscustomobject]@{
        Id = 'nbdeb'; Nombre = 'Debloat - Notebook'; Color = '#60A5FA'
        Hace = 'lo de Seguro (sin publicidad, Bing, telemetria, rastreo, Widgets, IA de Windows, apps basura ni servicios que casi nadie usa), y ademas apaga las apps basura de inicio, los efectos visuales y la grabacion de juegos en segundo plano, y prioriza la bateria cuando la notebook no esta enchufada.'
        Ideal = 'una notebook para estudiar, trabajar o usar todos los dias: la bateria dura mas y anda mas liviana.'
        NoToca = 'la seguridad, la hibernacion (la notebook la usa cuando se queda sin bateria), los drivers de Windows Update, tus programas ni el rendimiento enchufada.'
        Adv = 'borrar las apps basura no tiene restablecimiento: si queres alguna, la reinstalas desde la Store.'
        D = @('rc', 'et', 'apps', 'tel', 'wg', 'tvb', 'do', 'ad', 'bng', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'tp', 'eb', 'ia', 'iap', 'iao', 'sv', 'db', 'fx', 'trn', 'ini', 'tsk', 'upd')
        G = @('tk', 'du', 'gm', 'ext', 'md', 'nb', 'dvr')
    },
    [pscustomobject]@{
        Id = 'nbcomp'; Nombre = 'Competitivo - Notebook'; Color = '#60A5FA'
        Hace = 'lo de Competitivo que no gasta bateria ni calienta de mas: mouse sin aceleracion, prioridad de red para tus juegos, la afinidad de CPU (sola si en tu procesador el cambio es grande; si no, te pregunta), juegos en ventana y pantalla completa con el modo moderno, paquetes de red sin espera, DNS mas rapido, Windows Update sin comerse tu internet ni repartir actualizaciones, sin ajustes forzados del reloj, sin Game Bar, sin apps ni tareas de mantenimiento en segundo plano, sin notificaciones en partida y sin programas de mas al arrancar. El antivirus sigue protegiendo igual, pero sus analisis usan menos CPU. A bateria prioriza la duracion. No incluye lo que puede molestar al stream (prioridad alta, limpieza de RAM, GPU por hardware). Antes de aplicar te pregunta que queres conservar (tu velocidad del mouse, tu DNS, los avisos) y antes de borrar la Game Bar.'
        Ideal = 'jugar competitivo en una notebook: enchufada rinde al maximo y a bateria dura mas.'
        NoToca = 'la integridad de memoria ni VBS (Riot Vanguard y otros antitrampas pueden pedirlas prendidas), ni apaga el antivirus. Tampoco pone el plan Alto rendimiento, el temporizador al minimo ni apaga el ahorro de energia de USB, PCIe y red, porque gastan bateria todo el tiempo.'
        Adv = 'para jugar, enchufa la notebook: a bateria rinde menos a proposito. El Modo Nitro y el plan Alto rendimiento no estan incluidos: en una notebook suben mucho la temperatura. Con las tareas de mantenimiento apagadas puede no llegarte Windows 11 26H2: restablecelas antes de actualizar.'
        D = @('ini', 'do', 'apps', 'tsk')
        G = @('ms', 'tk', 'du', 'pj', 'afi', 'gm', 'xb', 'notif', 'pca', 'sm', 'nag', 'dns', 'wub', 'md', 'nb', 'qos', 'fso', 'bcd', 'avl')
    },
    [pscustomobject]@{
        Id = 'full'; Nombre = 'Full Optimizado'; Color = '#F28B82'
        Hace = 'Windows lo mas liviano posible: todo el debloat y la optimizacion del sistema, y ademas apaga BitLocker (antes te pregunta si lo queres mantener), Teredo, el indice de busqueda (Windows Search), la integridad de memoria y VBS, la proteccion contra Spectre y Meltdown, servicios que casi nadie usa, los extras de NVIDIA, LLMNR y NetBIOS y el reporte de errores, junta los servicios de Windows en menos procesos, deja el antivirus usando menos CPU y Windows Update deja de instalar drivers. Tambien borra las copias de seguridad de las actualizaciones y los drivers viejos (sin vuelta atras: antes te pregunta).'
        Ideal = 'una PC justa o vieja que necesita todo el rendimiento del sistema, sabiendo lo que haces.'
        NoToca = 'los ajustes de juego competitivo (mouse, prioridad, afinidad, plan de energia, temporizador y red), ni Edge ni Chrome. Crea un punto de restauracion antes de empezar.'
        Adv = 'si apagas BitLocker, la integridad de memoria o VBS, se borra Riot Vanguard y se cierra Riot (lo reinstalas abriendo el cliente de Riot): REINICIA LA PC SIN FALTA antes de volver a instalarlo (o abrir VALORANT o LoL), o pueden salir errores y bucles de instalacion. Sin la proteccion contra Spectre y Meltdown, un programa o una pagina maliciosa podria leer datos de la memoria: si usas la PC para el banco o el trabajo, decilo en las preguntas. Los drivers los actualizas vos, salvo que en las preguntas elijas que Windows Update los siga instalando. Las copias de las actualizaciones y los drivers viejos no se pueden recuperar: si decis que no a los 3 carteles, se aplica todo lo demas sin eso.'
        D = @('rc', 'et', 'apps', 'tel', 'wg', 'tvb', 'do', 'ad', 'bng', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'tp', 'eb', 'su', 'ia', 'iap', 'iao', 'hib', 'fx', 'trn', 'sch', 'sv', 'wud', 'db', 'bl', 'ter', 'ini', 'tsk', 'cdp', 'clh', 'fsb', 'rap', 'sud', 'upd', 'old', 'rsv', 'svh', 'ofb', 'nvx', 'nvt', 'llm', 'wer', 'rbs', 'drs')
        G = @('tk', 'du', 'gm', 'ext', 'hid', 'md', 'pj', 'xb', 'gf', 'pca', 'ram', 'sm', 'stg', 'wsr', 'bcd', 'mi', 'vbs', 'avl', 'spc')
        Rsv = @('dia')
    }
)

$spP = New-Object Windows.Controls.StackPanel
$script:InfoPC = Nuevo-Texto 'Tu PC: leyendo...' 13 '#9AA0A6' $false
$script:InfoPC.Margin = '2,0,0,12'
$spP.Children.Add($script:InfoPC) | Out-Null
$script:PerfilTxt = @{}
# Perfiles de notebook: icono y aviso amarillo si la PC es de escritorio (no tiene bateria)
$script:PerfilEscr = @{}
$script:SinBateria = $false
$script:HddPC = $false
# Perfiles agrupados por categoria, en dos columnas
$GruposPerf = [ordered]@{ 'Debloat y optimizacion' = @('seguro', 'opt', 'full', 'nbdeb'); 'Competitivo' = @('comp', 'nbcomp'); 'RAM y CPU al minimo' = @('ramlow', 'tiny') }
$GridPerf = @{}
foreach ($gk in $GruposPerf.Keys) { $ug = Nueva-Grilla 3 400; $GridPerf[$gk] = $ug }
foreach ($pf in $Perfiles) {
    $card = Nueva-Caja
    $card.Padding = '12,9'; $card.Margin = '0,0,8,8'
    $card.BorderBrush = (Pincel $pf.Color); $card.BorderThickness = '4,0,0,0'; $card.Tag = $null
    $sp = New-Object Windows.Controls.StackPanel
    # Titulo que baja de renglon con sus iconos al final (en una fila horizontal se cortaba con la ventana achicada)
    $tit = Nuevo-Texto $pf.Nombre 15 '#FFFFFF' $true
    if (($pf.Id -like 'full*' -or $pf.Id -eq 'tiny')) {
        $porque = $(if ($pf.Id -eq 'tiny') { 'Tiene la alerta porque apaga la integridad de memoria y VBS, quita la Microsoft Store y desinstala Riot Vanguard (lo reinstalas abriendo el cliente de Riot).' } else { 'Tiene la alerta porque puede apagar BitLocker (antes te pregunta) y, si lo apaga, desinstala Riot Vanguard (lo reinstalas abriendo el cliente de Riot).' })
        Icono-Pegado $tit $Aviso 'Segoe UI Symbol' '#E5B567' ''
        $card.ToolTip = (Con-Enie $porque)
        [Windows.Controls.ToolTipService]::SetShowDuration($card, 30000)
    }
    $sp.Children.Add($tit) | Out-Null
    if ($pf.Id -like 'nb*') {
        $icN = Nuevo-Texto $Aviso 17 '#E5B567' $true
        $icN.FontFamily = 'Segoe UI Symbol'; $icN.Margin = '8,0,0,0'; $icN.Visibility = 'Collapsed'; $icN.ToolTip = (Con-Enie 'Solo para notebooks')
        Icono-EnTitulo $tit $icN
        $avN = Nota 'Tu PC es de escritorio (no tiene bateria): este perfil es para notebooks. Si lo aplicas igual, lo de la bateria se saltea solo.' '#E5B567' '0,6,0,0'
        $avN.FontWeight = 'SemiBold'; $avN.Visibility = 'Collapsed'
        $sp.Children.Add($avN) | Out-Null
        $script:PerfilEscr[$pf.Id] = @($icN, $avN)
    }
    $d = New-Object Windows.Controls.TextBlock
    $d.TextWrapping = 'Wrap'; $d.FontSize = 12; $d.Foreground = (Pincel '#C3C8D0'); $d.Margin = '0,4,0,0'; $d.LineHeight = 17
    # Tarjeta corta: lo importante a la vista y el texto completo al pasar el mouse
    Agregar-Linea $d 'Que hace: ' '#60A5FA' (Recortar $pf.Hace 420)
    Agregar-Linea $d 'Ideal para: ' '#81C995' (Recortar $pf.Ideal 200)
    if ($pf.Adv) { Agregar-Linea $d $(if ($pf.Id -like 'full*' -or $pf.Id -eq 'tiny' -or $pf.Id -like 'nb*') { 'Ojo: ' } else { $Aviso + ' Ojo: ' }) '#E5B567' (Recortar $pf.Adv 320) }
    if ($pf.Estima) { Agregar-Linea $d 'Consumo estimado en reposo: ' '#60A5FA' $pf.Estima }
    $tipPf = $(if ($pf.Estima) { 'Consumo estimado en reposo: ' + $pf.Estima + "`n`n" } else { '' }) + ('Que hace: ' + $pf.Hace + "`n`n" + 'Ideal para: ' + $pf.Ideal + "`n`n" + 'No toca: ' + $pf.NoToca) + $(if ($pf.Adv) { "`n`n" + 'Ojo: ' + $pf.Adv } else { '' })
    if ($card.ToolTip) { $tipPf = ([string]$card.ToolTip) + "`n`n" + (Con-Enie $tipPf) } else { $tipPf = (Con-Enie $tipPf) }
    $card.ToolTip = (New-Object Windows.Controls.TextBlock -Property @{ Text = $tipPf; TextWrapping = 'Wrap'; MaxWidth = 460 })
    [Windows.Controls.ToolTipService]::SetShowDuration($card, 40000)
    $sp.Children.Add($d) | Out-Null
    $cuenta = Nota '' '#7D8590' '0,8,0,0'
    $script:PerfilTxt[$pf.Id] = $cuenta
    $sp.Children.Add($cuenta) | Out-Null
    $fila = New-Object Windows.Controls.WrapPanel
    $bA = Nuevo-Boton 'Aplicar perfil' $(if (($pf.Id -like 'full*' -or $pf.Id -eq 'tiny')) { '#B3412F' } else { '#60A5FA' })
    $bA.Tag = $pf.Id
    $bA.Add_Click({ Aplicar-Perfil ([string]$this.Tag) })
    $bR = Nuevo-Boton 'Marcar y revisar'
    $bR.Tag = $pf.Id
    $bR.Add_Click({
        if (-not (Perfil-ConDrivers (Perfil-De ([string]$this.Tag)))) { return }
        if ((Marcar-Perfil ([string]$this.Tag)) -gt 0) { Ir-A $(if ((Elegidas 'Gaming').Count -gt (Elegidas 'Debloat').Count) { 'Gaming' } else { 'Debloat' }) }
    })
    $fila.Children.Add($bA) | Out-Null
    $fila.Children.Add($bR) | Out-Null
    $sp.Children.Add($fila) | Out-Null
    $card.Child = $sp
    $gk = @($GruposPerf.Keys | Where-Object { $GruposPerf[$_] -contains $pf.Id })[0]
    $GridPerf[$gk].Children.Add($card) | Out-Null
}
foreach ($gk in $GruposPerf.Keys) {
    $spP.Children.Add((Nueva-Seccion $gk $(switch ($gk) { 'Competitivo' { '#60A5FA' } 'RAM y CPU al minimo' { '#60A5FA' } default { '#60A5FA' } }))) | Out-Null
    $spP.Children.Add($GridPerf[$gk]) | Out-Null
}
$Paginas.Perfiles = $spP

function Perfil-De([string]$id) { return @($Perfiles | Where-Object { $_.Id -eq $id })[0] }

# Cuenta que va a marcar cada perfil: lo que falta aplicar, lo que ya tenes y lo que no es compatible
function Actualizar-Perfiles {
    foreach ($pf in $Perfiles) {
        $falta = 0; $ya = 0; $nd = 0; $dr = 0
        foreach ($par in @(@('Debloat', $pf.D), @('Gaming', $pf.G))) {
            foreach ($id in $par[1]) {
                $k = $par[0] + '|' + $id
                if (-not $script:Tarjetas.ContainsKey($k)) { continue }
                if ($script:NoDisp.ContainsKey($k) -or (Perfil-Omite $k)) { $nd++ }
                elseif ($script:Estados[$k] -eq $true) { $ya++ }
                elseif ($script:DrvFalta.ContainsKey($k)) { $dr++ }
                else { $falta++ }
            }
        }
        $t = ([string]$falta + ' por aplicar')
        if ($ya -gt 0) { $t += (', ' + $ya + ' ya aplicadas') }
        if ($dr -gt 0) { $t += (', ' + $dr + ' necesitan drivers') }
        if ($nd -gt 0) { $t += (', ' + $nd + ' no compatibles con tu PC') }
        $script:PerfilTxt[$pf.Id].Text = (Con-Enie ('Opciones: ' + $t + '.'))
        if ($script:PerfilEscr.ContainsKey($pf.Id)) {
            $v = $(if ($script:SinBateria) { 'Visible' } else { 'Collapsed' })
            foreach ($x in $script:PerfilEscr[$pf.Id]) { $x.Visibility = $v }
        }
    }
}

function Actualizar-InfoPC($i) {
    # Aviso rojo arriba (se ve en todas las paginas) si el Windows parece no original o modificado
    $mot = @()
    if ($i -and $i.Orig) { $mot = @($i.Orig) }
    if ($mot.Count -gt 0) {
        $m = $mot[0].Substring(0, 1).ToUpper() + $mot[0].Substring(1)
        if ($mot.Count -gt 1) { $m += '; ' + (($mot | Select-Object -Skip 1) -join '; ') }
        $ui.OrigTexto.Text = (Con-Enie ('Motivo: ' + $m + '.' + "`n" + 'En versiones recortadas, pirateadas o modificadas (Tiny11, AtlasOS, ReviOS y similares) varias opciones pueden fallar o no aplicar.'))
        $ui.OrigBarra.Visibility = 'Visible'
    } else { $ui.OrigBarra.Visibility = 'Collapsed' }
    $script:SinBateria = [bool]($i -and (-not $i.Bateria))
    $script:EsNotebook = [bool]($i -and $i.Notebook)
    $script:HddPC = [bool]($i -and $i.Hdd)
    if (-not $i) { $script:InfoPC.Text = (Con-Enie 'Tu PC: no se pudo leer.'); return }
    $nombre = $(if ([int]$i.Build -ge 22000) { 'Windows 11' } else { 'Windows 10' })
    $ed = switch -Regex ([string]$i.Edicion) { '^Core' { 'Home' } '^Professional' { 'Pro' } '^Enterprise' { 'Enterprise' } '^Education' { 'Education' } default { [string]$i.Edicion } }
    $t = ('Tu PC: ' + $nombre + ' ' + $ed + ' ' + $i.Display + ' (build ' + $i.Build + ')')
    $t += $(if ($i.Notebook) { '  -  Notebook' } else { '  -  PC de escritorio' })
    if ($i.Equipo -and ($i.Equipo -notmatch '(?i)to be filled|system product|default string')) { $t += ('  -  ' + $i.Equipo) } elseif ($i.Placa) { $t += ('  -  ' + $i.Placa) }
    if ($i.Recortado) { $t += ('  -  Windows recortado (' + $i.Recortado + '): no se borran apps de nuevo') }
    if ([int]$i.RamGB -gt 0) { $t += ('  -  ' + $i.RamGB + ' GB de RAM') }
    $t += $(if ($i.Hdd) { '  -  Windows en disco HDD' } else { '' })
    if ($script:NoDisp.Count -eq 1) { $t += '  -  1 opcion no es compatible: queda en gris y se saltea sola' }
    elseif ($script:NoDisp.Count -gt 1) { $t += ('  -  ' + $script:NoDisp.Count + ' opciones no son compatibles: quedan en gris y se saltean solas') }
    if ($mot.Count -gt 0) { $t += '  -  Windows modificado o no original (mira el aviso rojo de arriba)' }
    $script:InfoPC.Text = (Con-Enie $t)
}

# Marca solo las opciones del perfil (desmarca el resto). Saltea lo no compatible y lo que ya esta aplicado.
# Devuelve cuantas marco.
# Opciones del perfil que se van a aplicar y necesitan un driver que te falta
# Lo que los perfiles no marcan segun la PC (siguen disponibles a mano):
# - hibernacion en notebook: evita perder lo abierto cuando se agota la bateria
# - hibernacion y Windows Search en un disco HDD: sin el Inicio rapido el arranque tarda mucho mas, y sin el indice la busqueda recorre todo el disco
# Cuanto cambia la afinidad de CPU en tu procesador (GRANDE, MEDIANO, CHICO o vacio si todavia no se leyo)
function Afi-Nivel { if ($script:CpuLeida -and $script:CpuLeida.Afi) { return [string]$script:CpuLeida.Afi.Nivel }; return '' }
# Texto de la pregunta de la afinidad: cuanto cambia en tu procesador, lo que puede mejorar y lo que puede empeorar
function Desc-Afinidad {
    $a = $(if ($script:CpuLeida) { $script:CpuLeida.Afi } else { $null })
    if ((-not $a) -or (-not $a.Nivel)) { return (Con-Enie 'No se pudo leer tu procesador. Deja el juego en unos nucleos y lo de fondo en otros: en algunos procesadores da menos tirones y en otros, si el juego quiere usar todos los nucleos, puede dar tirones.') }
    $t = [string]::Format((Con-Enie 'En tu procesador el cambio es {0}.'), (Con-Enie ([string]$a.Nivel)).ToLower())
    if ($a.Favor) { $t += ' ' + (Con-Enie 'Puede mejorar: ') + (Con-Enie ([string]$a.Favor)) }
    if ($a.Contra) { $t += ' ' + (Con-Enie 'Puede empeorar: ') + (Con-Enie ([string]$a.Contra)) }
    return $t
}
function Perfil-Omite([string]$k) {
    if (-not $script:Leido) { return $false }
    # Notebook: nada que gaste bateria todo el tiempo ni que apague Bluetooth
    if ($script:EsNotebook -and ($k -in 'Debloat|bt', 'Gaming|idle', 'Gaming|pe', 'Gaming|pci')) { return $true }
    if (($k -eq 'Debloat|hib') -and (-not $script:SinBateria)) { return $true }
    # Ryzen X3D de dos bloques: el driver de AMD necesita el plan Equilibrado para estacionar el bloque sin V-Cache
    if (($k -eq 'Gaming|cpu') -and $script:CpuLeida -and $script:CpuLeida.Gb -and $script:CpuLeida.Gb.Necesaria) { return $true }
    return ((($k -eq 'Debloat|hib') -or ($k -eq 'Gaming|wsr')) -and $script:HddPC)
}
function Faltan-Perfil($pf) {
    $r = @()
    foreach ($par in @(@('Debloat', $pf.D), @('Gaming', $pf.G))) {
        foreach ($oid in $par[1]) {
            $k = $par[0] + '|' + $oid
            if ($script:NoDisp.ContainsKey($k) -or ($script:Estados[$k] -eq $true) -or (Perfil-Omite $k)) { continue }
            if ($script:DrvFalta.ContainsKey($k)) { $r += $k }
        }
    }
    return $r
}

# Antes de marcar o aplicar un perfil: si le faltan drivers, avisa y te manda a Herramientas. Devuelve $true si se puede seguir.
function Perfil-ConDrivers($pf) {
    # Hasta que no se termina de leer Windows no se sabe que drivers faltan: se espera
    if (-not $script:Leido) {
        if ($script:Lectura -and $script:LecturaFondo) { Mostrar-LecturaFondo; return $false }
        Avisar $pf.Nombre 'Espera a que termine de leer tu Windows (abajo dice cuando termina) y volve a tocar.'; if ((-not $script:Lectura) -and (-not $script:Ocupado)) { Refrescar-Estado }; return $false
    }
    $f = @(Faltan-Perfil $pf)
    if ($f.Count -eq 0) { return $true }
    # El perfil se bloquea hasta que instales los drivers que faltan: el boton te lleva a Herramientas, a "Buscar drivers"
    $lineas = @(foreach ($k in $f) { $pp = $k -split '\|'; '- ' + (Titulo-De $pp[0] $pp[1]) + ': ' + $script:DrvFalta[$k] + '.' })
    $m = (Con-Enie ('El perfil "' + $pf.Nombre + '" no se puede aplicar todavia: tiene ajustes que necesitan drivers que te faltan:')) + "`n" + ($lineas -join "`n") + "`n`n" + (Con-Enie 'Instalalos desde Herramientas ("Buscar drivers"), toca "Volver a leer los ajustes" y despues aplica el perfil.')
    if (Confirmar 'Primero instala los drivers' $m 'Ir a Herramientas' $ColorDrv 'Cancelar') { Mostrar-Drivers }
    return $false
}

function Marcar-Perfil([string]$id, [bool]$directo = $false) {
    $pf = Perfil-De $id
    # Si ya hay opciones marcadas (de otro perfil o a mano) se pregunta: sumar este perfil a lo marcado o cambiarlo por este
    $propias = @(); foreach ($oid in $pf.D) { $propias += ('Debloat|' + $oid) }; foreach ($oid in $pf.G) { $propias += ('Gaming|' + $oid) }
    $ajenas = 0
    foreach ($p in 'Debloat', 'Gaming') { foreach ($oid in (Elegidas $p)) { if ($propias -notcontains ($p + '|' + $oid)) { $ajenas++ } } }
    $sumar = $false
    # Aplicar perfil (1 clic): reemplaza lo marcado sin preguntar
    if (($ajenas -gt 0) -and (-not $directo)) {
        $sumar = Confirmar 'Sumar perfiles' ('Ya tenes marcadas ' + $ajenas + ' opciones que no son de "' + $pf.Nombre + '" (de otro perfil o elegidas a mano).' + "`n`n" + 'Queres sumar la lista de este perfil a lo que ya marcaste, o cambiar lo marcado por este perfil?') 'Sumar' '#60A5FA' 'Cambiar'
    }
    if (-not $sumar) { foreach ($p in 'Debloat', 'Gaming') { foreach ($cb in $Casillas[$p].Values) { $cb.IsChecked = $false } } }
    $n = 0
    foreach ($par in @(@('Debloat', $pf.D), @('Gaming', $pf.G))) {
        foreach ($oid in $par[1]) {
            $k = $par[0] + '|' + $oid
            $cb = $Casillas[$par[0]][$oid]
            if (-not $cb) { continue }
            if ($script:NoDisp.ContainsKey($k) -or ($script:Estados[$k] -eq $true) -or $script:DrvFalta.ContainsKey($k) -or (Perfil-Omite $k)) { continue }
            # Afinidad de CPU: se marca sola solo si en tu procesador el cambio es grande. Si no, en "Marcar y revisar" queda sin marcar
            # y "Aplicar perfil" te pregunta (limitar los nucleos puede dar tirones si el juego quiere usarlos todos)
            if (($k -eq 'Gaming|afi') -and (-not $directo) -and ((Afi-Nivel) -ne 'GRANDE')) { continue }
            $cb.IsChecked = $true; $n++
        }
    }
    # Los perfiles ya vienen armados sin choques: solo se revisa si sumaste otro perfil o cosas a mano
    if ($sumar) { Revisar-Conflictos '' }
    Actualizar-Bloqueos
    $n = (Elegidas 'Debloat').Count + (Elegidas 'Gaming').Count
    Actualizar-Contador
    if ($n -eq 0) { Avisar $pf.Nombre 'Ya tenes todo este perfil aplicado (o lo que falta no es compatible con tu PC).' }
    return $n
}

# Preguntas de "Aplicar perfil": una sola lista con lo que el perfil iba a sacar o cambiar. Lo que marques queda como esta
# (se desmarca la opcion o, en las apps, se la saca de la lista a borrar). Solo aparece lo que ese perfil realmente toca.
$script:PerfilDejar = @()
$PreguntasPerfil = @(
    @{ Req = @('Debloat|db'); Titulo = 'OneDrive'; Desc = 'Lo uso para guardar o sincronizar mis archivos. Queda instalado y se sigue abriendo al prender la PC.'; Dejar = @('OneDrive') }
    @{ Req = @('Debloat|db'); Titulo = 'Spotify, Netflix, Teams u Outlook'; Desc = 'Uso alguna de las que vienen con Windows. No se borran.'; Dejar = @('Spotify', 'Netflix', 'Teams', 'Outlook') }
    @{ Req = @('Debloat|db', 'Debloat|ia'); Titulo = 'Copilot y la IA de Windows'; Desc = 'Uso Copilot, Click to Do o la IA del Bloc de notas, Paint, Word o Excel. No se borran ni se apagan.'; Dejar = @('Copilot'); Desmarcar = @('Debloat|ia', 'Debloat|iap', 'Debloat|iao') }
    @{ Req = @('Debloat|pvu'); Titulo = 'Ubicacion'; Desc = 'Uso el clima de mi zona, mapas, Buscar mi dispositivo o la zona horaria automatica. La ubicacion de Windows queda prendida.'; Desmarcar = @('Debloat|pvu') }
    @{ Req = @('Debloat|bt'); Titulo = 'Bluetooth'; Desc = 'Uso auriculares, mouse, teclado o joystick Bluetooth. Bluetooth queda prendido.'; Desmarcar = @('Debloat|bt') }
    # Las apps que usa (Vincular con el telefono y Cross-device) no se borran y queda prendido lo que necesita ($AvisosCelular, menos los avisos de Gaming: esos tienen su pregunta)
    @{ Req = @('Debloat|db', 'Debloat|bt', 'Debloat|cdp', 'Debloat|cdps', 'Debloat|usv', 'Debloat|pvs'); Titulo = 'Celular unido a la PC'; Desc = 'Uso Vincular con el telefono (iPhone o Android) para ver los mensajes, las llamadas o las fotos del celular en la PC, o para pasarme cosas. No se borra la app y queda prendido lo que necesita, como Bluetooth.'; Dejar = @('YourPhone', 'CrossDevice'); Desmarcar = @('Debloat|bt', 'Debloat|cdp', 'Debloat|cdps', 'Debloat|usv', 'Debloat|pvs') }
    @{ Req = @('Debloat|clh'); Titulo = 'Historial del portapapeles (Win + V)'; Desc = 'Uso Win + V para pegar algo que copie antes. Queda prendido.'; Desmarcar = @('Debloat|clh') }
    @{ Req = @('Debloat|ini'); Titulo = 'Programas al prender la PC'; Desc = 'Quiero que Discord, Steam, Spotify y parecidos se sigan abriendo solos al prender la PC.'; Desmarcar = @('Debloat|ini') }
    @{ Req = @('Debloat|wud'); Titulo = 'Drivers por Windows Update'; Desc = 'No actualizo los drivers yo: Windows Update los sigue instalando (lo mas seguro si no sabes cuales poner).'; Desmarcar = @('Debloat|wud') }
    @{ Req = @('Debloat|bl'); Titulo = 'Disco cifrado (BitLocker)'; Desc = 'Quiero mantener el disco cifrado: si me roban la PC, no pueden leer mis archivos. Recomendado en notebooks.'; Desmarcar = @('Debloat|bl'); Notebook = $true }
    @{ Req = @('Gaming|wsr'); Titulo = 'Indice de busqueda'; Desc = 'Busco archivos seguido desde el Inicio o el Explorador, o uso Outlook. Windows Search queda prendido.'; Desmarcar = @('Gaming|wsr') }
    @{ Req = @('Gaming|ms'); Titulo = 'Mi velocidad del mouse'; Desc = 'Ya elegi la velocidad del puntero de Windows a mi gusto. Brio no toca el mouse.'; Desmarcar = @('Gaming|ms') }
    @{ Req = @('Gaming|dns'); Titulo = 'Mi DNS'; Desc = 'Uso un DNS propio (Pi-hole, NextDNS, AdGuard, control parental o el del trabajo). Brio no lo cambia.'; Desmarcar = @('Gaming|dns') }
    @{ Req = @('Gaming|vbs'); Titulo = 'WSL, Docker o maquinas virtuales'; Desc = 'Uso WSL, Docker, Hyper-V, el Sandbox de Windows o maquinas virtuales. VBS queda prendido (la integridad de memoria se apaga igual).'; Desmarcar = @('Gaming|vbs') }
    @{ Req = @('Gaming|spc'); Titulo = 'Banco, trabajo o contrasenas'; Desc = 'Uso esta PC para el banco o el trabajo, o guardo contrasenas en el navegador. La proteccion contra Spectre y Meltdown queda prendida.'; Desmarcar = @('Gaming|spc') }
    @{ Req = @('Debloat|nvx'); Titulo = 'Overlay de NVIDIA'; Desc = 'Uso el overlay, ShadowPlay o los filtros de la app de NVIDIA. Los extras de NVIDIA quedan prendidos.'; Desmarcar = @('Debloat|nvx') }
    @{ Req = @('Debloat|llm'); Titulo = 'Impresora o NAS por nombre'; Desc = 'Entro a una impresora, un NAS u otra PC de mi casa por su nombre. LLMNR y NetBIOS quedan prendidos.'; Desmarcar = @('Debloat|llm') }
    # Sumar = se aplica solo si la marcas (las demas se aplican si no las marcas). Si = solo aparece cuando da $true
    @{ Req = @('Gaming|afi'); Sumar = $true; Si = { (Afi-Nivel) -ne 'GRANDE' }; Titulo = 'Afinidad de CPU'; Desc = { Desc-Afinidad }; Desmarcar = @('Gaming|afi') }
    @{ Req = @('Gaming|cpu'); Titulo = 'Procesador fresco o con undervolt'; Desc = 'Prefiero el procesador fresco y silencioso, o le hice undervolt u overclock. El Modo Nitro queda apagado (deja el procesador siempre a maxima velocidad y calienta mas, incluso sin jugar).'; Desmarcar = @('Gaming|cpu') }
    @{ Req = @('Gaming|notif'); Titulo = 'Avisos en pantalla'; Desc = 'Quiero seguir viendo los avisos de Discord, el correo, el celular y las invitaciones de Xbox.'; Desmarcar = @('Gaming|notif') }
)
function Casilla-Marcada([string]$k) { $a, $b = $k -split '\|'; return [bool]($Casillas[$a][$b] -and ($Casillas[$a][$b].IsChecked -eq $true)) }
# Devuelve $false si tocas Cancelar (no se aplica nada)
function Preguntar-Perfil([string]$nombre) {
    $script:PerfilDejar = @()
    $items = @($PreguntasPerfil | Where-Object { (@($_.Req | Where-Object { Casilla-Marcada $_ }).Count -gt 0) -and ((-not $_.Si) -or (& $_.Si)) })
    if ($items.Count -eq 0) { return $true }
    $cons = @($items | Where-Object { -not $_.Sumar }); $sum = @($items | Where-Object { $_.Sumar })
    $w = Nuevo-Dialogo 580
    $sp = New-Object Windows.Controls.StackPanel
    $tit = Nuevo-Texto '' 17 '#FFFFFF' $true
    $tit.Text = (Con-Enie 'Antes de aplicar') + ' "' + (Con-Enie $nombre) + '"'
    $sp.Children.Add($tit) | Out-Null
    $intro = Nuevo-Texto $(if ($cons.Count -gt 0) { 'Marca lo que usas o queres conservar: eso queda como esta. Lo que no marques se aplica como dice el perfil.' } else { 'Esto depende de tu procesador: marcalo solo si lo queres aplicar.' }) 13 '#C3C8D0' $false
    $intro.Margin = '0,6,0,10'; $intro.LineHeight = 20
    $sp.Children.Add($intro) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $script:PregCb = New-Object System.Collections.Generic.List[object]
    foreach ($q in @($cons) + @($sum)) {
        # Antes de las que se suman, un titulito (solo si tambien hay de las otras)
        if ($q.Sumar -and ($cons.Count -gt 0) -and ($q -eq $sum[0])) {
            $hs = Nuevo-Texto 'Segun tu PC' 13.5 '#60A5FA' $true; $hs.Margin = '2,12,4,0'
            $lista.Children.Add($hs) | Out-Null
            $hd = Nuevo-Texto 'Esto depende de tu procesador: marcalo solo si lo queres aplicar.' 12 '#C3C8D0' $false; $hd.Margin = '2,2,4,2'
            $lista.Children.Add($hd) | Out-Null
        }
        $cb = New-Object Windows.Controls.CheckBox
        $cb.Margin = '2,5,4,5'; $cb.VerticalContentAlignment = 'Top'
        $cb.IsChecked = [bool]($q.Notebook -and $script:EsNotebook)
        $tb = New-Object Windows.Controls.TextBlock
        $tb.TextWrapping = 'Wrap'
        $r1 = New-Object Windows.Documents.Run((Con-Enie $q.Titulo)); $r1.Foreground = (Pincel '#FFFFFF'); $r1.FontSize = 13.5; $r1.FontWeight = 'SemiBold'
        $dsc = $(if ($q.Desc -is [scriptblock]) { [string](& $q.Desc) } else { Con-Enie $q.Desc })
        $r2 = New-Object Windows.Documents.Run($dsc); $r2.Foreground = (Pincel '#9AA0A6'); $r2.FontSize = 12
        $tb.Inlines.Add($r1); $tb.Inlines.Add((New-Object Windows.Documents.LineBreak)); $tb.Inlines.Add($r2)
        $cb.Content = $tb
        $lista.Children.Add($cb) | Out-Null
        $script:PregCb.Add(@{ Q = $q; Cb = $cb })
    }
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'; $sv.MaxHeight = 430; $sv.Content = $lista
    Scroll-Suave $sv
    $sp.Children.Add($sv) | Out-Null
    $bNo = Nuevo-Boton 'Cancelar'; $bNo.IsCancel = $true
    $bSi = Nuevo-Boton 'Aplicar el perfil' '#60A5FA'; $bSi.IsDefault = $true
    $bSi.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $sp.Children.Add((Fila-Botones @() @($bNo, $bSi))) | Out-Null
    $w.Content.Child = $sp
    $ok = ($w.ShowDialog() -eq $true)
    $elegidas = $script:PregCb; $script:PregCb = $null
    if (-not $ok) { return $false }
    foreach ($x in $elegidas) {
        # Las que se suman se aplican solo si las marcaste; las demas, si no las marcaste
        if ([bool]$x.Q.Sumar -eq ($x.Cb.IsChecked -eq $true)) { continue }
        foreach ($k in @($x.Q.Desmarcar)) { if (-not $k) { continue }; $a, $b = $k -split '\|'; if ($Casillas[$a][$b]) { $Casillas[$a][$b].IsChecked = $false } }
        if ($x.Q.Dejar) { $script:PerfilDejar += $x.Q.Dejar }
    }
    Actualizar-Contador
    return $true
}
function Aplicar-Perfil([string]$id) {
    $pf = Perfil-De $id
    if (-not (Perfil-ConDrivers $pf)) { return }
    if (($id -like 'full*' -or $id -eq 'tiny')) {
        $que = $(if ($id -eq 'tiny') { 'Este perfil es EXTREMO y va a apagar o quitar: la integridad de memoria y VBS (y Riot Vanguard, si lo tenes), la Microsoft Store, los componentes viejos de Windows, la impresion y servicios de usuario y de red local (compartir y Escritorio remoto). Dejan de andar WSL, Docker y las maquinas virtuales. Windows Update y BitLocker no se tocan. Casi todo se restablece desde la app; borrar apps (Store y apps basura) no tiene vuelta atras.' } else { 'Este perfil puede apagar BitLocker: si te roban la PC, podrian leer tus archivos. En el paso siguiente elegis si lo mantenes.' })
        if (-not (Confirmar ($Aviso + ' ' + $pf.Nombre) ($que + "`n`n" + 'Seguir?') 'Si, aplicar' '#B3412F' 'Cancelar')) { return }
    }
    if ((Marcar-Perfil $id $true) -eq 0) { return }
    if (-not (Preguntar-Perfil $pf.Nombre)) {
        foreach ($p in 'Debloat', 'Gaming') { foreach ($cb in $Casillas[$p].Values) { $cb.IsChecked = $false } }
        Actualizar-Bloqueos; Actualizar-Contador
        return
    }
    if (((Elegidas 'Debloat').Count + (Elegidas 'Gaming').Count) -eq 0) { Avisar $pf.Nombre 'Elegiste conservar todo lo que este perfil iba a cambiar: no queda nada para aplicar.'; return }
    Aplicar-Seleccion $id
}

$IconosPag = @{ Inicio = 0xE80F; Perfiles = 0xE77B; Debloat = 0xE72E; Gaming = 0xE7FC; Limpieza = 0xE74D; Herr = 0xE90F; Apps = 0xE7B8; Adicional = 0xE713 }
$Textos = @{
    Inicio    = @('Bienvenido a Brio', 'Que hace la app y como se usa. Cuando quieras, elegi una seccion a la izquierda.')
    Perfiles  = @('Perfiles', 'Elegi un perfil armado. "Aplicar perfil" te muestra una lista corta para marcar lo que usas (OneDrive, Copilot, tu DNS, Bluetooth...) y eso queda como esta; el resto se aplica directo, sin carteles de choques. "Marcar y revisar" te deja ajustar opcion por opcion antes. Si al perfil le faltan drivers, no se aplica hasta que los instales. Lo que no es compatible con tu PC o ya tenes aplicado se saltea solo.')
    Debloat   = @('Debloat y privacidad', 'Lo que se puede sacar o apagar de Windows. Lo que marques aca y en Gaming se aplica junto con un solo Aplicar.')
    Gaming    = @('Zona gamer', 'Ajustes para mas FPS y menos latencia. Lo que marques aca y en Debloat se aplica junto con un solo Aplicar.')
    Limpieza  = @('Limpiar cache', 'Libera espacio. Lo de arriba se limpia siempre; lo de abajo solo si lo marcas.')
    Herr      = @('Herramientas', 'Opciones que te piden datos en la ventana del script.')
    Apps      = @('Apps recomendadas', 'Programas gratis que recomiendo para cuidar, revisar y limpiar tu PC. Cada uno se baja de su pagina oficial.')
    Adicional = @('Configs recomendadas', 'Configs de juegos y apps que subo a GitHub. Toca una y se descarga en tu escritorio con sus instrucciones.')
}
$Nav = @{ Inicio = $ui.NavInicio; Perfiles = $ui.NavPerfiles; Debloat = $ui.NavDebloat; Gaming = $ui.NavGaming; Limpieza = $ui.NavLimpieza; Herr = $ui.NavHerr; Apps = $ui.NavApps; Adicional = $ui.NavAdicional }
$script:Pagina = 'Debloat'
$script:AreaTrabajo = $null   # solo para pruebas: fuerza el area de trabajo (ver Elegir-Lista)
$script:Ocupado = $false

# Paginas donde se ve el mensaje de "Windows leido" (las que tienen ajustes)
$PagAjustes = @('Debloat', 'Gaming', 'Perfiles')
$script:LeidoPag = $null
function No-Compatibles([int]$n) {
    if ($n -le 0) { return '' }
    if ($n -eq 1) { return ' 1 no es compatible con tu PC.' }
    return (' ' + $n + ' no son compatibles con tu PC.')
}
# En Debloat y Gaming cuenta solo las opciones de esa pagina; en Perfiles, todas
function Texto-Leido([string]$p) {
    if (-not $script:EstadoLeido) { return '' }
    $c = $null
    if ($script:LeidoPag) { $c = $script:LeidoPag[$p] }
    if (-not $c) { return (Con-Enie $script:EstadoLeido) }
    $t = 'Windows leido: ' + $c.A + ' ' + (Con-Enie 'de') + ' ' + $c.T + ' opciones de esta pagina ya estan aplicadas.' + (No-Compatibles $c.N) + $script:LecturaAviso
    return (Con-Enie $t)
}

function Elegidas([string]$p) {
    return @($Casillas[$p].Keys | Where-Object { $Casillas[$p][$_].IsChecked -eq $true })
}

function Actualizar-Contador {
    Actualizar-Bloqueos
    if ($script:Ocupado) { return }
    if ($script:Pagina -notin $PagAjustes) { $ui.Estado.Text = ''; return }
    $d = (Elegidas 'Debloat').Count; $g = (Elegidas 'Gaming').Count
    if (($d + $g) -eq 0) { $t = Texto-Leido $script:Pagina; $ui.Estado.Text = $(if ($t) { $t } else { (Con-Enie 'No hay opciones marcadas.') }) }
    else { $ui.Estado.Text = (Con-Enie ('Marcadas: ' + $d + ' en Debloat y ' + $g + ' en Gaming. Se guardan aunque cambies de pagina.')) }
}

# Fondo sin elegir, fondo elegido, texto sin elegir, texto elegido
$NavColores = @{ Apps = @('#00000000', '#223454', '#60A5FA', '#D6EEFF'); Adicional = @('#00000000', '#223454', '#60A5FA', '#D6EEFF') }
if ($script:Claro) { $NavColores = @{ Apps = @('#00000000', '#DBEAFE', '#1D4ED8', '#1E3A8A'); Adicional = @('#00000000', '#DBEAFE', '#1D4ED8', '#1E3A8A') } }
function Ir-A([string]$p) {
    if ($script:Buscando -or $ui.Buscar.Text) { Terminar-Busqueda }
    if ($p -eq 'Herr') { try { Actualizar-Cuentas } catch { }; try { Actualizar-Viejos } catch { } }
    $ui.BuscarCaja.Visibility = $(if ($p -in $PagBusca) { 'Visible' } else { 'Collapsed' })
    $script:Pagina = $p
    foreach ($k in $Nav.Keys) {
        # La pagina elegida lleva la rayita celeste a la izquierda (el estilo Nav la prende con Tag = 'sel')
        $Nav[$k].Tag = $(if ($k -eq $p) { 'sel' } else { $null })
        # Apps recomendadas y Configs van con letra celeste
        $cp = $NavColores[$k]
        if ($cp) {
            $Nav[$k].Background = (Pincel $(if ($k -eq $p) { $cp[1] } else { $cp[0] }))
            $Nav[$k].Foreground = (Pincel $(if ($k -eq $p) { $cp[3] } else { $cp[2] }))
            continue
        }
        $Nav[$k].Background = (Pincel $(if ($k -eq $p) { '#223454' } else { '#00000000' }))
        $Nav[$k].Foreground = (Pincel $(if ($k -eq $p) { '#FFFFFF' } else { '#C9CDD4' }))
    }
    $ui.Titulo.Text = (Con-Enie $Textos[$p][0])
    Marcar-OP $ui.Titulo
    $ui.TituloIcono.Text = [string][char]($IconosPag[$p])
    # El recuadro del titulo entra suave desde la izquierda
    $a1 = [Windows.Media.Animation.DoubleAnimation]::new(0, 1, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(260)))
    $a1.EasingFunction = $script:Suave
    $ui.TituloCaja.BeginAnimation([Windows.UIElement]::OpacityProperty, $a1)
    $a2 = [Windows.Media.Animation.DoubleAnimation]::new(-12, 0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(320)))
    $a2.EasingFunction = $script:Suave
    $ui.TituloCaja.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $a2)
    $ui.Descripcion.Text = (Con-Enie $Textos[$p][1])
    # Un poco de margen a los costados para que las cajas no se corten cuando crecen con el mouse
    $Paginas[$p].Margin = '10,4,12,8'
    # La primera vez que entras a Adicional se buscan las configs en GitHub
    if (($p -eq 'Adicional') -and (-not $script:CfgCargadas)) { Cargar-Configs $false }
    $ui.Scroll.Content = $Paginas[$p]
    Frenar-Scroll $ui.Scroll
    $ui.Scroll.ScrollToTop()
    Desplegar $Paginas[$p]
    $vis = $(if ($p -in 'Inicio', 'Herr', 'Perfiles', 'Apps', 'Adicional') { 'Collapsed' } else { 'Visible' })
    $ui.BtnTodo.Visibility = $vis; $ui.BtnNada.Visibility = $vis
    $ui.BtnSeguras.Visibility = $(if ($p -in 'Debloat', 'Gaming') { 'Visible' } else { 'Collapsed' })
    $ui.BtnAplicar.Content = (Con-Enie $(if ($p -eq 'Limpieza') { 'Limpiar ahora' } else { 'Aplicar seleccionadas' }))
    Actualizar-BotonesAccion
    # El mensaje de abajo cambia con la pagina (solo se ve donde hay ajustes)
    if ($script:Leido -and (-not $script:Ocupado)) { Actualizar-Contador }
    # Windows se lee una sola vez por cada vez que abris la app: la primera vez que entras a una pagina de ajustes
    if (($p -in $PagAjustes) -and (-not $script:Leido) -and (-not $script:Ocupado)) {
        if ($script:Lectura) { Mostrar-LecturaFondo } else { Refrescar-Estado }
    }
    # Juegos nuevos que encontro la lectura de fondo
    if (($p -in $PagAjustes) -and $script:Leido -and ($script:JuegosNuevos -gt 0)) { $progTimer.Start() }
}

# Opciones "Desactualizada" (aplicadas con una version vieja): iconito ! amarillo al lado del nombre de su pagina en el menu.
# Tocarlo lleva a la pagina, abre la categoria y muestra la tarjeta; si hay varias, cada toque va a la siguiente.
$script:Viejas = @()
$script:VieIdx = @{ Debloat = -1; Gaming = -1 }
function Actualizar-IconosViejas {
    foreach ($p in 'Debloat', 'Gaming') {
        $ic = $ui['Vie' + $p]
        if (-not $ic) { continue }
        $n = @($script:Viejas | Where-Object { $_.StartsWith($p + '|') }).Count
        $ic.Visibility = $(if ($n -gt 0) { 'Visible' } else { 'Collapsed' })
        $ic.ToolTip = $(if ($n -eq 1) { Con-Enie 'Hay una opcion desactualizada. Toca el ! para ir a ella.' } else { [string]::Format((Con-Enie 'Hay {0} opciones desactualizadas. Toca el ! para ir a la primera (cada toque va a la siguiente).'), $n) })
    }
}
# Las desactualizadas de la pagina en el orden en que se ven
function Viejas-EnOrden([string]$p) {
    $de = @($script:Viejas | Where-Object { $_.StartsWith($p + '|') -and $script:Tarjetas.ContainsKey($_) })
    $orden = @()
    foreach ($h in @(Hijos-Panel $Paginas[$p])) {
        if (-not (Es-Plegable $h)) { continue }
        foreach ($c in @($h.Tag.Grid.Children)) { foreach ($k in $de) { if ($script:Tarjetas[$k].Card -eq $c) { $orden += $k } } }
    }
    return , $orden
}
function Ir-Vieja([string]$p) {
    if ($script:Ocupado) { return }
    $lista = Viejas-EnOrden $p
    if ($lista.Count -eq 0) { Ir-A $p; return }
    if (($script:Pagina -ne $p) -or $script:Buscando -or $ui.Buscar.Text) { $script:VieIdx[$p] = -1; Ir-A $p }
    $script:VieIdx[$p] = ($script:VieIdx[$p] + 1) % $lista.Count
    $k = $lista[$script:VieIdx[$p]]
    $t = $script:Tarjetas[$k]
    $cab = $script:CabDe[$t.Cb]
    if ($cab -and $cab.Tag.Plegada) {
        $cab.IsChecked = $true; $cab.Tag.Plegada = $false
        [void]$script:Plegadas.Remove($cab.Tag.Clave); Guardar-Plegadas
        Cabeza-Mostrar $cab
    }
    # Borde amarillo que titila unas veces
    $c = $t.Card
    $col = Color-Tema '#E5B567'
    $c.BorderBrush = New-Object Windows.Media.SolidColorBrush $col
    $an = [Windows.Media.Animation.ColorAnimation]::new([Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B), [Windows.Duration]::new([TimeSpan]::FromMilliseconds(420)))
    $an.AutoReverse = $true; $an.RepeatBehavior = New-Object Windows.Media.Animation.RepeatBehavior 4
    $c.BorderBrush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $an)
    $script:VieCard = $c
    $win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Loaded, [Action] { $script:VieCard.BringIntoView() }) | Out-Null
    $ui.Estado.Text = $(if ($lista.Count -gt 1) { [string]::Format((Con-Enie 'Desactualizada {0} de {1}: aplicala de nuevo para tener la version nueva. Toca el ! otra vez para ir a la siguiente.'), ($script:VieIdx[$p] + 1), $lista.Count) } else { Con-Enie 'Desactualizada: aplicala de nuevo para tener la version nueva.' })
}
function Ir-Restos {
    if ($script:Ocupado) { return }
    Ir-A 'Herr'
    $c = $script:CajaViejos
    if ($c.Visibility -ne 'Visible') { return }
    $col = Color-Tema $ColorViejo
    $c.BorderBrush = New-Object Windows.Media.SolidColorBrush $col
    $an = [Windows.Media.Animation.ColorAnimation]::new([Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B), [Windows.Duration]::new([TimeSpan]::FromMilliseconds(420)))
    $an.AutoReverse = $true; $an.RepeatBehavior = New-Object Windows.Media.Animation.RepeatBehavior 3
    $c.BorderBrush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $an)
}

function Bloquear([bool]$si) {
    $script:Ocupado = $si
    foreach ($b in @($ui.NavPerfiles, $ui.NavDebloat, $ui.NavGaming, $ui.NavLimpieza, $ui.NavHerr, $ui.NavApps, $ui.NavAdicional, $ui.Buscar, $ui.BtnRefrescar, $ui.BtnSeguras, $ui.BtnTodo, $ui.BtnNada, $ui.BtnRestablecer, $ui.BtnAplicar)) { $b.IsEnabled = -not $si }
    $ui.Scroll.IsEnabled = -not $si
    if (-not $si) { Actualizar-BotonesAccion }
}

# ------------------------------------------------------------
# Barra de busqueda
# En Debloat y Gaming se muestran las dos paginas juntas con solo las tarjetas que coinciden:
# se marcan ahi mismo y "Aplicar seleccionadas" aplica lo marcado de las dos.
# En Apps recomendadas y Configs recomendadas filtra solo esa pagina.
# Los resultados se ordenan por parecido (ver Puntuar-Busqueda): primero la categoria con el mejor y, adentro, las tarjetas.
# ------------------------------------------------------------
$PagBusca = @('Debloat', 'Gaming', 'Apps', 'Adicional')
$script:Buscando = $false
$script:BuscaQuieto = $false
$spBusca = New-Object Windows.Controls.StackPanel
$script:BuscaCab = @{}
foreach ($k in 'Debloat', 'Gaming') {
    $cab = Nuevo-Texto $Textos[$k][0] 15 '#60A5FA' $true
    $cab.Margin = '12,6,0,2'
    $script:BuscaCab[$k] = $cab
}
$ui.BuscarBorrar.ToolTip = (Con-Enie 'Borrar busqueda')

function Es-Buscable($h) { return (($h.Tag -is [hashtable]) -and $h.Tag.ContainsKey('Busca')) }
function Es-Seccion($h) { return ((($h.Tag -is [string]) -and ($h.Tag -eq 'Seccion')) -or (Es-Plegable $h)) }
# Los hijos de una pagina, sacando de su recuadro (Nuevo-Marco) el encabezado y la grilla de cada categoria
function Hijos-Panel($panel) {
    foreach ($h in @($panel.Children)) {
        if (($h -is [Windows.Controls.Border]) -and ($h.Tag -is [string]) -and ($h.Tag -eq 'Marco')) { @($h.Child.Children) } else { $h }
    }
}
# Muestra o esconde un encabezado; si es de una categoria, tambien su recuadro
function Cab-Visible($cab, [string]$v) {
    $cab.Visibility = $v
    if ((Es-Plegable $cab) -and $cab.Tag.Marco) { $cab.Tag.Marco.Visibility = $v }
}

# Las tarjetas que se pueden buscar de una pagina
function Tarjetas-Panel($panel) {
    foreach ($h0 in @(Hijos-Panel $panel)) {
        foreach ($h in @($(if ($h0 -is [Windows.Controls.Primitives.UniformGrid]) { $h0.Children } else { $h0 }))) { if (Es-Buscable $h) { $h } }
    }
}

# Orden original de los paneles que la busqueda reacomodo (para devolverlos como estaban)
$script:BuscaOrden = New-Object 'System.Collections.Generic.Dictionary[object,object]'
function Poner-Hijos($panel, $lista) {
    $igual = ($panel.Children.Count -eq $lista.Count)
    for ($i = 0; $igual -and ($i -lt $lista.Count); $i++) { if (-not [object]::ReferenceEquals($panel.Children[$i], $lista[$i])) { $igual = $false } }
    if ($igual) { return }
    $panel.Children.Clear()
    foreach ($h in $lista) { [void]$panel.Children.Add($h) }
}
# El orden de fabrica de un panel. Si cambio su contenido (la lista de Configs se vuelve a armar), vale el de ahora.
function Orden-Original($panel) {
    $g = $null
    if ($script:BuscaOrden.TryGetValue($panel, [ref]$g)) {
        if (($g.Count -eq $panel.Children.Count) -and (@($g | Where-Object { -not $panel.Children.Contains($_) }).Count -eq 0)) { return , $g }
    }
    $g = @($panel.Children)
    $script:BuscaOrden[$panel] = $g
    return , $g
}
# De mayor a menor puntaje; los empatados quedan en su orden de siempre
function Por-Puntaje($lista, [scriptblock]$puntaje) {
    $n = 0
    $x = @(foreach ($e in $lista) { [pscustomobject]@{ E = $e; P = [double](& $puntaje $e); N = $n }; $n++ })
    return @($x | Sort-Object @{ Expression = 'P'; Descending = $true }, @{ Expression = 'N' } | ForEach-Object { $_.E })
}
function Puntos-De($h) { if (Es-Buscable $h) { return [double]$h.Tag.Puntos }; return 0.0 }
# El mejor puntaje dentro de un elemento (tarjeta, grilla o recuadro de categoria)
function Mejor-De($h) {
    if (Es-Buscable $h) { return [double]$h.Tag.Puntos }
    $m = 0.0
    $hijos = @()
    if ($h -is [Windows.Controls.Primitives.UniformGrid]) { $hijos = @($h.Children) }
    elseif (($h -is [Windows.Controls.Border]) -and ($h.Tag -is [string]) -and ($h.Tag -eq 'Marco')) { $hijos = @($h.Child.Children) }
    foreach ($x in $hijos) { $p = Mejor-De $x; if ($p -gt $m) { $m = $p } }
    return $m
}
# Ordena las tarjetas de cada grilla y despues las categorias (recuadro, o titulo con lo que le sigue) por su mejor resultado
function Ordenar-Panel($panel) {
    foreach ($h in @(Hijos-Panel $panel)) {
        if ($h -is [Windows.Controls.Primitives.UniformGrid]) { Poner-Hijos $h @(Por-Puntaje (Orden-Original $h) { param($e) Puntos-De $e }) }
    }
    $arriba = New-Object System.Collections.Generic.List[object]   # lo que va antes de la primera categoria no se mueve
    $bloques = New-Object System.Collections.Generic.List[object]
    foreach ($h in (Orden-Original $panel)) {
        $marco = (($h -is [Windows.Controls.Border]) -and ($h.Tag -is [string]) -and ($h.Tag -eq 'Marco'))
        if ($marco -or (Es-Seccion $h)) { $b = New-Object System.Collections.Generic.List[object]; $b.Add($h); $bloques.Add($b) }
        elseif ($bloques.Count -gt 0) { $bloques[$bloques.Count - 1].Add($h) }
        else { $arriba.Add($h) }
    }
    $nuevo = $arriba.ToArray() + @(Por-Puntaje $bloques { param($b) $m = 0.0; foreach ($x in $b) { $p = Mejor-De $x; if ($p -gt $m) { $m = $p } }; $m } | ForEach-Object { $_ })
    Poner-Hijos $panel $nuevo
}
# Puntua juntas las tarjetas de esas paginas (cada una queda con su Tag.Puntos)
function Puntuar-Paginas($claves, [string]$q) {
    $cards = @(foreach ($k in $claves) { Tarjetas-Panel $Paginas[$k] })
    $r = Puntuar-Busqueda @($cards | ForEach-Object { $_.Tag.Busca }) $q
    for ($i = 0; $i -lt $cards.Count; $i++) { $cards[$i].Tag.Puntos = $r.Puntos[$i] }
    return $r.Aproximada
}

# Deja solo las tarjetas con puntaje y las ordena; devuelve cuantas quedaron
function Filtrar-Panel($panel) {
    Ordenar-Panel $panel
    $n = 0; $cab = $null; $cabVis = $false
    foreach ($h0 in @(Hijos-Panel $panel)) {
        if (Es-Seccion $h0) {
            if ($cab) { Cab-Visible $cab $(if ($cabVis) { 'Visible' } else { 'Collapsed' }) }
            $cab = $h0; $cabVis = $false
            continue
        }
        # Un grupo de dos columnas (UniformGrid): se filtran sus tarjetas y el grupo se oculta si no queda ninguna
        $grp = $(if ($h0 -is [Windows.Controls.Primitives.UniformGrid]) { @($h0.Children) } else { @($h0) })
        $vis = 0
        foreach ($h in $grp) {
            if (-not (Es-Buscable $h)) { continue }
            $ok = ($h.Tag.Puntos -gt 0)
            $h.Visibility = $(if ($ok) { 'Visible' } else { 'Collapsed' })
            if ($ok) { $n++; $vis++; $cabVis = $true }
        }
        if ($h0 -is [Windows.Controls.Primitives.UniformGrid]) {
            # Las categorias plegadas se despliegan mientras buscas (salvo que la plegues durante la busqueda)
            $abierta = -not ($cab -and (Es-Plegable $cab) -and $cab.Tag.PlegadaBusca)
            $h0.Visibility = $(if (($vis -gt 0) -and $abierta) { 'Visible' } else { 'Collapsed' })
            if ($cab -and (Es-Plegable $cab)) { Cabeza-Flecha $cab $abierta }
        }
    }
    if ($cab) { Cab-Visible $cab $(if ($cabVis) { 'Visible' } else { 'Collapsed' }) }
    return $n
}

function Mostrar-TodoPanel($panel) {
    foreach ($p in @(@($panel) + @(Hijos-Panel $panel | Where-Object { $_ -is [Windows.Controls.Primitives.UniformGrid] }))) {
        if ($script:BuscaOrden.ContainsKey($p)) { Poner-Hijos $p (Orden-Original $p); [void]$script:BuscaOrden.Remove($p) }
    }
    foreach ($h in @(Hijos-Panel $panel)) {
        if ($h -is [Windows.Controls.Primitives.UniformGrid]) { $h.Visibility = 'Visible'; foreach ($x in @($h.Children)) { if (Es-Buscable $x) { $x.Visibility = 'Visible' } } }
        elseif (Es-Seccion $h) { Cab-Visible $h 'Visible' }
        elseif (Es-Buscable $h) { $h.Visibility = 'Visible' }
    }
    # Al terminar la busqueda, cada categoria vuelve a como la dejaste (plegada o no)
    foreach ($h in @(Hijos-Panel $panel)) { if (Es-Plegable $h) { Cabeza-Mostrar $h } }
    $panel.Visibility = 'Visible'
}

# Debloat y Gaming juntas (primero la pagina en la que estas)
function Empezar-Busqueda {
    $script:Buscando = $true
    # Una busqueda nueva arranca con todas las categorias desplegadas (lo que elegiste antes no se pierde)
    foreach ($k in 'Debloat', 'Gaming') { foreach ($h in @(Hijos-Panel $Paginas[$k])) { if (Es-Plegable $h) { $h.Tag.PlegadaBusca = $false } } }
    $ui.Scroll.Content = $null
    $spBusca.Children.Clear()
    $orden = $(if ($script:Pagina -eq 'Gaming') { @('Gaming', 'Debloat') } else { @('Debloat', 'Gaming') })
    foreach ($k in $orden) {
        $spBusca.Children.Add($script:BuscaCab[$k]) | Out-Null
        $Paginas[$k].Margin = '10,4,12,8'
        $spBusca.Children.Add($Paginas[$k]) | Out-Null
    }
    $ui.Scroll.Content = $spBusca
    # Marcar todo / Desmarcar todo / Solo seguras son de una pagina: mientras buscas no se ven
    foreach ($b in @($ui.BtnTodo, $ui.BtnNada, $ui.BtnSeguras)) { $b.Visibility = 'Collapsed' }
}

function Terminar-Busqueda {
    if ($script:Buscando) {
        $script:Buscando = $false
        $ui.Scroll.Content = $null
        $spBusca.Children.Clear()
    }
    foreach ($k in $PagBusca) { Mostrar-TodoPanel $Paginas[$k] }
    $ui.BuscarInfo.Visibility = 'Collapsed'
    if ($ui.Buscar.Text) { $script:BuscaQuieto = $true; $ui.Buscar.Text = ''; $script:BuscaQuieto = $false }
}

# Busca un ratito despues de la ultima letra (asi no se traba mientras escribis)
$script:BuscaTimer = New-Object Windows.Threading.DispatcherTimer
$script:BuscaTimer.Interval = [TimeSpan]::FromMilliseconds(160)
$script:BuscaTimer.Add_Tick({
    $script:BuscaTimer.Stop()
    $p = $script:Pagina
    if (($p -notin $PagBusca) -or $script:Ocupado) { return }
    $q = ([string]$ui.Buscar.Text).Trim()
    if (-not $q) {
        $habia = $script:Buscando
        Terminar-Busqueda
        if ($habia) { Ir-A $p }
        return
    }
    $n = 0
    if ($p -in 'Debloat', 'Gaming') {
        if (-not $script:Buscando) { Empezar-Busqueda }
        $aprox = Puntuar-Paginas @('Debloat', 'Gaming') $q
        foreach ($k in 'Debloat', 'Gaming') {
            $c = Filtrar-Panel $Paginas[$k]
            $v = $(if ($c -gt 0) { 'Visible' } else { 'Collapsed' })
            $script:BuscaCab[$k].Visibility = $v; $Paginas[$k].Visibility = $v
            $n += $c
        }
        # Arriba la pagina que tiene el mejor resultado (si empatan, en la que estabas)
        $orden = $(if ($p -eq 'Gaming') { @('Gaming', 'Debloat') } else { @('Debloat', 'Gaming') })
        $orden = @(Por-Puntaje $orden { param($k) $m = 0.0; foreach ($x in @(Tarjetas-Panel $Paginas[$k])) { if ($x.Tag.Puntos -gt $m) { $m = $x.Tag.Puntos } }; $m })
        Poner-Hijos $spBusca @(foreach ($k in $orden) { $script:BuscaCab[$k]; $Paginas[$k] })
    } else {
        $aprox = Puntuar-Paginas @($p) $q
        $n = Filtrar-Panel $Paginas[$p]
    }
    if ($n -eq 0) { $t = (Con-Enie 'No hay nada que coincida con') + ' "' + $q + '".' }
    else {
        $t = (Con-Enie 'Resultados:') + ' ' + $n + '.'
        if ($aprox) { $t = (Con-Enie 'No hay una coincidencia exacta; esto es lo mas parecido.') + ' ' + $t }
        if ($p -in 'Debloat', 'Gaming') { $t += ' ' + (Con-Enie 'Marcalos aca mismo y toca Aplicar seleccionadas.') }
    }
    $ui.BuscarInfo.Text = $t
    $ui.BuscarInfo.Visibility = 'Visible'
    Frenar-Scroll $ui.Scroll
    $ui.Scroll.ScrollToTop()
})

# La palabra "Barra de busqueda" se ve a medias; cuando escribis desaparece y todo queda al 100%
$ui.Buscar.Add_TextChanged({
    $hay = [bool]$ui.Buscar.Text
    $ui.BuscarPista.Visibility = $(if ($hay) { 'Collapsed' } else { 'Visible' })
    $ui.BuscarBorrar.Visibility = $(if ($hay) { 'Visible' } else { 'Collapsed' })
    Animar $ui.BuscarLupa ([Windows.UIElement]::OpacityProperty) $(if ($hay) { 1.0 } else { 0.5 }) 180
    if ($script:BuscaQuieto) { return }
    $script:BuscaTimer.Stop(); $script:BuscaTimer.Start()
})
$ui.Buscar.Add_PreviewKeyDown({
    param($s, $e)
    if ($e.Key -eq 'Escape') { $ui.Buscar.Text = ''; $e.Handled = $true }
})
# Borde celeste mientras estas escribiendo
$ui.Buscar.Add_GotFocus({ $ui.BuscarCaja.BorderBrush = $script:bc.ConvertFromString((Tema-Letra '#60A5FA')) })
$ui.Buscar.Add_LostFocus({ $ui.BuscarCaja.BorderBrush = (Pincel '#3B3B43') })
# Tocar en cualquier parte del recuadro pone el cursor para escribir
$ui.BuscarCaja.Add_MouseLeftButtonDown({ if ($ui.Buscar.IsEnabled) { $ui.Buscar.Focus() | Out-Null } })
$ui.BuscarBorrar.Add_MouseLeftButtonDown({
    param($s, $e)
    $ui.Buscar.Text = ''
    $ui.Buscar.Focus() | Out-Null
    $e.Handled = $true
})

# ------------------------------------------------------------
# Pantalla de carga (barra que se llena suave y se desvanece al terminar)
# ------------------------------------------------------------
$AnchoBarra = 440
$script:Carga = @{ Objetivo = 0.0; Mostrado = 0.0; Cerrar = $false; AlCerrar = $null }
$animTimer = New-Object Windows.Threading.DispatcherTimer
$animTimer.Interval = [TimeSpan]::FromMilliseconds(15)
$animTimer.Add_Tick({
    $c = $script:Carga
    $d = $c.Objetivo - $c.Mostrado
    if ([math]::Abs($d) -lt 0.002) { $c.Mostrado = $c.Objetivo } else { $c.Mostrado = $c.Mostrado + [math]::Max($d * 0.12, [math]::Min($d, 0.002)) }
    $ui.CargaBarra.Width = $AnchoBarra * $c.Mostrado
    $ui.CargaPct.Text = ([string][int][math]::Floor($c.Mostrado * 100)) + '%'
    if ($c.Cerrar -and ($c.Mostrado -ge 0.999)) {
        $c.Cerrar = $false
        $animTimer.Stop()
        Desvanecer-Carga
    }
})

# Intro: la tarjeta arranca invisible y chica, y crece hasta su tamano con un pequeno rebote.
# Despues aparece lo de adentro, de a una cosa por vez, subiendo un poco.
function Intro-Carga {
    $cj = $ui.CargaCaja
    $rebote = New-Object Windows.Media.Animation.BackEase
    $rebote.EasingMode = 'EaseOut'; $rebote.Amplitude = 0.3
    foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $an = [Windows.Media.Animation.DoubleAnimation]::new(0.6, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(700)))
        $an.EasingFunction = $rebote
        $cj.RenderTransform.BeginAnimation($pr, $an)
    }
    $op = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(500)))
    $op.EasingFunction = $script:Suave
    $cj.BeginAnimation([Windows.UIElement]::OpacityProperty, $op)
    $n = 0
    foreach ($h in @($cj.Child.Children)) {
        if ($h.Visibility -ne 'Visible') { continue }
        if (-not ($h.RenderTransform -is [Windows.Media.TranslateTransform])) { $h.RenderTransform = New-Object Windows.Media.TranslateTransform }
        $espera = [TimeSpan]::FromMilliseconds(200 + $n * 90)
        $fin = $espera + [TimeSpan]::FromMilliseconds(380)
        $a = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $a.FillBehavior = 'Stop'
        [void]$a.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)))
        [void]$a.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($espera)))
        [void]$a.KeyFrames.Add([Windows.Media.Animation.EasingDoubleKeyFrame]::new(1.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($fin), $script:Suave))
        $h.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
        $y = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $y.FillBehavior = 'Stop'
        [void]$y.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(14.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)))
        [void]$y.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(14.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($espera)))
        [void]$y.KeyFrames.Add([Windows.Media.Animation.EasingDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($fin), $script:Suave))
        $h.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $y)
        $n++
    }
}

# Al abrir la app la tarjeta muestra solo la marca, grande. Las demas cargas usan la tarjeta completa.
function Modo-Splash([bool]$si) {
    $v = $(if ($si) { 'Collapsed' } else { 'Visible' })
    $ui.CargaTitulo.Visibility = $v; $ui.CargaZona.Visibility = $v; $ui.CargaInfo.Visibility = $v
    $ui.CargaMarca.FontSize = $(if ($si) { 40 } else { 30 })
    # Abajo de la marca dice "Cargando" con los puntitos moviendose, para que se note que la app esta abriendo
    $ui.CargaSplash.Visibility = $(if ($si) { 'Visible' } else { 'Collapsed' })
    $ui.CargaSplashZona.Visibility = $ui.CargaSplash.Visibility
    if ($si) {
        $ui.CargaSplashTxt.Text = (Con-Enie 'Cargando'); $script:PuntosN = 0; $ui.CargaSplashPts.Text = ''; $puntosTimer.Start()
        # La barra avanza rapido al principio y despues mas lento (se completa cuando termina de buscar la actualizacion)
        $a = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 204.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(850)))
        $a.EasingFunction = [Windows.Media.Animation.CubicEase]::new()
        $a.EasingFunction.EasingMode = 'EaseOut'
        $ui.CargaSplashBarra.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $a)
    }
    else { $puntosTimer.Stop() }
}
# Al terminar, la barra se llena del todo mientras se va la tarjeta
function Llenar-Splash {
    if ($ui.CargaSplashZona.Visibility -ne 'Visible') { return }
    $a = [Windows.Media.Animation.DoubleAnimation]::new(240.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(220)))
    $ui.CargaSplashBarra.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $a)
}
$script:PuntosN = 0
$puntosTimer = New-Object Windows.Threading.DispatcherTimer
$puntosTimer.Interval = [TimeSpan]::FromMilliseconds(380)
$puntosTimer.Add_Tick({
    $script:PuntosN = ($script:PuntosN + 1) % 4
    $ui.CargaSplashPts.Text = ('.' * $script:PuntosN)
    if ($ui.CargaSplash.Visibility -ne 'Visible') { $puntosTimer.Stop() }
})

function Mostrar-Carga([string]$titulo, [bool]$conFade) {
    $script:DnsUlt = $null; $script:DnsFinHora = $null
    Mostrar-Dns $null
    Modo-Splash $false
    $c = $script:Carga
    $c.Objetivo = 0.0; $c.Mostrado = 0.0; $c.Cerrar = $false
    $ui.CargaBarra.Width = 0; $ui.CargaPct.Text = '0%'
    $ui.CargaTitulo.Text = (Con-Enie $titulo); $ui.CargaDetalle.Text = ''
    $ui.Carga.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
    # Si estaba saliendo, se corta la salida y vuelve a entrar
    $yaVisible = ($ui.Carga.Visibility -eq 'Visible') -and (-not $script:CargaSaliendo)
    $script:CargaSaliendo = $false
    $script:CargaVuelta++
    $ui.Carga.Visibility = 'Visible'
    if ($conFade -and -not $yaVisible) {
        $a = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(220)))
        $ui.Carga.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    } else { $ui.Carga.Opacity = 1 }
    if (-not $yaVisible) { Intro-Carga }
    $animTimer.Start()
}

function Poner-Progreso([double]$v, [string]$detalle) {
    if ($v -gt 1) { $v = 1 }
    if ($v -gt $script:Carga.Objetivo) { $script:Carga.Objetivo = $v }
    if ($null -ne $detalle) { $ui.CargaDetalle.Text = (Con-Enie $detalle) }
}

# Llena la barra hasta el final y despues se desvanece; $alCerrar corre cuando ya no se ve
function Cerrar-Carga([scriptblock]$alCerrar) {
    $script:Carga.AlCerrar = $alCerrar
    $script:Carga.Objetivo = 1.0
    $script:Carga.Cerrar = $true
    $animTimer.Start()
}

# Salida: lo mismo que la intro pero al reves. Lo de adentro se va de a uno (del ultimo al primero, bajando un poco),
# despues la tarjeta se achica y se desvanece, y recien ahi se va el fondo y aparecen los menus.
$script:CargaSaliendo = $false
$script:CargaVuelta = 0
function Animar-Salida($el, $tt, [double]$desdeY, [double]$hastaY, [int]$espera, [int]$ms) {
    $ini = [TimeSpan]::FromMilliseconds($espera)
    $fin = [TimeSpan]::FromMilliseconds($espera + $ms)
    $suave = New-Object Windows.Media.Animation.CubicEase
    $suave.EasingMode = 'EaseIn'
    $a = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    [void]$a.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new(1.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($ini)))
    [void]$a.KeyFrames.Add([Windows.Media.Animation.EasingDoubleKeyFrame]::new(0.0, [Windows.Media.Animation.KeyTime]::FromTimeSpan($fin), $suave))
    $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    if ($tt) {
        $y = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        [void]$y.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new($desdeY, [Windows.Media.Animation.KeyTime]::FromTimeSpan($ini)))
        [void]$y.KeyFrames.Add([Windows.Media.Animation.EasingDoubleKeyFrame]::new($hastaY, [Windows.Media.Animation.KeyTime]::FromTimeSpan($fin), $suave))
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $y)
    }
}

function Desvanecer-Carga {
    $script:CargaSaliendo = $true
    $vuelta = $script:CargaVuelta
    $cj = $ui.CargaCaja
    # 1) Lo de adentro, del ultimo al primero
    $hijos = @($cj.Child.Children | Where-Object { $_.Visibility -eq 'Visible' })
    [array]::Reverse($hijos)
    $n = 0
    foreach ($h in $hijos) {
        if (-not ($h.RenderTransform -is [Windows.Media.TranslateTransform])) { $h.RenderTransform = New-Object Windows.Media.TranslateTransform }
        Animar-Salida $h $h.RenderTransform 0 14 (150 + $n * 70) 260
        $n++
    }
    # 2) La tarjeta se achica (con el rebote al reves) y se desvanece
    $tCaja = 150 + [math]::Max($n - 1, 0) * 70 + 140
    $rebote = New-Object Windows.Media.Animation.BackEase
    $rebote.EasingMode = 'EaseIn'; $rebote.Amplitude = 0.3
    foreach ($pr in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $an = [Windows.Media.Animation.DoubleAnimation]::new(1.0, 0.6, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(520)))
        $an.BeginTime = [TimeSpan]::FromMilliseconds($tCaja)
        $an.EasingFunction = $rebote
        $cj.RenderTransform.BeginAnimation($pr, $an)
    }
    Animar-Salida $cj $null 0 0 ($tCaja + 120) 400
    # 3) Cuando la tarjeta ya no se ve, se va el fondo y entran los menus
    $a = [Windows.Media.Animation.DoubleAnimation]::new(1.0, 0.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(420)))
    $a.BeginTime = [TimeSpan]::FromMilliseconds($tCaja + 520)
    $a.EasingFunction = $script:Suave
    $script:CargaFinVuelta = $vuelta
    $a.Add_CurrentStateInvalidated({
        # Arranca la entrada de los menus justo cuando empieza a irse el fondo
        if (($this.CurrentState -eq 'Active') -and $script:CargaSaliendo -and ($script:CargaFinVuelta -eq $script:CargaVuelta) -and (-not $script:MenusEntrando)) {
            $script:MenusEntrando = $true
            Entrar-Menus
        }
    })
    $a.Add_Completed({
        $script:MenusEntrando = $false
        # Si mientras salia se volvio a abrir la carga, no se cierra
        if ((-not $script:CargaSaliendo) -or ($script:CargaFinVuelta -ne $script:CargaVuelta)) { return }
        $script:CargaSaliendo = $false
        $ui.Carga.Visibility = 'Collapsed'
        $ui.Carga.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
        $ui.Carga.Opacity = 1
        $f = $script:Carga.AlCerrar
        $script:Carga.AlCerrar = $null
        if ($f) { & $f }
    })
    $ui.Carga.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
}

# Los menus entran suave: la barra de la izquierda desde el costado, la pagina desde abajo y sus cajas de a una
$script:MenusEntrando = $false
function Entrar-Menus {
    $dur = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(460))
    $o1 = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, $dur); $o1.EasingFunction = $script:Suave
    $ui.Barra.BeginAnimation([Windows.UIElement]::OpacityProperty, $o1)
    $x1 = [Windows.Media.Animation.DoubleAnimation]::new(-28.0, 0.0, $dur); $x1.EasingFunction = $script:Suave
    $ui.Barra.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $x1)
    $o2 = [Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, $dur); $o2.EasingFunction = $script:Suave
    $o2.BeginTime = [TimeSpan]::FromMilliseconds(80)
    $ui.Contenido.Opacity = 0
    $ui.Contenido.BeginAnimation([Windows.UIElement]::OpacityProperty, $o2)
    $y2 = [Windows.Media.Animation.DoubleAnimation]::new(18.0, 0.0, $dur); $y2.EasingFunction = $script:Suave
    $y2.BeginTime = [TimeSpan]::FromMilliseconds(80)
    $ui.Contenido.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $y2)
    if ($Paginas[$script:Pagina]) { Desplegar $Paginas[$script:Pagina] }
    if (-not $script:InicioAnotado) {
        $script:InicioAnotado = $true
        $script:EnIntro = $false
        Marca-Inicio 'entran los menus'
        try { [IO.File]::WriteAllLines((Join-Path $env:ProgramData 'Brio\tiempos_inicio.txt'), [string[]]$TiemposInicio.ToArray()) } catch { }
    }
}

# ------------------------------------------------------------
# Leer el estado de Windows (en segundo plano) y actualizar las etiquetas
# ------------------------------------------------------------
$script:Lectura = $null
$script:DespuesLectura = $null
$script:EstadoLeido = ''
$lecturaTimer = New-Object Windows.Threading.DispatcherTimer
$lecturaTimer.Interval = [TimeSpan]::FromMilliseconds(40)
# Cuanto se espera, en total, a los hilos que se quedan atras; y cuanto puede estar la barra sin avanzar antes de cortar
$LecturaEsperaMs = 25000
$LecturaTopeMs = 90000
$script:LecturaSaltar = @()
$script:LecturaAviso = ''
$script:LecturaTrabada = $false

# $fondo: se lee sin mostrar nada (al abrir la app, mientras estas en Inicio), asi Debloat y Gaming abren al toque
# $solo: despues de aplicar o restablecer se vuelven a leer solo esas opciones (claves 'Gaming|afi'); las demas tarjetas quedan
# como estaban. Sin $solo se lee todo (al abrir la app y con "Volver a leer los ajustes").
function Refrescar-Estado([scriptblock]$despues, [bool]$fondo = $false, [string[]]$solo = $null) {
    # Si todavia no se leyo Windows entero, no hay con que completar lo demas: se lee todo
    if (($null -ne $solo) -and (-not $script:Leido)) { $solo = $null }
    if ($script:Lectura) {
        # Ya se esta leyendo de fondo y algo pide leer de nuevo (por ejemplo, terminaste de aplicar): al terminar se vuelve a leer
        if ($script:LecturaFondo -and (-not $fondo)) { $script:LecturaOtraVez = $true; $script:LecturaOtraSolo = $solo; $script:DespuesLectura = $despues; Mostrar-LecturaFondo }
        return
    }
    $script:DespuesLectura = $despues
    $script:LecturaFondo = $fondo
    $parcial = ($null -ne $solo)
    if (-not $fondo) {
        Bloquear $true
        Mostrar-Carga $(if ($parcial) { 'Revisando lo que cambiaste' } else { 'Leyendo como esta tu Windows' }) $true
    }
    $lista = @()
    foreach ($k in @($script:Pills.Keys)) {
        if (-not $Chequeos.ContainsKey($k)) { continue }
        if ($parcial -and ($solo -notcontains $k)) { continue }
        $lista += @{ Clave = $k; Titulo = [string]$TitulosChequeo[$k]; Codigo = $Chequeos[$k].ToString() }
    }
    # Leyendo solo lo que cambiaste no se buscan juegos nuevos: si aparece uno, se suma a tu lista y se vuelve a aplicar
    # la prioridad y la afinidad, que no tocaste. Eso queda para la lectura entera.
    $sync = [hashtable]::Synchronized(@{ Info = $null; Hecho = 0; Total = ($lista.Count + 5); Paso = ''; Listo = $false; Resultados = $null; Prio = @(); TareaAfi = $false; FuncCpu = $FuncCpu; Cpu = $null; FuncJuegos = $(if ($parcial) { '' } else { $FuncJuegos }); Juegos = $null; EsperaMs = $LecturaEsperaMs; Saltar = @($script:LecturaSaltar) })
    $sync.Solo = $parcial
    $sync.Titulos = @($lista | ForEach-Object { $_.Titulo })
    $sync.Parcial = [hashtable]::Synchronized(@{}); $sync.EnCurso = [hashtable]::Synchronized(@{})
    $sync.SinRespuesta = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList))
    if ($fondo -and (-not $script:LecturaMarcada)) { Marca-Inicio 'empieza la lectura de Windows' }
    $ps = [powershell]::Create()
    [void]$ps.AddScript($CodigoLectura).AddArgument($FuncLectura).AddArgument($lista).AddArgument($sync)
    $script:Lectura = @{ PS = $ps; Handle = $ps.BeginInvoke(); Sync = $sync; Hecho = -1; Quieta = [Diagnostics.Stopwatch]::StartNew() }
    $lecturaTimer.Start()
}

# Si entras a una pagina de ajustes mientras se lee de fondo, se muestra la pantalla de carga hasta que termine
function Mostrar-LecturaFondo {
    if (-not ($script:Lectura -and $script:LecturaFondo)) { return }
    $script:LecturaFondo = $false
    Bloquear $true
    Mostrar-Carga 'Leyendo como esta tu Windows' $true
}
$script:LecturaFondo = $false
$script:LecturaOtraVez = $false
$script:EnIntro = $false
$script:LecturaMarcada = $false

$lecturaTimer.Add_Tick({
    $l = $script:Lectura
    if (-not $l) { $lecturaTimer.Stop(); return }
    $s = $l.Sync
    if (-not $script:LecturaFondo) {
        $paso = $(if ($s.Paso) { (Traducir 'Revisando: ') + (Traducir ([string]$s.Paso)) } else { '' })
        # Leyendo solo lo que cambiaste: abajo salen solo esas opciones (los pasos de los datos de la PC no se nombran)
        if ($s.Solo -and (@($s.Titulos) -notcontains [string]$s.Paso)) { $paso = $null }
        Poner-Progreso (0.95 * $s.Hecho / [math]::Max($s.Total, 1)) $paso
    }
    if (-not $l.Handle.IsCompleted) {
        if ($s.Hecho -ne $l.Hecho) { $l.Hecho = $s.Hecho; $l.Quieta.Restart() }
        if ($l.Quieta.ElapsedMilliseconds -lt $LecturaTopeMs) { return }
        # Ultimo recurso: se trabo el hilo principal de la lectura. Se sigue con lo que haya llegado
        $lecturaTimer.Stop()
        try { [void]$l.PS.BeginStop($null, $null) } catch { }
        $script:LecturaTrabada = $true
        $s = Cortar-Lectura $s
    } else {
        # De fondo: lo leido se vuelca cuando la app se libera y ya entraron los menus (si no, la intro se trabaria al poner las etiquetas)
        if ($script:LecturaFondo -and ($script:Ocupado -or $script:EnIntro)) { return }
        $lecturaTimer.Stop()
        try { $l.PS.EndInvoke($l.Handle) | Out-Null } catch { }
        try { $l.PS.Dispose() } catch { }
    }
    $script:Lectura = $null
    # Mientras se leia de fondo aplicaste algo: lo leido puede estar viejo, se lee otra vez
    if ($script:LecturaOtraVez) { $script:LecturaOtraVez = $false; $sol = $script:LecturaOtraSolo; $script:LecturaOtraSolo = $null; Refrescar-Estado $script:DespuesLectura $false $sol; return }
    $script:UltLecturaSolo = [bool]$s.Solo
    Aplicar-Lectura $s
    if (-not $script:LecturaMarcada) {
        $script:LecturaMarcada = $true
        Marca-Inicio 'lectura de Windows lista'
        if ($script:InicioAnotado) { try { [IO.File]::WriteAllLines((Join-Path $env:ProgramData 'Brio\tiempos_inicio.txt'), [string[]]$TiemposInicio.ToArray()) } catch { } }
    }
    if ($script:LecturaFondo) {
        # De fondo: queda todo listo sin mostrar nada (los juegos nuevos se suman cuando entres a una pagina de ajustes)
        $script:LecturaFondo = $false
        Actualizar-Bloqueos
        if ($script:Pagina -in $PagAjustes) { $ui.Estado.Text = (Texto-Leido $script:Pagina) }
        return
    }
    $ui.CargaDetalle.Text = (Con-Enie 'Listo')
    Cerrar-Carga {
        Bloquear $false
        $ui.Estado.Text = $(if ($script:Pagina -in $PagAjustes) { Texto-Leido $script:Pagina } else { '' })
        Actualizar-Bloqueos
        $f = $script:DespuesLectura
        $script:DespuesLectura = $null
        if ($f) { & $f }
        # Despues de aplicar (lectura solo de lo que cambiaste) no se aplica nada mas por su cuenta
        if (($script:JuegosNuevos -gt 0) -and (-not $script:UltLecturaSolo)) { $progTimer.Start() }
    }
})

# Arma con lo que llego una lectura que no termino, y anota donde se quedo
function Cortar-Lectura($s) {
    $res = @{}
    try { foreach ($c in @($s.Parcial.Keys)) { $res[$c] = $s.Parcial[$c] } } catch { }
    $sin = @()
    try { $sin = @($s.SinRespuesta) + @($s.EnCurso.Keys) } catch { }
    if ($sin.Count -eq 0) { $sin = @('lectura principal') }
    try { [IO.File]::WriteAllLines((Join-Path $env:ProgramData 'Brio\tiempos_lectura.txt'), [string[]]@(('Lectura de Windows cortada (' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ')'), ('Sin respuesta: ' + ($sin -join ', ')))) } catch { }
    return @{ Resultados = $res; Info = $s.Info; Juegos = $s.Juegos; Cpu = $s.Cpu; Prio = @($s.Prio); TareaAfi = $s.TareaAfi; SinRespuesta = $sin; Solo = $s.Solo }
}

# Lo que cambia la afinidad y la Game Bar con TU procesador (lo calcula el .bat de gaming)
function Actualizar-Cpu($cpu) {
    $script:CpuLeida = $cpu
    foreach ($ct in $script:CpuTxt.Values) { $ct.Inlines.Clear(); $ct.Visibility = 'Collapsed' }
    if ($script:XbIcono) { $script:XbIcono.Visibility = 'Collapsed'; $script:XbIcono.ToolTip = $null }
    if (-not $cpu) { return }
    $a = $script:CpuTxt['afi']
    if ($a -and $cpu.Afi) {
        # Celeste, igual que "Que hace"
        Agregar-Linea $a 'Con tu procesador: ' '#60A5FA' ($cpu.Nombre + ' - cambio ' + $cpu.Afi.Nivel)
        Agregar-Linea $a 'Puede mejorar: ' '#81C995' $cpu.Afi.Favor
        Agregar-Linea $a 'Puede empeorar: ' '#F28B82' $cpu.Afi.Contra
        Agregar-Linea $a 'Conviene: ' '#E5B567' $cpu.Afi.Recom
        $a.Visibility = 'Visible'
    }
    $g = $script:CpuTxt['xb']
    if ($g -and $cpu.Gb) {
        if ($cpu.Gb.Aviso) {
            Agregar-Linea $g ($Aviso + ' Atencion: ') '#E5B567' $cpu.Gb.Aviso
            if ($script:XbIcono) { $script:XbIcono.ToolTip = (Con-Enie $cpu.Gb.Aviso); $script:XbIcono.Visibility = 'Visible' }
        }
        Agregar-Linea $g 'Con tu procesador: ' '#60A5FA' $cpu.Gb.Texto
        $g.Visibility = 'Visible'
    }
}

function Aplicar-Lectura($s) {
    $res = $s.Resultados
    $sin = @($s.SinRespuesta)
    $script:LecturaSaltar = @(@($script:LecturaSaltar) + @($sin | Where-Object { $_ -in 'Disco', 'Recall' }) | Select-Object -Unique)
    $script:LecturaAviso = $(if ($sin.Count -gt 0) { ' Windows no respondio una parte de la lectura; el resto se leyo igual.' } else { '' })
    if ($null -ne $s.Juegos) { $script:JuegosDet = @($s.Juegos) }
    $script:NoDisp = Calcular-NoDisp $s.Info $s.Cpu
    try { Actualizar-Insignias } catch { }
    $script:DrvFalta = @{}
    if ($s.Info -and $s.Info.DrvFalta) { foreach ($k in $s.Info.DrvFalta.Keys) { if (-not $script:NoDisp.ContainsKey($k)) { $script:DrvFalta[$k] = $s.Info.DrvFalta[$k] } } }
    # Lectura solo de lo que cambiaste: las demas opciones no se leyeron y quedan como estaban
    $solo = [bool]$s.Solo
    if ((-not $solo) -or ($null -eq $script:Estados)) { $script:Estados = @{} }
    $viejos = @($(if ($solo) { @($script:Viejas | Where-Object { $_ -and (-not ($res -and $res.ContainsKey($_))) }) }))
    $apl = 0; $tot = 0
    $porPag = @{}
    foreach ($k in @($script:Pills.Keys)) {
        if ($solo -and (-not ($res -and $res.ContainsKey($k)))) {
            # No se volvio a leer: su tarjeta no se toca, solo cuenta para los totales
            $est = $script:Estados[$k]
            $pg = ($k -split '\|')[0]
            if (-not $porPag.ContainsKey($pg)) { $porPag[$pg] = @{ A = 0; T = 0; N = 0 } }
            if ($script:NoDisp.ContainsKey($k)) { $porPag[$pg].N++ }
            elseif ($null -ne $est) { $porPag[$pg].T++; $tot++; if ($est) { $porPag[$pg].A++; $apl++ } }
            continue
        }
        $est = $null
        if ($res -and $res.ContainsKey($k)) { $est = $res[$k] }
        # Contador: queda aplicada cuando no falta nada
        $cont = $null
        if ($est -is [hashtable]) { $cont = $est; $est = $(if ($cont.ContainsKey('Celeste') -and $cont.Celeste) { [int]$cont.Hechas -ge [int]$cont.Total } else { ([int]$cont.Quedan -eq 0) }) }
        # Desactualizada = la puso una version vieja del script: cuenta como sin aplicar, asi al aplicarla se pone la nueva
        $vieja = (($est -is [string]) -and ($est -eq 'vieja'))
        if ($vieja) { $est = $false; $viejos += $k }
        $script:Estados[$k] = $est
        $pg = ($k -split '\|')[0]
        if (-not $porPag.ContainsKey($pg)) { $porPag[$pg] = @{ A = 0; T = 0; N = 0 } }
        if ($script:NoDisp.ContainsKey($k)) { $porPag[$pg].N++ }
        elseif ($null -ne $est) { $porPag[$pg].T++; if ($est) { $porPag[$pg].A++ } }
        if ($script:NoDisp.ContainsKey($k)) {
            $pb = $script:Pills[$k]
            $pb.Visibility = 'Visible'; $pb.Background = (Pincel '#35353C'); $pb.Child.Foreground = (Pincel '#9AA0A6'); $pb.Child.Text = (Con-Enie 'No compatible')
            continue
        }
        Poner-Pill $script:Pills[$k] $est
        if ($cont -and ([int]$cont.Total -gt 0)) { Poner-Conteo $script:Pills[$k] $cont }
        if ($vieja) { Poner-Vieja $script:Pills[$k] }
        if ($script:DrvFalta.ContainsKey($k)) {
            $pb = $script:Pills[$k]
            $pb.Visibility = 'Visible'; $pb.Background = (Pincel '#33213A'); $pb.Child.Foreground = (Pincel $ColorDrv); $pb.Child.Text = (Con-Enie 'Faltan drivers')
            $pb.ToolTip = (Con-Enie ($script:DrvFalta[$k] + '.'))
        }
        if ($null -ne $est) { $tot++; if ($est) { $apl++ } }
    }
    if ($script:PrioTexto) {
        $pr = @($s.Prio)
        $script:PrioTexto.Text = $(if ($pr.Count -gt 0) { (Con-Enie 'Con prioridad alta ahora: ') + ($pr -join ', ') } else { '' })
    }
    if ($script:AfiTexto) {
        $ac = Afi-Config
        $script:AfiTexto.Text = $(if ($ac['desc'] -and $s.TareaAfi) { (Con-Enie 'Activa: ') + (Con-Enie $ac['desc']) } else { '' })
    }
    Actualizar-Cpu $s.Cpu
    Actualizar-Resumenes
    Actualizar-Version
    Actualizar-InfoPC $s.Info
    if ($s.Info) { $script:DatosPC = $s.Info }
    Actualizar-Perfiles
    if ($res) {
        $script:EstadoLeido = ('Windows leido: ' + $apl + ' ' + (Con-Enie 'de') + ' ' + $tot + ' opciones ya estan aplicadas.')
        $script:EstadoLeido += (No-Compatibles $script:NoDisp.Count) + $script:LecturaAviso
        $script:LeidoPag = $porPag
    }
    else { $script:EstadoLeido = 'No se pudo leer el estado de Windows. Proba con "Volver a leer los ajustes".'; $script:LeidoPag = $null }
    $script:Leido = $true
    # Partes de BrioFondo (afinidad, RAM, temporizador, teclado, modo foco, puntero) con un programa viejo: se actualizan solas.
    # Tambien pasa los programas sueltos de versiones anteriores (BrioTimer, BrioRAM...) a BrioFondo.
    $script:Viejas = @($viejos)
    try { Actualizar-IconosViejas } catch { }
    try { Actualizar-Viejos } catch { }
    # Eso solo con la lectura entera: despues de aplicar algo no se pone a actualizar otras cosas por su cuenta
    if (-not $solo) {
        $script:ProgViejos = @(Viejas-Solas $viejos)
        if ((($script:ProgViejos.Count -gt 0) -and (-not $script:ProgActualizados)) -or ($script:JuegosNuevos -gt 0)) { $progTimer.Start() }
    }
    if (Test-Path -LiteralPath $script:FondoAvisoRuta) { $avisoTimer.Start() }
}

# Aviso que dejo BrioFondo (se cerro con un antitrampas activo y dice que parte es la mas probable): la notificacion puede
# no verse con el juego en pantalla completa, asi que la app lo muestra una vez, apenas queda libre, y lo borra
$script:FondoAvisoRuta = Join-Path $BrioDir 'fondo_aviso.txt'
function Mostrar-AvisoFondo {
    $f = $script:FondoAvisoRuta
    if (-not (Test-Path -LiteralPath $f)) { return $false }
    $l = @()
    try { $l = @([IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8)) } catch { }
    # Si no se puede borrar, no se muestra: si no, saldria cada vez que se abre la app
    try { Remove-Item -LiteralPath $f -Force -ErrorAction Stop } catch { return $false }
    if ($l.Count -lt 3) { return $false }
    $cuando = $l[0]
    try { $cuando = ([datetime]::ParseExact($l[0], 'yyyy-MM-dd HH:mm', $null)).ToString('dd/MM HH:mm') } catch { }
    Avisar $l[1] ($cuando + ' - ' + ((@($l | Select-Object -Skip 2)) -join ' '))
    return $true
}
$avisoTimer = New-Object Windows.Threading.DispatcherTimer
$avisoTimer.Interval = [TimeSpan]::FromSeconds(2)
$avisoTimer.Add_Tick({
    if ($script:Ocupado -or $script:Lectura -or ($win.OwnedWindows.Count -gt 0)) { return }
    $avisoTimer.Stop()
    try { [void](Mostrar-AvisoFondo) } catch { }
})

# Opciones "Desactualizada" (las puso una version anterior de Brio) que se actualizan solas al abrir: todas menos las que necesitan
# algo tuyo, que siguen con el aviso amarillo hasta que las apliques: drivers que faltan, las que eligen de una lista (apps,
# servicios, inicio, drivers viejos) y las que borran partes de Windows sin vuelta atras.
function Viejas-Solas($viejas) {
    return @($viejas | Where-Object {
        ($_ -like 'Debloat|*' -or $_ -like 'Gaming|*') -and (-not $script:DrvFalta.ContainsKey($_)) -and (-not $script:NoDisp.ContainsKey($_)) -and
        (-not $SinVuelta.Contains($_)) -and ($_ -notin 'Debloat|ini', 'Debloat|db', 'Debloat|rsv', 'Debloat|dold', 'Debloat|dball')
    })
}

# Las copias de los scripts que usa la tarea BrioJuegos (suma tus juegos nuevos con Brio cerrado) se ponen al dia si Brio se actualizo
function Juegos-Auto-Refrescar {
    $d = Join-Path $BrioDir 'juegos'
    if (-not (Test-Path -LiteralPath (Join-Path $d 'autojuegos.ps1'))) { return }
    foreach ($par in @(@($Rutas.Comun, 'Comun.ps1'), @($Rutas.Gaming, 'Gaming.ps1'))) {
        $x = Join-Path $d $par[1]
        if ((-not (Test-Path -LiteralPath $x)) -or ((Get-FileHash -LiteralPath $par[0]).Hash -ne (Get-FileHash -LiteralPath $x).Hash)) { Copy-Item -LiteralPath $par[0] -Destination $x -Force -ErrorAction SilentlyContinue }
    }
}

# Apenas termina de leer Windows y la app queda libre (sin carteles abiertos ni otra tarea corriendo), en una sola pasada:
#  - las opciones Desactualizadas se aplican de nuevo con la version de ahora (una vez por sesion: si fallara, no queda en un bucle
#    y la tarjeta sigue diciendo "Desactualizada")
#  - si se instalaron juegos desde la ultima vez, las opciones activas con lista de juegos se vuelven a aplicar con la lista nueva
$script:ProgActualizados = $false
$progTimer = New-Object Windows.Threading.DispatcherTimer
$progTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$progTimer.Add_Tick({
    if ($script:Ocupado -or $script:Lectura -or ($win.OwnedWindows.Count -gt 0)) { return }
    $progTimer.Stop()
    try { Juegos-Auto-Refrescar } catch { }
    $v = @{ Debloat = @{}; Gaming = @{} }
    $hoy = @()
    if ((-not $script:ProgActualizados) -and ($script:ProgViejos.Count -gt 0)) {
        $script:ProgActualizados = $true
        $hoy = @($script:ProgViejos)
        foreach ($k in $hoy) { $pg, $id = $k -split '\|'; $v[$pg]['XR_' + $id] = 'S' }
    }
    $nn = $script:JuegosNuevos; $script:JuegosNuevos = 0
    if ($nn -gt 0) { foreach ($id in (Listas-Activas @('pri', 'afi', 'qos', 'fso'))) { $v.Gaming['XR_' + $id] = 'S' } }
    # Cada una con su lista de juegos o su dato guardado; si le falta (lista vacia, sin velocidad base), no se toca
    Vars-Listas $v.Gaming $false
    $tareas = @()
    foreach ($pg in 'Debloat', 'Gaming') {
        $c = @($v[$pg].Keys | Where-Object { $_ -like 'XR_*' }).Count
        if ($c -gt 0) { $tareas += [pscustomobject]@{ Nombre = $(if ($pg -eq 'Debloat') { 'Debloat y privacidad' } else { 'Zona gamer' }); Ruta = $Rutas[$pg]; Vars = $v[$pg]; Cambios = $c; Visible = $false; Tipo = 'auto' } }
    }
    $nv = @($hoy | Where-Object { $v[($_ -split '\|')[0]]['XR_' + ($_ -split '\|')[1]] -eq 'S' }).Count
    if ($tareas.Count -eq 0) {
        if ($nn -gt 0) { $ui.Estado.Text = [string]::Format((Con-Enie 'Se sumaron {0} juegos nuevos instalados a tus listas.'), $nn) }
        return
    }
    $partes = @()
    if ($nv -gt 0) { $partes += [string]::Format((Con-Enie 'Listo: se actualizaron solas {0} opciones que estaban Desactualizadas.'), $nv) }
    if ($nn -gt 0) { $partes += [string]::Format((Con-Enie 'Se sumaron {0} juegos nuevos instalados a tus listas y ya se aplicaron.'), $nn) }
    $tit = $(if ($nv -gt 0) { 'Actualizando lo que estaba Desactualizado' } else { 'Aplicando tus juegos nuevos' })
    Correr $tareas $false $tit
    if ($script:Corrida) { $script:Corrida.Aviso = ($partes -join ' ') }
})

# ------------------------------------------------------------
# Actualizaciones desde GitHub
# Al abrir, compara el version.txt de tu PC con el de GitHub. Si el de GitHub es mas nuevo,
# la pantalla de carga muestra el cartel amarillo.
# Al tocarlo baja la app y los scripts, reemplaza los viejos y abre la app de nuevo.
# ------------------------------------------------------------
$CodigoUpd = @'
param($lista, $sync, $bajar)
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$latin = [Text.Encoding]::GetEncoding(28591)

function Limpiar([string]$t) { return (($t -replace '^(\u00EF\u00BB\u00BF|\uFEFF)', '') -split "`r?`n")[0].Trim() }
function Bajar([string]$remoto, [int]$espera, [double]$desde, [double]$peso) {
    $rq = [Net.HttpWebRequest]::Create($sync.Base + $remoto + '?nc=' + [DateTime]::UtcNow.Ticks)
    $rq.Timeout = $espera; $rq.ReadWriteTimeout = $espera; $rq.UserAgent = 'Brio'
    $rs = $rq.GetResponse()
    try {
        $len = $rs.ContentLength
        $st = $rs.GetResponseStream(); $ms = New-Object IO.MemoryStream; $buf = New-Object byte[] 65536
        while (($r = $st.Read($buf, 0, $buf.Length)) -gt 0) {
            $ms.Write($buf, 0, $r)
            if (($peso -gt 0) -and ($len -gt 0)) { $sync.Prog = $desde + $peso * [math]::Min(1.0, $ms.Length / $len) }
        }
        # Si se corto internet a mitad de camino llega un archivo cortado: no se usa
        if (($len -gt 0) -and ($ms.Length -ne $len)) { throw ('la descarga de ' + $remoto + ' llego incompleta') }
        return $latin.GetString($ms.ToArray())
    } finally { $rs.Close() }
}

# Otras ventanas de esta app (otra copia abierta, una herramienta en su consola o el .bat) que tengan algo de la carpeta.
# Esta misma app ($PID) no se toca: se cierra sola al terminar de actualizar.
function Cerrar-Propios {
    foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe' OR Name='cmd.exe'" -ErrorAction SilentlyContinue)) {
        if (($p.ProcessId -ne $PID) -and ([string]$p.CommandLine).IndexOf($sync.Raiz, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop } catch { }
        }
    }
}
# Un antivirus revisando el archivo lo bloquea un momento: se reintenta. Si sigue bloqueado, se cierran las otras
# ventanas de la app y se prueba de nuevo. Si igual no se puede, falla (y se vuelve todo atras).
function Copiar([string]$de, [string]$a) {
    for ($n = 0; ; $n++) {
        try { [IO.File]::Copy($de, $a, $true); return }
        catch {
            if ($n -ge 5) { throw }
            if ($n -eq 2) { Cerrar-Propios }
            Start-Sleep -Milliseconds 500
        }
    }
}

if (-not $bajar) {
    # Buscar: compara el texto del version.txt de tu PC con el de GitHub
    $local = ''
    if (Test-Path -LiteralPath $sync.VerLocal) { try { $local = Limpiar ([IO.File]::ReadAllText($sync.VerLocal)) } catch { } }
    $remota = ''
    try { $remota = Limpiar (Bajar 'version.txt' 4000 0 0) } catch { }
    # Un wifi con pagina de inicio de sesion (hotel, bar) devuelve su HTML: si no parece un numero de version, se ignora
    if ($remota -notmatch '^[vV]?\d+(\.\d+){1,3}$') { $remota = '' }
    $sync.Local = $local
    $sync.Remota = $remota
    # Avisa siempre que tu version no sea la misma que la de GitHub (mas vieja o mas nueva).
    # Mas nueva pasa cuando cambiaste el version.txt y todavia no lo subiste: el cartel lo dice distinto.
    $sync.Hay = [bool]($remota -and ($remota -ne $local))
    $vr = $null; $vl = $null
    $sync.TuyaMasNueva = ($remota -and [version]::TryParse(($remota -replace '^[vV]', ''), [ref]$vr) -and [version]::TryParse(($local -replace '^[vV]', ''), [ref]$vl) -and ($vl -gt $vr))
    $sync.Listo = $true
    # Mantiene vivo el contador de descargas de la pagina (solo lo lee, no suma ni manda datos).
    # Se manda sin esperar la respuesta: si esa pagina anda lenta, la app no tarda mas en abrir.
    try {
        $rc = [Net.HttpWebRequest]::Create('https://abacus.jasoncameron.dev/get/011xuca/brio-instalaciones')
        $rc.Timeout = 3000; $rc.ReadWriteTimeout = 3000; $rc.UserAgent = 'Brio'
        [void]$rc.BeginGetResponse($null, $null)
    } catch { }
    return
}

# Descargar: baja todo a archivos .nuevo y recien al final reemplaza los viejos (el version.txt ultimo)
$listos = @()
try {
    $cant = [math]::Max(@($lista).Count, 1); $i = 0
    foreach ($a in $lista) {
        $sync.Paso = $a.Nombre
        # Los opcionales (los idiomas) se saltean si todavia no estan en GitHub
        try { $txt = Bajar $a.Remoto 30000 ($i / $cant) (1.0 / $cant) } catch { if ($a.Opc) { $i++; continue }; throw }
        if (($txt.Length -lt 1) -or (($a.Remoto -match '(?i)\.(ps1|bat)$') -and ($txt.Length -lt 100))) { if ($a.Opc) { $i++; continue }; throw ('lo que llego de GitHub para ' + $a.Nombre + ' no es el archivo esperado') }
        # Un .ps1 con errores de escritura dejaria la app sin abrir: se revisa antes de guardarlo
        if ($a.Remoto -match '(?i)\.ps1$') {
            $errPs = $null
            [void][Management.Automation.Language.Parser]::ParseInput($txt, [ref]$null, [ref]$errPs)
            if (@($errPs).Count -gt 0) { throw ('lo que llego de GitHub para ' + $a.Nombre + ' tiene errores') }
        }
        $tmp = $a.Local + '.nuevo'
        $dd = Split-Path -Parent $tmp
        if (-not (Test-Path -LiteralPath $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
        # Los de texto con saltos de linea de Windows; los demas (por ejemplo imagenes) tal cual llegan
        if ($a.Remoto -match '(?i)\.(ps1|bat|cmd|txt)$') { $txt = $txt -replace '\r?\n', "`r`n" }
        [IO.File]::WriteAllText($tmp, $txt, $latin)
        $listos += [pscustomobject]@{ Tmp = $tmp; Local = $a.Local }
        $i++
    }
    $tmp = $sync.VerLocal + '.nuevo'
    [IO.File]::WriteAllText($tmp, ($sync.Remota + "`r`n"), $latin)
    $listos += [pscustomobject]@{ Tmp = $tmp; Local = $sync.VerLocal }
    $sync.Paso = 'reemplazando la version vieja'
    # Copy en vez de Move-Item: si el destino esta abierto por otro proceso (ej. el .bat en cmd), Move-Item falla con "Cannot create a file when that file already exists"
    # Antes de pisar cada archivo se guarda una copia (.viejo). Si uno no se puede reemplazar (abierto por otro programa,
    # antivirus, sin permiso), se vuelven a poner los viejos: la app nunca queda mitad nueva y mitad vieja.
    $hechos = @()
    try {
        foreach ($l in $listos) {
            $bak = $null
            if ([IO.File]::Exists($l.Local)) {
                # Uno de solo lectura no se deja pisar
                [IO.File]::SetAttributes($l.Local, [IO.FileAttributes]::Normal)
                $bak = $l.Local + '.viejo'
                Copiar $l.Local $bak
            }
            $hechos += [pscustomobject]@{ Local = $l.Local; Bak = $bak }
            Copiar $l.Tmp $l.Local
        }
    } catch {
        $err = $_
        foreach ($h in $hechos) {
            # Si alguno no se pudo devolver, su .viejo queda al lado para recuperarlo a mano
            try { if ($h.Bak) { [IO.File]::Copy($h.Bak, $h.Local, $true); [IO.File]::Delete($h.Bak) } else { [IO.File]::Delete($h.Local) } } catch { }
        }
        throw $err
    }
    foreach ($h in $hechos) { if ($h.Bak) { Remove-Item -LiteralPath $h.Bak -Force -ErrorAction SilentlyContinue } }
    foreach ($l in $listos) { Remove-Item -LiteralPath $l.Tmp -Force -ErrorAction SilentlyContinue }
} catch {
    foreach ($l in $listos) { Remove-Item -LiteralPath $l.Tmp -Force -ErrorAction SilentlyContinue }
    $sync.Error = $_.Exception.Message
}
$sync.Listo = $true
'@

$script:UpdRemota = ''
$script:UpdHay = $false
$script:UpdRun = $null
$script:Leido = $false
$updTimer = New-Object Windows.Threading.DispatcherTimer
$updTimer.Interval = [TimeSpan]::FromMilliseconds(40)

function Upd-Iniciar([bool]$bajar) {
    $base = 'https://raw.githubusercontent.com/' + $BrioRepo + '/' + $BrioRama + '/'
    $sync = [hashtable]::Synchronized(@{ Base = $base; Raiz = $Root; VerLocal = $VersionLocal; Remota = $script:UpdRemota; Local = ''; Hay = $false; Listo = $false; Prog = 0.0; Paso = ''; Error = $null })
    $ps = [powershell]::Create()
    [void]$ps.AddScript($CodigoUpd).AddArgument(@($ArchivosUpd)).AddArgument($sync).AddArgument($bajar)
    $script:UpdRun = @{ PS = $ps; Handle = $ps.BeginInvoke(); Sync = $sync; Bajar = $bajar; Desde = (Get-Date) }
    $updTimer.Start()
}

# Se llama al abrir la app (antes de leer Windows)
function Buscar-Actualizacion {
    if (-not $script:InicioAnotado) { $script:EnIntro = $true }
    Bloquear $true
    Mostrar-Carga 'Buscando actualizaciones' $false
    Modo-Splash $true
    Intro-Carga
    $script:SplashDesde = Get-Date
    if ((-not $BrioRepo) -or ($BrioRepo -like 'TU_USUARIO*')) { Fin-Splash; return }
    Upd-Iniciar $false
}

# La marca se ve por lo menos 0,9 segundos (para que se luzca la intro) y despues se va a los menus
$script:SplashTimer = New-Object Windows.Threading.DispatcherTimer
$script:SplashTimer.Add_Tick({
    # En la intro la barra grande no se ve: se da por llena para no esperar a que se complete de a poco
    $script:SplashTimer.Stop(); Llenar-Splash; $script:Carga.Mostrado = 1.0; Cerrar-Carga { Bloquear $false }
    Marca-Inicio 'empieza a irse la intro'
})
function Fin-Splash {
    $falta = 900 - ((Get-Date) - $script:SplashDesde).TotalMilliseconds
    $script:SplashTimer.Interval = [TimeSpan]::FromMilliseconds([math]::Max($falta, 1))
    $script:SplashTimer.Start()
}

function Upd-MostrarCartel([bool]$si) {
    $vis = $(if ($si) { 'Collapsed' } else { 'Visible' })
    $ui.CargaZona.Visibility = $vis; $ui.CargaInfo.Visibility = $vis
    $ui.UpdCarga.Visibility = $(if ($si) { 'Visible' } else { 'Collapsed' })
}

function Fin-Busqueda($s) {
    Marca-Inicio 'version de GitHub leida'
    $script:UpdHay = [bool]$s.Hay
    $script:UpdRemota = [string]$s.Remota
    if (-not $script:UpdHay) { Fin-Splash; return }
    Modo-Splash $false
    Poner-Version $true ([bool]$s.TuyaMasNueva)
    $tuya = $(if ($s.Local) { [string]$s.Local } else { 'sin version' })
    if ($s.TuyaMasNueva) {
        $t = 'Tenes una version mas nueva: la ' + $tuya + ', y la publicada es la ' + $script:UpdRemota
        $ui.UpdTitulo.Text = (Con-Enie $t)
        $ui.UpdTexto.Text = (Con-Enie 'Si tocas este cartel se baja la publicada y reemplaza la tuya.')
    } else {
        $t = 'Hay una actualizacion disponible: tenes la ' + $tuya + ' y la nueva es la ' + $script:UpdRemota
        $ui.UpdTitulo.Text = (Con-Enie $t)
        $ui.UpdTexto.Text = (Con-Enie 'Toca este cartel para descargarla. Se cierra esta version y se abre la nueva sola.')
    }
    $ui.UpdBarraTexto.Text = (Con-Enie ($t + '. Toca aca para actualizar.'))
    $animTimer.Stop()
    $ui.CargaTitulo.Text = (Con-Enie $(if ($s.TuyaMasNueva) { 'Tu version de Brio es distinta' } else { 'Hay una version nueva de Brio' }))
    Marcar-OP $ui.CargaTitulo
    $ui.CargaDetalle.Text = ''
    Upd-MostrarCartel $true
}

function Descargar-Actualizacion {
    if ($script:UpdRun -or $script:Lectura -or (-not $script:UpdHay)) { return }
    if ($script:Proc -and -not $script:Proc.HasExited) { Avisar 'Actualizar' 'Espera a que termine lo que se esta aplicando y despues toca el cartel azul.'; return }
    Upd-MostrarCartel $false
    Bloquear $true
    Mostrar-Carga 'Descargando la actualizacion' $true
    Upd-Iniciar $true
}

function Fin-Descarga($s) {
    if ($s.Error) {
        $script:UpdError = $s.Error
        Cerrar-Carga {
            $ui.BtnUpdBarra.Visibility = 'Visible'
            if (Confirmar 'No se pudo actualizar' ('No se pudo bajar la version nueva: ' + $script:UpdError + "`n`n" + 'Seguis usando esta version. Podes probar de nuevo con el cartel azul de arriba, o bajarla a mano desde las Releases de GitHub.') 'Abrir las Releases' '#60A5FA' 'Cerrar') { Abrir-Normal ('https://github.com/' + $BrioRepo + '/releases') }
            Bloquear $false
        }
        return
    }
    # Todo bajado y reemplazado: se abre la app nueva y se cierra esta
    $ui.CargaTitulo.Text = (Con-Enie 'Actualizacion lista')
    Poner-Progreso 1 'Abriendo la version nueva...'
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -WindowStyle Hidden -File "' + $AppPath + '"')
    $script:CierreTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CierreTimer.Interval = [TimeSpan]::FromMilliseconds(900)
    $script:CierreTimer.Add_Tick({ $script:CierreTimer.Stop(); Cerrar-Suave $true })
    $script:CierreTimer.Start()
}

$updTimer.Add_Tick({
    $u = $script:UpdRun
    if (-not $u) { $updTimer.Stop(); return }
    $s = $u.Sync
    if ($u.Bajar) { Poner-Progreso (0.95 * $s.Prog) $(if ($s.Paso) { 'Descargando: ' + $s.Paso } else { '' }) }
    else { Poner-Progreso ((1 - [math]::Exp(-((Get-Date) - $u.Desde).TotalSeconds / 1.5)) * 0.9) 'Buscando versiones nuevas' }
    # Al buscar alcanza con saber la version (Listo): no se espera a que termine lo demas.
    # Si la red se cuelga (DNS o proxy que no contestan), a los 8 segundos se abre igual, como si no hubiera version nueva.
    $colgado = (-not $u.Bajar) -and (((Get-Date) - $u.Desde).TotalSeconds -gt 8)
    if (-not ($u.Handle.IsCompleted -or ((-not $u.Bajar) -and $s.Listo) -or $colgado)) { return }
    if ($colgado -and -not $s.Listo) { $s.Hay = $false }
    $updTimer.Stop()
    if ($u.Handle.IsCompleted) {
        try { $u.PS.EndInvoke($u.Handle) | Out-Null } catch { if ($u.Bajar -and -not $s.Error) { $s.Error = $_.Exception.Message } }
        try { $u.PS.Dispose() } catch { }
    }
    $script:UpdRun = $null
    if ($u.Bajar) { Fin-Descarga $s } else { Fin-Busqueda $s }
})

$ui.BtnUpd.Add_Click({ Descargar-Actualizacion })
$ui.BtnUpdBarra.Add_Click({ Descargar-Actualizacion })
$ui.BtnUpdGit.Add_Click({ Abrir-Normal ('https://github.com/' + $BrioRepo + '/releases') })
$ui.BtnUpdNo.Add_Click({
    # Sigue con esta version: el cartel queda chiquito arriba por si despues queres actualizar
    Upd-MostrarCartel $false
    $ui.BtnUpdBarra.Visibility = 'Visible'
    Cerrar-Carga { Bloquear $false }
})

# ------------------------------------------------------------
# Correr scripts en modo app (uno atras de otro)
# Las opciones de Debloat, Gaming y Limpieza (aplicar y restablecer) corren ocultas y su progreso se ve en la pantalla de carga.
# Las de Herramientas abren la ventana negra porque te piden datos.
# ------------------------------------------------------------
$script:Cola = New-Object System.Collections.Generic.Queue[object]
$script:Proc = $null
$script:Tarea = $null
$script:Corrida = $null
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(300)

$Esc = [string][char]27
function Sin-Colores([string]$t) { return ($t -replace ($Esc + '\[[0-9;]*m'), '') }

# Lee la salida del script aunque el script la tenga abierta
function Leer-Salida([string]$f) {
    try {
        $fs = [IO.File]::Open($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        try { $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::GetEncoding(850)); return (Sin-Colores $sr.ReadToEnd()) } finally { $fs.Dispose() }
    } catch { return '' }
}

# Pasos de la limpieza: cuando aparece la linea, empieza el paso que sigue
# Pasos de la limpieza: @(texto que escribe el script, nombre del paso, variable que lo activa, 'F' = ese texto sale al TERMINAR el paso / 'I' = sale al EMPEZAR)
$PasosLimpieza = @(
    @('(?m)^Windows Update\s+encontrados', 'Cache de Windows Update', '', 'F'),
    @('(?m)^Temporales\s+encontrados', 'Archivos temporales', '', 'F'),
    @('(?m)^Errores, volcados y logs', 'Volcados y logs de errores', '', 'F'),
    @('(?m)^Restos de instalaciones', 'Restos de instalaciones y actualizaciones', '', 'F'),
    @('Windows\.old borrado\.|(?m)^XWOLD\|', 'Windows.old: siempre tarda mucho (de 5 a 20 minutos). No esta trabado', 'CLEAN_OLD', 'F'),
    @('(?m)^Apps \(Discord', 'Cache de Discord, Steam, Epic y Store', 'CLEAN_LAUNCH', 'F'),
    @('(?m)^Cache de navegadores', 'Cache de navegadores', 'CLEAN_BRW', 'F'),
    @('(?m)^Descargas \(todo\)', 'Carpeta Descargas', 'CLEAN_DL', 'F'),
    @('(?m)^Cache de video', 'Cache de shaders', 'CLEAN_GPU', 'F'),
    @('(?m)^Carpetas vacias borradas', 'Restos de apps desinstaladas', 'CLEAN_APPS', 'F'),
    @('Vaciando Visor de Eventos', 'Visor de Eventos', 'CLEAN_EVT', 'I'),
    @('Restableciendo Microsoft Store', 'Microsoft Store', '', 'I'),
    @('Restableciendo cache de resolucion DNS', 'DNS', '', 'I'),
    @('Limpiando componentes viejos', 'Componentes viejos de Windows (puede tardar varios minutos)', 'CLEAN_DISM', 'I'),
    @('Papelera de reciclaje vaciada', 'Papelera de reciclaje', 'CLEAN_BIN', 'F'),
    @('Borrando puntos de restauracion', 'Puntos de restauracion', 'CLEAN_RP', 'I'),
    @('RESULTADO FINAL', 'Terminando', '', 'I')
)

# Prueba de DNS en la pantalla de carga: lee lo que va escribiendo el .bat de gaming
# ("Probando Google...", "    Google: 12.3 ms") y lo muestra fila por fila.
$DnsNombres = @('Cloudflare', 'Google', 'Quad9', 'OpenDNS')
$script:DnsFilas = @{}
foreach ($dn in $DnsNombres) {
    $fila = New-Object Windows.Controls.DockPanel
    $fila.Margin = '0,4,0,0'
    $tv = Nuevo-Texto '' 12.5 '#5C6370' $true
    $tv.TextWrapping = 'NoWrap'
    [Windows.Controls.DockPanel]::SetDock($tv, 'Right')
    $fila.Children.Add($tv) | Out-Null
    $tn = Nuevo-Texto $dn 12.5 '#C3C8D0' $false
    $fila.Children.Add($tn) | Out-Null
    $ui.CargaDnsLista.Children.Add($fila) | Out-Null
    $script:DnsFilas[$dn] = @{ Nombre = $tn; Valor = $tv }
}

function Leer-Dns([string]$t) {
    $r = @{ Hechos = 0; Probando = ''; Ganador = ''; Ninguno = $false; Fin = $false; Filas = @{} }
    foreach ($dn in $DnsNombres) {
        $e = [regex]::Escape($dn)
        $m = [regex]::Match($t, '(?m)^\s+' + $e + ':\s*([\d.,]+)\s*ms')
        if ($m.Success) { $r.Filas[$dn] = @('ms', $m.Groups[1].Value); $r.Hechos++; continue }
        if ($t -match ('(?m)^\s+' + $e + ':\s*no responde')) { $r.Filas[$dn] = @('mal', ''); $r.Hechos++; continue }
        if ($t -match ('Probando ' + $e + '\.\.\.')) { $r.Filas[$dn] = @('prob', ''); $r.Probando = $dn; continue }
        $r.Filas[$dn] = @('espera', '')
    }
    $g = [regex]::Match($t, 'El mas rapido para tu conexion:\s*(\S+)')
    if ($g.Success) { $r.Ganador = $g.Groups[1].Value }
    $r.Ninguno = ($t -match 'Ningun DNS respondio')
    $r.Fin = $g.Success -or $r.Ninguno -or ($t -match 'no puede medir DNS') -or ($t -match 'No hay una placa de red conectada')
    return $r
}

function Mostrar-Dns($d) {
    if (-not $d) { if ($ui.CargaDns.Visibility -ne 'Collapsed') { $ui.CargaDns.Visibility = 'Collapsed' }; return }
    $ui.CargaDns.Visibility = 'Visible'
    $tit = 'Probando los DNS desde tu conexion'
    if ($d.Ganador) { $tit = 'El mas rapido para tu conexion: ' + $d.Ganador }
    elseif ($d.Ninguno) { $tit = 'Ningun DNS respondio a la prueba' }
    $ui.CargaDnsTitulo.Text = (Con-Enie $tit)
    foreach ($dn in $DnsNombres) {
        $f = $script:DnsFilas[$dn]; $e = $d.Filas[$dn]
        $gana = ($dn -eq $d.Ganador)
        switch ($e[0]) {
            'ms'   { $txt = $e[1] + ' ms'; $col = $(if ($gana) { '#81C995' } else { '#C3C8D0' }) }
            'mal'  { $txt = (Con-Enie 'no responde'); $col = '#F28B82' }
            'prob' { $txt = (Con-Enie 'probando...'); $col = '#E5B567' }
            default { $txt = (Con-Enie 'en espera'); $col = '#5C6370' }
        }
        $f.Valor.Text = $txt; $f.Valor.Foreground = (Pincel $col)
        $f.Nombre.FontWeight = $(if ($gana) { 'SemiBold' } else { 'Normal' })
        $f.Nombre.Foreground = (Pincel $(if ($gana) { '#81C995' } else { '#C3C8D0' }))
    }
}

function Limpiar-Variables {
    foreach ($v in @(Get-ChildItem Env: | Where-Object { ($_.Name -like 'XR_*') -or ($_.Name -like 'XSEL_*') })) { Remove-Item -LiteralPath ('Env:' + $v.Name) -ErrorAction SilentlyContinue }
    foreach ($n in 'XUCA_AUTO', 'PRIOJ', 'PRIOSYNC', 'QOSJ', 'AFIAPP', 'AFIJ', 'AFIF', 'AFIJX', 'AFIFX', 'AFIJT', 'AFIFT', 'CLEAN_BIN', 'CLEAN_GPU', 'CLEAN_RP', 'CLEAN_APPS', 'CLEAN_OLD', 'CLEAN_LAUNCH', 'CLEAN_BRW', 'CLEAN_EVT', 'CLEAN_DISM', 'CLEAN_DL', 'XUCA_DRVAPP', 'XUCA_DRVPRUEBA', 'XUCA_INFO', 'XNOTEBOOK', 'XINI_EXTRA', 'XREP_RAPIDO', 'XREP_WU', 'XUPG_ISO', 'XUPG_OK', 'XUPG_FORZAR', 'FSOSEL', 'FSOJ') { Remove-Item -LiteralPath ('Env:' + $n) -ErrorAction SilentlyContinue }
}

function Correr($tareas, [bool]$reinicio, [string]$tituloCarga) {
    $total = 0; foreach ($t in $tareas) { $total += [int]$t.Cambios }
    # Las opciones que toca esta corrida (XR_<id> de cada parte): al terminar se vuelven a leer solo esas
    $claves = New-Object System.Collections.Generic.List[string]
    foreach ($t in $tareas) {
        $pg = $(if ($t.Ruta -eq $Rutas.Gaming) { 'Gaming' } elseif ($t.Ruta -eq $Rutas.Debloat) { 'Debloat' } else { '' })
        if ((-not $pg) -or (-not $t.Vars)) { continue }
        foreach ($vk in @($t.Vars.Keys)) {
            if (-not ([string]$vk).StartsWith('XR_')) { continue }
            $ck = $pg + '|' + ([string]$vk).Substring(3)
            if ($script:Pills.ContainsKey($ck) -and (-not $claves.Contains($ck))) { $claves.Add($ck) }
        }
    }
    # Mas las que dependen de esas de verdad: las que chocan (una deshace a la otra) y las hijas de una opcion padre
    # (apagar la hibernacion ya apaga el Inicio rapido, por ejemplo)
    foreach ($ck in @($claves.ToArray())) {
        $rel = @()
        foreach ($cf in $Conflictos) { if ($cf[0] -eq $ck) { $rel += $cf[1] } elseif ($cf[1] -eq $ck) { $rel += $cf[0] } }
        if ($Hijas.Contains($ck)) { $rel += @($Hijas[$ck].H) }
        foreach ($o in $rel) { if ($script:Pills.ContainsKey($o) -and (-not $claves.Contains($o))) { $claves.Add($o) } }
    }
    $script:Corrida = @{ Reinicio = $reinicio; PideReinicio = $false; Total = [math]::Max($total, 1); Hechos = 0; Fallos = 0; Liberado = ''; Libre = [int64]0; Apps = (New-Object System.Collections.Generic.List[string]); Inicio = (New-Object System.Collections.Generic.List[string]); Msgs = (New-Object System.Collections.Generic.List[string]); Titulos = @(); Dns = ''; Drivers = $null; Tipo = $tareas[0].Tipo; Oculta = $false; Claves = [string[]]$claves.ToArray() }
    $script:Cola.Clear()
    foreach ($t in $tareas) { if ($t.Tipo -eq 'opciones') { $t.Vars['XR_XRES'] = '1' }; $script:Cola.Enqueue($t) }
    Bloquear $true
    if (@($tareas | Where-Object { -not $_.Visible }).Count -gt 0) {
        $script:Corrida.Oculta = $true
        Mostrar-Carga $tituloCarga $true
    }
    Siguiente
    $timer.Start()
}

# Las partes en PowerShell (Gaming.ps1, Debloat.ps1 y Limpieza.ps1, con Comun.ps1) corren en un hilo aparte de este mismo proceso:
# sin abrir cmd ni otro powershell.exe. Escriben su progreso en $salida, igual que hacian los .bat.
# Devuelve algo con HasExited, como un proceso, para que el resto de la app no cambie.
function Iniciar-Parte([string]$ruta, [string]$salida) {
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    $codigo = {
        param($comun, $parte, $salida, $carpeta)
        $ErrorActionPreference = 'SilentlyContinue'
        # Si algo falla (tambien al cargar los archivos), se escribe el error y la linea, asi queda en el log
        try {
            . ([scriptblock]::Create([IO.File]::ReadAllText($comun)))
            . ([scriptblock]::Create([IO.File]::ReadAllText($parte)))
            $f = 'Correr-' + [IO.Path]::GetFileNameWithoutExtension($parte)
            & $f $salida $carpeta
        } catch {
            $err = "`r`nError: " + $_.Exception.Message
            if ($_.InvocationInfo -and $_.InvocationInfo.PositionMessage) { $err += "`r`n" + $_.InvocationInfo.PositionMessage }
            try { [IO.File]::AppendAllText($salida, ($err + "`r`nCambios que fallaron: 1`r`n"), [Text.Encoding]::GetEncoding(850)) } catch { }
        } finally {
            # No escribio nada: se anotan los ultimos errores que quedaron guardados, para saber que paso
            $vacio = $true
            try { $vacio = (-not (Test-Path -LiteralPath $salida)) -or ((Get-Item -LiteralPath $salida).Length -eq 0) } catch { }
            if ($vacio) {
                $err = "Error: no se escribio nada."
                foreach ($e in @($Error | Select-Object -First 8)) {
                    $err += "`r`n- " + [string]$e
                    if ($e.InvocationInfo -and $e.InvocationInfo.PositionMessage) { $err += "`r`n" + $e.InvocationInfo.PositionMessage }
                }
                try { [IO.File]::AppendAllText($salida, ($err + "`r`nCambios que fallaron: 1`r`n"), [Text.Encoding]::GetEncoding(850)) } catch { }
            }
        }
    }
    [void]$ps.AddScript($codigo.ToString()).AddArgument($Rutas.Comun).AddArgument($ruta).AddArgument($salida).AddArgument($Scripts)
    $h = $ps.BeginInvoke()
    $o = [pscustomobject]@{ Ps = $ps; Rs = $rs; H = $h }
    $o | Add-Member -MemberType ScriptProperty -Name HasExited -Value { $this.H.IsCompleted }
    return $o
}
# Libera el hilo de una parte en PowerShell que ya termino (los .bat no necesitan nada)
function Cerrar-Parte($p) {
    if ($p -and ($p.PSObject.Properties['Ps'])) {
        try { [void]$p.Ps.EndInvoke($p.H) } catch { }
        try { $p.Ps.Dispose() } catch { }
        try { $p.Rs.Dispose() } catch { }
    }
}

# Archivo donde una parte escribe su progreso. No va en Temp: la limpieza borra Temp y se lo llevaba puesto.
function Nueva-Salida {
    $d = Join-Path $BrioDir 'salida'
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    return (Join-Path $d ('brio_' + [guid]::NewGuid().ToString('N') + '.txt'))
}

function Siguiente {
    if ($script:Cola.Count -eq 0) { Terminar-Corrida; return }
    $t = $script:Cola.Dequeue()
    $script:Tarea = $t
    Limpiar-Variables
    $env:XUCA_AUTO = '1'
    # Lo que el .bat necesita de la PC ya lo leyo la app: se lo pasa para que no abra PowerShell solo para eso
    $dp = $script:DatosPC
    if ($dp -and $dp.Notebook) { $env:XNOTEBOOK = '1' }
    if ($dp -and ([int]$dp.Build -gt 0)) { $env:XUCA_INFO = ('{0} {1} {2} {3}' -f [int]$dp.Build, [int]$dp.RamGB, $(if ($dp.Hdd) { 1 } else { 0 }), (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss')) }
    foreach ($k in $t.Vars.Keys) { Set-Item -LiteralPath ('Env:' + $k) -Value ([string]$t.Vars[$k]) }
    $t | Add-Member -NotePropertyName Inicio -NotePropertyValue (Get-Date) -Force
    $t | Add-Member -NotePropertyName UltN -NotePropertyValue 0 -Force
    $t | Add-Member -NotePropertyName UltCambio -NotePropertyValue (Get-Date) -Force
    if (($t.Ruta -like '*.ps1') -and $t.Visible) {
        # Herramientas que te piden datos: ventana de PowerShell a la vista (las respuestas van en las variables XR_)
        $ui.Estado.Text = (Con-Enie ($t.Nombre + ': responde en la ventana negra del script. Cuando termine, la app sigue sola.'))
        $script:Proc = Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -File "' + $t.Ruta + '" -Consola herr') -WorkingDirectory $Root -PassThru
    } elseif ($t.Ruta -like '*.ps1') {
        $salida = Nueva-Salida
        $t | Add-Member -NotePropertyName Salida -NotePropertyValue $salida -Force
        $script:Proc = Iniciar-Parte $t.Ruta $salida
    } elseif ($t.Visible) {
        $ui.Estado.Text = (Con-Enie ($t.Nombre + ': responde en la ventana negra del script. Cuando termine, la app sigue sola.'))
        $script:Proc = Start-Process -FilePath $env:ComSpec -ArgumentList ('/c ""' + $t.Ruta + '""') -WorkingDirectory $Root -PassThru
    } else {
        $salida = Nueva-Salida
        $t | Add-Member -NotePropertyName Salida -NotePropertyValue $salida -Force
        # Oculto, sin teclado (<nul) y con todo lo que escribe guardado en un archivo para leer el progreso
        $script:Proc = Start-Process -FilePath $env:ComSpec -ArgumentList ('/d /c ""' + $t.Ruta + '" <nul >"' + $salida + '" 2>&1"') -WorkingDirectory $Root -WindowStyle Hidden -PassThru
    }
}

# Progreso dentro de un paso largo: avanza solo un poco con el tiempo, sin pasarse del paso
function Avance-Tiempo($desde, [double]$seg) { return (1 - [math]::Exp(-((Get-Date) - $desde).TotalSeconds / $seg)) * 0.9 }

function Actualizar-Progreso {
    $t = $script:Tarea; $C = $script:Corrida
    if ((-not $t) -or $t.Visible) { return }
    $txt = Leer-Salida $t.Salida
    if ($t.Tipo -eq 'limpieza') {
        # Solo los pasos que marcaste. Hechos = el paso mas avanzado que ya escribio su texto (los que no hicieron nada se saltean solos)
        $act = @($PasosLimpieza | Where-Object { (-not $_[2]) -or ($t.Vars[$_[2]] -eq '1') })
        $n = 0
        for ($i = 0; $i -lt $act.Count; $i++) { if ($txt -match $act[$i][0]) { $n = $i + $(if ($act[$i][3] -eq 'F') { 1 } else { 0 }) } }
        $det = $(if ($n -lt $act.Count) { $act[$n][1] } else { 'Terminando' })
        $tot = $act.Count
        # Windows.old: el script deja en <salida>.wo el porcentaje real que ya se borro
        $frac = 0.0
        if (($n -lt $act.Count) -and ($act[$n][2] -eq 'CLEAN_OLD') -and (Test-Path -LiteralPath ($t.Salida + '.wo'))) {
            # Puede leerse justo cuando el script reescribe el archivo (vacio): se queda con el mayor valor ya visto
            if (-not $t.PSObject.Properties['WoP']) { $t | Add-Member -NotePropertyName WoP -NotePropertyValue 0 -Force }
            $pw = [int]$t.WoP
            try { $pw = [math]::Max($pw, [int]([IO.File]::ReadAllText($t.Salida + '.wo').Trim())) } catch { }
            $t.WoP = $pw; $frac = $pw / 100.0; $det += ' (' + $pw + '%)'
        }
        Poner-Progreso ([math]::Min(($n + $frac) / $tot, 1) * 0.97) (Con-Enie ((Con-Enie 'Etapa') + ' ' + [math]::Min($n + 1, $tot) + ' ' + (Con-Enie 'de') + ' ' + $tot + '  -  ' + $det))
        return
    }
    # El script pregunta TODAS las opciones y contesta [S] (aplicar), [R] (restablecer) o [N] (no tocar).
    # Cuentan solo las S/R; una esta terminada cuando ya aparecio otra pregunta despues, o el resumen final.
    $todas = [regex]::Matches($txt, '(?m)^- Desea (.+?)\s*\[(S|R|N)\]\s*$')
    $ms = @($todas | Where-Object { $_.Groups[2].Value -ne 'N' })
    $fin = $txt -match '=== RESUMEN ==='
    $ult = $(if ($todas.Count -gt 0) { $todas[$todas.Count - 1].Index } else { -1 })
    $listas = @($ms | Where-Object { $fin -or ($_.Index -lt $ult) }).Count
    $n = [math]::Min($listas, [int]$t.Cambios)
    if ($n -ne $t.UltN) { $t.UltN = $n; $t.UltCambio = Get-Date }
    $act = $(if ($ms.Count -gt $listas) { Titulo-Corto $ms[$listas].Groups[1].Value } elseif ($ms.Count -gt 0) { Titulo-Corto $ms[$ms.Count - 1].Groups[1].Value } else { 'Preparando' })
    # Nombre corto de la app y en tu idioma (el script escribe su pregunta larga en espanol)
    if ($script:TituloPorQ.ContainsKey($act)) { $act = Traducir $script:TituloPorQ[$act] }
    $num = [math]::Min($C.Hechos + [math]::Min($n + 1, [int]$t.Cambios), $C.Total)
    $sub = 0
    # Si el paso actual es la prueba de DNS: se muestra cada DNS con su tiempo y la barra avanza con cada uno que termina
    $dns = $null
    if (($ms.Count -gt $listas) -and (-not $fin)) {
        $u = $ms[$listas]
        if (($u.Groups[2].Value -eq 'S') -and ($u.Groups[1].Value -like 'cambiar el DNS*')) { $dns = Leer-Dns $txt.Substring($u.Index) }
    }
    # Al terminar la prueba el resultado queda a la vista unos segundos aunque ya siga el paso siguiente
    if ($dns -and $dns.Fin) { if (-not $script:DnsFinHora) { $script:DnsFinHora = Get-Date }; $script:DnsUlt = $dns }
    if ((-not $dns) -and $script:DnsUlt -and (((Get-Date) - $script:DnsFinHora).TotalSeconds -lt 8)) { Mostrar-Dns $script:DnsUlt } else { Mostrar-Dns $dns }
    if ($dns) { $sub = $(if ($dns.Fin) { 0.95 } else { 0.95 * ($dns.Hechos + $(if ($dns.Probando) { 0.5 } else { 0 })) / $DnsNombres.Count }) }
    # Opciones largas (borrar caracteristicas, drivers, idiomas, apps...): el script avisa cada paso con XPASO|hechos|total
    # y la barra avanza con cada uno, con "(n de total)" al lado del nombre. Solo cuentan los avisos de la opcion de ahora.
    elseif (($ms.Count -gt $listas) -and (-not $fin)) {
        $pm = [regex]::Matches($txt.Substring($ms[$listas].Index), '(?m)^XPASO\|(\d+)\|(\d+)')
        if ($pm.Count -gt 0) {
            $ph = [int]$pm[$pm.Count - 1].Groups[1].Value; $pt = [int]$pm[$pm.Count - 1].Groups[2].Value
            if ($pt -gt 0) {
                $sub = 0.95 * [math]::Min($ph, $pt) / $pt
                $act += ' (' + [math]::Min($ph + 1, $pt) + ' ' + (Con-Enie 'de') + ' ' + $pt + ')'
            }
        }
    }
    $base = $C.Hechos + $n + $sub
    Poner-Progreso (($base / $C.Total) * 0.97) (Con-Enie ((Con-Enie 'Cambio') + ' ' + $num + ' ' + (Con-Enie 'de') + ' ' + $C.Total + '  -  ' + $act))
}

function Fin-Tarea {
    $t = $script:Tarea; $C = $script:Corrida
    if (-not $t) { return }
    $C.Hechos += [int]$t.Cambios
    if (-not $t.Visible) {
        $txt = Leer-Salida $t.Salida
        $m = [regex]::Match($txt, 'Cambios que fallaron:\s*(\d+)')
        if ($m.Success) { $C.Fallos += [int]$m.Groups[1].Value }
        # El script solo escribe esto si alguna opcion que necesita reiniciar cambio algo de verdad
        if ($txt -match 'Hace falta reiniciar la PC') { $C.PideReinicio = $true }
        $m = [regex]::Match($txt, 'Espacio liberado\s*:\s*(.+)')
        if ($m.Success) { $C.Liberado = $m.Groups[1].Value.Trim() }
        # Resumen de Debloat/Gaming: espacio que gano el disco, apps que ya no estan y DNS elegido
        if ($t.Tipo -eq 'opciones') {
            $m = [regex]::Match($txt, '(?m)^XRES\|libre\|(\d+)')
            if ($m.Success) { $C.Libre += [int64]$m.Groups[1].Value }
            foreach ($m in [regex]::Matches($txt, '(?m)^XRES\|app\|(.+?)\s*$')) { $C.Apps.Add($m.Groups[1].Value) }
            foreach ($m in [regex]::Matches($txt, '(?m)^XRES\|reinicio\|(.+?)\s*$')) { if (-not $C.ContainsKey('Reinicia')) { $C['Reinicia'] = @() }; $C['Reinicia'] += $m.Groups[1].Value }
            foreach ($m in [regex]::Matches($txt, '(?m)^XRES\|op\|(\w+)\|(\w+)')) { if (-not $C.ContainsKey('Ops')) { $C['Ops'] = @() }; $C['Ops'] += (@($(if ($t.Ruta -eq $Rutas.Gaming) { 'Gaming' } else { 'Debloat' }), $m.Groups[1].Value, $m.Groups[2].Value) -join '|') }
            foreach ($m in [regex]::Matches($txt, '(?m)^XRES\|aviso\|(.+?)\s*$')) { if (-not $C.ContainsKey('Avisos')) { $C['Avisos'] = @() }; $C['Avisos'] += $m.Groups[1].Value }
            foreach ($m in [regex]::Matches($txt, '(?m)^XRES\|omitida\|(.+?)\s*$')) { if (-not $C.ContainsKey('Omitidas')) { $C['Omitidas'] = @() }; $C['Omitidas'] += $m.Groups[1].Value }
            foreach ($m in [regex]::Matches($txt, '(?m)^\s*Apagado al inicio: (.+?)\s*$')) { $C.Inicio.Add($m.Groups[1].Value) }
            $m = [regex]::Match($txt, '(?m)^\s*El mas rapido para tu conexion: (\S+) \(([^)]*)\)')
            if ($m.Success) { $C.Dns = $m.Groups[1].Value + ' (' + $m.Groups[2].Value + ')' }
        }
        # Mensajes para el cartel final de las herramientas sin ventana (XMSG|texto)
        foreach ($m in [regex]::Matches($txt, '(?m)^XMSG\|(.+?)\s*$')) { $C.Msgs.Add($m.Groups[1].Value) }
        # Windows.old que no se dejo borrar (la limpieza sigue igual)
        $m = [regex]::Match($txt, '(?m)^XWOLD\|(\w+)')
        if ($m.Success) { $C.WinOld = $m.Groups[1].Value }
        if ($t.Tipo -eq 'drivers') {
            # Cajitas del resultado: "XDRV|tipo|titulo|frase" y debajo sus items "XDRVSUB|texto"
            $items = New-Object System.Collections.Generic.List[object]
            foreach ($l in ($txt -split "`r?`n")) {
                if ($l -match '^XDRV\|([^|]*)\|([^|]*)\|(.*)$') { $items.Add(@{ Tipo = $Matches[1]; Titulo = $Matches[2].Trim(); Corto = $Matches[3].Trim(); Sub = (New-Object System.Collections.Generic.List[string]) }) }
                elseif (($l -match '^XDRVSUB\|(.*)$') -and ($items.Count -gt 0)) { $items[$items.Count - 1].Sub.Add($Matches[1].Trim()) }
                elseif (($l -match '^XDRVLINK\|(https://\S+)\s*$') -and ($items.Count -gt 0)) { $items[$items.Count - 1].Link = $Matches[1] }
            }
            $m = [regex]::Match($txt, 'Paginas abiertas:\s*(\d+)')
            $C.Drivers = @{ Items = $items; Paginas = $(if ($m.Success) { [int]$m.Groups[1].Value } else { 0 }) }
        }
        # La limpieza no tiene log propio: se guarda lo que mostro en la carpeta de logs
        if ($t.Tipo -eq 'limpieza') {
            try {
                $d = Join-Path $Scripts 'logs'
                if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
                [IO.File]::WriteAllText((Join-Path $d ('limpieza_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.txt')), (($txt -split "`r?`n" | Where-Object { $_ -notmatch ': no se toc(o|aron)' }) -join "`r`n"), (New-Object Text.UTF8Encoding $true))
            } catch { }
        }
        Remove-Item -LiteralPath $t.Salida -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath ($t.Salida + '.wo') -Force -ErrorAction SilentlyContinue
    }
    $script:Tarea = $null
}

$timer.Add_Tick({
    if (-not $script:Proc) { return }
    Actualizar-Progreso
    if ($script:Proc.HasExited) {
        Cerrar-Parte $script:Proc; $script:Proc = $null; Fin-Tarea
        # Cerraste la app mientras corria: termino lo que se estaba aplicando y ahora si se cierra
        if ($script:SalirAlTerminar) { $timer.Stop(); $script:SalirYa = $true; $win.Close(); return }
        Siguiente
    }
})

# Cartel con el resultado de "Buscar drivers": una cajita de color con icono por cada cosa, separadas con espacio
$CajaDrv = @{
    'placa'     = @('#60A5FA', 0xE896); 'gpu-nv' = @('#76B900', 0xE7F4); 'gpu-amd' = @('#ED1C24', 0xE7F4); 'gpu-intel' = @('#0071C5', 0xE7F4)
    'red' = @('#60A5FA', 0xE839); 'impresora' = @('#60A5FA', 0xE749); 'tableta' = @('#60A5FA', 0xE70F); 'volante' = @('#60A5FA', 0xE7FC); 'joystick' = @('#60A5FA', 0xE7FC); 'camara' = @('#60A5FA', 0xE722); 'stream' = @('#60A5FA', 0xE8A1); 'disco' = @('#94A3B8', 0xEDA2); 'wifi' = @('#60A5FA', 0xE701); 'bt' = @('#60A5FA', 0xE702); 'chipset'   = @('#60A5FA', 0xE945); 'mouse' = @('#60A5FA', 0xE962); 'teclado' = @('#60A5FA', 0xE765); 'audio' = @('#60A5FA', 0xE7F6)
    'perif'     = @('#60A5FA', 0xE7FC); 'rgb' = @('#60A5FA', 0xE790); 'bios' = @('#60A5FA', 0xE7BA); 'wu' = @('#60A5FA', 0xE895); 'ok' = @('#81C995', 0xE73E)
}
function Resultado-Drivers($r) {
    $w = Nuevo-Dialogo 540
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto 'Drivers recomendados' 17 '#FFFFFF' $true)) | Out-Null
    $lista = New-Object Windows.Controls.StackPanel
    $lista.Margin = '0,4,6,0'
    foreach ($it in $r.Items) {
        $def = $CajaDrv[$it.Tipo]; if (-not $def) { $def = $CajaDrv['perif'] }
        $col = Color-Tema($def[0])
        $caja = New-Object Windows.Controls.Border
        $caja.CornerRadius = 12; $caja.Padding = '12,10'; $caja.Margin = '0,12,0,0'; $caja.BorderThickness = 1
        $caja.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x24, $col.R, $col.G, $col.B))
        $caja.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x70, $col.R, $col.G, $col.B))
        $dp = New-Object Windows.Controls.DockPanel
        $ic = New-Object Windows.Controls.Border
        $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 9; $ic.Margin = '0,0,12,0'; $ic.VerticalAlignment = 'Top'
        $ic.Background = New-Object Windows.Media.SolidColorBrush $col
        $g = Nuevo-Texto ([string][char]($def[1])) 16 'White' $false
        $g.FontFamily = 'Segoe MDL2 Assets'; $g.HorizontalAlignment = 'Center'; $g.VerticalAlignment = 'Center'
        $ic.Child = $g
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left')
        $dp.Children.Add($ic) | Out-Null
        $tx = New-Object Windows.Controls.StackPanel
        $tx.Children.Add((Nuevo-Texto $it.Titulo 13.5 '#FFFFFF' $true)) | Out-Null
        $c2 = Nuevo-Texto $it.Corto 12.5 '#C3C8D0' $false
        $c2.Margin = '0,2,0,0'
        $tx.Children.Add($c2) | Out-Null
        if ($it.Sub.Count -gt 0) {
            # Lo que hay que bajar, en chips chiquitos
            $wp = New-Object Windows.Controls.WrapPanel
            $wp.Margin = '0,4,0,0'
            foreach ($x in $it.Sub) {
                $chip = New-Object Windows.Controls.Border
                $chip.CornerRadius = 8; $chip.Padding = '8,3'; $chip.Margin = '0,4,6,0'; $chip.Background = (Pincel '#35353C')
                $chip.Child = (Nuevo-Texto $x 12 '#E6E8EB' $false)
                $wp.Children.Add($chip) | Out-Null
            }
            $tx.Children.Add($wp) | Out-Null
        }
        # Si tiene pagina, tocar la cajita la abre (asi tambien se abre lo opcional o lo viejo, que no se abre solo)
        if ($it.Link) {
            $ab = Nuevo-Texto 'Toca para abrir su pagina' 11.5 $def[0] $false
            $ab.Margin = '0,6,0,0'
            $tx.Children.Add($ab) | Out-Null
            $caja.Cursor = [Windows.Input.Cursors]::Hand
            $caja.Tag = $it.Link
            # MouseLeftButtonDown: el borde del cartel tiene DragMove y se come el ButtonUp
            $caja.Add_MouseLeftButtonDown({ param($sd, $e) $e.Handled = $true; Abrir-Normal ([string]$sd.Tag) })
        }
        $dp.Children.Add($tx) | Out-Null
        $caja.Child = $dp
        $lista.Children.Add($caja) | Out-Null
    }
    $sv = New-Object Windows.Controls.ScrollViewer
    $sv.VerticalScrollBarVisibility = 'Auto'; $sv.MaxHeight = 470
    Scroll-Suave $sv
    $sv.Content = $lista
    $sp.Children.Add($sv) | Out-Null
    if ($r.Paginas -gt 0) {
        $pie = Nuevo-Texto ($(if ($r.Paginas -eq 1) { 'Se abrio 1 pagina oficial en tu navegador.' } else { 'Se abrieron ' + $r.Paginas + ' paginas oficiales en tu navegador.' })) 12.5 '#81C995' $false
        $pie.Margin = '0,14,0,0'
        $sp.Children.Add($pie) | Out-Null
    }
    $bOk = Nuevo-Boton 'Entendido' '#60A5FA'; $bOk.IsDefault = $true; $bOk.IsCancel = $true
    $bOk.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $sp.Children.Add((Fila-Botones @() @($bOk))) | Out-Null
    $w.Content.Child = $sp
    [void]$w.ShowDialog()
}

function Terminar-Corrida {
    $timer.Stop()
    if ($script:Pagina -eq 'Herr') { try { Actualizar-Cuentas $true } catch { } } else { $script:SinClave = $null }
    Limpiar-Variables
    # Si solo se actualizo la lista de juegos, no se tocan las casillas que tengas marcadas
    if ((-not $script:Corrida) -or ($script:Corrida.Tipo -notin 'lista', 'auto')) {
        foreach ($p in 'Debloat', 'Gaming') { foreach ($cb in $Casillas[$p].Values) { $cb.IsChecked = $false } }
    }
    $alTerminar = {
        $C = $script:Corrida
        $script:Corrida = $null
        if (-not $C) { return }
        $ui.Estado.Text = ($ui.Estado.Text + (Con-Enie ' Los detalles de cada cambio quedaron en la carpeta de logs.'))
        if ($C.Tipo -eq 'limpieza') {
            # Sin "Espacio liberado" la limpieza no llego al final: se avisa como error
            if (-not $C.Liberado) { Avisar 'No se pudo terminar la limpieza' 'La limpieza se corto antes de terminar. El detalle quedo en la carpeta de logs.' }
            else { Resultado-Limpieza ([string]$C.Liberado) ([string]$C.WinOld) }
            return
        }
        if ($C.Tipo -eq 'drivers') {
            if ($C.Drivers -and ($C.Drivers.Items.Count -gt 0)) { Resultado-Drivers $C.Drivers }
            else { Avisar 'Drivers recomendados' 'Termino la revision. El detalle quedo en la carpeta de logs.' }
            return
        }
        if ($C.Tipo -eq 'lista') {
            if ($C.Fallos -gt 0) { Avisar 'Tu lista de juegos' ('Se guardo, pero ' + $C.Fallos + ' cambios fallaron al aplicarla (mira la carpeta de logs).') }
            else { $ui.Estado.Text = (Con-Enie 'Listo: tu lista nueva ya esta aplicada, sin reiniciar.') }
            return
        }
        # Lo que Brio actualizo solo al abrir (Desactualizadas y juegos nuevos): sin cartel si salio bien, solo el aviso de abajo
        if ($C.Tipo -eq 'auto') {
            if ($C.Fallos -gt 0) { Avisar 'Actualizacion automatica' ([string]::Format((Con-Enie 'Brio volvio a aplicar solo lo que estaba Desactualizado o usa tus listas de juegos, pero {0} cambios fallaron (mira la carpeta de logs). Lo que fallo sigue con el aviso amarillo.'), $C.Fallos)) }
            else { $ui.Estado.Text = ([string]$C.Aviso + $(if ($C.PideReinicio) { ' ' + (Con-Enie 'Algunos cambios terminan de aplicarse al reiniciar la PC.') } else { '' })) }
            return
        }
        if ($C.Tipo -eq 'herroculta') {
            $lin = @($C.Msgs | Select-Object -Unique)
            if ($lin.Count -eq 0) { $lin = @($(if ($C.Fallos -gt 0) { 'Termino con ' + $C.Fallos + ' errores: mira la carpeta de logs.' } else { 'Termino bien.' })) }
            Avisar ([string]$script:HerrTitulo) ((@($lin | ForEach-Object { '- ' + (Con-Enie $_) }) -join "`n") + "`n`n" + (Con-Enie 'El detalle quedo en la carpeta de logs.'))
            return
        }
        $omit = $(if ($C.ContainsKey('Omitidas')) { @($C.Omitidas | Select-Object -Unique | ForEach-Object { Nombre-App $_ }) } else { @() })
        if (($omit.Count -gt 0) -and (-not $C.Reinicio)) { Avisar 'Algunas apps no se pudieron quitar' ((Con-Enie 'La necesita Windows y no se quito: ') + ($omit -join ', ') + "`n`n" + (Con-Enie 'Por eso el contador no sube.')); return }
        if (-not $C.Reinicio) { return }
        $m = $(if ($C.Fallos -gt 0) { 'Termino, pero ' + $C.Fallos + ' cambios fallaron (mira la carpeta de logs).' } else { 'Se aplico todo bien.' })
        # Resumen: cuantos ajustes, cuales, y lo que cambio de verdad (disco, apps, inicio, DNS)
        # Solo lo que se hizo de verdad: las opciones que ya estaban asi o no aplican no se listan (quedan en el log)
        $res = @()
        $tit = @($C.Titulos); $titF = @(); $titP = @()
        if ($C.ContainsKey('Ops')) {
            $tit = @(); $titF = @()
            foreach ($op in @($C.Ops)) { $q = $op -split '\|'; $ti = Titulo-De $q[0] $q[1]; if ($ti) { if ($q[2] -eq 'fallo') { $titF += $ti } elseif ($q[2] -eq 'pend') { $titP += $ti } elseif (($q[2] -eq 'ok') -and ($tit -notcontains $ti)) { $tit += $ti } } }
        }
        if ($tit.Count -gt 0) { $res += ('Que se aplico: ' + (@($tit | Select-Object -First 10 | ForEach-Object { Con-Enie $_ }) -join ', ') + $(if ($tit.Count -gt 10) { ' (+' + ($tit.Count - 10) + ')' } else { '' })) }
        if ($C.Libre -gt 0) { $res += 'Espacio liberado: ' + $(if ($C.Libre -ge 1GB) { '{0:N1} GB' -f ($C.Libre / 1GB) } else { '{0:N0} MB' -f ($C.Libre / 1MB) }) + ' (' + $env:SystemDrive + ')' }
        if ($C.Apps.Count -gt 0) { $res += 'Apps borradas (' + $C.Apps.Count + '): ' + (@($C.Apps | Select-Object -First 12) -join ', ') + $(if ($C.Apps.Count -gt 12) { ' (+' + ($C.Apps.Count - 12) + ')' } else { '' }) }
        if ($omit.Count -gt 0) { $res += 'No se pudo quitar (la necesita Windows): ' + ($omit -join ', ') }
        if ($C.ContainsKey('Reinicia') -and @($C.Reinicia).Count -gt 0) { $res += 'Reinicia para terminar de quitar: ' + ((@($C.Reinicia | Select-Object -Unique | ForEach-Object { Nombre-App $_ })) -join ', ') }
        if ($C.Inicio.Count -gt 0) { $res += 'Ya no arrancan con Windows (' + $C.Inicio.Count + '): ' + (@($C.Inicio | Select-Object -First 8) -join ', ') + $(if ($C.Inicio.Count -gt 8) { ' (+' + ($C.Inicio.Count - 8) + ')' } else { '' }) }
        if ($C.Dns) { $res += 'DNS elegido: ' + $C.Dns }
        if ($C.ContainsKey('Avisos')) { foreach ($av in @($C.Avisos | Select-Object -Unique)) { $res += ('Ojo: ' + (Con-Enie $av)) } }
        if ($titF.Count -gt 0) { $res += 'No se pudo aplicar: ' + (@($titF | ForEach-Object { Con-Enie $_ }) -join ', ') }
        # Pendiente (ej: DISM espera un reinicio): no se aplico, la tarjeta sigue sin aplicar
        if ($titP.Count -gt 0) { $res += $(if ($C.PideReinicio) { 'Quedo pendiente (reinicia la PC y volve a aplicarlo): ' } else { 'Quedo pendiente (el motivo esta en el log): ' }) + (@($titP | ForEach-Object { Con-Enie $_ }) -join ', ')
            if ($C.Fallos -eq 0) { $m = 'Termino, pero algo quedo pendiente.' } }
        if ($res.Count -eq 0) { $m = $(if ($C.Fallos -gt 0) { $m } else { 'No hizo falta cambiar nada: ya estaba todo asi.' }) }
        else {
            if ($tit.Count -gt 0) { $res += 'Todo lo que tiene restablecimiento se deshace marcandolo y tocando "Restablecer seleccionadas".' }
            $m += "`n`n" + ($res -join "`n")
        }
        if ($C.PideReinicio) {
            if (Confirmar 'Listo' ($m + "`n`n" + 'Algunos de estos cambios necesitan reiniciar la PC. Reiniciar ahora?') 'Reiniciar' '#60A5FA' 'Despues') { & shutdown.exe /r /t 10 }
        } else {
            Avisar 'Listo' ($m + "`n`n" + 'No hace falta reiniciar.')
        }
    }
    # Limpiar y buscar drivers no cambian ningun ajuste: no hace falta leer Windows de nuevo
    $tipo = $(if ($script:Corrida) { [string]$script:Corrida.Tipo } else { '' })
    # Lo demas: se vuelven a leer solo las opciones que se aplicaron o restablecieron, no todo Windows
    # (las otras tarjetas quedan como estaban; "Volver a leer los ajustes" lee todo)
    $claves = $null
    if ($script:Corrida) { $claves = [string[]]@($(if ($script:Corrida.Claves) { $script:Corrida.Claves })) }
    if ($tipo -in 'limpieza', 'drivers') {
        $script:AlTerminar = $alTerminar
        Cerrar-Carga {
            Bloquear $false
            $ui.Estado.Text = $(if ($script:Pagina -in $PagAjustes) { Texto-Leido $script:Pagina } else { '' })
            $f = $script:AlTerminar; $script:AlTerminar = $null
            if ($f) { & $f }
        }
    } else { Refrescar-Estado $alTerminar $false $claves }
}

function Titulo-De([string]$p, [string]$id) {
    return (@($Opciones[$p] | Where-Object { $_.Id -eq $id })[0]).Titulo
}

# ------------------------------------------------------------
# Botones
# ------------------------------------------------------------
$ui.NavInicio.Add_Click({ Ir-A 'Inicio' })
$ui.NavPerfiles.Add_Click({ Ir-A 'Perfiles' })
$ui.NavDebloat.Add_Click({ Ir-A 'Debloat' })
$ui.NavGaming.Add_Click({ Ir-A 'Gaming' })
$ui.NavLimpieza.Add_Click({ Ir-A 'Limpieza' })
$ui.NavHerr.Add_Click({ Ir-A 'Herr' })
$ui.VieDebloat.Add_PreviewMouseLeftButtonDown({ param($s, $e) $e.Handled = $true; Ir-Vieja 'Debloat' })
$ui.VieGaming.Add_PreviewMouseLeftButtonDown({ param($s, $e) $e.Handled = $true; Ir-Vieja 'Gaming' })
$ui.VieHerr.Add_PreviewMouseLeftButtonDown({ param($s, $e) $e.Handled = $true; Ir-Restos })
Actualizar-Viejos
$ui.NavApps.Add_Click({ Ir-A 'Apps' })
$ui.NavAdicional.Add_Click({ Ir-A 'Adicional' })
$ui.BtnRefrescar.Add_Click({ Refrescar-Estado })
$ui.BtnRedes.Add_Click({ Abrir-Normal $Redes })

$ui.BtnLogs.Add_Click({
    $d = Join-Path $Scripts 'logs'
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $d + '"')
})

# "Marcar todo" no marca lo que no tiene vuelta atras mientras siga cerrado con llave
$ui.BtnTodo.Add_Click({ foreach ($kk in @($Casillas[$script:Pagina].Keys)) { if ((-not $script:SvDesbloqueado) -and $SinVuelta.Contains($script:Pagina + '|' + $kk)) { continue }; $Casillas[$script:Pagina][$kk].IsChecked = $true }; Revisar-Conflictos ''; Actualizar-Contador })
$ui.BtnNada.Add_Click({ foreach ($cb in $Casillas[$script:Pagina].Values) { $cb.IsChecked = $false }; Actualizar-Contador })

# Boton verde: marca solo lo que no tiene el icono de advertencia, y nunca "Instalar Google Chrome". Lo demas de la pagina se desmarca.
$ui.BtnSeguras.ToolTip = (Con-Enie 'Marca solo las opciones sin el icono de advertencia (no incluye instalar Google Chrome ni lo que toca Xbox o el celular unido a la PC).')
$ui.BtnSeguras.Add_Click({
    $p = $script:Pagina
    foreach ($id in @($Casillas[$p].Keys)) {
        $k = $p + '|' + $id
        $cb = $Casillas[$p][$id]
        $riesgo = $Advertencias.ContainsKey($k) -or $AvisosXbox.Contains($k) -or $AvisosCelular.Contains($k) -or $SinVuelta.Contains($k) -or ($k -eq 'Debloat|chr') -or (($k -eq 'Gaming|xb') -and $script:XbIcono -and ($script:XbIcono.Visibility -eq 'Visible'))
        $cb.IsChecked = ($cb.IsEnabled -and -not $riesgo)
    }
    Actualizar-Contador
})

# Punto de restauracion: antes de aplicar algo pregunta una sola vez (no por cada ajuste) si queres crear uno.
# No pregunta si ya creaste uno en esta sesion, si marcaste "No volver a preguntar" o si los puntos estan apagados.
$script:PuntoHecho = $false
function Preguntar-Punto($selD) {
    if ($script:PuntoHecho) { return $false }
    if (([string](Leer-Config)['punto']) -eq '0') { return $false }
    if ((@($selD) -contains 'rpo') -or ($script:Estados['Debloat|rpo'] -eq $true)) { return $false }
    # Se mira el registro directo: si todavia no se leyo Windows (por ejemplo desde Herramientas), Estados esta vacio
    if ((Leer-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' 'DisableSR') -eq 1) { return $false }
    if ((Leer-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'RPSessionInterval') -eq 0) { return $false }
    $w = Nuevo-Dialogo 480
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto 'Crear un punto de restauracion antes de continuar?' 17 '#FFFFFF' $true)) | Out-Null
    $m = Nuevo-Texto 'Guarda una copia de como esta Windows ahora. Si algo sale mal, volves atras en unos minutos. Tarda un poco mas y ocupa algo de espacio en el disco.' 13 '#C3C8D0' $false
    $m.Margin = '0,8,0,0'; $m.LineHeight = 20
    $sp.Children.Add($m) | Out-Null
    $chk = New-Object Windows.Controls.CheckBox
    $chk.Margin = '0,12,0,0'; $chk.VerticalContentAlignment = 'Center'
    $chk.Content = (Nuevo-Texto 'No volver a preguntar' 12.5 '#C3C8D0' $false)
    $sp.Children.Add($chk) | Out-Null
    $bNo = Nuevo-Boton 'No, seguir sin crear'; $bNo.IsCancel = $true
    $bSi = Nuevo-Boton 'Crear y seguir' '#60A5FA'; $bSi.IsDefault = $true
    $bSi.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $sp.Children.Add((Fila-Botones @() @($bNo, $bSi))) | Out-Null
    $w.Content.Child = $sp
    $ok = ($w.ShowDialog() -eq $true)
    if ($chk.IsChecked -eq $true) { Guardar-Config 'punto' '0' }
    if ($ok) { $script:PuntoHecho = $true }
    return $ok
}

# Botones de Herramientas: cada uno corre el debloat con una sola opcion respondida (en una ventana de PowerShell a la vista)
$accionHerr = {
    $par = ([string]$this.Tag) -split '='
    $nombres = @{ ver = 'Actualizar Windows 11'; ms_acc = 'Borrar una cuenta'; al = 'Entrar sin contrasena'; drv = 'Drivers recomendados' }
    $txt = $nombres[$par[0]]
    if ($par[1] -eq 'R') { $txt = 'Volver a usar contrasena' }
    if ($par[0] -eq 'drv') {
        # Drivers corre sin ventana negra: revisa, instala lo que falta desde Windows Update y abre las paginas solo
        if (-not (Confirmar $txt 'Revisa tu PC (tarda un minuto) y te abre la pagina oficial de cada driver recomendado. No instala nada: lo bajas vos desde ahi.' 'Buscar' '#60A5FA' 'Cancelar')) { return }
        $v = @{ XR_drv = 'S'; XUCA_DRVAPP = '1' }
        $n = 1
        if (Preguntar-Punto @()) { $v['XR_rp'] = 'S'; $n++ }
        Correr @([pscustomobject]@{ Nombre = $txt; Ruta = $Rutas.Debloat; Vars = $v; Cambios = $n; Visible = $false; Tipo = 'drivers' }) $false 'Buscando drivers'
        return
    }
    if (-not (Confirmar $txt 'Se abre la ventana negra del script y ahi te va pidiendo lo que necesita.' 'Seguir' '#60A5FA' 'Cancelar')) { return }
    $v = @{}; $v['XR_' + $par[0]] = $par[1]
    if (Preguntar-Punto @()) { $v['XR_rp'] = 'S' }
    Correr @([pscustomobject]@{ Nombre = $txt; Ruta = $Rutas.Debloat; Vars = $v; Cambios = 1; Visible = $true; Tipo = 'herramienta' }) $false ''
}
foreach ($b in @($bDrv, $bAcc, $bSin, $bCon)) { $b.Add_Click($accionHerr) }

# Opciones que necesitan un driver que no tenes: antes de seguir te manda a Herramientas y remarca "Buscar drivers"
$script:DrvFalta = @{}
function Pedir-Drivers($claves, [string]$intro) {
    $lineas = @(foreach ($k in $claves) { $pp = $k -split '\|'; '- ' + (Titulo-De $pp[0] $pp[1]) + ': ' + $script:DrvFalta[$k] + '.' })
    if (-not $intro) { $intro = 'Antes de aplicar o seguir con lo que seleccionaste, tenes que instalar los drivers:' }
    $m = ($intro + "`n" + ($lineas -join "`n") + "`n`n" + 'Te llevo a Herramientas, a "Buscar drivers". Cuando los instales, toca "Volver a leer los ajustes".')
    if (Confirmar 'Primero instala los drivers' $m 'Ir a instalar drivers' $ColorDrv 'Cancelar') { Mostrar-Drivers }
}
function Mostrar-Drivers {
    Ir-A 'Herr'
    $c = $script:CardDrv
    $col = Color-Tema($ColorDrv)
    # Borde magenta que titila unas veces y queda prendido
    Caja-Borde $c $ColorDrv
    $c.Tag.Reposo = 255
    $c.BorderBrush = New-Object Windows.Media.SolidColorBrush $col
    $an = [Windows.Media.Animation.ColorAnimation]::new([Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B), [Windows.Duration]::new([TimeSpan]::FromMilliseconds(450)))
    $an.AutoReverse = $true; $an.RepeatBehavior = New-Object Windows.Media.Animation.RepeatBehavior 4
    $c.BorderBrush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $an)
    # Brillo magenta alrededor del boton (se apaga cuando lo tocas)
    $sh = New-Object Windows.Media.Effects.DropShadowEffect
    $sh.Color = $col; $sh.ShadowDepth = 0; $sh.BlurRadius = 20; $sh.Opacity = 0.95
    $script:BtnDrv.Effect = $sh
    $ab = [Windows.Media.Animation.DoubleAnimation]::new(6, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(450)))
    $ab.AutoReverse = $true; $ab.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $sh.BeginAnimation([Windows.Media.Effects.DropShadowEffect]::BlurRadiusProperty, $ab)
    $win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Loaded, [Action] { $script:CardDrv.BringIntoView() }) | Out-Null
}

# ------------------------------------------------------------
# Submenus de "Limpiar arranque", "Apps del Sistema", "Servicios del Sistema" (y extremos) y apps antiguas/modernas.
# Al tocar Aplicar (a mano, no en los perfiles) se abre uno por cada una de estas opciones marcadas, uno detras del otro:
# elegis exactamente que tocar, confirmas y la app sigue sola con el resto de la cola.
# ------------------------------------------------------------
# Icono real de un programa (para la lista de inicio). $null si no se puede.
function Icono-Exe([string]$cmd) {
    if ($cmd -notmatch '^\s*"?([^"]+?\.exe)') { return $null }
    $p = [Environment]::ExpandEnvironmentVariables($Matches[1])
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    try {
        Add-Type -AssemblyName System.Drawing
        $ic = [Drawing.Icon]::ExtractAssociatedIcon($p)
        $src = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
        $ic.Dispose()
        return $src
    } catch { return $null }
}
# Nombre legible de un paquete: "king.com.CandyCrushSaga" -> "Candy Crush Saga"
$NombresApp = @{ 'Microsoft.549981C3F5F10' = 'Cortana'; 'Disney.37853FC22B2CE' = 'Disney+'; '4DF9E0F8.Netflix' = 'Netflix'; 'MSTeams' = 'Teams'; 'Microsoft.YourPhone' = 'Vincular con el telefono'; 'Microsoft.MSPaint' = 'Paint 3D'; 'Microsoft.MicrosoftSolitaireCollection' = 'Solitario de Microsoft'; 'Microsoft.MicrosoftOfficeHub' = 'Office (Microsoft 365)'; 'Microsoft.Getstarted' = 'Primeros pasos'; 'Microsoft.GetHelp' = 'Obtener ayuda'; 'Microsoft.WindowsFeedbackHub' = 'Centro de opiniones'; 'Microsoft.Todos' = 'To Do'; 'MicrosoftCorporationII.MicrosoftFamily' = 'Microsoft Family'; 'Microsoft.OutlookForWindows' = 'Outlook (nuevo)'; 'Microsoft.WindowsSoundRecorder' = 'Grabadora de sonido'; 'Microsoft.WindowsMaps' = 'Mapas'; 'MicrosoftWindows.CrossDevice' = 'Experiencia entre dispositivos'; '*LinkedIn*' = 'LinkedIn'; 'AdobeSystemsIncorporated.AdobePhotoshopExpress' = 'Photoshop Express'; 'PandoraMediaInc.29680B314EFC2' = 'Pandora'; 'Microsoft.BingSearch' = 'Bing'; 'Microsoft.BingNews' = 'Noticias'; 'Microsoft.BingWeather' = 'El tiempo'; 'Microsoft.PowerAutomateDesktop' = 'Power Automate'; 'Microsoft.Copilot' = 'Copilot'; 'Microsoft.Microsoft3DViewer' = 'Visor 3D'; 'Microsoft.3DBuilder' = '3D Builder'; 'Microsoft.Print3D' = 'Print 3D'; 'Microsoft.Appconnector' = 'App Connector'; 'Duolingo-LearnLanguagesforFree' = 'Duolingo'; 'HULULLC.HULUPLUS' = 'Hulu'; 'Microsoft.SkypeApp' = 'Skype'; 'king.com.BubbleWitch3Saga' = 'Bubble Witch 3 Saga'; 'Microsoft.MixedReality.Portal' = 'Portal de realidad mixta' }
function Nombre-App([string]$n) {
    if ($NombresApp.ContainsKey($n)) { return $NombresApp[$n] }
    $c = ($n -replace '\*', '') -replace '^.*\.', ''
    return (($c -creplace '([a-z])([A-Z])', '$1 $2') -replace '^Bing', 'Bing ' -replace '\s{2,}', ' ').Trim()
}

# Arma los items del submenu de una opcion. Devuelve $null si no hay nada para elegir.
function Items-Submenu([string]$id) {
    $its = New-Object System.Collections.Generic.List[object]
    $nb = [bool]$script:EsNotebook
    function Item($idx, $nombre, $desc, $marcado, $icono, $img, $eti, $col, $prot) {
        [pscustomobject]@{ Nombre = $nombre; Procs = @([string]$idx); Marcado = [bool]$marcado; Desc = $desc; Icono = $icono; Img = $img; Etiqueta = $eti; EtiColor = $col; Prot = [bool]$prot; Clave = ''; Loc = ''; Exe = ''; Hecha = $false; Seccion = 'pend'; Tip = ''; Aviso = ''; Cel = ''; Enc = $false; Uso = ''; UsoColor = '' }
    }
    # Cuanto se usa hoy (Servicios del Sistema y Apps del Sistema), en palabras simples. Verde: casi nadie lo extrana;
    # azul: depende de vos; amarillo: lo usa mucha gente o Windows mismo. Sale como una linea de color arriba de la explicacion.
    $usoHoy = @{
        'viejo' = @('Hoy casi no se usa: es tecnologia vieja', '#81C995'); 'empresa' = @('Se usa casi solo en empresas', '#81C995'); 'cerrada' = @('Microsoft ya la abandono', '#81C995')
        'nb' = @('Solo sirve en notebooks y tablets', '#60A5FA'); 'poco' = @('Lo usa poca gente', '#60A5FA')
        'auto' = @('Lo usa Windows solo, de fondo', '#E5B567'); 'muchos' = @('Lo usa mucha gente', '#E5B567')
    }
    function Poner-Uso($x, $e) {
        if ($e -and $e.PSObject.Properties['Uso'] -and $usoHoy.ContainsKey([string]$e.Uso)) { $x.Uso = $usoHoy[[string]$e.Uso][0]; $x.UsoColor = $usoHoy[[string]$e.Uso][1] }
    }
    switch ($id) {
        'ini' {
            . ([scriptblock]::Create($script:FuncInicio))
            foreach ($e in @(Inicio-Lista | Where-Object { $_.Activo } | Sort-Object Nombre)) {
                $defender = ($e.Texto -match '(?i)SecurityHealth')
                $eti = $(if ($defender) { 'Seguro de quitar: es solo el icono, el antivirus sigue' } elseif ($e.Dejar) { 'Driver o periferico: mejor dejarlo' } else { 'Seguro de quitar' })
                $col = $(if ($e.Dejar -and -not $defender) { '#E5B567' } else { '#81C995' })
                $desc = $(if ($e.Tipo -eq 'store') { 'App de la Store que se abre sola al prender la PC.' } elseif ($e.Ruta -match '([^\\/"]+\.exe)') { $Matches[1] } else { [string]$e.Ruta })
                $x = Item $its.Count ([string]$e.Nombre) $desc (-not $e.Dejar) 0xE7E8 (Icono-Exe ([string]$e.Ruta)) $eti $col $false
                $x.Clave = ($e.Aprob + '>' + $e.Clave)
                $its.Add($x)
            }
        }
        'db' {
            $pk = @{}; $fijas = @(); $pendRem = @()
            foreach ($a in @(try { Get-AppxPackage -AllUsers -ErrorAction Stop } catch { Get-AppxPackage -ErrorAction SilentlyContinue })) {
                if (-not $pk.ContainsKey($a.Name)) { $pk[$a.Name] = [string]$a.InstallLocation }
                if ($a.NonRemovable) { $fijas += $a.Name }
                if (Appx-PendienteQuitar $a) { $pendRem += $a.Name }
            }
            $inst = @($pk.Keys)
            $locDe = { param($pat) $k = @($pk.Keys | Where-Object { $_ -like $pat } | Select-Object -First 1); if ($k.Count -gt 0) { $pk[$k[0]] } else { '' } }
            $bas = @()
            try { $bas = & { . ([scriptblock]::Create(($args[0] -replace '(?m)^\s+', ''))); $AppsBasura } $FuncApps } catch { }
            $extras = @($script:Elegibles.db | ForEach-Object { $_.Id })
            $protOk = @($script:Elegibles.db | Where-Object { $_.Prot } | ForEach-Object { $_.Id })
            # La misma funcion que usa el contador de la tarjeta: lo pendiente primero y, al final, lo ya borrado (gris, sin poder marcarse)
            $est = @(Apps-Estado $bas $inst $fijas $extras $protOk $pendRem)
            $estDe = @{}; foreach ($e0 in $est) { $estDe[[string]$e0.Id] = [string]$e0.Estado }
            $odExe = @(@(($env:LOCALAPPDATA + '\Microsoft\OneDrive\OneDrive.exe'), ($env:ProgramFiles + '\Microsoft OneDrive\OneDrive.exe'), (${env:ProgramFiles(x86)} + '\Microsoft OneDrive\OneDrive.exe')) | Where-Object { Test-Path -LiteralPath $_ })
            $etiProt = 'Protegida por Windows: no se revierte facil'
            $arma = {
                param($n, $estado)
                $e = @($script:Elegibles.db | Where-Object { $_.Id -eq $n })[0]
                # Explicacion y uso de hoy: los de db o, para las apps basura, los de dbinfo
                $inf = $(if ($e) { $e } else { @($script:Elegibles.dbinfo | Where-Object { $_.Id -eq $n })[0] })
                $esProt =[bool]($e -and $e.Prot -and ((@('EDGE', 'WEBVIEW2') -contains $n) -or ($fijas -contains $n)))
                if ($n -eq 'OneDrive') {
                    $x = Item $its.Count $e.Nombre $e.Desc $true 0xE753 $null 'Seguro de quitar' '#81C995' $false; $x.Clave = 'OneDrive'
                    if ($odExe.Count -gt 0) { $x.Exe = [string]$odExe[0] }
                    elseif ($estado -eq 'pendiente') { $x.Etiqueta = 'Quedan restos'; $x.EtiColor = '#E5B567'; $x.Desc = 'OneDrive ya no esta instalado pero quedan restos (paquete, carpetas tecnicas, accesos). Marcalo para limpiarlos. Tu carpeta de archivos no se toca.' }
                }
                elseif ($esProt) {
                    $x = Item $its.Count $e.Nombre $e.Desc $false 0xE7BA $null $etiProt '#F28B82' $true
                    $x.Clave = $e.Id; $x.Seccion = 'prot'   # sin icono de la app: se ve el de alerta
                }
                elseif ($bas -contains $n) { $x = Item $its.Count (Nombre-App $n) $(if ($inf -and $inf.Desc) { $inf.Desc } else { 'App que viene de fabrica.' }) $true 0xE71D $null 'Seguro de quitar' '#81C995' $false; $x.Clave = $n; $x.Loc = [string](& $locDe $n) }
                else { $x = Item $its.Count $e.Nombre $e.Desc $e.Def 0xE71D $null '' '' $false; $x.Clave = $e.Id; $x.Loc = [string](& $locDe $e.Id) }
                # Las que usa el celular unido a la PC: aviso en la fila (las protegidas conservan su etiqueta roja) y pregunta antes de borrarlas
                if ($AppsCelular.Contains($n)) {
                    $x.Cel = $AppsCelular[$n]
                    if (-not $esProt) { $x.Etiqueta = 'Si unis el celular con la PC, dejala'; $x.EtiColor = '#E5B567' }
                }
                Poner-Uso $x $inf
                if ($estado -ne 'pendiente') {
                    $x.Hecha = $true; $x.Seccion = 'hecha'; $x.Marcado = $false; $x.Prot = $false; $x.Loc = ''; $x.Exe = ''; $x.Icono = 0xE74D
                    if ($estado -eq 'reinicio') { $x.Etiqueta = 'Se quita al reiniciar'; $x.EtiColor = '#E5B567' }
                    elseif ($estado -eq 'noinst') { $x.Etiqueta = 'Ya no esta en tu PC'; $x.EtiColor = '#9AA0A6'; $x.Seccion = 'noinst' }
                    else { $x.Etiqueta = 'Ya borrada'; $x.EtiColor = '#9AA0A6' }
                }
                $its.Add($x)
            }
            # Orden: OneDrive y las apps basura (marcadas), las que se pueden sumar, las protegidas y, al final, lo ya borrado
            $orden = @('OneDrive') + @($bas) + @($extras | Where-Object { ($bas -notcontains $_) -and ($protOk -notcontains $_) }) + @($extras | Where-Object { $protOk -contains $_ })
            foreach ($n in $orden) { if ($estDe.ContainsKey($n) -and ($estDe[$n] -eq 'pendiente') -and (-not ($its | Where-Object { $_.Clave -eq $n }))) { & $arma $n 'pendiente' } }
            foreach ($n in $orden) { if ($estDe.ContainsKey($n) -and ($estDe[$n] -ne 'pendiente') -and ($estDe[$n] -ne 'noinst') -and (-not ($its | Where-Object { $_.Clave -eq $n }))) { & $arma $n $estDe[$n] } }
            foreach ($n in $orden) { if ($estDe.ContainsKey($n) -and ($estDe[$n] -eq 'noinst') -and (-not ($its | Where-Object { $_.Clave -eq $n }))) { & $arma $n 'noinst' } }
        }
        'rsv' {
            # Seguros (marcados), Extremos (con riesgo, sin marcar) y los Apagados. Apagado = SOLO deshabilitado.
            # Activo o Manual: se puede marcar para apagarlo. Deshabilitado: se puede marcar para volver a prenderlo (Enc).
            $dis = @()
            # La explicacion queda corta: para que sirve y que perdes. El estado y el nombre tecnico del servicio van en el cartelito del mouse.
            foreach ($e in @($script:Elegibles.rsv)) {
                $est = Svc-Estado $e.Id
                if ($null -eq $est) { continue }
                $cuida = ($e.Nb -and $nb)
                $d = $e.Desc
                $tipSvc = (Con-Enie $(if ($est -eq 'dis') { 'Estado: Apagado.' } elseif ($est -eq 'man') { 'Estado: Manual (Windows lo inicia si hace falta).' } else { 'Estado: Activo.' })) + ' (' + $e.Id + ')'
                if ($est -eq 'dis') {
                    $x = Item $its.Count $e.Nombre $d $false 0xE74D $null 'Apagado' '#9AA0A6' $false
                    $x.Seccion = 'apag'; $x.Enc = $true
                    $x.Tip = $tipSvc; Poner-Uso $x $e
                    $dis += $x
                    $x.Clave = $e.Id
                    continue
                }
                if ($e.Ext) {
                    $x = Item $its.Count $e.Nombre $d $false 0xE7BA $null $(if ($e.Aviso) { $e.Aviso } else { 'Extremo: se pierde una funcion' }) $(if ($e.Aviso) { '#F28B82' } else { '#E5B567' }) $false
                    $x.Seccion = 'ext'; $x.Aviso = [string]$e.Aviso
                }
                else {
                    $x = Item $its.Count $e.Nombre $d ($e.Def -and -not $cuida) 0xE713 $null $(if ($cuida) { 'Notebook: mejor dejarlo' } else { 'Seguro de apagar' }) $(if ($cuida) { '#E5B567' } else { '#81C995' }) $false
                    $x.Seccion = 'seg'
                }
                $x.Tip = $tipSvc; Poner-Uso $x $e
                $x.Clave = $e.Id
                $its.Add($x)
            }
            foreach ($x in $dis) { $its.Add($x) }
        }
        'dold' {
            foreach ($e in @($script:Elegibles.dold)) { $x = Item $its.Count $e.Nombre $e.Desc $true 0xE74D $null '' '' $false; $x.Clave = $e.Id; $its.Add($x) }
        }
        'dball' {
            foreach ($a in @(@(try { Get-AppxPackage -AllUsers -ErrorAction Stop } catch { Get-AppxPackage -ErrorAction SilentlyContinue }) | Where-Object { (-not $_.IsFramework) -and (-not $_.NonRemovable) -and ($_.SignatureKind -ne 'System') -and ($_.Name -notmatch $script:KeepModernas) } | Sort-Object Name -Unique)) {
                $x = Item $its.Count (Nombre-App ([string]$a.Name)) ([string]$a.Name) $true 0xE71D $null '' '' $false; $x.Clave = [string]$a.Name; $x.Loc = [string]$a.InstallLocation; $its.Add($x)
            }
        }
    }
    return , $its
}

$TextosSubmenu = @{
    ini   = @('Limpiar arranque', 'Marca los programas que NO queres que se abran solos al prender la PC. Se apagan igual que desde el Administrador de tareas: se vuelven a prender con Restablecer. Los de drivers y perifericos (audio, mouse, RGB) mejor dejalos.')
    db    = @('Apps del Sistema', 'Marca las apps del sistema que queres borrar. Las protegidas por Windows (Edge, Bing, Cross-device, Widgets, Copilot y otras opcionales) llevan un icono de alerta: se borran a la fuerza y no se revierten facil, y la app te avisa antes de aplicar. Las que ya se borraron salen en gris, las que ya no estan en tu PC (las borraste antes, con Brio o sin el) van aparte en "Ya no estan en tu PC" y SI cuentan en el contador, y las que Windows termina de quitar al reiniciar dicen "Se quita al reiniciar".')
    rsv   = @('Servicios del Sistema', 'Cada servicio muestra su estado: Activo, Manual (Windows lo inicia si hace falta) o Apagado. Marca los que queres apagar: los Seguros vienen marcados; los Extremos (con alerta) los marcas vos y cada uno dice que se pierde. Un servicio en Manual o Activo NO esta apagado hasta que lo apagues aca. Los Apagados salen en gris: marcalos para volver a prenderlos uno por uno. Ninguno toca Windows Hello ni el PIN.')
    dold  = @('Borrar apps antiguas', 'Marca las apps antiguas que queres BORRAR. Lo que dejes sin marcar se queda.')
    dball = @('Borrar apps modernas', 'Marca las apps modernas que queres BORRAR. Lo que dejes sin marcar se queda.')
}
# Devuelve @{ Valor = ids elegidos separados con tab; Prot = nombres protegidos elegidos } o $null si cancelaste.
function Submenu-Opcion([string]$id) {
    $its = Items-Submenu $id
    if ($its.Count -eq 0) { return @{ Valor = ''; Prot = @() } }
    $tx = $TextosSubmenu[$id]
    $txd = $tx[1]
    # Avisa si una version vieja de Brio dejo apagado el servicio de biometria (Windows Hello huella/cara)
    if (($id -eq 'rsv') -and ((Leer-Svc 'WbioSrvc') -eq 4)) { $txd += "`n`n" + 'Atencion: Windows Hello (huella y cara) esta apagado por una version anterior de Brio. Restablecer esta opcion lo devuelve.' }
    $r = Elegir-Lista (Con-Enie $tx[0]) (Con-Enie $txd) $its '' $null $true (@('db', 'rsv') -contains $id)
    if ($null -eq $r) { return $null }
    $idx = @(([string]$r -split ',') | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ })
    $sel = @($idx | ForEach-Object { $its[$_] })
    return @{ Valor = (@($sel | Where-Object { -not $_.Enc } | ForEach-Object { $_.Clave }) -join "`t"); On = @($sel | Where-Object { $_.Enc } | ForEach-Object { $_.Clave }); Prot = @($sel | Where-Object { $_.Prot } | ForEach-Object { $_.Nombre }); ProtIds = @($sel | Where-Object { $_.Prot } | ForEach-Object { $_.Clave }); Av = @($sel | Where-Object { $_.Aviso }); Cel = @($sel | Where-Object { $_.Cel -and (-not $_.Enc) }) }
}

# ------------------------------------------------------------
# Dispositivos conectados que dependen de lo que se va a aplicar (musicos: MIDI e interfaces de audio; ademas
# impresoras, joysticks, Bluetooth, biometria, tarjetas, camaras y escaneres). Solo se LEE; se hace una vez y queda guardado.
# ------------------------------------------------------------
function Leer-Dispositivos {
    if ($script:Dispositivos) { return $script:Dispositivos }
    $d = @{ audio = @(); midi = @(); asio = @(); bt = @(); imp = @(); joy = @(); bio = @(); cam = @(); tarj = @() }
    $pnp = @()
    try { $pnp = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter 'Present=TRUE' -ErrorAction Stop) } catch { }
    foreach ($e in $pnp) {
        $n = [string]$e.Name; if (-not $n) { continue }
        $c = [string]$e.PNPClass; $id = [string]$e.DeviceID
        # Interfaz de audio USB, o placa de audio PCI/Thunderbolt que no es la de la mother (Realtek, HDMI, etc.)
        if (($c -eq 'MEDIA') -and (($id -like 'USB\*') -or (($id -like 'PCI\*') -and ($n -notmatch '(?i)high definition|realtek|nvidia|intel|amd|smart sound|hdmi|display|creative sound blaster|sonido|azalia')))) { $d.audio += $n }
        if (($n -match '(?i)\bmidi\b') -and ($n -notmatch '(?i)microsoft|wavetable|mapper|virtual|loop|midi 2\.0 service')) { $d.midi += $n }
        if (($c -eq 'Bluetooth') -and ($id -match '^(BTHENUM|BTHLE)\DEV_')) { $d.bt += $n }
        if (($c -in 'HIDClass', 'XboxComposite', 'XnaComposite') -and ($n -match '(?i)game controller|gamepad|joystick|controlador de juego|wheel|volante|xbox.*(controller|mando)')) { $d.joy += $n }
        if ($c -eq 'Biometric') { $d.bio += $n }
        if (($c -in 'Camera', 'Image') -and ($id -notlike 'ROOT\*')) { $d.cam += $n }
        if ($c -eq 'SmartCardReader') { $d.tarj += $n }
    }
    # Impresoras reales (sin PDF, XPS, OneNote ni Fax)
    try { $d.imp = @(Get-CimInstance -ClassName Win32_Printer -ErrorAction Stop | Where-Object { ([string]$_.Name -notmatch '(?i)^(microsoft|onenote|fax|send to|enviar|adobe pdf|root\print)') -and ([string]$_.PortName -notmatch '(?i)^(nul:|portprompt:|xpsport:)') } | ForEach-Object { [string]$_.Name }) } catch { }
    # Drivers ASIO instalados (los registran las interfaces de audio y los programas de musica)
    foreach ($ra in 'HKLM:\SOFTWARE\ASIO', 'HKLM:\SOFTWARE\WOW6432Node\ASIO') {
        try { foreach ($k in @(Get-ChildItem -LiteralPath $ra -ErrorAction Stop)) { if ($k.PSChildName -notmatch '(?i)^asio4all|^fl studio|^generic') { $d.asio += $k.PSChildName } } } catch { }
    }
    foreach ($k in @($d.Keys)) { $d[$k] = @($d[$k] | Where-Object { $_ } | Sort-Object -Unique) }
    $script:Dispositivos = $d
    return $d
}
# Opcion -> que dispositivos puede afectar y por que. Cat = categorias de Leer-Dispositivos.
$DispRiesgo = [ordered]@{
    'Gaming|pj'   = @{ Cat = @('audio', 'midi', 'asio'); Por = 'cambia la prioridad de CPU entre programas: la musica en vivo puede cortarse o tener mas latencia.' }
    'Gaming|tr'   = @{ Cat = @('audio', 'midi', 'asio'); Por = 'cambia el temporizador del sistema: puede variar la latencia de audio y MIDI.' }
    'Gaming|idle' = @{ Cat = @('audio', 'midi', 'asio'); Por = 'cambia los estados de reposo del procesador: pueden aparecer clicks o cortes de audio.' }
    'Gaming|pci'  = @{ Cat = @('audio', 'midi', 'asio'); Por = 'cambia el ahorro de energia de PCIe: una placa de audio PCIe o Thunderbolt puede cortarse.' }
    'Gaming|pe'   = @{ Cat = @('audio', 'midi'); Por = 'cambia la energia de los puertos USB: una interfaz o un instrumento USB puede comportarse distinto.' }
    'Debloat|bt'  = @{ Cat = @('bt'); Por = 'apaga el Bluetooth: estos aparatos dejan de andar.' }
    'Debloat|rmin' = @{ Cat = @('imp'); Por = 'apaga la cola de impresion: no vas a poder imprimir.' }
    'Debloat|drs' = @{ Cat = @('audio', 'midi', 'imp', 'joy', 'cam', 'bt'); Por = 'borra los drivers de lo que no esta en uso: si desenchufaste este aparato, hay que bajar su driver de nuevo.' }
}
# Devuelve @{ Claves; Texto }: las opciones marcadas con riesgo para algun dispositivo detectado y el texto del cartel
function Riesgos-Dispositivos($marcadas) {
    $claves = @(); $lin = @(); $nom = @()
    $marc = @($marcadas | Where-Object { $DispRiesgo.Contains($_) })
    if ($marc.Count -gt 0) {
        $d = Leer-Dispositivos
        foreach ($k in $marc) {
            $nn = @(); foreach ($ct in $DispRiesgo[$k].Cat) { $nn += @($d[$ct]) }
            $nn = @($nn | Sort-Object -Unique)
            if ($nn.Count -eq 0) { continue }
            $claves += $k; $nom += $nn
            $lin += ('- ' + (Titulo-De ($k -split '\|')[0] ($k -split '\|')[1]) + ': ' + (Con-Enie $DispRiesgo[$k].Por))
        }
    }
    if ($claves.Count -eq 0) { return @{ Claves = @(); Texto = '' } }
    $t = (Con-Enie 'Se detecto:') + ' ' + (@($nom | Sort-Object -Unique) -join ', ') + "`n`n" + (Con-Enie 'Lo que marcaste puede dar problemas con eso:') + "`n" + ($lin -join "`n")
    return @{ Claves = $claves; Texto = $t }
}

# Perfiles de rendimiento: al limpiar el arranque tambien sacan OneDrive y el icono de Defender de la bandeja
$PerfilesRend = @('opt', 'comp', 'nbcomp', 'ramlow', 'tiny', 'full')

# Aplica lo marcado en Debloat y Gaming, en una sola pasada (lo usan Aplicar y los perfiles).
# $perfil: con un perfil no hay carteles de choques ni submenus: se aplica la seleccion armada del perfil.
# Carpetas de Windows (Escritorio, Documentos...) que hoy viven dentro de OneDrive, con su tamano (cuenta con tope de 4 segundos: si no llega, avisa "o mas")
function Od-Resumen-UI {
    $r = @()
    $usf = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction SilentlyContinue
    if (-not $usf) { return $r }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    foreach ($k in @(@('Desktop', 'Desktop'), @('Personal', 'Documents'), @('My Pictures', 'Pictures'), @('My Music', 'Music'), @('My Video', 'Videos'), @('{374DE290-123F-4565-9164-39C4925E467B}', 'Downloads'))) {
        $v = [string]$usf.($k[0]); if (-not $v) { continue }
        $o = [Environment]::ExpandEnvironmentVariables($v).TrimEnd('\')
        if ($o -notmatch '\\OneDrive[^\\]*(\\|$)') { continue }
        $n = 0; $b = [long]0; $parcial = $false
        if (Test-Path -LiteralPath $o) {
            try {
                foreach ($f in [IO.Directory]::EnumerateFiles($o, '*', [IO.SearchOption]::AllDirectories)) {
                    $n++; try { $b += (New-Object IO.FileInfo $f).Length } catch { }
                    if ((($n % 200) -eq 0) -and ($sw.ElapsedMilliseconds -gt 4000)) { $parcial = $true; break }
                }
            } catch { $parcial = $true }
        }
        $r += @{ Normal = $k[1]; Origen = $o; Destino = (Join-Path $env:USERPROFILE $k[1]); Archivos = $n; Bytes = $b; Parcial = $parcial }
    }
    return $r
}
# Cartel de mover las carpetas de OneDrive (Escritorio, Documentos, Imagenes) a su lugar normal antes de desinstalarlo: devuelve $true si el usuario confirma
function Preguntar-Mover-OneDrive {
    $odc = @(Od-Resumen-UI)
    if ($odc.Count -eq 0) { return $false }
    $tn = 0; $tb = [long]0; $tp = $false; $lin = @()
    foreach ($c in $odc) {
        $tn += $c.Archivos; $tb += $c.Bytes; if ($c.Parcial) { $tp = $true }
        $lin += ([string]::Format((Con-Enie 'Carpeta {0}: de {1} a {2} ({3} archivos, {4} GB)'), $c.Normal, $c.Origen, $c.Destino, $c.Archivos, [math]::Round($c.Bytes / 1GB, 2)))
    }
    $msg = (Con-Enie 'OneDrive no se puede quitar mientras tus carpetas Escritorio, Documentos o Imagenes esten adentro. Brio puede devolverlas a su lugar normal moviendo TODO su contenido (es lo mismo que Propiedades > Ubicacion > Restaurar valores predeterminados > Mover):') + "`n`n" + ($lin -join "`n") + "`n" +
        [string]::Format((Con-Enie $(if ($tp) { 'Total: {0} archivos, {1} GB o mas' } else { 'Total: {0} archivos, {1} GB' })), $tn, [math]::Round($tb / 1GB, 2)) + "`n`n" +
        (Con-Enie 'SIN VUELTA AUTOMATICA: Restablecer no deshace este movimiento.') + "`n`n" +
        (Con-Enie 'Los programas con rutas dentro de OneDrive (repos git, proyectos, accesos directos, saves de juegos, editores abiertos) van a cambiar de ruta. Antes de seguir, cerra editores, terminales, Claude Code, git y juegos que usen esas carpetas.') + "`n`n" +
        (Con-Enie 'Antes de mover, Brio revisa que no haya archivos solo en la nube, que haya espacio libre, rutas largas, enlaces y archivos abiertos; si algo falla, no se mueve nada. Si el destino ya tiene un archivo con el mismo nombre no se pisa: el de OneDrive queda como "nombre (desde OneDrive)".') + "`n`n" +
        (Con-Enie 'Si no confirmas, OneDrive no se desinstala y todo queda como esta.')
    return [bool](Confirmar (Con-Enie 'Mover tus carpetas fuera de OneDrive') $msg (Con-Enie 'Mover y quitar OneDrive') '#F87171' (Con-Enie 'No mover'))
}

function Aplicar-Seleccion([string]$perfil = '') {
    if (-not $perfil) { Revisar-Conflictos '' }
    $selD = Elegidas 'Debloat'
    $selG = Elegidas 'Gaming'
    if (($selD.Count + $selG.Count) -eq 0) { Avisar 'Aplicar' 'No marcaste ninguna opcion.'; return }
    # Lo que toca Xbox / Game Bar / Game Pass / Minecraft: se pregunta antes (Cancelar / Todo menos esto / Aplicar).
    $xbx = @(@($selD | ForEach-Object { 'Debloat|' + $_ }) + @($selG | ForEach-Object { 'Gaming|' + $_ }) | Where-Object { $AvisosXbox.Contains($_) })
    if ($xbx.Count -gt 0) {
        $lin = @($xbx | ForEach-Object { '- ' + (Titulo-De ($_ -split '\|')[0] ($_ -split '\|')[1]) + ': ' + (Con-Enie $AvisosXbox[$_]) })
        $q = (Con-Enie 'Marcaste ajustes que tocan Xbox, la Game Bar, Game Pass o Minecraft:') + "`n" + ($lin -join "`n") + "`n`n" + $(if (Unico-Aviso $xbx) { Con-Enie 'Si usas Xbox, Game Pass o Minecraft, toca "Cancelar".' } else { Con-Enie 'Si usas Xbox, Game Pass o Minecraft, toca "Todo menos esto".' })
        $r3 = Preguntar-Tres ($Aviso + ' Xbox, Game Pass y Minecraft') $q $xbx $perfil
        if ($r3 -eq 'salir') { return }
        if ($r3 -eq 'menos') {
            $selD = Elegidas 'Debloat'
            $selG = Elegidas 'Gaming'
            if (($selD.Count + $selG.Count) -eq 0) { return }
        }
    }
    # Lo que borra partes de Windows sin vuelta atras: se pregunta antes (Cancelar / Todo menos esto / Aplicar).
    $svs = @(@($selD | ForEach-Object { 'Debloat|' + $_ }) + @($selG | ForEach-Object { 'Gaming|' + $_ }) | Where-Object { $SinVuelta.Contains($_) })
    # Si llegaron marcadas sin pasar por los 3 carteles (un perfil, por ejemplo), se piden ahora; si no los aceptas se desmarcan y sigue lo demas
    if (($svs.Count -gt 0) -and (-not (Desbloquear-SinVuelta))) {
        foreach ($kv in $svs) { $pp, $ii = $kv -split '\|'; if ($Casillas[$pp][$ii]) { $Casillas[$pp][$ii].IsChecked = $false } }
        Actualizar-Contador
        $selD = Elegidas 'Debloat'
        $selG = Elegidas 'Gaming'
        if (($selD.Count + $selG.Count) -eq 0) { return }
        $svs = @()
    }
    if ($svs.Count -gt 0) {
        $lin = @($svs | ForEach-Object { '- ' + (Titulo-De ($_ -split '\|')[0] ($_ -split '\|')[1]) + ': ' + (Con-Enie $SinVuelta[$_]) })
        $q = (Con-Enie 'Marcaste opciones que BORRAN partes de Windows y NO SE PUEDEN RESTABLECER desde la app:') + "`n" + ($lin -join "`n") + "`n`n" + $(if (Unico-Aviso $svs) { Con-Enie 'Para volver atras puede hacer falta reinstalar Windows. Crea un punto de restauracion antes y hace una copia de lo importante. Si no estas seguro, toca "Cancelar".' } else { Con-Enie 'Para volver atras puede hacer falta reinstalar Windows. Crea un punto de restauracion antes y hace una copia de lo importante. Si no estas seguro, toca "Todo menos esto".' })
        $r3 = Preguntar-Tres ($Aviso + ' Sin vuelta atras') $q $svs $perfil
        if ($r3 -eq 'salir') { return }
        if ($r3 -eq 'menos') {
            $selD = Elegidas 'Debloat'
            $selG = Elegidas 'Gaming'
            if (($selD.Count + $selG.Count) -eq 0) { return }
        }
    }
    # Dispositivos que tenes conectados y que dependen de lo marcado (MIDI, interfaces de audio, impresoras, Bluetooth...)
    $dvr = Riesgos-Dispositivos @(@($selD | ForEach-Object { 'Debloat|' + $_ }) + @($selG | ForEach-Object { 'Gaming|' + $_ }))
    if ($dvr.Claves.Count -gt 0) {
        $r3 = Preguntar-Tres ($Aviso + ' Dispositivos conectados') $dvr.Texto $dvr.Claves $perfil '#60A5FA'
        if ($r3 -eq 'salir') { return }
        if ($r3 -eq 'menos') {
            $selD = Elegidas 'Debloat'
            $selG = Elegidas 'Gaming'
            if (($selD.Count + $selG.Count) -eq 0) { return }
        }
    }
    # Drivers que faltan: no se aplica nada hasta instalarlos (te lleva a Herramientas)
    $faltan = @(@($selD | ForEach-Object { 'Debloat|' + $_ }) + @($selG | ForEach-Object { 'Gaming|' + $_ }) | Where-Object { $script:DrvFalta.ContainsKey($_) })
    if ($faltan.Count -gt 0) { Pedir-Drivers $faltan; return }

    $vG = @{}
    foreach ($id in $selG) { $vG['XR_' + $id] = 'S' }
    if (($selG -contains 'pri') -or ($selG -contains 'afi') -or ($selG -contains 'qos')) {
        # Prioridad alta, afinidad y prioridad de red: cada una con su propia lista de juegos guardada
        $L = Leer-Listas
        $jugDe = @{}
        foreach ($k in @($JuegosOpc.Keys | Where-Object { $selG -contains $_ })) {
            $jug = @(Procesos-De (Cat-Juegos) $L[$k])
            if ($jug.Count -eq 0) {
                if (-not (Editar-Juegos $k $false)) { return }
                $L = Leer-Listas
                $jug = @(Procesos-De (Cat-Juegos) $L[$k])
                if ($jug.Count -eq 0) { Avisar $JuegosOpc[$k].Titulo $JuegosOpc[$k].Vacia; return }
            }
            $jugDe[$k] = $jug
        }
        $fon = @(Procesos-De $AfiFondoCat $L.fondo)
        # La lista que nunca elegiste queda guardada con los juegos que se aplicaron
        $guardar = $false
        foreach ($k in $jugDe.Keys) { if ($null -eq $L[$k]) { $L[$k] = $jugDe[$k]; $guardar = $true } }
        if ($null -eq $L.fondo) { $L.fondo = $fon; $guardar = $true }
        if ($guardar) { Guardar-Listas $L }
        if ($selG -contains 'pri') { $vG['PRIOJ'] = ($jugDe.pri -join ','); $vG['PRIOSYNC'] = '1' }
        if ($selG -contains 'qos') { $vG['QOSJ'] = ($jugDe.qos -join ',') }
        if ($selG -contains 'afi') {
            $vG['AFIAPP'] = '1'
            $vG['AFIJ'] = ($jugDe.afi -join ',')
            if ($fon.Count -gt 0) { $vG['AFIF'] = ($fon -join ',') }
        }
    }

    if ($selG -contains 'vpf') {
        # Velocidad base del puntero a la resolucion nativa (10 = la de Windows)
        $bv = $null
        while ($true) {
            $t = Pedir-Texto (Con-Enie 'Velocidad base del puntero') (Con-Enie 'Escribi un numero de 1 a 20: la velocidad que queres a la resolucion nativa de tu monitor (10 es la de Windows). Al cambiar de resolucion, Brio ajusta la velocidad solo para que se sienta igual.') '10'
            if ($null -eq $t) { break }
            if (($t.Trim() -match '^\d{1,2}$') -and ([int]$t.Trim() -ge 1) -and ([int]$t.Trim() -le 20)) { $bv = [int]$t.Trim(); break }
            Avisar 'Velocidad base del puntero' 'Escribi un numero entero entre 1 y 20.'
        }
        if ($null -eq $bv) {
            $Casillas.Gaming['vpf'].IsChecked = $false; $vG.Remove('XR_vpf')
            Actualizar-Contador
            $selD = Elegidas 'Debloat'; $selG = Elegidas 'Gaming'
            if (($selD.Count + $selG.Count) -eq 0) { return }
        } else { $vG['PTRBASE'] = [string]$bv }
    }

    if ($selG -contains 'fso') {
        # Juegos con pantalla completa real: los que elegiste (sin lista, el script toma todos los que detecta)
        $fs = Leer-Lista-Fso
        if ($null -ne $fs) { $vG['FSOSEL'] = '1'; $vG['FSOJ'] = (@($fs) -join ',') }
    }

    $vD = @{}
    if ($perfil -and ($selD -contains 'db') -and ($script:PerfilDejar.Count -gt 0)) { $vD['XKEEP_db'] = ($script:PerfilDejar -join "`t") }
    if (-not $perfil) {
        # Submenus en cadena: uno por cada opcion con lista. Cancelar uno solo desmarca esa opcion y sigue con el resto.
        $prot = @(); $protIds = @(); $avSvc = @(); $celSub = @()
        foreach ($sid in 'ini', 'db', 'rsv', 'dold', 'dball') {
            if ($selD -notcontains $sid) { continue }
            $r = Submenu-Opcion $sid
            if (($null -eq $r) -or ((-not $r.Valor) -and (-not $r.On))) {
                $Casillas.Debloat[$sid].IsChecked = $false
                continue
            }
            if ($r.On) {
                # Servicios que se vuelven a prender: resumen y confirmacion (no hace falta el cartel de 3 botones)
                $nOff = @(([string]$r.Valor) -split "`t" | Where-Object { $_ }).Count
                if (-not (Confirmar 'Servicios del Sistema' ((Con-Enie 'Servicios a prender') + ' (' + @($r.On).Count + '): ' + (@($r.On) -join ', ') + '. ' + (Con-Enie 'Servicios a apagar') + ': ' + $nOff + '.' + "`n`n" + (Con-Enie 'Cada uno vuelve a como estaba antes de apagarlo (o a como lo deja Windows).')) 'Aplicar' '#60A5FA' 'Cancelar')) { $Casillas.Debloat[$sid].IsChecked = $false; continue }
                $vD['XSEL_rsvon'] = (@($r.On) -join "`t")
            }
            $vD['XSEL_' + $sid] = $(if ($r.Valor) { $r.Valor } else { '-' })
            $prot += $r.Prot; $protIds += $r.ProtIds
            if ($r.Av) { $avSvc += $r.Av }
            foreach ($c in @($r.Cel)) { if ($c) { $celSub += @{ Sid = $sid; It = $c } } }
        }
        # OneDrive en Apps del Sistema con las carpetas dentro de OneDrive: se ofrece moverlas a su lugar normal (con todo su contenido) antes de desinstalar
        if ($vD['XSEL_db'] -and ((([string]$vD['XSEL_db']) -split "`t") -contains 'OneDrive')) {
            if (Preguntar-Mover-OneDrive) { $vD['ODMOVER'] = '1' }
        }
        if ($prot.Count -gt 0) {
            $q = (Con-Enie 'Elegiste borrar apps protegidas por Windows:') + ' ' + ($prot -join ', ') + "`n`n" + (Con-Enie 'Se quitan con el metodo que usa Windows para retirar apps (las marca como fin de vida para todos los usuarios). NO se pueden revertir facil: para recuperarlas puede hacer falta una actualizacion grande de Windows o reinstalarlo.')
            if ($protIds -contains 'WEBVIEW2') { $q += "`n`n" + (Con-Enie 'PELIGRO con WebView2: lo usan Teams nuevo, Office, los Widgets, el inicio de sesion con cuenta Microsoft de algunas apps y muchos programas de escritorio. Sin WebView2 esas apps pueden fallar o no abrir. Brio ademas bloquea que Edge Update lo reinstale solo: para volver a tenerlo hay que borrar esa politica (el comando queda en el log) y usar el instalador Evergreen de Microsoft.') }
            $r3 = Preguntar-Tres ($Aviso + ' Apps protegidas') ($q + ' ' + (Con-Enie 'Aca "Todo menos esto" aplica todo lo demas pero no borra las apps protegidas.')) @() $perfil
            if ($r3 -eq 'salir') { return }
            if ($r3 -eq 'menos') {
                $quitar = @($protIds)
                $vD['XSEL_db'] = (@(([string]$vD['XSEL_db']) -split "`t" | Where-Object { $_ -and ($quitar -notcontains $_) }) -join "`t")
                if (-not $vD['XSEL_db']) { $vD.Remove('XSEL_db'); $Casillas.Debloat['db'].IsChecked = $false }
            }
        }
        if ($avSvc.Count -gt 0) {
            # Servicios que tocan el inicio de sesion, las llaves de seguridad, la camara de Hello o el celular
            $q = (Con-Enie 'Marcaste servicios que pueden afectar el inicio de sesion o el celular:') + "`n" + (@($avSvc | ForEach-Object { '- ' + (Con-Enie $_.Nombre) + ': ' + (Con-Enie $_.Aviso) }) -join "`n") + "`n`n" + (Con-Enie 'Si apagas esto, esas funciones dejan de andar hasta que restablezcas "Servicios del Sistema" (y reinicies). El PIN de Windows y la huella no dependen de ellos.')
            $r3 = Preguntar-Tres ($Aviso + ' Servicios') ($q + ' ' + (Con-Enie 'Aca "Todo menos esto" aplica todo lo demas pero no apaga estos servicios.')) @() $perfil
            if ($r3 -eq 'salir') { return }
            if ($r3 -eq 'menos') {
                $quitar = @($avSvc | ForEach-Object { $_.Clave })
                $vD['XSEL_rsv'] = (@(([string]$vD['XSEL_rsv']) -split "`t" | Where-Object { $_ -and ($quitar -notcontains $_) }) -join "`t")
                if (-not $vD['XSEL_rsv']) { $vD.Remove('XSEL_rsv'); $Casillas.Debloat['rsv'].IsChecked = $false }
            }
        }
        # Lo que corta o toca el celular unido a la PC (Vincular con el telefono, Compartir cerca): opciones sueltas y apps de los submenus.
        # Con un perfil no sale: lo pregunta la lista de "Antes de aplicar" (Celular unido a la PC).
        $celOpc = @(@(Elegidas 'Debloat' | ForEach-Object { 'Debloat|' + $_ }) + @(Elegidas 'Gaming' | ForEach-Object { 'Gaming|' + $_ }) | Where-Object { $AvisosCelular.Contains($_) })
        $celApps = @($celSub | Where-Object { ((([string]$vD['XSEL_' + $_.Sid]) -split "`t") -contains [string]$_.It.Clave) })
        if (($celOpc.Count + $celApps.Count) -gt 0) {
            $lin = @(@($celOpc | ForEach-Object { '- ' + (Titulo-De ($_ -split '\|')[0] ($_ -split '\|')[1]) + ': ' + (Con-Enie $AvisosCelular[$_]) }) + @($celApps | ForEach-Object { '- ' + (Con-Enie ([string]$_.It.Nombre)) + ': ' + (Con-Enie ([string]$_.It.Cel)) }))
            $q = (Con-Enie 'Marcaste cosas que usa el celular para unirse con la PC (Vincular con el telefono, con iPhone o Android, y Compartir cerca):') + "`n" + ($lin -join "`n") + "`n`n" + $(if (Unico-Aviso $celOpc) { Con-Enie 'Si unis tu celular con la PC para ver los mensajes o pasarte cosas, toca "Cancelar".' } else { Con-Enie 'Si unis tu celular con la PC para ver los mensajes o pasarte cosas, toca "Todo menos esto": se aplica lo demas y esto queda como esta.' })
            $r3 = Preguntar-Tres ($Aviso + ' Celular y PC') $q $celOpc $perfil
            if ($r3 -eq 'salir') { return }
            if ($r3 -eq 'menos') {
                foreach ($sid in @($celApps | ForEach-Object { $_.Sid } | Select-Object -Unique)) {
                    $quitar = @($celApps | Where-Object { $_.Sid -eq $sid } | ForEach-Object { [string]$_.It.Clave })
                    $vD['XSEL_' + $sid] = (@(([string]$vD['XSEL_' + $sid]) -split "`t" | Where-Object { $_ -and ($quitar -notcontains $_) }) -join "`t")
                    if (-not $vD['XSEL_' + $sid]) { $vD.Remove('XSEL_' + $sid); $Casillas.Debloat[$sid].IsChecked = $false }
                }
            }
        }
        Actualizar-Contador
        $selD = Elegidas 'Debloat'
        $selG = Elegidas 'Gaming'
        if (($selD.Count + $selG.Count) -eq 0) { return }
    } elseif (($PerfilesRend -contains $perfil) -and ($selD -contains 'ini')) {
        $vD['XINI_EXTRA'] = $(if ($script:PerfilDejar -contains 'OneDrive') { 'SecurityHealth' } else { 'SecurityHealth|OneDrive' })
    }
    # Los perfiles tambien sacan OneDrive (salvo que hayas elegido dejarlo): mismo cartel de mover las carpetas
    if ($perfil -and ($selD -contains 'db') -and ($script:PerfilDejar -notcontains 'OneDrive') -and (Preguntar-Mover-OneDrive)) { $vD['ODMOVER'] = '1' }
    if (($perfil -eq 'tiny') -and ($selD -contains 'rsv')) {
        # RAM minima apagaba tambien los servicios extremos: ahora son los Seguros y los Extremos que NO tocan el inicio de sesion, las tarjetas, la camara ni el celular.
        # Los que antes eran opciones sueltas (De) solo si el perfil tenia esa opcion (campo Rsv)
        $deTiny = @((Perfil-De 'tiny').Rsv)
        $vD['XSEL_rsv'] = (@($script:Elegibles.rsv | Where-Object { (-not $_.Aviso) -and (-not ($_.Nb -and $script:EsNotebook)) -and ((-not $_.De) -or ($deTiny -contains $_.De)) } | ForEach-Object { $_.Id }) -join "`t")
    } elseif ($perfil -and ($selD -contains 'rsv') -and (@((Perfil-De $perfil).Rsv | Where-Object { $_ }).Count -gt 0)) {
        # Los demas perfiles: los Seguros de siempre (como sin submenu) y los servicios de las opciones sueltas que tenia el perfil (campo Rsv)
        $dePf = @((Perfil-De $perfil).Rsv)
        $vD['XSEL_rsv'] = (@($script:Elegibles.rsv | Where-Object { ($_.Def -and (-not ($_.Nb -and $script:EsNotebook))) -or ($_.De -and ($dePf -contains $_.De)) } | ForEach-Object { $_.Id }) -join "`t")
    }
    foreach ($id in $selD) { $vD['XR_' + $id] = 'S' }

    $n = $selD.Count + $selG.Count
    if (-not $perfil) {
        $txtN = $(if ($n -eq 1) { 'Se va a aplicar 1 cambio.' } else { 'Se van a aplicar ' + $n + ' cambios.' })
        if (-not (Confirmar 'Aplicar cambios' ($txtN + ' Seguir?') 'Aplicar' '#60A5FA' 'Cancelar')) { return }
    }

    $tareas = @()
    $nD = $selD.Count
    if (Preguntar-Punto $selD) { $vD['XR_rp'] = 'S'; $nD++ }
    if ($nD -gt 0) { $tareas += [pscustomobject]@{ Nombre = $(if ($selD.Count -gt 0) { 'Debloat y privacidad' } else { 'Punto de restauracion' }); Ruta = $Rutas.Debloat; Vars = $vD; Cambios = $nD; Visible = $false; Tipo = 'opciones' } }
    if ($selG.Count -gt 0) { $tareas += [pscustomobject]@{ Nombre = 'Zona gamer'; Ruta = $Rutas.Gaming; Vars = $vG; Cambios = $selG.Count; Visible = $false; Tipo = 'opciones' } }
    $titulos = @(@($selD | ForEach-Object { Titulo-De 'Debloat' $_ }) + @($selG | ForEach-Object { Titulo-De 'Gaming' $_ }))
    Correr $tareas $true 'Aplicando cambios'
    if ($script:Corrida) { $script:Corrida.Titulos = $titulos }
}

# Restablece lo marcado en Debloat y Gaming a como viene Windows: es la misma pasada que Aplicar, pero con R.
# Para restablecer todo: "Marcar todo" en las dos paginas y despues Restablecer seleccionadas.
function Restablecer-Seleccion {
    $total = (Elegidas 'Debloat').Count + (Elegidas 'Gaming').Count
    if ($total -eq 0) { Avisar 'Restablecer' 'No marcaste ninguna opcion. Marca las que quieras volver a como vienen en Windows (con "Marcar todo" en Debloat y en Gaming restableces todo).'; return }
    $tareas = @(); $n = 0; $sinR = @(); $sel = @()
    foreach ($p in 'Debloat', 'Gaming') {
        $v = @{}; $c = 0
        foreach ($id in (Elegidas $p)) {
            $it = @($Opciones[$p] | Where-Object { $_.Id -eq $id })[0]
            if ($it -and $it.ConR) { $v['XR_' + $id] = 'R'; $c++; $sel += ($p + '|' + $id) } else { $sinR += (Titulo-De $p $id) }
        }
        if ($c -gt 0) { $tareas += [pscustomobject]@{ Nombre = ('Restablecer ' + $p); Ruta = $Rutas[$p]; Vars = $v; Cambios = $c; Visible = $false; Tipo = 'opciones' }; $n += $c }
    }
    if ($n -eq 0) { Avisar 'Restablecer' ('Las opciones que marcaste no tienen restablecimiento: ' + ($sinR -join ', ') + '.'); return }
    $m = $(if ($n -eq 1) { 'Se va a restablecer 1 opcion a como viene en Windows.' } else { 'Se van a restablecer ' + $n + ' opciones a como vienen en Windows.' })
    $notas = @()
    if ($sel -contains 'Debloat|bl') { $notas += 'BitLocker solo deja de estar bloqueado: no vuelve a cifrar el disco.' }
    if (($sel -contains 'Debloat|wg') -or ($sel -contains 'Gaming|xb')) { $notas += 'Los Widgets y la Game Bar se reinstalan (tarda un poco mas).' }
    if ($sel -contains 'Gaming|xbt') { $notas += 'Xbox se reinstala desde la Store con winget (hace falta internet). Xbox TCUI y la transcripcion del chat de Xbox los instala la app de Xbox o la Store cuando hagan falta. Despues reinicia la PC.' }
    if ($notas.Count -gt 0) { $m += ("`n`n" + 'Tene en cuenta: ' + ($notas -join ' ')) }
    if ($sinR.Count -gt 0) {
        # Marcaste alguna que no se puede restablecer: se avisa cuales y se pregunta si seguir con el resto
        $q = ('Hay ajustes que no se pueden restablecer y se van a saltear:' + "`n" + (($sinR | ForEach-Object { '- ' + $_ }) -join "`n") + "`n`n" + $m + "`n`n" + 'Deseas continuar igualmente?')
        if (-not (Confirmar 'Algunos ajustes no se pueden restablecer' $q 'Continuar igualmente' '#B3412F' 'Cancelar')) { return }
    } else {
        if (-not (Confirmar 'Restablecer seleccionadas' ($m + "`n`n" + 'Seguir?') 'Restablecer' '#B3412F' 'Cancelar')) { return }
    }
    if (Preguntar-Punto @()) {
        $tD = @($tareas | Where-Object { $_.Ruta -eq $Rutas.Debloat })[0]
        if ($tD) { $tD.Vars['XR_rp'] = 'S'; $tD.Cambios++ }
        else { $tareas = @([pscustomobject]@{ Nombre = 'Punto de restauracion'; Ruta = $Rutas.Debloat; Vars = @{ XR_rp = 'S' }; Cambios = 1; Visible = $false; Tipo = 'opciones' }) + $tareas }
    }
    Correr $tareas $true 'Restableciendo ajustes'
}

$ui.BtnRestablecer.Add_Click({ Restablecer-Seleccion })

$ui.BtnAplicar.Add_Click({
    $p = $script:Pagina

    if ($p -eq 'Limpieza') {
        $v = @{}
        foreach ($k in $Casillas.Limpieza.Keys) { $v[$k] = $(if ($Casillas.Limpieza[$k].IsChecked) { '1' } else { '0' }) }
        $msj = (Con-Enie 'Cerra los juegos y programas abiertos antes de seguir.')
        # Windows.old siempre tarda mucho: se avisa antes
        if (($v['CLEAN_OLD'] -eq '1') -and (Test-Path -LiteralPath (Join-Path $env:SystemDrive 'Windows.old'))) { $msj += "`n`n" + (Con-Enie 'Tenes la carpeta Windows.old: borrarla siempre tarda mucho (de 5 a 20 minutos). Lo que la tenga abierto se cierra solo.') }
        if (($v['CLEAN_APPS'] -eq '1') -or ($v['CLEAN_DL'] -eq '1')) {
            $msj += "`n`n" + (Con-Enie ($Aviso + ' OJO CON LAS PARTIDAS GUARDADAS: ')) + (Con-Enie $(if ($v['CLEAN_APPS'] -eq '1') { 'los restos de apps desinstaladas pueden incluir partidas y configuraciones de juegos que ya no tenes instalados. ' } else { '' })) + (Con-Enie $(if ($v['CLEAN_DL'] -eq '1') { 'Descargas se vacia por completo y no va a la papelera. ' } else { '' })) + (Con-Enie 'Si no copiaste lo que quieras conservar, se pierde para siempre.')
        }
        if (-not (Confirmar 'Limpiar cache' $msj 'Limpiar' '#60A5FA' 'Cancelar')) { return }
        Correr @([pscustomobject]@{ Nombre = 'Limpieza'; Ruta = $Rutas.Limpieza; Vars = $v; Cambios = 1; Visible = $false; Tipo = 'limpieza' }) $false 'Limpiando la cache'
        return
    }

    Aplicar-Seleccion
})

# ------------------------------------------------------------
# Salir: pregunta si queres salir y, si no lo apagaste, muestra el mensaje de Ko-fi
# ------------------------------------------------------------
$KoFi = 'https://ko-fi.com/011xuca'
$script:SalirYa = $false
function Confirmar-Salida {
    $mostrarKofi = ([string](Leer-Config)['kofi']) -ne '0'
    $w = Nuevo-Dialogo 500
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((Nuevo-Texto 'Seguro que queres salir?' 17 '#FFFFFF' $true)) | Out-Null
    $chk = $null
    if ($mostrarKofi) {
        $caja = New-Object Windows.Controls.Border
        $caja.CornerRadius = 10; $caja.Background = (Pincel '#18243A'); $caja.BorderBrush = (Pincel '#60A5FA'); $caja.BorderThickness = 1
        $caja.Padding = '14,12'; $caja.Margin = '0,14,0,0'
        $sk = New-Object Windows.Controls.StackPanel
        $m = Nuevo-Texto 'Este proyecto es gratis y lo hago en mi tiempo libre. Si te sirvio y queres apoyarme, podes donarme un Ko-fi:' 13 '#C3C8D0' $false
        $m.LineHeight = 20
        $sk.Children.Add($m) | Out-Null
        $link = Nuevo-Texto $KoFi 12.5 '#60A5FA' $false
        $link.Margin = '0,4,0,0'
        $sk.Children.Add($link) | Out-Null
        $bK = Nuevo-Boton 'Apoyar en Ko-fi' '#60A5FA'; $bK.Foreground = (Pincel '#0B1B33')
        $bK.HorizontalAlignment = 'Left'
        $bK.Add_Click({ Abrir-Normal $KoFi })
        $sk.Children.Add($bK) | Out-Null
        $caja.Child = $sk
        $sp.Children.Add($caja) | Out-Null
        $chk = New-Object Windows.Controls.CheckBox
        $chk.Margin = '0,12,0,0'; $chk.VerticalContentAlignment = 'Center'
        $chk.Content = (Nuevo-Texto 'No volver a mostrar el mensaje de Ko-fi' 12.5 '#C3C8D0' $false)
        $sp.Children.Add($chk) | Out-Null
    }
    $bNo = Nuevo-Boton 'Cancelar'; $bNo.IsCancel = $true
    $bSi = Nuevo-Boton 'Salir' '#B3412F'; $bSi.IsDefault = $true
    $bSi.Add_Click({ [Windows.Window]::GetWindow($this).DialogResult = $true })
    $sp.Children.Add((Fila-Botones @() @($bNo, $bSi))) | Out-Null
    $w.Content.Child = $sp
    $ok = ($w.ShowDialog() -eq $true)
    # "No volver a mostrar" se guarda aunque toques Cancelar
    if ($chk -and ($chk.IsChecked -eq $true)) { Guardar-Config 'kofi' '0' }
    return $ok
}

# Cierre suave: todo se desvanece hasta quedar el color del fondo y recien ahi se cierra la ventana
$script:Cerrando = $false
# Si la app se vuelve a abrir (tema, idioma o actualizacion), la ventana vacia espera un rato mas
# para que la nueva aparezca encima antes de que esta se cierre.
function Cerrar-Suave([bool]$reabre) {
    if ($script:Cerrando) { return }
    $script:Cerrando = $true
    $script:EsperaCierre = $(if ($reabre) { 1800 } else { 500 })
    $a = [Windows.Media.Animation.DoubleAnimation]::new(1.0, 0.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(950)))
    $a.EasingFunction = $script:Suave
    # Minimizada no se dibuja nada (la animacion queda frenada): se cierra en el momento
    # Cerrar la ventana dentro del evento Closing da error en WPF: se hace apenas termina el evento
    if ($win.WindowState -eq 'Minimized') { $win.Dispatcher.BeginInvoke([Action]{ Cerrar-Ya }) | Out-Null; return }
    # El reloj cuenta aparte de la animacion, asi se cierra aunque la minimices a mitad del desvanecido
    $script:TimerCierre = New-Object Windows.Threading.DispatcherTimer
    $script:TimerCierre.Interval = [TimeSpan]::FromMilliseconds(950 + $script:EsperaCierre)
    $script:TimerCierre.Add_Tick({ Cerrar-Ya })
    $script:TimerCierre.Start()
    $win.Content.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
}

function Cerrar-Ya {
    if ($script:TimerCierre) { $script:TimerCierre.Stop() }
    if ($script:SalirYa) { return }
    $script:SalirYa = $true
    $win.Close()
}

# Si la minimizas mientras se desvanece, se cierra enseguida en vez de quedar esperando en la barra de tareas
$win.Add_StateChanged({ if ($script:Cerrando -and ($win.WindowState -eq 'Minimized')) { Cerrar-Ya } })

$win.Add_Closing({
    param($s, $e)
    # Al actualizar o cambiar de idioma la app se cierra sola para abrirse de nuevo: no se pregunta nada
    if ($script:SalirYa) { return }
    # Ya se esta desvaneciendo para cerrarse
    if ($script:Cerrando) { $e.Cancel = $true; return }
    if ($script:Proc -and -not $script:Proc.HasExited) {
        $m = $(if ($script:Tarea -and -not $script:Tarea.Visible) { 'Todavia se estan aplicando cambios. Si cerras la app, el script sigue en segundo plano hasta terminar.' } else { 'Todavia se esta aplicando un script. Si cerras la app, el script sigue solo en su ventana.' })
        if (-not (Confirmar 'Cerrar la app' ($m + "`n`n" + 'Cerrar igual?') 'Cerrar' '#B3412F' 'Seguir en la app')) { $e.Cancel = $true; return }
        # Lo de PowerShell corre dentro de la app: si se cerrara ya, se cortaria a la mitad.
        # La ventana se saca de la vista (sin boton en la barra de tareas) y la app se cierra sola cuando termina.
        if ($script:Proc.PSObject.Properties['Ps']) {
            $e.Cancel = $true; $script:SalirAlTerminar = $true
            $win.ShowInTaskbar = $false; $win.WindowState = 'Normal'; $win.Left = -32000; $win.Top = -32000
        }
        return
    }
    if (-not (Confirmar-Salida)) { $e.Cancel = $true; return }
    # Se frena el cierre para hacerlo con el desvanecido
    $e.Cancel = $true
    Cerrar-Suave
})

# ------------------------------------------------------------
# Tema: el boton de arriba a la derecha (al lado del idioma) abre un cartel con Sistema, Claro y Oscuro, y te dice cual usas ahora
# ------------------------------------------------------------
$TemaNombres = @{ sistema = 'Sistema'; claro = 'Claro'; oscuro = 'Oscuro' }
function Texto-Tema { return (Con-Enie $TemaNombres[$script:TemaCfg]) }
$ui.TemaTxt.Text = (Texto-Tema)

function Elegir-Tema {
    $w = Nuevo-Dialogo 470
    $w.Tag.Elegido = $null
    $sp = New-Object Windows.Controls.StackPanel
    $cab = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = 'Auto'
    $cab.ColumnDefinitions.Add($c0); $cab.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $ic = Icono-Dialogo 0xE706 '#60A5FA' 42
    $ic.Margin = '0,0,14,0'
    $cab.Children.Add($ic) | Out-Null
    $tx = New-Object Windows.Controls.StackPanel
    $tx.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($tx, 1)
    $tx.Children.Add((Nuevo-Texto 'Tema de la app' 17 '#FFFFFF' $true)) | Out-Null
    $ahora = 'Ahora usas: ' + $TemaNombres[$script:TemaCfg]
    if ($script:TemaCfg -eq 'sistema') { $ahora += $(if ($script:Claro) { ' (Windows esta en claro)' } else { ' (Windows esta en oscuro)' }) }
    $sub = Nuevo-Texto $ahora 13 '#9AA0A6' $false
    $sub.Margin = '0,4,0,0'
    $tx.Children.Add($sub) | Out-Null
    $cab.Children.Add($tx) | Out-Null
    $sp.Children.Add($cab) | Out-Null
    $winClaro = Windows-EnClaro
    $ops = @(
        @('sistema', 0xE7F4, 'Sistema', ('Usa el mismo modo que Windows (ahora: ' + $(if ($winClaro) { 'claro' } else { 'oscuro' }) + ').')),
        @('claro', 0xE706, 'Claro', 'Fondo claro y letras oscuras.'),
        @('oscuro', 0xE708, 'Oscuro', 'Fondo oscuro y letras claras.')
    )
    $primera = $true
    foreach ($o in $ops) {
        $es = ($o[0] -eq $script:TemaCfg)
        $card = New-Object Windows.Controls.Border
        $card.CornerRadius = 12; $card.Padding = '14,10'; $card.Margin = $(if ($primera) { '0,16,0,0' } else { '0,8,0,0' }); $primera = $false
        $card.Background = (Pincel $(if ($es) { '#223454' } else { '#303037' }))
        $card.BorderBrush = (Pincel $(if ($es) { '#60A5FA' } else { '#3B3B43' })); $card.BorderThickness = $(if ($es) { 2 } else { 1 })
        $card.Cursor = [Windows.Input.Cursors]::Hand
        $card.Tag = $o[0]
        $g = New-Object Windows.Controls.Grid
        $ca = New-Object Windows.Controls.ColumnDefinition; $ca.Width = 'Auto'
        $cc = New-Object Windows.Controls.ColumnDefinition; $cc.Width = 'Auto'
        $g.ColumnDefinitions.Add($ca); $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition)); $g.ColumnDefinitions.Add($cc)
        $i1 = Nuevo-Texto ([string][char]$o[1]) 18 '#60A5FA' $false
        $i1.FontFamily = 'Segoe MDL2 Assets'; $i1.VerticalAlignment = 'Center'; $i1.Margin = '2,0,14,0'
        $g.Children.Add($i1) | Out-Null
        $t2 = New-Object Windows.Controls.StackPanel
        [Windows.Controls.Grid]::SetColumn($t2, 1)
        $t2.Children.Add((Nuevo-Texto $o[2] 14 '#FFFFFF' $true)) | Out-Null
        $d2 = Nuevo-Texto $o[3] 12 '#9AA0A6' $false
        $d2.Margin = '0,2,0,0'
        $t2.Children.Add($d2) | Out-Null
        $g.Children.Add($t2) | Out-Null
        if ($es) {
            $ok = Nuevo-Texto ([string][char]0xE73E) 16 '#60A5FA' $true
            $ok.FontFamily = 'Segoe MDL2 Assets'; $ok.VerticalAlignment = 'Center'; $ok.Margin = '10,0,2,0'
            [Windows.Controls.Grid]::SetColumn($ok, 2)
            $g.Children.Add($ok) | Out-Null
        }
        $card.Child = $g
        $card.Add_MouseEnter({ if ($this.BorderThickness.Left -lt 2) { $this.BorderBrush = (Pincel '#60A5FA') } })
        $card.Add_MouseLeave({ if ($this.BorderThickness.Left -lt 2) { $this.BorderBrush = (Pincel '#3B3B43') } })
        # Se elige al apretar (no al soltar): el cartel se puede arrastrar y el arrastre se comia el clic.
        # Handled corta el evento para que no llegue al borde del cartel y no empiece a arrastrarlo.
        $card.Add_MouseLeftButtonDown({
            param($s, $e)
            $e.Handled = $true
            $ww = [Windows.Window]::GetWindow($s)
            $ww.Tag.Elegido = [string]$s.Tag
            $ww.DialogResult = $true
        })
        $sp.Children.Add($card) | Out-Null
    }
    $nota = Nuevo-Texto 'Al cambiarlo, la app se vuelve a abrir sola.' 11.5 '#7D8590' $false
    $nota.Margin = '2,12,0,0'
    $sp.Children.Add($nota) | Out-Null
    $bCerrar = Nuevo-Boton 'Cerrar'; $bCerrar.IsCancel = $true
    $sp.Children.Add((Fila-Botones @() @($bCerrar))) | Out-Null
    $w.Content.Child = $sp
    if ($w.ShowDialog() -ne $true) { return }
    $nuevo = [string]$w.Tag.Elegido
    if ((-not $nuevo) -or ($nuevo -eq $script:TemaCfg)) { return }
    $claroNuevo = ($nuevo -eq 'claro') -or (($nuevo -eq 'sistema') -and (Windows-EnClaro))
    Guardar-Config 'tema' $nuevo
    $script:TemaCfg = $nuevo
    # Si se ve igual (por ejemplo Sistema con Windows en oscuro y ya estabas en Oscuro) no hace falta reabrir
    if ($claroNuevo -eq $script:Claro) { $ui.TemaTxt.Text = (Texto-Tema); return }
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -WindowStyle Hidden -File "' + $AppPath + '"')
    Cerrar-Suave $true
}
$ui.BtnTema.ToolTip = (Con-Enie 'Cambiar el tema (Sistema, Claro u Oscuro)')
$ui.BtnTema.Add_Click({
    if (($script:Proc -and -not $script:Proc.HasExited) -or $script:UpdRun -or $script:Lectura) { Avisar 'Cambiar tema' 'Espera a que termine lo que se esta aplicando para cambiar el tema.'; return }
    Elegir-Tema
})

# ------------------------------------------------------------
# Idioma: el boton de arriba a la derecha cambia entre ingles y espanol, lo guarda y abre la app de nuevo
# ------------------------------------------------------------
$ui.IdiomaTxt.Text = $(if ($script:Idioma -eq 'es-mx') { 'English' } else { 'Espa' + $Enie + 'ol' })
$ui.BtnIdioma.ToolTip = $(if ($script:Idioma -eq 'es-mx') { 'Set to English' } else { 'Cambiar a Espa' + $Enie + 'ol' })
$ui.BtnRedes.ToolTip = (Con-Enie 'Visita mis redes sociales!')
$ui.BtnIdioma.Add_Click({
    if (($script:Proc -and -not $script:Proc.HasExited) -or $script:UpdRun -or $script:Lectura) { Avisar 'Cambiar idioma' 'Espera a que termine lo que se esta aplicando para cambiar el idioma.'; return }
    $nuevo = $(if ($script:Idioma -eq 'es-mx') { 'en-en' } else { 'es-mx' })
    $f = Join-Path (Join-Path $LangDir $nuevo) 'textos.txt'
    if (($nuevo -ne 'es-mx') -and (-not (Test-Path -LiteralPath $f))) { Avisar 'Cambiar idioma' ((Con-Enie 'No se encontro el archivo de idioma:') + "`n" + $f); return }
    Guardar-Config 'idioma' $nuevo
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -WindowStyle Hidden -File "' + $AppPath + '"')
    Cerrar-Suave $true
})

# ------------------------------------------------------------
# Zoom: si la ventana queda chica, todo se achica junto en vez de aplastarse.
# Ctrl + rueda del mouse (o Ctrl + y Ctrl -) lo agranda o achica a mano; Ctrl + 0 lo vuelve a normal. Se guarda.
# ------------------------------------------------------------
$AnchoBase = 1080; $AltoBase = 620
$Inv = [Globalization.CultureInfo]::InvariantCulture
$script:ZoomTr = New-Object Windows.Media.ScaleTransform 1.0, 1.0
$ui.Raiz.LayoutTransform = $script:ZoomTr
$script:ZoomUsuario = 1.0
try {
    $zz = 0.0
    if ([double]::TryParse([string](Leer-Config)['zoom'], [Globalization.NumberStyles]::Float, $Inv, [ref]$zz) -and ($zz -ge 0.6) -and ($zz -le 1.6)) { $script:ZoomUsuario = $zz }
} catch { }
$script:ZoomReal = 1.0

function Ajustar-Zoom {
    $w = $ui.Marco.ActualWidth; $h = $ui.Marco.ActualHeight
    if (($w -le 0) -or ($h -le 0)) { return }
    # Nunca mas grande de lo que entra: el contenido siempre tiene el lugar para el que fue armado
    $s = [math]::Min($script:ZoomUsuario, [math]::Min($w / $AnchoBase, $h / $AltoBase))
    $s = [math]::Max(0.3, $s)
    $script:ZoomReal = $s
    $script:ZoomTr.ScaleX = $s; $script:ZoomTr.ScaleY = $s
}

function Cambiar-Zoom([double]$nuevo) {
    $nuevo = [math]::Round([math]::Max(0.6, [math]::Min(1.6, $nuevo)), 2)
    $script:ZoomUsuario = $nuevo
    Guardar-Config 'zoom' $nuevo.ToString($Inv)
    Ajustar-Zoom
    if ($script:Ocupado) { return }
    $t = (Con-Enie 'Zoom: ') + [int][math]::Round($script:ZoomReal * 100) + '%'
    if ($script:ZoomUsuario -gt ($script:ZoomReal + 0.01)) { $t += (Con-Enie ' (maximo para este tamano de ventana)') }
    $ui.Estado.Text = ($t + '  -  ' + (Con-Enie 'Ctrl + 0 lo vuelve al tamano normal'))
}

$ui.Marco.Add_SizeChanged({ Ajustar-Zoom })
Scroll-Suave $ui.Scroll
$win.Add_PreviewMouseWheel({
    param($o, $e)
    if (([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -eq 0) { return }
    Cambiar-Zoom ($script:ZoomUsuario + $(if ($e.Delta -gt 0) { 0.1 } else { -0.1 }))
    $e.Handled = $true
})
# F11: pantalla completa (sin barra de titulo y tapando la barra de tareas). F11 o Esc la sacan.
$script:PantallaCompleta = $null
$script:F11Ultimo = [DateTime]::MinValue
function Alternar-PantallaCompleta {
    # Cambiar el estilo de la ventana varias veces seguidas rompe el render (se duplica): se ignoran los toques rapidos
    $ahora = [DateTime]::UtcNow
    if (($ahora - $script:F11Ultimo).TotalMilliseconds -lt 700) { return }
    $script:F11Ultimo = $ahora
    if ($script:PantallaCompleta) {
        $p = $script:PantallaCompleta; $script:PantallaCompleta = $null
        $win.WindowState = 'Normal'; $win.WindowStyle = $p.Estilo; $win.ResizeMode = $p.Resize
        $win.WindowState = $p.Estado
        $script:F11Ultimo = [DateTime]::UtcNow
    } else {
        $script:PantallaCompleta = @{ Estilo = $win.WindowStyle; Resize = $win.ResizeMode; Estado = $win.WindowState }
        # Primero Normal: si ya estaba maximizada, WPF no recalcula el tamano y la barra de tareas queda visible
        $win.WindowState = 'Normal'; $win.WindowStyle = 'None'; $win.ResizeMode = 'NoResize'
        $win.WindowState = 'Maximized'
        $script:F11Ultimo = [DateTime]::UtcNow
    }
}
$win.Add_PreviewKeyDown({
    param($o, $e)
    if ($e.Key -eq 'F11') { Alternar-PantallaCompleta; $e.Handled = $true; return }
    if (($e.Key -eq 'Escape') -and $script:PantallaCompleta -and (-not $ui.Buscar.IsKeyboardFocusWithin)) { Alternar-PantallaCompleta; $e.Handled = $true; return }
    if (([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -eq 0) { return }
    $k = [string]$e.Key
    if ($k -in 'OemPlus', 'Add') { Cambiar-Zoom ($script:ZoomUsuario + 0.1); $e.Handled = $true }
    elseif ($k -in 'OemMinus', 'Subtract') { Cambiar-Zoom ($script:ZoomUsuario - 0.1); $e.Handled = $true }
    elseif ($k -in 'D0', 'NumPad0') { Cambiar-Zoom 1.0; $e.Handled = $true }
    elseif (($k -eq 'F') -and ($ui.BuscarCaja.Visibility -eq 'Visible') -and $ui.Buscar.IsEnabled) { $ui.Buscar.Focus() | Out-Null; $ui.Buscar.SelectAll(); $e.Handled = $true }
})

$win.Add_ContentRendered({ Marca-Inicio 'ventana dibujada'; Buscar-Actualizacion; Cargar-Configs $false; $leerFondo.Start() })
# Un rato despues de abrir se lee Windows de fondo (sin pantalla de carga): asi el ! de las desactualizadas sale en el menu
# sin tener que entrar a la pagina. Si entras a una pagina de ajustes mientras tanto, se muestra la carga hasta que termine.
$leerFondo = New-Object Windows.Threading.DispatcherTimer
$leerFondo.Interval = [TimeSpan]::FromMilliseconds(300)
$leerFondo.Add_Tick({
    $leerFondo.Stop()
    if ($script:Leido -or $script:Lectura) { return }
    # Durante la intro se lee igual (en hilos de prioridad baja). Si la app esta ocupada con otra cosa (aplicando, por ejemplo), se prueba de nuevo en un rato
    if ($script:Ocupado -and (-not $script:EnIntro)) { $leerFondo.Interval = [TimeSpan]::FromMilliseconds(1500); $leerFondo.Start(); return }
    Refrescar-Estado $null $true
})

# Si algo falla al tocar un boton, la app no se cierra: el error queda anotado en logs\app_errores.txt y se avisa.
$script:EnError = $false
$win.Dispatcher.Add_UnhandledException({
    param($o, $e)
    $e.Handled = $true
    $ex = $e.Exception
    while ($ex.InnerException -and (-not $ex.ErrorRecord)) { $ex = $ex.InnerException }
    $lin = ''
    try { if ($ex.ErrorRecord -and $ex.ErrorRecord.InvocationInfo) { $lin = [string]$ex.ErrorRecord.InvocationInfo.ScriptLineNumber } } catch { }
    try {
        $d = Join-Path $Scripts 'logs'
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
        Add-Content -LiteralPath (Join-Path $d 'app_errores.txt') -Value ('[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] linea ' + $lin + ': ' + $ex.Message) -Encoding UTF8
    } catch { }
    if ($script:EnError) { return }
    $script:EnError = $true
    try { Avisar 'No se pudo completar' ((Con-Enie 'Algo fallo, pero la app sigue abierta. Proba de nuevo; el detalle quedo en la carpeta de logs (app_errores.txt).') + "`n`n" + $ex.Message) } catch { }
    $script:EnError = $false
})

try { Actualizar-Insignias } catch { }
Ir-A 'Inicio'
$ui.Estado.Text = ''
Marca-Inicio 'app armada (antes de mostrar la ventana)'
 $win.ShowDialog() | Out-Null
# Si se estaba leyendo Windows de fondo, se corta (que no quede andando con la app cerrada)
if ($script:Lectura) { try { [void]$script:Lectura.PS.BeginStop($null, $null) } catch { } }
# Un hilo de lectura trabado en una consulta a Windows no deja terminar al proceso: quedaria un PowerShell oculto
if ($script:Lectura -or $script:LecturaTrabada) { [Environment]::Exit(0) }

} catch {
    Mostrar-Error ('La app tuvo un error y se cerro:' + "`n`n" + $_.Exception.Message + "`n`n" + 'Linea: ' + $_.InvocationInfo.ScriptLineNumber)
}

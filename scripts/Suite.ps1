# ============================================================
#  SUITE OPTIMIZADA
#  Programas livianos y gratis en vez de los de siempre. Los instala directo, sin abrir paginas:
#   - casi todos con winget (el instalador de Microsoft), que elige solo la version para x86, x64 o ARM y compara cada descarga
#     con su huella (SHA256) antes de abrirla;
#   - los que no estan en winget (RustyFiles, ShadeTube, Rustify, Aeri, RustCord, Win-lite y OBS Studio Rust) se bajan de su GitHub oficial y se instalan
#     solo si coincide la huella que publica GitHub (y, si el archivo viene firmado, si la firma es valida y de su autor).
#  No borra NADA por su cuenta: solo lo que marcaste en la app (SUITE_QUITAR), y recien cuando su reemplazo quedo instalado.
#  La app Brio.ps1 lo corre en un hilo aparte, con Comun.ps1 cargado, y lee estas lineas:
#    XSUITE|hechos|total|que esta haciendo       XSR|ok/ya/fallo/quitada/quedo|nombre|detalle
# ============================================================

# Arq = en que Windows anda (en ARM andan tambien los x64). Win = build minimo. Rx = como figura en "Aplicaciones instaladas".
# Reg = como se anota en "Aplicaciones predeterminadas". Tipos = que archivos abre. Def = que tocar para ponerlo como predeterminado.
# Archivo = el instalador en GitHub. Si empieza con ^ es un patron: esos autores ponen la version en el nombre.
# Ventana = su instalador no tiene modo callado: se abre y lo confirmas ahi.
# Op = opcional: sale con la etiqueta "Opcional" (hace lo mismo que otro de la lista, o hay que saber algo antes de usarlo).
# Quita = los originales que reemplaza: se ofrecen en "Conservar"; Rec = el consejo (borrar, probar o conservar) y Nota, el porque.
$SuiteSpotify = @{ Id = 'spotify'; Nombre = 'Spotify'; Rx = '^Spotify$'; Appx = 'SpotifyAB.SpotifyMusic'; Ar = '/silent'; Rec = 'probar'; Tipos = 'musica por internet.'; Nota = 'conservalo si bajas musica para escuchar sin internet. Tus listas siguen en tu cuenta' }
$SuiteApps = @(
    @{ Id = 'thorium'; Nombre = 'Thorium'; Icono = 0xE774; Winget = 'Alex313031.Thorium'; Arq = @('x64', 'arm64'); Rx = '^Thorium$'; Reg = '^Thorium'
        Para = 'navegador basado en Chromium (el motor de Chrome), compilado para tu procesador y sin los servicios de fondo de Google. OJO: Spotify web puede cortarse o saltear canciones; si te pasa, usa la app de Spotify o sus variantes gratuitas.'; En = 'Chrome'
        Tipos = 'paginas web y enlaces (HTML, HTTP y HTTPS).'; Def = 'Toca "Establecer valor predeterminado", arriba de todo.'
        Quita = @(@{ Id = 'chrome'; Nombre = 'Google Chrome'; Rx = '^Google Chrome$'; Ar = '--force-uninstall'; Rec = 'probar'; Tipos = 'paginas web y PDF.'; Nota = 'pasa antes tus favoritos y contrasenas a Thorium: al borrarlo se pierde lo que no este sincronizado' }) }
    # v1.0.17: ShadeTube en vez de Spotube. Es un solo .exe de 20 MB hecho en C++, anda sin plugins y sin cuenta (Spotube 6 pide plugins)
    @{ Id = 'shadetube'; Nombre = 'ShadeTube'; Icono = 0xE8D6; GitHub = 'shadesofdeath/ShadeTube'; Archivo = @{ x64 = '^ShadeTube-[\d.]+-setup\.exe$' }; Ar = '/S'; Arq = @('x64'); Rx = '^ShadeTube'
        Para = 'musica por internet gratis, sin publicidad y sin cuenta, en un programa de 20 MB. Si no pagas Spotify Premium, es la mejor opcion. Trae tus playlists de Spotify con el archivo de datos que te manda Spotify cuando se lo pedis.'; En = 'Spotify gratis'
        Tipos = 'musica por internet. No hace falta ponerlo como predeterminado.'
        Quita = @($SuiteSpotify) }
    # v1.0.19: el de Davidonchik, en vez de Spotifast y del Rustify de PabloSoage. Su instalador no tiene modo callado (Ventana) y sale sin firma
    @{ Id = 'rustify'; Nombre = 'Rustify'; Icono = 0xE8D6; Op = $true; GitHub = 'Davidonchik/rustify'; Archivo = @{ x64 = '^Rustify-[\d.]+-windows-x86_64-Setup\.exe$' }; Ventana = $true; Arq = @('x64'); Rx = '^Rustify$'
        Para = 'cliente de Spotify hecho en Rust, en un programa de unos 50 MB. Entras con tu cuenta, tambien la gratis, y usas tus playlists. Al instalarlo se abre su ventana: toca Instalar ahi. OJO: no es oficial y Spotify podria suspenderte la cuenta: entra con una que no te importe perder.'; En = 'Spotify'
        Tipos = 'musica por internet, y la que tengas en la PC.'
        Quita = @($SuiteSpotify) }
    @{ Id = 'aeri'; Nombre = 'Aeri'; Icono = 0xE8D6; Op = $true; GitHub = 'grapedjuice/ytm-rs'; Archivo = @{ x64 = '^aeri-setup-[\d.]+\.exe$'; arm64 = '^aeri-setup-[\d.]+-arm64\.exe$' }; Ar = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /CURRENTUSER'; Arq = @('x64', 'arm64'); Rx = '^(Aeri|ytm-rs)\b'
        Para = 'YouTube Music en un programa liviano, para los que ya tienen ahi sus playlists. Antes se llamaba ytm-rs. Usa unos 130 MB de RAM, contra unos 500 MB de una pestana del navegador (segun su autor).'; En = 'YouTube Music en el navegador'
        Tipos = 'musica por internet. No hace falta ponerlo como predeterminado.' }
    @{ Id = 'rustcord'; Nombre = 'RustCord'; Icono = 0xE8BD; Op = $true; GitHub = 'VRonGitHub/RustCord'; Archivo = @{ x64 = '^RustCordSetup-[\d.]+\.exe$' }; Ar = '/S --no-launch'; Arq = @('x64'); Rx = '^RustCord'
        Para = 'Discord con chat, voz y pantalla en un programa mas liviano. OJO: no es oficial. Discord prohibe los programas de terceros y puede suspenderte la cuenta: no lo uses con una que no quieras perder.'; En = 'Discord'
        Tipos = 'chats y llamadas de Discord. No abre archivos.'
        Quita = @(@{ Id = 'discord'; Nombre = 'Discord'; Rx = '^Discord$'; Ar = '-s'; Rec = 'conservar'; Tipos = 'chats y llamadas.'; Nota = 'RustCord no es oficial: si deja de andar, te quedas sin Discord' }) }
    # v1.0.17: Win-lite en vez de Everything y Flow Launcher. Es nuevo (diciembre de 2026) y su instalador viene sin firma
    @{ Id = 'winlite'; Nombre = 'Win-lite'; Icono = 0xE7C5; Op = $true; GitHub = 'Watchdogitsme/Win-lite'; Archivo = @{ x64 = '^WinLite-Setup-v[\d.]+-x64\.exe$' }; Ar = '--silent --no-launch'; Arq = @('x64'); Win = 22000; Rx = '^Win-Lite$'
        Para = 'cambia la barra de tareas, el Inicio, el buscador y el explorador de Windows 11 por otros mas livianos, hechos en Rust. Con Alt + Espacio buscas programas y archivos, y tambien hace cuentas. OJO: es un programa muy nuevo y puede tener fallas. Si no te gusta, lo desinstalas y vuelve lo de Windows.'; En = 'la barra de tareas, el Inicio, el buscador y el Explorador'
        Tipos = 'tus carpetas. Si usas RustyFiles, se las deja a el.' }
    @{ Id = 'irfanview'; Nombre = 'IrfanView'; Icono = 0xEB9F; Winget = 'IrfanSkiljan.IrfanView'; Arq = @('x86', 'x64', 'arm64'); Rx = '^IrfanView \d'; Reg = '^IrfanView'
        Para = 'visor de imagenes que abre al instante y usa poquisima RAM. Va con sus plugins oficiales. Gratis para uso personal.'; En = 'Fotos'
        Tipos = 'imagenes: JPG, PNG, GIF, WebP, BMP, TIFF e ICO.'; Def = 'Elegilo en .jpg, .jpeg, .png, .gif, .webp, .bmp y .tif.'; Extra = 'IrfanSkiljan.IrfanView.PlugIns'
        Quita = @(@{ Id = 'fotos'; Nombre = 'Fotos de Microsoft'; Appx = 'Microsoft.Windows.Photos'; Rec = 'borrar'; Tipos = 'imagenes, y edita fotos y videos simples.'; Nota = 'tus fotos no se tocan. Conservala si pasas fotos del iPhone (HEIC)' }) }
    @{ Id = 'notepad3'; Nombre = 'Notepad3'; Icono = 0xE70B; Winget = 'Rizonesoft.Notepad3'; Arq = @('x86', 'x64', 'arm64'); Rx = '^Notepad3'
        Para = 'editor de texto liviano, con colores para codigo, en vez del Bloc de notas con IA y pestanas.'; En = 'Bloc de notas'
        Tipos = 'textos y codigo: TXT, LOG, INI, JSON, XML y MD.'; Def = 'Hace clic derecho en un archivo .txt > Abrir con > Elegir otra aplicacion > Notepad3 > Siempre.'; Url = 'ms-settings:defaultapps'
        Quita = @(@{ Id = 'bloc'; Nombre = 'Bloc de notas (el nuevo)'; Appx = 'Microsoft.WindowsNotepad'; Rec = 'borrar'; Tipos = 'archivos de texto (TXT).'; Nota = 'guarda antes lo que tengas sin guardar en sus pestanas' }) }
    @{ Id = 'argus'; Nombre = 'ArgusTask'; Icono = 0xE9D9; Winget = 'Ray-lea.Argus'; Arq = @('x64', 'arm64'); Rx = '^Argus$'; Abre = 'argus'
        Para = 'administrador de tareas moderno: procesos, servicios, inicio y conexiones en una sola ventana.'; En = 'Administrador de tareas'
        Tipos = 'no abre archivos: se usa con Ctrl + Shift + Esc.'; Def = 'En sus ajustes, activa el reemplazo del Administrador de tareas.' }
    @{ Id = 'rustyfiles'; Nombre = 'RustyFiles'; Icono = 0xE8B7; GitHub = 'gelenmedya/rustyfiles'; Archivo = @{ x64 = 'rustyfiles-win-Setup.exe'; arm64 = 'rustyfiles-win-arm64-Setup.exe' }; Firma = 'SignPath Foundation'; Ar = '--silent'
        Arq = @('x64', 'arm64'); Win = 22000; Rx = '^rustyfiles'; Reg = '^rustyfiles$'; Abre = 'rustyfiles'
        Para = 'explorador de archivos rapido, con pestanas y dos paneles. Abre ZIP, 7z y RAR como si fueran carpetas.'; En = 'Explorador de archivos, 7-Zip y WinRAR'
        Tipos = 'tus carpetas, y los ZIP, 7z y RAR como si fueran carpetas.'; Def = 'Elegilo en .zip, .7z y .rar. Las carpetas se cambian en sus ajustes: explorador de archivos predeterminado.' }
    @{ Id = 'flameshot'; Nombre = 'Flameshot'; Icono = 0xE722; Winget = 'Flameshot.Flameshot'; Arq = @('x64', 'arm64'); Rx = '^Flameshot'
        Para = 'capturas de pantalla para marcar, tapar y copiar en el momento. Queda en la bandeja: cerrado no puede copiar al portapapeles.'; En = 'Recortes'
        Tipos = 'no abre archivos: se usa con la tecla Imprimir pantalla.'; Def = 'Apaga la opcion que usa la tecla Imprimir pantalla para abrir Recortes: asi queda para Flameshot.'; Url = 'ms-settings:easeofaccess-keyboard'
        Quita = @(@{ Id = 'recortes'; Nombre = 'Herramienta Recortes'; Appx = 'Microsoft.ScreenSketch'; Rec = 'conservar'; Tipos = 'no abre archivos: saca capturas y graba la pantalla.'; Nota = 'sin ella dejan de andar Win+Shift+S y su grabador de pantalla' }) }
    @{ Id = 'sumatra'; Nombre = 'SumatraPDF'; Icono = 0xEA90; Winget = 'SumatraPDF.SumatraPDF'; Arq = @('x86', 'x64', 'arm64'); Rx = '^SumatraPDF'; Reg = '^SumatraPDF'
        Para = 'lector de PDF, ePub y comics que abre al instante y no deja nada corriendo de fondo.'; En = 'Adobe Acrobat Reader'
        Tipos = 'documentos: PDF, ePub, MOBI, CBZ, CBR, DjVu, XPS y CHM.'; Def = 'Elegilo en .pdf, .epub, .mobi, .cbz y .cbr.'
        Quita = @(@{ Id = 'acrobat'; Nombre = 'Adobe Acrobat Reader'; Rx = '^Adobe Acrobat'; Rec = 'borrar'; Tipos = 'PDF.'; Nota = 'SumatraPDF es para leer. Conservalo si editas o firmas PDF, o si pagas Acrobat Pro' }) }
    # v1.0.18: en "Aplicaciones instaladas" figura con la version del OBS en que se basa (33.0.0), no con la suya (1.1.0)
    @{ Id = 'obsrust'; Nombre = 'OBS Studio Rust'; Icono = 0xE714; Op = $true; GitHub = 'obs-rust/obs-studio'; Archivo = @{ x64 = '^OBS-Studio-Rust-[\d.]+-windows-x64\.msi$'; arm64 = '^OBS-Studio-Rust-[\d.]+-windows-arm64\.msi$' }; Firma = 'Zachary Vorhies'; Arq = @('x64', 'arm64'); Rx = '^OBS-Studio-Rust'
        Para = 'graba la pantalla y transmite en vivo: sirve para empezar a hacer contenido con una PC justa. Es OBS Studio, que otro autor esta pasando de a poco a Rust. OJO: es una beta y no esta terminado. Hace una grabacion de prueba antes de usarlo para algo importante.'; En = 'OBS Studio'
        Tipos = 'no abre archivos. Usa sus propios ajustes: puede convivir con OBS Studio.'
        Quita = @(@{ Id = 'obs'; Nombre = 'OBS Studio'; Rx = '^OBS Studio$'; Ar = '/S'; Rec = 'conservar'; Tipos = 'grabaciones y transmisiones en vivo.'; Nota = 'es el original y esta terminado. Sus escenas no pasan solas al nuevo' }) }
    @{ Id = 'vlc'; Nombre = 'VLC'; Icono = 0xE714; Winget = 'VideoLAN.VLC'; Arq = @('x86', 'x64', 'arm64'); Rx = '^VLC media player'; Reg = '^VLC$'
        Para = 'reproduce cualquier video o audio sin instalar codecs.'; En = 'Reproductor multimedia y Peliculas y TV'
        Tipos = 'videos: MP4, MKV, AVI, MOV, WebM y WMV. Tambien musica.'; Def = 'Elegilo en .mp4, .mkv, .avi, .mov, .webm y .wmv. Para la musica alcanza con foobar2000.'
        Quita = @(
            @{ Id = 'multimedia'; Nombre = 'Reproductor multimedia'; Appx = 'Microsoft.ZuneMusic'; Rec = 'borrar'; Tipos = 'musica y videos.'; Nota = 'tu musica no se toca' }
            @{ Id = 'peliculas'; Nombre = 'Peliculas y TV'; Appx = 'Microsoft.ZuneVideo'; Rec = 'borrar'; Tipos = 'videos.'; Nota = 'conservala si compraste peliculas en Microsoft: se ven ahi' }) }
    @{ Id = 'artcraft'; Nombre = 'ArtCraft'; Icono = 0xE790; Winget = 'ArtCraft.CraftLauncher'; Arq = @('x64', 'arm64'); Rx = '^ArtCraft Launcher'
        Para = 'programas de diseno gratis y de codigo abierto: fotos, vectores, video, PDF y mas. Se instala su lanzador y ahi elegis cuales. Todavia estan en desarrollo.'; En = 'la suite de Adobe'
        Tipos = 'depende de los programas que elijas en su lanzador.'
        Quita = @(@{ Id = 'paint'; Nombre = 'Paint'; Appx = 'Microsoft.Paint'; Rec = 'conservar'; Tipos = 'imagenes, para dibujar y retocar rapido.'; Nota = 'casi no ocupa lugar y ArtCraft todavia esta en desarrollo' }) }
    @{ Id = 'betterbird'; Nombre = 'Betterbird'; Icono = 0xE715; Winget = 'Betterbird.Betterbird'; Arq = @('x64', 'arm64'); Rx = '^Betterbird'; Reg = '^Betterbird'
        Para = 'correo basado en Thunderbird, con sus errores corregidos. Junta todas tus cuentas sin publicidad.'; En = 'Outlook y Correo'
        Tipos = 'correos guardados (EML) y los enlaces para escribir un mail.'; Def = 'Elegilo en MAILTO y en .eml.'
        Quita = @(
            @{ Id = 'outlook'; Nombre = 'Outlook (el nuevo)'; Appx = 'Microsoft.OutlookForWindows'; Rec = 'probar'; Tipos = 'correo y calendario.'; Nota = 'agrega antes tus cuentas en Betterbird. Tus correos siguen en tu cuenta' }
            @{ Id = 'correo'; Nombre = 'Correo y Calendario'; Appx = 'microsoft.windowscommunicationsapps'; Rec = 'borrar'; Tipos = 'correo y calendario.'; Nota = 'Microsoft ya la abandono. Tus correos siguen en tu cuenta' }
            @{ Id = 'thunderbird'; Nombre = 'Mozilla Thunderbird'; Rx = '^Mozilla Thunderbird'; Ar = '/S'; Rec = 'probar'; Tipos = 'correo y calendario.'; Nota = 'agrega antes tus cuentas en Betterbird. Tu perfil queda en el disco' }) }
    @{ Id = 'onlyoffice'; Nombre = 'OnlyOffice'; Icono = 0xE8A5; Winget = 'ONLYOFFICE.DesktopEditors'; Arq = @('x86', 'x64', 'arm64'); Rx = '^ONLYOFFICE'; Reg = '(?i)onlyoffice|ascensio'
        Para = 'documentos, planillas y presentaciones que abren y guardan los archivos de Office. Gratis y sin cuenta.'; En = 'Microsoft Office'
        Tipos = 'documentos, planillas y presentaciones: DOCX, XLSX, PPTX, DOC, XLS, PPT, ODT, ODS y CSV.'; Def = 'Elegilo en .docx, .xlsx, .pptx, .doc, .xls, .ppt y .csv.'
        Quita = @(
            @{ Id = 'hub'; Nombre = 'App Microsoft 365 (Copilot)'; Appx = 'Microsoft.MicrosoftOfficeHub'; Rec = 'borrar'; Tipos = 'no abre archivos: es un acceso directo a Office en la web.'; Nota = 'no borra Word ni Excel' }
            @{ Id = 'office'; Nombre = 'Microsoft Office'; Rx = '(?i)\bMicrosoft (365|Office)\b.* - [a-z]{2}-[a-z]{2}$'; Ventana = $true; Rec = 'conservar'; Tipos = 'documentos de Word, Excel y PowerPoint.'; Nota = 'conservalo si usas macros, Access o archivos del trabajo. Si lo borras, se abre su propio desinstalador y lo confirmas ahi; anota antes la clave o la cuenta' }) }
    @{ Id = 'foobar'; Nombre = 'foobar2000'; Icono = 0xE8D6; Winget = 'PeterPawlowski.foobar2000'; Arq = @('x86', 'x64', 'arm64'); Rx = '^foobar2000'; Reg = '^foobar2000'
        Para = 'reproductor de musica muy liviano para tus archivos, con buena calidad de sonido.'; En = 'Reproductor multimedia'
        Tipos = 'musica: MP3, FLAC, WAV, M4A, OGG, Opus y AAC.'; Def = 'Elegilo en .mp3, .flac, .wav, .m4a, .ogg y .opus.'
        Quita = @(@{ Id = 'multimedia'; Nombre = 'Reproductor multimedia'; Appx = 'Microsoft.ZuneMusic'; Rec = 'borrar'; Tipos = 'musica y videos.'; Nota = 'tu musica no se toca' }) }
)
# RustyFiles ya abre y crea ZIP y 7z, y abre RAR: se pregunta aparte si queres borrar estos dos
$SuiteCompresores = @(
    @{ Id = '7zip'; Nombre = '7-Zip'; Rx = '^7-Zip'; Ar = '/S' }
    @{ Id = 'winrar'; Nombre = 'WinRAR'; Rx = '^WinRAR'; Ar = '/S' }
)

# Programas instalados, como en Configuracion > Aplicaciones (los de 64 bits, los de 32 y los de tu usuario)
# >>> XUCA-PROGRAMAS-PC (la app copia esta funcion para la lectura de fondo)
function Suite-Instalados {
    $r = @()
    foreach ($b in @(@('LocalMachine', 'Registry64'), @('LocalMachine', 'Registry32'), @('CurrentUser', 'Default'))) {
        $raiz = $null; $k = $null
        try {
            $raiz = [Microsoft.Win32.RegistryKey]::OpenBaseKey($b[0], $b[1])
            $k = $raiz.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
            if (-not $k) { continue }
            foreach ($n in $k.GetSubKeyNames()) {
                $s = $k.OpenSubKey($n)
                if (-not $s) { continue }
                $d = [string]$s.GetValue('DisplayName')
                if ($d -and ([int]$s.GetValue('SystemComponent', 0) -ne 1)) {
                    $r += [pscustomobject]@{ Nombre = $d.Trim(); Clave = $n; Donde = $b; Quitar = [string]$s.GetValue('UninstallString'); Callado = [string]$s.GetValue('QuietUninstallString'); Msi = ([int]$s.GetValue('WindowsInstaller', 0) -eq 1); Icono = [string]$s.GetValue('DisplayIcon'); Carpeta = [string]$s.GetValue('InstallLocation'); Version = [string]$s.GetValue('DisplayVersion') }
                }
                $s.Dispose()
            }
        } catch { } finally { if ($k) { $k.Dispose() }; if ($raiz) { $raiz.Dispose() } }
    }
    return $r
}
# Los programas comunes van en la lista de "Apps del Sistema" junto con las de la Store, como "prg:<nombre>"
function Programas-Nombres { return @(Suite-Instalados | ForEach-Object { 'prg:' + $_.Nombre } | Select-Object -Unique) }
# <<< XUCA-PROGRAMAS-PC

# x86, x64 o arm64: el Windows, no este proceso
function Suite-Arq {
    $a = [string][Environment]::GetEnvironmentVariable('PROCESSOR_ARCHITEW6432')
    if (-not $a) { $a = [string][Environment]::GetEnvironmentVariable('PROCESSOR_ARCHITECTURE') }
    switch ($a.ToUpper()) { 'AMD64' { return 'x64' } 'ARM64' { return 'arm64' } default { return 'x86' } }
}

# Motivo por el que un programa no va en esta PC ('' = va)
function Suite-NoVa($a, [string]$arq, [int]$build) {
    if ($a.Arq -notcontains $arq) { return $(if ($arq -eq 'arm64') { 'No hay version para Windows en ARM.' } else { 'No hay version para tu Windows de 32 bits.' }) }
    if ($a.Win -and ($build -gt 0) -and ($build -lt $a.Win)) { return 'Solo para Windows 11.' }
    if (($arq -eq 'arm64') -and ($build -gt 0) -and ($build -lt 22000) -and (-not $a.GitHub)) { if ($a.Arq -notcontains 'x86') { return 'En Windows 10 para ARM no anda.' } }
    return ''
}

# winget viene con el "Instalador de aplicacion" de la Store. Si el paquete esta pero el acceso no, se vuelve a registrar.
function Suite-Winget {
    $w = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $w) { return $w }
    try { Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction Stop } catch { }
    if (Test-Path -LiteralPath $w) { return $w }
    $c = Get-Command winget -ErrorAction SilentlyContinue
    if ($c) { return [string]$c.Source }
    return ''
}

# Corre un programa sin ventana y devuelve @{ Codigo; Texto }. Codigo -1 = no arranco, -2 = se paso del tiempo.
function Suite-Correr([string]$exe, [string]$ar, [int]$segundos) {
    $p = New-Object Diagnostics.Process
    $p.StartInfo.FileName = $exe; $p.StartInfo.Arguments = $ar; $p.StartInfo.UseShellExecute = $false
    $p.StartInfo.CreateNoWindow = $true; $p.StartInfo.RedirectStandardOutput = $true; $p.StartInfo.StandardOutputEncoding = [Text.Encoding]::UTF8
    try { [void]$p.Start() } catch { return @{ Codigo = -1; Texto = $_.Exception.Message } }
    $t = $p.StandardOutput.ReadToEndAsync()
    if (-not $p.WaitForExit($segundos * 1000)) { try { $p.Kill() } catch { }; return @{ Codigo = -2; Texto = 'tardo demasiado' } }
    $x = ''
    # Un instalador puede dejar un programa abierto con la misma salida: no se espera a que ese termine
    try { if ($t.Wait(3000)) { $x = [string]$t.Result } } catch { }
    return @{ Codigo = $p.ExitCode; Texto = $x }
}

# La version de Thorium segun lo que sabe hacer el procesador (la compilada para AVX2 es la mas rapida)
function Suite-IdThorium([string]$arq) {
    if ($arq -ne 'x64') { return 'Alex313031.Thorium' }
    try {
        Add-Type -Namespace XucaWin -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);' -ErrorAction SilentlyContinue
        if ([XucaWin.Cpu]::IsProcessorFeaturePresent(40)) { return 'Alex313031.Thorium.AVX2' }
        if ([XucaWin.Cpu]::IsProcessorFeaturePresent(38)) { return 'Alex313031.Thorium.SSE4' }
    } catch { }
    return 'Alex313031.Thorium'
}

# Los archivos de la ultima version segun la pagina publica de GitHub: nombre, enlace y huella, como en la API
function Suite-PaginaGitHub([string]$repo) {
    $p = Invoke-WebRequest -Uri ('https://github.com/' + $repo + '/releases/latest') -UserAgent 'Brio' -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop
    # "latest" lleva a .../releases/tag/<version>
    $m = [regex]::Match($p.BaseResponse.ResponseUri.AbsoluteUri, '(?i)^https://github\.com/' + [regex]::Escape($repo) + '/releases/tag/([^/?#]+)$')
    if (-not $m.Success) { return }
    $h = [string](Invoke-WebRequest -Uri ('https://github.com/' + $repo + '/releases/expanded_assets/' + $m.Groups[1].Value) -UserAgent 'Brio' -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop).Content
    foreach ($t in ($h -split '(?i)<li\b')) {
        $e = [regex]::Match($t, '(?i)href="(/' + [regex]::Escape($repo) + '/releases/download/[^"/]+/([^"/]+))"')
        $s = [regex]::Match($t, 'sha256:[0-9a-fA-F]{64}')
        if ($e.Success -and $s.Success) { [pscustomobject]@{ name = [Uri]::UnescapeDataString([Net.WebUtility]::HtmlDecode($e.Groups[2].Value)); browser_download_url = 'https://github.com' + [Net.WebUtility]::HtmlDecode($e.Groups[1].Value); digest = $s.Value } }
    }
}

# La ultima version sale de la API de GitHub. Sin cuenta deja unas 60 consultas por hora por conexion (se gastan rapido si es compartida)
# y despues contesta 403: ahi se lee la pagina publica, que no tiene ese limite y muestra las mismas huellas.
function Suite-ArchivosGitHub($a) {
    try { return @((Invoke-RestMethod -Uri ('https://api.github.com/repos/' + $a.GitHub + '/releases/latest') -Headers @{ 'User-Agent' = 'Brio' } -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop).assets) }
    catch { $fallo = $_ }
    Log 'INFO' ($a.Nombre + ': la API de GitHub no contesto (' + $fallo.Exception.Message + '), se usa su pagina')
    $r = @()
    try { $r = @(Suite-PaginaGitHub $a.GitHub) } catch { Log 'INFO' ($a.Nombre + ': la pagina de GitHub tampoco (' + $_.Exception.Message + ')') }
    if ($r.Count) { return $r }
    $c = 0; try { $c = [int]$fallo.Exception.Response.StatusCode } catch { }
    if ($c -in 403, 429) { throw 'GitHub limito las descargas de tu conexion por un rato: proba de nuevo en una hora' }
    throw $fallo
}

# Baja el instalador de la ultima version publicada en GitHub. Devuelve la ruta, o tira un error si la huella o la firma no coinciden.
function Suite-BajarGitHub($a, [string]$arq) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'
    $todos = @(Suite-ArchivosGitHub $a)
    $arch = [string]$a.Archivo[$arq]
    if ($arch.StartsWith('^')) { $as = @($todos | Where-Object { [string]$_.name -match $arch })[0] } else { $as = @($todos | Where-Object { $_.name -eq $arch })[0] }
    if (-not $as) { throw 'la ultima version no trae el instalador para tu Windows' }
    $arch = [IO.Path]::GetFileName([string]$as.name)
    $url = [string]$as.browser_download_url
    if ($url -notlike ('https://github.com/' + $a.GitHub + '/releases/download/*')) { throw 'la descarga no sale de su GitHub oficial' }
    $huella = ([string]$as.digest) -replace '^sha256:', ''
    if ($huella -notmatch '^[0-9a-fA-F]{64}$') { throw 'GitHub no dio la huella del archivo' }
    $dir = Join-Path $env:ProgramData 'Brio\suite'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $f = Join-Path $dir ([guid]::NewGuid().ToString('N') + '_' + $arch)
    try {
        Invoke-WebRequest -Uri $url -OutFile $f -UseBasicParsing -TimeoutSec 900 -ErrorAction Stop
        if ((Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -ne $huella) { throw 'la huella (SHA256) no coincide: no se instala' }
        $fi = Get-AuthenticodeSignature -LiteralPath $f
        # RustyFiles hasta la 1.2.2 sale sin firma (su autor la anuncia en rustyfiles.com/code-signing): con firma, tiene que ser la suya.
        # OBS Studio Rust firma su autor. Los demas todavia no firman: si un dia lo hacen, la firma tiene que ser valida
        if ($fi.Status -eq 'NotSigned') { Log 'INFO' ($a.Nombre + ': el instalador viene sin firma digital; la huella coincide con la de GitHub') }
        elseif (($fi.Status -ne 'Valid') -or ([string]$fi.SignerCertificate.Subject -notlike ('*' + $a.Firma + '*'))) { throw 'la firma digital no es la de su autor: no se instala' }
    } catch { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue; throw }
    return $f
}

# La ultima version publicada, para mostrarla en la tarjeta ('' si no se pudo saber). En GitHub sale de la direccion a la que lleva
# "latest": no gasta el limite de la API. $winget = la ruta de winget o ''
function Suite-Ultima($a, [string]$arq, [string]$winget) {
    try {
        if ($a.GitHub) {
            $t = (Invoke-WebRequest -Uri ('https://github.com/' + $a.GitHub + '/releases/latest') -Method Head -UserAgent 'Brio' -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop).BaseResponse.ResponseUri.AbsolutePath
            return [regex]::Match(($t -split '/')[-1], '\d+(\.\d+)+\S*').Value
        }
        if (-not $winget) { return '' }
        $id = $(if ($a.Id -eq 'thorium') { Suite-IdThorium $arq } else { $a.Winget })
        $r = Suite-Correr $winget ('show -e --id ' + $id + ' --source winget --accept-source-agreements --disable-interactivity') 60
        # "Version:" en ingles, "Versi\xF3n:" en castellano
        if ($r.Codigo -eq 0) { return [regex]::Match($r.Texto, '(?m)^Versi\S+:\s*(\S+)').Groups[1].Value }
    } catch { }
    return ''
}

# Codigos de winget que importan, en palabras
function Suite-Motivo([int]$c) {
    switch ($c) {
        -1978335216 { return 'no hay version para tu Windows' }
        -1978335215 { return 'la huella de la descarga no coincide: no se instalo' }
        -1978335212 { return 'no esta en el catalogo de winget' }
        -1978335224 { return 'no se pudo descargar: mira tu conexion' }
        { $_ -in -1978335217, -1978335222, -1978335138 } { return 'no se pudo leer el catalogo de winget: mira tu conexion' }
        -2 { return 'tardo demasiado' }
        -1 { return 'no arranco el instalador' }
        1602 { return 'se cancelo' }
        1618 { return 'hay otra instalacion en curso: espera a que termine' }
        default { return ('codigo de error ' + $c) }
    }
}

function Suite-Esta($a) { return (@(Suite-Instalados | Where-Object { $_.Nombre -match $a.Rx }).Count -gt 0) }

function Suite-Orden([string]$id, [string]$version) {
    return ('install -e --id ' + $id + $(if ($version) { ' --version ' + $version } else { '' }) + ' --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity')
}

# Abre un instalador que solo anda con su ventana y espera a que lo cierres. Lo abre el Explorador para que no corra como administrador
# (ni el programa que abre al terminar). Cerrarlo sin instalar da 1602: si el programa quedo, Suite-Instalar lo ve en la lista.
function Suite-AbrirInstalador([string]$f, [int]$segundos = 600) {
    $n = [IO.Path]::GetFileNameWithoutExtension($f)
    try { Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"' + $f + '"') -ErrorAction Stop } catch { return @{ Codigo = -1; Texto = $_.Exception.Message } }
    $ini = Get-Date; $abrio = $false
    while (((Get-Date) - $ini).TotalSeconds -lt $segundos) {
        Start-Sleep -Milliseconds 500
        if (Get-Process -Name $n -ErrorAction SilentlyContinue) { $abrio = $true }
        elseif ($abrio) { return @{ Codigo = 1602; Texto = '' } }
        elseif (((Get-Date) - $ini).TotalSeconds -gt 30) { return @{ Codigo = -1; Texto = '' } }
    }
    return @{ Codigo = -2; Texto = '' }
}

# Instala un programa. Devuelve '' si quedo instalado, o el motivo.
function Suite-Instalar($a, [string]$arq, [string]$winget) {
    if ($a.GitHub) {
        $f = ''
        try { $f = Suite-BajarGitHub $a $arq } catch { return [string]$_.Exception.Message }
        if ($f -like '*.msi') { $r = Suite-Correr (Join-Path $env:WINDIR 'System32\msiexec.exe') ('/i "' + $f + '" /qn /norestart') 600 }
        elseif ($a.Ventana) { $r = Suite-AbrirInstalador $f }
        else {
            $ar = [string]$a.Ar
            if (($a.Id -eq 'winlite') -and (Suite-ConRustyFiles)) { $ar += ' --no-explorer' }
            $r = Suite-Correr $f $ar 600
        }
        Start-Sleep -Seconds 1
        Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    } else {
        if (-not $winget) { return 'falta winget: instala o actualiza el "Instalador de aplicacion" desde la Microsoft Store' }
        $id = $(if ($a.Id -eq 'thorium') { Suite-IdThorium $arq } else { $a.Winget })
        $r = Suite-Correr $winget (Suite-Orden $id '') 1500
        # A veces la ultima version figura en el catalogo antes de que suban su instalador: se prueba con las dos anteriores.
        # Lo mismo si la huella no coincide: el autor cambio el instalador sin cambiar el numero (foobar2000 2.26.4) y el catalogo
        # todavia tiene la huella vieja. La que no coincide nunca se instala, y a las anteriores winget tambien les compara la huella.
        $otra = -1978335224, -1978335215
        if ($otra -contains $r.Codigo) {
            $vs = @(([string](Suite-Correr $winget ('show -e --id ' + $id + ' --versions --source winget --accept-source-agreements --disable-interactivity') 90).Texto) -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d[\w.\-]*$' })
            foreach ($v in @($vs | Select-Object -Skip 1 -First 2)) {
                Log 'INFO' ($a.Nombre + $(if ($r.Codigo -eq -1978335215) { ': la huella de la descarga no coincide' } else { ': no se pudo bajar' }) + ', se prueba con la version ' + $v)
                $r = Suite-Correr $winget (Suite-Orden $id $v) 1500
                if ($otra -notcontains $r.Codigo) { break }
            }
        }
        foreach ($l in @(([string]$r.Texto) -split "`r?`n" | Where-Object { ($_ -match '[A-Za-z]{3}') -and ($_ -notmatch '[^\x20-\x7E\xA0-\xFF]{3}') } | Select-Object -Last 6)) { Log 'INFO' ('winget: ' + $l.Trim()) }
    }
    # 0 = bien; 3010 y 0x8A150109 = bien, falta reiniciar; 0x8A15002B y 0x8A150061 = ya estaba al dia
    if ($r.Codigo -in 3010, 1641, -1978334967) { $script:Reinicio = $true }
    for ($i = 0; $i -lt 10; $i++) { if (Suite-Esta $a) { return '' }; Start-Sleep -Milliseconds 800 }
    if ($r.Codigo -in 0, 3010, 1641, -1978334967, -1978335189, -1978335135) { return '' }
    return (Suite-Motivo $r.Codigo)
}

# Flameshot copia al portapapeles solo mientras esta abierto: queda en la bandeja y arranca con Windows
function Suite-Flameshot {
    $i = @(Suite-Instalados | Where-Object { $_.Nombre -match '^Flameshot' })[0]
    $exe = @(@($(if ($i -and $i.Carpeta) { Join-Path $i.Carpeta 'bin\flameshot.exe'; Join-Path $i.Carpeta 'flameshot.exe' })) + (Join-Path $env:ProgramFiles 'Flameshot\bin\flameshot.exe') | Where-Object { $_ -and (Test-Path -LiteralPath $_) })[0]
    if (-not $exe) { return }
    try {
        Set-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'Flameshot' -Value ('"' + $exe + '"') -ErrorAction Stop
        Log 'OK' 'Flameshot arranca con Windows'
        # Con el Explorador, para que no quede abierto como administrador
        if (-not (Get-Process -Name 'flameshot' -ErrorAction SilentlyContinue)) { Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"' + $exe + '"') }
    } catch { Log 'INFO' ('Flameshot en el inicio: ' + $_.Exception.Message) }
}

# Win-lite toma las carpetas y Win + E cada vez que arranca (quicksearch\src\win_util.rs, ensure_persistent_settings). Con $ceder no lo
# hace, para no pisar a RustyFiles: son dos ajustes suyos, que se vuelven a prender desde su ventana de ajustes.
function Suite-WinLite([bool]$ceder) {
    $bin = Join-Path $env:LOCALAPPDATA 'WinLite\bin'
    if (-not (Test-Path -LiteralPath (Join-Path $bin 'quicksearch.exe'))) { return }
    try {
        if ($ceder) {
            $cfg = Join-Path $env:LOCALAPPDATA 'quicksearch\config.toml'
            $t = $(if (Test-Path -LiteralPath $cfg) { [IO.File]::ReadAllText($cfg) } else { '' })
            $n = $t
            foreach ($k in 'persist_settings', 'intercept_win_e') {
                if ($n -match ('(?m)^' + $k + '\s*=')) { $n = $n -replace ('(?m)^' + $k + '\s*=[^\r\n]*'), ($k + ' = false') } else { $n = $k + " = false`n" + $n }
            }
            if ($n -ne $t) {
                # Se cierra antes: si sigue abierto, puede volver a guardar los ajustes de antes
                Get-Process -Name 'quicksearch' -ErrorAction SilentlyContinue | Where-Object { $_.Path -like ($bin + '\*') } | Stop-Process -Force -ErrorAction SilentlyContinue
                New-Item -ItemType Directory -Path (Split-Path -Parent $cfg) -Force | Out-Null
                [IO.File]::WriteAllText($cfg, $n, (New-Object Text.UTF8Encoding $false))
                Log 'OK' 'Win-lite: las carpetas y Win + E quedan para RustyFiles'
            }
        }
        # Con el Explorador, para que no queden abiertos como administrador
        foreach ($p in 'quicksearch', 'rust-taskbar') {
            if (-not (Get-Process -Name $p -ErrorAction SilentlyContinue)) { Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"' + (Join-Path $bin ($p + '.exe')) + '"') }
        }
    } catch { Log 'INFO' ('Win-lite: ' + $_.Exception.Message) }
}
# RustyFiles esta instalado o se instala en esta misma tanda
function Suite-ConRustyFiles {
    if ((([string]$env:SUITE_IDS) -split ',') -contains 'rustyfiles') { return $true }
    $r = @($SuiteApps | Where-Object { $_.Id -eq 'rustyfiles' })[0]
    $esta = Suite-Esta $r
    return $esta
}

# Las carpetas, Este equipo, la Papelera y Win + E se abren con RustyFiles. Son las mismas claves de tu usuario que cambia el en sus
# ajustes (crates/rf-win/src/default_fm.rs): se deshace desde ahi, y si lo desinstalas las devuelve solo. Devuelve '' o el motivo.
function Suite-Carpetas {
    $exe = Join-Path $env:LOCALAPPDATA 'rustyfiles\current\rustyfiles.exe'
    if (-not (Test-Path -LiteralPath $exe)) { return 'no se encontro rustyfiles.exe' }
    $cl = 'Software\Classes\'
    try {
        $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($cl + 'Folder\shell\open\command')
        $antes = $(if ($k) { [string]$k.GetValue('') } else { '' })
        if ($k) { $k.Dispose() }
        # Otro programa ya abria tus carpetas: se guarda una copia
        if ($antes -and ($antes -notlike '*rustyfiles*')) {
            $bak = Join-Path $env:ProgramData ('Brio\carpetas_' + $script:Stamp + '.reg')
            $r = Suite-Correr (Join-Path $env:WINDIR 'System32\reg.exe') ('export "HKCU\' + $cl + 'Folder\shell" "' + $bak + '" /y') 30
            Log 'INFO' ('RustyFiles: copia de lo que abria tus carpetas en ' + $bak + ', codigo ' + $r.Codigo)
        }
        foreach ($p in @(
                @('Folder\shell\open', ' "%1"'), @('Folder\shell\explore', ' "%1"'),
                @('CLSID\{52205fd8-5dfb-447d-801a-d0b52f2e83e1}\shell\opennewwindow', ''),
                @('CLSID\{645FF040-5081-101B-9F08-00AA002F954E}\shell\open', ' "shell:RecycleBinFolder"'),
                @('CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\shell\open', ' "shell:MyComputerFolder"'))) {
            $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($cl + $p[0] + '\command')
            $v = '"' + $exe + '"' + $p[1]
            $k.SetValue('', $v); $k.SetValue('DelegateExecute', '')
            $bien = ([string]$k.GetValue('') -eq $v)
            $k.Dispose()
            if (-not $bien) { return 'no se pudo cambiar el registro' }
        }
    } catch { return [string]$_.Exception.Message }
    return ''
}

# Borra un original (app de la Store o programa comun). Devuelve '' si ya no esta, o el motivo.
function Suite-Quitar($q) {
    if ($q.Appx) {
        foreach ($p in @(Get-AppxPackage -AllUsers -Name $q.Appx -ErrorAction SilentlyContinue)) {
            if ($p.NonRemovable) { return 'Windows no deja borrarla' }
            try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop | Out-Null }
            catch { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop | Out-Null } catch { Log 'INFO' ($q.Nombre + ': ' + $_.Exception.Message) } }
        }
        foreach ($p in @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $q.Appx })) { try { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null } catch { } }
        if (@(Get-AppxPackage -Name $q.Appx -ErrorAction SilentlyContinue).Count -gt 0) { return 'Windows no dejo borrarla' }
    }
    if (-not $q.Rx) { return '' }
    $mal = ''
    foreach ($i in @(Suite-Instalados | Where-Object { $_.Nombre -match $q.Rx })) {
        # Con varios idiomas o ediciones, el primero puede haberse llevado a los demas
        if (@(Suite-Instalados | Where-Object { $_.Clave -eq $i.Clave }).Count -eq 0) { continue }
        $cmd = $(if ($i.Callado) { $i.Callado } else { $i.Quitar })
        if ($i.Msi -or ($cmd -match '(?i)msiexec')) {
            if ($i.Clave -notmatch '^\{[0-9A-Fa-f\-]{36}\}$') { $mal = 'no se encontro su desinstalador'; continue }
            $msi = Join-Path $env:WINDIR 'System32\msiexec.exe'
            $r = Suite-Correr $msi ('/x ' + $i.Clave + ' /qn /norestart') 600
            # Si falla se repara y se prueba otra vez: es lo que hace Microsoft con el agregado de Teams para Office (UninstallTMA.ps1)
            if ($r.Codigo -notin 0, 3010, 1641, 1605, 1618) {
                Log 'INFO' ($i.Nombre + ': msiexec dio ' + $r.Codigo + ', se repara y se prueba de nuevo')
                [void](Suite-Correr $msi ('/fav ' + $i.Clave + ' /qn /norestart') 600)
                $r = Suite-Correr $msi ('/x ' + $i.Clave + ' /qn /norestart') 600
            }
            if ($r.Codigo -in 3010, 1641) { $script:Reinicio = $true }
            # msiexec espera a terminar: si dio error no hace falta esperar a que desaparezca de la lista
            elseif ($r.Codigo -ne 0) { $mal = $(if ($r.Codigo -eq 1605) { 'esta instalado en otra cuenta de Windows' } else { Suite-Motivo $r.Codigo }); continue }
        } else {
            $exe = ''; $ar = ''
            if ($cmd -match '^\s*"([^"]+)"\s*(.*)$') { $exe = $Matches[1]; $ar = $Matches[2] }
            elseif ($cmd -match '^\s*(.+?\.exe)\s*(.*)$') { $exe = $Matches[1]; $ar = $Matches[2] }
            if ((-not $exe) -or (-not (Test-Path -LiteralPath $exe))) { $mal = 'no se encontro su desinstalador'; continue }
            if ((-not $i.Callado) -and $q.Ar) { $ar = ($ar + ' ' + $q.Ar).Trim() }
            # El de Office muestra su ventana: se abre y lo confirmas ahi (no se espera, la suite sigue)
            if ($q.Ventana) {
                try { Start-Process -FilePath $exe -ArgumentList $ar -ErrorAction Stop; return 'se abrio su desinstalador: termina de confirmarlo ahi' } catch { return 'no se pudo abrir su desinstalador' }
            }
            $r = Suite-Correr $exe $ar 600
        }
        # Muchos desinstaladores se copian a Temp y siguen solos: se espera a que desaparezca de la lista
        $hasta = (Get-Date).AddSeconds(90)
        while (((Get-Date) -lt $hasta) -and (@(Suite-Instalados | Where-Object { ($_.Clave -eq $i.Clave) -and ($_.Nombre -eq $i.Nombre) }).Count -gt 0)) { Start-Sleep -Seconds 2 }
    }
    if (@(Suite-Instalados | Where-Object { $_.Nombre -match $q.Rx }).Count -gt 0) { return $(if ($mal) { $mal } else { 'su desinstalador no termino' }) }
    return ''
}

function Correr-Suite([string]$salida, [string]$carpeta) {
    $fs = $null
    try {
        $fs = New-Object IO.FileStream($salida, [IO.FileMode]::Create, [IO.FileAccess]::Write, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $script:XSalida = New-Object IO.StreamWriter($fs, [Text.Encoding]::GetEncoding(850)); $script:XSalida.AutoFlush = $true
        Leer-Info
        $dir = Join-Path $carpeta 'logs'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $script:XLog = Join-Path $dir ('suite_' + $script:Stamp + '.txt')
        Log-Cabecera
        $script:Reinicio = $false
        $ids = @(([string]$env:SUITE_IDS) -split ',' | Where-Object { $_ })
        $quitar = @(([string]$env:SUITE_QUITAR) -split ',' | Where-Object { $_ })
        $lista = @($SuiteApps | Where-Object { $ids -contains $_.Id })
        $arq = Suite-Arq
        $total = $lista.Count + $quitar.Count; $n = 0; $fallos = 0
        Log 'INFO' ('Suite: ' + ($ids -join ', ') + ' | borrar: ' + $(if ($quitar.Count) { $quitar -join ', ' } else { 'nada' }) + ' | ' + $arq + ' build ' + $script:Build)
        Say ('XSUITE|0|' + $total + '|' + 'Preparando')
        $winget = $(if (@($lista | Where-Object { $_.Winget }).Count) { Suite-Winget } else { '' })
        $listas = @{}
        foreach ($a in $lista) {
            Say ('XSUITE|' + $n + '|' + $total + '|' + 'Instalando ' + $a.Nombre)
            $n++
            if (Suite-Esta $a) { $listas[$a.Id] = $true; Say ('XSR|ya|' + $a.Nombre + '|'); Log 'OK' ($a.Nombre + ' ya estaba instalado') }
            else {
                $m = Suite-NoVa $a $arq $script:Build
                if (-not $m) { $m = Suite-Instalar $a $arq $winget }
                if ($m) { $fallos++; Say ('XSR|fallo|' + $a.Nombre + '|' + $m); Log 'FALLO' ($a.Nombre + ': ' + $m); continue }
                $listas[$a.Id] = $true; Say ('XSR|ok|' + $a.Nombre + '|'); Log 'OK' ($a.Nombre + ' instalado')
                # Los plugins oficiales (IrfanView los necesita para WebP). Si fallan, el programa anda igual
                if ($a.Extra -and $winget) { $x = Suite-Correr $winget (Suite-Orden $a.Extra '') 600; Log $(if ($x.Codigo -eq 0) { 'OK' } else { 'INFO' }) ($a.Nombre + ': plugins, codigo ' + $x.Codigo) }
            }
            if ($a.Id -eq 'flameshot') { Suite-Flameshot }
            if ($a.Id -eq 'winlite') { Suite-WinLite (Suite-ConRustyFiles) }
            if (($a.Id -eq 'rustyfiles') -and ($env:SUITE_CARPETAS -eq '1')) {
                $m = Suite-Carpetas
                if (-not $m) { Suite-WinLite $true }
                if ($m) { $fallos++; Say ('XSR|carpetas|RustyFiles|' + $m); Log 'FALLO' ('RustyFiles como predeterminado: ' + $m) } else { Log 'OK' 'Las carpetas y Win + E se abren con RustyFiles' }
            }
        }
        # Recien ahora se borra lo que marcaste, y solo si su reemplazo quedo instalado
        $hecho = @{}
        foreach ($a in @($SuiteApps) + @{ Id = 'rustyfiles'; Nombre = 'RustyFiles'; Quita = $SuiteCompresores }) {
            foreach ($q in @($a.Quita | Where-Object { $_ })) {
                if (($quitar -notcontains $q.Id) -or $hecho[$q.Id]) { continue }
                if (-not $listas[$a.Id]) { if (@($SuiteApps | Where-Object { $listas[$_.Id] -and (@($_.Quita | ForEach-Object { $_.Id }) -contains $q.Id) }).Count -eq 0) { $hecho[$q.Id] = $true; $n++; Say ('XSR|quedo|' + $q.Nombre + '|' + 'no se borro porque su reemplazo no se instalo'); Log 'OMITIDO' ($q.Nombre + ': su reemplazo no se instalo') }; continue }
                $hecho[$q.Id] = $true
                Say ('XSUITE|' + $n + '|' + $total + '|' + 'Borrando ' + $q.Nombre)
                $n++
                $m = Suite-Quitar $q
                if ($m) { $fallos++; Say ('XSR|quedo|' + $q.Nombre + '|' + $m); Log 'FALLO' ($q.Nombre + ': ' + $m) } else { Say ('XSR|quitada|' + $q.Nombre + '|'); Log 'OK' ($q.Nombre + ' borrado') }
            }
        }
        Remove-Item -LiteralPath (Join-Path $env:ProgramData 'Brio\suite') -Recurse -Force -ErrorAction SilentlyContinue
        Say ('XSUITE|' + $total + '|' + $total + '|' + 'Terminando')
        Say ('Cambios que fallaron: ' + $fallos)
        if ($script:Reinicio) { Say 'Hace falta reiniciar la PC para terminar de aplicar algunos cambios.' }
    } finally {
        if ($script:XSalida) { try { $script:XSalida.Dispose() } catch { }; $script:XSalida = $null }
        if ($fs) { try { $fs.Dispose() } catch { } }
    }
}

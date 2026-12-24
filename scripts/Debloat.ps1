param([string]$Consola = '')
# ============================================================
#  DEBLOAT Y PRIVACIDAD (antes era windows_debloat.bat)
#  Lo corre la app Brio.ps1 en un hilo aparte, con Comun.ps1 cargado: ya no se abre cmd
#  ni un powershell.exe nuevo por cada opcion.
#  Las herramientas que te piden datos (actualizar Windows, borrar una cuenta, entrar sin contrasena)
#  la app las abre en una ventana de PowerShell a la vista: Debloat.ps1 -Consola herr
#  S = Si, N = No, R = Restaurar. R deja la opcion en el valor por defecto de Windows, no en lo que tenias antes.
#  Cada cambio se verifica y queda anotado en la carpeta "logs".
# ============================================================

# Opciones que necesitan reiniciar para aplicarse. Solo se pide reiniciar si alguna de estas cambio algo de verdad.
# Las opciones que salieron de dividir una que pedia reiniciar (ad -> bng, pv -> pvu...pvm) lo siguen pidiendo igual.
$ReinDebloat = @('av', 'rc', 'ad', 'bng', 'sv', 'pv', 'pvu', 'pvs', 'pve', 'pvm', 'ms_acc', 'al', 'cta', 'llm', 'dvm', 'svh', 'mvf', 'fab', 'trz')

# Tareas de telemetria (opcion "Reducir la telemetria")
$TareasTelemetria = @(
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
    '\Microsoft\Windows\Application Experience\MareBackup',
    '\Microsoft\Windows\Application Experience\StartupAppTask',
    '\Microsoft\Windows\Maps\MapsUpdateTask',
    '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem'
)

# Windows Update por completo (opcion "wus"): servicios y tareas que lo vuelven a prender solo
$SvcWu = @('wuauserv', 'UsoSvc', 'WaaSMedicSvc')
$TareasWu = @('\Microsoft\Windows\WindowsUpdate\Scheduled Start', '\Microsoft\Windows\UpdateOrchestrator\Schedule Scan', '\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static Task', '\Microsoft\Windows\UpdateOrchestrator\Report policies', '\Microsoft\Windows\UpdateOrchestrator\USO_UxBroker', '\Microsoft\Windows\WaaSMedic\PerformRemediation')

# Hasta v1.0.13 "tel" apagaba esta tarea: sin ella Windows Update no evalua si tu PC puede pasar a la version nueva (26H2)
$TareaAppraiser = '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'

# Tareas de mantenimiento y diagnostico extra (opcion "tsk"). Las que no existan en esta PC se anotan como omitidas.
$TareasExtra = @(
    '\Microsoft\Windows\Autochk\Proxy',
    '\Microsoft\Windows\Device Information\Device',
    '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask',
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask',
    '\Microsoft\Windows\DiskFootprint\Diagnostics',
    '\Microsoft\Windows\Flighting\FeatureConfig\ReconcileFeatures',
    '\Microsoft\Windows\Flighting\OneSettings\RefreshCache',
    '\Microsoft\Windows\Maps\MapsToastTask',
    '\Microsoft\Windows\NetTrace\GatherNetworkInfo',
    '\Microsoft\Windows\Shell\FamilySafetyMonitor',
    '\Microsoft\Windows\Shell\FamilySafetyRefreshTask',
    '\Microsoft\Windows\Windows Media Sharing\UpdateLibrary',
    '\Microsoft\Windows\Location\Notifications',
    '\Microsoft\Windows\Location\WindowsActionDialog',
    '\Microsoft\Windows\Mobile Broadband Accounts\MNO Metadata Parser',
    '\Microsoft\Windows\PI\Sqm-Tasks',
    # v1.0.17: las que sumo Windows 11 (uso de funciones, energia "sustentable", avisos de opinion y de recuperar la cuenta, diagnosticos y la prueba de rendimiento).
    # A proposito no van las copias de seguridad (AppListBackup, CloudRestore), la limpieza del disco, la hora ni Windows Update.
    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataFlushing',
    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReceiver',
    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReporting',
    '\Microsoft\Windows\Flighting\FeatureConfig\GovernedFeatureUsageProcessing',
    '\Microsoft\Windows\Sustainability\PowerGridForecastTask',
    '\Microsoft\Windows\Sustainability\SustainabilityTelemetry',
    '\Microsoft\Windows\AccountHealth\RecoverabilityToastTask',
    '\Microsoft\Windows\PerformanceTrace\ShowFeedbackToast',
    '\Microsoft\Windows\PerformanceTrace\WhesvcToast',
    '\Microsoft\Windows\Diagnosis\Scheduled',
    '\Microsoft\Windows\Diagnosis\RecommendedTroubleshootingScanner',
    '\Microsoft\Windows\Diagnosis\UnexpectedCodepath',
    '\Microsoft\Windows\Maintenance\WinSAT',
    '\Microsoft\Windows\Printing\EduPrintProv',
    '\Microsoft\Windows\Device Information\Device User'
)

# Directivas (las mismas de gpedit.msc, sirven tambien en Windows Home) que sacan trabajo de fondo: opcion "gpo".
# Nombres y valores revisados contra las plantillas de Windows (C:\Windows\PolicyDefinitions).
# El cuarto dato es el grupo: lo que se elige en la lista de la app ($Elegibles.gpo). Un grupo puede poner varias directivas.
$Directivas = @(
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat', 'AITEnable', '0', 'ait'),                                  # telemetria de los programas que abris
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat', 'DisableUAR', '1', 'uar'),                                 # Grabacion de acciones de usuario
    # Windows 11 24H2 o mas nuevo: anota que funciones, archivos y claves usa cada programa y lo que cambia cada instalador
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat', 'DisableAPISampling', '1', 'api'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat', 'DisableApplicationFootprint', '1', 'api'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat', 'DisableInstallTracing', '1', 'api'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat', 'DisableApplicationInboxDependencyData', '1', 'api'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer', 'DisableFileExplorerPrelaunch', '1', 'exp'),                       # la ventana del Explorador que Windows 11 deja abierta de antemano en la RAM
    @('HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows', 'CEIPEnable', '0', 'cei'),                                 # Programa de mejora de la experiencia
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy', 'LetAppsActivateWithVoice', '2', 'voz'),                  # apps escuchando el microfono por una palabra clave
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy', 'LetAppsActivateWithVoiceAboveLock', '2', 'voz'),         # lo mismo con la PC bloqueada
    @('HKLM\SOFTWARE\Policies\Microsoft\Speech', 'AllowSpeechModelUpdate', '0', 'mvz'),                                # bajar modelos de voz
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\System', 'EnableFontProviders', '0', 'fue'),                           # bajar fuentes de internet
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search', 'PreventIndexOnBattery', '1', 'bat'),                 # indexar archivos a bateria
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\ScheduledDiagnostics', 'EnabledExecution', '0', 'dia'),                # mantenimiento programado del Solucionador de problemas
    # Diagnostico de fugas de memoria (RADAR): analiza la memoria de los juegos y programas que usan mucha y arma un informe
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\WDI\{eb73b633-3f4e-4ba0-8f60-8f3c6f53168f}', 'ScenarioExecutionEnabled', '0', 'ram'),
    # Diagnostico de rendimiento: graba trazas en cada arranque, apagado, suspension y cuando algo tarda
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\WDI\{a7a5847a-7511-4e4e-90b1-45ad2a002f51}', 'ScenarioExecutionEnabled', '0', 'trz'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\WDI\{67144949-5132-4859-8036-a737b43825d8}', 'ScenarioExecutionEnabled', '0', 'trz'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\WDI\{ffc42108-4920-4acf-a4fc-8abdcc68ada4}', 'ScenarioExecutionEnabled', '0', 'trz'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\WDI\{2698178D-FDAD-40AE-9D3C-1371703ADC5B}', 'ScenarioExecutionEnabled', '0', 'trz')
)

# Grabaciones (trazas ETW) que Windows arranca solo en cada inicio (opcion "trz"). Cada una reserva RAM del nucleo que no se puede paginar.
# Lista BLANCA, con comodines: las del antivirus (Defender*), el Visor de eventos (EventLog-*) y ReadyBoot no se tocan nunca.
# Las WPR_initiated_DiagTrack* llevan fecha en el nombre y siguen arrancando aunque el servicio DiagTrack este deshabilitado.
# RadioMgr (Bluetooth) y NetCore (red) quedan afuera a proposito: son de TrustedInstaller y ni SYSTEM las puede cambiar. Ocupan 1 MB cada una.
$TrazasFondo = @(
    'WPR_initiated_DiagTrack*', 'Diagtrack-Listener', 'AutoLogger-Diagtrack-Listener', 'SQMLogger',   # telemetria
    'LwtNetLog', 'WiFiSession', 'WiFiDriverIHVSession', 'Cellcore',                                   # red, WiFi y datos del celular
    'Microsoft-Windows-Rdp-Graphics-RdpIdd-Trace',                                                    # Escritorio remoto
    'CloudExperienceHostOobe', 'SetupPlatform', 'SetupPlatformTel', 'TileStore'                       # instalacion de Windows y mosaicos del Inicio
)
function Trazas-Fondo {
    foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger' -ErrorAction SilentlyContinue)) {
        $n = [string]$k.PSChildName
        if (@($TrazasFondo | Where-Object { $n -like $_ }).Count -gt 0) { [pscustomobject]@{ Nombre = $n; Start = $k.GetValue('Start') } }
    }
}
# Prende (1) o apaga (0) una. Si el administrador no puede cambiarla, se cambia como SYSTEM.
function Traza-Poner([string]$n, [int]$v) {
    $rk = 'HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\' + $n
    if (Reg-Igual (Reg-Leer $rk 'Start') ([string]$v) 'REG_DWORD') { Ya-Estaba; Log 'OK' ('ya estaba ' + $n + ' = ' + $v); return }
    try { Set-ItemProperty -LiteralPath ($rk -replace '^HKLM', 'HKLM:') -Name 'Start' -Value $v -Type DWord -ErrorAction Stop } catch { }
    if ((-not (Reg-Igual (Reg-Leer $rk 'Start') ([string]$v) 'REG_DWORD')) -and ($n -match '^[\w .\-]+$')) {
        Log 'INFO' ($n + ' esta protegida: se cambia como SYSTEM')
        Como-Sistema ('reg add "' + $rk + '" /v Start /t REG_DWORD /d ' + $v + ' /f') | Out-Null
    }
    $script:OptT++
    Reg-Verif $rk 'Start' ([string]$v)
}

# Sugerencias y apps que Windows instala solo (opcion "Quitar anuncios")
$ClavesAnuncios = @(
    'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'RotatingLockScreenOverlayEnabled',
    'SilentInstalledAppsEnabled', 'PreInstalledAppsEnabled', 'OemPreInstalledAppsEnabled',
    'PreInstalledAppsEverEnabled', 'SubscribedContentEnabled', 'ContentDeliveryAllowed',
    'SubscribedContent-310093Enabled', 'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled',
    'SubscribedContent-338389Enabled', 'SubscribedContent-338393Enabled', 'SubscribedContent-353694Enabled',
    'SubscribedContent-353696Enabled', 'SubscribedContent-353698Enabled'
)

# Menu del clic derecho de Windows 11 (opcion "cmc"): si estas clases estan en HKCU con InprocServer32 vacio, el Explorador usa el menu clasico.
# La primera es la de siempre; la segunda es la del menu nuevo que llego con la actualizacion de noviembre de 2026 (24H2, 25H2 y 26H2):
# con la primera sola, en esas versiones el menu nuevo sigue apareciendo.
$ClsidMenuNuevo = @('{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}', '{51668040-5e31-4023-bbe3-149163bd80f1}')

# Apps de Xbox que siguen pudiendo correr en segundo plano aunque se bloqueen las demas (opcion "apps"):
# app de Xbox, Game Bar, inicio de sesion de Xbox, Accesorios de Xbox, transcripcion del chat, Gaming Services,
# Minecraft Bedrock y el Launcher de Minecraft.
$XboxFondo = @(
    'Microsoft.GamingApp_8wekyb3d8bbwe', 'Microsoft.XboxGamingOverlay_8wekyb3d8bbwe', 'Microsoft.XboxGameOverlay_8wekyb3d8bbwe',
    'Microsoft.XboxIdentityProvider_8wekyb3d8bbwe', 'Microsoft.Xbox.TCUI_8wekyb3d8bbwe', 'Microsoft.XboxApp_8wekyb3d8bbwe',
    'Microsoft.XboxDevices_8wekyb3d8bbwe', 'Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe',
    'Microsoft.GamingServices_8wekyb3d8bbwe', 'Microsoft.MinecraftUWP_8wekyb3d8bbwe', 'Microsoft.4297127D64EC6_8wekyb3d8bbwe'
) -join '|'
# v1.0.16: Vincular con el telefono (y Cross-device, que lo muestra en el Inicio y el Explorador) tambien quedan afuera del bloqueo:
# sin segundo plano no le llegan los mensajes, las llamadas ni los avisos del celular (iPhone o Android) hasta que la abris.
$CelularFondo = @('Microsoft.YourPhone_8wekyb3d8bbwe', 'MicrosoftWindows.CrossDevice_cw5n1h2txyewy') -join '|'

# Tareas que precargan Office al iniciar sesion (opcion "ofb"). Si no hay Office, Tarea las anota como que no existen.
$TareasOffice = @('\Microsoft\Office\Office Startup Boost', '\Microsoft\Office\Office Startup Boost Logon')

# Servicios de Xbox (opcion "xbs"). Gaming Services (GamingServices, GamingServicesNet) no se toca aca: sin el no anda Game Pass (solo lo quita "xbt" de Gaming).
$ServiciosXbox = @('XblAuthManager', 'XblGameSave', 'XboxGipSvc', 'XboxNetApiSvc')

# ------------------------------------------------------------
# Submenus de la app: que se puede elegir en "Servicios del Sistema" (seguros y extremos), "Apps del Sistema" y en las apps
# antiguas y modernas. Id = lo que recibe el script (XSEL_<opcion>), Nombre y Desc = lo que ve la persona,
# Def = marcado de entrada, Nb = en notebooks queda desmarcado (wifi, sensores, biometria), Prot = protegido por Windows.
# ------------------------------------------------------------
# Ext = servicio extremo (se pierde una funcion; nunca marcado de entrada). Aviso = lo que deja de andar con el inicio de sesion, el PIN, las llaves de seguridad o el celular (se muestra en la fila y avisa al aplicar).
# De = la opcion suelta de la que salio el servicio (v1.0.13): los perfiles que la tenian lo siguen apagando (campo Rsv del perfil en Brio.ps1).
function Elegible([string]$id, [string]$nombre, [string]$desc, [bool]$def = $true, [bool]$nb = $false, [bool]$prot = $false, [bool]$ext = $false, [string]$aviso = '', [string]$de = '', [string]$uso = '') {
    [pscustomobject]@{ Id = $id; Nombre = $nombre; Desc = $desc; Def = $def; Nb = $nb; Prot = $prot; Ext = $ext; Aviso = $aviso; De = $de; Uso = $uso }
}
$Elegibles = @{
    # Servicios a pedido (opcion sma): arrancan con la PC y quedan abiertos aunque no los uses, pero Windows o su programa los prende solo cuando
    # los necesita. Nunca va aca nada de seguridad, antitrampas, red, audio, drivers, licencias ni lo que ya maneja otra opcion (rsv, sv, sm, wsr, upd...).
    # BITS (descargas de fondo) tampoco: Windows lo pasa solo a automatico mientras baja algo y despues lo devuelve a manual, varias veces por dia.
    sma = @(
        (Elegible 'DusmSvc' 'Uso de datos' 'Cuenta cuantos datos usa cada red. En manual: Configuracion los cuenta solo mientras este servicio esta abierto.'),
        (Elegible 'StorSvc' 'Almacenamiento' 'Maneja los discos externos y el espacio desde Configuracion. En manual: Windows lo abre cuando lo necesita.'),
        (Elegible 'ShellHWDetection' 'Reproduccion automatica' 'El cartel que pregunta que hacer al enchufar un pendrive. En manual: puede no salir, y lo abris desde el Explorador.'),
        (Elegible 'RasMan' 'VPN de Windows' 'Las conexiones VPN que creas desde Configuracion. En manual: se abre cuando te conectas.'),
        (Elegible 'AdobeARMservice' 'Actualizador de Adobe Reader' 'Busca versiones nuevas de Adobe Reader. En manual: las buscas vos desde el programa.'),
        (Elegible 'AdobeUpdateService' 'Actualizador de Adobe' 'Busca versiones nuevas de los programas de Adobe. En manual: se actualizan al abrir Creative Cloud.'),
        (Elegible 'Origin Web Helper Service' 'Ayudante web de Origin' 'Une las paginas web con Origin, el programa viejo de EA. En manual: no queda abierto todo el dia.'),
        (Elegible 'SystemUsageReportSvc_QUEENCREEK' 'Informe de uso de Intel' 'Le manda a Intel como usas la PC. En manual: no queda abierto todo el dia.'),
        (Elegible 'ESRV_SVC_QUEENCREEK' 'Medicion de energia de Intel' 'Parte del informe de uso de Intel. En manual: no queda abierto todo el dia.'),
        (Elegible 'LMS' 'Administracion remota de Intel' 'La usan empresas para manejar la PC a distancia (Intel ME). En manual: no queda abierta todo el dia.'),
        (Elegible 'jhi_service' 'Cargador de apps de Intel' 'Carga funciones del chip Intel ME que usan pocos programas. En manual: se abre cuando uno lo pide.'),
        (Elegible 'WMIRegistrationService' 'Registro de Intel ME' 'Publica datos del chip Intel ME para empresas. En manual: no queda abierto todo el dia.'),
        (Elegible 'AUEPLauncher' 'Programa de experiencia de AMD' 'Le manda a AMD como usas la PC. En manual: no queda abierto todo el dia.'),
        (Elegible 'HpTouchpointAnalyticsService' 'Analisis de HP' 'Le manda a HP como usas la PC. En manual: no queda abierto todo el dia.'),
        (Elegible 'SupportAssistAgent' 'SupportAssist de Dell' 'Revisa la PC y busca drivers de Dell. En manual: lo hace cuando abris SupportAssist.'),
        (Elegible 'DDVDataCollector' 'Recolector de datos de Dell' 'Junta datos de la PC para Dell. En manual: no queda abierto todo el dia.'),
        (Elegible 'DDVRulesProcessor' 'Reglas de Dell' 'Analiza los datos que junta Dell. En manual: no queda abierto todo el dia.'),
        (Elegible 'DDVCollectorSvcApi' 'Conexion de datos de Dell' 'Pasa los datos entre los programas de Dell. En manual: no queda abierto todo el dia.')
    )
    # Directivas (opcion gpo): cada una es un grupo de $Directivas (cuarto dato)
    gpo = @(
        (Elegible 'exp' 'Explorador precargado' 'Windows 11 deja una ventana del Explorador cargada en la RAM. Sin eso, la primera que abras puede tardar un instante mas.'),
        (Elegible 'ram' 'Analisis de memoria de los juegos' 'Windows revisa la memoria de los juegos y programas que usan mucha y arma un informe. Sin eso, no lo hace.'),
        (Elegible 'trz' 'Trazas de arranque y apagado' 'Windows graba que pasa en cada arranque, apagado y suspension. Sin eso, no avisa que programa los hace lentos.'),
        (Elegible 'ait' 'Telemetria de programas' 'Windows anota que programas abris y como los usas. Sin eso, no lo anota.'),
        (Elegible 'api' 'Seguimiento de instaladores' 'Windows 11 anota que funciones y archivos usa cada programa y que cambia cada instalador. Sin eso, no lo anota.'),
        (Elegible 'uar' 'Grabacion de acciones' 'La herramienta que graba tus pasos con capturas para mostrarle un problema a otro. Sin eso, no se puede usar.'),
        (Elegible 'cei' 'Programa de mejora de Windows' 'Le manda a Microsoft datos de como usas Windows. Sin eso, no los manda.'),
        (Elegible 'dia' 'Diagnostico programado' 'Windows busca problemas solo cada tanto. Sin eso, los solucionadores los abris vos.'),
        (Elegible 'voz' 'Despertar por voz' 'Apps que escuchan el microfono esperando una palabra. Sin eso, no podes despertar un asistente hablandole.'),
        (Elegible 'mvz' 'Modelos de voz' 'Windows baja solo modelos para entender y leer voz. Sin eso, quedan los que ya tenes.'),
        (Elegible 'fue' 'Fuentes de internet' 'Windows baja letras cuando un documento las pide. Sin eso, algun documento puede verse con otra letra.'),
        (Elegible 'bat' 'Indexar a bateria' 'La notebook ordena tus archivos para buscarlos aunque no este enchufada. Sin eso, lo hace recien al enchufarla.')
    )
    gpodir = $Directivas
    # Grabaciones de fondo (opcion trz): la app arma con esto el chequeo de estado
    trz = $TrazasFondo
    # Seguros: marcados de entrada. Extremos: desmarcados de entrada, se pierde una funcion. Ninguno es de Windows Hello ni del PIN
    # (WbioSrvc, NgcSvc, NgcCtnrSvc, KeyIso, VaultSvc, TokenBroker, bthserv no estan en esta lista a proposito).
    rsv = @(
        (Elegible 'WalletService' 'Billetera' 'La billetera de Windows para guardar tarjetas de pago. Si lo apagas: no podes usar esa billetera.' -uso 'viejo'),
        (Elegible 'SEMgrSvc' 'Pagos y NFC' 'Pagar acercando una tarjeta o el celular a la PC (NFC). Si lo apagas: no andan esos pagos. No afecta el PIN, la huella ni la cara.' -uso 'poco'),
        (Elegible 'icssvc' 'Zona wifi movil' 'Compartir el internet de la PC por wifi con otros aparatos (zona wifi movil). Si lo apagas: la PC no puede compartir su internet asi.' $true $true -uso 'poco'),
        (Elegible 'wisvc' 'Windows Insider' 'Recibir versiones de prueba de Windows (programa Insider). Si lo apagas: no te llegan esas versiones.' -uso 'poco'),
        (Elegible 'WpcMonSvc' 'Control parental' 'Los limites para chicos de Microsoft Family (horarios y apps permitidas). Si lo apagas: no se aplican esos limites. No afecta Windows Hello.' -uso 'poco'),
        (Elegible 'TrkWks' 'Seguimiento de accesos directos' 'Arregla accesos directos a archivos que se movieron en una red. Si lo apagas: alguno de esos accesos puede dejar de abrir.' -uso 'viejo'),
        (Elegible 'AJRouter' 'Router AllJoyn' 'Aparatos de hogar inteligente con un sistema viejo (AllJoyn) que ya no se fabrica. Si lo apagas: esos aparatos no se ven desde la PC.' -uso 'viejo'),
        (Elegible 'CscService' 'Archivos sin conexion' 'Tener carpetas de la red de una oficina disponibles sin conexion. Si lo apagas: esas carpetas no se abren sin red.' -uso 'empresa'),
        (Elegible 'diagnosticshub.standardcollector.service' 'Recolector de diagnosticos' 'Una herramienta para programadores que usan Visual Studio. Si lo apagas: Visual Studio no puede medir el rendimiento.' -uso 'poco'),
        (Elegible 'WinRM' 'Administracion remota' 'Manejar la PC a distancia con comandos (PowerShell remoto). Si lo apagas: no se puede, y es una puerta de entrada menos.' -uso 'empresa'),
        (Elegible 'PhoneSvc' 'Telefono' 'Las llamadas desde la PC con Vincular con el telefono. Si lo apagas: pueden dejar de andar esas llamadas.' $false $false $false $true 'Puede afectar a Vincular con el telefono (llamadas)' -uso 'poco'),
        (Elegible 'SCardSvr' 'Tarjeta inteligente' 'Lectores de tarjetas con chip (DNI o tarjeta de empresa). Si lo apagas: esas tarjetas no andan.' $false $false $false $true 'Afecta a las llaves de seguridad y tarjetas inteligentes (no al PIN, la huella ni la cara)' -uso 'empresa'),
        (Elegible 'ScDeviceEnum' 'Lectores de tarjetas' 'Detecta los lectores de tarjetas con chip. Si lo apagas: no se detectan esos lectores.' $false $false $false $true 'Afecta a las llaves de seguridad y tarjetas inteligentes (no al PIN, la huella ni la cara)' -uso 'empresa'),
        (Elegible 'SCPolicySvc' 'Retiro de tarjeta' 'Bloquea la PC al sacar la tarjeta con chip. Si lo apagas: la PC no se bloquea al sacarla.' $false $false $false $true 'Afecta a las llaves de seguridad y tarjetas inteligentes (no al PIN, la huella ni la cara)' -uso 'empresa'),
        (Elegible 'CertPropSvc' 'Certificados de tarjeta' 'Lee las tarjetas con chip para iniciar sesion. Si lo apagas: no podes entrar con esas tarjetas.' $false $false $false $true 'Afecta a las llaves de seguridad y tarjetas inteligentes (no al PIN, la huella ni la cara)' -uso 'empresa'),
        (Elegible 'FrameServer' 'Camara compartida' 'Deja que varias apps usen la webcam a la vez. Si lo apagas: la camara no anda en la app Camara, Teams y otras apps nuevas.' $false $false $false $true 'Puede afectar a Windows Hello con la cara (usa la camara)' -uso 'muchos'),
        (Elegible 'SensorDataService' 'Datos de sensores' 'Los datos de los sensores de la PC. Si lo apagas: se pierden el brillo automatico y el giro de pantalla.' $false $true $false $true -uso 'nb'),
        (Elegible 'SensrSvc' 'Monitor de sensores' 'Ajusta el brillo segun la luz del lugar. Si lo apagas: se pierde el brillo automatico.' $false $true $false $true -uso 'nb'),
        (Elegible 'SensorService' 'Sensores' 'Gira la pantalla y maneja los sensores de notebooks y tablets. Si lo apagas: la pantalla no gira sola.' $false $true $false $true -uso 'nb'),
        (Elegible 'wcncsvc' 'Windows Connect Now' 'Conectarse al wifi con el boton WPS del router. Si lo apagas: no anda ese boton.' $false $true $false $true -uso 'viejo'),
        (Elegible 'WFDSConMgrSvc' 'Wi-Fi Direct' 'Conectar aparatos por Wi-Fi Direct, por ejemplo para proyectar a una tele. Si lo apagas: no podes conectar ni proyectar asi.' $false $true $false $true -uso 'poco'),
        (Elegible 'TapiSrv' 'Telefonia (TAPI)' 'Modems y programas de telefonia viejos. Si lo apagas: esos programas no andan.' $false $false $false $true -uso 'viejo'),
        (Elegible 'MSiSCSI' 'iSCSI' 'Usar discos de un servidor de oficina por la red (iSCSI). Si lo apagas: no se conectan esos discos.' $false $false $false $true -uso 'empresa'),
        (Elegible 'fhsvc' 'Historial de archivos' 'Copias automaticas de tus archivos (Historial de archivos). Si lo apagas: se dejan de hacer esas copias.' $false $false $false $true -uso 'poco'),
        (Elegible 'SDRSVC' 'Copias de seguridad' 'Las copias de seguridad al estilo de Windows 7. Si lo apagas: no podes hacer ni restaurar esas copias.' $false $false $false $true -uso 'viejo'),
        (Elegible 'Wecsvc' 'Eventos remotos' 'Junta los registros de eventos de otras PCs de una red. Si lo apagas: en una PC de casa no cambia nada.' $false $false $false $true -uso 'empresa'),
        (Elegible 'AxInstSV' 'Instalador ActiveX' 'Instala complementos ActiveX de paginas web muy viejas. Si lo apagas: no se instalan esos complementos.' $false $false $false $true -uso 'viejo'),
        (Elegible 'EntAppSvc' 'Apps de empresa' 'Maneja las apps que una empresa instala en sus PCs. Si lo apagas: en una PC de casa no cambia nada.' $false $false $false $true -uso 'empresa'),
        (Elegible 'TroubleshootingSvc' 'Solucion de problemas' 'Aplica los arreglos que Windows recomienda cuando detecta un problema. Si lo apagas: Windows deja de sugerir esos arreglos.' $false $false $false $true -uso 'auto'),
        (Elegible 'RpcLocator' 'Localizador RPC' 'Ayuda a programas de red muy viejos a encontrarse. Si lo apagas: esos programas no andan.' $false $false $false $true -uso 'viejo'),
        (Elegible 'ALG' 'Puerta de enlace' 'Compartir internet con el metodo viejo de Windows (ICS). Si lo apagas: no anda ese metodo.' $false $false $false $true -uso 'viejo'),
        (Elegible 'SmsRouter' 'Mensajes SMS' 'Mensajes de texto en PCs con chip de celular. Si lo apagas: no andan los SMS en la PC.' $false $false $false $true -uso 'poco'),
        (Elegible 'lmhosts' 'NetBIOS' 'Encuentra PCs por su nombre en la red con el metodo viejo (NetBIOS). Si lo apagas: alguna PC vieja puede no verse en la red.' $false $false $false $true -uso 'viejo'),
        (Elegible 'stisvc' 'Escaneres y camaras (WIA)' 'Escanear e importar fotos con Windows. Si lo apagas: no podes escanear desde Windows y algunas camaras no se ven.' $false $false $false $true -uso 'poco'),
        (Elegible 'LanmanServer' 'Compartir archivos y carpetas' 'Comparte carpetas e impresoras de esta PC en la red. Si lo apagas: nadie las ve, y es una puerta de entrada menos.' $false $false $false $true -uso 'poco'),
        (Elegible 'IKEEXT' 'VPN con IKEv2 o L2TP' 'Las claves de las VPN que se arman desde Windows con IKEv2 o L2TP. Si lo apagas: esas VPN no conectan (las de programas como Tailscale o WireGuard si).' $false $false $false $true -uso 'empresa'),
        (Elegible 'PolicyAgent' 'Seguridad IPsec' 'Cifra el trafico entre las PCs de una empresa (IPsec). Si lo apagas: no anda IPsec ni la VPN con L2TP.' $false $false $false $true -uso 'empresa'),
        (Elegible 'midisrv' 'Aparatos MIDI' 'Teclados y controladores de musica (MIDI) en Windows 11. Si lo apagas: los programas de musica no los ven.' $false $false $false $true -uso 'poco'),
        (Elegible 'HvHost' 'Host de Hyper-V' 'Ayuda a las maquinas virtuales de Hyper-V. Si lo apagas: solo importa si usas maquinas virtuales.' $false $false $false $true -uso 'poco'),
        (Elegible 'vmicheartbeat' 'Hyper-V: latido' 'Avisa si una maquina virtual sigue andando. Si usas maquinas virtuales o WSL, dejalo prendido.' $false $false $false $true -uso 'poco'),
        (Elegible 'vmicshutdown' 'Hyper-V: apagado' 'Apaga las maquinas virtuales desde Windows. Si usas maquinas virtuales o WSL, dejalo prendido.' $false $false $false $true -uso 'poco'),
        (Elegible 'vmictimesync' 'Hyper-V: hora' 'Pone en hora las maquinas virtuales. Si usas maquinas virtuales o WSL, dejalo prendido.' $false $false $false $true -uso 'poco'),
        (Elegible 'spectrum' 'Percepcion de Windows' 'Los visores de Realidad Mixta de Windows, que Microsoft ya abandono. Si lo apagas: no andan esos visores.' $false $false $false $true -uso 'viejo'),
        (Elegible 'SharedRealitySvc' 'Datos espaciales' 'Datos de ubicacion para la Realidad Mixta de Windows, que Microsoft ya abandono. Si lo apagas: no andan esos visores.' $false $false $false $true -uso 'viejo'),
        # Antes eran opciones sueltas (De): se apagan y se restablecen igual que antes (Restablecer las devuelve a su inicio original o al de Windows, ver $SvcIniDef)
        (Elegible 'NVDisplay.ContainerLocalSystem' 'Contenedor de NVIDIA' 'NVDisplay.Container.exe: si lo cerras a mano, se abre solo. Si lo apagas aca, no se abre mas: unos 150 MB menos de RAM, pero no abre el Panel de control de NVIDIA. Puede volver con un driver nuevo.' $false $false $false $true '' 'nvd' -uso 'muchos'),
        (Elegible 'InventorySvc' 'Inventario de compatibilidad' 'Revisa si tu PC puede pasar a una version nueva de Windows. Si lo apagas: menos CPU de fondo, pero puede frenar la 26H2.' $false $false $false $true '' 'inv' -uso 'auto'),
        (Elegible 'whesvc' 'Salud de Windows' 'Ayuda a Windows Update a revisar tu PC. Si lo apagas: puede frenar la actualizacion a 26H2. Antes de actualizar, prendelo.' $false $false $false $true '' 'inv' -uso 'auto'),
        (Elegible 'SSDPSRV' 'Descubrimiento SSDP' 'Encuentra teles y aparatos para transmitir en tu red. Si lo apagas: no podes transmitir a la tele desde Windows.' $false $false $false $true '' 'rnet' -uso 'poco'),
        (Elegible 'upnphost' 'Aparatos UPnP' 'Hace que la PC se vea en la red como un aparato para transmitir. Si lo apagas: no podes transmitir a la tele desde Windows.' $false $false $false $true '' 'rnet' -uso 'poco'),
        (Elegible 'lltdsvc' 'Mapa de red' 'Arma el mapa de la red de Windows. Si lo apagas: ese mapa queda vacio.' $false $false $false $true '' 'rnet' -uso 'viejo'),
        (Elegible 'NcdAutoSetup' 'Instalar aparatos de la red' 'Busca aparatos en tu red (teles, impresoras) y los instala solo. Si lo apagas: los agregas a mano desde Configuracion.' $false $false $false $true '' 'rnet' -uso 'poco'),
        (Elegible 'FDResPub' 'Tu PC en la red' 'Hace que tu PC aparezca en la red de tu casa. Si lo apagas: las otras PCs no ven la tuya.' $false $false $false $true '' 'rnet' -uso 'poco'),
        (Elegible 'fdPHost' 'Buscar en la red' 'Busca otras PCs y aparatos en tu red. Si lo apagas: la seccion Red del Explorador queda vacia.' $false $false $false $true '' 'rnet' -uso 'poco'),
        (Elegible 'WMPNetworkSvc' 'Compartir medios' 'Comparte musica y videos del Windows Media Player viejo en la red. Si lo apagas: no se comparten.' $false $false $false $true '' 'rnet' -uso 'viejo'),
        (Elegible 'workfolderssvc' 'Carpetas de trabajo' 'Sincroniza las Carpetas de trabajo de una empresa. Si lo apagas: en una PC de casa no cambia nada.' $false $false $false $true '' 'rnet' -uso 'empresa'),
        (Elegible 'WebClient' 'Carpetas web (WebDAV)' 'Abrir carpetas de internet (WebDAV) en el Explorador. Si lo apagas: no podes abrir esas carpetas.' $false $false $false $true '' 'rnet' -uso 'poco'),
        (Elegible 'TermService' 'Escritorio remoto' 'Deja entrar a esta PC desde otra con Escritorio remoto. Si lo apagas: nadie puede entrar asi, y es una puerta de entrada menos.' $false $false $false $true '' 'rdp' -uso 'poco'),
        (Elegible 'SessionEnv' 'Escritorio remoto: sesiones' 'Prepara las sesiones de Escritorio remoto. Si lo apagas: no anda Escritorio remoto.' $false $false $false $true '' 'rdp' -uso 'poco'),
        (Elegible 'UmRdpService' 'Escritorio remoto: aparatos' 'Pasa impresoras y discos a una sesion de Escritorio remoto. Si lo apagas: no anda Escritorio remoto.' $false $false $false $true '' 'rdp' -uso 'poco'),
        (Elegible 'Themes' 'Temas' 'El aspecto de Windows: temas, colores y bordes de las ventanas. Si lo apagas: ahorra poca RAM y los programas clasicos se ven viejos y planos.' $false $false $false $true '' 'tem' -uso 'muchos'),
        (Elegible 'WSAIFabricSvc' 'IA de Windows (AI Fabric)' 'Los modelos de IA que corren en tu PC (sobre todo en las PCs Copilot+). Si lo apagas: no andan Click to Do ni la IA de Fotos y Paint.' $false $false $false $true '' 'aif' -uso 'poco'),
        (Elegible 'DPS' 'Diagnostico de Windows' 'Busca problemas de Windows solo. Si lo apagas: hasta tres procesos menos, pero no detecta fallas ni muestra el uso de bateria.' $false $false $false $true '' 'dia' -uso 'auto')
    )
    # Apps: las basura (marcadas) salen de $AppsBasura; estas son las que se pueden sumar a mano
    db = @(
        (Elegible 'OneDrive' 'OneDrive' 'La nube de Microsoft. Si la quitas: deja de sincronizar. Tus archivos no se borran y, si estan en OneDrive, te ofrece moverlos antes.' -uso 'muchos'),
        # Opcionales: las que reemplaza la Suite Optimizada (v1.0.17). Nunca marcadas: solo se van si las elegis
        (Elegible 'Microsoft.WindowsNotepad' 'Bloc de notas (el nuevo)' 'El Bloc de notas con pestanas e IA. Si la quitas: queda el clasico si lo tenes; si no, usa otro, como Notepad3.' $false -uso 'muchos'),
        (Elegible 'Microsoft.Windows.Photos' 'Fotos de Microsoft' 'El visor de fotos de Windows. Si la quitas: necesitas otro, como IrfanView. Tus fotos no se tocan.' $false -uso 'muchos'),
        (Elegible 'Microsoft.ZuneMusic' 'Reproductor multimedia' 'El reproductor de musica y video de Windows. Si la quitas: necesitas otro reproductor, como VLC.' $false -uso 'muchos'),
        (Elegible 'Microsoft.ZuneVideo' 'Peliculas y TV' 'El reproductor de videos viejo de la Store. Si la quitas: las peliculas que compraste en Microsoft no se ven en la PC.' $false -uso 'cerrada'),
        (Elegible 'Microsoft.Paint' 'Paint' 'El Paint de Windows. Si la quitas: te quedas sin Paint hasta que lo vuelvas a bajar de la Store.' $false -uso 'muchos'),
        (Elegible 'Microsoft.ScreenSketch' 'Herramienta Recortes' 'Capturas y grabacion de pantalla. Si la quitas: deja de andar Win+Shift+S y necesitas otra, como Flameshot.' $false -uso 'muchos'),
        (Elegible 'microsoft.windowscommunicationsapps' 'Correo y Calendario' 'La app de correo vieja, que Microsoft paso a Outlook. Si la quitas: tus correos siguen en tu cuenta.' $false -uso 'cerrada'),
        (Elegible 'AdobeSystemsIncorporated.AdobeCreativeCloudExpress' 'Adobe Express' 'Editor de imagenes de Adobe que viene de fabrica. Si la quitas: la podes volver a bajar de la Store.' $false -uso 'poco'),
        (Elegible 'MicrosoftCorporationII.QuickAssist' 'Asistencia rapida' 'Deja que otra persona controle tu PC para ayudarte. Si la quitas: no recibis ayuda asi, y es una puerta de entrada menos.' $false -uso 'poco'),
        (Elegible 'Microsoft.StartExperiencesApp' 'Start Experiences' 'Las recomendaciones y paneles del menu Inicio. Si la quitas: el Inicio queda mas limpio, sin esos paneles.' $false -uso 'auto'),
        (Elegible 'Microsoft.MicrosoftStickyNotes' 'Notas rapidas' 'Notas adhesivas en el escritorio. Si la quitas: perdes las notas que no esten sincronizadas.' $false -uso 'poco'),
        (Elegible 'Microsoft.WindowsAlarms' 'Reloj' 'Alarmas, temporizador y sesiones de concentracion. Si la quitas: te quedas sin las alarmas de Windows.' $false -uso 'poco'),
        (Elegible 'Microsoft.WindowsCamera' 'Camara' 'La app Camara de Windows. Si la quitas: las otras apps siguen usando la webcam, solo se va esta app.' $false -uso 'poco'),
        # Lo que suele venir en PCs de escuelas y trabajos (v1.0.18). Con "*" vale para la Store y para programas comunes; con "prg:", solo programas
        (Elegible 'prg:Microsoft Copilot*' 'Copilot (programa)' 'El Copilot que se instala como programa y no desde la Store. Si lo quitas: lo seguis usando desde el navegador.' $false -uso 'poco'),
        (Elegible 'prg:Teams Machine-Wide Installer' 'Instalador de Teams' 'Vuelve a poner el Teams viejo en cada usuario que entra. Si lo quitas: Teams deja de volver solo.' $false -uso 'empresa'),
        (Elegible 'prg:Microsoft Teams*' 'Teams (programa)' 'El Teams clasico y sus agregados para Office. Si lo quitas: usas Teams desde el navegador o lo volves a bajar.' $false -uso 'cerrada'),
        (Elegible 'Microsoft.CompanyPortal' 'Portal de empresa' 'Baja las apps que ofrece tu escuela o trabajo. Si la quitas: no las podes instalar desde ahi. La PC sigue administrada por ellos.' $false -uso 'empresa'),
        (Elegible '*Classroom*' 'Classroom' 'Google Classroom u otro programa de aula. Si la quitas: entras a tus clases desde el navegador.' $false -uso 'poco'),
        (Elegible '*GCompris*' 'GCompris' 'Juegos educativos para chicos. Si la quitas: la podes volver a bajar gratis de su pagina.' $false -uso 'poco'),
        (Elegible '*mBlock*' 'mBlock' 'Para programar robots y placas con bloques. Si la quitas: la podes volver a bajar gratis de su pagina.' $false -uso 'poco'),
        (Elegible 'prg:mLink*' 'mLink' 'Conecta los robots con mBlock en el navegador. Si lo quitas: mBlock web no ve tus placas.' $false -uso 'poco'),
        (Elegible '*ffDiaporama*' 'ffDiaporama y sus agregados' 'Arma videos con tus fotos; su autor ya no lo actualiza. Si lo quitas: tus videos y fotos no se tocan.' $false -uso 'cerrada'),
        (Elegible 'prg:Sway*' 'Sway (programa)' 'Sway instalado desde el navegador. Si lo quitas: lo seguis usando en su pagina.' $false -uso 'poco'),
        # No es un paquete Appx: se quita con su propio desinstalador (WEBVIEW2_REMOVE). Solo si lo tildas.
        (Elegible 'WEBVIEW2' 'Microsoft Edge WebView2 Runtime' 'El motor web que usan Teams, Office, Widgets y muchas apps. Si la quitas: esas apps pueden fallar o no abrir.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.BingSearch' 'Bing' 'Los resultados de internet en la busqueda de Windows. Si la quitas: la busqueda muestra solo lo de tu PC.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.Getstarted' 'Primeros pasos' 'Consejos y la presentacion de Windows. Si la quitas: menos avisos, y no perdes nada importante.' $false $false $true -uso 'poco'),
        # Protegidas OPCIONALES: Windows las marca como no quitables pero no hacen falta para arrancar ni para el Inicio, la busqueda o Configuracion.
        # Es una lista BLANCA: cualquier otro paquete protegido (Shell, Inicio, Configuracion, busqueda, cuenta, frameworks y runtimes) nunca se ofrece.
        (Elegible 'MicrosoftWindows.CrossDevice' 'Cross-device experience' 'Usar el celular desde la PC y seguir en otro aparato lo que hacias. Si la quitas: se pierde eso.' $false $false $true -uso 'poco'),
        (Elegible 'MicrosoftWindows.Client.WebExperience' 'Widgets (Web Experience Pack)' 'El panel de Widgets, las noticias y el clima de la barra. Si la quitas: menos RAM, sin Widgets ni clima.' $false $false $true -uso 'muchos'),
        (Elegible 'Microsoft.Windows.Ai.Copilot.Provider' 'Proveedor de Copilot' 'La base de Copilot dentro de Windows. Si la quitas: menos IA de fondo y dejan de andar las funciones de Copilot.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.Copilot' 'Copilot' 'La app de Copilot, el asistente con IA de Microsoft. Si la quitas: lo seguis usando desde el navegador.' $false $false $true -uso 'poco'),
        (Elegible 'MicrosoftWindows.Client.CoPilot' 'Copilot (sistema)' 'El Copilot que viene dentro de Windows. Si la quitas: menos IA de fondo y te quedas sin ese Copilot.' $false $false $true -uso 'poco'),
        (Elegible 'Microsoft.Windows.NarratorQuickStart' 'Narrador (guia)' 'La guia de inicio del Narrador (lector de pantalla). Si la quitas: el Narrador sigue andando, sin la guia.' $false $false $true -uso 'poco'),
        (Elegible 'Microsoft.Windows.ParentalControls' 'Controles parentales' 'El panel viejo de control parental. Si la quitas: no podes usar ese panel.' $false $false $true -uso 'viejo'),
        (Elegible 'Microsoft.Windows.SecureAssessmentBrowser' 'Navegador de examenes' 'Un navegador para tomar examenes en escuelas. Si la quitas: no anda en los examenes que lo piden.' $false $false $true -uso 'poco'),
        (Elegible 'Microsoft.ECApp' 'Control con la mirada' 'Controlar la PC con la mirada. Si la quitas: se pierde el control con la mirada.' $false $false $true -uso 'poco'),
        (Elegible 'Microsoft.Windows.AssignedAccessLockApp' 'Modo quiosco' 'La pantalla de bloqueo del modo quiosco. Si la quitas: no podes usar el modo quiosco.' $false $false $true -uso 'empresa'),
        (Elegible 'Windows.PrintDialog' 'Dialogo de impresion' 'La ventana moderna para imprimir. Si la quitas: las apps de la Store usan la ventana clasica.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.Windows.PrintQueueActionCenter' 'Cola de impresion' 'El panel moderno de la cola de impresion. Si la quitas: se pierde ese panel, pero seguis imprimiendo.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.Windows.PeopleExperienceHost' 'Contactos de Windows' 'El panel de contactos de la barra de tareas de Windows 10. Si la quitas: se pierde ese panel.' $false $false $true -uso 'viejo'),
        (Elegible 'Microsoft.Windows.XGpuEjectDialog' 'Expulsar placa externa' 'El aviso al sacar una placa de video externa. Si la quitas: te quedas sin ese aviso.' $false $false $true -uso 'poco'),
        (Elegible 'Microsoft.Windows.PinningConfirmationDialog' 'Anclar a Inicio' 'La pregunta cuando una app pide anclarse al Inicio o a la barra. Si la quitas: las apps no pueden pedirlo.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.Windows.CapturePicker' 'Selector de captura' 'La ventana para elegir que grabar o capturar. Si la quitas: algunas apps no pueden grabar la pantalla.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.Windows.ContentDeliveryManager' 'Contenido de Windows' 'Sugerencias, anuncios y apps recomendadas en Inicio y en el bloqueo. Si la quitas: menos anuncios, sin Windows destacado.' $false $false $true -uso 'auto'),
        (Elegible 'Microsoft.MicrosoftEdgeDevToolsClient' 'Herramientas de Edge' 'Las herramientas para programadores de Edge. Si la quitas: no perdes nada si no armas paginas web.' $false $false $true -uso 'poco'),
        (Elegible 'Microsoft.XboxGameCallableUI' 'Ventanas de juegos de Xbox' 'Los avisos de la Game Bar y de los juegos de Xbox. Si la quitas: no salen los avisos de inicio de sesion ni los logros.' $false $false $true -uso 'auto')
    )
    # No es una opcion: la explicacion y el uso de hoy de las apps basura ($AppsBasura), para la lista de "Apps del Sistema".
    # Las que tambien estan en db (Bing, Primeros pasos, Copilot, Cross-device) usan el texto de db.
    dbinfo = @(
        (Elegible 'Microsoft.BingNews' '' 'Las noticias de Microsoft (MSN). Si la quitas: las seguis viendo en internet.' -uso 'poco'),
        (Elegible 'Microsoft.BingWeather' '' 'El clima de Microsoft (MSN). Si la quitas: el clima sigue en internet y en los Widgets.' -uso 'poco'),
        (Elegible 'Microsoft.GetHelp' '' 'La ayuda de Microsoft, que Windows usa para solucionar problemas. Si la quitas: esos solucionadores de Configuracion no abren.' -uso 'auto'),
        (Elegible 'Microsoft.MicrosoftOfficeHub' '' 'La app de Microsoft 365 (Office) que te ofrece comprarlo. Si la quitas: Word, Excel y los demas siguen andando si los tenes.' -uso 'poco'),
        (Elegible 'Microsoft.MicrosoftSolitaireCollection' '' 'Los juegos de cartas de Microsoft, con anuncios. Si la quitas: la podes volver a bajar de la Store.' -uso 'muchos'),
        (Elegible 'Microsoft.WindowsFeedbackHub' '' 'Para mandarle quejas e ideas a Microsoft. Si la quitas: no podes mandarlas desde la PC.' -uso 'poco'),
        (Elegible 'Clipchamp.Clipchamp' '' 'El editor de video de Microsoft. Si la quitas: la podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'Microsoft.People' '' 'La app vieja de Contactos, que Microsoft paso a Outlook. Si la quitas: tus contactos siguen en tu cuenta.' -uso 'cerrada'),
        (Elegible 'Microsoft.MixedReality.Portal' '' 'Los visores de Realidad Mixta de Windows. Si la quitas: no andan esos visores.' -uso 'cerrada'),
        (Elegible 'Microsoft.SkypeApp' '' 'Skype, que Microsoft cerro en 2025. Si la quitas: no perdes nada, ya no funciona.' -uso 'cerrada'),
        (Elegible 'MicrosoftTeams' '' 'El Teams personal que traia Windows 11 en la barra. Si la quitas: lo podes volver a bajar cuando lo necesites.' -uso 'cerrada'),
        (Elegible 'MSTeams' '' 'Teams, para videollamadas y chats de trabajo o estudio. Si la quitas: la podes volver a bajar cuando la necesites.' -uso 'muchos'),
        (Elegible 'Microsoft.PowerAutomateDesktop' '' 'Una herramienta para automatizar tareas en la PC. Si la quitas: no perdes nada si no armaste automatizaciones.' -uso 'poco'),
        (Elegible '*LinkedIn*' '' 'La app de LinkedIn. Si la quitas: la seguis usando desde el navegador.' -uso 'poco'),
        (Elegible 'Microsoft.Todos' '' 'Microsoft To Do, para listas de tareas. Si la quitas: tus listas siguen en tu cuenta.' -uso 'poco'),
        (Elegible 'MicrosoftCorporationII.MicrosoftFamily' '' 'La app de Microsoft Family para cuidar a los chicos. Si la quitas: lo seguis manejando desde la web.' -uso 'poco'),
        (Elegible 'SpotifyAB.SpotifyMusic' '' 'Spotify, para escuchar musica. Si la quitas: la podes volver a bajar de la Store.' -uso 'muchos'),
        (Elegible 'Microsoft.YourPhone' '' 'Los mensajes, llamadas y fotos del celular en la PC. Si la quitas: se pierde eso.' -uso 'poco'),
        (Elegible 'Microsoft.549981C3F5F10' '' 'Cortana, el asistente viejo que Microsoft cerro. Si la quitas: no perdes nada, ya no funciona.' -uso 'cerrada'),
        (Elegible 'Microsoft.OutlookForWindows' '' 'El Outlook nuevo, que reemplazo a Correo y Calendario. Si la quitas: tu correo sigue en internet y Windows Update no la vuelve a instalar sola.' -uso 'poco'),
        (Elegible 'Microsoft.MSPaint' '' 'Paint 3D, que Microsoft saco de la Store. Si la quitas: el Paint comun sigue.' -uso 'cerrada'),
        (Elegible 'Microsoft.WindowsSoundRecorder' '' 'La Grabadora de sonido. Si la quitas: no podes grabar audio con Windows.' -uso 'poco'),
        (Elegible 'Microsoft.Microsoft3DViewer' '' 'El visor de modelos 3D. Si la quitas: no podes abrir archivos 3D con Windows.' -uso 'cerrada'),
        (Elegible 'Microsoft.3DBuilder' '' 'Un editor 3D viejo que Microsoft ya no ofrece. Si la quitas: no perdes nada importante.' -uso 'cerrada'),
        (Elegible 'Microsoft.Print3D' '' 'Imprimir en 3D, una app que Microsoft ya no ofrece. Si la quitas: no perdes nada importante.' -uso 'cerrada'),
        (Elegible 'Microsoft.Appconnector' '' 'Una pieza vieja que conectaba apps de Windows 10. Si la quitas: no perdes nada.' -uso 'cerrada'),
        (Elegible 'Microsoft.BingFoodAndDrink' '' 'La app vieja de recetas de Bing. Si la quitas: no perdes nada, ya no funciona.' -uso 'cerrada'),
        (Elegible 'Microsoft.BingHealthAndFitness' '' 'La app vieja de salud de Bing. Si la quitas: no perdes nada, ya no funciona.' -uso 'cerrada'),
        (Elegible 'Microsoft.BingTranslator' '' 'El traductor de Microsoft. Si la quitas: lo seguis usando desde el navegador.' -uso 'poco'),
        (Elegible 'Microsoft.BingTravel' '' 'La app vieja de viajes de Bing. Si la quitas: no perdes nada, ya no funciona.' -uso 'cerrada'),
        (Elegible 'Microsoft.BingFinance' '' 'La app vieja de finanzas de MSN. Si la quitas: las cotizaciones siguen en internet.' -uso 'viejo'),
        (Elegible 'Microsoft.BingSports' '' 'La app vieja de deportes de MSN. Si la quitas: los resultados siguen en internet.' -uso 'viejo'),
        (Elegible 'Microsoft.Office.Sway' '' 'Sway, para armar presentaciones web. Si la quitas: lo seguis usando desde el navegador.' -uso 'poco'),
        (Elegible 'Microsoft.Office.Lens' '' 'Office Lens, para escanear papeles con la camara. Si la quitas: no perdes nada importante.' -uso 'cerrada'),
        (Elegible 'Microsoft.Messaging' '' 'Los mensajes de la epoca de Windows 10 Mobile. Si la quitas: no perdes nada.' -uso 'cerrada'),
        (Elegible 'Microsoft.Wallet' '' 'La billetera vieja de Microsoft. Si la quitas: no perdes nada, ya no funciona.' -uso 'cerrada'),
        (Elegible 'Microsoft.Whiteboard' '' 'Una pizarra para dibujar con otras personas. Si la quitas: la seguis usando desde el navegador.' -uso 'poco'),
        (Elegible 'Microsoft.OneConnect' '' 'Planes moviles: datos de celular para PCs con chip. Si la quitas: solo importa si tu PC tiene chip de celular.' -uso 'viejo'),
        (Elegible 'Microsoft.CommsPhone' '' 'Las llamadas de la epoca de Windows 10 Mobile. Si la quitas: no perdes nada.' -uso 'cerrada'),
        (Elegible 'Microsoft.WindowsPhone' '' 'La app para conectar celulares Windows Phone. Si la quitas: no perdes nada.' -uso 'cerrada'),
        (Elegible 'Microsoft.WindowsMaps' '' 'Los mapas de Windows. Si la quitas: usas los mapas desde el navegador.' -uso 'cerrada'),
        (Elegible 'ShazamEntertainmentLtd.Shazam' '' 'Shazam, para reconocer canciones. Si la quitas: la podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'Disney.37853FC22B2CE' '' 'La app de Disney+. Si la quitas: lo seguis viendo desde el navegador.' -uso 'poco'),
        (Elegible '4DF9E0F8.Netflix' '' 'La app de Netflix. Si la quitas: lo seguis viendo desde el navegador.' -uso 'poco'),
        (Elegible 'AmazonVideo.PrimeVideo' '' 'La app de Prime Video. Si la quitas: lo seguis viendo desde el navegador.' -uso 'poco'),
        (Elegible 'HULULLC.HULUPLUS' '' 'La app de Hulu. Si la quitas: lo seguis viendo desde el navegador.' -uso 'poco'),
        (Elegible 'king.com.CandyCrushSaga' '' 'Candy Crush, un juego que viene de fabrica. Si la quitas: lo podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'king.com.CandyCrushSodaSaga' '' 'Candy Crush Soda, un juego que viene de fabrica. Si la quitas: lo podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'king.com.CandyCrushFriends' '' 'Candy Crush Friends, un juego que viene de fabrica. Si la quitas: lo podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'king.com.BubbleWitch3Saga' '' 'Bubble Witch 3, un juego que viene de fabrica. Si la quitas: lo podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'Duolingo-LearnLanguagesforFree' '' 'Duolingo, para aprender idiomas. Si la quitas: lo seguis usando en el navegador o el celular.' -uso 'poco'),
        (Elegible 'AdobeSystemsIncorporated.AdobePhotoshopExpress' '' 'Un editor de fotos simple de Adobe. Si la quitas: la podes volver a bajar de la Store.' -uso 'poco'),
        (Elegible 'PandoraMediaInc.29680B314EFC2' '' 'La app de Pandora, radio de musica. Si la quitas: la podes volver a bajar de la Store.' -uso 'poco')
    )
    dold = @(
        (Elegible 'Microsoft.Windows.Notepad.System*' 'Bloc de notas clasico' 'el Bloc de notas de siempre (queda el moderno).'),
        (Elegible 'Microsoft.Windows.MSPaint*' 'Paint clasico' 'el Paint de siempre (queda el moderno).'),
        (Elegible 'Microsoft.Windows.WordPad*' 'WordPad' 'editor de texto con formato.'),
        (Elegible 'Media.WindowsMediaPlayer*' 'Windows Media Player clasico' 'el reproductor viejo.'),
        (Elegible 'App.StepsRecorder*' 'Grabador de pasos' 'graba lo que haces en capturas.'),
        (Elegible 'Microsoft.Windows.PowerShell.ISE*' 'PowerShell ISE' 'editor de scripts viejo.'),
        (Elegible 'Browser.InternetExplorer*' 'Internet Explorer' 'el navegador viejo.'),
        (Elegible 'XPS.Viewer*' 'Visor XPS' 'abre documentos .xps.'),
        (Elegible 'Print.Fax.Scan*' 'Fax y Escaner' 'enviar faxes y escanear con la app vieja.'),
        (Elegible 'MathRecognizer*' 'Panel de matematicas' 'escribir formulas a mano.')
    )
}
# Apps modernas que "Borrar las apps modernas" nunca toca (codecs, captura, Store, Xbox, paneles de audio y video, partes de Windows)
$KeepModernas = '^(Microsoft\.\w*(Video|Image|Media)Extension|Microsoft\.ScreenSketch|AppUp\.|AdvancedMicroDevices|RealtekSemiconductor|DolbyLaboratories|WavesAudio|B9ECED6F\.|Microsoft\.WindowsCalculator|Microsoft\.WindowsStore|Microsoft\.StorePurchaseApp|Microsoft\.DesktopAppInstaller|Microsoft\.SecHealthUI|Microsoft\.WindowsTerminal|Microsoft\.Xbox|Microsoft\.Gaming|Microsoft\.UI\.Xaml|Microsoft\.VCLibs|Microsoft\.NET\.|Microsoft\.WindowsAppRuntime|Microsoft\.Windows\.(?!Photos$)|MicrosoftWindows\.|Microsoft\.MicrosoftEdge|Microsoft\.LockApp|Microsoft\.AAD|Microsoft\.AccountsControl|Microsoft\.CredDialogHost|Microsoft\.BioEnrollment|Microsoft\.AsyncTextService|Microsoft\.Win32WebViewHost|Microsoft\.XboxIdentityProvider|NVIDIACorp|windows\.)'

# Inicio original de cada servicio de "Servicios del Sistema": se anota antes de apagarlo y Restablecer lo devuelve tal cual estaba
# Sin anotar (lo apago otra version o una opcion vieja), vuelven a su inicio de Windows: estos automaticos y el resto en Manual
$SvcIniDef = @{ TrkWks = 'auto'; IKEEXT = 'auto'; LanmanServer = 'auto'; 'NVDisplay.ContainerLocalSystem' = 'auto'; Themes = 'auto'; WSAIFabricSvc = 'auto'; InventorySvc = 'delayed-auto'; whesvc = 'delayed-auto'; DPS = 'auto' }
function Svc-Archivo { return (Join-Path (Join-Path $env:ProgramData 'Brio') 'svc_orig.txt') }
# Windows 11 crea una carpeta de tareas por usuario (\SoftLanding\<SID>) para bajar consejos y promociones. Devuelve los nombres completos.
function Tareas-Consejos {
    try { foreach ($f in (Sched).GetFolder('\SoftLanding').GetFolders(0)) { foreach ($t in $f.GetTasks(1)) { $t.Path } } } catch { }
}
# Reanudar (Configuracion > Aplicaciones): solo existe en Windows 11 24H2 o mas nuevo
$ReanudarK = 'HKCU\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration'
# Memoria virtual a medida: cuanto archivo de paginacion ponerle a esta PC, en MB (minimo, maximo). $null si el disco no da.
# 16000/32000 hasta 16 GB de RAM; con mas RAM alcanza con 8000 de base. Siempre deja 20 GB libres en el disco.
function Medida-MemVirtual([int]$ram, [int64]$libreMB) {
    $min = $(if ($ram -gt 17) { 8000 } else { 16000 }); $max = 32000
    if ($libreMB -lt ($max + 20000)) {
        $max = [int]([math]::Floor(($libreMB - 20000) / 1000) * 1000)
        if ($max -lt 12000) { return $null }
        $min = [math]::Min($min, [int]($max / 2))
    }
    return @([int]$min, [int]$max)
}
$ClaveMem = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'

function Svc-Inicio([string]$n) {
    $p = Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $n) -ErrorAction SilentlyContinue
    if ((-not $p) -or ($null -eq $p.Start)) { return $null }
    return $p
}
function Svc-Guardar([string]$n) {
    $p = Svc-Inicio $n
    if ((-not $p) -or ([int]$p.Start -eq 4)) { return }
    $f = Svc-Archivo
    $ya = @(); if (Test-Path -LiteralPath $f) { $ya = @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue) }
    if (@($ya | Where-Object { $_ -like ($n + '|*') }).Count -gt 0) { return }
    $d = $(if ($p.PSObject.Properties['DelayedAutostart'] -and ([int]$p.DelayedAutostart -eq 1)) { 1 } else { 0 })
    $dir = Split-Path -Parent $f; if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Add-Content -LiteralPath $f -Value ($n + '|' + [int]$p.Start + '|' + $d)
}
function Svc-Devolver([string]$n) {
    $p = Svc-Inicio $n
    if (-not $p) { return }
    $f = Svc-Archivo
    $reg = $null; if (Test-Path -LiteralPath $f) { $reg = @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue | Where-Object { $_ -like ($n + '|*') })[0] }
    if ([int]$p.Start -ne 4) { if ($reg) { Set-Content -LiteralPath $f -Value @(Get-Content -LiteralPath $f | Where-Object { $_ -notlike ($n + '|*') }) }; return }   # no estaba apagado: no se toca
    $modo = 'demand'; $ini = '3'
    if ($reg) { $q = $reg -split '\|'; if ($q[1] -eq '2') { $modo = $(if ($q[2] -eq '1') { 'delayed-auto' } else { 'auto' }); $ini = '2' } }
    elseif ($SvcIniDef.ContainsKey($n)) { $modo = $SvcIniDef[$n]; $ini = '2'; Log 'INFO' ($n + ' estaba deshabilitado y Brio no lo habia anotado: se pone el valor por defecto de Windows (Automatico)') }
    else { Log 'INFO' ($n + ' estaba deshabilitado y Brio no lo habia anotado: se pone el valor por defecto de Windows (Manual)') }
    Svc $n $modo $ini
    if ($modo -ne 'demand') { Svc-Arrancar $n }
    if ($reg) { Set-Content -LiteralPath $f -Value @(Get-Content -LiteralPath $f | Where-Object { $_ -notlike ($n + '|*') }) }
}

# Servicios a pedido (opcion sma): como arrancaba cada uno antes de pasarlo a manual (nombre|auto o delayed-auto)
function Pedido-Archivo { return (Join-Path $env:ProgramData 'Brio\svc_pedido.txt') }
# Devuelve uno a como arrancaba. Si no lo paso Brio, o despues lo cambiaste vos (apagado o automatico), no se toca
function Pedido-Devolver([string]$n) {
    $f = Pedido-Archivo
    $l = @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue)
    $reg = @($l | Where-Object { $_ -like ($n + '|*') })[0]
    if (-not $reg) { return }
    $p = Svc-Inicio $n
    if ($p -and ([int]$p.Start -eq 3)) { Svc $n $(if (($reg -split '\|')[1] -eq 'delayed-auto') { 'delayed-auto' } else { 'auto' }) '2' }
    Set-Content -LiteralPath $f -Value @($l | Where-Object { $_ -notlike ($n + '|*') })
}

# Lista de servicios para una opcion: lo elegido en el submenu o, sin submenu, los de siempre (en notebook sin wifi, sensores ni biometria)
function Svc-Lista([string]$opt) {
    $sel = Elegidos $opt
    if ($null -ne $sel) { return @($Elegibles[$opt] | Where-Object { $sel -contains $_.Id } | ForEach-Object { $_.Id }) }
    return @($Elegibles[$opt] | Where-Object { $_.Def -and -not ($_.Nb -and (Es-Notebook)) } | ForEach-Object { $_.Id })
}

# Paquetes que NUNCA se quitan. La lista blanca ($Elegibles.db) manda: lo que esta ahi se puede quitar aunque el nombre se parezca a uno critico
# (AssignedAccessLockApp no es Microsoft.LockApp, BingSearch no es la busqueda de Windows). La expresion solo frena nombres que NO estan en la lista.
function Paquete-Critico([string]$n) {
    if (@($Elegibles.db | ForEach-Object { $_.Id }) -contains $n) { return $false }
    return [bool]($n -match '(?i)ShellExperienceHost|StartMenuExperienceHost|ImmersiveControlPanel|SystemSettings|^Microsoft\.Windows\.(Search|Cortana)|^Microsoft\.549981C3F5F10$|CloudExperienceHost|AAD\.|AccountsControl|BioEnrollment|CredDialogHost|NcsiUwpApp|^Microsoft\.LockApp$|VCLibs|NET\.Native|WinAppRuntime|WindowsAppRuntime|UI\.Xaml|^Microsoft\.(WindowsStore|StorePurchaseApp)$|Apprep|Win32WebViewHost|SecHealthUI|AsyncTextService|DesktopAppInstaller')
}

# Borra un paquete que Windows marca como del sistema (Edge, Bing, Primeros pasos...). Mismo metodo que usa Windows al
# retirar una app: se anota como "fin de vida" y "desaprovisionada" para todos los usuarios y recien ahi se desinstala.
function Quitar-Protegida([string]$n) {
    $base = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore'
    $pk = @(Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue)
    if ($pk.Count -eq 0) { Log 'OMITIDO' ($n + ' no estaba instalada'); return $false }
    # Seguro extra: nunca se toca un framework/runtime ni un paquete critico (ver Paquete-Critico)
    if ((Paquete-Critico $n) -or (@($pk | Where-Object { $_.IsFramework }).Count -gt 0)) {
        Log 'OMITIDO' ($n + ' es necesaria para Windows: no se toca')
        Say ('  No se pudo quitar ' + $n + ': la necesita Windows.') 'Yellow'
        $script:OmitidasApps = @($script:OmitidasApps | Where-Object { $_ }) + $n
        return $false
    }
    $sids = @('S-1-5-18') + @(Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special } | ForEach-Object { [string]$_.SID })
    $errRem = $false
    foreach ($p in $pk) {
        foreach ($s in $sids) { New-Item -Path ($base + '\EndOfLife\' + $s + '\' + $p.PackageFullName) -Force -ErrorAction SilentlyContinue | Out-Null }
        New-Item -Path ($base + '\Deprovisioned\' + $p.PackageFamilyName) -Force -ErrorAction SilentlyContinue | Out-Null
        try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop } catch { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { $errRem = $true } }
    }
    $quedan = @(Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue)
    if ($quedan.Count -eq 0) { Res $true ('app protegida quitada: ' + $n); return $true }
    # Windows la marca como "pendiente de quitar" para el sistema y para el usuario termina al reiniciar o cerrar sesion: eso NO es un fallo
    $marcada = $false
    foreach ($q in $quedan) {
        foreach ($u in @($q.PackageUserInformation)) { if (([string]$u.InstallState -match 'Pending|Staged') -or ([string]$u -match 'pending removal')) { $marcada = $true } }
        if ((-not $errRem) -and (Test-Path -LiteralPath ($base + '\EndOfLife\S-1-5-18\' + $q.PackageFullName))) { $marcada = $true }
    }
    if ($marcada) {
        $script:Reinicio = $true; $script:ReinicioApps = @($script:ReinicioApps | Where-Object { $_ }) + $n
        Res $true ('app protegida quitada: ' + $n + ' (se completa al reiniciar)'); return $true
    } else { Res $false ('app protegida no se pudo quitar: ' + $n); return $true }
}

function Hosts-Tiene([string]$h) {
    try { return ([IO.File]::ReadAllText($h, [Text.Encoding]::Default)).Contains('# xuca-telemetria') } catch { return $false }
}
# Los renglones del hosts sin los que agrego una version vieja (y sin el renglon vacio que ponia antes de ellos): queda como estaba
function Hosts-SinBrio([string[]]$lineas) {
    $l = New-Object System.Collections.Generic.List[string]
    $enBloque = $false
    foreach ($x in $lineas) {
        if ($x.Contains('# xuca-telemetria')) {
            if ((-not $enBloque) -and ($l.Count -gt 0) -and ($l[$l.Count - 1] -eq '')) { $l.RemoveAt($l.Count - 1) }
            $enBloque = $true
            continue
        }
        $enBloque = $false
        $l.Add($x)
    }
    return , $l.ToArray()
}

# Deshace lo que dejaban las versiones viejas (politicas de Defender, SmartScreen y Edge). La opcion de ahora (avx, en Gaming.ps1) usa una sola directiva.
function Av-RegsOn {
    $def = 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender'
    Reg-Del $def 'DisableAntiSpyware'
    Reg-Del $def 'PUAProtection'
    foreach ($n in 'DisableRealtimeMonitoring', 'DisableBehaviorMonitoring', 'DisableOnAccessProtection', 'DisableScanOnRealtimeEnable', 'DisableIOAVProtection') { Reg-Del ($def + '\Real-Time Protection') $n }
    Reg-Del ($def + '\Spynet') 'SpynetReporting'
    Reg-Del ($def + '\Spynet') 'SubmitSamplesConsent'
    # Salvo que lo haya puesto "Apagar TODAS las notificaciones" (ntt)
    if (-not (Reg-Igual (Reg-Leer 'HKCU\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications' 'NoToastApplicationNotification') '1' '')) { Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' 'DisableNotifications' }
    Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen'
    Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled' 'REG_SZ' 'Warn'
    Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\AppHost' 'EnableWebContentEvaluation' 'REG_DWORD' '1'
    # Las politicas de Edge que ponian las versiones viejas (si quedan, Edge sigue sin SmartScreen y dice "administrado por tu organizacion")
    Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'SmartScreenEnabled'
    Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'SmartScreenPuaEnabled'
    Reg-Set 'HKCU\Software\Microsoft\Edge' 'SmartScreenEnabled' 'REG_DWORD' '1'
    Reg-Set 'HKCU\Software\Microsoft\Edge' 'SmartScreenPuaEnabled' 'REG_DWORD' '1'
    foreach ($n in 'ServiceEnabled', 'NotifyMalicious', 'NotifyPasswordReuse', 'NotifyUnsafeApp') { Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WTDS\Components' $n }
    # El icono de Seguridad de Windows en la bandeja (va como REG_EXPAND_SZ, igual que lo deja Windows)
    $run = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
    if (-not (Reg-Leer $run 'SecurityHealth')) {
        $k = $null
        try { $k = Reg-Abrir $run 'crear'; $k.SetValue('SecurityHealth', '%windir%\system32\SecurityHealthSystray.exe', [Microsoft.Win32.RegistryValueKind]::ExpandString) } catch { } finally { if ($k) { $k.Dispose() } }
        Res ([bool](Reg-Leer $run 'SecurityHealth')) 'icono de Seguridad de Windows en la bandeja restaurado'
    }
    Log 'INFO' 'Smart App Control no se reactiva por script'
}

# LogonUser: para saber si tu cuenta entra con la contrasena vacia (Entrar sin contrasena)
function Cargar-Lg {
    if ('XucaWin.Lg' -as [type]) { return }
Add-Type -Namespace XucaWin -Name Lg -MemberDefinition @'
[DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
public static extern bool LogonUser(string user, string domain, string pass, int type, int provider, out IntPtr token);
[DllImport("kernel32.dll")]
public static extern bool CloseHandle(IntPtr handle);
'@
}

# Los nombres aceptan comodines (por ejemplo *LinkedIn*, porque el nombre del paquete cambia segun la version).
# Lo que Windows marca como parte del sistema (NonRemovable) no se toca: borrarlo a la fuerza rompe el menu Inicio.
# Las que empiezan con "*" o "prg:" se buscan tambien entre los programas comunes, y se quitan con su propio desinstalador (Suite.ps1, que carga DEBLOAT).
function Quitar-Programas([string]$pat) {
    $r = @{ Ok = 0; Mal = 0 }
    foreach ($p in @(Suite-Instalados | Where-Object { ('prg:' + $_.Nombre) -like $pat })) {
        if (@(Suite-Instalados | Where-Object { $_.Nombre -eq $p.Nombre }).Count -eq 0) { continue }   # se fue con uno anterior
        $de = $(if ($p.Carpeta) { $p.Carpeta } elseif ($p.Quitar -match '^\s*"?([^"]+)\\[^\\"]+\.exe') { $Matches[1] } else { '' }).TrimEnd('\')
        Cerrar-Desde $de
        # Una pagina instalada como app se quita desde su navegador, que pregunta en una ventana
        $web = (($p.Quitar + $p.Callado) -match '(?i)--uninstall-app-id')
        $mal = Suite-Quitar @{ Nombre = $p.Nombre; Rx = ('^' + [regex]::Escape($p.Nombre) + '$'); Ar = $(if ($p.Quitar -match '(?i)\\Microsoft\\(Copilot|Edge)') { '--force-uninstall' } else { '/S' }); Ventana = $web }
        if (-not $mal) { $r.Ok++; Log 'OK' ('verificado: programa desinstalado ' + $p.Nombre) }
        elseif ($web) { $r.Ok++; Log 'INFO' ($p.Nombre + ': ' + $mal); Say ('  ' + $p.Nombre + ': confirmalo en la ventana que se abrio.') 'Yellow' }
        else { $r.Mal++; Log 'FALLO' ('no se pudo desinstalar ' + $p.Nombre + ': ' + $mal); $global:XMal = $true }
    }
    return $r
}
# Cierra lo que corre desde una carpeta. Nunca con una carpeta raiz o de Windows: cerraria media PC
function Cerrar-Desde([string]$dir) {
    if (($dir -split '\\').Count -lt 3 -or $dir.StartsWith($env:WINDIR, [StringComparison]::OrdinalIgnoreCase)) { return }
    foreach ($pr in @(Get-Process -ErrorAction SilentlyContinue)) { $pp = ''; try { $pp = [string]$pr.Path } catch { }; if ($pp.StartsWith($dir + '\', [StringComparison]::OrdinalIgnoreCase)) { try { Stop-Process -Id $pr.Id -Force -ErrorAction Stop } catch { } } }
}
function Quitar-Apps($lista) {
    $instaladas = @(Get-AppxPackage -AllUsers)
    $prov = @(Get-AppxProvisionedPackage -Online)
    $ok = 0; $mal = 0; $nada = 0
    foreach ($n in $lista) {
        $pr = @{ Ok = 0; Mal = 0 }
        if ($n -match '^(prg:|\*)') { $pr = Quitar-Programas $n; $ok += $pr.Ok; $mal += $pr.Mal }
        if ($n -like 'prg:*') { if (($pr.Ok + $pr.Mal) -eq 0) { $nada++; Log 'OMITIDO' ($n + ' no estaba instalado') }; continue }
        $pk = @($instaladas | Where-Object { $_.Name -like $n })
        $pv = @($prov | Where-Object { $_.DisplayName -like $n })
        $fijas = @($pk | Where-Object { $_.NonRemovable })
        if ($fijas.Count -gt 0) {
            Log 'OMITIDO' ($n + ' es parte de Windows: Windows no deja borrarla')
            $pk = @($pk | Where-Object { -not $_.NonRemovable })
        }
        if ($pk.Count -eq 0 -and $pv.Count -eq 0) { if (($pr.Ok + $pr.Mal) -gt 0) { continue }; $nada++; if ($fijas.Count -eq 0) { Log 'OMITIDO' ($n + ' no estaba instalada') }; continue }
        foreach ($p in $pk) { 
            try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop | Out-Null } 
            catch { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop | Out-Null } catch { } } 
        }
        foreach ($p in $pv) { try { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null } catch { } }
        # Si no se fue (Copilot: Windows la repone o esta abierta), se cierra y va por el camino de las protegidas, que ademas evita que vuelva
        foreach ($p in @(Get-AppxPackage -AllUsers -Name $n | Where-Object { (-not $_.NonRemovable) -and (-not $_.IsFramework) } | Sort-Object Name -Unique)) {
            if (Paquete-Critico $p.Name) { continue }
            Cerrar-Desde ([string]$p.InstallLocation).TrimEnd('\')
            [void](Quitar-Protegida $p.Name)
        }
        $quedan = @(Get-AppxPackage -AllUsers -Name $n | Where-Object { (-not $_.NonRemovable) -and (@($script:ReinicioApps) -notcontains $_.Name) }).Count
        if ($quedan -eq 0) { 
            $ok++; Log 'OK' ('quitada ' + $n) 
        } else { 
            $quedanLocal = @(Get-AppxPackage -Name $n | Where-Object { -not $_.NonRemovable }).Count
            if ($quedanLocal -eq 0) {
                $ok++; Log 'OK' ('quitada ' + $n + ' para el usuario actual')
            } else {
                $mal++; Log 'FALLO' ('no se pudo quitar ' + $n); $global:XMal = $true 
            }
        }
    }
    $global:tocadas = $ok + $mal
    if ($global:tocadas -eq 0) { Say '  Esas apps ya no estaban instaladas.' 'Yellow' }
    else { Say ('  Apps quitadas: {0} - con error: {1} - ya no estaban: {2}' -f $ok, $mal, $nada) }
}

function Test-AvOn {
    $s = Get-MpComputerStatus
    $m = Get-MpPreference
    return (($s.RealTimeProtectionEnabled -eq $true) -and ($s.BehaviorMonitorEnabled -eq $true) -and ($s.IoavProtectionEnabled -eq $true) -and ($s.OnAccessProtectionEnabled -eq $true) -and ($m.MAPSReporting -ne 0))
}

# Otros antivirus prendidos (Avast, ESET, Kaspersky...), segun Seguridad de Windows. Con uno activo, Defender queda en pausa a proposito.
# productState: el segundo byte dice si esta prendido (0x10 o 0x11 = si).
function Av-Terceros {
    $l = @()
    try {
        foreach ($p in @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction Stop)) {
            $n = [string]$p.displayName
            if ((-not $n) -or ($n -match '(?i)windows defender|microsoft defender') -or ([string]$p.pathToSignedReportingExe -match '(?i)windows defender')) { continue }
            if (('{0:X6}' -f [int]$p.productState).Substring(2, 2) -in '10', '11') { $l += $n }
        }
    } catch { }
    return @($l | Select-Object -Unique)
}

function Test-Blank($u) {
    $tok = [IntPtr]::Zero
    $r = [XucaWin.Lg]::LogonUser($u, '.', '', 2, 0, [ref]$tok)
    $global:lgErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    if ($r) { [void][XucaWin.Lg]::CloseHandle($tok); return $true }
    if ($global:lgErr -eq 1327) {
        $tok2 = [IntPtr]::Zero
        $r2 = [XucaWin.Lg]::LogonUser($u, '.', ('x' + [guid]::NewGuid().ToString('N')), 2, 0, [ref]$tok2)
        $e2 = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
        if ($r2) { [void][XucaWin.Lg]::CloseHandle($tok2) }
        if ((-not $r2) -and ($e2 -eq 1326)) { return $true }
    }
    return $false
}

# "SI", "si", "s" o con tilde: antes solo valia SI en mayusculas y un "si" cancelaba sin que se notara
function Dijo-Si([string]$x) { return ($x.Trim() -match '^s([i\xED]?)$') }

# Las otras cuentas locales de administrador que estan habilitadas y ya entraron alguna vez (tienen su carpeta). Para borrar la cuenta
# que estas usando tiene que haber una: si no, nadie podria volver a entrar a la PC. Por ADSI: Get-LocalGroupMember falla si en el grupo
# hay una cuenta de escuela o una que ya no existe.
function Otros-Admin([string[]]$menos) {
    $adm = @()
    try {
        $g = ([Security.Principal.SecurityIdentifier]'S-1-5-32-544').Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
        foreach ($m in @(([ADSI]('WinNT://' + $env:COMPUTERNAME + '/' + $g + ',group')).Invoke('Members'))) {
            $b = $m.GetType().InvokeMember('objectSid', 'GetProperty', $null, $m, $null)
            $adm += (New-Object Security.Principal.SecurityIdentifier([byte[]]$b, 0)).Value
        }
    } catch { Log 'INFO' ('no se pudo leer el grupo de administradores: ' + $_.Exception.Message) }
    $pf = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\'
    return @(Get-LocalUser | Where-Object { $_.Enabled -and ($menos -notcontains $_.SID.Value) -and ($adm -contains $_.SID.Value) -and (Test-Path -LiteralPath ($pf + $_.SID.Value)) } | ForEach-Object { [string]$_.Name })
}

# Lo que corre al prender la PC, como SYSTEM y antes de que entre nadie: borra la cuenta y (si lo pediste) su carpeta, limpia lo que Windows
# recuerda de ella y se borra a si mismo. Si algo queda, lo intenta de nuevo en el proximo arranque.
function Codigo-BorrarCuenta([string]$sid, [bool]$conCarpeta, [string]$tarea) {
    if ($sid -notmatch '^S-1-(5-21|12-1)-[\d-]+$') { throw 'esa cuenta no es de una persona' }
    return (@'
$ErrorActionPreference = 'SilentlyContinue'
$sid = '__SID__'; $con = __CON__
for ($i = 0; $i -lt 8; $i++) {
    Get-LocalUser | Where-Object { $_.SID.Value -eq $sid } | Remove-LocalUser
    if ($con) {
        $p = Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $sid }
        if ($p -and (-not $p.Special)) { $p | Remove-CimInstance }
    }
    $queda = @(Get-LocalUser | Where-Object { $_.SID.Value -eq $sid }).Count + $(if ($con) { @(Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $sid }).Count } else { 0 })
    if ($queda -eq 0) { break }
    Start-Sleep -Seconds 10
}
if ($queda -eq 0) {
    $ids = 'HKLM:\SOFTWARE\Microsoft\IdentityStore'
    Remove-Item -LiteralPath ($ids + '\Cache\' + $sid) -Recurse -Force
    foreach ($k in @(Get-ChildItem -LiteralPath ($ids + '\LogonCache') -Recurse)) { if ($k.PSChildName -eq $sid) { Remove-Item -LiteralPath $k.PSPath -Recurse -Force } }
    Unregister-ScheduledTask -TaskName '__TAREA__' -Confirm:$false
}
'@).Replace('__SID__', $sid).Replace('__CON__', $(if ($conCarpeta) { '$true' } else { '$false' })).Replace('__TAREA__', $tarea)
}
function Borrar-AlArrancar([string]$sid, [bool]$conCarpeta) {
    try {
        $tn = 'BrioBorrarCuenta_' + ($sid -split '-')[-1]
        $cod = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes((Codigo-BorrarCuenta $sid $conCarpeta $tn)))
        $ac = New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -Argument ('-NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand ' + $cod)
        $aj = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
        Register-ScheduledTask -TaskName $tn -Action $ac -Trigger (New-ScheduledTaskTrigger -AtStartup) -Settings $aj -User 'NT AUTHORITY\SYSTEM' -RunLevel Highest -Force -ErrorAction Stop | Out-Null
        $script:Reinicio = $true
        return $true
    } catch { Log 'FALLO' ('no se pudo programar el borrado: ' + $_.Exception.Message); return $false }
}

function Quitar-Contrasena($name) {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $s = Read-Host '  Contrasena actual de tu cuenta (Enter si no tiene)' -AsSecureString
    $old = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
    & net user $name /passwordreq:no | Out-Null
    if ($LASTEXITCODE -eq 0) { Log 'OK' 'la cuenta queda habilitada para no tener contrasena' }
    else { Log 'FALLO' 'net user /passwordreq:no'; $global:XMal = $true }
    if ($old) {
        try {
            $u = [ADSI]('WinNT://' + $env:COMPUTERNAME + '/' + $name + ',user')
            $u.Invoke('ChangePassword', $old, '')
            Log 'OK' 'contrasena quitada (cambio con la contrasena actual, no se pierden datos guardados)'
        } catch {
            Log 'FALLO' ('no se pudo quitar la contrasena: ' + $_.Exception.Message)
            $global:XMal = $true
        }
    }
    $old = $null
    if (Test-Blank $name) {
        if ($global:lgErr -eq 1327) { Log 'OK' 'verificado: la contrasena esta vacia (Windows solo deja probarla en la consola, error 1327 esperado)' }
        else { Log 'OK' 'verificado: la cuenta entra con contrasena vacia' }
    } else {
        Log 'FALLO' ('la cuenta todavia tiene contrasena (error ' + $global:lgErr + ')')
        Say '  La cuenta todavia tiene contrasena: corre la opcion de nuevo y escribi la actual.' 'Red'
        $global:XMal = $true
    }
    $du = (Get-ItemProperty -Path $k).DefaultUserName
    if ($du -and ([string]$du) -like '*@*') {
        Remove-ItemProperty -Path $k -Name 'DefaultUserName' -ErrorAction SilentlyContinue
        Log 'OK' 'se quito un usuario con email que habia quedado del inicio automatico viejo'
    }
    $otras = @(Get-LocalUser | Where-Object { $_.Enabled -and $_.Name -ne $name -and $_.SID.Value -notmatch '-(500|501|503|504)$' })
    if ($otras.Count -gt 0) {
        Say ''
        Say '  Otras cuentas en esta PC:'
        foreach ($c in $otras) { Say ('   - ' + $c.Name + '  [' + $c.PrincipalSource + ']') }
        Log 'INFO' ('otras cuentas: ' + (($otras | ForEach-Object { $_.Name }) -join ', '))
        $del = ([string](Read-Host '  Si alguna sobra, escribi su nombre para borrarla (Enter = no borrar nada)')).Trim()
        if ($del) {
            $t = $otras | Where-Object { $_.Name -eq $del } | Select-Object -First 1
            if (-not $t) {
                Say '  Ese nombre no coincide con ninguna cuenta, no se borro nada.' 'Yellow'
                Log 'INFO' 'el nombre escrito no coincide con ninguna cuenta'
            } else {
                $conf = Read-Host ('  Escribi SI para borrar la cuenta ' + $t.Name + ' (su carpeta de usuario no se borra)')
                if (Dijo-Si $conf) {
                    try { Remove-LocalUser -Name $t.Name -ErrorAction Stop } catch { Log 'FALLO' ('Remove-LocalUser: ' + $_.Exception.Message); $global:XMal = $true }
                    if (-not (Get-LocalUser -Name $t.Name -ErrorAction SilentlyContinue)) { Log 'OK' ('cuenta borrada: ' + $t.Name) }
                    else { Log 'FALLO' ('la cuenta ' + $t.Name + ' sigue existiendo'); $global:XMal = $true }
                } else { Log 'INFO' 'borrado de cuenta cancelado' }
            }
        }
    }
}

# >>> XUCA-INICIO (la app copia todo lo que esta entre estas dos marcas para saber si quedan apps de inicio basura)
# Programas que se abren solos al prender la PC. Se apagan igual que desde el Administrador de tareas (StartupApproved),
# asi se pueden volver a prender desde ahi, desde Configuracion o con R.
# Nunca se apaga lo que esta en la carpeta de Windows (seguridad y drivers) ni lo que coincide con esta lista:
# drivers y paneles de hardware, perifericos, RGB, Wallpaper Engine, antivirus, VPN, antitrampas, gestores de contrasenas
# y Xbox (app de Xbox, Game Bar, Gaming Services y Minecraft: hay gente que juega Game Pass o Minecraft).
$InicioDejar = @(
    'SecurityHealth', 'Windows Defender', 'ctfmon', 'Xuca',
    'Xbox', 'GamingApp', 'GamingServices', 'Minecraft', '4297127D64EC6',
    'Realtek', 'RtkAud', 'RtHDVCpl', 'Nahimic', 'Waves', 'MaxxAudio', 'Dolby', 'DTS', 'Sonic Studio', 'Sound Blaster', 'SBCommand',
    'NVIDIA', 'AMD', 'Radeon', 'Intel', 'igfx',
    'Synaptics', 'ELAN', 'ETD', 'Alps', 'Wacom', 'XP-Pen', 'Huion', 'Tobii',
    'Logitech', 'LGHUB', 'LogiOptions', 'Razer', 'Corsair', 'iCUE', 'SteelSeries', 'Sonar', 'HyperX', 'NGENUITY', 'Wooting', 'Glorious',
    'ROCCAT', 'Turtle Beach', 'Cooler Master', 'MasterPlus', 'Redragon', 'Keychron', 'Fantech', 'Attack Shark', 'VGN', 'Pulsar', 'Lamzu', 'Endgame Gear', 'Zowie',
    'ASUS', 'Armoury', 'ROG', 'MSI', 'Dragon Center', 'Mystic Light', 'Gigabyte', 'AORUS', 'RGB Fusion', 'ASRock', 'Polychrome', 'SignalRGB', 'OpenRGB',
    'Lenovo', 'Legion', 'Vantage', 'Dell', 'Alienware', 'HP', 'OMEN', 'Acer', 'Predator', 'NitroSense',
    'Bluetooth', 'Thunderbolt', 'Hotkey', 'Afterburner', 'RivaTuner', 'RTSS', 'FanControl',
    'Wallpaper Engine', 'wallpaper32', 'wallpaper64', 'Lively',
    'VoiceMeeter', 'Elgato', 'Stream Deck', 'GoXLR', 'Focusrite', 'Wave Link',
    'Vanguard', 'vgtray', 'FACEIT', 'EasyAntiCheat', 'BattlEye',
    'Malwarebytes', 'Bitdefender', 'Kaspersky', 'ESET', 'Avast', 'AVG', 'Norton', 'McAfee', 'Avira', 'Sophos', 'Webroot',
    'NordVPN', 'ProtonVPN', 'Mullvad', 'WireGuard', 'OpenVPN', 'ExpressVPN', 'Surfshark', 'Cloudflare WARP', 'Tailscale',
    'Bitwarden', '1Password', 'KeePass', 'Dashlane', 'PowerToys', 'AutoHotkey'
)
# Los programas de la Suite Optimizada: los pusiste vos, asi que nunca se apagan ni salen en la lista de "Limpiar arranque".
# Por el nombre o el .exe. Argus va con su .exe: hay otros programas que se llaman parecido (Argus Monitor).
$InicioSuite = '(?i)(?<![a-z0-9])(thorium|spotube|shadetube|spotifast|rustify|aeri|ytm-rs|rustcord|everything|flow\.?launcher|win-?lite|irfanview|i_view(32|64)|notepad3|argustask|argus(-launcher|-admin)?\.exe|dev\.argus\.taskmanager|rustyfiles|flameshot|sumatrapdf|vlc(?![a-z])|artcraft|craftlauncher|betterbird|onlyoffice|foobar2000|obs-studio-rust)'
$InicioArchivo = Join-Path $env:ProgramData 'Brio\inicio_apagado.txt'

# 'HKCU:\...' o 'HKLM:\...' -> clave del registro (se crea si falta y $crear)
function Inicio-Clave([string]$p, [bool]$crear) {
    $raiz = $(if ($p -like 'HKCU:*') { [Microsoft.Win32.Registry]::CurrentUser } else { [Microsoft.Win32.Registry]::LocalMachine })
    $sub = $p -replace '^HK(CU|LM):\\', ''
    if ($crear) { return $raiz.CreateSubKey($sub) }
    return $raiz.OpenSubKey($sub)
}
function Inicio-Leer([string]$p, [string]$n) {
    $k = Inicio-Clave $p $false
    if (-not $k) { return $null }
    # La coma evita que PowerShell desarme el byte[] de StartupApproved (sin ella llegaba como object[] y todo parecia prendido)
    try { $v = $k.GetValue($n); if ($v -is [array]) { return , $v } else { return $v } } finally { $k.Close() }
}

# Todo lo que arranca solo, con Activo (si hoy arranca), Dejar (si es de lo que nunca se apaga) y Suite (si es de la Suite Optimizada)
function Inicio-Lista {
    $rx = '(?i)(?<![a-z0-9])(' + (($InicioDejar | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')'
    $aprob = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\'
    $r = @()
    foreach ($f in @(
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', ('HKCU:\' + $aprob + 'Run')),
        @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', ('HKLM:\' + $aprob + 'Run')),
        @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', ('HKLM:\' + $aprob + 'Run32')))) {
        $k = Inicio-Clave $f[0] $false
        if (-not $k) { continue }
        foreach ($n in @($k.GetValueNames())) {
            if (-not $n) { continue }
            $cmd = [string]$k.GetValue($n)
            if ([string]::IsNullOrWhiteSpace($cmd)) { continue }   # vacia: no arranca nada (el Administrador de tareas no la muestra)
            $r += [pscustomobject]@{ Tipo = 'reg'; Nombre = $n; Texto = ($n + ' ' + $cmd); Ruta = $cmd; Aprob = $f[1]; Clave = $n; Activo = $true; Dejar = $false }
        }
        $k.Close()
    }
    # Carpetas de Inicio (la tuya y la de todos los usuarios)
    foreach ($f in @(
        @([Environment]::GetFolderPath('Startup'), ('HKCU:\' + $aprob + 'StartupFolder')),
        @([Environment]::GetFolderPath('CommonStartup'), ('HKLM:\' + $aprob + 'StartupFolder')))) {
        if ((-not $f[0]) -or (-not (Test-Path -LiteralPath $f[0]))) { continue }
        foreach ($a in @(Get-ChildItem -LiteralPath $f[0] -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })) {
            $dest = ''
            if ($a.Extension -eq '.lnk') { try { $dest = [string](New-Object -ComObject WScript.Shell).CreateShortcut($a.FullName).TargetPath } catch { } }
            $r += [pscustomobject]@{ Tipo = 'reg'; Nombre = $a.BaseName; Texto = ($a.Name + ' ' + $dest); Ruta = $dest; Aprob = $f[1]; Clave = $a.Name; Activo = $true; Dejar = $false }
        }
    }
    # Si arranca o no lo dice StartupApproved: el primer byte par = prendido (o si no hay nada), impar = apagado
    # El Administrador de tareas a veces guarda el apagado de una entrada de HKLM en HKCU (o en Run32): se miran todos
    # los lugares y, si alguno dice apagado, cuenta como apagada.
    foreach ($e in $r) {
        $lugares = @($e.Aprob)
        if ($e.Aprob -match 'StartupApproved\\Run(32)?$') {
            foreach ($h in 'HKCU:\', 'HKLM:\') { foreach ($k in 'Run', 'Run32') { $lugares += ($h + $aprob + $k) } }
        }
        $prendida = $null
        foreach ($l in @($lugares | Select-Object -Unique)) {
            $b = Inicio-Leer $l $e.Clave
            if (($b -is [byte[]]) -and ($b.Length -gt 0)) {
                if (($b[0] -band 1) -ne 0) { $prendida = $false; break }
                $prendida = $true
            }
        }
        if ($null -ne $prendida) { $e.Activo = $prendida }
    }
    # Apps de la Store que arrancan solas (Spotify, Teams, WhatsApp...): State 2 = prendida, 1 = apagada por vos
    $base = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
    $kb = Inicio-Clave $base $false
    # Paquetes instalados: los restos de apps ya borradas quedan en SystemAppData pero no arrancan ni se ven en el Administrador de tareas
    $fams = Inicio-Clave 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Families' $false
    if ($kb) {
        foreach ($pk in @($kb.GetSubKeyNames())) {
            if ($fams) {
                $kf = $fams.OpenSubKey($pk)
                if (-not $kf) { continue }
                $hay = ($kf.SubKeyCount -gt 0); $kf.Close()
                if (-not $hay) { continue }
            }
            $kp = $kb.OpenSubKey($pk)
            if (-not $kp) { continue }
            foreach ($t in @($kp.GetSubKeyNames())) {
                $kt = $kp.OpenSubKey($t)
                if (-not $kt) { continue }
                $st = $kt.GetValue('State'); $kt.Close()
                if ($st -isnot [int]) { continue }
                $r += [pscustomobject]@{ Tipo = 'store'; Nombre = ($pk -replace '_[a-z0-9]+$', ''); Texto = ($pk + ' ' + $t); Ruta = ''; Aprob = ($base + '\' + $pk + '\' + $t); Clave = 'State'; Activo = ($st -eq 2); Dejar = $false }
            }
            $kp.Close()
        }
        $kb.Close()
    }
    if ($fams) { $fams.Close() }
    $win = [string]$env:SystemRoot
    foreach ($e in $r) {
        # Las apps propias (Brio, Pulso y cualquiera que se llame "Xuca") nunca se apagan, aunque el nombre venga pegado a otra cosa (ej. 011XucaApp)
        # La carpeta de tu usuario no cuenta: si tu usuario se llama "Xuca", "Intel", "HP"... todo lo que vive en tu carpeta quedaba protegido
        $txt = $e.Texto
        if ($env:USERPROFILE) { $txt = $txt.Replace($env:USERPROFILE, '') }
        # El icono de Seguridad de Windows (SecurityHealth) si se apaga: es solo el icono de la bandeja, el antivirus sigue
        $e.Dejar = (($txt -match $rx) -or ($e.Nombre -match '(?i)xuca|\bpulso\b|\bbrio\b') -or ($e.Ruta -match '(?i)(xuca|pulso|brio)[^\\/"]*\.(exe|lnk|bat|cmd)') -or ($win -and ($e.Ruta -like ('*' + $win + '\*')))) -and ($e.Texto -notmatch '(?i)SecurityHealth')
        $su = ($txt -match $InicioSuite)
        $e | Add-Member -NotePropertyName Suite -NotePropertyValue $su
        if ($su) { $e.Dejar = $true }
    }
    return $r
}

# Las que se apagan con la opcion (las que hoy arrancan y no son de la lista para dejar)
function Inicio-Basura { return @(Inicio-Lista | Where-Object { $_.Activo -and -not $_.Dejar }) }

# Prende o apaga una. Devuelve $true si quedo como se pidio.
function Inicio-Poner($e, [bool]$prender) {
    try {
        if ($e.Tipo -eq 'store') {
            $k = Inicio-Clave $e.Aprob $false
            if (-not $k) { return $prender }
            $k.Close()
            $k = Inicio-Clave $e.Aprob $true
            $k.SetValue('State', $(if ($prender) { 2 } else { 1 }), [Microsoft.Win32.RegistryValueKind]::DWord); $k.Close()
            return ((Inicio-Leer $e.Aprob 'State') -eq $(if ($prender) { 2 } else { 1 }))
        }
        $b = New-Object byte[] 12
        if ($prender) { $b[0] = 2 } else { $b[0] = 3; [BitConverter]::GetBytes([DateTime]::UtcNow.ToFileTimeUtc()).CopyTo($b, 4) }
        $k = Inicio-Clave $e.Aprob $true
        $k.SetValue($e.Clave, $b, [Microsoft.Win32.RegistryValueKind]::Binary); $k.Close()
        $v = Inicio-Leer $e.Aprob $e.Clave
        return (($v -is [byte[]]) -and ($v[0] -eq $b[0]))
    } catch { return $false }
}
# <<< XUCA-INICIO

# >>> XUCA-NAV (la app copia todo lo que esta entre estas dos marcas para saber que navegadores hay instalados)
# Navegadores con ajustes de Brio: mira App Paths (HKLM y HKCU) y las carpetas de instalacion, no solo el predeterminado.
function Navegadores-Instalados {
    $r = @()
    $pf = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA) | Where-Object { $_ }
    foreach ($n in @(@('edge', 'msedge.exe', 'Microsoft\Edge\Application\msedge.exe'), @('chrome', 'chrome.exe', 'Google\Chrome\Application\chrome.exe'), @('brave', 'brave.exe', 'BraveSoftware\Brave-Browser\Application\brave.exe'))) {
        $esta = $false
        foreach ($h in 'HKLM', 'HKCU') {
            try { $v = (Get-ItemProperty -LiteralPath ($h + ':\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\' + $n[1]) -ErrorAction Stop).'(default)'; if ($v -and (Test-Path -LiteralPath ([string]$v).Trim('"'))) { $esta = $true } } catch { }
        }
        if (-not $esta) { foreach ($d in $pf) { if (Test-Path -LiteralPath (Join-Path $d $n[2])) { $esta = $true } } }
        if ($esta) { $r += $n[0] }
    }
    return $r
}
# <<< XUCA-NAV


# ------------------------------------------------------------
# Las acciones (antes cada una abria su propio PowerShell desde el .bat). Devuelven un codigo:
# 0 = hecho, 1 = fallo, 2 = no aplica, 3 = instalador lanzado, 4 = cancelado, 5 = ya estaba, 6 = queda un paso para despues.
# $XDato: los valores para SPI (efectos visuales).
# ------------------------------------------------------------
# Programas instalados (nombre y version), leidos directo del registro.
# Get-ItemProperty sobre Uninstall\* se rompe entero ("La conversion especificada no es valida") si un programa dejo un valor mal guardado.
function Programas-Instalados {
    $rutas = @(@([Microsoft.Win32.Registry]::LocalMachine, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'), @([Microsoft.Win32.Registry]::LocalMachine, 'SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'), @([Microsoft.Win32.Registry]::CurrentUser, 'Software\Microsoft\Windows\CurrentVersion\Uninstall'))
    foreach ($r in $rutas) {
        $k = $null
        try { $k = $r[0].OpenSubKey($r[1]) } catch { }
        if (-not $k) { continue }
        try {
            foreach ($n in $k.GetSubKeyNames()) {
                $sk = $null
                try { $sk = $k.OpenSubKey($n) } catch { }
                if (-not $sk) { continue }
                try {
                    $nom = ''; $ver = ''
                    try { $nom = [string]$sk.GetValue('DisplayName') } catch { }
                    try { $ver = [string]$sk.GetValue('DisplayVersion') } catch { }
                    if ($nom) { [pscustomobject]@{ DisplayName = $nom; DisplayVersion = $ver } }
                } catch { } finally { $sk.Close() }
            }
        } catch { } finally { $k.Close() }
    }
}

function Debloat-Act([string]$XAct, [string]$XDato) {
    $code = 0
    # Quitar-Apps y Quitar-Contrasena anotan sus errores aca (antes tocaban el codigo de todo el script)
    $global:XMal = $false
    . {
    switch ($XAct) {

    'RP_CHECK' {
        $pol = 0
        $reg = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction SilentlyContinue
        if ($reg -and $reg.DisableSR -eq 1) { $pol = 1 }
        
        # Solo se saltea si una politica prohibe los puntos de restauracion.
        # Si la Proteccion del sistema esta apagada, RP_CREATE la enciende sola.
        if ($pol -eq 1) { $code = 5 }
    }

    'RP_OFF' {
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        $pol = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction SilentlyContinue).DisableSR
        $rp = (Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).RPSessionInterval
        $hay = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue).Count
        if (($pol -eq 1) -and ($rp -eq 0) -and ($hay -eq 0)) {
            Log 'OK' 'ya estaba: puntos de restauracion apagados y sin copias guardadas'
            $code = 5
        } else {
            try { Disable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction Stop } catch { Log 'INFO' ('Disable-ComputerRestore: ' + $_.Exception.Message) }
            & vssadmin.exe delete shadows /for=$env:SystemDrive /all /quiet | Out-Null
            Start-Sleep -Seconds 1
            $rp2 = (Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).RPSessionInterval
            $hay2 = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue).Count
            if (($rp2 -eq 0) -or ($null -eq $rp2)) { Log 'OK' 'verificado: proteccion del sistema apagada' } else { Log 'FALLO' 'la proteccion del sistema sigue encendida'; $code = 1 }
            if ($hay2 -eq 0) { Log 'OK' ('verificado: se borraron los puntos de restauracion (habia ' + $hay + ')') } else { Log 'FALLO' ('quedan ' + $hay2 + ' puntos de restauracion'); $code = 1 }
        }
    }

    'RP_ON' {
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        if ((Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).RPSessionInterval -eq 1) {
            Log 'OK' 'ya estaba: proteccion del sistema encendida'
            $code = 5
        } else {
            try { Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction Stop } catch { Log 'FALLO' ('Enable-ComputerRestore: ' + $_.Exception.Message); $code = 1 }
            if ((Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).RPSessionInterval -eq 1) { Log 'OK' ('verificado: proteccion del sistema encendida en ' + $env:SystemDrive) }
            else { Log 'FALLO' 'la proteccion del sistema no quedo encendida'; $code = 1 }
        }
    }

    'RP_CREATE' {
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        $desc = 'Antes de optimizar (script)'
        $pol = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore').DisableSR
        $hoy = $null
        try {
            $hoy = Get-ComputerRestorePoint | Where-Object { $_.Description -eq $desc } | ForEach-Object { [Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime) } | Where-Object { $_ -gt (Get-Date).AddHours(-24) } | Select-Object -First 1
        } catch { }
        if ($pol -eq 1) {
            Log 'OMITIDO' 'los puntos de restauracion estan apagados por politica (los apago este script)'
            Say '  Los puntos de restauracion estan apagados. Para usarlos, elegi R en "apagar los puntos de restauracion".' 'Yellow'
            $code = 2
        } elseif ($hoy) {
            Log 'OK' ('ya habia un punto de restauracion de las ultimas 24 horas (' + $hoy + ')')
            Say '  Ya habia un punto de restauracion de las ultimas 24 horas.' 'Yellow'
            $code = 5
        } else {
            try {
                Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction Stop
                Set-ItemProperty -Path $k -Name 'SystemRestorePointCreationFrequency' -Value 0 -Type DWord -ErrorAction Stop
                Checkpoint-Computer -Description $desc -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
            } catch {
                Log 'FALLO' ('no se pudo crear el punto de restauracion: ' + $_.Exception.Message)
                $code = 1
            }
            Remove-ItemProperty -Path $k -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue
            if ($code -eq 0) {
                $rp = @(Get-ComputerRestorePoint | Where-Object { $_.Description -eq $desc })
                if ($rp.Count -gt 0) { Log 'OK' 'punto de restauracion creado y verificado' }
                else { Log 'FALLO' 'el punto de restauracion no aparece en la lista'; $code = 1 }
            }
        }
    }

    'HIB_OFF' {
        $hibProp = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction SilentlyContinue
        $hibOn = ($null -eq $hibProp) -or ($hibProp.HibernateEnabled -ne 0)
        
        if (-not $hibOn) {
            Log 'OK' 'ya estaba: sin hibernacion'
            $code = 5
        } else {
            & powercfg /hibernate off
            if ($LASTEXITCODE -eq 0) { Log 'OK' 'powercfg /hibernate off' } else { Log 'FALLO' 'powercfg /hibernate off'; $code = 1 }
        }
    }

    'HIB_ON' {
        $hp = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction SilentlyContinue
        $hibOn = (($null -eq $hp) -or ($hp.HibernateEnabled -ne 0)) -and [IO.File]::Exists($env:SystemDrive + '\hiberfil.sys')
        if ($hibOn) {
            Log 'OK' 'ya estaba: la hibernacion estaba activada'
            $code = 5
        } else {
            & powercfg /hibernate on
            if ($LASTEXITCODE -eq 0) { Log 'OK' 'powercfg /hibernate on' } else { Log 'FALLO' 'powercfg /hibernate on'; $code = 1 }
            if ([IO.File]::Exists($env:SystemDrive + '\hiberfil.sys')) { Log 'OK' 'verificado: hiberfil.sys existe' }
            else { Log 'FALLO' 'no aparecio hiberfil.sys'; $code = 1 }
        }
    }

    'AV_ON' {
        if (Test-AvOn) {
            Log 'OK' 'ya estaba todo encendido'
            $code = 5
        } else {
            $ops = @(
                @{ N = 'proteccion en tiempo real'; S = { Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop } },
                @{ N = 'monitoreo de comportamiento'; S = { Set-MpPreference -DisableBehaviorMonitoring $false -ErrorAction Stop } },
                @{ N = 'analisis de descargas'; S = { Set-MpPreference -DisableIOAVProtection $false -ErrorAction Stop } },
                @{ N = 'analisis de scripts'; S = { Set-MpPreference -DisableScriptScanning $false -ErrorAction Stop } },
                @{ N = 'bloqueo al primer vistazo'; S = { Set-MpPreference -DisableBlockAtFirstSeen $false -ErrorAction Stop } },
                @{ N = 'proteccion en la nube'; S = { Set-MpPreference -MAPSReporting 2 -ErrorAction Stop } },
                @{ N = 'envio automatico de muestras'; S = { Set-MpPreference -SubmitSamplesConsent 1 -ErrorAction Stop } },
                @{ N = 'bloqueo de apps no deseadas'; S = { Set-MpPreference -PUAProtection Enabled -ErrorAction Stop } }
            )
            foreach ($o in $ops) {
                try { & $o.S } catch { Log 'FALLO' ($o.N + ': ' + $_.Exception.Message); $code = 1 }
            }
            Start-Service -Name WinDefend -ErrorAction SilentlyContinue
            # Defender tarda unos segundos en tomar los cambios (mas si recien se borraron las politicas que lo apagaban):
            # se espera hasta 20 segundos en vez de 2, que no alcanzaban
            $s = $null
            for ($i = 0; $i -lt 10; $i++) {
                Start-Sleep -Seconds 2
                try { $s = Get-MpComputerStatus -ErrorAction Stop } catch { $s = $null }
                if ($s -and ($s.RealTimeProtectionEnabled -eq $true) -and ($s.BehaviorMonitorEnabled -eq $true) -and ($s.IoavProtectionEnabled -eq $true) -and ($s.OnAccessProtectionEnabled -eq $true)) { break }
            }
            $vf = @(
                @{ N = 'proteccion en tiempo real'; V = ($s.RealTimeProtectionEnabled -eq $true) },
                @{ N = 'monitoreo de comportamiento'; V = ($s.BehaviorMonitorEnabled -eq $true) },
                @{ N = 'analisis de descargas'; V = ($s.IoavProtectionEnabled -eq $true) },
                @{ N = 'proteccion de acceso'; V = ($s.OnAccessProtectionEnabled -eq $true) }
            )
            $apag = @($vf | Where-Object { -not $_.V })
            foreach ($c in @($vf | Where-Object { $_.V })) { Log 'OK' ('verificado: ' + $c.N + ' encendida') }
            if ($apag.Count -gt 0) {
                $otros = @(Av-Terceros)
                $modo = $(if ($s) { [string]$s.AMRunningMode } else { '' })
                $svc = Get-Service -Name WinDefend -ErrorAction SilentlyContinue
                if (($otros.Count -gt 0) -or ($modo -match '(?i)passive|pasivo')) {
                    # Con otro antivirus activo, Windows deja Defender en pausa a proposito: la proteccion en tiempo real la da ese antivirus
                    $quien = $(if ($otros.Count -gt 0) { $otros -join ', ' } else { 'otro antivirus' })
                    Log 'OK' ('la proteccion en tiempo real la da ' + $quien + ': con otro antivirus activo, Windows deja Defender en pausa. Si lo desinstalas, Defender se prende solo')
                    if ($otros.Count -gt 0) { Say ('XMSG|Antivirus activo: ' + $quien) }
                    Say 'XMSG|Con otro antivirus activo, Windows deja Defender en pausa y te protege ese. Las politicas que apagaban Defender ya se quitaron: si desinstalas ese antivirus, Defender se prende solo.'
                } elseif ((-not $s) -or (-not $svc) -or ([string]$svc.Status -ne 'Running') -or ($modo -match '(?i)not running')) {
                    # Defender estaba apagado del todo (servicio frenado): con las politicas ya quitadas, arranca al reiniciar
                    Log 'PENDIENTE' 'Defender estaba apagado del todo: con las politicas ya quitadas, se prende al reiniciar la PC'
                    Say 'XMSG|Defender estaba apagado del todo: ya se quitaron las politicas que lo apagaban y se prende al reiniciar la PC. Si despues de reiniciar sigue apagado, toca de nuevo Restaurar el antivirus.'
                    $script:Reinicio = $true
                    $code = 6
                } else {
                    $bloq = @()
                    foreach ($n in 'DisableRealtimeMonitoring', 'DisableBehaviorMonitoring', 'DisableOnAccessProtection', 'DisableIOAVProtection') {
                        $pv = Reg-Leer 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' $n
                        if ($pv -and ([string]$pv.Valor -eq '1')) { $bloq += $n }
                    }
                    $pista = $(if ($bloq.Count -gt 0) { ' (sigue la politica ' + ($bloq -join ', ') + ': la puso tu organizacion u otro programa)' } else { ' (modo de Defender: ' + $modo + ')' })
                    foreach ($c in $apag) { Log 'FALLO' ($c.N + ' no se encendio' + $pista) }
                    Say 'XMSG|Defender no se dejo prender del todo. Abri Seguridad de Windows > Proteccion antivirus y contra amenazas y prendelo desde ahi; si dice que lo administra tu organizacion u otro programa, ese lo tiene apagado.'
                    $script:FalloAnotado = $true
                    $code = 1
                }
            }
        }
    }

    'BL_OFF' {
        # Rapido: se pregunta directo a Windows (WMI) si algun disco esta cifrado. Cargar el modulo de BitLocker
        # tarda varios segundos y casi siempre no hace falta (BitLocker ya apagado).
        $cifrados = -1
        try {
            $ev = @(Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -ErrorAction Stop)
            $cifrados = @($ev | Where-Object { [int](Invoke-CimMethod -InputObject $_ -MethodName GetConversionStatus -ErrorAction Stop).ConversionStatus -ne 0 }).Count
        } catch { $cifrados = -1 }
        if ($cifrados -eq 0) {
            Log 'OK' 'BitLocker ya estaba desactivado en todos los discos'
            $code = 5
        }
        elseif (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) {
            Log 'OMITIDO' 'BitLocker no esta disponible en esta edicion de Windows'
            Say '  BitLocker no esta disponible en esta edicion de Windows.' 'Yellow'
            $code = 2
        } else {
            $vols = @(Get-BitLockerVolume | Where-Object { $_.VolumeStatus -ne 'FullyDecrypted' })
            if ($vols.Count -eq 0) {
                Log 'OK' 'BitLocker ya estaba desactivado en todos los discos'
                $code = 5
            }
            # Error 0x80310029: C: no se puede descifrar mientras haya discos de datos con desbloqueo automatico.
            # Por eso se quita primero el desbloqueo automatico y se procesan los discos de datos antes que C:.
            if ($vols.Count -gt 0) {
                try { Clear-BitLockerAutoUnlock -ErrorAction Stop | Out-Null; Log 'OK' 'desbloqueo automatico de los discos de datos quitado' }
                catch { Log 'INFO' ('desbloqueo automatico: ' + $_.Exception.Message) }
            }
            $vols = @($vols | Sort-Object { if ($_.VolumeType -eq 'OperatingSystem') { 1 } else { 0 } })
            foreach ($v in $vols) {
                if ($v.VolumeStatus -eq 'DecryptionInProgress') { Log 'OK' ('verificado: ' + $v.MountPoint + ' ya se estaba descifrando'); continue }
                $hecho = $false
                for ($i = 0; ($i -lt 2) -and (-not $hecho); $i++) {
                    try { Disable-BitLocker -MountPoint $v.MountPoint -ErrorAction Stop | Out-Null; $hecho = $true }
                    catch {
                        if (($i -eq 0) -and ($_.Exception.Message -match '80310029')) {
                            foreach ($d in @(Get-BitLockerVolume | Where-Object { $_.VolumeType -ne 'OperatingSystem' })) {
                                try { Disable-BitLockerAutoUnlock -MountPoint $d.MountPoint -ErrorAction Stop | Out-Null } catch { }
                            }
                            continue
                        }
                        Log 'FALLO' ('Disable-BitLocker ' + $v.MountPoint + ': ' + $_.Exception.Message); $code = 1; break
                    }
                }
                if (-not $hecho) { continue }
                $est = (Get-BitLockerVolume -MountPoint $v.MountPoint).VolumeStatus
                if ($est -in 'DecryptionInProgress', 'FullyDecrypted') { Log 'OK' ('verificado: ' + $v.MountPoint + ' en estado ' + $est) }
                else { Log 'FALLO' ('el disco ' + $v.MountPoint + ' quedo en estado ' + $est); $code = 1 }
            }
        }
    }

    'LOCALPW_OFF' {
        Cargar-Lg
        $name = $env:USERNAME
        $ro = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
        $lu = Get-LocalUser -Name $name -ErrorAction SilentlyContinue
        if (-not $lu) {
            Log 'FALLO' ('no se encontro la cuenta local ' + $name)
            Say '  Tu cuenta es de una escuela, un trabajo o un dominio: esa no puede entrar sin contrasena.' 'Yellow'
            Say '  En Herramientas usa "Cuenta local sin Microsoft": crea una cuenta nueva que ya entra sin contrasena.' 'Yellow'
            $code = 1
        } else {
            $src = [string]$lu.PrincipalSource
            Log 'INFO' ('la cuenta ' + $name + ' es de tipo ' + $src)
            if (($src -eq 'Local') -and (Test-Blank $name)) {
                Log 'OK' 'ya estaba: la cuenta local entra con contrasena vacia'
                Say '  Tu cuenta ya entra sin contrasena, no hace falta tocar nada.' 'Yellow'
                $code = 5
            } elseif ($src -eq 'Local') {
                Quitar-Contrasena $name
            } elseif ($src -eq 'MicrosoftAccount') {
                $linea = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $script:XCarpeta 'Debloat.ps1') + '" -Consola cta'
                if (-not (Test-Path $ro)) { New-Item -Path $ro -Force | Out-Null }
                Set-ItemProperty -Path $ro -Name 'BrioCuenta' -Value $linea
                if ((Get-ItemProperty -Path $ro).BrioCuenta -eq $linea) { Log 'OK' 'programado: se reabre solo cuando vuelvas a entrar' }
                else { Log 'FALLO' 'no se pudo programar la reapertura'; $code = 1 }
                Say ''
                Say '  Tu cuenta esta vinculada a una cuenta de Microsoft y esa no puede entrar sin'
                Say '  contrasena. Hay que pasarla a cuenta local. Se abre Configuracion > Tu informacion:'
                Say '  toca "Iniciar sesion con una cuenta local en su lugar", segui los pasos y en la'
                Say '  contrasena nueva dejala en blanco.'
                Say '  Windows cierra la sesion al terminar. Cuando vuelvas a entrar, esto se abre solo.' 'Yellow'
                Start-Process 'ms-settings:yourinfo'
                $cancelo = $false
                for ($i = 1; ($i -le 3) -and ($src -eq 'MicrosoftAccount') -and (-not $cancelo); $i++) {
                    $r = Read-Host '  Enter cuando termines (o escribi CANCELAR para dejarlo)'
                    if ($r -ceq 'CANCELAR') { $cancelo = $true; break }
                    $lu = Get-LocalUser -Name $name -ErrorAction SilentlyContinue
                    $src = [string]$lu.PrincipalSource
                }
                if ($cancelo) {
                    Remove-ItemProperty -Path $ro -Name 'BrioCuenta' -ErrorAction SilentlyContinue
                    Log 'INFO' 'el usuario cancelo el pase a cuenta local'
                    Say '  Cancelado: tu cuenta queda como estaba.' 'Yellow'
                    $code = 2
                } elseif ($src -eq 'Local') {
                    Remove-ItemProperty -Path $ro -Name 'BrioCuenta' -ErrorAction SilentlyContinue
                    Quitar-Contrasena $name
                } else {
                    Log 'INFO' 'la cuenta sigue siendo de Microsoft: queda pendiente para cuando vuelvas a entrar'
                    $code = 6
                }
            } else {
                Log 'FALLO' ('el tipo de cuenta ' + $src + ' no se puede pasar a sin contrasena con este script')
                $code = 1
            }
        }
    }

    'LOCALPW_FIN' {
        Cargar-Lg
        $name = $env:USERNAME
        Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce' -Name 'BrioCuenta' -ErrorAction SilentlyContinue
        $lu = Get-LocalUser -Name $name -ErrorAction SilentlyContinue
        if (-not $lu) {
            Log 'FALLO' ('no se encontro la cuenta local ' + $name)
            $code = 1
        } else {
            $src = [string]$lu.PrincipalSource
            Log 'INFO' ('la cuenta ' + $name + ' es de tipo ' + $src)
            if ($src -eq 'MicrosoftAccount') {
                Log 'OMITIDO' 'la cuenta sigue siendo de Microsoft'
                Say '  Tu cuenta sigue siendo de Microsoft: en la app, Herramientas, volve a usar "Entrar sin contrasena".' 'Yellow'
                $code = 2
            } elseif (($src -eq 'Local') -and (Test-Blank $name)) {
                Log 'OK' 'ya estaba: la cuenta local entra con contrasena vacia'
                Say '  Tu cuenta ya entra sin contrasena.' 'Yellow'
                $code = 5
            } elseif ($src -eq 'Local') {
                Quitar-Contrasena $name
            } else {
                Log 'FALLO' ('el tipo de cuenta ' + $src + ' no se puede pasar a sin contrasena con este script')
                $code = 1
            }
        }
    }

    'MS_ACC_REMOVE' {
        $proteger = @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
        try {
            $cu = [string](Get-CimInstance Win32_ComputerSystem).UserName
            if ($cu) { $proteger += ([Security.Principal.NTAccount]$cu).Translate([Security.Principal.SecurityIdentifier]).Value }
        } catch { }
        $miMail = ''
        foreach ($s in $proteger) {
            $ic = Get-ItemProperty -Path ('HKLM:\SOFTWARE\Microsoft\IdentityStore\Cache\' + $s + '\IdentityCache\' + $s)
            if ($ic -and $ic.UserName) { $miMail = [string]$ic.UserName }
        }
        $crl = @('HKCU:\Software\Microsoft\IdentityCRL\StoredIdentities', 'HKCU:\Software\Microsoft\IdentityCRL\UserExtendedProperties')
        $tbk = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\TokenBroker\Accounts', 'HKCU:\Software\Microsoft\TokenBroker\Accounts')
        $tbf = @(($env:LOCALAPPDATA + '\Packages\Microsoft.AAD.BrokerPlugin_cw5n1h2txyewy\AC\TokenBroker\Accounts'), ($env:LOCALAPPDATA + '\Packages\Microsoft.Windows.CloudExperienceHost_cw5n1h2txyewy\AC\TokenBroker\Accounts'))
        $rx = '[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}'

        function Get-Mails {
            $m = @()
            foreach ($rk in $crl) { if (Test-Path $rk) { $m += @(Get-ChildItem $rk | ForEach-Object { $_.PSChildName }) } }
            foreach ($rk in $tbk) {
                foreach ($k in @(Get-ChildItem $rk)) {
                    $pr = Get-ItemProperty -LiteralPath $k.PSPath
                    foreach ($v in $pr.PSObject.Properties) { if (($v.Value -is [string]) -and ($v.Value -match ('^' + $rx + '$'))) { $m += $v.Value } }
                }
            }
            foreach ($fd in $tbf) {
                foreach ($f in @(Get-ChildItem -LiteralPath $fd -File)) {
                    $b = [IO.File]::ReadAllBytes($f.FullName)
                    foreach ($txt in @([Text.Encoding]::Unicode.GetString($b), [Text.Encoding]::UTF8.GetString($b))) {
                        foreach ($mm in [regex]::Matches($txt, $rx)) { $m += $mm.Value }
                    }
                }
            }
            return @($m | Where-Object { $_ -and ($_ -like '*@*') -and ($_ -ne $miMail) } | Sort-Object -Unique)
        }

        function Borrar-Mail($mail) {
            Stop-Process -Name 'Microsoft.AAD.BrokerPlugin' -Force
            foreach ($rk in $crl) { Remove-Item -LiteralPath ($rk + '\' + $mail) -Recurse -Force }
            foreach ($rk in $tbk) {
                foreach ($k in @(Get-ChildItem $rk)) {
                    $pr = Get-ItemProperty -LiteralPath $k.PSPath
                    $esta = $false
                    foreach ($v in $pr.PSObject.Properties) { if (($v.Value -is [string]) -and ($v.Value -eq $mail)) { $esta = $true } }
                    if ($esta) { Remove-Item -LiteralPath $k.PSPath -Recurse -Force }
                }
            }
            foreach ($fd in $tbf) {
                foreach ($f in @(Get-ChildItem -LiteralPath $fd -File)) {
                    $b = [IO.File]::ReadAllBytes($f.FullName)
                    $hit = ([Text.Encoding]::Unicode.GetString($b).IndexOf($mail, [StringComparison]::OrdinalIgnoreCase) -ge 0) -or ([Text.Encoding]::UTF8.GetString($b).IndexOf($mail, [StringComparison]::OrdinalIgnoreCase) -ge 0)
                    if ($hit) { Remove-Item -LiteralPath $f.FullName -Force }
                }
            }
        }

        function Borrar-Perfil($sid) {
            $p = Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $sid } | Select-Object -First 1
            if (-not $p) { return $true }
            $lp = [string]$p.LocalPath
            try { Remove-CimInstance -InputObject $p -ErrorAction Stop } catch { Log 'INFO' ('no se pudo borrar el perfil: ' + $_.Exception.Message) }
            $quedaReg = [bool](Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $sid })
            $quedaDir = ($lp -and (Test-Path -LiteralPath $lp))
            return (-not ($quedaReg -or $quedaDir))
        }

        # Las carpetas de usuario de personas (sin las de servicios como SQL o IIS). S-1-12-1 = cuenta de escuela o trabajo
        function Get-Perfiles { return @(Get-CimInstance Win32_UserProfile | Where-Object { (-not $_.Special) -and ($_.SID -match '^S-1-(5-21|12-1)-') }) }
        function Al-Reiniciar($it, [bool]$con) {
            if (-not (Borrar-AlArrancar $it.S $con)) { Say ('  No se pudo borrar ' + $it.N + '. El detalle esta en el log.') 'Red'; return $false }
            Log 'OK' ('programado para el proximo arranque: borrar la cuenta ' + $it.N + $(if ($con) { ' con su carpeta' } else { '' }))
            Say ('  Listo: ' + $it.N + ' se borra sola la proxima vez que prendas la PC, antes de que entre nadie. Reinicia para terminar.') 'Green'
            return $true
        }

        $hecho = 0
        $fallo = 0
        $vistas = 0
        $ocultar = @()
        $seguir = $true
        while ($seguir) {
            $items = @()
            $locales = @(Get-LocalUser | ForEach-Object { $_.SID.Value })
            foreach ($u in @(Get-LocalUser | Where-Object { ($_.SID.Value -notmatch '-(500|501|503|504)$') -and ($proteger -notcontains $_.SID.Value) -and ($ocultar -notcontains $_.SID.Value) })) {
                $items += [pscustomobject]@{ T = 'USER'; N = [string]$u.Name; S = $u.SID.Value; I = ('cuenta de Windows [' + $u.PrincipalSource + ']'); Ab = $false }
            }
            $perf = @(Get-Perfiles)
            foreach ($x in $items) { $x.Ab = (@($perf | Where-Object { ($_.SID -eq $x.S) -and $_.Loaded }).Count -gt 0) }
            foreach ($p in @($perf | Where-Object { ($proteger -notcontains $_.SID) -and ($locales -notcontains $_.SID) -and ($ocultar -notcontains $_.SID) })) {
                $items += [pscustomobject]@{ T = 'PERFIL'; N = (Split-Path -Leaf ([string]$p.LocalPath)); S = [string]$p.SID; I = $(if ($p.SID -like 'S-1-12-1-*') { 'cuenta de escuela o trabajo, con su carpeta' } else { 'cuenta de dominio, o carpeta de un usuario ya borrado' }); Ab = [bool]$p.Loaded }
            }
            foreach ($m in @(Get-Mails)) {
                if ($ocultar -notcontains $m) { $items += [pscustomobject]@{ T = 'MAIL'; N = [string]$m; S = ''; I = 'cuenta de Microsoft vinculada a Configuracion y apps'; Ab = $false } }
            }
            # La que estas usando: Windows no la puede borrar con la sesion abierta, asi que se borra al prender la PC
            $sidYo = $proteger[-1]
            if ($ocultar -notcontains $sidYo) {
                $nomYo = $sidYo; try { $nomYo = ([Security.Principal.SecurityIdentifier]$sidYo).Translate([Security.Principal.NTAccount]).Value.Split('\')[-1] } catch { }
                $items += [pscustomobject]@{ T = 'YO'; N = [string]$nomYo; S = $sidYo; I = 'LA CUENTA QUE ESTAS USANDO AHORA (se borra al reiniciar)'; Ab = $true }
            }

            if ($items.Count -eq 0) {
                $seguir = $false
            } else {
                $vistas++
                Say ''
                Say '  Cuentas que se pueden borrar (si ves tu propio correo, no lo elijas):'
                for ($i = 0; $i -lt $items.Count; $i++) { Say ('   ' + ($i + 1) + ') ' + $items[$i].N + '  -  ' + $items[$i].I + $(if ($items[$i].Ab -and ($items[$i].T -ne 'YO')) { ' (tiene la sesion abierta)' } else { '' })) }
                $n = ([string](Read-Host '  Escribi el numero de la cuenta a borrar (Enter = terminar)')).Trim()
                if (-not $n) {
                    $seguir = $false
                } elseif (($n -notmatch '^\d+$') -or ([int]$n -lt 1) -or ([int]$n -gt $items.Count)) {
                    Say '  Numero invalido.' 'Yellow'
                } else {
                    $it = $items[[int]$n - 1]
                    if ($it.T -eq 'YO') {
                        $quien = @(Otros-Admin @($sidYo))
                        if ($quien.Count -eq 0) {
                            Say '  No se puede: es la unica cuenta de administrador que ya se uso en esta PC, y te quedarias sin poder entrar.' 'Red'
                            Say '  Crea otra en Herramientas ("Cuenta local sin Microsoft"), entra una vez con ella y volve a probar.' 'Yellow'
                            Log 'OMITIDO' 'no se borra la cuenta en uso: no hay otra de administrador que ya haya entrado'
                            $ocultar += $it.S; continue
                        }
                        Say ('  Despues de reiniciar vas a entrar con: ' + ($quien -join ', ') + '. Fijate que sepas su contrasena (si tiene).') 'Yellow'
                    }
                    if ($it.T -eq 'PERFIL') { Say '  OJO: se borra tambien su carpeta, con todos sus archivos (Escritorio, Documentos, Descargas).' 'Yellow' }
                    $c = Read-Host ('  Escribi SI para borrar ' + $it.N + ' (cualquier otra cosa cancela)')
                    if (-not (Dijo-Si $c)) {
                        Log 'INFO' ('borrado cancelado: ' + $it.N)
                        $ocultar += $(if ($it.T -eq 'MAIL') { $it.N } else { $it.S })
                    } elseif (($it.T -eq 'YO') -or (($it.T -eq 'PERFIL') -and $it.Ab)) {
                        # Con la sesion abierta Windows no deja: se hace en el proximo arranque. Una cuenta de escuela es su carpeta: va siempre
                        $con = ($it.T -eq 'PERFIL') -or ($it.S -like 'S-1-12-1-*')
                        if ($con -and ($it.T -eq 'YO')) { Say '  OJO: se borra tambien tu carpeta, con todos tus archivos (Escritorio, Documentos, Descargas).' 'Yellow'; $con = Dijo-Si (Read-Host '  Ya copiaste lo que querias guardar? Escribi SI (Enter = cancelar)'); if (-not $con) { Log 'INFO' ('borrado cancelado: ' + $it.N); $ocultar += $it.S; continue } }
                        elseif ($it.T -eq 'YO') { $con = Dijo-Si (Read-Host '  Borrar tambien tu carpeta de usuario con todos tus archivos? Escribi SI (Enter = conservarla)') }
                        if (Al-Reiniciar $it $con) { $hecho++ } else { $fallo++ }
                        $ocultar += $it.S
                    } elseif ($it.T -eq 'USER') {
                        $conArch = Read-Host '  Borrar tambien su carpeta de usuario con todos sus archivos? Escribi SI (Enter = conservarla)'
                        $err = ''
                        try { Remove-LocalUser -SID ([Security.Principal.SecurityIdentifier]$it.S) -ErrorAction Stop } catch { $err = $_.Exception.Message }
                        if (Get-LocalUser | Where-Object { $_.SID.Value -eq $it.S }) { & net user $it.N /delete 2>&1 | Out-Null }
                        if (Get-LocalUser | Where-Object { $_.SID.Value -eq $it.S }) {
                            Log 'INFO' ('la cuenta ' + $it.N + ' no se pudo borrar ahora. ' + $err)
                            if (Al-Reiniciar $it (Dijo-Si $conArch)) { $hecho++ } else { $fallo++ }
                            $ocultar += $it.S
                        } else {
                            Log 'OK' ('verificado: cuenta borrada ' + $it.N)
                            Say ('  Cuenta borrada: ' + $it.N) 'Green'
                            $hecho++
                            if (Dijo-Si $conArch) {
                                if (Borrar-Perfil $it.S) { Log 'OK' ('verificado: carpeta de usuario borrada de ' + $it.N) }
                                elseif (-not (Al-Reiniciar $it $true)) { $fallo++ }
                            }
                            $ocultar += $it.S
                        }
                    } elseif ($it.T -eq 'PERFIL') {
                        if (Borrar-Perfil $it.S) { Log 'OK' ('verificado: perfil borrado ' + $it.N); Say ('  Perfil borrado: ' + $it.N) 'Green'; $hecho++ }
                        else { if (Al-Reiniciar $it $true) { $hecho++ } else { $fallo++ }; $ocultar += $it.S }
                    } else {
                        Borrar-Mail $it.N
                        if (@(Get-Mails) -contains $it.N) {
                            Log 'INFO' ('la cuenta ' + $it.N + ' sigue en el sistema tras el borrado puntual')
                            Say '  No se pudo sacar solo esa cuenta. Se puede limpiar TODO el cache de cuentas de Microsoft de este usuario:' 'Yellow'
                            Say '  se cierra la sesion en apps como Teams, Office, Xbox y la Microsoft Store, y la tuya se vuelve a pedir una vez.' 'Yellow'
                            Say '  Despues entra de nuevo en la app de Xbox y en la Store, o Game Pass y Minecraft no van a abrir.' 'Yellow'
                            $t = Read-Host '  Escribi SI para limpiar todo el cache de cuentas (Enter = no)'
                            if (Dijo-Si $t) {
                                Stop-Process -Name 'Microsoft.AAD.BrokerPlugin' -Force
                                foreach ($fd in $tbf) { Get-ChildItem -LiteralPath $fd -File | Remove-Item -Force }
                                foreach ($rk in $tbk) { Get-ChildItem $rk | Remove-Item -Recurse -Force }
                                foreach ($rk in $crl) { Get-ChildItem $rk | Where-Object { $_.PSChildName -ne $miMail } | Remove-Item -Recurse -Force }
                                Get-ChildItem -LiteralPath ($env:LOCALAPPDATA + '\Microsoft\TokenBroker\Cache') -File | Remove-Item -Force
                            }
                        }
                        if (@(Get-Mails) -contains $it.N) {
                            Log 'FALLO' ('la cuenta de Microsoft ' + $it.N + ' sigue vinculada')
                            Say '  Sigue vinculada. Reinicia la PC y corre esta opcion de nuevo.' 'Red'
                            $fallo++
                            $ocultar += $it.N
                        } else {
                            Log 'OK' ('verificado: cuenta de Microsoft desvinculada ' + $it.N)
                            Say ('  Cuenta de Microsoft quitada: ' + $it.N) 'Green'
                            $hecho++
                        }
                    }
                }
            }
        }
        if ($fallo -gt 0) { $code = 1 }
        elseif ($hecho -gt 0) { $code = 0 }
        elseif ($vistas -eq 0) { $code = 5 }
        else { $code = 2 }
    }

    'RECALL_OFF' {
        $feats = Get-FeatMap
        if (-not $feats.ContainsKey('Recall')) {
            Log 'OMITIDO' 'la caracteristica Recall no existe en esta PC (no es Copilot+)'
            $code = 2
        } elseif ([string]$feats['Recall'] -like 'Disable*') {
            Log 'OK' 'ya estaba: Recall desactivado'
            $code = 5
        } else {
            try { Disable-WindowsOptionalFeature -Online -FeatureName Recall -NoRestart -ErrorAction Stop | Out-Null; Log 'OK' 'caracteristica Recall desactivada' }
            catch { Log 'FALLO' ('Recall: ' + $_.Exception.Message); $code = 1 }
        }
    }

    'RECALL_ON' {
        $feats = Get-FeatMap
        if (-not $feats.ContainsKey('Recall')) {
            Log 'OMITIDO' 'la caracteristica Recall no existe en esta PC (no es Copilot+)'
            $code = 2
        } elseif ([string]$feats['Recall'] -like 'Enable*') {
            Log 'OK' 'ya estaba: Recall activado'
            $code = 5
        } else {
            try { Enable-WindowsOptionalFeature -Online -FeatureName Recall -NoRestart -ErrorAction Stop | Out-Null; Log 'OK' 'caracteristica Recall activada' }
            catch { Log 'FALLO' ('Recall: ' + $_.Exception.Message); $code = 1 }
        }
    }

    'SND_OFF' {
        $raiz = 'HKCU:\AppEvents\Schemes'
        $dejar = @('DeviceConnect', 'DeviceDisconnect')
        $eventos = @(Get-ChildItem -LiteralPath ($raiz + '\Apps') -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -eq '.Current' })
        $quitar = @($eventos | Where-Object { ($dejar -notcontains (($_.PSPath -split '\\')[-2])) -and (([string]$_.GetValue('')) -ne '') })
        $poner = @()
        foreach ($k in $eventos) {
            if (($dejar -contains (($k.PSPath -split '\\')[-2])) -and (([string]$k.GetValue('')) -eq '')) {
                $def = Get-Item -LiteralPath ($k.PSPath -replace '\\\.Current$', '\.Default') -ErrorAction SilentlyContinue
                if ($def -and (([string]$def.GetValue('')) -ne '')) {
                    $poner += [pscustomobject]@{ Clave = $k; Valor = [string]$def.GetValue('', '', 'DoNotExpandEnvironmentNames') }
                }
            }
        }
        $esquema = [string](Get-Item -LiteralPath $raiz).GetValue('')
        if ($eventos.Count -eq 0) {
            Log 'OMITIDO' 'no se encontraron eventos de sonido en el registro'
            $code = 2
        } elseif ($quitar.Count -eq 0 -and $poner.Count -eq 0 -and $esquema -eq '.None') {
            Log 'OK' 'ya estaban silenciados todos los sonidos menos conectar y desconectar dispositivos'
            $code = 5
        } else {
            foreach ($k in $quitar) { Set-ItemProperty -LiteralPath $k.PSPath -Name '(default)' -Value '' -ErrorAction SilentlyContinue }
            foreach ($c in $poner) { Set-ItemProperty -LiteralPath $c.Clave.PSPath -Name '(default)' -Value $c.Valor -Type ExpandString -ErrorAction SilentlyContinue }
            Set-ItemProperty -LiteralPath $raiz -Name '(default)' -Value '.None' -ErrorAction SilentlyContinue
            $quedan = @(Get-ChildItem -LiteralPath ($raiz + '\Apps') -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -eq '.Current' -and ($dejar -notcontains (($_.PSPath -split '\\')[-2])) -and (([string]$_.GetValue('')) -ne '') })
            $faltan = 0
            foreach ($c in $poner) {
                $ahora = Get-Item -LiteralPath $c.Clave.PSPath -ErrorAction SilentlyContinue
                if (-not $ahora -or (([string]$ahora.GetValue('')) -eq '')) { $faltan++ }
            }
            $esquema2 = [string](Get-Item -LiteralPath $raiz).GetValue('')
            if ($quedan.Count -eq 0 -and $faltan -eq 0 -and $esquema2 -eq '.None') {
                Log 'OK' ('verificado: ' + $quitar.Count + ' sonidos silenciados, quedan solo conectar y desconectar dispositivos')
            } else {
                Log 'FALLO' ('quedan ' + $quedan.Count + ' sonidos activos de mas y ' + $faltan + ' de dispositivos sin sonido, o la combinacion no cambio')
                $code = 1
            }
        }
    }

    'SND_ON' {
        $raiz = 'HKCU:\AppEvents\Schemes'
        $eventos = @(Get-ChildItem -LiteralPath ($raiz + '\Apps') -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -eq '.Current' })
        $esquema = [string](Get-Item -LiteralPath $raiz).GetValue('')
        $cambiar = @()
        foreach ($k in $eventos) {
            $def = Get-Item -LiteralPath ($k.PSPath -replace '\\\.Current$', '\.Default') -ErrorAction SilentlyContinue
            $val = ''
            if ($def) { $val = [string]$def.GetValue('', '', 'DoNotExpandEnvironmentNames') }
            $act = [string]$k.GetValue('', '', 'DoNotExpandEnvironmentNames')
            if ($act -ne $val) { $cambiar += [pscustomobject]@{ Clave = $k; Valor = $val } }
        }
        if ($eventos.Count -eq 0) {
            Log 'OMITIDO' 'no se encontraron eventos de sonido en el registro'
            $code = 2
        } elseif ($cambiar.Count -eq 0 -and $esquema -eq '.Default') {
            Log 'OK' 'ya estaba la combinacion Predeterminado de Windows'
            $code = 5
        } else {
            foreach ($c in $cambiar) { Set-ItemProperty -LiteralPath $c.Clave.PSPath -Name '(default)' -Value $c.Valor -Type ExpandString -ErrorAction SilentlyContinue }
            Set-ItemProperty -LiteralPath $raiz -Name '(default)' -Value '.Default' -ErrorAction SilentlyContinue
            $mal = 0
            foreach ($c in $cambiar) {
                $ahora = Get-Item -LiteralPath $c.Clave.PSPath -ErrorAction SilentlyContinue
                if (-not $ahora -or ([string]$ahora.GetValue('', '', 'DoNotExpandEnvironmentNames')) -ne $c.Valor) { $mal++ }
            }
            $esquema2 = [string](Get-Item -LiteralPath $raiz).GetValue('')
            if ($mal -eq 0 -and $esquema2 -eq '.Default') {
                Log 'OK' ('verificado: combinacion Predeterminado de Windows restaurada, ' + $cambiar.Count + ' sonidos devueltos')
            } else {
                Log 'FALLO' ('no se pudieron restaurar ' + $mal + ' sonidos o la combinacion no cambio')
                $code = 1
            }
        }
    }

    'EXPLORER_RESTART' {
        # Reinicia la barra de tareas para que tome el cambio. Windows la vuelve a abrir solo (sin permisos de administrador).
        Say '  Reiniciando la barra de tareas para que tome el cambio...'
        Get-Process -Name explorer -ErrorAction SilentlyContinue | Stop-Process -Force
        $vuelve = $false
        for ($i = 0; $i -lt 80; $i++) {
            Start-Sleep -Milliseconds 100
            if (Get-Process -Name explorer -ErrorAction SilentlyContinue) { $vuelve = $true; break }
        }
        if (-not $vuelve) { Start-Process -FilePath 'explorer.exe' }
        Log 'INFO' 'se reinicio el Explorador para aplicar el cambio'
    }

    'WIDGETS_OFF' {
        Quitar-Apps @('MicrosoftWindows.Client.WebExperience')
        if ($global:tocadas -eq 0) { $code = 5 }
    }

    'WIDGETS_ON' {
        if (@(Get-AppxPackage -AllUsers -Name 'MicrosoftWindows.Client.WebExperience').Count -gt 0) {
            Log 'OK' 'ya estaba: el paquete de Widgets esta instalado'
            $code = 5
        } else {
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                Say '  Instalando el paquete de Widgets con winget...'
                & winget install --id 9MSSGKG348SP --source msstore --accept-package-agreements --accept-source-agreements | Out-Null
                Log 'INFO' ('winget install Widgets termino con codigo ' + $LASTEXITCODE)
            } else {
                Log 'FALLO' 'winget no esta disponible en esta PC'
            }
            if (@(Get-AppxPackage -AllUsers -Name 'MicrosoftWindows.Client.WebExperience').Count -gt 0) { Log 'OK' 'verificado: el paquete de Widgets esta instalado' }
            else { Log 'FALLO' 'el paquete de Widgets no quedo instalado, buscalo en la Microsoft Store'; $code = 1 }
        }
    }

    'INICIO_OFF' {
        # Submenu "Limpiar arranque": las entradas que elegiste (Aprob + '>' + Clave). Sin submenu, las basura de siempre.
        # XINI_EXTRA (perfiles de rendimiento): ademas apaga estas aunque esten en la lista para dejar (ej. el icono de Defender).
        $selIni = Elegidos 'ini'
        $extra = [string]$env:XINI_EXTRA
        $lista = $(if ($null -ne $selIni) { @(Inicio-Lista | Where-Object { $_.Activo -and (-not $_.Suite) -and ($selIni -contains ($_.Aprob + '>' + $_.Clave)) }) } else { @(Inicio-Basura) })
        if ($extra) { $lista = @(@($lista) + @(Inicio-Lista | Where-Object { $_.Activo -and $_.Dejar -and ($_.Texto -match $extra) })) }
        if ($lista.Count -eq 0) {
            Log 'OK' 'ya estaba: no hay apps basura que arranquen solas'
            $code = 5
        } else {
            $d = Split-Path -Parent $InicioArchivo
            if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
            foreach ($e in $lista) {
                if (Inicio-Poner $e $false) {
                    # Se anota para que R vuelva a prender solo lo que apago esta opcion
                    Add-Content -LiteralPath $InicioArchivo -Value (($e.Tipo, $e.Aprob, $e.Clave, $e.Nombre) -join "`t")
                    Log 'OK' ('ya no arranca solo: ' + $e.Nombre)
                    Say ('  Apagado al inicio: ' + $e.Nombre)
                } else {
                    Log 'FALLO' ('no se pudo apagar al inicio: ' + $e.Nombre); $code = 1
                }
            }
            foreach ($e in @(Inicio-Lista | Where-Object { $_.Activo -and $_.Dejar })) { Log 'INFO' ('se deja como esta: ' + $e.Nombre) }
        }
    }

    'INICIO_ON' {
        $l = @()
        if (Test-Path -LiteralPath $InicioArchivo) { $l = @(Get-Content -LiteralPath $InicioArchivo | Where-Object { $_ }) }
        if ($l.Count -eq 0) {
            Log 'OK' 'ya estaba: no hay apps de inicio apagadas por esta opcion'
            $code = 5
        } else {
            $quedan = @()
            foreach ($x in $l) {
                $c = $x -split "`t"
                if ($c.Count -lt 4) { continue }
                $e = [pscustomobject]@{ Tipo = $c[0]; Aprob = $c[1]; Clave = $c[2]; Nombre = $c[3] }
                if (Inicio-Poner $e $true) { Log 'OK' ('vuelve a arrancar solo: ' + $e.Nombre); Say ('  Prendido al inicio: ' + $e.Nombre) }
                else { Log 'FALLO' ('no se pudo prender al inicio: ' + $e.Nombre); $quedan += $x; $code = 1 }
            }
            if ($quedan.Count -gt 0) { Set-Content -LiteralPath $InicioArchivo -Value $quedan } else { Remove-Item -LiteralPath $InicioArchivo -Force -ErrorAction SilentlyContinue }
        }
    }

    'DEBLOAT' {
        # Lo elegido en el submenu "Apps del Sistema" (sin submenu: OneDrive y las apps basura, como siempre)
        $selDb = Elegidos 'db'
        # Lo que la persona dijo que usa al aplicar un perfil (XKEEP_db): no se borra
        $keepDb = @(([string]$env:XKEEP_db) -split "`t" | Where-Object { $_ })
        $quiereOd = (($null -eq $selDb) -or ($selDb -contains 'OneDrive')) -and ($keepDb -notcontains 'OneDrive')
        Stop-Process -Name "ms-teams", "msteams", "Teams" -Force -ErrorAction SilentlyContinue
        if ($quiereOd) { Stop-Process -Name 'OneDrive' -Force -ErrorAction SilentlyContinue }
        Esperar-Cierre 'OneDrive', 'ms-teams', 'msteams' 2000
        # El programa es OneDrive.exe. OneDrive.App.exe (la ventana nueva de OneDrive) a veces queda despues de desinstalarlo:
        # cuenta para saber si OneDrive estuvo (y revisar antes tus carpetas), pero no para decir que "sigue instalado";
        # se borra con los restos.
        $odProg = @(($env:LOCALAPPDATA + '\Microsoft\OneDrive\OneDrive.exe'), ($env:ProgramFiles + '\Microsoft OneDrive\OneDrive.exe'), (${env:ProgramFiles(x86)} + '\Microsoft OneDrive\OneDrive.exe'))
        $odExes = @($odProg) + @(($env:LOCALAPPDATA + '\Microsoft\OneDrive\OneDrive.App.exe'))
        $odHabia = $quiereOd -and (@($odExes | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0)
        # Cierra todo lo que corre desde las carpetas de OneDrive (OneDrive, OneDrive.App, el actualizador...): si alguno
        # queda abierto, el desinstalador no puede borrar sus archivos
        $pararOd = {
            $rz = @(($env:LOCALAPPDATA + '\Microsoft\OneDrive'), ($env:ProgramFiles + '\Microsoft OneDrive'), (${env:ProgramFiles(x86)} + '\Microsoft OneDrive'))
            $vivos = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
                    $pp = $null; try { $pp = [string]$_.Path } catch { }
                    ($_.ProcessName -in 'OneDrive', 'OneDrive.App') -or ($pp -and (@($rz | Where-Object { $pp.StartsWith($_ + '\', [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0))
                })
            if ($vivos.Count -gt 0) {
                $nom = @($vivos | ForEach-Object { $_.ProcessName } | Select-Object -Unique)
                foreach ($pv in $vivos) { try { Stop-Process -Id $pv.Id -Force -ErrorAction Stop } catch { } }
                Esperar-Cierre $nom 3000
                Log 'INFO' ('procesos de OneDrive cerrados: ' + ($nom -join ', '))
            }
        }
        # Si Escritorio/Documentos/Imagenes viven en OneDrive o hay archivos solo en la nube, no se desinstala ni se limpia nada (se perderia el acceso)
        $odProtege = ''; $odRedirigidas = $false
        # Las carpetas raiz se anotan antes de desinstalar (despues ya no queda en el registro cual era)
        $odRaices = @(); if ($quiereOd) { $odRaices = @(Od-Raices $env:USERPROFILE) }
        $odUsf = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; $odSf = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders'
        if ($quiereOd) {
            try {
                $usf = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction SilentlyContinue
                foreach ($n in 'Desktop', 'Personal', 'My Pictures') { if ([string]$usf.$n -match 'OneDrive') { $odProtege = 'tus carpetas (Escritorio, Documentos o Imagenes) estan guardadas en OneDrive'; $odRedirigidas = $true } }
                # Si el usuario lo confirmo en la app (ODMOVER=1), las carpetas vuelven a su lugar normal con todo su contenido; si algo falla no se mueve nada o se deja como estaba
                if ($odRedirigidas -and ($env:ODMOVER -eq '1')) {
                    $uk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; $sk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders'
                    Say '  Moviendo tus carpetas de OneDrive a su lugar normal (esto puede tardar)...' 'Cyan'
                    $mv = Od-Proceso $uk $sk $env:USERPROFILE $env:OneDrive
                    foreach ($m in @($mv.Movidas)) { Say ('  Movida: ' + $m.Carpeta + ' (' + $m.Archivos + ' archivos, ' + [math]::Round($m.Bytes / 1GB, 2) + ' GB) -> ' + $m.Destino) 'Green'; Log 'OK' ('verificado: ' + $m.Carpeta + ' movida a ' + $m.Destino + ' (' + $m.Archivos + ' archivos)') }
                    foreach ($f in @($mv.Fallos)) { Say ('  No se movio: ' + $f) 'Yellow'; Log 'FALLO' ('mover carpetas de OneDrive: ' + $f) }
                    if ($mv.Movidas.Count -gt 0) {
                        Od-Avisar-Shell
                        if ($env:XR_XRES -eq '1') { Say 'XRES|aviso|Se movieron de OneDrive a su lugar normal las carpetas de Windows que estaban adentro (Escritorio, Documentos, etc.). Las rutas cambiaron (por ejemplo C:\Users\<usuario>\Documents en vez de ...\OneDrive\Documents): reabri los programas y revisa repos git, proyectos, accesos directos y saves de juegos que apuntaban a la ruta vieja.' }
                    }
                    if (($mv.Fallos.Count -gt 0) -and ($env:XR_XRES -eq '1')) {
                        if (@($mv.Causas) -contains 'nube') { Say 'XRES|aviso|No se movieron tus carpetas de OneDrive porque hay archivos que solo estan en la nube (no estan en tu PC). En OneDrive hace clic derecho en la carpeta > Mantener siempre en este dispositivo, espera a que termine de sincronizar y volve a elegir OneDrive. OneDrive queda instalado.' }
                        if (@($mv.Causas) -contains 'enlaces') { Say 'XRES|aviso|No se movieron tus carpetas de OneDrive porque hay enlaces reales (junction o acceso simbolico) adentro: moverlos podria tocar archivos de otro lugar. OneDrive queda instalado; el detalle esta en el log.' }
                        if (@($mv.Causas) -contains 'uso') { Say 'XRES|aviso|No se movieron tus carpetas de OneDrive porque hay archivos abiertos por otros programas. Cerra editores, terminales, Claude Code, git y juegos que usen esas carpetas y volve a elegir OneDrive. OneDrive queda instalado.' }
                        if (@($mv.Causas) -contains 'espacio') { Say 'XRES|aviso|No se movieron tus carpetas de OneDrive porque no hay espacio libre suficiente en el disco de destino. Libera espacio y volve a elegir OneDrive. OneDrive queda instalado.' }
                        if (@($mv.Causas) -contains 'larga') { Say 'XRES|aviso|No se movieron tus carpetas de OneDrive porque hay archivos con rutas demasiado largas. Acortales el nombre o la ruta y volve a elegir OneDrive. OneDrive queda instalado.' }
                        if (@($mv.Causas) -contains 'otro') { Say 'XRES|aviso|No se movieron todas las carpetas de OneDrive: OneDrive queda instalado y lo que no se movio sigue como estaba. El detalle esta en el log.' }
                    }
                    $odProtege = ''; $odRedirigidas = $false
                    $usf = Get-ItemProperty -Path $uk -ErrorAction SilentlyContinue
                    foreach ($n in 'Desktop', 'Personal', 'My Pictures', 'My Music', 'My Video', '{374DE290-123F-4565-9164-39C4925E467B}') { if ([string]$usf.$n -match 'OneDrive') { $odProtege = 'tus carpetas (Escritorio, Documentos o Imagenes) siguen guardadas en OneDrive (no se pudieron mover: mira los FALLO de arriba)'; $odRedirigidas = $true } }
                }
                if ($odHabia -and (-not $odProtege) -and $env:OneDrive -and (Test-Path -LiteralPath $env:OneDrive)) {
                    $nube = Get-ChildItem -LiteralPath $env:OneDrive -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { ([int]$_.Attributes -band 0x440000) -ne 0 } | Select-Object -First 1 | Select-Object -First 1
                    if ($nube) {
                        $odProtege = 'hay archivos que estan solo en la nube'
                        Say '  OneDrive NO se toca: hay archivos que estan solo en la nube (no en tu PC).' 'Yellow'
                        if ($env:XR_XRES -eq '1') { Say 'XRES|aviso|OneDrive no se toco porque hay archivos que solo estan en la nube (no estan en tu PC) y los perderias de vista. En OneDrive hace clic derecho en la carpeta > Mantener siempre en este dispositivo, espera a que termine de sincronizar y volve a elegir OneDrive en Apps del Sistema.' }
                    }
                }
            } catch { }
        }
        if (-not $quiereOd) {
            Log 'INFO' 'OneDrive se deja: no esta entre lo elegido (si ya estaba quitado, la lista no lo ofrece)'
        } elseif ($odProtege) {
            Log 'OMITIDO' ('OneDrive no se desinstalo ni se limpio: ' + $odProtege)
            if ($odRedirigidas) {
                Say '  OneDrive NO se toca: tus carpetas Escritorio, Documentos o Imagenes estan guardadas dentro de OneDrive.' 'Yellow'
                Say '  Para que Brio las mueva por vos, elegi OneDrive otra vez en Apps del Sistema y confirma el movimiento. O hacelo a mano: clic derecho en la carpeta (por ejemplo Documentos) > Propiedades > Ubicacion > Restaurar valores predeterminados > Mover.' 'Yellow'
                if ($env:XR_XRES -eq '1') { Say 'XRES|aviso|OneDrive no se toco porque tus carpetas Escritorio, Documentos o Imagenes estan guardadas dentro de OneDrive. Para quitarlo, elegi OneDrive otra vez en Apps del Sistema y confirma que Brio las mueva, o hacelo a mano: clic derecho en la carpeta (por ejemplo Documentos) > Propiedades > Ubicacion > Restaurar valores predeterminados > Mover. Despues volve a elegir OneDrive en Apps del Sistema.' }
            }
        } elseif (-not $odHabia) {
            Log 'INFO' 'OneDrive ya no esta instalado: se revisan sus restos'
        } else {
            # Desinstaladores, del mas exacto al mas general:
            #   1) el que anoto el propio OneDrive (es el de su version y trae /allusers si esta instalado para todos)
            #   2) el OneDriveSetup.exe que viene dentro de su carpeta (en Program Files va con /allusers)
            #   3) el de Windows (System32 y SysWOW64). Es una version vieja: si OneDrive esta en Program Files (para todos
            #      los usuarios, como viene en muchas PCs nuevas) solo lo saca con /allusers. Antes se probaba este primero y
            #      sin /allusers, por eso a veces "OneDrive sigue instalado".
            $setups = New-Object System.Collections.Generic.List[object]
            $vistosOd = @{}
            $sumarOd = { param($exe, $args0) if ($exe -and (Test-Path -LiteralPath $exe) -and (-not $vistosOd.ContainsKey(($exe + '|' + $args0).ToLower()))) { $vistosOd[($exe + '|' + $args0).ToLower()] = $true; $setups.Add(@($exe, $args0)) } }
            foreach ($uk in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe') {
                $us = [string](Get-ItemProperty -Path $uk -ErrorAction SilentlyContinue).UninstallString
                if ($us -match '^\s*"?([^"]*OneDriveSetup\.exe)"?\s*(.*)$') { & $sumarOd $Matches[1] $(if ($Matches[2].Trim()) { $Matches[2].Trim() } else { '/uninstall' }) }
            }
            $odTodos = (Test-Path -LiteralPath ($env:ProgramFiles + '\Microsoft OneDrive\OneDrive.exe')) -or (Test-Path -LiteralPath (${env:ProgramFiles(x86)} + '\Microsoft OneDrive\OneDrive.exe'))
            foreach ($cd in @(($env:LOCALAPPDATA + '\Microsoft\OneDrive'), ($env:ProgramFiles + '\Microsoft OneDrive'), (${env:ProgramFiles(x86)} + '\Microsoft OneDrive'))) {
                if (-not (Test-Path -LiteralPath $cd)) { continue }
                $enPf = (-not $cd.StartsWith($env:LOCALAPPDATA, [StringComparison]::OrdinalIgnoreCase))
                foreach ($f in @(Get-ChildItem -LiteralPath $cd -Filter 'OneDriveSetup.exe' -File -Recurse -Depth 1 -Force -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)) {
                    & $sumarOd $f.FullName $(if ($enPf) { '/uninstall /allusers' } else { '/uninstall' })
                }
            }
            foreach ($ws in ("$env:SystemRoot\System32\OneDriveSetup.exe"), ("$env:SystemRoot\SysWOW64\OneDriveSetup.exe")) {
                & $sumarOd $ws '/uninstall'
                if ($odTodos) { & $sumarOd $ws '/uninstall /allusers' }
            }
            if ($setups.Count -eq 0) { Log 'INFO' 'no se encontro el desinstalador de OneDrive' }
            if (@($odProg | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0) { & $pararOd }
            foreach ($s in $setups) {
                if (@($odProg | Where-Object { Test-Path -LiteralPath $_ }).Count -eq 0) { break }
                # Como mucho 2 minutos: si el desinstalador se cuelga, la app no queda esperando para siempre
                try {
                    $pu = Start-Process -FilePath $s[0] -ArgumentList $s[1] -WindowStyle Hidden -PassThru -ErrorAction Stop
                    if (-not $pu.WaitForExit(120000)) { Log 'INFO' ('el desinstalador de OneDrive sigue abierto: ' + $s[0]) }
                    else { Log 'INFO' ('desinstalador de OneDrive: ' + $s[0] + ' ' + $s[1] + ' (codigo ' + $pu.ExitCode + ')') }
                } catch { Log 'INFO' ('desinstalador de OneDrive: ' + $_.Exception.Message) }
                Esperar-Cierre 'OneDrive', 'OneDriveSetup' 2000
                # El desinstalador termina antes de que se borren sus archivos: se espera hasta 15 segundos
                for ($w = 0; ($w -lt 15) -and (@($odProg | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0); $w++) { Start-Sleep -Seconds 1 }
            }
            $odQueda = @($odProg | Where-Object { Test-Path -LiteralPath $_ })
            if ($odQueda.Count -eq 0) {
                Log 'OK' 'verificado: OneDrive desinstalado'
            } else {
                Log 'FALLO' ('OneDrive sigue instalado: ' + ($odQueda -join ', ') + ' (se probaron ' + $setups.Count + ' desinstaladores, detalle arriba)')
                $code = 1
            }
        }
        if ($quiereOd -and (-not $odProtege)) {
            # Fuera del Explorador (panel de la izquierda, 64 y 32 bits) y fuera del inicio
            foreach ($cl in 'HKCR\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}', 'HKCR\WOW6432Node\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}', 'HKCU\Software\Classes\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}', 'HKCU\Software\Classes\WOW6432Node\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}') { if (Reg-Existe $cl) { Reg-Set $cl 'System.IsPinnedToNameSpaceTree' 'REG_DWORD' '0' } }
            # La entrada de la izquierda del Explorador: OneDrive pone una por cuenta (la personal y las de trabajo), cada una con su clave
            $odIds = @('{018D5C66-4533-4307-9B53-224DE2ED1FE6}')
            $odNs = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Desktop\NameSpace'
            foreach ($h in 'HKCU', 'HKLM') { foreach ($k in @(Get-ChildItem -LiteralPath ($h + ':\' + $odNs) -ErrorAction SilentlyContinue)) { if (([string]$k.GetValue('') -like 'OneDrive*') -and ($k.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$') -and ($odIds -notcontains $k.PSChildName)) { $odIds += $k.PSChildName } } }
            foreach ($g in $odIds) {
                foreach ($cl in ('HKCU\' + $odNs + '\' + $g), ('HKLM\' + $odNs + '\' + $g), ('HKCU\Software\Classes\CLSID\' + $g), ('HKCU\Software\Classes\WOW6432Node\CLSID\' + $g)) { if (Reg-Existe $cl) { Reg-DelClave $cl } }
                if (Reg-Leer 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel' $g) { Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel' $g }
            }
            foreach ($rk in 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') {
                foreach ($vn in 'OneDrive', 'OneDriveSetup') { if (Reg-Leer $rk $vn) { Reg-Del $rk $vn } }
            }
            foreach ($vn in 'OneDrive', 'OneDriveSetup') { if (Reg-Leer 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' $vn) { Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' $vn } }
        }

        # Restos de OneDrive (solo con el programa ya fuera): paquete OneDriveSync, carpetas tecnicas, tareas programadas y accesos del menu Inicio.
        # La carpeta de tus archivos (%OneDrive%) solo se vacia y se borra si lo confirmaste en la app (ODMOVER=1): todo lo de adentro se mueve antes
        # a tus carpetas de siempre. Sin confirmar, solo se borra si ya estaba vacia. Nunca se borra un archivo tuyo.
        $odRestosHechos = 0; $odRestosQuedan = @()
        if ($quiereOd -and (-not $odProtege) -and (@($odProg | Where-Object { Test-Path -LiteralPath $_ }).Count -eq 0)) {
            $pkOd = @(Get-AppxPackage -AllUsers -Name 'Microsoft.OneDriveSync' -ErrorAction SilentlyContinue)
            if ($pkOd.Count -gt 0) {
                [void](Quitar-Protegida 'Microsoft.OneDriveSync')
                # Aprovisionado: Windows lo vuelve a poner en cada usuario nuevo
                foreach ($pv in @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq 'Microsoft.OneDriveSync' })) { try { Remove-AppxProvisionedPackage -Online -PackageName $pv.PackageName -ErrorAction Stop | Out-Null } catch { } }
                if (@(Get-AppxPackage -AllUsers -Name 'Microsoft.OneDriveSync' -ErrorAction SilentlyContinue).Count -eq 0) { $odRestosHechos++ } else { $odRestosQuedan += 'paquete Microsoft.OneDriveSync (se termina al reiniciar)' }
            }
            $raizUsr = $(if ($env:OneDrive) { ([string]$env:OneDrive).TrimEnd('\') } else { '' })
            # Si algo de OneDrive sigue abierto (por ejemplo OneDrive.App), se cierra antes de borrar sus carpetas
            & $pararOd
            $odEnUso = @()
            foreach ($dr in @(($env:LOCALAPPDATA + '\Microsoft\OneDrive'), ($env:LOCALAPPDATA + '\OneDrive'), ($env:ProgramData + '\Microsoft OneDrive'), ($env:APPDATA + '\Microsoft\OneDrive'), ($env:ProgramFiles + '\Microsoft OneDrive'), (${env:ProgramFiles(x86)} + '\Microsoft OneDrive'), ($env:SystemDrive + '\OneDriveTemp'))) {
                if (-not (Test-Path -LiteralPath $dr)) { continue }
                $itd = Get-Item -LiteralPath $dr -Force -ErrorAction SilentlyContinue
                $enUsr = ($raizUsr -and (($dr.TrimEnd('\') + '\').StartsWith($raizUsr + '\', [StringComparison]::OrdinalIgnoreCase)))
                # Un enlace adentro no molesta: rd borra el enlace, no lo que hay del otro lado
                if (($itd.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $enUsr) {
                    Log 'INFO' ('resto de OneDrive no se borra (es un acceso directo o esta junto a tus archivos): ' + $dr); $odRestosQuedan += $dr; continue
                }
                & cmd.exe /c ('rd /s /q "' + $dr + '"') 2>&1 | Out-Null
                if (Test-Path -LiteralPath $dr) { $odEnUso += $dr; Log 'INFO' ('resto de OneDrive en uso, se prueba de nuevo al final: ' + $dr) } else { $odRestosHechos++; Res $true ('resto de OneDrive borrado: ' + $dr) }
            }
            # El desinstalador a veces cambia tus carpetas de lugar: si alguna quedo adentro de OneDrive con archivos, se mueve; si apunta a un lugar vacio, vuelve al normal
            $odCambio = $false
            if (($env:ODMOVER -eq '1') -and (@(Od-Carpetas $odUsf $env:USERPROFILE $env:OneDrive).Count -gt 0)) { $mv2 = Od-Proceso $odUsf $odSf $env:USERPROFILE $env:OneDrive; if ($mv2.Movidas.Count -gt 0) { $odCambio = $true }; foreach ($f in @($mv2.Fallos)) { Log 'FALLO' ('mover carpetas de OneDrive: ' + $f) } }
            $arr = @(Od-Arreglar-Rutas $odUsf $odSf $env:USERPROFILE $env:OneDrive)
            if ($arr.Count -gt 0) { $odCambio = $true; Log 'OK' ('verificado: volvieron a su lugar normal ' + ($arr -join ', ') + ' (apuntaban a una carpeta de OneDrive vacia)') }
            $odMarca = Join-Path $env:ProgramData 'Brio\od_dejar.txt'; $odDejada = @(); $odDonde = @()
            $odNom = $(if ($env:ODOTROS) { $env:ODOTROS } else { 'Archivos de OneDrive' })
            foreach ($cu in $odRaices) {
                if (-not (Test-Path -LiteralPath $cu -PathType Container)) { continue }
                if (Od-Borrar-Vacia $cu) { $odRestosHechos++; Res $true ('carpeta OneDrive vacia borrada: ' + $cu); continue }
                if ($env:ODMOVER -ne '1') { $odDejada += $cu; Log 'INFO' ('carpeta OneDrive se deja (tiene archivos tuyos y no se pidio moverlos): ' + $cu); continue }
                Say '  Moviendo lo que queda en la carpeta OneDrive (esto puede tardar)...' 'Cyan'
                $vz = Od-Vaciar $cu $odUsf $env:USERPROFILE $odNom
                foreach ($m in @($vz.Movidas)) { $odCambio = $true; $odDonde += $m.Destino; Say ('  Movida: ' + $m.Carpeta + ' (' + $m.Archivos + ' archivos) -> ' + $m.Destino) 'Green'; Log 'OK' ('verificado: ' + $m.Origen + ' movida a ' + $m.Destino + ' (' + $m.Archivos + ' archivos)') }
                foreach ($f in @($vz.Fallos)) { Say ('  No se movio: ' + $f) 'Yellow'; Log 'INFO' ('carpeta OneDrive: ' + $f) }
                if ($vz.Borrada) { $odRestosHechos++; Res $true ('carpeta OneDrive borrada: ' + $cu) }
                else {
                    $odDejada += $cu
                    if ($env:XR_XRES -eq '1') {
                        if (@($vz.Causas) -contains 'nube') { Say 'XRES|aviso|La carpeta OneDrive no se borro: tiene archivos que solo estan en la nube. Bajalos desde onedrive.com y despues volve a elegir OneDrive en Apps del Sistema. Nada se movio ni se borro.' }
                        elseif (@($vz.Causas) -contains 'uso') { Say 'XRES|aviso|La carpeta OneDrive no se borro: hay archivos abiertos por otros programas. Cerra editores, terminales y juegos que la usen y volve a elegir OneDrive en Apps del Sistema.' }
                        else { Say 'XRES|aviso|La carpeta OneDrive no se pudo vaciar entera y queda como esta, sin borrar ningun archivo. El motivo esta en el log.' }
                    }
                }
            }
            if ($odDonde.Count -gt 0) { if ($env:XR_XRES -eq '1') { Say 'XRES|aviso|Se movio lo que quedaba en la carpeta OneDrive: lo del Escritorio, Documentos e Imagenes esta en tus carpetas de siempre y el resto en Documentos, dentro de Archivos de OneDrive.' } }
            # Si la carpeta se queda (no quisiste mover o no se pudo), la app no la vuelve a contar como resto
            if ($odDejada.Count -gt 0) { try { Set-Content -LiteralPath $odMarca -Value $odDejada -Encoding UTF8 } catch { } }
            else {
                Remove-Item -LiteralPath $odMarca -Force -ErrorAction SilentlyContinue
                foreach ($vn in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') { if (Reg-Leer 'HKCU\Environment' $vn) { try { [Environment]::SetEnvironmentVariable($vn, $null, 'User') } catch { }; Res (-not (Reg-Leer 'HKCU\Environment' $vn)) ('variable ' + $vn + ' borrada') } }
            }
            # Lo que anota en el registro: su clave, el desinstalador, el motor de sincronizacion y los iconitos de estado (nube, tilde verde)
            foreach ($cl in 'HKCU\Software\Microsoft\OneDrive', 'HKLM\SOFTWARE\Microsoft\OneDrive', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\OneDrive', 'HKCU\Software\SyncEngines\Providers\OneDrive',
                'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe') { if (Reg-Existe $cl) { Reg-DelClave $cl } }
            foreach ($rz in 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\ShellIconOverlayIdentifiers', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Explorer\ShellIconOverlayIdentifiers') {
                foreach ($k in @(Get-ChildItem -LiteralPath ($rz -replace '^HKLM', 'HKLM:') -ErrorAction SilentlyContinue)) { if ($k.PSChildName.Trim() -match '^OneDrive(\d+$|!)') { Reg-DelClave ($rz + '\' + $k.PSChildName) } }
            }
            # Sus servicios (solo en la version para todos los usuarios), si el desinstalador los dejo sin programa
            foreach ($sv in @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object { ([string]$_.PathName) -match '\\Microsoft OneDrive\\' })) {
                $ex = $(if ([string]$sv.PathName -match '^\s*"([^"]+)"') { $Matches[1] } else { ([string]$sv.PathName -replace '(?i)(\.exe).*$', '$1') })
                if (-not (Test-Path -LiteralPath $ex)) { & sc.exe delete $sv.Name 2>&1 | Out-Null; $odRestosHechos++; Log 'OK' ('servicio de OneDrive borrado: ' + $sv.Name) }
            }
            # Su menu del clic derecho y sus enlaces odopen:
            foreach ($cl in '*', 'Directory', 'Directory\Background', 'lnkfile') { $cl = 'HKCR\' + $cl + '\shellex\ContextMenuHandlers\ FileSyncEx'; if (Reg-Existe $cl) { Reg-DelClave $cl } }
            if (Reg-Existe 'HKCR\odopen') { Proto-Del 'odopen' }
            # El usuario "Default" es el molde de los nuevos: en Windows 10 tiene la orden de instalar OneDrive la primera vez que entran
            $hvDef = $env:SystemDrive + '\Users\Default\NTUSER.DAT'
            if (Test-Path -LiteralPath $hvDef) {
                & reg.exe load 'HKU\BrioDefault' $hvDef 2>&1 | Out-Null
                if ($LASTEXITCODE -eq 0) {
                    & reg.exe query 'HKU\BrioDefault\Software\Microsoft\Windows\CurrentVersion\Run' /v OneDriveSetup 2>&1 | Out-Null
                    if ($LASTEXITCODE -eq 0) { & reg.exe delete 'HKU\BrioDefault\Software\Microsoft\Windows\CurrentVersion\Run' /v OneDriveSetup /f 2>&1 | Out-Null; $odRestosHechos++; Res ($LASTEXITCODE -eq 0) 'OneDrive ya no se instala en los usuarios nuevos' }
                    & reg.exe unload 'HKU\BrioDefault' 2>&1 | Out-Null
                }
            }
            # El Explorador tiene cargadas las DLL de OneDrive. Con sus claves ya borradas, al reiniciarlo las suelta y la carpeta se puede borrar
            if ($odCambio -or ($odEnUso.Count -gt 0)) { Od-Avisar-Shell }
            if ($odEnUso.Count -gt 0) { & $pararOd }
            foreach ($dr in $odEnUso) {
                & cmd.exe /c ('rd /s /q "' + $dr + '"') 2>&1 | Out-Null
                if (-not (Test-Path -LiteralPath $dr)) { $odRestosHechos++; Res $true ('resto de OneDrive borrado: ' + $dr) }
                elseif (Borrar-AlReiniciar $dr) { $odRestosHechos++; $script:ReinicioApps = @($script:ReinicioApps | Where-Object { $_ }) + 'OneDrive'; Res $true ('resto de OneDrive en uso, se borra solo al reiniciar: ' + $dr) }
                else { $odRestosQuedan += $dr; Res $false ('resto de OneDrive en uso: ' + $dr) }
            }
            foreach ($lk in @((Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\OneDrive.lnk'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\OneDrive.lnk'))) {
                if (Test-Path -LiteralPath $lk) { Remove-Item -LiteralPath $lk -Force -ErrorAction SilentlyContinue; if (Test-Path -LiteralPath $lk) { $odRestosQuedan += $lk } else { $odRestosHechos++; Res $true ('acceso de OneDrive quitado del menu Inicio: ' + $lk) } }
            }
            foreach ($tk in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -like 'OneDrive*' })) {
                try { Unregister-ScheduledTask -TaskName $tk.TaskName -TaskPath $tk.TaskPath -Confirm:$false -ErrorAction Stop; $odRestosHechos++; Res $true ('tarea programada de OneDrive borrada: ' + $tk.TaskName) } catch { $odRestosQuedan += ('tarea ' + $tk.TaskName); Res $false ('tarea de OneDrive no se pudo borrar: ' + $tk.TaskName) }
            }
            if ($odRestosQuedan.Count -gt 0) {
                Log 'INFO' ('quedan restos de OneDrive: ' + ($odRestosQuedan -join ' | '))
                Say ('  Quedan restos de OneDrive: ' + ($odRestosQuedan -join ', ')) 'Yellow'
                if ($env:XR_XRES -eq '1') { Say 'XRES|aviso|Quedan restos de OneDrive que no se pudieron borrar (estan en uso o son accesos directos). Reinicia y volve a elegir OneDrive en Apps del Sistema para limpiarlos.' }
            } elseif ($odRestosHechos -gt 0) { Log 'OK' ('verificado: restos de OneDrive limpiados (' + $odRestosHechos + ')') }
            else { Ya-Estaba }
        }

        # >>> XUCA-APPS (la app copia esta lista para contar cuantas apps basura se borraron y cuantas quedan)
        $AppsBasura = @('Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch',
                 'Microsoft.GetHelp', 'Microsoft.Getstarted', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.MicrosoftSolitaireCollection',
                 'Microsoft.WindowsFeedbackHub', 'Clipchamp.Clipchamp', 'Microsoft.People', 'Microsoft.MixedReality.Portal',
                 'Microsoft.SkypeApp', 'Microsoft.Copilot', 'MSTeams', 'MicrosoftTeams', 'Microsoft.PowerAutomateDesktop',
                 '*LinkedIn*', 'Microsoft.Todos', 'MicrosoftCorporationII.MicrosoftFamily',
                 'SpotifyAB.SpotifyMusic', 'Microsoft.YourPhone', 'Microsoft.549981C3F5F10',
                 'Microsoft.OutlookForWindows', 'Microsoft.MSPaint', 'Microsoft.WindowsSoundRecorder',
                 'Microsoft.Microsoft3DViewer', 'Microsoft.3DBuilder', 'Microsoft.Print3D', 'Microsoft.Appconnector',
                 'Microsoft.BingFoodAndDrink', 'Microsoft.BingHealthAndFitness', 'Microsoft.BingTranslator', 'Microsoft.BingTravel',
                 'Microsoft.BingFinance', 'Microsoft.BingSports', 'Microsoft.Office.Sway',
                 'Microsoft.Office.Lens', 'Microsoft.Messaging', 'Microsoft.Wallet', 'Microsoft.Whiteboard',
                 'Microsoft.OneConnect', 'Microsoft.CommsPhone', 'Microsoft.WindowsPhone',
                 'Microsoft.WindowsMaps', 'ShazamEntertainmentLtd.Shazam', 'Disney.37853FC22B2CE',
                 'MicrosoftWindows.CrossDevice',
                 '4DF9E0F8.Netflix',
                 'AmazonVideo.PrimeVideo', 'HULULLC.HULUPLUS', 'king.com.CandyCrushSaga',
                 'king.com.CandyCrushSodaSaga', 'king.com.CandyCrushFriends', 'king.com.BubbleWitch3Saga', 'Duolingo-LearnLanguagesforFree',
                 'AdobeSystemsIncorporated.AdobePhotoshopExpress', 'PandoraMediaInc.29680B314EFC2')
        # <<< XUCA-APPS
        # Con submenu: las apps elegidas (basura y extras); las protegidas van aparte
        # Protegidas de verdad: WebView2 y las de la lista blanca que Windows tiene como no quitables ahora mismo (si se pueden quitar normal, van por el camino comun)
        $fijasAhora = @(Get-AppxPackage -AllUsers | Where-Object { $_.NonRemovable } | ForEach-Object { $_.Name })
        $protDb = @($Elegibles.db | Where-Object { $_.Prot -and (($_.Id -eq 'WEBVIEW2') -or ($fijasAhora -contains $_.Id)) } | ForEach-Object { $_.Id })
        $lista = $(if ($null -eq $selDb) { $AppsBasura } else { @($selDb | Where-Object { ($_ -ne 'OneDrive') -and ($protDb -notcontains $_) }) })
        if ($keepDb.Count -gt 0) { $lista = @($lista | Where-Object { $n = $_; -not @($keepDb | Where-Object { $n -like ('*' + $_ + '*') }).Count }) }
        . ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $script:XCarpeta 'Suite.ps1'))))
        $antes = @(Get-AppxPackage -AllUsers | Where-Object { -not $_.NonRemovable } | ForEach-Object { $_.Name }) + @(Programas-Nombres)
        $global:tocadas = 0
        if (@($lista).Count -gt 0) { Quitar-Apps $lista }
        if ($odHabia -or ($odRestosHechos -gt 0)) { $global:tocadas++ }
        if ($null -ne $selDb) {
            foreach ($p in @($selDb | Where-Object { $protDb -contains $_ })) {
                if ($p -eq 'WEBVIEW2') { $global:tocadas++; Resps (Act 'WEBVIEW2_REMOVE'); Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\EdgeUpdate' 'Install{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}' 'REG_DWORD' '0' }
                elseif (Quitar-Protegida $p) { $global:tocadas++ }
            }
        }
        # Se anota lo que se borro, para que la app muestre el contador "5/13 borradas"
        $despues = @(Get-AppxPackage -AllUsers | Where-Object { -not $_.NonRemovable } | ForEach-Object { $_.Name }) + @(Programas-Nombres)
        $borradas = @(foreach ($n in $lista) { $antes | Where-Object { ($_ -like $n) -and ($despues -notcontains $_) } })
        if ($quiereOd -and (-not $odProtege) -and ($odHabia -or ($odRestosHechos -gt 0)) -and ($odRestosQuedan.Count -eq 0) -and (@($odExes | Where-Object { Test-Path -LiteralPath $_ }).Count -eq 0)) { $borradas += 'OneDrive' }
        # Las protegidas que se quitaron (ya no figuran instaladas) tambien se anotan: la lista las muestra como Ya borrada
        $ahoraTodas = @(Get-AppxPackage -AllUsers | ForEach-Object { $_.Name })
        if ($null -ne $selDb) {
            foreach ($p in @($selDb | Where-Object { $protDb -contains $_ })) {
                if ($p -eq 'WEBVIEW2') { if (-not (Test-Path -Path (${env:ProgramFiles(x86)} + '\Microsoft\EdgeWebView\Application\*\msedgewebview2.exe'))) { $borradas += 'WEBVIEW2' } }
                elseif ($ahoraTodas -notcontains $p) { $borradas += $p }
            }
        }
        # v1.0.16 (de tiny11): que el Outlook nuevo no vuelva solo. Windows Update lo instala con la tarea OutlookUpdate del Orquestador:
        # se marca como hecha (sin borrarla). La Store y Windows Update siguen andando y Outlook se puede volver a bajar de la Store.
        if ((@($lista) -contains 'Microsoft.OutlookForWindows') -and ($ahoraTodas -notcontains 'Microsoft.OutlookForWindows')) {
            foreach ($ou in 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate', 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate') {
                if (Test-Path -LiteralPath ('Registry::' + $ou)) { Reg-Set $ou 'workCompleted' 'REG_DWORD' '1' }
            }
        }
        if ($borradas.Count -gt 0) {
            $archApps = Join-Path $env:ProgramData 'Brio\apps_borradas.txt'
            try {
                $dA = Split-Path -Parent $archApps
                if (-not (Test-Path -LiteralPath $dA)) { New-Item -ItemType Directory -Path $dA -Force | Out-Null }
                $ya = @(); if (Test-Path -LiteralPath $archApps) { $ya = @(Get-Content -LiteralPath $archApps | Where-Object { $_ }) }
                Set-Content -LiteralPath $archApps -Value @(@($ya) + @($borradas) | Sort-Object -Unique)
            } catch { Log 'INFO' ('no se pudo anotar las apps borradas: ' + $_.Exception.Message) }
        }
        if (($global:tocadas -eq 0) -and ($code -eq 0)) { $code = 5 }
    }

    'NOTEPAD_CHK' {
        # La politica DisableAIFeatures la lee el Bloc de notas 11.2503.16 o mas nuevo (dato de Microsoft).
        $np = @(Get-AppxPackage -AllUsers -Name 'Microsoft.WindowsNotepad' -ErrorAction SilentlyContinue | Sort-Object { [version]$_.Version } -Descending) | Select-Object -First 1
        if (-not $np) {
            Log 'INFO' 'el Bloc de notas nuevo no esta instalado: la politica queda puesta por si lo instalas'
            $code = 2
        } elseif ([version]$np.Version -lt [version]'11.2503.16.0') {
            Log 'INFO' ('el Bloc de notas es la version ' + $np.Version + ' y la politica de IA necesita la 11.2503.16 o mas nueva')
            Say '  Tu Bloc de notas es viejo para esta opcion: actualizalo desde la Microsoft Store y la IA se apaga sola.' 'Yellow'
            $code = 6
        } else {
            Log 'OK' ('el Bloc de notas ' + $np.Version + ' toma la politica que apaga su IA')
            if (Get-Process -Name 'Notepad' -ErrorAction SilentlyContinue) { Say '  El Bloc de notas esta abierto: cerralo y abrilo de nuevo para que se vaya la IA.' 'Yellow' }
        }
    }

    'IA_PAQ' {
        # Copilot y su proveedor se ofrecen en Apps del Sistema: si los dejaste sin marcar, no se borran
        $selIa = Elegidos 'db'
        Quitar-Apps @(@('Microsoft.Windows.Ai.Copilot.Provider', 'Microsoft.Copilot', 'Microsoft.WindowsAiFoundation', 'Microsoft.Windows.Recall') | Where-Object { ($null -eq $selIa) -or ($selIa -contains $_) -or (@('Microsoft.Windows.Ai.Copilot.Provider', 'Microsoft.Copilot') -notcontains $_) })
        if ($global:tocadas -eq 0) { $code = 5 }
    }

    'IA_ARCH' {
        $rutas = @(
            (Join-Path $env:LocalAppData 'Packages\Microsoft.Copilot*'),
            (Join-Path $env:LocalAppData 'Packages\Microsoft.Windows.Ai*'),
            (Join-Path $env:ProgramFiles 'WindowsApps\Microsoft.Copilot*'),
            (Join-Path $env:ProgramFiles 'WindowsApps\Microsoft.Windows.Ai*'),
            (Join-Path $env:SystemRoot 'SystemApps\Microsoft.Windows.Copilot*')
        )
        $hizo = 0; $quedo = 0
        foreach ($r in $rutas) {
            foreach ($it in @(Get-Item -Path $r -Force -ErrorAction SilentlyContinue)) {
                $ruta = $it.FullName
                $nombre = ($it.Name -split '_')[0]
                if (@(Get-AppxPackage -AllUsers -Name $nombre -ErrorAction SilentlyContinue).Count -gt 0) {
                    Log 'OMITIDO' ('no se borra ' + $ruta + ' porque el paquete sigue instalado'); $quedo++; continue
                }
                try { Remove-Item -LiteralPath $ruta -Recurse -Force -ErrorAction Stop } catch { }
                if ((Test-Path -LiteralPath $ruta) -and (($ruta -like ($env:ProgramFiles + '\WindowsApps\*')) -or ($ruta -like ($env:SystemRoot + '\SystemApps\*')))) {
                    & icacls.exe $ruta /setowner '*S-1-5-32-544' /t /c /q | Out-Null
                    & icacls.exe $ruta /grant '*S-1-5-32-544:(OI)(CI)F' /t /c /q | Out-Null
                    try { Remove-Item -LiteralPath $ruta -Recurse -Force -ErrorAction Stop } catch { }
                }
                if (Test-Path -LiteralPath $ruta) { $quedo++; Log 'OMITIDO' ('Windows no dejo borrar ' + $ruta) }
                else { $hizo++; Log 'OK' ('borrada ' + $ruta) }
            }
        }
        if ($hizo -eq 0) { $code = 5 }
        if ($quedo -gt 0) { Say ('  Quedaron {0} carpetas que Windows no dejo borrar o que siguen en uso.' -f $quedo) 'Yellow' }
    }

    # Solo para restablecer "sv": hasta v1.0.13 apagaba estas funciones (ahora las quitan "old" y "dold")
    'FUN_ON' {
        $feats = 'Internet-Explorer-Optional-amd64', 'FaxServicesClientPackage', 'WindowsMediaPlayer'
        $hay = 0; $hizo = 0; $mal = 0
        foreach ($f in $feats) {
            $x = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
            if (-not $x) { Log 'OMITIDO' ($f + ' no existe en esta version de Windows'); continue }
            $hay++
            if ([string]$x.State -eq 'Enabled') { Log 'OK' ('ya estaba activa ' + $f); continue }
            Enable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -All -ErrorAction SilentlyContinue | Out-Null
            $est = [string](Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue).State
            if ($est -eq 'Enabled' -or $est -eq 'EnablePending') { $hizo++; Log 'OK' ('activada ' + $f + ' (' + $est + ')') }
            else { $mal++; Log 'FALLO' ('no se pudo activar ' + $f + ', quedo ' + $est); $code = 1 }
        }
        if ($mal -eq 0) { if ($hizo -gt 0) { $code = 0 } elseif ($hay -gt 0) { $code = 5 } else { $code = 2 } }
    }

    # WebView2 Runtime (instalacion del sistema): solo si lo tildaste en Apps del Sistema y confirmaste el aviso de apps protegidas.
    # Se usa su propio desinstalador (el mismo que corre "Desinstalar" de Windows, forzado) y se verifica que ya no este.
    'WEBVIEW2_REMOVE' {
        $wvDir = ${env:ProgramFiles(x86)} + '\Microsoft\EdgeWebView\Application'
        $setup = @(Get-ChildItem -Path ($wvDir + '\*\Installer\setup.exe') -ErrorAction SilentlyContinue | Sort-Object { try { [version]$_.Directory.Parent.Name } catch { [version]'0.0' } } -Descending | Select-Object -First 1)
        if ($setup.Count -eq 0) {
            if (Test-Path -Path ($wvDir + '\*\msedgewebview2.exe')) { Log 'FALLO' ('WebView2 esta instalado pero no se encontro su desinstalador en ' + $wvDir); $code = 1 }
            else { Log 'OMITIDO' 'WebView2 Runtime no esta instalado (no hay setup.exe)'; $code = 5 }
        } else {
            Say '  Quitando WebView2 Runtime (puede tardar un minuto)...'
            try {
                $pu = Start-Process -FilePath $setup[0].FullName -ArgumentList '--uninstall --msedgewebview --system-level --verbose-logging --force-uninstall' -WindowStyle Hidden -PassThru -ErrorAction Stop
                if ($pu.WaitForExit(180000)) { Log 'INFO' ('el desinstalador de WebView2 termino con codigo ' + $pu.ExitCode) }
                else { Log 'INFO' 'el desinstalador de WebView2 sigue abierto despues de 3 minutos' }
            } catch { Log 'FALLO' ('desinstalador de WebView2: ' + $_.Exception.Message) }
            Log 'INFO' 'para reinstalarlo: reg delete "HKLM\SOFTWARE\Policies\Microsoft\EdgeUpdate" /v "Install{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" /f y despues el instalador Evergreen de WebView2 (developer.microsoft.com/microsoft-edge/webview2)'
            if (Test-Path -Path ($wvDir + '\*\msedgewebview2.exe')) {
                Log 'FALLO' 'WebView2 Runtime sigue instalado: msedgewebview2.exe todavia existe'
                Say '  WebView2 sigue instalado, no se pudo quitar (puede que una app lo este usando: cerrala y repeti).' 'Red'
                $code = 1
            } else {
                Log 'OK' 'verificado: WebView2 Runtime ya no esta instalado (msedgewebview2.exe no existe)'
                Say '  WebView2 quitado. Si una app deja de abrir, reinstalalo con el instalador Evergreen de Microsoft (antes borra la politica que lo bloquea, ver el log).' 'Yellow'
                $code = 0
            }
        }
    }

    # Drivers recomendados: solo lo que de verdad aporta (dispositivos sin driver, placa de video, chipset de AMD,
    # programas de mouse/teclado/auriculares de marca) y aviso de BIOS vieja. Se abre la pagina oficial de cada uno.
    'DRIVERS' {
        # Desde el boton de la app corre oculto: no pregunta nada, instala lo de Windows Update y abre las paginas solo
        $desdeApp = ($env:XUCA_DRVAPP -eq '1')
        # PRUEBA (borrar despues): hace de cuenta que falta todo, para ver que paginas abre
        $prueba = ($env:XUCA_DRVPRUEBA -eq '1')
        $wg = [bool](Get-Command winget -ErrorAction SilentlyContinue)
        $reco = New-Object System.Collections.Generic.List[object]
        function Reco([string]$que, [string]$por, $ids, [string]$link) { $reco.Add([pscustomobject]@{ Que = $que; Por = $por; Ids = @($ids); Link = $link; Id = $null; Tipo = 'perif'; Titulo = $que; Corto = $por; Sub = @(); Abrir = $true }) }
        # Lo que solo esta viejo (no falta) se muestra, pero su pagina no se abre sola (en la prueba se abre todo)
        function Sin-Abrir { $reco[$reco.Count - 1].Abrir = $false }
        # Version corta para las cajitas de la app: tipo (icono y color), titulo y una frase
        function Corto([string]$tipo, [string]$titulo, [string]$corto) { $x = $reco[$reco.Count - 1]; $x.Tipo = $tipo; $x.Titulo = $titulo; $x.Corto = $corto }
        # Estado de un programa en winget: 'no' (no instalado), 'viejo' (hay version nueva) o 'ok'
        function Wg-Estado([string]$id) {
            $out = @(& winget list --id $id -e --accept-source-agreements --disable-interactivity 2>$null)
            if ($LASTEXITCODE -ne 0) { return 'no' }
            $l = @($out | Where-Object { $_ -match [regex]::Escape($id) }) | Select-Object -First 1
            if (-not $l) { return 'no' }
            # Columnas: Nombre, Id, Version, Disponible, Origen. Con 5 columnas hay version nueva.
            if (@(($l.Trim()) -split '\s{2,}').Count -ge 5) { return 'viejo' }
            return 'ok'
        }

        Say ''
        Say '  Revisando tu PC, puede tardar un minuto...' 'Cyan'

        # 1) Dispositivos sin driver o con el driver roto (lo unico que falta de verdad, por ejemplo sonido, red o Bluetooth)
        $malos = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -in 1, 18, 28, 31, 39 })
        $wuDrv = @()
        if ($malos.Count -gt 0) {
            Say ''
            Say ('  Dispositivos sin driver o con problemas: ' + $malos.Count) 'Yellow'
            foreach ($m in $malos) { Say ('    * ' + $(if ($m.Name) { $m.Name } else { $m.PNPDeviceID })) }
            $hw = @($malos | ForEach-Object { @($_.HardwareID) + @($_.CompatibleID) } | Where-Object { $_ } | ForEach-Object { ([string]$_).ToUpper() })
            try {
                Say '  Buscando sus drivers en Windows Update...'
                $ses = New-Object -ComObject Microsoft.Update.Session
                $bus = $ses.CreateUpdateSearcher()
                $bus.ServerSelection = 3; $bus.ServiceID = '7971f918-a847-4430-9279-4a52d1efe18d'
                $res = $bus.Search("IsInstalled=0 and Type='Driver'")
                foreach ($u in @($res.Updates)) {
                    # Solo los que son para un dispositivo que no anda
                    if ($hw -contains ([string]$u.DriverHardwareID).ToUpper()) { $wuDrv += $u }
                }
                Log 'INFO' ('Windows Update: ' + $wuDrv.Count + ' drivers para dispositivos que no andan')
            } catch { Log 'INFO' ('no se pudo buscar en Windows Update: ' + $_.Exception.Message) }
        }

        # 1b) Que bajar de la pagina de la placa madre: solo lo que usa el driver generico de Windows o no tiene driver
        $piezas = New-Object System.Collections.Generic.List[string]
        if ($wuDrv.Count -eq 0) {
            foreach ($m in $malos) {
                $tipo = $(switch -Regex ([string]$m.PNPClass) { '^Net$' { 'red' } 'Bluetooth' { 'Bluetooth' } 'MEDIA|AudioEndpoint' { 'audio' } 'USB' { 'USB' } default { 'chipset u otro' } })
                $piezas.Add('Sin driver (' + $tipo + '): ' + $(if ($m.Name) { $m.Name } else { 'dispositivo sin nombre' }))
            }
        }
        # Solo las placas que estan: las apagadas no cuentan, y el WiFi sin ninguna red a la vista (sin antena) tampoco
        $fis3 = @(); try { $fis3 = @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { [string]$_.Status -ne 'Disabled' }) } catch { }
        $wifiSinRed = $false
        if ((@($fis3 | Where-Object { $_.NdisPhysicalMedium -eq 9 }).Count -gt 0) -and (@($fis3 | Where-Object { ($_.NdisPhysicalMedium -eq 9) -and ([string]$_.Status -eq 'Up') }).Count -eq 0)) {
            $o = (& netsh.exe wlan show networks 2>$null | Out-String)
            $mw = [regex]::Match($o, '(\d+)\s+(networks?|redes)')
            if ($mw.Success -and ([int]$mw.Groups[1].Value -eq 0)) { $wifiSinRed = $true; Log 'INFO' 'la placa WiFi no ve ninguna red (sin antena?): no se recomienda su driver' }
        }
        foreach ($a in @($fis3 | Where-Object { $_.NdisPhysicalMedium -eq 14 })) {
            if (-not ($prueba -or ([string]$a.DriverProvider -eq 'Microsoft'))) { continue }
            if ([string]$a.InterfaceDescription -match 'Realtek') {
                # Realtek: mejor su propia pagina que la de la placa madre (es el mismo driver, mas nuevo, y se sabe que opcion bajar)
                $rtUsb = ([string]$a.PnPDeviceID -like 'USB\*')
                Reco ('Driver de red Realtek (' + $a.InterfaceDescription + ')') 'tu placa de red usa el driver generico de Windows. En la pagina de Realtek, en la parte "Windows", baja "Win10/Win11 Auto Installation Program", descomprimilo y abri setup.exe' @() $(if ($rtUsb) { 'https://www.realtek.com/Download/List?cate_id=585' } else { 'https://www.realtek.com/Download/List?cate_id=584' })
                Corto 'red' 'Red Realtek' 'Usa el driver generico de Windows: bajalo directo de Realtek'
                $reco[$reco.Count - 1].Sub = @('En la parte Windows: Win10/Win11 Auto Installation Program', 'Descomprimilo y abri setup.exe')
            }
            else { $piezas.Add('LAN: ' + $a.InterfaceDescription) }
        }
        # Antenas WiFi/Bluetooth USB: su driver lo da la marca de la antena, no la placa madre (por el VID del USB)
        $dongles = @{ '2357' = 'tp-link.com'; '0B05' = 'asus.com'; '0846' = 'netgear.com'; '2001' = 'dlink.com'; '7392' = 'edimax.com' }
        foreach ($a in @($fis3 | Where-Object { ($_.NdisPhysicalMedium -eq 9) -and (-not $wifiSinRed) })) {
            if (-not ($prueba -or ([string]$a.DriverProvider -eq 'Microsoft'))) { continue }
            if ([string]$a.PnPDeviceID -match '^USB\\VID_([0-9A-Fa-f]{4})') {
                $vidW = $Matches[1].ToUpper(); $descW = [string]$a.InterfaceDescription
                Reco ('Driver de tu antena WiFi USB (' + $descW + ')') 'usa el driver generico de Windows: con el de la marca la antena suele andar mas estable y mas rapido' @() $(if ($dongles.ContainsKey($vidW)) { 'https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky site:' + $dongles[$vidW] + ' ' + $descW + ' driver') } else { 'https://www.google.com/search?q=' + [uri]::EscapeDataString($descW + ' driver') })
                Corto 'wifi' 'Antena WiFi USB' 'Usa el driver generico: el de la marca anda mas estable'
            }
            else { $piezas.Add('WiFi: ' + $a.InterfaceDescription) }
        }
        $firmados = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { ([string]$_.DeviceClass) -in 'BLUETOOTH', 'MEDIA' })
        $btOk = @(Get-PnpDevice -PresentOnly -Class Bluetooth -ErrorAction SilentlyContinue | Where-Object { ([string]$_.Status -eq 'OK') -and ([string]$_.InstanceId -like 'USB\VID_*') }).Count -gt 0
        foreach ($d in @($firmados | Where-Object { $btOk -and ([string]$_.DeviceClass -eq 'BLUETOOTH') -and ([string]$_.HardWareID -like 'USB\VID_*') })) {
            if (-not ($prueba -or ([string]$d.DriverProviderName -eq 'Microsoft'))) { continue }
            if (([string]$d.HardWareID -match 'VID_([0-9A-Fa-f]{4})') -and $dongles.ContainsKey($Matches[1].ToUpper())) {
                Reco ('Driver de tu antena Bluetooth USB (' + $d.DeviceName + ')') 'usa el driver generico de Windows: el de la marca suele conectar mejor auriculares y joysticks' @() ('https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky site:' + $dongles[$Matches[1].ToUpper()] + ' ' + $d.DeviceName + ' bluetooth driver'))
                Corto 'bt' 'Antena Bluetooth USB' 'Usa el driver generico: el de la marca conecta mejor'
                break
            }
            $piezas.Add('Bluetooth: ' + $d.DeviceName); break
        }
        # Audio de la placa: el de Realtek solo si Windows le puso el generico (sin el, pueden fallar los conectores del frente o el microfono)
        # y solo si hay algo enchufado en sus jacks (3,5 mm): con auriculares USB o el sonido del monitor no sirve de nada.
        # Cada salida/entrada de audio esta en MMDevices: DeviceState 1 = enchufada y activa, 8 = desenchufada; la propiedad ,2 dice de que chip es.
        # Las salidas digitales (S/PDIF, optica) no son jacks y Windows las muestra siempre activas: no cuentan.
        # Forma ({1da5d803-...},0): 7 = digital, 8 = S/PDIF, 9 = pantalla por HDMI/DisplayPort.
        $rtJacks = 0; $rtEnch = 0
        foreach ($tipoA in 'Render', 'Capture') {
            foreach ($k in @(Get-ChildItem ('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\' + $tipoA) -ErrorAction SilentlyContinue)) {
                $pa = $null; try { $pa = Get-ItemProperty -LiteralPath ($k.PSPath + '\Properties') -ErrorAction Stop } catch { }
                if (-not $pa) { continue }
                if ([string]$pa.'{b3f8fa53-0004-438e-9003-51a46e139bfc},2' -notmatch 'VEN_10EC') { continue }
                $forma = $pa.'{1da5d803-d492-4edd-8c23-e0c0ffee7f0e},0'
                if (($null -ne $forma) -and ([int]$forma -in 7, 8, 9)) { continue }
                $estA = (Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue).DeviceState
                Log 'INFO' ('audio Realtek ' + $tipoA + ': ' + [string]$pa.'{a45c254e-df1c-4efd-8020-67d146a850e0},2' + ' (estado ' + $estA + ', forma ' + $forma + ')')
                $rtJacks++
                if ($estA -eq 1) { $rtEnch++ }
            }
        }
        $jackUsado = ($rtJacks -eq 0) -or ($rtEnch -gt 0)
        foreach ($d in @($firmados | Where-Object { ([string]$_.DeviceClass -eq 'MEDIA') -and ([string]$_.HardWareID -like 'HDAUDIO\FUNC_01&VEN_10EC*') })) {
            if ((-not $prueba) -and ([string]$d.DriverProviderName -eq 'Microsoft') -and (-not $jackUsado)) { Log 'INFO' 'audio Realtek con el driver generico, pero no hay nada enchufado en sus jacks: no se recomienda'; break }
            if ($prueba -or ([string]$d.DriverProviderName -eq 'Microsoft')) { $piezas.Add('Audio: Realtek'); break }
            else { Log 'OK' ('audio Realtek con su driver (' + $d.DriverVersion + '): no hace falta bajarlo') }
        }
        if ($piezas.Count -gt 0) {
            Reco 'Drivers de tu placa madre' 'baja de la pagina de tu placa solo esto (lo demas, como las utilidades, no hace falta):' @() '#placa'
            $reco[$reco.Count - 1].Sub = @($piezas)
            Corto 'placa' 'Placa madre' 'Baja solo esto de su pagina (tienen el driver generico de Windows):'
        }

        # 2) Placa de video: con el driver basico de Windows o con uno de hace mas de 4 meses
        foreach ($g in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)) {
            $pnp = [string]$g.PNPDeviceID
            if ($pnp -notmatch 'VEN_([0-9A-Fa-f]{4})') { continue }
            $ven = $Matches[1].ToUpper()
            $basico = ([string]$g.Name -match '(?i)basic|basico') -or ([string]$g.InfFilename -match '(?i)^(basicdisplay|display)\.inf$')
            $dias = 0; try { $dias = [int]((Get-Date) - [datetime]$g.DriverDate).TotalDays } catch { }
            # Placas viejas que la marca ya casi no actualiza (AMD Vega/Polaris y anteriores, NVIDIA GTX 900/1000, Intel HD/UHD 600):
            # su ultimo driver puede tener meses y estar al dia igual, asi que se les dan 12 meses
            $vieja = ([string]$g.Name -match '(?i)Vega|RX\s*(4\d0|5\d0)\b|Radeon\s*(5\d\d|R[579])\b|\bR[579]\s|\bHD\s*[5-8]\d{3}|GTX\s*(7\d\d|9\d\d|10\d\d)\b|\bGT\s*(7\d\d|10\d\d)\b|TITAN X|\bHD Graphics|UHD Graphics 6\d\d|Iris(\(R\))?( Plus| Pro)? Graphics \d{3}')
            $limite = $(if ($vieja) { 365 } else { 120 })
            if ((-not $basico) -and ($dias -lt $limite) -and (-not $prueba)) { Log 'OK' ('driver de video al dia: ' + $g.Name + ' (' + $g.DriverVersion + ')' + $(if ($vieja) { ', placa que la marca ya casi no actualiza' } else { '' })); continue }
            $por = $(if ($basico) { 'tu placa de video usa el driver basico de Windows: sin el de la marca andas sin aceleracion' } else { 'tu driver de video tiene ' + $dias + ' dias; los nuevos traen mejoras para los juegos' })
            switch ($ven) {
                '10DE' { Reco ('Driver de NVIDIA (' + $g.Name + ')') ($por + '. La NVIDIA App instala el ultimo driver recomendado.') @('Nvidia.NVIDIAApp', 'Nvidia.GeForceExperience') 'https://www.nvidia.com/es-la/software/nvidia-app/' }
                '1002' { Reco ('Driver de AMD (' + $g.Name + ')') ($por + '. En la pagina de AMD esta el instalador que detecta tu placa.') @() 'https://www.amd.com/es/support/download/drivers.html' }
                '8086' { Reco ('Driver de Intel (' + $g.Name + ')') ($por + '. El Asistente de Intel instala el driver recomendado.') @('Intel.IntelDriverAndSupportAssistant') 'https://www.intel.com/content/www/es/es/support/detect.html' }
            }
            if ($ven -in '10DE', '1002', '8086') {
                $con = $(switch ($ven) { '10DE' { 'la NVIDIA App' } '1002' { 'AMD Adrenalin' } default { 'el Asistente de Intel' } })
                Corto $(switch ($ven) { '10DE' { 'gpu-nv' } '1002' { 'gpu-amd' } default { 'gpu-intel' } }) ([string]$g.Name) $(if ($basico) { 'Usa el driver basico de Windows: instala el de la marca con ' + $con } else { 'Driver de hace ' + $dias + ' dias: actualizalo con ' + $con })
                if (-not $basico) { Sin-Abrir }
            }
        }

        # 3) Procesador: en los Ryzen el driver de chipset de AMD trae el plan de energia y, en los X3D, el reparto de nucleos
        $cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue)[0]
        if ($cpu -and ([string]$cpu.Manufacturer -eq 'AuthenticAMD') -and ([string]$cpu.Name -match 'Ryzen')) {
            $chip = @(Programas-Instalados | Where-Object { [string]$_.DisplayName -match '(?i)AMD Chipset' })
            if (($chip.Count -eq 0) -or $prueba) { Reco 'Driver de chipset de AMD' ('tenes un ' + ([string]$cpu.Name).Trim() + ' y no esta instalado: mejora el manejo de energia y de los nucleos (en los X3D hace falta)') @() 'https://www.amd.com/es/support/download/drivers.html'; Corto 'chipset' 'Chipset de AMD' 'No esta instalado: mejora la energia y el reparto de nucleos' }
            else { Log 'OK' ('driver de chipset de AMD instalado: ' + $chip[0].DisplayVersion) }
        }

        # 4) Mouse, teclado y auriculares de marca: el programa de la marca (DPI, macros, sonido, Sonar...)
        $usb = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { [string]$_.InstanceId -match '^(USB|HID)\\VID_([0-9A-F]{4})' })
        $nombresDe = {
            param($vid)
            @($usb | Where-Object { [string]$_.InstanceId -match ('VID_(' + $vid + ')') } | ForEach-Object {
                $d = $null; try { $d = (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_BusReportedDeviceDesc' -ErrorAction Stop).Data } catch { }
                if ($d) { [string]$d } else { [string]$_.FriendlyName }
            } | Where-Object { $_ } | Select-Object -Unique)
        }
        $marcas = @(
            @{ Vid = '046D'; Que = 'Logitech G HUB'; Ids = @('Logitech.GHUB'); Link = 'https://www.logitechg.com/innovation/g-hub.html'; Solo = '(?i)\bG\s?\d|G PRO|PRO X|LIGHTSPEED|ASTRO|Gaming' },
            @{ Vid = '1532'; Que = 'Razer Synapse'; Ids = @('RazerInc.RazerInstaller'); Link = 'https://www.razer.com/synapse-4'; Solo = '' },
            @{ Vid = '1038'; Que = 'SteelSeries GG (con Sonar)'; Ids = @('SteelSeries.GG'); Link = 'https://steelseries.com/gg'; Solo = '' },
            @{ Vid = '1B1C'; Que = 'Corsair iCUE'; Ids = @('Corsair.iCUE.5', 'Corsair.iCUE.4'); Link = 'https://www.corsair.com/icue'; Solo = '' },
            @{ Vid = '0951|03F0'; Que = 'HyperX NGENUITY'; Ids = @(); Link = 'https://hyperx.com/pages/ngenuity'; Solo = '(?i)HyperX' },
            @{ Vid = '31E3'; Que = 'Wootility'; Ids = @('Wooting.Wootility'); Link = 'https://wooting.io/wootility'; Solo = '' },
            @{ Vid = '1E7D'; Que = 'ROCCAT / Turtle Beach Swarm II'; Ids = @(); Link = 'https://www.turtlebeach.com/swarm-ii'; Solo = '' }
        )
        foreach ($mk in $marcas) {
            $nom = @(& $nombresDe $mk.Vid)
            if ($nom.Count -eq 0) { continue }
            if ($mk.Solo -and (-not ($nom -match $mk.Solo))) { Log 'INFO' ('se ve ' + ($nom -join ', ') + ' pero no es de la linea gaming: no hace falta ' + $mk.Que); continue }
            $estado = 'no'
            if ($wg -and $mk.Ids.Count -gt 0 -and (-not $prueba)) { foreach ($id in $mk.Ids) { $estado = Wg-Estado $id; if ($estado -ne 'no') { break } } }
            if ($estado -eq 'ok') { Log 'OK' ($mk.Que + ' ya esta instalado y al dia'); continue }
            $por = $(if ($estado -eq 'viejo') { 'ya lo tenes pero hay una version nueva' } else { 'para configurar ' + (($nom | Select-Object -First 2) -join ' y ') })
            Reco $mk.Que $por $mk.Ids $mk.Link
            Corto 'perif' $mk.Que $(if ($estado -eq 'viejo') { 'Hay una version nueva' } else { 'Para configurar ' + (($nom | Select-Object -First 1)) })
            if ($estado -eq 'viejo') { Sin-Abrir }
        }

        # 4b) Otros mouse y teclados de marca (Attack Shark, Ajazz, VXE, Redragon...): se busca su programa por el nombre
        # Marcas que ya se revisan arriba, y joysticks (Sony, Microsoft, Nintendo, 8BitDo, Valve): esos no necesitan programa
        $conocidos = '046D|1532|1038|1B1C|0951|03F0|31E3|1E7D|045E|054C|057E|2DC8|28DE|056A|256C|28BD|2FEB|044F|0EB7|346E|1235|19F7|14ED|1397|2708|0FD9|07CA|194F|0499|07FD|17CC|1C75|0763|0582'
        $genericos = '(?i)^(usb|hid|generic|wireless|wired|2\.4g|receiver|composite|input|device|keyboard|mouse|optical|gaming|dongle|nano|bt|bluetooth|rgb|kb|ms|and|audio|headset|headphones?|microphone|mic|speakers?|sound|card|adapter|dac|webcam|camera|hd|pnp|stereo|7\.1|virtual|[\s\-_\.\d\(\)])+$'
        $progs = (@(Programas-Instalados | ForEach-Object { $_.DisplayName }) -join ' | ')
        # Cada mouse, teclado, auricular o micro USB por separado (VID y PID): dos marcas distintas pueden compartir el mismo fabricante de chip
        $vps = @(Get-PnpDevice -PresentOnly -Class Keyboard, Mouse, Media -ErrorAction SilentlyContinue | ForEach-Object { if ([string]$_.InstanceId -match 'VID_([0-9A-F]{4})&PID_([0-9A-F]{4})') { $Matches[1].ToUpper() + '&' + $Matches[2].ToUpper() } } | Select-Object -Unique)
        # Modelos que se presentan con un nombre generico (tipo "Gaming Keyboard"): se reconocen por su VID y PID
        $modelosVp = @{ '3151&502F' = 'Attack Shark X82 Pro HE' }
        # Chips que usan muchas marcas gamer chinas (Ajazz, Attack Shark, VXE, Redragon...): aunque digan solo "Gaming Keyboard", tienen programa
        $chipsGamer = '3151|3554|373B|258A|1D57|320F|36B0|3434'
        $clases = @{}
        foreach ($d in @(Get-PnpDevice -PresentOnly -Class Keyboard, Mouse, Media -ErrorAction SilentlyContinue)) { if ([string]$d.InstanceId -match 'VID_([0-9A-F]{4})&PID_([0-9A-F]{4})') { $clases[$Matches[1].ToUpper() + '&' + $Matches[2].ToUpper()] = [string]$d.Class } }
        $vistos = @()
        foreach ($vp in $vps) {
            $vid = $vp.Split('&')[0]; $pid2 = $vp.Split('&')[1]
            if ($vid -match ('^(' + $conocidos + ')$')) { continue }
            # Solo el nombre que da el propio aparato (el de Windows es generico, tipo "Dispositivo de teclado HID")
            $todos = @($usb | Where-Object { [string]$_.InstanceId -match ('VID_' + $vid + '&PID_' + $pid2) } | ForEach-Object {
                try { [string](Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_BusReportedDeviceDesc' -ErrorAction Stop).Data } catch { }
            } | Where-Object { $_ } | ForEach-Object { $_.Trim() } | Select-Object -Unique)
            # Un nombre sirve si tiene al menos una palabra de 3 letras que no sea generica ("K2" solo no dice la marca) y no es un joystick
            $nom = @($todos | Where-Object { ($_ -notmatch $genericos) -and ($_ -notmatch '(?i)controller|gamepad|joystick|mando') -and (@(($_ -split '[\s\-_]+') | Where-Object { ($_.Length -ge 3) -and ($_ -notmatch $genericos) }).Count -gt 0) }) | Select-Object -First 1
            if (@($todos | Where-Object { $_ -match '(?i)controller|gamepad|joystick|mando' }).Count -gt 0) { Log 'INFO' ('joystick: ' + ($todos -join ', ') + ' - no hace falta programa'); continue }
            $busca = ''
            if ($modelosVp.ContainsKey($vp)) { $nom = $modelosVp[$vp] }
            if (-not $nom) {
                # Nombre generico: si es un aparato gamer (chip de marcas gamer o dice "Gaming"), se busca su programa por VID y PID
                $tipo = $(switch ($clases[$vp]) { 'Keyboard' { 'teclado' } 'Mouse' { 'mouse' } default { 'auricular o microfono' } })
                $gen = @($todos)[0]
                if (($vid -match ('^(' + $chipsGamer + ')$')) -or ($gen -match '(?i)gaming|rgb|8k|4k|rapid')) {
                    $nom = ($(if ($gen) { $gen } else { $tipo }) + ' (' + $tipo + ' VID ' + $vid + ' PID ' + $pid2 + ')')
                    $busca = ('"VID_' + $vid + '" "PID_' + $pid2 + '" ' + $(switch ($tipo) { 'teclado' { 'keyboard' } 'mouse' { 'mouse' } default { 'headset' } }) + ' driver software')
                } else { Log 'INFO' ('periferico sin nombre de marca (' + $vp + '): ' + $(if ($todos.Count -gt 0) { $todos -join ', ' } else { 'sin nombre' })); continue }
            }
            if ($vistos -contains $nom) { continue }
            $vistos += $nom
            Log 'INFO' ('periferico: ' + $nom + ' (' + $vp + ')')
            # Si ya hay un programa instalado con su nombre (por ejemplo "AJ159" o "Attack Shark"), no hace falta
            $clave = @(($nom -split '[\s\-_]+') | Where-Object { ($_.Length -ge 3) -and ($_ -notmatch $genericos) }) | Select-Object -First 1
            if ((-not $prueba) -and (-not $busca) -and $clave -and ($progs -match [regex]::Escape($clave))) { Log 'OK' ('ya hay un programa para ' + $nom); continue }
            if (-not $busca) { $busca = ($nom + ' driver software download') }
            # Lo que se configura depende de que aparato es
            $para = $(switch ($clases[$vp]) {
                'Mouse' { 'para configurar tu mouse (DPI, polling, botones y luces); lo da la marca' }
                'Keyboard' { 'para configurar tu teclado (rapid trigger, recorrido de teclas, macros y luces); lo da la marca' }
                default { 'para configurar tu auricular o microfono (ecualizador, microfono y sonido envolvente); lo da la marca' }
            })
            Reco ('Programa de ' + $nom) $para @() ('https://www.google.com/search?q=' + [uri]::EscapeDataString($busca))
            Corto $(switch ($clases[$vp]) { 'Mouse' { 'mouse' } 'Keyboard' { 'teclado' } default { 'audio' } }) $nom $(switch ($clases[$vp]) { 'Mouse' { 'Su programa: DPI, polling, botones y luces' } 'Keyboard' { 'Su programa: rapid trigger, macros y luces' } default { 'Su programa: ecualizador y microfono' } })
        }

        # 4c) Tabletas graficas: sin el driver de la marca no anda la presion del lapiz ni los botones
        $tabletas = @(
            @{ Vid = '056A'; Marca = 'Wacom'; Prog = 'Wacom'; Link = 'https://www.wacom.com/es-es/support/product-support/drivers' },
            @{ Vid = '256C'; Marca = 'Huion'; Prog = 'Huion'; Link = 'https://www.huion.com/download/' },
            @{ Vid = '28BD'; Marca = 'XP-Pen'; Prog = 'XP-?PEN|PenTablet'; Link = 'https://www.xp-pen.com/download/' },
            @{ Vid = '2FEB'; Marca = 'VEIKK'; Prog = 'VEIKK'; Link = 'https://www.veikk.com/download/' }
        )
        foreach ($tb in $tabletas) {
            $nom = @(& $nombresDe $tb.Vid)
            if ($nom.Count -eq 0) { continue }
            $marcaT = $tb.Marca; $progT = $tb.Prog; $linkT = $tb.Link
            # Gaomon usa el mismo chip que Huion, pero tiene su propio driver
            if ($nom -match '(?i)gaomon') { $marcaT = 'Gaomon'; $progT = 'Gaomon'; $linkT = 'https://www.gaomon.net/download/' }
            if ((-not $prueba) -and ($progs -match $progT)) { Log 'OK' ('tableta ' + $marcaT + ': su driver ya esta instalado'); continue }
            Log 'INFO' ('tableta grafica: ' + ($nom -join ', '))
            Reco ('Driver de tu tableta ' + $marcaT) 'sin el driver de la marca no anda la presion del lapiz ni los botones de la tableta' @() $linkT
            Corto 'tableta' ('Tableta ' + $marcaT) 'Su driver: presion del lapiz y botones'
        }

        # 4d) Impresoras: si Windows les puso su driver generico, el de la marca agrega el escaner, los niveles de tinta y mas opciones
        $sitiosImp = [ordered]@{ '(?i)\bHP\b|Hewlett|Samsung' = 'hp.com'; '(?i)Epson' = 'epson.com'; '(?i)Canon' = 'canon.com'; '(?i)Brother' = 'brother.com'; '(?i)Xerox' = 'xerox.com'; '(?i)Lexmark' = 'lexmark.com'; '(?i)Ricoh' = 'ricoh.com'; '(?i)Kyocera' = 'kyoceradocumentsolutions.com'; '(?i)Pantum' = 'pantum.com'; '(?i)\bOKI\b' = 'oki.com' }
        $imps = @(); try { $imps = @(Get-Printer -ErrorAction Stop) } catch { }
        $vistasImp = @()
        foreach ($im in $imps) {
            $nomI = (([string]$im.Name) -replace '\[.*?\]|\(.*?\)', '' -replace '\s+', ' ').Trim()
            # Las virtuales (PDF, XPS, OneNote, Fax) no son impresoras de verdad
            if ($nomI -match '(?i)PDF|XPS|OneNote|Fax|Send To|AnyDesk|Snagit') { continue }
            $sitioI = ''
            foreach ($rx in $sitiosImp.Keys) { if (($nomI + ' ' + [string]$im.DriverName) -match $rx) { $sitioI = $sitiosImp[$rx]; break } }
            if (-not $sitioI) { continue }
            if ($vistasImp -contains $nomI) { continue }
            $vistasImp += $nomI
            if ((-not $prueba) -and ([string]$im.DriverName -notmatch '(?i)^Microsoft|Generic|Mopria')) { Log 'OK' ('impresora ' + $nomI + ' con driver de la marca: ' + $im.DriverName); continue }
            Log 'INFO' ('impresora con el driver generico de Windows: ' + $nomI + ' (' + $im.DriverName + ')')
            Reco ('Driver de tu impresora ' + $nomI) 'usa el driver generico de Windows: el de la marca suma el escaner, los niveles de tinta y mas opciones de impresion' @() ('https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky site:' + $sitioI + ' ' + $nomI + ' driver'))
            Corto 'impresora' $nomI 'Usa el driver generico: el de la marca suma escaner y tinta'
        }

        # 4e) Otros aparatos que necesitan el programa o el driver de la marca: volantes, microfonos e interfaces de audio,
        # Stream Deck, capturadoras, webcams y joysticks 8BitDo. Solo si esta enchufado y su programa no esta instalado.
        # Nombre (opcional) filtra por el nombre que da el aparato: Elgato usa el mismo VID para todo.
        $aparatos = @(
            @{ Vid = '044F'; Que = 'Drivers de Thrustmaster'; Prog = 'Thrustmaster'; Tipo = 'volante'; Por = 'sin su driver no anda el force feedback del volante ni todos los botones'; Corto = 'Su driver: force feedback y botones' },
            @{ Vid = '0EB7'; Que = 'Fanatec Driver'; Prog = 'Fanatec'; Tipo = 'volante'; Por = 'sin su driver no anda el force feedback ni se actualiza el firmware de la base'; Corto = 'Su driver: force feedback y firmware' },
            @{ Vid = '346E'; Que = 'MOZA Pit House'; Prog = 'Pit House|MOZA'; Tipo = 'volante'; Por = 'configura el force feedback y actualiza el firmware de la base'; Corto = 'Su programa: force feedback y firmware' },
            @{ Vid = '1235'; Que = 'Focusrite Control'; Prog = 'Focusrite'; Tipo = 'audio'; Link = 'https://downloads.focusrite.com/'; Por = 'trae el driver ASIO (menos latencia) y el control de tu placa de sonido'; Corto = 'Driver ASIO y control de la placa' },
            @{ Vid = '19F7'; Que = 'RODE Central'; Prog = 'R(O|\xd8)DE'; Tipo = 'audio'; Por = 'configura tu microfono RODE (ganancia, procesado) y actualiza su firmware'; Corto = 'Ganancia, procesado y firmware' },
            @{ Vid = '14ED'; Que = 'ShurePlus MOTIV'; Prog = 'Shure|MOTIV'; Tipo = 'audio'; Por = 'configura tu microfono Shure (ganancia, ecualizador) y actualiza su firmware'; Corto = 'Ganancia, ecualizador y firmware' },
            @{ Vid = '1397'; Que = 'Driver de Behringer'; Prog = 'Behringer|UMC'; Tipo = 'audio'; Por = 'trae el driver ASIO de tu placa de sonido: mucha menos latencia que el de Windows'; Corto = 'Driver ASIO: menos latencia' },
            @{ Vid = '2708'; Que = 'Driver de Audient'; Prog = 'Audient'; Tipo = 'audio'; Por = 'trae el driver ASIO y el panel de tu placa de sonido'; Corto = 'Driver ASIO y panel de control' },
            @{ Vid = '194F'; Que = 'PreSonus Universal Control'; Prog = 'Universal Control|PreSonus'; Tipo = 'audio'; Por = 'trae el driver ASIO y el panel de tu placa de sonido PreSonus'; Corto = 'Driver ASIO y panel de control' },
            @{ Vid = '0499'; Que = 'Yamaha Steinberg USB Driver'; Prog = 'Yamaha Steinberg|Steinberg USB|Yamaha USB'; Tipo = 'audio'; Por = 'el driver ASIO de tu placa de sonido Steinberg o Yamaha: mucha menos latencia que el de Windows'; Corto = 'Driver ASIO: menos latencia' },
            @{ Vid = '07FD'; Que = 'Driver de MOTU'; Prog = 'MOTU'; Tipo = 'audio'; Por = 'trae el driver ASIO y el panel de tu placa de sonido MOTU'; Corto = 'Driver ASIO y panel de control' },
            @{ Vid = '17CC'; Que = 'Native Access (Native Instruments)'; Prog = 'Native Access|Native Instruments'; Tipo = 'audio'; Por = 'instala el driver de tu placa de sonido o controlador de Native Instruments'; Corto = 'Su driver y programa' },
            @{ Vid = '1C75'; Que = 'Arturia Software Center'; Prog = 'Arturia'; Tipo = 'audio'; Por = 'instala el driver y el firmware de tu placa de sonido o teclado Arturia'; Corto = 'Su driver y firmware' },
            @{ Vid = '0763'; Que = 'Driver de M-Audio'; Prog = 'M-Audio'; Tipo = 'audio'; Por = 'el driver ASIO de tu placa de sonido M-Audio: mucha menos latencia que el de Windows'; Corto = 'Driver ASIO: menos latencia' },
            @{ Vid = '0582'; Que = 'Driver de Roland / BOSS'; Prog = 'Roland|BOSS'; Tipo = 'audio'; Por = 'muchos aparatos Roland y BOSS no andan bien sin su driver (cada modelo tiene el suyo)'; Corto = 'El driver de tu modelo' },
            @{ Vid = '0FD9'; Nombre = 'Stream Deck'; Que = 'Elgato Stream Deck'; Prog = 'Stream Deck'; Tipo = 'stream'; Link = 'https://www.elgato.com/downloads'; Por = 'sin su programa los botones del Stream Deck no hacen nada'; Corto = 'Su programa: para configurar los botones' },
            @{ Vid = '0FD9'; Nombre = 'Wave'; Que = 'Elgato Wave Link'; Prog = 'Wave Link'; Tipo = 'audio'; Link = 'https://www.elgato.com/downloads'; Por = 'configura tu microfono Wave y mezcla el sonido para stream'; Corto = 'Microfono y mezcla de sonido' },
            @{ Vid = '0FD9'; Nombre = 'Facecam|Cam Link'; Que = 'Elgato Camera Hub'; Prog = 'Camera Hub'; Tipo = 'camara'; Link = 'https://www.elgato.com/downloads'; Por = 'configura la imagen de tu camara (exposicion, enfoque) y actualiza su firmware'; Corto = 'Imagen y firmware de la camara' },
            @{ Vid = '0FD9'; Nombre = 'HD60|4K|Game Capture'; Que = 'Elgato 4K Capture Utility'; Prog = 'Capture Utility|Game Capture'; Tipo = 'camara'; Link = 'https://www.elgato.com/downloads'; Por = 'el programa para grabar y actualizar el firmware de tu capturadora'; Corto = 'Grabar y actualizar el firmware' },
            @{ Vid = '07CA'; Que = 'AVerMedia Streaming Center'; Prog = 'AVerMedia|RECentral'; Tipo = 'camara'; Por = 'el programa y el driver de tu capturadora o camara AVerMedia'; Corto = 'Su programa y driver' },
            @{ Vid = '046D'; Nombre = 'Webcam|Brio|StreamCam|\bC\d{3}\b'; Que = 'Logi Tune'; Prog = 'Logi Tune|LogiTune|Logi Capture|G HUB'; Tipo = 'camara'; Por = 'configura la imagen de tu webcam Logitech (zoom, enfoque, exposicion) y actualiza su firmware'; Corto = 'Imagen y firmware de la webcam' },
            @{ Vid = '2DC8'; Que = '8BitDo Ultimate Software'; Prog = '8BitDo'; Tipo = 'joystick'; Por = 'actualiza el firmware de tu joystick y deja cambiar los botones y los perfiles'; Corto = 'Firmware y botones' }
        )
        $vistosAp = @()
        foreach ($ap in $aparatos) {
            $nom = @(& $nombresDe $ap.Vid)
            if ($nom.Count -eq 0) { continue }
            if ($ap.Nombre) { $nom = @($nom | Where-Object { $_ -match ('(?i)' + $ap.Nombre) }); if ($nom.Count -eq 0) { continue } }
            if ($vistosAp -contains $ap.Que) { continue }
            $vistosAp += $ap.Que
            if ((-not $prueba) -and ($progs -match ('(?i)' + $ap.Prog))) { Log 'OK' ($ap.Que + ' ya esta instalado'); continue }
            Log 'INFO' ('aparato: ' + ($nom -join ', ') + ' - falta ' + $ap.Que)
            Reco $ap.Que $ap.Por @() $(if ($ap.Link) { $ap.Link } else { 'https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky ' + $ap.Que + ' download') })
            Corto $ap.Tipo $ap.Que $ap.Corto
        }

        # 4f) Discos SSD: el programa de la marca actualiza el firmware (algunos SSD tuvieron fallas que solo se arreglaban asi) y muestra su salud
        $ssdProgs = @(
            @{ Rx = '(?i)Samsung'; Que = 'Samsung Magician'; Prog = 'Samsung Magician' },
            @{ Rx = '(?i)^WD|WDC|Western Digital'; Que = 'Western Digital Dashboard'; Prog = 'WD Dashboard|Western Digital Dashboard' },
            @{ Rx = '(?i)SanDisk'; Que = 'SanDisk Dashboard'; Prog = 'SanDisk Dashboard|WD Dashboard|Western Digital Dashboard' },
            @{ Rx = '(?i)Crucial|^CT\d'; Que = 'Crucial Storage Executive'; Prog = 'Storage Executive' },
            @{ Rx = '(?i)Kingston|^SNV|^SKC|^SA400|^SFYR'; Que = 'Kingston SSD Manager'; Prog = 'SSD Manager' }
        )
        $discosSsd = @(); try { $discosSsd = @(Get-PhysicalDisk -ErrorAction Stop | Where-Object { ([string]$_.MediaType -eq 'SSD') -or ([string]$_.BusType -eq 'NVMe') }) } catch { }
        $vistosSsd = @()
        foreach ($dsk in $discosSsd) {
            $mod = ([string]$dsk.FriendlyName).Trim()
            foreach ($sx in $ssdProgs) {
                if ($mod -notmatch $sx.Rx) { continue }
                if ($vistosSsd -contains $sx.Que) { break }
                $vistosSsd += $sx.Que
                if ((-not $prueba) -and ($progs -match ('(?i)' + $sx.Prog))) { Log 'OK' ($sx.Que + ' ya esta instalado (' + $mod + ')'); break }
                Reco $sx.Que ('para tu ' + $mod + ': actualiza el firmware del disco (arregla fallas) y te muestra su salud') @() ('https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky ' + $sx.Que + ' download'))
                Corto 'disco' $sx.Que ('Firmware y salud de tu ' + $mod)
                break
            }
        }

        # 5) BIOS de la placa madre: si tiene mas de un ano, conviene buscar la version recomendada
        $bb = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue
        $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
        $biosVieja = $false; $biosLink = ''
        if ($bb -and $bios) {
            $marca = ([string]$bb.Manufacturer).Trim(); $modelo = ([string]$bb.Product).Trim()
            $fb = $null; try { $fb = [datetime]$bios.ReleaseDate } catch { }
            $meses = $(if ($fb) { [int](((Get-Date) - $fb).TotalDays / 30.4) } else { -1 })
            $q = [uri]::EscapeDataString($modelo)
            # Va directo a la pagina de soporte de tu placa en el sitio de la marca (el primer resultado de DuckDuckGo en ese sitio)
            $sitio = $(switch -Regex ($marca) { 'ASUS' { 'asus.com' } 'Micro-Star|MSI' { 'msi.com' } 'Gigabyte' { 'gigabyte.com' } 'ASRock' { 'asrock.com' } 'Biostar' { 'biostar.com.tw' } default { '' } })
            $biosLink = $(if ($sitio) { 'https://duckduckgo.com/?q=' + [uri]::EscapeDataString('!ducky site:' + $sitio + ' ' + $modelo + ' support BIOS') } else { 'https://www.google.com/search?q=' + [uri]::EscapeDataString($marca + ' ' + $modelo + ' BIOS') })
            Say ''
            Say ('  Placa madre: ' + $marca + ' ' + $modelo + '  -  BIOS ' + ([string]$bios.SMBIOSBIOSVersion).Trim() + $(if ($fb) { ' (' + $fb.ToString('dd/MM/yyyy') + ')' } else { '' }))
            if (($meses -ge 12) -or $prueba) {
                $biosVieja = $true
                Say ('  Tu BIOS tiene ' + $meses + ' meses: conviene buscar la version recomendada en la pagina de tu placa.') 'Yellow'
                Say '  La BIOS se actualiza a mano (desde la pagina o con la herramienta de la BIOS). No apagues la PC mientras se actualiza.' 'Yellow'
            } elseif ($meses -ge 0) { Say '  Tu BIOS es reciente.' 'Green' }
        }

        # Luces RGB de la placa: el programa de cada marca, opcional (no se abre su pagina, solo se nombra)
        if ($bb) {
            $rgb = $(switch -Regex ([string]$bb.Manufacturer) { 'ASUS' { 'Armoury Crate (Aura Sync)' } 'Micro-Star|MSI' { 'MSI Center (Mystic Light)' } 'Gigabyte' { 'RGB Fusion' } 'ASRock' { 'Polychrome Sync' } default { '' } })
            $rgbHay = ($progs -match '(?i)Armoury|Aura|MSI Center|Mystic Light|Control Center|RGB Fusion|Polychrome|OpenRGB|SignalRGB')
            $rgbLink = $(switch -Regex ([string]$bb.Manufacturer) { 'ASUS' { 'https://rog.asus.com/armoury-crate/' } 'Micro-Star|MSI' { 'https://www.msi.com/Landing/MSI-Center' } 'Gigabyte' { 'https://www.gigabyte.com/microsite/512/rgb2.html' } default { $biosLink } })
            if ($rgb -and ($prueba -or (-not $rgbHay))) { Reco ('Opcional: ' + $rgb) ('solo si tu placa tiene luces y queres cambiarles el color o apagarlas: ' + $rgbLink + ' . Si no te importan las luces, no lo instales (corre en segundo plano)') @() $rgbLink; Corto 'rgb' ('Luces RGB (opcional)') ($rgb + ': solo si te importan las luces'); Sin-Abrir }
        }

        # El link de la placa madre se arma con la marca y el modelo
        foreach ($r in $reco) { if ($r.Link -eq '#placa') { $r.Link = $biosLink } }

        # Resumen
        Say ''
        if (($reco.Count -eq 0) -and ($wuDrv.Count -eq 0)) {
            Say '  No hace falta instalar nada: tu PC ya tiene los drivers que aportan algo.' 'Green'
            Log 'OK' 'no hace falta ningun driver'
            $code = 5
        } else {
            Say '  Recomendado para tu PC:' 'Cyan'
            foreach ($w in $wuDrv) { Say ('    - ' + $w.Title + '  (Windows Update)') }
            foreach ($r in $reco) {
                Say ('    - ' + $r.Que + ': ' + $r.Por)
                foreach ($x in @($r.Sub)) { if ($x) { Say ('      + ' + $x) } }
            }
        }

        # Para la app: una linea por cajita (tipo|titulo|frase) y sus items
        if ($desdeApp) {
            if (($reco.Count -eq 0) -and ($wuDrv.Count -eq 0) -and (-not $biosVieja)) { Say 'XDRV|ok|Todo al dia|Tu PC ya tiene los drivers que aportan algo' }
            if ($wuDrv.Count -gt 0) { Say ('XDRV|wu|Windows Update|' + $wuDrv.Count + ' drivers para lo que no anda: instalalos en Actualizaciones opcionales') }
            foreach ($r in $reco) {
                Say ('XDRV|' + $r.Tipo + '|' + ($r.Titulo -replace '\|', '/') + '|' + ($r.Corto -replace '\|', '/'))
                if ([string]$r.Link -match '^https://') { Say ('XDRVLINK|' + $r.Link) }
                foreach ($x in @($r.Sub)) { if ($x) { Say ('XDRVSUB|' + ($x -replace '\|', '/')) } }
            }
            if ($biosVieja) { Say ('XDRV|bios|BIOS de tu placa|' + $(if ($meses -ge 0) { 'Tiene ' + $meses + ' meses: ' } else { '' }) + 'busca la version nueva en la pagina de tu placa'); if ([string]$biosLink -match '^https://') { Say ('XDRVLINK|' + $biosLink) } }
        }

        # Drivers de Windows Update para lo que no anda
        if ($wuDrv.Count -gt 0) {
            Say ''
            if ($desdeApp) {
                Say '  Estan en Windows Update > Opciones avanzadas > Actualizaciones opcionales: te abro esa pagina.' 'Yellow'
            } elseif ((Read-Host '  Instalo los drivers que faltan desde Windows Update? (S/N)') -match '^[sS]') {
                try {
                    $col = New-Object -ComObject Microsoft.Update.UpdateColl
                    foreach ($w in $wuDrv) { [void]$col.Add($w) }
                    $dl = $ses.CreateUpdateDownloader(); $dl.Updates = $col; [void]$dl.Download()
                    $ins = $ses.CreateUpdateInstaller(); $ins.Updates = $col; $rr = $ins.Install()
                    Log 'OK' ('Windows Update instalo los drivers (resultado ' + $rr.ResultCode + ')')
                    Say ('  Drivers de Windows Update instalados: ' + $wuDrv.Count) 'Green'
                    if ($rr.RebootRequired) { Say '  Reinicia la PC para terminar.' 'Yellow' }
                } catch { Log 'FALLO' ('Windows Update: ' + $_.Exception.Message); $code = 1 }
            }
        }

        # Se abre la pagina oficial de cada cosa recomendada (y la de la BIOS si esta vieja), ahi esta siempre la ultima version
        $paginas = @($reco | Where-Object { $_.Link -and ($prueba -or $_.Abrir) } | ForEach-Object { $_.Link } | Select-Object -Unique)
        # La BIOS vieja es para actualizar (no falta nada): su pagina se abre solo en la prueba
        if ($biosVieja -and $biosLink -and $prueba) { $paginas += $biosLink }
        if ($desdeApp -and ($wuDrv.Count -gt 0)) { $paginas += 'ms-settings:windowsupdate-optionalupdates' }
        $paginas = @($paginas | Select-Object -Unique)
        # Si hay algo para mostrar (aunque sea opcional o solo viejo) pero ninguna pagina que abrir, se abre la de tu placa madre
        if (($paginas.Count -eq 0) -and (($reco.Count -gt 0) -or $biosVieja) -and $biosLink) { $paginas = @($biosLink); Log 'INFO' 'nada falta: se abre la pagina de la placa madre igual' }
        if ($paginas.Count -gt 0) {
            Say ''
            if ($desdeApp -or ((Read-Host ('  Abro las paginas oficiales para bajar lo recomendado (' + $paginas.Count + ')? (S/N)')) -match '^[sS]')) {
                $pri = $true
                foreach ($u in $paginas) {
                    # El navegador pierde pestanas si se le mandan todas juntas (sobre todo si estaba cerrado)
                    if (-not $pri) { Start-Sleep -Milliseconds 1500 }
                    Abrir-Pagina $u; Log 'OK' ('pagina abierta: ' + $u); $pri = $false
                    if ($paginas.Count -gt 1) { Start-Sleep -Milliseconds 1000 }
                }
                Say ('  Paginas abiertas: ' + $paginas.Count) 'Green'
            }
        }
    }

    'EDGE_BACK' {
        if (Test-Path -LiteralPath (${env:ProgramFiles(x86)} + '\Microsoft\Edge\Application\msedge.exe')) {
            Log 'OK' 'ya estaba: Edge instalado'
            $code = 5
        } else {
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                & winget install -e --id Microsoft.Edge --silent --accept-package-agreements --accept-source-agreements | Out-Null
                Log 'INFO' ('winget install Microsoft.Edge termino con codigo ' + $LASTEXITCODE)
            } else {
                Log 'FALLO' 'winget no esta disponible en esta PC'
                $code = 1
            }
            if (Test-Path -LiteralPath (${env:ProgramFiles(x86)} + '\Microsoft\Edge\Application\msedge.exe')) { Log 'OK' 'verificado: Edge instalado' }
            else { Log 'FALLO' 'Edge no quedo instalado'; $code = 1 }
        }
    }

    'WIN_UPGRADE' {
        if (-not ('XucaWin.Cpu' -as [type])) {
Add-Type -Namespace XucaWin -Name Cpu -MemberDefinition @'
[DllImport("kernel32.dll")]
public static extern bool IsProcessorFeaturePresent(uint feature);
'@
        }
        $sigo = $true
        if (-not [Environment]::Is64BitOperatingSystem) {
            Log 'FALLO' 'Windows de 32 bits: no se puede pasar a Windows 11'
            $sigo = $false
            $code = 1
        } elseif ((-not [XucaWin.Cpu]::IsProcessorFeaturePresent(38)) -or (-not [XucaWin.Cpu]::IsProcessorFeaturePresent(14))) {
            Log 'INFO' 'el CPU no declara SSE4.2 o CMPXCHG16B'
            Say '  Parece que tu CPU no tiene SSE4.2 o CMPXCHG16B. Sin eso Windows 11 24H2 o mas nuevo no arranca.'
            # Desde la app (sin ventana) la respuesta llega en XUPG_FORZAR
            $f = $(if ($env:XUPG_ISO) { [string]$env:XUPG_FORZAR } else { Read-Host '  Escribi FORZAR para seguir igual (cualquier otra cosa cancela)' })
            if ($f -cne 'FORZAR') { $sigo = $false; $code = 4 }
        }
        if ($sigo) {
            Say ''
            Say '  Descarga el ISO oficial de Windows 11 25H2 en:'
            Say '  https://www.microsoft.com/software-download/windows11  (Descargar imagen de disco ISO)'
            $r = $(if ($env:XUPG_ISO) { [string]$env:XUPG_ISO } else { ([string](Read-Host '  Pega la ruta del archivo .iso (Enter = abrir esa pagina y cancelar)')).Trim().Trim('"') })
            if (-not $r) {
                Abrir-Pagina 'https://www.microsoft.com/software-download/windows11'
                Log 'INFO' 'sin ISO: se abrio la pagina de descarga'
                $code = 4
            } elseif ((-not (Test-Path -LiteralPath $r)) -or ($r -notlike '*.iso')) {
                Log 'FALLO' ('no existe o no es un .iso: ' + $r)
                $code = 1
            } else {
                $d = $null
                try {
                    $img = Mount-DiskImage -ImagePath $r -PassThru -ErrorAction Stop
                    $letra = [string](Get-Volume -DiskImage $img).DriveLetter
                    if ($letra) { $d = $letra + ':' }
                } catch {
                    Log 'FALLO' ('no se pudo montar el ISO: ' + $_.Exception.Message)
                    $code = 1
                }
                if ($d) {
                    $wim = $d + '\sources\install.wim'
                    if (-not (Test-Path -LiteralPath $wim)) { $wim = $d + '\sources\install.esd' }
                    $bld = 0
                    try { $bld = ([version](Get-WindowsImage -ImagePath $wim -Index 1 -ErrorAction Stop).Version).Build } catch { }
                    if ((-not (Test-Path -LiteralPath ($d + '\setup.exe'))) -or (-not (Test-Path -LiteralPath $wim))) {
                        Log 'FALLO' 'el ISO no parece ser un instalador de Windows'
                        $code = 1
                    } elseif (($bld -gt 0) -and ($bld -lt 26100)) {
                        Log 'FALLO' ('el ISO es de una version vieja (build ' + $bld + '), hace falta 24H2, 25H2 o 26H2')
                        Say 'XMSG|El ISO es de una version vieja de Windows: baja el de Windows 11 mas nuevo de microsoft.com.'
                        $code = 1
                    } else {
                        Log 'INFO' ('ISO montado en ' + $d + ' - build ' + $bld)
                        $claves = @(
                            @{ P = 'HKLM:\SYSTEM\Setup\MoSetup'; N = 'AllowUpgradesWithUnsupportedTPMOrCPU' },
                            @{ P = 'HKLM:\SYSTEM\Setup\LabConfig'; N = 'BypassTPMCheck' },
                            @{ P = 'HKLM:\SYSTEM\Setup\LabConfig'; N = 'BypassSecureBootCheck' },
                            @{ P = 'HKLM:\SYSTEM\Setup\LabConfig'; N = 'BypassRAMCheck' },
                            @{ P = 'HKLM:\SYSTEM\Setup\LabConfig'; N = 'BypassStorageCheck' },
                            @{ P = 'HKLM:\SYSTEM\Setup\LabConfig'; N = 'BypassCPUCheck' }
                        )
                        foreach ($b in $claves) {
                            if (-not (Test-Path -LiteralPath $b.P)) { New-Item -Path $b.P -Force | Out-Null }
                            Set-ItemProperty -Path $b.P -Name $b.N -Value 1 -Type DWord -ErrorAction SilentlyContinue
                            $v = (Get-ItemProperty -Path $b.P -ErrorAction SilentlyContinue).($b.N)
                            if ($v -eq 1) { Log 'OK' ('verificado: ' + $b.N + ' = 1') }
                            else { Log 'FALLO' ('no se pudo escribir ' + $b.N); $code = 1 }
                        }
                        if ($code -eq 0) {
                            Say ''
                            Say '  Ultimo aviso: hace backup de tus archivos importantes antes de seguir.'
                            $c = $(if ($env:XUPG_ISO) { [string]$env:XUPG_OK } else { Read-Host '  Escribi UPGRADE para empezar (cualquier otra cosa cancela)' })
                            if ($c -ceq 'UPGRADE') {
                                Start-Process -FilePath ($d + '\setup.exe') -ArgumentList '/product', 'server', '/auto', 'upgrade', '/dynamicupdate', 'disable', '/compat', 'ignorewarning', '/eula', 'accept', '/showoobe', 'none'
                                Log 'OK' 'setup.exe de Windows 11 lanzado con /product server'
                                Say 'XMSG|El instalador de Windows 11 quedo trabajando: no apagues la PC. Reinicia solo varias veces (cerca de una hora).'
                                $code = 3
                            } else {
                                Log 'INFO' 'actualizacion cancelada en la confirmacion final'
                                $code = 4
                            }
                        }
                    }
                    if ($code -ne 3) {
                        foreach ($b in $claves) { Remove-ItemProperty -Path $b.P -Name $b.N -ErrorAction SilentlyContinue }
                        Dismount-DiskImage -ImagePath $r -ErrorAction SilentlyContinue | Out-Null
                    }
                }
            }
        }
    }

    'SPI' {
        if (-not ('SpiNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SpiNative {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);
}
'@
        }
        $flags = 3
        $M = [System.Runtime.InteropServices.Marshal]
        foreach ($t in ($XDato -split ';')) {
            if (-not $t) { continue }
            $p = $t -split ':'
            $r = $false
            switch ($p[0]) {
                'P' { $r = [SpiNative]::SystemParametersInfo([Convert]::ToUInt32($p[1], 16), 0, [IntPtr][int]$p[2], $flags) }
                'U' { $r = [SpiNative]::SystemParametersInfo([Convert]::ToUInt32($p[1], 16), [uint32]$p[2], [IntPtr]::Zero, $flags) }
                'A' {
                    $buf = $M::AllocHGlobal(8)
                    $M::WriteInt32($buf, 0, 8)
                    $M::WriteInt32($buf, 4, [int]$p[1])
                    $r = [SpiNative]::SystemParametersInfo(0x49, 8, $buf, $flags)
                    $M::FreeHGlobal($buf)
                }
            }
            if ($r) { Log 'OK' ('SystemParametersInfo ' + $t) }
            else { Log 'FALLO' ('SystemParametersInfo ' + $t); $code = 1 }
        }
    }


    }
    } | Out-Null
    if ($global:XMal -and ($code -eq 0)) { $code = 1 }
    return $code
}

# Corre una accion y devuelve su codigo (si se rompe, queda como PS-ERROR en el log)
function Act([string]$a, [string]$dato = '') { return (Hacer { Debloat-Act $a $dato } $a) }

# ------------------------------------------------------------
# Las opciones, en el orden en que se aplican. La app arma las casillas con Id, Seccion, Q, Hace, Favor y Contra.
# Las de Herramientas (ver, rp, drv, ms_acc, al, cta) no tienen casilla: la app las corre desde sus botones.
# ------------------------------------------------------------

$ListaOpciones = @(
    @{
        # Herramienta "Escanear y reparar Windows" (y paso previo de "Actualizar a 26H2"). La app la corre sin ventana.
        # XREP_RAPIDO=1: primero mira rapido si hay danos y solo repara si hace falta. XREP_WU=1: ademas deja Windows Update listo para actualizar.
        Id = 'rep'; Seccion = 'VERSION DE WINDOWS'
        Q = '- Desea escanear Windows y reparar los errores que encuentre? (DISM y SFC; con tu permiso)'
        Hace = 'revisa la imagen de Windows con DISM y la repara si esta danada, revisa los archivos del sistema con SFC y deja Windows Update listo para actualizar.'
        Favor = 'arregla archivos rotos de Windows y errores que impiden actualizar.'
        Contra = 'tarda de 5 a 30 minutos y usa internet para bajar los archivos sanos.'
        S = {
            Opt-Ini 'Escanear y reparar Windows'
            $dism = Join-Path $env:SystemRoot 'System32\dism.exe'
            $rapido = ([string]$env:XREP_RAPIDO -eq '1')
            $roto = $true
            if ($rapido) {
                Say '  Revisando si Windows tiene errores (DISM CheckHealth)...'
                $o = (& $dism /Online /Cleanup-Image /CheckHealth /English 2>&1 | Out-String)
                $roto = ($o -notmatch 'No component store corruption detected')
                Log 'INFO' ('DISM CheckHealth: ' + $(if ($roto) { 'hay danos o no se pudo leer' } else { 'sin danos' }))
            }
            if ($roto) {
                Say '  Reparando la imagen de Windows (DISM RestoreHealth, puede tardar)...'
                & $dism /Online /Cleanup-Image /RestoreHealth /English 2>&1 | Out-Null
                $cd = $LASTEXITCODE
                Res ($cd -eq 0) ('DISM RestoreHealth (codigo ' + $cd + ')')
                # El codigo va al final, asi el texto fijo se traduce entero
                Say ('XMSG|' + $(if ($cd -eq 0) { 'Imagen de Windows revisada y reparada (DISM).' } else { 'DISM no pudo reparar la imagen. Revisa tu internet y proba de nuevo. Codigo de error: ' + $cd }))
                Say '  Revisando los archivos del sistema (SFC, puede tardar)...'
                $sfc = ((& (Join-Path $env:SystemRoot 'System32\sfc.exe') /scannow 2>&1 | Out-String) -replace "`0", '')
                $msg = $(if ($sfc -match '(?i)did not find any integrity|no encontr') { 'Archivos del sistema sanos (SFC).' } elseif ($sfc -match '(?i)successfully repaired|repar\S* correctamente') { 'SFC encontro archivos rotos y los reparo.' } elseif ($sfc -match '(?i)unable to fix|no pudo') { 'SFC encontro archivos rotos que no pudo reparar: reinicia y corre esta herramienta otra vez.' } else { 'SFC termino (el detalle esta en C:\Windows\Logs\CBS\CBS.log).' })
                Log 'INFO' ('SFC: ' + $msg)
                $script:OptT++
                Say ('XMSG|' + $msg)
            } else { Say 'XMSG|La imagen de Windows esta sana: no hizo falta reparar nada.'; Ya-Estaba }
            if ([string]$env:XREP_WU -eq '1') {
                Say '  Dejando Windows Update listo para actualizar...'
                # Servicios que Windows Update necesita (si alguna opcion o programa los apago, vuelven a como vienen)
                foreach ($s in @(@('wuauserv', 'demand', '3'), @('bits', 'demand', '3'), @('UsoSvc', 'delayed-auto', '2'), @('WaaSMedicSvc', 'demand', '3'), @('cryptsvc', 'auto', '2'))) {
                    $v = Reg-Leer ('HKLM\SYSTEM\CurrentControlSet\Services\' + $s[0]) 'Start'
                    if ($v -and ([int64]$v.Valor -eq 4)) { Svc $s[0] $s[1] $s[2] }
                }
                # El inventario de compatibilidad y Salud de Windows (Servicios del Sistema): sin ellos Windows Update no evalua la version nueva
                foreach ($s in 'InventorySvc', 'whesvc') { Svc-Devolver $s }
                # Cache de Windows Update y catalogo de firmas: se renombran (no se borran) para que Windows los arme de nuevo
                foreach ($s in 'wuauserv', 'bits', 'cryptsvc') { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue }
                foreach ($dd in @((Join-Path $env:SystemRoot 'SoftwareDistribution'), (Join-Path $env:SystemRoot 'System32\catroot2'))) {
                    if (-not (Test-Path -LiteralPath $dd)) { continue }
                    $viejo = $dd + '.brio'
                    Remove-Item -LiteralPath $viejo -Recurse -Force -ErrorAction SilentlyContinue
                    try { Rename-Item -LiteralPath $dd -NewName (Split-Path -Leaf $viejo) -ErrorAction Stop; Res $true ('renombrado ' + $dd) } catch { Log 'INFO' ('no se pudo renombrar ' + $dd + ': ' + $_.Exception.Message) }
                }
                foreach ($s in 'cryptsvc', 'bits', 'wuauserv') { Start-Service -Name $s -ErrorAction SilentlyContinue }
                # Pausas y el evaluador de compatibilidad
                foreach ($n in 'PauseFeatureUpdatesStartTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesStartTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesStartTime', 'PauseUpdatesExpiryTime') { if (Reg-Leer 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' $n) { Reg-Del 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' $n } }
                Tarea $TareaAppraiser 'enable'
                Say 'XMSG|Windows Update quedo listo: servicios prendidos, cache renovada y sin pausas.'
                try {
                    $libre = [math]::Round(([IO.DriveInfo]::new($env:SystemDrive.Substring(0, 1)).AvailableFreeSpace) / 1GB, 1)
                    # Los datos van al final, asi el texto fijo se traduce entero
                    if ($libre -lt 25) { Say ('XMSG|Para actualizar conviene tener 25 GB libres o mas (usa Limpiar cache). Espacio libre en ' + $env:SystemDrive + ' ' + $libre + ' GB') }
                } catch { }
                if ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) { Say 'XMSG|Windows tiene un reinicio pendiente: reinicia la PC antes de actualizar.' }
            }
            Opt-Fin 'Windows escaneado y reparado'
        }
    },
    @{
        Id = 'ver'; Seccion = 'VERSION DE WINDOWS'
        Q = '- Desea forzar la actualizacion a Windows 11 25H2? (Pide el ISO oficial e ignora los requisitos de hardware)'
        Hace = 'instala Windows 11 25H2 desde el ISO oficial aunque tu PC no cumpla los requisitos.'
        Favor = 'tenes la version nueva con sus mejoras y parches de seguridad.'
        Contra = 'tarda cerca de una hora, no es un camino oficial y en PCs no compatibles puede fallar.'
        Antes = {
            ''
            '  Tenes una version de Windows mas vieja que la 24H2 [build ' + $script:Build + '].'
            '  Se puede forzar la actualizacion a Windows 11 25H2 aunque tu PC no sea compatible.'
            '  - Actualiza todo Windows y conserva tus archivos y programas.'
            '  - Tarda cerca de una hora y reinicia varias veces. Hace backup antes.'
            '  - No es un camino oficial de Microsoft: puede fallar en PCs no compatibles.'
            '  - Piso que no se puede saltear: CPU de 64 bits con SSE4.2, 4 GB de RAM y 64 GB de disco.'
            '  - Necesitas el ISO oficial de Windows 11 25H2 de microsoft.com.'
            '  - Despues, la 26H2 te llega por Windows Update con un reinicio corto.'
        }
        Saltar = {
            return (-not (($script:Build -gt 0) -and ($script:Build -lt 26100)))
        }
        S = {
            Opt-Ini 'Actualizar a Windows 11 25H2'
            $c = Act 'WIN_UPGRADE'
            if ($c -ge 4) {
                Log 'INFO' 'actualizacion cancelada'
                Say '  Actualizacion cancelada, no se cambio nada.' 'Yellow'
                return
            }
            if ($c -eq 3) {
                Log 'LISTO' 'instalador de Windows 11 lanzado'
                Say ''
                Say '  El instalador de Windows 11 quedo abierto. No apagues la PC.'
                Say '  Cuando termine y vuelvas al escritorio, abri la app de nuevo para aplicar las optimizaciones.'
                $script:Parar = $true
                return
            }
            Resps $c
            Opt-Fin 'Actualizacion preparada'
        }
    },
    @{
        Id = 'ver'; Seccion = 'VERSION DE WINDOWS'
        Q = '- Desea actualizar a Windows 11 26H2? (Por Windows Update, con reinicio corto)'
        Hace = 'le pide a Windows Update la version 26H2.'
        Favor = 'es una actualizacion chica, con un solo reinicio corto, y usa menos RAM.'
        Contra = 'ninguno importante; como toda actualizacion, conviene tener backup.'
        Antes = {
            ''
            '  Tenes Windows 11 24H2 o 25H2 [build ' + $script:Build + ']. La 26H2 es una actualizacion chica que no revisa el hardware de nuevo.'
        }
        Saltar = {
            if ($script:Build -ge 26300) { Log 'INFO' ('la version de Windows ya es 26H2 o mas nueva - build ' + $script:Build); return $true }
            return ($script:Build -lt 26100)
        }
        S = {
            Opt-Ini 'Actualizar a Windows 11 26H2'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'TargetReleaseVersion' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ProductVersion' 'REG_SZ' 'Windows 11'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'TargetReleaseVersionInfo' 'REG_SZ' '26H2'
            # Que Windows Update busque ya. UsoClient esta en System32 (si PowerShell corre en 32 bits se ve como Sysnative);
            # si no esta, se le pide lo mismo a Windows Update directo.
            $uso = @((Join-Path $env:SystemRoot 'System32\UsoClient.exe'), (Join-Path $env:SystemRoot 'Sysnative\UsoClient.exe')) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
            if ($uso) { & $uso StartScan 2>&1 | Out-Null; Log 'INFO' 'UsoClient StartScan lanzado' }
            else {
                try { (New-Object -ComObject Microsoft.Update.AutoUpdate).DetectNow(); Log 'INFO' 'busqueda de Windows Update lanzada (sin UsoClient)' }
                catch { Log 'INFO' 'no se pudo lanzar la busqueda: se busca al abrir Windows Update' }
            }
            Abrir-Pagina 'ms-settings:windowsupdate'
            Say '  Se abrio Windows Update: instala lo que aparezca y reinicia.'
            Say 'XMSG|Se le pidio la 26H2 a Windows Update y se abrio Windows Update: instala lo que aparezca y reinicia. Si todavia no aparece, Microsoft la va liberando de a poco: proba en unos dias.'
            Say '  Si todavia no te ofrece la 26H2, volve a buscar en unos dias: Microsoft la va liberando de a poco.'
            Opt-Fin 'Windows 11 26H2 pedida a Windows Update'
        }
    },
    @{
        Id = 'rpo'; Seccion = 'PUNTOS DE RESTAURACION'
        Q = '- Desea apagar los puntos de restauracion para siempre? (Libera espacio; R los vuelve a encender)'
        Hace = 'apaga para siempre los puntos de restauracion y borra los que ya tenes.'
        Favor = 'libera espacio en el disco y Windows deja de escribir copias en segundo plano.'
        Contra = 'si algo sale mal ya no vas a poder volver atras con un punto de restauracion.'
        S = {
            Opt-Ini 'Puntos de restauracion apagados'
            Resps (Act 'RP_OFF')
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' 'DisableSR' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' 'DisableConfig' 'REG_DWORD' '1'
            Opt-Fin 'Puntos de restauracion apagados para siempre'
            $script:RpApagado = $true
        }
        R = {
            Opt-Ini 'Puntos de restauracion apagados (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' 'DisableSR'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' 'DisableConfig'
            Resps (Act 'RP_ON')
            Opt-Fin 'Puntos de restauracion encendidos de nuevo'
        }
    },
    @{
        Id = 'rp'; Seccion = 'PUNTOS DE RESTAURACION'
        Q = '- Desea crear un punto de restauracion? (Para volver atras si algo sale mal)'
        Hace = 'guarda una copia del estado de Windows antes de los cambios del script.'
        Favor = 'si algo sale mal, volves atras en unos minutos.'
        Contra = 'ocupa algo de espacio en el disco.'
        Saltar = {
            # Solo si la app lo pidio (no se pregunta si recien se apagaron los puntos de restauracion)
            if ($script:RpApagado -or ((Respuesta 'rp') -ne 'S')) { return $true }
            return ((Act 'RP_CHECK') -ge 5)
        }
        S = {
            Opt-Ini 'Punto de restauracion'
            Resps (Act 'RP_CREATE')
            Opt-Fin 'Punto de restauracion creado'
        }
    },
    @{
        # Solo restaurar: queda para quien lo apago con una version vieja (Herramientas > Restaurar el antivirus). Para apagarlo esta avx, en Gaming.ps1.
        Id = 'av'; Seccion = 'SEGURIDAD'
        Q = '- Desea restaurar el antivirus? (Defender y SmartScreen, si los apago una version vieja de Brio)'
        Hace = 'vuelve a encender Defender y SmartScreen como vienen en Windows.'
        Saltar = { (Respuesta 'av') -ne 'R' }
        R = {
            Opt-Ini 'Antivirus de Windows (restaurar)'
            Av-RegsOn
            Resps (Act 'AV_ON')
            Opt-Fin 'Antivirus y SmartScreen restaurados'
        }
    },
    @{
        Id = 'bl'; Seccion = 'SEGURIDAD'
        Q = '- Desea desactivar BitLocker? (Descifra el disco; con R solo se quita el bloqueo)'
        Hace = 'descifra el disco y evita que Windows lo vuelva a cifrar solo.'
        Favor = 'no te pide la clave de recuperacion si cambias hardware o tocas la BIOS. La velocidad del disco casi no cambia en PCs con procesador moderno.'
        Contra = 'si te roban la PC o el disco, pueden leer tus archivos. Descifrar el disco tarda y mientras tanto la PC puede andar mas lenta. Si tenes Riot Vanguard, se borra: REINICIA LA PC SIN FALTA antes de volver a instalarlo (o abrir VALORANT o LoL), o pueden salir errores y bucles de instalacion.'
        S = {
            Opt-Ini 'BitLocker'
            Resps (Act 'BL_OFF')
            # Para Vanguard solo cuenta si el disco se empezo a descifrar ahora (no el bloqueo de abajo)
            $vgt = $script:OptT
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\BitLocker' 'PreventDeviceEncryption' 'REG_DWORD' '1'
            Opt-Fin 'BitLocker desactivado (el descifrado sigue en segundo plano)'
            Vanguard-Check $vgt
        }
        R = {
            Opt-Ini 'BitLocker (restaurar)'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\BitLocker' 'PreventDeviceEncryption'
            Opt-Fin 'Se quito el bloqueo de BitLocker. Windows puede volver a cifrar el disco por su cuenta'
        }
    },
    @{
        # v1.0.16. v1.0.17: suma la directiva oficial EnableNetbios, que vale para todas las conexiones. El valor de cada placa no alcanza:
        # una VPN (Tailscale, WireGuard) vuelve a crear la suya al conectarse y esa nace con NetBIOS prendido.
        Id = 'llm'; Seccion = 'SEGURIDAD'
        Q = '- Desea apagar LLMNR y NetBIOS? (Protocolos de red viejos que en un WiFi publico se usan para robar contrasenas; pide reiniciar)'
        Hace = 'apaga LLMNR y NetBIOS sobre TCP/IP en todas tus placas de red: dos formas viejas de encontrar PCs por nombre en la red de tu casa, de cuando no habia DNS.'
        Favor = 'en un WiFi publico o compartido, otra PC no puede hacerse pasar por un servidor para que la tuya le mande tu usuario y tu contrasena cifrada (que despues se puede descifrar). Las PCs con Windows moderno de tu casa se siguen encontrando con mDNS.'
        Contra = 'una impresora, un NAS o una PC muy vieja que encontrabas por nombre puede dejar de aparecer: entras con su IP o lo restableces.'
        S = {
            Opt-Ini 'LLMNR y NetBIOS'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableNetbios' 'REG_DWORD' '0'
            foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Tcpip_*' })) {
                Reg-Set ('HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\' + $k.PSChildName) 'NetbiosOptions' 'REG_DWORD' '2'
            }
            Opt-Fin 'LLMNR y NetBIOS apagados (NetBIOS se apaga del todo al reiniciar)'
        }
        R = {
            Opt-Ini 'LLMNR y NetBIOS (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableNetbios'
            # 0 = lo que diga el router (DHCP), el valor de fabrica
            foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Tcpip_*' })) {
                Reg-Set ('HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\' + $k.PSChildName) 'NetbiosOptions' 'REG_DWORD' '0'
            }
            Opt-Fin 'LLMNR y NetBIOS como vienen en Windows (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'hib'; Seccion = 'ALMACENAMIENTO Y MEMORIA'
        Q = '- Desea desactivar la hibernacion? (Libera espacio y apaga el Inicio rapido)'
        Hace = 'apaga la hibernacion y el Inicio rapido (que al apagar deja Windows medio hibernado para prender mas rapido), y borra el archivo de hibernacion (hiberfil.sys).'
        Favor = 'libera varios GB del disco y cada apagado es completo, con menos errores raros.'
        Contra = 'prender la PC desde apagada tarda unos segundos mas. En una notebook, si la bateria se agota la PC se apaga y se pierde lo que tenias abierto.'
        S = {
            Opt-Ini 'Hibernacion'
            Resps (Act 'HIB_OFF')
            Opt-Fin 'Hibernacion desactivada'
        }
        R = {
            Opt-Ini 'Hibernacion (restaurar)'
            Resps (Act 'HIB_ON')
            Opt-Fin 'Hibernacion restaurada'
        }
    },
    @{
        # v1.0.16 (de tiny11): el espacio que Windows aparta para instalar actualizaciones. Se apaga con DISM, sin reiniciar.
        # Con una actualizacion a medio instalar Windows no deja apagarlo: hay que reiniciar y volver a aplicar.
        Id = 'resv'; Seccion = 'ALMACENAMIENTO Y MEMORIA'
        Q = '- Desea apagar el almacenamiento reservado? (Libera unos 7 GB que Windows aparta para las actualizaciones)'
        Hace = 'apaga el espacio que Windows aparta en el disco para instalar actualizaciones (unos 7 GB) y te lo deja libre.'
        Favor = 'ganas unos 7 GB de disco, que se notan en un SSD chico.'
        Contra = 'si el disco esta casi lleno, una actualizacion grande puede no tener lugar para instalarse hasta que liberes espacio.'
        S = {
            Opt-Ini 'Almacenamiento reservado'
            $okRv = $false
            try { Set-WindowsReservedStorageState -State Disabled -ErrorAction Stop | Out-Null; $okRv = $true } catch { }
            if (-not $okRv) {
                & dism.exe /Online /English /Set-ReservedStorageState /State:Disabled 2>&1 | Out-Null
                $okRv = ($LASTEXITCODE -eq 0)
            }
            $estRv = ''; try { $estRv = [string](Get-WindowsReservedStorageState -ErrorAction Stop).ReservedStorageState } catch { }
            Res ($okRv -and ($estRv -ne 'Enabled')) 'almacenamiento reservado apagado'
            if (-not $okRv) { Say '  Si Windows esta instalando una actualizacion, no deja apagarlo: reinicia la PC y volve a aplicar esta opcion.' 'Yellow' }
            Opt-Fin 'Almacenamiento reservado apagado'
        }
        R = {
            Opt-Ini 'Almacenamiento reservado (restaurar)'
            $okRv = $false
            try { Set-WindowsReservedStorageState -State Enabled -ErrorAction Stop | Out-Null; $okRv = $true } catch { }
            if (-not $okRv) {
                & dism.exe /Online /English /Set-ReservedStorageState /State:Enabled 2>&1 | Out-Null
                $okRv = ($LASTEXITCODE -eq 0)
            }
            Res $okRv 'almacenamiento reservado prendido'
            Opt-Fin 'Almacenamiento reservado restaurado'
        }
    },
    @{
        Id = 'mc'; Seccion = 'ALMACENAMIENTO Y MEMORIA'
        Q = '- Desea activar la compresion de memoria? (Viene prendida en Windows; sirve sobre todo con 8 GB de RAM o menos)'
        Hace = 'activa la compresion de memoria: cuando la RAM se llena, Windows comprime lo que no se esta usando y lo deja en la RAM, en vez de mandarlo al disco (archivo de paginacion). Si SysMain estaba apagado lo prende, porque la compresion lo necesita.'
        Favor = 'con 4 a 8 GB de RAM entran mas programas abiertos y hay menos tirones por usar el disco.'
        Contra = 'usa un poco de CPU al comprimir. Con 16 GB o mas casi no cambia nada. No va junto con "Apagar la precarga de programas (SysMain)", que la apaga: si marcas las dos, la app te pregunta cual dejar.'
        S = {
            Opt-Ini 'Compresion de memoria'
            $mm = $false
            try { $mm = [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { }
            # Como estaba antes de que Brio la tocara (compresion y el inicio de SysMain): Restablecer vuelve a eso.
            # Solo se anota si algo va a cambiar, y nunca se pisa lo anotado la primera vez.
            $smAntes = Reg-Leer 'HKLM\SYSTEM\CurrentControlSet\Services\SysMain' 'Start'
            $fa = Join-Path $env:ProgramData 'Brio\compresion_antes.txt'
            if (((-not $mm) -or ($smAntes -and ([int64]$smAntes.Valor -eq 4))) -and (-not (Test-Path -LiteralPath $fa))) {
                try {
                    if (-not (Test-Path -LiteralPath (Split-Path -Parent $fa))) { New-Item -ItemType Directory -Path (Split-Path -Parent $fa) -Force | Out-Null }
                    Set-Content -LiteralPath $fa -Value @(('compresion=' + $(if ($mm) { '1' } else { '0' })), ('sysmain=' + $(if ($smAntes) { [string]$smAntes.Valor } else { '' }))) -Encoding ASCII
                } catch { }
            }
            # La compresion necesita SysMain: se prende primero (si estaba apagado por la opcion SysMain y Prefetch de Gaming)
            Svc 'SysMain' 'auto' '2'
            Svc-Arrancar 'SysMain'
            if ($mm) { Ya-Estaba; Log 'OK' 'ya estaba: compresion de memoria activa' }
            else {
                try { Enable-MMAgent -MemoryCompression -ErrorAction Stop } catch { Log 'FALLO' ('Enable-MMAgent: ' + $_.Exception.Message) }
                $ok = $false
                try { $ok = [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { }
                Res $ok 'compresion de memoria activada'
            }
            Opt-Fin 'Compresion de memoria activa'
        }
        R = {
            # Si Brio la prendio y anoto como estaban la compresion y SysMain, vuelve a eso.
            # Si no hay nada anotado (venia prendida de Windows, o se aplico con una version vieja de Brio), Restablecer la
            # apaga y la tarjeta pasa a "Sin aplicar": es lo que espera quien toca Restablecer. Se vuelve a prender aplicandola.
            Opt-Ini 'Compresion de memoria (restaurar)'
            $fa = Join-Path $env:ProgramData 'Brio\compresion_antes.txt'
            $antes = @{}
            if (Test-Path -LiteralPath $fa) { foreach ($l in @(Get-Content -LiteralPath $fa -ErrorAction SilentlyContinue)) { $i = $l.IndexOf('='); if ($i -gt 0) { $antes[$l.Substring(0, $i)] = $l.Substring($i + 1).Trim() } } }
            $sinNota = ($antes.Count -eq 0)
            if ($sinNota -or ($antes['compresion'] -eq '0')) {
                $mm = $false
                try { $mm = [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { }
                if (-not $mm) { Ya-Estaba; Log 'OK' 'ya estaba: compresion de memoria apagada' }
                else {
                    try { Disable-MMAgent -MemoryCompression -ErrorAction Stop } catch { Log 'FALLO' ('Disable-MMAgent: ' + $_.Exception.Message) }
                    $mm = $true
                    try { $mm = [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { }
                    Res (-not $mm) $(if ($sinNota) { 'compresion de memoria apagada (termina de apagarse al reiniciar)' } else { 'compresion de memoria apagada, como estaba antes de aplicarla (termina de apagarse al reiniciar)' })
                    $script:Reinicio = $true
                }
            }
            $sm = [string]$antes['sysmain']
            if ($sm -match '^[234]$') {
                $modo = @{ '2' = 'auto'; '3' = 'demand'; '4' = 'disabled' }[$sm]
                Svc 'SysMain' $modo $sm
                if ($sm -eq '4') { Svc-Parar 'SysMain' }
            }
            Remove-Item -LiteralPath $fa -Force -ErrorAction SilentlyContinue
            Opt-Fin $(if ($sinNota) { 'Compresion de memoria apagada' } else { 'Compresion de memoria como estaba antes de aplicarla' })
        }
    },
    @{
        # v1.0.17: pedido como "memoria virtual de 16000 a 32000". Se adapta a la RAM y al disco, y guarda lo que habia.
        Id = 'mvf'; Seccion = 'ALMACENAMIENTO Y MEMORIA'
        Q = '- Desea poner la memoria virtual a medida? (Archivo de paginacion fijo segun tu RAM y tu disco, en vez de que Windows lo agrande cuando hace falta)'
        Hace = 'reserva de entrada un archivo de paginacion (pagefile.sys) grande, en vez de dejar que Windows lo agrande recien cuando se llena la RAM: de 16000 a 32000 MB hasta 16 GB de RAM, y de 8000 a 32000 MB con mas. Si el disco no tiene lugar pone menos, o no lo toca.'
        Favor = 'los juegos y programas pesados no se cierran por falta de memoria ni se traban mientras Windows agranda el archivo. Sirve sobre todo con 16 GB de RAM o menos.'
        Contra = 'ocupa entre 8 y 16 GB fijos del disco de Windows. No sube los FPS ni baja el uso de RAM. Se aplica al reiniciar.'
        S = {
            Opt-Ini 'Memoria virtual a medida'
            $fa = Join-Path $env:ProgramData 'Brio\memoria_virtual.txt'
            $hay = Reg-Leer $ClaveMem 'PagingFiles'
            $antes = $(if ($hay) { [string]$hay.Valor } else { '' })
            # Si la tenias en otro disco (a mano), se respeta ese disco
            $disco = $env:SystemDrive.TrimEnd('\')
            if ($antes -match '^([A-Za-z]:)\\pagefile\.sys') { $disco = $Matches[1].ToUpper() }
            $libre = 0; $usa = 0
            try { $libre = [int64]((New-Object IO.DriveInfo $disco).AvailableFreeSpace / 1MB) } catch { }
            # El archivo que ya esta cuenta como lugar disponible: se reemplaza por el nuevo
            try { foreach ($pf in @(Get-CimInstance Win32_PageFileUsage -ErrorAction Stop)) { if ([string]$pf.Name -like ($disco + '*')) { $usa += [int64]$pf.AllocatedBaseSize } } } catch { }
            $med = Medida-MemVirtual $RamGB ($libre + $usa)
            if (-not $med) {
                Say ('  La memoria virtual queda como esta: al disco ' + $disco + ' le quedan ' + [int]($libre / 1024) + ' GB libres y hacen falta por lo menos 32.')
                Log 'SALTADO' ('memoria virtual: ' + $libre + ' MB libres en ' + $disco)
                return
            }
            $nuevo = $disco + '\pagefile.sys ' + $med[0] + ' ' + $med[1]
            # Lo de antes se anota una sola vez (Restablecer vuelve a eso); "puesto" es lo que puso Brio
            $orig = $antes
            if (Test-Path -LiteralPath $fa) { foreach ($l in @(Get-Content -LiteralPath $fa -ErrorAction SilentlyContinue)) { if ($l -like 'antes=*') { $orig = $l.Substring(6) } } }
            try {
                if (-not (Test-Path -LiteralPath (Split-Path -Parent $fa))) { New-Item -ItemType Directory -Path (Split-Path -Parent $fa) -Force | Out-Null }
                Set-Content -LiteralPath $fa -Value @(('antes=' + $orig), ('puesto=' + $nuevo)) -Encoding ASCII -ErrorAction Stop
            } catch { Log 'FALLO' ('no se pudo anotar la memoria virtual de antes: ' + $_.Exception.Message); Res $false 'anotar la memoria virtual que habia'; Opt-Fin 'Memoria virtual a medida'; return }
            Reg-Set $ClaveMem 'PagingFiles' 'REG_MULTI_SZ' $nuevo
            Opt-Fin ('Memoria virtual de ' + $med[0] + ' a ' + $med[1] + ' MB en ' + $disco + ' (se aplica al reiniciar)')
        }
        R = {
            Opt-Ini 'Memoria virtual a medida (restaurar)'
            $fa = Join-Path $env:ProgramData 'Brio\memoria_virtual.txt'
            $orig = ''
            if (Test-Path -LiteralPath $fa) { foreach ($l in @(Get-Content -LiteralPath $fa -ErrorAction SilentlyContinue)) { if ($l -like 'antes=*') { $orig = $l.Substring(6) } } }
            # Sin nada anotado: que la maneje Windows, como viene de fabrica
            if (-not $orig) { $orig = '?:\pagefile.sys' }
            Reg-Set $ClaveMem 'PagingFiles' 'REG_MULTI_SZ' $orig
            if ($script:OptF -eq 0) { Remove-Item -LiteralPath $fa -Force -ErrorAction SilentlyContinue }
            Opt-Fin 'Memoria virtual como estaba antes (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'ofb'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea apagar el Inicio rapido de Office? (Office deja de precargarse en la RAM al prender la PC)'
        Hace = 'apaga las tareas "Office Startup Boost" que precargan Word, Excel y PowerPoint al iniciar sesion. Si no tenes Office, no cambia nada.'
        Favor = 'la RAM que Office ocupaba de fondo queda libre (decenas a cientos de MB, segun la version).'
        Contra = 'la primera vez que abris Word, Excel o PowerPoint tarda un poco mas. Una actualizacion grande de Office puede volver a prenderlo.'
        S = {
            Opt-Ini 'Inicio rapido de Office'
            foreach ($t in $TareasOffice) { Tarea $t 'disable' }
            Opt-Fin 'Inicio rapido de Office apagado'
        }
        R = {
            Opt-Ini 'Inicio rapido de Office (restaurar)'
            foreach ($t in $TareasOffice) { Tarea $t 'enable' }
            Opt-Fin 'Inicio rapido de Office restaurado'
        }
    },
    @{
        Id = 'rc'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea desactivar Recall? (Capturas de pantalla con IA; solo en PCs Copilot+)'
        Hace = 'apaga Recall, que saca capturas de lo que haces para buscarlo con IA.'
        Favor = 'mas privacidad y menos uso de disco y CPU.'
        Contra = 'perdes esa busqueda por capturas; solo existe en PCs Copilot+.'
        S = {
            Opt-Ini 'Recall'
            Say '  Revisando si Recall existe en esta PC, un momento...'
            $c = Act 'RECALL_OFF'
            if (($c -ge 2) -and ($c -lt 5)) {
                Log 'OMITIDO' 'Recall no existe en esta PC: no se toco nada'
                Say '  Recall no existe en esta PC, no se toco nada.' 'Yellow'
                return
            }
            if ($c -lt 5) { Resps $c }
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 'REG_DWORD' '1'
            Reg-Set 'HKCU\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 'REG_DWORD' '1'
            Opt-Fin 'Recall desactivado'
        }
        R = {
            Opt-Ini 'Recall (restaurar)'
            Say '  Revisando si Recall existe en esta PC, un momento...'
            $c = Act 'RECALL_ON'
            if (($c -ge 2) -and ($c -lt 5)) {
                Log 'OMITIDO' 'Recall no existe en esta PC: no se toco nada'
                Say '  Recall no existe en esta PC, no se toco nada.' 'Yellow'
                return
            }
            if ($c -lt 5) { Resps $c }
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis'
            Reg-Del 'HKCU\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis'
            Opt-Fin 'Recall restaurado'
        }
    },
    @{
        # v1.0.15: vuelve a incluir el sonido de inicio (en v1.0.13 se habia separado en sns). Con una sola parte aplicada sale "Desactualizada".
        Id = 'sch'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea silenciar los sonidos de Windows? (Tambien el de inicio; deja solo conectar y desconectar dispositivos, como un USB)'
        Hace = 'silencia los sonidos de aviso de Windows y el que hace al prender la PC; quedan solo los de conectar y desconectar dispositivos.'
        Favor = 'no te suenan avisos en medio de una partida o un stream, y la PC prende en silencio.'
        Contra = 'no escuchas las alertas del sistema.'
        S = {
            Opt-Ini 'Sonidos de Windows'
            Resps (Act 'SND_OFF')
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation' 'DisableStartupSound' 'REG_DWORD' '1'
            Opt-Fin 'Sonidos de Windows y de inicio silenciados (solo quedan conectar y desconectar dispositivos)'
        }
        R = {
            Opt-Ini 'Sonidos de Windows (restaurar)'
            Resps (Act 'SND_ON')
            # Windows 10 viene sin sonido de inicio (1) y Windows 11 con sonido (0): se deja como viene en cada uno
            $ini = $(if (($script:Build -gt 0) -and ($script:Build -lt 22000)) { '1' } else { '0' })
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation' 'DisableStartupSound' 'REG_DWORD' $ini
            Opt-Fin 'Sonidos de Windows y de inicio restaurados (Predeterminado de Windows)'
        }
    },
    @{
        # v1.0.13: las transparencias pasaron a su propia opcion (trn)
        Id = 'fx'; Seccion = 'EFECTOS VISUALES Y FLUIDEZ'
        Q = '- Desea reducir los efectos visuales? (Sin animaciones, sombras ni atenuados)'
        Hace = 'quita animaciones, sombras y atenuados de ventanas, menus y la barra de tareas.'
        Favor = 'Windows se siente mas rapido y usa un poco menos la placa de video.'
        Contra = 'Windows se ve mas simple.'
        S = {
            Opt-Ini 'Efectos visuales'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewAlphaSelect' 'REG_DWORD' '0'
            # Las miniaturas (IconsOnly) son de "Iconos en vez de miniaturas" (thm): esta opcion no las toca para no pisarla
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Control Panel\Desktop\WindowMetrics' 'MinAnimate' 'REG_SZ' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\DWM' 'AlwaysHibernateThumbnails' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 'REG_DWORD' '3'
            if ($script:OptT -gt 0) { Resps (Act 'SPI' 'P:0x1043:0;P:0x1015:0;P:0x1017:0;P:0x1003:0;P:0x1007:0;A:0;P:0x1005:1;U:0x0025:1;P:0x101B:0;P:0x1025:1;U:0x004B:1;P:0x200B:2;') }
            Opt-Fin 'Efectos visuales reducidos'
        }
        R = {
            Opt-Ini 'Efectos visuales (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewAlphaSelect' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Control Panel\Desktop\WindowMetrics' 'MinAnimate' 'REG_SZ' '1'
            Reg-Del 'HKCU\Software\Microsoft\Windows\DWM' 'AlwaysHibernateThumbnails'
            Reg-Set 'HKCU\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 'REG_DWORD' '0'
            if ($script:OptT -gt 0) { Resps (Act 'SPI' 'P:0x1043:1;P:0x1015:1;P:0x1017:1;P:0x1003:1;P:0x1007:1;A:1;P:0x1005:1;U:0x0025:1;P:0x101B:1;P:0x1025:1;U:0x004B:1;P:0x200B:2;') }
            Opt-Fin 'Efectos visuales restaurados'
        }
    },
    @{
        Id = 'trn'; Seccion = 'EFECTOS VISUALES Y FLUIDEZ'
        Q = '- Desea quitar las transparencias? (Barra de tareas, Inicio y ventanas sin efecto de vidrio)'
        Hace = 'apaga los efectos de transparencia de la barra de tareas, el Inicio y las ventanas.'
        Favor = 'la placa de video trabaja un poco menos, sobre todo con graficos integrados.'
        Contra = 'Windows se ve mas plano.'
        S = {
            Opt-Ini 'Transparencias'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 'REG_DWORD' '0'
            Opt-Fin 'Transparencias apagadas'
        }
        R = {
            Opt-Ini 'Transparencias (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 'REG_DWORD' '1'
            Opt-Fin 'Transparencias restauradas'
        }
    },
    @{
        Id = 'et'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea agregar Finalizar tarea al clic derecho de la barra? (Cierra programas trabados)'
        Hace = 'agrega Finalizar tarea al clic derecho de la barra de tareas.'
        Favor = 'cerras un juego o programa trabado sin abrir el Administrador de tareas.'
        Contra = 'ninguno.'
        Saltar = {
            # Finalizar tarea en la barra existe desde Windows 11 22H2 (build 22621)
            if (($script:Build -gt 0) -and ($script:Build -lt 22621)) { Log 'SALTADO' ('Finalizar tarea: necesita Windows 11 22H2 o mas nuevo - build ' + $script:Build); return $true }
            return $false
        }
        S = {
            Opt-Ini 'Finalizar tarea'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 'REG_DWORD' '1'
            Opt-Fin 'Finalizar tarea agregado al clic derecho'
        }
        R = {
            Opt-Ini 'Finalizar tarea (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 'REG_DWORD' '0'
            Opt-Fin 'Finalizar tarea quitado del clic derecho'
        }
    },
    @{
        # Menu clasico: claves vacias en HKCU tapan el menu nuevo de Windows 11 (solo para tu usuario). R borra esas claves.
        # Desde la actualizacion de noviembre de 2026 (24H2, 25H2 y 26H2) el menu nuevo usa otra clase: hacen falta las dos.
        Id = 'cmc'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea volver al menu del clic derecho clasico? (Windows 11: todas las opciones de una, sin "Mostrar mas opciones")'
        Hace = 'en Windows 11, el clic derecho en el Explorador y el escritorio vuelve a mostrar el menu completo de siempre, sin tener que tocar "Mostrar mas opciones". Tapa las dos versiones del menu nuevo (tambien la que llego con la actualizacion de noviembre de 2026). Solo cambia tu usuario y reinicia el Explorador.'
        Favor = 'llegas de una a las opciones de tus programas (7-Zip, WinRAR, editores) sin un clic de mas.'
        Contra = 'se pierde el menu nuevo con los iconos de copiar, pegar y renombrar arriba. La barra de tareas parpadea un momento al aplicarlo. Si una actualizacion de Windows lo vuelve a cambiar, Shift + clic derecho sigue abriendo el menu clasico.'
        Saltar = {
            if (($script:Build -gt 0) -and ($script:Build -lt 22000)) { Log 'SALTADO' ('Menu del clic derecho clasico: necesita Windows 11 - build ' + $script:Build); return $true }
            return $false
        }
        S = {
            Opt-Ini 'Menu del clic derecho clasico'
            foreach ($cl in $ClsidMenuNuevo) { Reg-Set ('HKCU\Software\Classes\CLSID\' + $cl + '\InprocServer32') '' 'REG_SZ' '' }
            if ($script:OptT -gt 0) { Act 'EXPLORER_RESTART' | Out-Null }
            Opt-Fin 'Menu del clic derecho clasico activo'
        }
        R = {
            Opt-Ini 'Menu del clic derecho clasico (restaurar)'
            $base = 'HKCU\Software\Classes\CLSID'
            $habia = @($ClsidMenuNuevo | Where-Object { Reg-Existe ($base + '\' + $_) })
            if ($habia.Count -eq 0) { Ya-Estaba; Log 'OK' 'ya no existian las claves del menu clasico' }
            else {
                foreach ($cl in $habia) {
                    $k = $null
                    try { $k = Reg-Abrir $base 'borrar'; $k.DeleteSubKeyTree($cl, $false) } catch { Log 'INFO' ('no se pudo borrar la clave del menu clasico ' + $cl + ': ' + $_.Exception.Message) } finally { if ($k) { $k.Dispose() } }
                    Res (-not (Reg-Existe ($base + '\' + $cl))) ('clave del menu clasico borrada (' + $cl + ')')
                }
                Act 'EXPLORER_RESTART' | Out-Null
            }
            Opt-Fin 'Menu del clic derecho de Windows 11 restaurado'
        }
    },
    @{
        # Nunca va en un perfil: se pierden tambien los avisos del antivirus
        Id = 'ntt'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea apagar TODAS las notificaciones? (Ninguna, ni las del antivirus; el antivirus sigue protegiendo igual)'
        Hace = 'ningun aviso emergente vuelve a aparecer: ni de las apps, ni de Windows, ni de Seguridad de Windows (el antivirus), ni en la pantalla de bloqueo. El antivirus sigue andando igual, solo que no avisa. Lo unico que queda es el aviso de Windows Update antes de reiniciar la PC, para que no pierdas lo que tenes abierto.'
        Favor = 'nada te tapa la pantalla, nunca.'
        Contra = 'si el antivirus bloquea o borra un archivo no te enteras: lo ves en Seguridad de Windows > Historial de proteccion. Tampoco ves los avisos de Discord, el correo ni el celular. Los carteles que dibuja un programa por su cuenta (por ejemplo Steam, o un antivirus de otra marca) se apagan desde ese programa.'
        S = {
            Opt-Ini 'Todas las notificaciones'
            $pn = 'HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications'; $pp = 'HKCU\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'
            # Si los avisos de las apps ya estaban apagados con "Desactivar las notificaciones" (Gaming), al restablecer esta opcion quedan como estaban
            $marca = Join-Path $env:ProgramData 'Brio\ntt_avisos.txt'
            if ((-not (Reg-Igual (Reg-Leer $pp 'NoToastApplicationNotification') '1' '')) -and (Reg-Igual (Reg-Leer $pn 'ToastEnabled') '0' '')) { New-Item -ItemType Directory -Path (Split-Path -Parent $marca) -Force -ErrorAction SilentlyContinue | Out-Null; Set-Content -LiteralPath $marca -Value 'si' -Encoding ASCII }
            Reg-Set $pn 'ToastEnabled' 'REG_DWORD' '0'
            # Las politicas oficiales de Windows para esto (las mismas del Editor de directivas de grupo)
            Reg-Set $pp 'NoToastApplicationNotification' 'REG_DWORD' '1'
            Reg-Set $pp 'NoToastApplicationNotificationOnLockScreen' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'TaskbarNoNotification' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.SecurityAndMaintenance' 'Enabled' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' 'DisableNotifications' 'REG_DWORD' '1'
            # 1 = sin avisos de Windows Update, menos el de reinicio
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetUpdateNotificationLevel' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'UpdateNotificationLevel' 'REG_DWORD' '1'
            Opt-Fin 'Todas las notificaciones apagadas (se termina de aplicar al reiniciar)'
        }
        R = {
            Opt-Ini 'Todas las notificaciones (restaurar)'
            $pp = 'HKCU\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'
            $marca = Join-Path $env:ProgramData 'Brio\ntt_avisos.txt'
            if (Test-Path -LiteralPath $marca) { Log 'INFO' 'los avisos de las apps siguen apagados por "Desactivar las notificaciones"'; Remove-Item -LiteralPath $marca -Force -ErrorAction SilentlyContinue }
            else { Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled' }
            Reg-Del $pp 'NoToastApplicationNotification'
            Reg-Del $pp 'NoToastApplicationNotificationOnLockScreen'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'TaskbarNoNotification'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.SecurityAndMaintenance' 'Enabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' 'DisableNotifications'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetUpdateNotificationLevel'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'UpdateNotificationLevel'
            Opt-Fin 'Notificaciones restauradas (se termina de aplicar al reiniciar)'
        }
    },
    @{
        Id = 'cal'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea quitar el calendario del reloj? (La fecha y hora se siguen viendo, pero al tocarlas no se abre nada)'
        Hace = 'la fecha y la hora de la barra se siguen viendo, pero al tocarlas ya no se abre el calendario ni el centro de notificaciones.'
        Favor = 'no se abre el panel sin querer en medio de una partida y la barra queda igual.'
        Contra = 'no ves el calendario ni el historial de notificaciones; Win + N tampoco lo abre.'
        S = {
            Opt-Ini 'Calendario del reloj'
            if (($script:Build -gt 0) -and ($script:Build -lt 22000)) {
                Log 'OMITIDO' 'en Windows 10 el calendario del reloj no se puede quitar: no se toco nada'
                Say '  En Windows 10 el calendario del reloj no se puede quitar, no se toco nada.' 'Yellow'
                return
            }
            Reg-Set 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableNotificationCenter' 'REG_DWORD' '1'
            if ($script:OptT -gt 0) { Act 'EXPLORER_RESTART' | Out-Null }
            Opt-Fin 'Calendario quitado del reloj: la fecha y hora se siguen viendo'
        }
        R = {
            Opt-Ini 'Calendario del reloj (restaurar)'
            Reg-Del 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableNotificationCenter'
            if ($script:OptT -gt 0) { Act 'EXPLORER_RESTART' | Out-Null }
            Opt-Fin 'Calendario del reloj restaurado'
        }
    },
    @{
        Id = 'apps'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea bloquear las apps de la Store en segundo plano? (Ahorra RAM; Xbox, Game Bar, Minecraft y Vincular con el telefono quedan afuera)'
        Hace = 'no deja que las apps de la Store sigan corriendo cuando no las usas. La app de Xbox, la Game Bar, Gaming Services, Minecraft y Vincular con el telefono siguen pudiendo correr en segundo plano.'
        Favor = 'ahorra RAM y CPU.'
        Contra = 'algunas apps no te avisan de nada hasta que las abris.'
        S = {
            Opt-Ini 'Apps en segundo plano'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground' 'REG_DWORD' '2'
            # Excepcion por app: Game Pass, las invitaciones de Xbox, la Game Bar y el celular (Vincular con el telefono) siguen andando
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground_ForceAllowTheseApps' 'REG_MULTI_SZ' ($XboxFondo + '|' + $CelularFondo)
            Opt-Fin 'Apps de la Store bloqueadas en segundo plano (menos Xbox, Minecraft y Vincular con el telefono)'
        }
        R = {
            Opt-Ini 'Apps en segundo plano (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground_ForceAllowTheseApps'
            Opt-Fin 'Apps de la Store restauradas en segundo plano'
        }
    },
    @{
        Id = 'ini'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea apagar las apps basura de inicio? (Las que se abren solas al prender la PC; no toca drivers, perifericos ni Wallpaper Engine)'
        Hace = 'apaga los programas que se abren solos al prender la PC (Discord, Spotify, Steam, Epic, Teams, OneDrive, Edge y parecidos). Apaga tambien el icono de Seguridad de Windows de la bandeja (el antivirus sigue protegiendo igual). No toca lo de Windows, drivers, paneles de mouse, teclado, auriculares y RGB (Logitech, Razer, SteelSeries Sonar, Corsair...), Wallpaper Engine, otros antivirus, VPN, antitrampas ni los programas de la Suite Optimizada.'
        Favor = 'la PC prende mas rapido y queda mas RAM libre.'
        Contra = 'esos programas ya no se abren solos: los abris vos cuando los necesitas.'
        S = {
            Opt-Ini 'Apps de inicio'
            Resps (Act 'INICIO_OFF')
            Opt-Fin 'Apps basura de inicio apagadas'
        }
        R = {
            Opt-Ini 'Apps de inicio (restaurar)'
            Resps (Act 'INICIO_ON')
            Opt-Fin 'Apps de inicio restauradas'
        }
    },
    @{
        Id = 'tel'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea reducir la telemetria? (Apaga el envio de datos de uso a Microsoft sin cortar las actualizaciones)'
        Hace = 'apaga el servicio de telemetria (DiagTrack) y sus tareas programadas (diagnostico de discos y de energia, cola de errores, medicion de inicio y mapas). Deja los datos de diagnostico en el nivel que Windows necesita para seguir ofreciendo las versiones nuevas, como la 26H2.'
        Favor = 'menos datos enviados a Microsoft y menos procesos de fondo usando disco y CPU, sin perder las actualizaciones.'
        Contra = 'no corta todos los datos: es el punto medio para seguir recibiendo lo nuevo. El Administrador de tareas deja de medir el impacto de inicio de los programas.'
        S = {
            Opt-Ini 'Telemetria'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry'
            Reg-Del 'HKCU\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 'REG_DWORD' '3'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'DoNotShowFeedbackNotifications' 'REG_DWORD' '1'
            Svc 'DiagTrack' 'disabled' '4'
            Svc-Parar 'DiagTrack'
            foreach ($t in $TareasTelemetria) { Tarea $t 'disable' }
            # El evaluador de compatibilidad decide si Windows Update te ofrece la version nueva (26H2): se deja prendido
            Tarea $TareaAppraiser 'enable'
            # Sin gpupdate /force: las politicas van directo al registro y Windows las lee igual (gpupdate tardaba 5 a 15 s)
            Opt-Fin 'Telemetria reducida'
        }
        R = {
            Opt-Ini 'Telemetria (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'DoNotShowFeedbackNotifications'
            Svc 'DiagTrack' 'auto' '2'
            Svc-Arrancar 'DiagTrack'
            foreach ($t in $TareasTelemetria) { Tarea $t 'enable' }
            Opt-Fin 'Telemetria restaurada'
        }
    },
    @{
        # v1.0.13: ocultar el boton Vista de tareas paso a su propia opcion (tvb)
        Id = 'wg'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea desactivar los Widgets? (Panel de clima y noticias)'
        Hace = 'borra el panel de Widgets (en Windows 10, apaga Noticias e intereses).'
        Favor = 'menos procesos y menos RAM, y la barra queda mas limpia.'
        Contra = 'perdes el panel de clima y noticias.'
        S = {
            Opt-Ini 'Widgets'
            # En Windows 10 el panel de clima y noticias se llama "Noticias e intereses" y se apaga con otra clave (no es una app aparte).
            if (($script:Build -gt 0) -and ($script:Build -lt 22000)) {
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds' 'REG_DWORD' '0'
                Reg-Soft 'HKCU\Software\Microsoft\Windows\CurrentVersion\Feeds' 'ShellFeedsTaskbarViewMode' 'REG_DWORD' '2'
                if ($script:OptT -gt 0) { Act 'EXPLORER_RESTART' | Out-Null }
                Opt-Fin 'Noticias e intereses desactivado'
                return
            }
            Reg-Soft 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 'REG_DWORD' '0'
            Resps (Act 'WIDGETS_OFF')
            Opt-Fin 'Widgets desactivados'
        }
        R = {
            Opt-Ini 'Widgets (restaurar)'
            if (($script:Build -gt 0) -and ($script:Build -lt 22000)) {
                Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds'
                Reg-Soft 'HKCU\Software\Microsoft\Windows\CurrentVersion\Feeds' 'ShellFeedsTaskbarViewMode' 'REG_DWORD' '0'
                if ($script:OptT -gt 0) { Act 'EXPLORER_RESTART' | Out-Null }
                Opt-Fin 'Noticias e intereses restaurado'
                return
            }
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests'
            Resps (Act 'WIDGETS_ON')
            Opt-Fin 'Widgets restaurados'
        }
    },
    @{
        Id = 'tvb'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea ocultar el boton Vista de tareas de la barra? (Win+Tab sigue andando)'
        Hace = 'oculta el boton Vista de tareas (ventanas abiertas y escritorios) de la barra de tareas.'
        Favor = 'la barra queda mas limpia.'
        Contra = 'la Vista de tareas la abris con Win+Tab.'
        S = {
            Opt-Ini 'Boton Vista de tareas'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton' 'REG_DWORD' '0'
            Opt-Fin 'Boton Vista de tareas oculto'
        }
        R = {
            Opt-Ini 'Boton Vista de tareas (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton' 'REG_DWORD' '1'
            Opt-Fin 'Boton Vista de tareas restaurado'
        }
    },
    @{
        Id = 'do'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea dejar de repartir actualizaciones a otras PCs? (Optimizacion de entrega)'
        Hace = 'apaga la Optimizacion de distribucion entre PCs: tu PC baja las actualizaciones solo de los servidores de Microsoft y deja de compartir partes de ellas con otras PCs de internet o de tu red.'
        Favor = 'no gasta tu subida de internet en mandar actualizaciones a otros y hay menos riesgo de lag en partidas.'
        Contra = 'si tenes varias PCs en casa, cada una baja las actualizaciones por su cuenta en vez de pasarselas entre ellas.'
        S = {
            Opt-Ini 'Optimizacion de entrega'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 'REG_DWORD' '0'
            Opt-Fin 'Tu PC ya no reparte actualizaciones a otras PCs'
        }
        R = {
            Opt-Ini 'Optimizacion de entrega (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode'
            Opt-Fin 'Optimizacion de entrega restaurada'
        }
    },
    @{
        Id = 'wud'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea que Windows Update no instale drivers? (Asi no te cambia el driver de la placa de video que elegiste; los instalas vos)'
        Hace = 'Windows Update deja de instalar drivers.'
        Favor = 'no te cambia el driver de video que elegiste ni te pone drivers viejos.'
        Contra = 'los drivers los actualizas vos, desde la app de NVIDIA, AMD o el fabricante.'
        S = {
            Opt-Ini 'Drivers por Windows Update'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 'REG_DWORD' '0'
            Opt-Fin 'Windows Update ya no instala drivers'
        }
        R = {
            Opt-Ini 'Drivers por Windows Update (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 'REG_DWORD' '1'
            Opt-Fin 'Windows Update vuelve a instalar drivers'
        }
    },
    @{
        Id = 'wup'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea poder pausar las actualizaciones de Windows por mucho tiempo? (Vos elegis hasta cuando, en Windows Update)'
        Hace = 'te deja elegir en Windows Update una pausa de muchos anos.'
        Favor = 'no se actualiza ni reinicia en un torneo o una partida importante.'
        Contra = 'si la dejas pausada mucho tiempo, te perdes parches de seguridad.'
        S = {
            Opt-Ini 'Pausa larga de actualizaciones'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'FlightSettingsMaxPauseDays' 'REG_DWORD' '7300'
            Say '  En Windows Update, abri la lista de Pausar actualizaciones y elegi hasta cuando. Acordate de reanudarlas cada tanto por seguridad.'
            Opt-Fin 'Ya podes pausar las actualizaciones por mucho tiempo desde Windows Update'
        }
        R = {
            Opt-Ini 'Pausa larga de actualizaciones (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'FlightSettingsMaxPauseDays'
            Opt-Fin 'Pausa de actualizaciones vuelve al maximo normal de Windows'
        }
    },
    @{
        # v1.0.13: "Anuncios, sugerencias y Bing" se dividio en ad (anuncios y sugerencias) y bng (Bing y busqueda web)
        Id = 'ad'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea quitar anuncios y sugerencias? (Inicio, pantalla de bloqueo y Configuracion; sin apps que se instalan solas)'
        Hace = 'quita anuncios, el ID de publicidad, apps sugeridas y las que instalan solas Microsoft y el fabricante, las recomendaciones del Inicio (tambien las paginas web), las apps que ofrece el menu Compartir, la bienvenida de Windows y la de Copilot al entrar, los consejos de Windows, los avisos de tu cuenta de Microsoft, la pantalla para terminar de configurar la PC, los avisos de OneDrive en el Explorador y las ofertas personalizadas. Tambien bloquea que te instalen apps de la Store en esta PC desde la web y, si tu PC no cumple los requisitos de Windows 11, saca el aviso de requisitos no cumplidos.'
        Favor = 'Inicio mas limpio y ya no aparecen apps nuevas por su cuenta.'
        Contra = 'el Inicio ya no muestra recomendaciones ni las apps que mas usas. Tampoco podes mandar apps de la Store a esta PC desde la web o desde otro dispositivo.'
        S = {
            Opt-Ini 'Anuncios y sugerencias'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 'REG_DWORD' '0'
            foreach ($n in $ClavesAnuncios) { Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' $n 'REG_DWORD' '0' }
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_AccountNotifications' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 'REG_DWORD' '1'
            # Privacidad > Recomendaciones y ofertas: ofertas personalizadas, lista de idiomas e "Mejorar Inicio y busqueda"
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Control Panel\International\User Profile' 'HttpAcceptLanguageOptOut' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 'REG_DWORD' '0'
            # v1.0.16, lo que suma tiny11: avisos de la cuenta (OneDrive, Microsoft 365), apps que te mandan desde la web y la lista guardada de apps sugeridas
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\PushToInstall' 'DisablePushToInstall' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'FeatureManagementEnabled' 'REG_DWORD' '0'
            # v1.0.17: lo que sumo Windows 11 24H2 y 25H2: la bienvenida de Windows y la de Copilot al entrar, las paginas web sugeridas del Inicio y las apps del menu Compartir
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableGetStarted' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCopilotPinScreen' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'HideRecommendedPersonalizedSites' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\ShareSheet' 'DisableShareAppPromotions' 'REG_DWORD' '1'
            # La pantalla "Terminemos de configurar tu PC" (vuelve sola cada tanto) y los avisos de OneDrive adentro del Explorador
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 'REG_DWORD' '0'
            foreach ($tn in (Tareas-Consejos)) { Tarea $tn 'disable' }   # la que baja los consejos y promociones que muestra Windows
            $sugK = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SuggestedApps'
            if (Test-Path -LiteralPath $sugK) { Remove-Item -LiteralPath $sugK -Recurse -Force -ErrorAction SilentlyContinue; Res (-not (Test-Path -LiteralPath $sugK)) 'borrada la lista guardada de apps sugeridas' }
            # El aviso "No se cumplen los requisitos del sistema" (escritorio y Configuracion): solo aparece en PCs no compatibles; en las demas no cambia nada
            Reg-Set 'HKCU\Control Panel\UnsupportedHardwareNotificationCache' 'SV1' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Control Panel\UnsupportedHardwareNotificationCache' 'SV2' 'REG_DWORD' '0'
            Opt-Fin 'Anuncios y sugerencias quitados'
        }
        R = {
            Opt-Ini 'Anuncios y sugerencias (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 'REG_DWORD' '1'
            foreach ($n in $ClavesAnuncios) { Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' $n 'REG_DWORD' '1' }
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_AccountNotifications' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Control Panel\International\User Profile' 'HttpAcceptLanguageOptOut' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\PushToInstall' 'DisablePushToInstall'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableGetStarted'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCopilotPinScreen'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'HideRecommendedPersonalizedSites'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\ShareSheet' 'DisableShareAppPromotions'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 'REG_DWORD' '1'
            foreach ($tn in (Tareas-Consejos)) { Tarea $tn 'enable' }
            # Sin el valor, Windows usa el suyo (no siempre es 1, por eso no se escribe)
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'FeatureManagementEnabled'
            # Sin los valores, Windows vuelve a calcular si tu PC cumple los requisitos
            Reg-Del 'HKCU\Control Panel\UnsupportedHardwareNotificationCache' 'SV1'
            Reg-Del 'HKCU\Control Panel\UnsupportedHardwareNotificationCache' 'SV2'
            Opt-Fin 'Anuncios y sugerencias restaurados'
        }
    },
    @{
        Id = 'bng'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea quitar Bing y la busqueda web del Inicio? (El Inicio busca solo en tu PC)'
        Hace = 'saca Bing, Cortana, las sugerencias web y de la Store, los destacados y el historial de busqueda de la busqueda del Inicio.'
        Favor = 'la busqueda del Inicio es solo de tu PC, mas rapida y sin publicidad.'
        Contra = 'la busqueda del Inicio ya no busca en internet.'
        S = {
            Opt-Ini 'Bing y busqueda web'
            Reg-Set 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCloudSearch' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'ConnectedSearchUseWeb' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsMSACloudSearchEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsAADCloudSearchEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 'REG_DWORD' '0'
            # Recomendados de la Microsoft Store y "destacados" al buscar
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDeviceSearchHistoryEnabled' 'REG_DWORD' '0'
            # Busqueda > "Mostrar resultados de busqueda sugeridos": Busquedas web y Microsoft Store
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsWebSuggestionsEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsStoreSuggestionsEnabled' 'REG_DWORD' '0'
            Opt-Fin 'Bing y busqueda web quitados del Inicio'
        }
        R = {
            Opt-Ini 'Bing y busqueda web (restaurar)'
            Reg-Del 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCloudSearch'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'ConnectedSearchUseWeb'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsMSACloudSearchEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsAADCloudSearchEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDeviceSearchHistoryEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsWebSuggestionsEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsStoreSuggestionsEnabled' 'REG_DWORD' '1'
            Opt-Fin 'Bing y busqueda web restaurados'
        }
    },
    @{
        Id = 'sv'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        # v1.0.13: solo servicios. Internet Explorer, Fax y Escaner y el Media Player viejo los quitan "old" (con restablecer) y "dold".
        Q = '- Desea apagar servicios poco usados? (Fax, mapas sin conexion, modo demo de tienda y reportes de error)'
        Hace = 'apaga los servicios de Fax, de mapas sin conexion (MapsBroker), el modo demo de las tiendas (RetailDemo) y el de reportes de error (WerSvc). La ubicacion no se toca: eso lo hace "Apagar la ubicacion de Windows". Internet Explorer, Fax y Escaner y el Media Player viejo los quita "Quitar componentes viejos".'
        Favor = 'menos servicios cargados en Windows.'
        Contra = 'no podes mandar faxes desde Windows, los mapas sin conexion no se actualizan y Windows no junta informes de errores.'
        S = {
            Opt-Ini 'Servicios que casi nadie usa'
            Svc 'Fax' 'disabled' '4'
            Svc 'MapsBroker' 'disabled' '4'
            Svc 'RetailDemo' 'disabled' '4'
            Svc 'WerSvc' 'disabled' '4'
            Opt-Fin 'Servicios que casi nadie usa desactivados (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Servicios que casi nadie usa (restaurar)'
            Svc 'Fax' 'demand' '3'
            Svc 'MapsBroker' 'delayed-auto' '2'
            Svc 'RetailDemo' 'demand' '3'
            # Hasta v1.0.15 esta opcion tambien apagaba la ubicacion: vuelve, salvo que la haya apagado "Apagar la ubicacion de Windows"
            if ((Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' -ErrorAction SilentlyContinue).DisableLocation -ne 1) { Svc 'lfsvc' 'demand' '3' }
            Svc 'WerSvc' 'demand' '3'
            # Hasta v1.0.13 esta opcion tambien apagaba esas funciones: vuelven, salvo que las haya quitado "old" o "dold" (su restablecer las devuelve)
            if (-not ((Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\old_apagado.txt')) -or (Test-Path -LiteralPath (Join-Path $env:ProgramData 'Brio\sv_dold.txt')))) {
                Say '  Reactivando las funciones de Windows que apagaban las versiones viejas, un momento...'
                Resps (Act 'FUN_ON')
            }
            Opt-Fin 'Servicios restaurados (algunos se aplican al reiniciar)'
        }
    },
    @{
        Id = 'sma'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea que los servicios arranquen solo cuando hacen falta? (Inicio manual en vez de quedar abiertos todo el dia; no toca seguridad, antitrampas, red ni audio)'
        Hace = 'pasa de inicio automatico a manual los servicios que elijas en una lista, de los que no hace falta tener abiertos todo el dia: el contador de uso de datos, el de almacenamiento, la reproduccion automatica, la VPN de Windows y, si los tenes, los actualizadores y la telemetria de Adobe, Origin, Intel, AMD, HP y Dell. Windows o el programa los prende solo cuando los necesita. En la misma lista podes devolver uno solo. No apaga ninguno y no toca la seguridad, los antitrampas, la red, el audio ni los drivers.'
        Favor = 'menos procesos y menos RAM desde que prendes la PC, sin perder ninguna funcion.'
        Contra = 'al enchufar un pendrive puede no salir el cartel que pregunta que hacer (lo abris desde el Explorador), y Configuracion cuenta los datos usados solo mientras ese servicio esta abierto.'
        S = {
            Opt-Ini 'Servicios a pedido'
            $f = Pedido-Archivo
            $ya = @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue)
            foreach ($n in (Svc-Lista 'sma')) {
                $p = Svc-Inicio $n
                # Solo los que hoy son automaticos: uno apagado o manual queda como esta
                if ((-not $p) -or ([int]$p.Start -ne 2)) { continue }
                if (@($ya | Where-Object { $_ -like ($n + '|*') }).Count -eq 0) {
                    New-Item -ItemType Directory -Path (Split-Path -Parent $f) -Force -ErrorAction SilentlyContinue | Out-Null
                    Add-Content -LiteralPath $f -Value ($n + '|' + $(if ($p.PSObject.Properties['DelayedAutostart'] -and ([int]$p.DelayedAutostart -eq 1)) { 'delayed-auto' } else { 'auto' }))
                }
                Svc $n 'demand' '3'
                # La VPN no se corta ahora: queda para el proximo arranque
                if ($n -ne 'RasMan') { Svc-Parar $n }
            }
            # Los que se marcaron en la lista para que vuelvan a arrancar con la PC
            $on = Elegidos 'smaon'
            if ($null -ne $on) { foreach ($n in @($on)) { Pedido-Devolver $n } }
            Opt-Fin 'Servicios a pedido: arrancan solo cuando hacen falta'
        }
        R = {
            Opt-Ini 'Servicios a pedido (restaurar)'
            foreach ($e in @($Elegibles.sma)) { Pedido-Devolver $e.Id }
            Remove-Item -LiteralPath (Pedido-Archivo) -Force -ErrorAction SilentlyContinue
            Opt-Fin 'Los servicios vuelven a arrancar con la PC'
        }
    },
    @{
        Id = 'rsv'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar servicios del sistema que casi nadie usa para liberar RAM? (Elegis en la lista: Seguros marcados; Extremos, con riesgo, los marcas vos; no toca Xbox ni Windows Hello)'
        Hace = 'apaga o vuelve a prender los servicios del sistema que elijas en una lista, cada uno con su estado (Activo, Manual o Apagado). Los Seguros (Billetera, NFC, zona wifi movil, control parental, Insider, administracion remota y otros) vienen marcados; los Extremos (telefono, tarjetas inteligentes, camara, sensores, Wi-Fi Direct, Historial de archivos, compartir carpetas, Hyper-V, red local, Escritorio remoto, Temas, el contenedor de NVIDIA, el inventario de compatibilidad, la IA de Windows, el diagnostico de Windows y mas) los marcas vos y cada uno dice que se pierde. Tambien podes volver a prender servicios sueltos: los Apagados (deshabilitados) salen en gris y los marcas. Solo cuenta como apagado un servicio deshabilitado: uno en Manual o Activo se apaga recien cuando lo marcas. Nunca toca los servicios de Xbox, Windows Hello ni el PIN.'
        Favor = 'menos servicios cargados: libera algo de RAM y procesos en segundo plano.'
        Contra = 'cada servicio que apagues quita su funcion (la lista dice cual). Restablecer devuelve cada uno a como estaba antes.'
        S = {
            Opt-Ini 'Servicios apagados para liberar RAM'
            foreach ($n in (Svc-Lista 'rsv')) {
                Svc-Guardar $n
                Svc $n 'disabled' '4'
                Svc-Parar $n
            }
            # Los que se marcaron en el submenu como "volver a prender" (cada uno vuelve a su inicio original)
            $on = Elegidos 'rsvon'
            if ($null -ne $on) { foreach ($n in @($on)) { Svc-Devolver $n } }
            Opt-Fin 'Servicios desactivados'
        }
        R = {
            Opt-Ini 'Servicios apagados (restaurar)'
            foreach ($e in @($Elegibles.rsv)) { Svc-Devolver $e.Id }
            # Versiones anteriores apagaban aca la biometria (Windows Hello con huella o cara): si quedo apagada vuelve a Manual
            $wb = Svc-Inicio 'WbioSrvc'
            if ($wb -and ([int]$wb.Start -eq 4)) { Log 'INFO' 'WbioSrvc estaba deshabilitado (version anterior): vuelve a Manual'; Svc 'WbioSrvc' 'demand' '3'; Svc-Arrancar 'WbioSrvc' }
            # Hasta v1.0.13 "Diagnostico en manual" (dia) dejaba DPS en Manual: vuelve a Automatico, como viene en Windows
            $dp = Svc-Inicio 'DPS'
            if ($dp -and ([int]$dp.Start -eq 3)) { Log 'INFO' 'DPS estaba en Manual (opcion vieja dia): vuelve a Automatico'; Svc 'DPS' 'auto' '2'; Svc-Arrancar 'DPS' }
            # La v1.0.11 apagaba aca los servicios de Xbox: si siguen deshabilitados vuelven a Manual (como vienen en Windows).
            # Si estan bien, no se tocan. Para tenerlos apagados a proposito esta la opcion "xbs".
            foreach ($n in $ServiciosXbox) {
                $v = Reg-Leer ('HKLM\SYSTEM\CurrentControlSet\Services\' + $n) 'Start'
                if ($v -and ($v.Valor -eq 4)) { Log 'INFO' ($n + ' estaba deshabilitado (v1.0.11): vuelve a Manual'); Svc $n 'demand' '3' }
            }
            Opt-Fin 'Servicios restaurados'
        }
    },
    @{
        # v1.0.13: "Impresion, compartir en red y Escritorio remoto" se dividio en rmin (impresion), rnet (red local) y rdp (Escritorio remoto).
        # Despues rnet y rdp pasaron a ser servicios de "rsv" (De = 'rnet' / 'rdp'). rmin queda suelta por el aviso de impresoras conectadas.
        Id = 'rmin'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar la impresion? (Extremo: menos procesos y RAM; no podras imprimir ni guardar en PDF desde Imprimir)'
        Hace = 'apaga los servicios de impresion (cola de impresion, avisos de la impresora e impresion desde las apps modernas).'
        Favor = 'hay menos programas cargados en segundo plano y se libera algo de RAM.'
        Contra = 'no podes imprimir ni guardar en PDF desde Imprimir hasta que lo restablezcas.'
        S = {
            Opt-Ini 'Impresion'
            Svc 'Spooler' 'disabled' '4'; Svc-Parar 'Spooler'
            Svc 'PrintNotify' 'disabled' '4'; Svc-Parar 'PrintNotify'
            # La impresion desde las apps modernas: hasta v1.0.16 la apagaba "Apagar servicios de usuario"
            Svc 'PrintWorkflowUserSvc' 'disabled' '4'
            Opt-Fin 'Impresion apagada'
        }
        R = {
            Opt-Ini 'Impresion (restaurar)'
            Svc 'Spooler' 'auto' '2'; Svc-Arrancar 'Spooler'
            Svc 'PrintNotify' 'demand' '3'
            Svc 'PrintWorkflowUserSvc' 'demand' '3'
            Opt-Fin 'Impresion restaurada'
        }
    },
    @{
        # v1.0.13: junta "Apagar extras de NVIDIA" (nvl) y "Telemetria de NVIDIA" (tpn), que apagaban el mismo servicio y las mismas tareas.
        # Las tareas NvTm* de la telemetria entran en el filtro de abajo (con cualquier GUID).
        Id = 'nvx'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea apagar los extras y la telemetria de NVIDIA? (NVIDIA App, overlay y ShadowPlay quedan sin contenedor; el driver y el Panel de control siguen. Sin placa NVIDIA no cambia nada)'
        Hace = 'pasa a manual y detiene el servicio que usan la app de NVIDIA, el overlay y la grabacion ShadowPlay; apaga el servicio de telemetria, la recoleccion de datos del driver y del Panel de control y las tareas que mandan datos de uso y buscan drivers y actualizaciones. No toca el servicio de pantalla: sin ese no abre el Panel de control de NVIDIA ni se mantienen los colores y G-Sync.'
        Favor = 'hay menos procesos de NVIDIA abiertos, se libera algo de RAM y se mandan menos datos, sin perder el driver.'
        Contra = 'el overlay, ShadowPlay y los filtros de la app de NVIDIA no andan hasta que el servicio corra. Si la app no abre bien, restablece la opcion. Los drivers los actualizas vos.'
        S = {
            Opt-Ini 'Extras y telemetria de NVIDIA'
            Svc 'NvContainerLocalSystem' 'demand' '3'; Svc-Parar 'NvContainerLocalSystem'
            Svc 'NvTelemetryContainer' 'disabled' '4'; Svc-Parar 'NvTelemetryContainer'
            if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\NVIDIA Corporation') {
                Reg-Set 'HKLM\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID44231' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID64640' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID66610' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\NVIDIA Corporation\NvControlPanel2\Client' 'OptInOrOutPreference' 'REG_DWORD' '0'
            }
            foreach ($t in @(Get-ScheduledTask -TaskPath '\' -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match '^(NvDriverUpdateCheckDaily|NVIDIA App SelfUpdate|NvTmMon|NvTmRep|NvTmRepOnLogon|NvProfileUpdater)' })) { Tarea ('\' + $t.TaskName) 'disable' }
            Opt-Fin 'Extras y telemetria de NVIDIA apagados: contenedor en manual y tareas extra apagadas'
        }
        R = {
            Opt-Ini 'Extras y telemetria de NVIDIA (restaurar)'
            Svc 'NvContainerLocalSystem' 'auto' '2'; Svc-Arrancar 'NvContainerLocalSystem'
            Svc 'NvTelemetryContainer' 'auto' '2'
            Reg-Del 'HKLM\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID44231'
            Reg-Del 'HKLM\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID64640'
            Reg-Del 'HKLM\SOFTWARE\NVIDIA Corporation\Global\FTS' 'EnableRID66610'
            Reg-Del 'HKLM\SOFTWARE\NVIDIA Corporation\NvControlPanel2\Client' 'OptInOrOutPreference'
            foreach ($t in @(Get-ScheduledTask -TaskPath '\' -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match '^(NvDriverUpdateCheckDaily|NVIDIA App SelfUpdate|NvTmMon|NvTmRep|NvTmRepOnLogon|NvProfileUpdater)' })) { Tarea ('\' + $t.TaskName) 'enable' }
            Opt-Fin 'Extras y telemetria de NVIDIA restaurados'
        }
    },
    @{
        Id = 'nvt'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea sacar el icono de NVIDIA de la bandeja del sistema? (el del click derecho con "Abrir NVIDIA App" y "Panel de control")'
        Hace = 'evita que el icono de NVIDIA se abra solo al iniciar sesion (NvTray). El driver, el Panel de control y la app de NVIDIA siguen instalados y se abren desde el menu Inicio. Se nota despues de reiniciar.'
        Favor = 'desaparece el icono molesto de la bandeja y se libera la RAM que usa el proceso del icono.'
        Contra = 'ya no tenes el acceso rapido desde la bandeja; abris la app o el Panel de control desde Inicio o el escritorio.'
        S = {
            Opt-Ini 'Icono de NVIDIA fuera de la bandeja'
            Reg-Set 'HKLM\SOFTWARE\NVIDIA Corporation\NvTray' 'StartOnLogin' 'REG_DWORD' '0'
            Opt-Fin 'Icono de NVIDIA fuera de la bandeja (se nota al reiniciar)'
        }
        R = {
            Opt-Ini 'Icono de NVIDIA en la bandeja (restaurar)'
            Reg-Set 'HKLM\SOFTWARE\NVIDIA Corporation\NvTray' 'StartOnLogin' 'REG_DWORD' '1'
            Opt-Fin 'Icono de NVIDIA en la bandeja restaurado'
        }
    },
    @{
        Id = 'upd'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea poner en manual los actualizadores de Edge, Chrome y Brave? (Menos procesos fijos; los navegadores se siguen actualizando)'
        Hace = 'hace que los programas que actualizan Edge, Chrome y Brave dejen de estar siempre abiertos: Windows los arranca solo cuando hace falta.'
        Favor = 'hay menos procesos abiertos todo el tiempo y se libera algo de RAM.'
        Contra = 'ninguna que notes: los navegadores se siguen actualizando solos. Si no tenes alguno de esos navegadores, no hace nada con ese.'
        S = {
            Opt-Ini 'Actualizadores de navegadores en manual'
            foreach ($n in 'edgeupdate', 'gupdate', 'brave') { Svc $n 'demand' '3' }
            Opt-Fin 'Actualizadores de navegadores en manual'
        }
        R = {
            Opt-Ini 'Actualizadores de navegadores (restaurar)'
            foreach ($n in 'edgeupdate', 'gupdate', 'brave') { Svc $n 'delayed-auto' '2' }
            Opt-Fin 'Actualizadores de navegadores restaurados'
        }
    },
    @{
        Id = 'tsk'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea apagar las tareas de mantenimiento y diagnostico en segundo plano? (Inventario, Seguridad familiar, Medios compartidos, Mapas y mas)'
        Hace = 'apaga tareas automaticas de Windows que despiertan el procesador y el disco sin que lo notes: inventario de programas y dispositivos, uso de las funciones, Seguridad familiar, compartir medios, Mapas, diagnosticos, la prueba de rendimiento (WinSAT), avisos para opinar y envio de datos del disco y del sistema.'
        Favor = 'hay menos picos de uso del procesador y del disco cuando no estas haciendo nada.'
        Contra = 'Windows deja de hacer ese mantenimiento automatico. No toca Windows Update, los puntos de restauracion ni la optimizacion del SSD.'
        S = {
            Opt-Ini 'Tareas de mantenimiento en segundo plano'
            foreach ($t in $TareasExtra) { Tarea $t 'disable' }
            Opt-Fin 'Tareas de mantenimiento apagadas'
        }
        R = {
            Opt-Ini 'Tareas de mantenimiento (restaurar)'
            foreach ($t in $TareasExtra) { Tarea $t 'enable' }
            Opt-Fin 'Tareas de mantenimiento restauradas'
        }
    },
    @{
        # v1.0.13: el historial del portapapeles paso a su propia opcion (clh)
        Id = 'cdp'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar las experiencias compartidas? (Enviar cerca y seguir en otro dispositivo)'
        Hace = 'apaga la Plataforma de dispositivos conectados por politica: experiencias compartidas, Enviar cerca y Reanudar (los avisos para seguir en la PC lo que abriste en el celular).'
        Favor = 'menos procesos de sincronizacion y menos datos enviados.'
        Contra = 'no mandas archivos ni enlaces entre tu PC y tu celular u otras PCs.'
        S = {
            Opt-Ini 'Experiencias compartidas'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableCdp' 'REG_DWORD' '0'
            if (Test-Path -LiteralPath ('Registry::' + $ReanudarK.Replace('HKCU\', 'HKEY_CURRENT_USER\'))) { Reg-Set $ReanudarK 'IsResumeAllowed' 'REG_DWORD' '0' }
            Opt-Fin 'Experiencias compartidas apagadas'
        }
        R = {
            Opt-Ini 'Experiencias compartidas (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableCdp'
            if (Test-Path -LiteralPath ('Registry::' + $ReanudarK.Replace('HKCU\', 'HKEY_CURRENT_USER\'))) { Reg-Set $ReanudarK 'IsResumeAllowed' 'REG_DWORD' '1' }
            Opt-Fin 'Experiencias compartidas restauradas'
        }
    },
    @{
        Id = 'clh'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar el historial del portapapeles? (Win+V deja de guardar lo que copiaste)'
        Hace = 'apaga el historial del portapapeles (Win+V). Que el portapapeles pase a otros dispositivos lo apaga "Apagar la sincronizacion de ajustes en la nube".'
        Favor = 'lo que copias, como contrasenas, no queda guardado en el historial.'
        Contra = 'Win+V deja de mostrar lo que copiaste antes.'
        S = {
            Opt-Ini 'Historial del portapapeles'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowClipboardHistory' 'REG_DWORD' '0'
            # Hasta v1.0.16 tambien ponia AllowCrossDeviceClipboard, que es de "pvs": las dos escribian la misma clave y el restablecer de una deshacia a la otra
            # Si lo dejo puesto una version vieja y "pvs" no esta aplicada, se saca (asi la opcion queda al dia; la app la marca Desactualizada)
            $cbx = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -ErrorAction SilentlyContinue
            if ($cbx -and ($cbx.AllowCrossDeviceClipboard -eq 0) -and ((Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync' -ErrorAction SilentlyContinue).DisableSettingSync -ne 2)) {
                Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowCrossDeviceClipboard'
            }
            Opt-Fin 'Historial del portapapeles apagado'
        }
        R = {
            Opt-Ini 'Historial del portapapeles (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowClipboardHistory'
            # Lo que dejaron las versiones viejas: se borra salvo que "pvs" este aplicada (esa clave ahora es solo suya)
            if ((Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync' -ErrorAction SilentlyContinue).DisableSettingSync -ne 2) { Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowCrossDeviceClipboard' }
            Opt-Fin 'Historial del portapapeles restaurado'
        }
    },
    @{
        Id = 'fsb'; Seccion = 'ALMACENAMIENTO Y MEMORIA'
        Q = '- Desea que el disco no anote la ultima vez que abris cada archivo? (Menos escrituras al disco; no cambia nada visible)'
        Hace = 'hace que Windows deje de anotar en el disco la fecha en que abriste cada archivo.'
        Favor = 'se escribe menos en el disco y se hace un poco menos de trabajo en segundo plano, sobre todo en discos duros.'
        Contra = 'el Explorador deja de mostrar la fecha real de ultimo acceso de los archivos. Algunos programas de backup viejos la usan.'
        S = {
            Opt-Ini 'Fecha de ultimo acceso de NTFS'
            & fsutil.exe behavior set disablelastaccess 1 2>&1 | Out-Null
            Res ($LASTEXITCODE -eq 0) 'fsutil disablelastaccess = 1'
            Opt-Fin 'Ultimo acceso de archivos apagado'
        }
        R = {
            Opt-Ini 'Fecha de ultimo acceso de NTFS (restaurar)'
            & fsutil.exe behavior set disablelastaccess 2 2>&1 | Out-Null
            Res ($LASTEXITCODE -eq 0) 'fsutil disablelastaccess = 2 (lo maneja Windows)'
            Opt-Fin 'Ultimo acceso de archivos como lo deja Windows'
        }
    },
    @{
        # v1.0.13: la espera de los programas de inicio paso a su propia opcion (sud)
        Id = 'rap'; Seccion = 'EFECTOS VISUALES Y FLUIDEZ'
        Q = '- Desea acelerar el apagado? (Cierra servicios y programas colgados en 2 segundos)'
        Hace = 'baja a 2 segundos lo que Windows espera para cerrar servicios y programas colgados al apagar.'
        Favor = 'la PC se apaga mas rapido.'
        Contra = 'los servicios y programas colgados se cierran a los 2 segundos; Windows igual te avisa si hay algo sin guardar.'
        S = {
            Opt-Ini 'Apagado rapido'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control' 'WaitToKillServiceTimeout' 'REG_SZ' '2000'
            Reg-Set 'HKCU\Control Panel\Desktop' 'WaitToKillAppTimeout' 'REG_SZ' '2000'
            Reg-Set 'HKCU\Control Panel\Desktop' 'HungAppTimeout' 'REG_SZ' '2000'
            Opt-Fin 'Apagado rapido aplicado'
        }
        R = {
            Opt-Ini 'Apagado rapido (restaurar)'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control' 'WaitToKillServiceTimeout' 'REG_SZ' '5000'
            Reg-Set 'HKCU\Control Panel\Desktop' 'WaitToKillAppTimeout' 'REG_SZ' '20000'
            Reg-Set 'HKCU\Control Panel\Desktop' 'HungAppTimeout' 'REG_SZ' '5000'
            Reg-Del 'HKCU\Control Panel\Desktop' 'AutoEndTasks'
            Opt-Fin 'Apagado como lo deja Windows'
        }
    },
    @{
        Id = 'sud'; Seccion = 'EFECTOS VISUALES Y FLUIDEZ'
        Q = '- Desea sacar la espera de los programas de inicio? (Abren apenas entras al escritorio, sin la demora de unos 10 segundos)'
        Hace = 'saca la demora de unos 10 segundos que Windows le pone a los programas de inicio al entrar al escritorio.'
        Favor = 'los programas de inicio abren antes.'
        Contra = 'al entrar al escritorio arrancan todos juntos y la PC puede tardar un poco en responder.'
        S = {
            Opt-Ini 'Espera de los programas de inicio'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec' 'REG_DWORD' '0'
            # v1.0.17: Windows 11 ademas espera a que la PC este quieta; sin esto la demora seguia
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'WaitForIdleState' 'REG_DWORD' '0'
            Opt-Fin 'Espera de los programas de inicio quitada'
        }
        R = {
            Opt-Ini 'Espera de los programas de inicio (restaurar)'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec'
            Reg-Del 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'WaitForIdleState'
            Opt-Fin 'Espera de los programas de inicio como la deja Windows'
        }
    },
    @{
        Id = 'bt'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar Bluetooth? (SOLO si no usas auriculares, mouse, teclado ni joystick Bluetooth)'
        Hace = 'apaga el servicio de soporte de Bluetooth, el de audio por Bluetooth y el de Perfiles de control remoto (AVCTP).'
        Favor = 'menos servicios cargados.'
        Contra = 'dejan de andar auriculares, mouse, teclado y joysticks Bluetooth hasta que lo restablezcas.'
        S = {
            Opt-Ini 'Bluetooth'
            $conectados = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { ($_.InstanceId -match '^(BTHENUM|BTHLE)\\DEV_') -and ($_.Status -eq 'OK') } | ForEach-Object { $_.FriendlyName })
            if ($conectados.Count -gt 0) { Opt-Fin ('Bluetooth NO apagado: hay dispositivos conectados (' + ($conectados -join ', ') + ')'); return }
            foreach ($n in 'bthserv', 'BthAvctpSvc', 'BTAGService') {
                Svc $n 'disabled' '4'
                Svc-Parar $n
            }
            Opt-Fin 'Bluetooth apagado'
        }
        R = {
            Opt-Ini 'Bluetooth (restaurar)'
            foreach ($n in 'bthserv', 'BthAvctpSvc', 'BTAGService') {
                Svc $n 'demand' '3'
            }
            Opt-Fin 'Bluetooth restaurado'
        }
    },
    @{
        Id = 'str'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea apagar los servicios de instalacion de la Microsoft Store? (Extremo: no se instalan ni actualizan apps de la Store)'
        Hace = 'apaga el servicio que instala apps de la Store y el que las prepara. El de licencias (LicenseManager) se deja prendido: la activacion de Windows lo usa.'
        Favor = 'hay menos servicios abiertos y se libera algo de RAM.'
        Contra = 'no podes instalar ni actualizar apps de la Microsoft Store (ni Xbox ni juegos de Game Pass). Algunas apps de la Store pueden dejar de abrir por no poder revisar su licencia.'
        S = {
            Opt-Ini 'Servicios de la Store'
            foreach ($n in 'InstallService', 'AppReadiness') {
                Svc $n 'disabled' '4'
                Svc-Parar $n
            }
            Opt-Fin 'Servicios de la Store apagados'
        }
        R = {
            Opt-Ini 'Servicios de la Store (restaurar)'
            foreach ($n in 'InstallService', 'LicenseManager', 'AppReadiness') {
                Svc $n 'demand' '3'
            }
            Opt-Fin 'Servicios de la Store restaurados'
        }
    },
    @{
        Id = 'wus'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea apagar Windows Update por completo? (PELIGRO: la PC deja de recibir parches de seguridad)'
        Hace = 'apaga el servicio de Windows Update y el Orquestador de actualizaciones, y bloquea las actualizaciones automaticas por politica.'
        Favor = 'sin descargas ni instalaciones en segundo plano, sin reinicios sorpresa y menos RAM, CPU y disco.'
        Contra = 'la PC no recibe parches de seguridad ni de drivers: queda expuesta a fallas conocidas. Restablecelo cada tanto para actualizar.'
        S = {
            Opt-Ini 'Windows Update apagado'
            # Antes solo se apagaban wuauserv y UsoSvc: el Medico de Windows Update (WaaSMedicSvc) y las tareas del Orquestador
            # los volvian a prender solos al rato, y en Windows 11 UsoSvc no se dejaba cambiar (protegido). Ahora se apagan
            # tambien esos, como SYSTEM cuando el administrador no tiene permiso. La Store y la activacion no se tocan.
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'AUOptions' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetDisableUXWUAccess' 'REG_DWORD' '1'
            foreach ($n in $SvcWu) { Svc $n 'disabled' '4'; Svc-Parar $n }
            foreach ($tn in $TareasWu) { Tarea $tn 'disable' }
            # Las del Orquestador estan protegidas: si quedaron prendidas se apagan como SYSTEM
            $quedan = @($TareasWu | Where-Object { try { [bool](Sched-Tarea $_).Enabled } catch { $false } })
            if ($quedan.Count -gt 0) {
                Como-Sistema (($quedan | ForEach-Object { 'schtasks /change /tn "' + $_ + '" /disable' }) -join ' & ') | Out-Null
                foreach ($tn in $quedan) { Res (-not $(try { [bool](Sched-Tarea $tn).Enabled } catch { $false })) ('tarea protegida apagada: ' + $tn) }
            }
            Opt-Fin 'Windows Update apagado (restablecelo para volver a actualizar)'
        }
        R = {
            Opt-Ini 'Windows Update (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'AUOptions'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetDisableUXWUAccess'
            Svc 'wuauserv' 'demand' '3'
            Svc 'UsoSvc' 'delayed-auto' '2'
            Svc 'WaaSMedicSvc' 'demand' '3'
            foreach ($tn in $TareasWu) { Tarea $tn 'enable' }
            $quedan = @($TareasWu | Where-Object { try { -not [bool](Sched-Tarea $_).Enabled } catch { $false } })
            if ($quedan.Count -gt 0) { Como-Sistema (($quedan | ForEach-Object { 'schtasks /change /tn "' + $_ + '" /enable' }) -join ' & ') | Out-Null }
            Svc-Arrancar 'UsoSvc'
            Opt-Fin 'Windows Update restaurado'
        }
    },
    @{
        Id = 'thm'; Seccion = 'EFECTOS VISUALES Y FLUIDEZ'
        Q = '- Desea mostrar iconos en vez de miniaturas en el Explorador? (Menos RAM y disco; sin vista previa de imagenes y videos)'
        Hace = 'el Explorador muestra siempre iconos y no genera miniaturas, y no guarda la cache de miniaturas.'
        Favor = 'el Explorador usa menos RAM y abre las carpetas de fotos y videos mas rapido.'
        Contra = 'no ves la vista previa de las imagenes ni de los videos en las carpetas.'
        S = {
            Opt-Ini 'Sin miniaturas en el Explorador'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'IconsOnly' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableThumbnailCache' 'REG_DWORD' '1'
            Refrescar-Explorer
            Opt-Fin 'Explorador sin miniaturas (si una ventana abierta no cambia, apreta F5)'
        }
        R = {
            Opt-Ini 'Miniaturas del Explorador (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'IconsOnly' 'REG_DWORD' '0'
            Reg-Del 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableThumbnailCache'
            Refrescar-Explorer
            Opt-Fin 'Miniaturas del Explorador restauradas'
        }
    },
    @{
        # v1.0.13: "Funciones heredadas" se dividio en leg (Asistencia remota), apl (Reproduccion automatica) y wer (reporte de errores)
        Id = 'leg'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar la Asistencia remota? (Nadie puede conectarse a tu PC para ayudarte con esa funcion vieja)'
        Hace = 'apaga la Asistencia remota de Windows, la funcion vieja para que otra persona se conecte a tu PC a ayudarte.'
        Favor = 'una puerta de entrada menos a tu PC.'
        Contra = 'nadie puede conectarse a tu PC con la Asistencia remota de Windows.'
        S = {
            Opt-Ini 'Asistencia remota'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance' 'fAllowToGetHelp' 'REG_DWORD' '0'
            Opt-Fin 'Asistencia remota apagada'
        }
        R = {
            Opt-Ini 'Asistencia remota (restaurar)'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance' 'fAllowToGetHelp' 'REG_DWORD' '1'
            Opt-Fin 'Asistencia remota restaurada'
        }
    },
    @{
        Id = 'apl'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar la Reproduccion automatica? (Un USB o un disco no abre nada solo al enchufarlo)'
        Hace = 'apaga la Reproduccion automatica de USB, discos y celulares.'
        Favor = 'un USB desconocido ya no abre nada solo.'
        Contra = 'al enchufar un USB no sale el menu de que hacer: lo abris desde el Explorador.'
        S = {
            Opt-Ini 'Reproduccion automatica'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' 'DisableAutoplay' 'REG_DWORD' '1'
            Opt-Fin 'Reproduccion automatica apagada'
        }
        R = {
            Opt-Ini 'Reproduccion automatica (restaurar)'
            Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' 'DisableAutoplay' 'REG_DWORD' '0'
            Opt-Fin 'Reproduccion automatica restaurada'
        }
    },
    @{
        Id = 'wer'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar el reporte de errores de Windows? (No manda informes a Microsoft cuando algo se cuelga)'
        Hace = 'apaga el reporte de errores de Windows: cuando un programa se cuelga, Windows ya no arma ni manda el informe a Microsoft.'
        Favor = 'menos trabajo en segundo plano despues de un cuelgue y menos datos enviados.'
        Contra = 'si un programa se cuelga seguido, no queda el informe que sirve para encontrar la causa.'
        S = {
            Opt-Ini 'Reporte de errores'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'Disabled' 'REG_DWORD' '1'
            Opt-Fin 'Reporte de errores apagado'
        }
        R = {
            Opt-Ini 'Reporte de errores (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'Disabled'
            Opt-Fin 'Reporte de errores restaurado'
        }
    },
    @{
        Id = 'old'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea quitar todos los componentes viejos de Windows que ya nadie usa? (Internet Explorer, WordPad, SMBv1, PowerShell 2, Telnet, XPS, Fax, Media Player viejo y mas)'
        Hace = 'desactiva Internet Explorer, Fax y Escaner, el Media Player viejo, SMBv1 (el protocolo de red viejo e inseguro), PowerShell 2.0, Telnet, TFTP, Work Folders, el visor y los servicios XPS, la Compresion diferencial remota, DirectPlay y los componentes heredados, y quita WordPad, el Grabador de pasos y el Reconocedor matematico.'
        Favor = 'menos funciones cargadas y menos superficie de ataque (SMBv1 y PowerShell 2 son blancos clasicos), y libera espacio en disco.'
        Contra = 'los juegos muy viejos que piden DirectPlay no andan, no podes compartir archivos con equipos muy viejos (SMBv1) ni usar Telnet. Para volver atras hace falta internet.'
        S = {
            Opt-Ini 'Componentes viejos de Windows'
            Say '  Revisando las funciones de Windows, un momento...'
            $feats = 'Internet-Explorer-Optional-amd64', 'FaxServicesClientPackage', 'WindowsMediaPlayer', 'SMB1Protocol-Server', 'SMB1Protocol-Client', 'SMB1Protocol', 'MicrosoftWindowsPowerShellV2', 'MicrosoftWindowsPowerShellV2Root', 'TelnetClient', 'TFTP', 'WorkFolders-Client', 'Printing-XPSServices-Features', 'MSRDC-Infrastructure', 'LegacyComponents', 'DirectPlay', 'SimpleTCP'
            foreach ($f in $feats) {
                $x = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
                if (-not $x) { Log 'OMITIDO' ($f + ' no existe en esta version de Windows'); continue }
                # DisabledWithPayloadRemoved = desactivada y sin sus archivos (asi viene WorkFolders-Client en Windows 11 26H2): tambien cuenta
                if ([string]$x.State -like 'Disabled*') { Ya-Estaba; Log 'OK' ('ya estaba desactivada ' + $f); continue }
                Disable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -ErrorAction SilentlyContinue | Out-Null
                $est = [string](Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue).State
                Res (($est -like 'Disabled*') -or ($est -eq 'DisablePending')) ('funcion ' + $f + ' desactivada (' + $est + ')')
            }
            $caps = @(try { Get-WindowsCapability -Online -ErrorAction Stop } catch { Log 'ATENCION' ('no se pudo leer los componentes de Windows: ' + $_.Exception.Message) })
            foreach ($pat in 'Browser.InternetExplorer*', 'Microsoft.Windows.WordPad*', 'Media.WindowsMediaPlayer*', 'App.StepsRecorder*', 'MathRecognizer*', 'Print.Fax.Scan*', 'XPS.Viewer*') {
                foreach ($c in @($caps | Where-Object { ($_.Name -like $pat) -and ([string]$_.State -eq 'Installed') })) {
                    try { Remove-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null } catch { Log 'ATENCION' ('no se pudo quitar ' + $c.Name + ': ' + $_.Exception.Message) }
                    $q = [string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Installed' } })
                    Res ($q -ne 'Installed') ('componente ' + $c.Name + ' quitado')
                }
            }
            $dirM = Join-Path $env:ProgramData 'Brio'
            if (-not (Test-Path $dirM)) { New-Item -Path $dirM -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dirM 'old_apagado.txt') -Value 'ok'
            Opt-Fin 'Componentes viejos quitados (algunos se aplican al reiniciar)'
        }
        R = {
            Opt-Ini 'Componentes viejos de Windows (restaurar)'
            Say '  Reactivando las funciones de Windows, un momento (hace falta internet)...'
            foreach ($f in 'Internet-Explorer-Optional-amd64', 'FaxServicesClientPackage', 'WindowsMediaPlayer', 'MicrosoftWindowsPowerShellV2Root', 'TelnetClient', 'TFTP', 'WorkFolders-Client', 'Printing-XPSServices-Features', 'MSRDC-Infrastructure', 'LegacyComponents', 'DirectPlay', 'SimpleTCP') {
                $x = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
                if ((-not $x) -or ([string]$x.State -eq 'Enabled')) { continue }
                Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction SilentlyContinue | Out-Null
                $est = [string](Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue).State
                Res (($est -eq 'Enabled') -or ($est -eq 'EnablePending')) ('funcion ' + $f + ' activada (' + $est + ')')
            }
            Log 'INFO' 'SMBv1 no se vuelve a activar a proposito: es un protocolo inseguro. Si lo necesitas, activalo a mano en Caracteristicas de Windows.'
            $caps = @(try { Get-WindowsCapability -Online -ErrorAction Stop } catch { Log 'ATENCION' ('no se pudo leer los componentes de Windows: ' + $_.Exception.Message) })
            foreach ($pat in 'Browser.InternetExplorer*', 'Microsoft.Windows.WordPad*', 'Media.WindowsMediaPlayer*', 'App.StepsRecorder*', 'MathRecognizer*', 'Print.Fax.Scan*', 'XPS.Viewer*') {
                foreach ($c in @($caps | Where-Object { ($_.Name -like $pat) -and ([string]$_.State -ne 'Installed') })) {
                    Add-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null
                    $q = [string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Installed' } })
                    Res ($q -eq 'Installed') ('componente ' + $c.Name + ' instalado')
                }
            }
            Remove-Item -Path (Join-Path $env:ProgramData 'Brio\old_apagado.txt') -Force -ErrorAction SilentlyContinue
            Opt-Fin 'Componentes viejos restaurados (SMBv1 no)'
        }
    },
    @{
        Id = 'msx'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea quitar la Microsoft Store? (PELIGRO: no vas a poder instalar ni actualizar apps de la Store, Xbox ni Minecraft)'
        Hace = 'desinstala la Microsoft Store y la app de compras de la Store para todos los usuarios y la saca de las apps que se instalan en cuentas nuevas.'
        Favor = 'menos procesos, menos RAM y nada de la Store actualizando apps en segundo plano.'
        Contra = 'no se pueden instalar ni actualizar apps de la Store (ni Game Pass, Xbox o Minecraft Bedrock). Para volver a tenerla hace falta internet (se reinstala con wsreset -i).'
        S = {
            Opt-Ini 'Microsoft Store quitada'
            foreach ($n in 'Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp') {
                Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
                Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $n } | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
            }
            Res (@(Get-AppxPackage -AllUsers -Name 'Microsoft.WindowsStore' -ErrorAction SilentlyContinue).Count -eq 0) 'Microsoft Store quitada'
            Opt-Fin 'Microsoft Store quitada'
        }
        R = {
            Opt-Ini 'Microsoft Store (restaurar)'
            Say '  Reinstalando la Microsoft Store, un momento (hace falta internet)...'
            Start-Process -FilePath 'wsreset.exe' -ArgumentList '-i' -Wait -WindowStyle Hidden
            # La Store se instala en segundo plano: se espera hasta 2 minutos a que aparezca
            for ($w = 0; ($w -lt 24) -and (@(Get-AppxPackage -AllUsers -Name 'Microsoft.WindowsStore' -ErrorAction SilentlyContinue).Count -eq 0); $w++) { Start-Sleep -Seconds 5 }
            Res (@(Get-AppxPackage -AllUsers -Name 'Microsoft.WindowsStore' -ErrorAction SilentlyContinue).Count -gt 0) 'Microsoft Store reinstalada'
            Opt-Fin 'Microsoft Store restaurada (puede tardar unos minutos en aparecer)'
        }
    },
    @{
        Id = 'usv'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar los servicios de usuario de contactos, calendario, mensajes y sincronizacion? (Extremo: baja procesos por cada sesion; la captura de pantalla sigue andando)'
        Hace = 'apaga los servicios que Windows levanta por cada usuario: contactos y calendario (UserDataSvc, Unistore, PimIndex), sincronizacion (OneSync), mensajes y Dispositivos conectados. La impresion no se toca: eso lo hace "Apagar la impresion". El servicio del portapapeles (cbdhsvc) se deja prendido: Recortes y Win+Shift+S lo necesitan. La Defensa web (proteccion contra phishing de SmartScreen) tampoco se toca.'
        Favor = 'menos procesos svchost por sesion y algo menos de RAM.'
        Contra = 'las apps Correo, Calendario y Contactos no sincronizan y "Compartir cerca" deja de andar.'
        S = {
            Opt-Ini 'Servicios de usuario'
            # La Defensa web (webthreatdefsvc y webthreatdefusersvc) es parte de SmartScreen: Brio ya no la apaga. R la sigue devolviendo.
            # DevicesFlowUserSvc ya no se apaga: es el que empareja dispositivos Bluetooth (Reparar-Emparejar lo prende si quedo apagado)
            foreach ($n in 'CDPUserSvc', 'PimIndexMaintenanceSvc', 'UnistoreSvc', 'UserDataSvc', 'OneSyncSvc', 'MessagingService') {
                Svc $n 'disabled' '4'
            }
            # Hasta v1.0.16 tambien apagaba la impresion de las apps modernas (PrintWorkflowUserSvc): ahora la impresion es solo de "Apagar la impresion" (rmin).
            # Si quedo apagada y la impresion sigue prendida, vuelve como viene en Windows.
            $pw = Reg-Leer 'HKLM\SYSTEM\CurrentControlSet\Services\PrintWorkflowUserSvc' 'Start'
            $sp = Reg-Leer 'HKLM\SYSTEM\CurrentControlSet\Services\Spooler' 'Start'
            if ($pw -and ([int64]$pw.Valor -eq 4) -and (-not ($sp -and ([int64]$sp.Valor -eq 4)))) { Log 'INFO' 'PrintWorkflowUserSvc estaba apagado (version vieja): vuelve a como viene en Windows, la impresion queda en Apagar la impresion'; Svc 'PrintWorkflowUserSvc' 'demand' '3' }
            # Hasta v1.0.13 esta opcion apagaba el portapapeles (cbdhsvc) y con eso Recortes y Win+Shift+S dejaban de andar sin avisar
            $cb = Reg-Leer 'HKLM\SYSTEM\CurrentControlSet\Services\cbdhsvc' 'Start'
            if ($cb -and ([int64]$cb.Valor -eq 4)) { Log 'INFO' 'cbdhsvc estaba apagado (version vieja): vuelve a prenderse para que ande la captura de pantalla'; Svc 'cbdhsvc' 'delayed-auto' '2' }
            # Hasta esta version tambien apagaba la Defensa web: si quedo apagada vuelve como viene en Windows
            foreach ($w in @(@('webthreatdefsvc', 'demand', '3'), @('webthreatdefusersvc', 'auto', '2'))) {
                $v = Reg-Leer ('HKLM\SYSTEM\CurrentControlSet\Services\' + $w[0]) 'Start'
                if ($v -and ([int64]$v.Valor -eq 4)) { Log 'INFO' ($w[0] + ' estaba apagado (version vieja): vuelve a como viene en Windows'); Svc $w[0] $w[1] $w[2] }
            }
            Opt-Fin 'Servicios de usuario apagados (se aplica al reiniciar sesion)'
        }
        R = {
            Opt-Ini 'Servicios de usuario (restaurar)'
            Svc 'CDPUserSvc' 'auto' '2'
            Svc 'webthreatdefusersvc' 'auto' '2'
            Svc 'cbdhsvc' 'delayed-auto' '2'
            foreach ($n in 'DevicesFlowUserSvc', 'PimIndexMaintenanceSvc', 'UnistoreSvc', 'UserDataSvc', 'OneSyncSvc', 'MessagingService', 'webthreatdefsvc', 'CaptureService', 'BcastDVRUserService') {
                Svc $n 'demand' '3'
            }
            # La impresion de las apps modernas la apagaban las versiones viejas: vuelve, salvo que la impresion este apagada con "Apagar la impresion"
            $sp = Reg-Leer 'HKLM\SYSTEM\CurrentControlSet\Services\Spooler' 'Start'
            if (-not ($sp -and ([int64]$sp.Valor -eq 4))) { Svc 'PrintWorkflowUserSvc' 'demand' '3' }
            Opt-Fin 'Servicios de usuario restaurados (se aplica al reiniciar sesion)'
        }
    },
    @{
        Id = 'tim'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar la Entrada de texto moderna? (EXTREMO: puede que no puedas escribir en el Inicio ni en Configuracion)'
        Hace = 'deshabilita y detiene el Servicio de administracion de entrada de texto (TextInputManagementService), que maneja ctfmon y la escritura en las apps modernas.'
        Favor = 'menos procesos de entrada de texto en segundo plano.'
        Contra = 'puede que no puedas escribir en la busqueda del Inicio, Configuracion y las apps de la Store, y dejan de andar el panel de emojis, el teclado tactil, el dictado, el historial del portapapeles (Win+V), los idiomas IME y cambiar el teclado con Alt+Shift. Los programas clasicos, los juegos y Discord siguen. Antes de reiniciar, bloquea con Win+L y fijate que puedas escribir tu contrasena.'
        S = { Opt-Ini 'Entrada de texto moderna'; Svc 'TextInputManagementService' 'disabled' '4'; Svc-Parar 'TextInputManagementService'; Opt-Fin 'Entrada de texto moderna apagado' }
        R = { Opt-Ini 'Entrada de texto moderna (restaurar)'; Svc 'TextInputManagementService' 'auto' '2'; Svc-Arrancar 'TextInputManagementService'; Opt-Fin 'Entrada de texto moderna restaurado' }
    },
    @{
        Id = 'tkb'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar el Administrador de cuentas web? (EXTREMO: no se inicia sesion con Microsoft en las apps)'
        Hace = 'deshabilita y detiene el servicio Agente de tokens (TokenBroker).'
        Favor = 'un servicio menos en segundo plano.'
        Contra = 'no podes iniciar sesion con tu cuenta de Microsoft en la Store, Office, OneDrive, Xbox, Teams, el Outlook nuevo ni en Configuracion > Cuentas. Tu sesion de Windows y los programas que no usan cuenta de Microsoft siguen.'
        S = { Opt-Ini 'Cuentas web'; Svc 'TokenBroker' 'disabled' '4'; Svc-Parar 'TokenBroker'; Opt-Fin 'Cuentas web apagado' }
        R = { Opt-Ini 'Cuentas web (restaurar)'; Svc 'TokenBroker' 'demand' '3'; Opt-Fin 'Cuentas web restaurado' }
    },
    @{
        Id = 'cdps'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar el servicio de Dispositivos conectados? (EXTREMO: sin Vincular con el telefono ni Compartir cerca)'
        Hace = 'deshabilita y detiene el Servicio de plataforma de dispositivos conectados (CDPSvc).'
        Favor = 'un servicio menos en segundo plano.'
        Contra = 'dejan de andar Vincular con el telefono, Compartir cerca (Nearby Share), Continuar en la PC y la sincronizacion entre dispositivos.'
        S = { Opt-Ini 'Dispositivos conectados'; Svc 'CDPSvc' 'disabled' '4'; Svc-Parar 'CDPSvc'; Opt-Fin 'Dispositivos conectados apagado' }
        R = { Opt-Ini 'Dispositivos conectados (restaurar)'; Svc 'CDPSvc' 'delayed-auto' '2'; Svc-Arrancar 'CDPSvc'; Opt-Fin 'Dispositivos conectados restaurado' }
    },
    @{
        Id = 'dold'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar las apps antiguas de Windows y quedarte solo con las modernas? (Bloc de notas y Paint clasicos, WordPad, Media Player viejo, Internet Explorer y mas)'
        Hace = 'quita las versiones clasicas que Windows trae de siempre y que se instalan aparte de las modernas: el Bloc de notas de sistema (Windows trae dos), Paint clasico, WordPad, Windows Media Player clasico, el Grabador de pasos, PowerShell ISE, Internet Explorer, el visor XPS y Fax y Escaner. Las apps modernas (Bloc de notas y Fotos nuevos, Paint, Calculadora, Recortes) quedan, y si te falta alguna la instala con winget (hace falta internet). Despues recorta el espacio que ya no se usa. No se puede marcar junto con "Borrar las apps modernas".'
        Favor = 'te quedas con una sola version de cada app, la nueva, y liberas espacio y componentes cargados.'
        Contra = 'si ademas borras las modernas, te quedas sin Bloc de notas ni Paint. Para volver a tener las antiguas hace falta internet (el boton de restablecer las vuelve a bajar).'
        S = {
            Opt-Ini 'Apps antiguas (clasicas)'
            # Primero se completa el set moderno: lo que falte se instala con winget (hace falta internet)
            $wg = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
            # Las que borraste vos (Apps del Sistema) no vuelven
            $noVolver = @(Elegidos 'db'); $fB = Join-Path $env:ProgramData 'Brio\apps_borradas.txt'
            if (Test-Path -LiteralPath $fB) { $noVolver += @(Get-Content -LiteralPath $fB) }
            foreach ($m in @(@('Microsoft.WindowsNotepad', '9MSMLRH6LZF3', 'Bloc de notas'), @('Microsoft.Windows.Photos', '9WZDNCRFJBH4', 'Fotos'), @('Microsoft.WindowsCalculator', '9WZDNCRFHVN5', 'Calculadora'), @('Microsoft.Paint', '9PCFS5B6T72H', 'Paint'), @('Microsoft.ScreenSketch', '9MZ95KL8MR0L', 'Recortes'))) {
                if (Get-AppxPackage -AllUsers -Name $m[0] -ErrorAction SilentlyContinue) { continue }
                if ($noVolver -contains $m[0]) { Log 'INFO' ($m[2] + ': la borraste vos, no se vuelve a instalar'); continue }
                if (-not [IO.File]::Exists($wg)) { Log 'AVISO' ('te falta ' + $m[2] + ' y no hay winget para instalarla'); continue }
                Say ('  Instalando ' + $m[2] + '...')
                & $wg install --id $m[1] --source msstore --accept-package-agreements --accept-source-agreements --silent 2>&1 | Out-Null
                Res ([bool](Get-AppxPackage -AllUsers -Name $m[0] -ErrorAction SilentlyContinue)) ($m[2] + ' instalada')
            }
            Say '  Revisando los componentes de Windows, un momento...'
            # Submenu: las apps antiguas que elegiste borrar (las que dejaste sin marcar se quedan)
            $selOld = Elegidos 'dold'
            $pats = $(if ($null -ne $selOld) { @($selOld) } else { @($Elegibles.dold | ForEach-Object { $_.Id }) })
            $funDe = @{ 'Internet-Explorer-Optional-amd64' = 'Browser.InternetExplorer*'; 'WindowsMediaPlayer' = 'Media.WindowsMediaPlayer*'; 'FaxServicesClientPackage' = 'Print.Fax.Scan*'; 'Printing-XPSServices-Features' = 'XPS.Viewer*' }
            foreach ($f in @($funDe.Keys | Where-Object { $pats -contains $funDe[$_] })) {
                $x = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
                if ((-not $x) -or ([string]$x.State -like 'Disabled*')) { continue }
                Disable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -ErrorAction SilentlyContinue | Out-Null
                $est = [string](Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue).State
                Res (($est -like 'Disabled*') -or ($est -eq 'DisablePending')) ('funcion ' + $f + ' desactivada (' + $est + ')')
            }
            $caps = @(try { Get-WindowsCapability -Online -ErrorAction Stop } catch { Log 'ATENCION' ('no se pudo leer los componentes de Windows: ' + $_.Exception.Message) })
            foreach ($pat in $pats) {
                foreach ($c in @($caps | Where-Object { ($_.Name -like $pat) -and ([string]$_.State -eq 'Installed') })) {
                    # Bloc de notas y Paint clasicos solo se quitan si ya esta el moderno
                    if (($c.Name -like 'Microsoft.Windows.Notepad.System*') -and -not (Get-AppxPackage -AllUsers -Name 'Microsoft.WindowsNotepad' -ErrorAction SilentlyContinue)) { Log 'OMITIDO' 'Bloc de notas clasico se queda: falta el moderno'; continue }
                    if (($c.Name -like 'Microsoft.Windows.MSPaint*') -and -not (Get-AppxPackage -AllUsers -Name 'Microsoft.Paint' -ErrorAction SilentlyContinue)) { Log 'OMITIDO' 'Paint clasico se queda: falta el moderno'; continue }
                    try { Remove-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null } catch { Log 'ATENCION' ('no se pudo quitar ' + $c.Name + ': ' + $_.Exception.Message) }
                    Res ([string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Installed' } }) -ne 'Installed') ('app antigua quitada: ' + $c.Name)
                }
            }
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Say '  Recortando el espacio que ya no se usa...'
            & "$env:windir\System32\dism.exe" /Online /Cleanup-Image /StartComponentCleanup 2>&1 | Out-Null
            Set-Content -Path (Join-Path $dm 'sv_dold.txt') -Value 'ok'
            Opt-Fin 'Apps antiguas quitadas (algunas se aplican al reiniciar)'
        }
        R = {
            Opt-Ini 'Apps antiguas (restaurar)'
            Say '  Reinstalando las apps antiguas (hace falta internet)...'
            foreach ($f in 'Internet-Explorer-Optional-amd64', 'WindowsMediaPlayer', 'FaxServicesClientPackage', 'Printing-XPSServices-Features') {
                $x = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
                if ((-not $x) -or ([string]$x.State -eq 'Enabled')) { continue }
                Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction SilentlyContinue | Out-Null
                $est = [string](Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue).State
                Res (($est -eq 'Enabled') -or ($est -eq 'EnablePending')) ('funcion ' + $f + ' activada (' + $est + ')')
            }
            $caps = @(try { Get-WindowsCapability -Online -ErrorAction Stop } catch { Log 'ATENCION' ('no se pudo leer los componentes de Windows: ' + $_.Exception.Message) })
            foreach ($pat in 'Microsoft.Windows.Notepad.System*', 'Microsoft.Windows.MSPaint*', 'Microsoft.Windows.WordPad*', 'Media.WindowsMediaPlayer*', 'App.StepsRecorder*', 'Microsoft.Windows.PowerShell.ISE*', 'Browser.InternetExplorer*', 'XPS.Viewer*', 'Print.Fax.Scan*', 'MathRecognizer*') {
                foreach ($c in @($caps | Where-Object { ($_.Name -like $pat) -and ([string]$_.State -ne 'Installed') })) {
                    Add-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null
                    Res ([string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Error' } }) -eq 'Installed') ('app antigua instalada: ' + $c.Name)
                }
            }
            Remove-Item -Path (Join-Path $env:ProgramData 'Brio\sv_dold.txt') -Force -ErrorAction SilentlyContinue
            Opt-Fin 'Apps antiguas restauradas'
        }
    },
    @{
        Id = 'dball'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar las apps modernas de Windows y quedarte solo con las antiguas? (SIN VUELTA ATRAS: Bloc de notas, Fotos, Paint, reproductor, Reloj, Camara, Clima y mas)'
        Hace = 'desinstala para todos los usuarios y saca de las cuentas nuevas todas las apps modernas de Windows que se pueden borrar, menos la Store, el instalador de apps (winget), Terminal, Xbox y Gaming Services, y lo que Windows necesita para funcionar. Si te falta alguna antigua (Bloc de notas de sistema, Paint clasico, WordPad, Media Player clasico) la instala antes, y despues recorta el espacio que ya no se usa. La Calculadora, la captura de pantalla (Win+Shift+S), los codecs de video e imagen y los paneles de audio y video de tu fabricante se quedan. Es la contraria de "Borrar las apps antiguas" y no se puede marcar junto con ella.'
        Favor = 'menos procesos, menos RAM y mucho espacio libre en disco.'
        Contra = 'NO TIENE RESTABLECIMIENTO: Fotos, Bloc de notas, Paint y las demas se van. Algunas se pueden reinstalar a mano desde la Store o con winget; si se rompe algo, hay que reinstalar Windows.'
        S = {
            Opt-Ini 'Todas las apps modernas'
            # Primero se completa el set clasico: lo que falte se instala (hace falta internet)
            Say '  Revisando las apps antiguas, un momento...'
            $capsA = Get-WindowsCapability -Online -ErrorAction SilentlyContinue
            foreach ($pat in 'Microsoft.Windows.Notepad.System*', 'Microsoft.Windows.MSPaint*', 'Microsoft.Windows.WordPad*', 'Media.WindowsMediaPlayer*', 'App.StepsRecorder*') {
                foreach ($c in @($capsA | Where-Object { ($_.Name -like $pat) -and ([string]$_.State -ne 'Installed') })) {
                    Add-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null
                    Res ([string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Error' } }) -eq 'Installed') ('app antigua instalada: ' + $c.Name)
                }
            }
            Say '  Desinstalando las apps modernas, un momento...'
            $keep = $KeepModernas
            $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
            # Submenu: las apps modernas que elegiste borrar (las que dejaste sin marcar se quedan)
            $selAll = Elegidos 'dball'
            $mods = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { (-not $_.IsFramework) -and (-not $_.NonRemovable) -and ($_.SignatureKind -ne 'System') -and ($_.Name -notmatch $keep) -and (($null -eq $selAll) -or ($selAll -contains $_.Name)) } | Sort-Object Name -Unique)
            $k = 0
            foreach ($a in $mods) {
                Paso $k $mods.Count; $k++
                Remove-AppxPackage -Package $a.PackageFullName -AllUsers -ErrorAction SilentlyContinue
                foreach ($pp in @($prov | Where-Object { $_.DisplayName -eq $a.Name })) { Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction SilentlyContinue | Out-Null }
                Res (-not (Get-AppxPackage -AllUsers -Name $a.Name -ErrorAction SilentlyContinue)) ('app ' + $a.Name + ' borrada')
            }
            Paso $mods.Count $mods.Count
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Say '  Recortando el espacio que ya no se usa...'
            & "$env:windir\System32\dism.exe" /Online /Cleanup-Image /StartComponentCleanup 2>&1 | Out-Null
            Set-Content -Path (Join-Path $dm 'sv_dball.txt') -Value 'ok2'   # 'ok' = hasta la 1.0.16, que dejaba Fotos
            Opt-Fin 'Apps modernas borradas'
        }
    },
    @{
        Id = 'rbs'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar las copias de seguridad de las actualizaciones de Windows? (SIN VUELTA ATRAS: libera varios GB; ya no se pueden desinstalar las actualizaciones)'
        Hace = 'corre DISM con ResetBase: borra del almacen de componentes (WinSxS) las versiones viejas de cada componente que dejaron las actualizaciones.'
        Favor = 'libera varios GB de disco.'
        Contra = 'NO TIENE RESTABLECIMIENTO: ya no podes desinstalar las actualizaciones que tenes puestas ni volver a una version anterior de un componente. Si una actualizacion rompe algo, la unica salida es reinstalar Windows. Tarda varios minutos.'
        S = {
            Opt-Ini 'Almacen de componentes (ResetBase)'
            Say '  Limpiando el almacen de componentes (DISM), puede tardar muchos minutos...'
            & "$env:windir\System32\dism.exe" /Online /Cleanup-Image /StartComponentCleanup /ResetBase 2>&1 | Out-Null
            $codD = $LASTEXITCODE
            # 3010 = termino bien pero pide reiniciar
            $okD = (($codD -eq 0) -or ($codD -eq 3010))
            if ($codD -eq 3010) { Log 'INFO' 'DISM pide reiniciar para terminar'; $script:Reinicio = $true }
            if ((-not $okD) -and ($codD -eq -2146498554)) {
                # 0x800F0806: Windows tiene cambios pendientes de reiniciar (ej: despues de quitar componentes). No es un fallo real
                $script:OptP++; $script:Reinicio = $true
                Say '  Windows tiene cambios pendientes de reiniciar. Reinicia la PC y volve a aplicar esta opcion.' 'Yellow'
                Log 'PENDIENTE' 'DISM no pudo empezar porque Windows espera un reinicio (0x800F0806)'
            } else {
                Res $okD ('DISM ResetBase (codigo ' + $codD + ')')
            }
            if ($okD) {
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_rbs.txt') -Value 'ok'
            }
            Opt-Fin 'Copias de las actualizaciones borradas'
        }
    },
    @{
        Id = 'drs'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar los drivers viejos y los de hardware que ya no usas? (SIN VUELTA ATRAS: impresoras, joysticks y dispositivos desconectados incluidos)'
        Hace = 'borra del almacen de drivers todos los drivers de terceros que ningun dispositivo instalado esta usando: versiones viejas de drivers y los de hardware que ya no tenes. Los que estan en uso Windows no los deja borrar.'
        Favor = 'libera de 1 a varios GB y saca drivers viejos que pueden dar conflictos.'
        Contra = 'NO TIENE RESTABLECIMIENTO: si volves a enchufar una impresora, un joystick u otro dispositivo viejo, tenes que bajar su driver de nuevo (o Windows Update lo busca). El driver de tu placa de video en uso no se toca. No la uses junto con la busqueda de drivers apagada de Windows Update: un dispositivo nuevo se quedaria sin driver.'
        S = {
            Opt-Ini 'Drivers sin uso'
            Say '  Revisando el almacen de drivers, un momento...'
            $infs = @([regex]::Matches((& "$env:windir\System32\pnputil.exe" /enum-drivers | Out-String), '(?i)\boem\d+\.inf\b') | ForEach-Object { $_.Value.ToLower() } | Sort-Object -Unique)
            $borr = 0; $k = 0
            foreach ($inf in $infs) {
                Paso $k $infs.Count; $k++
                & "$env:windir\System32\pnputil.exe" /delete-driver $inf 2>&1 | Out-Null
                if ($LASTEXITCODE -eq 0) { $borr++; Log 'OK' ('driver borrado: ' + $inf) } else { Log 'INFO' ('en uso, se deja: ' + $inf) }
            }
            Paso $infs.Count $infs.Count
            Say ('  Drivers borrados: ' + $borr + ' de ' + $infs.Count)
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_drs.txt') -Value 'ok'
            Opt-Fin 'Drivers sin uso borrados'
        }
    },
    @{
        Id = 'wre'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar el entorno de recuperacion de Windows? (SIN VUELTA ATRAS: ya no podes reparar el arranque ni usar Restablecer esta PC)'
        Hace = 'desactiva el Entorno de recuperacion de Windows (WinRE) y borra su imagen (Winre.wim).'
        Favor = 'libera unos 500 MB a 1 GB de disco.'
        Contra = 'NO TIENE RESTABLECIMIENTO: si Windows no arranca, ya no tiene el menu de reparacion ni "Restablecer esta PC": la unica salida es reinstalar Windows desde un pendrive.'
        S = {
            Opt-Ini 'Entorno de recuperacion (WinRE)'
            & reagentc.exe /disable 2>&1 | Out-Null
            $okR = ($LASTEXITCODE -eq 0)
            $wim = Join-Path $env:SystemRoot 'System32\Recovery\Winre.wim'
            if (Test-Path -LiteralPath $wim) {
                & takeown.exe /f $wim 2>&1 | Out-Null
                & icacls.exe $wim /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
                Remove-Item -LiteralPath $wim -Force -ErrorAction SilentlyContinue
            }
            Res ($okR -and (-not (Test-Path -LiteralPath $wim))) 'WinRE desactivado y su imagen borrada'
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_wre.txt') -Value 'ok'
            Opt-Fin 'Entorno de recuperacion borrado'
        }
    },
    @{
        Id = 'lang'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar los paquetes de idiomas que no usas? (SIN VUELTA ATRAS: escritura, voz y reconocimiento de otros idiomas)'
        Hace = 'quita los componentes de idioma (escritura a mano, reconocimiento de texto, voz y lectura en voz alta) de todos los idiomas que no tenes en tu lista de idiomas ni son ingles.'
        Favor = 'libera espacio y saca componentes que nunca usas.'
        Contra = 'NO TIENE RESTABLECIMIENTO: si despues agregas otro idioma, Windows lo vuelve a bajar por internet, pero lo borrado no vuelve solo. Tu idioma y el ingles no se tocan.'
        S = {
            Opt-Ini 'Paquetes de idioma'
            $usa = @(); try { $usa = @(Get-WinUserLanguageList | ForEach-Object { ($_.LanguageTag -split '-')[0].ToLower() }) } catch { }
            $usa += 'en'
            $usa = @($usa | Sort-Object -Unique)
            $idi = @(Get-WindowsCapability -Online -ErrorAction SilentlyContinue | Where-Object { ($_.Name -like 'Language.*') -and ([string]$_.State -eq 'Installed') } | Where-Object {
                $tag = ($_.Name -split '~~~')[1]
                $tag -and ($usa -notcontains (($tag -split '-')[0].ToLower()))
            })
            $k = 0
            foreach ($c in $idi) {
                Paso $k $idi.Count; $k++
                try { Remove-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null } catch { Log 'ATENCION' ('no se pudo quitar ' + $c.Name + ': ' + $_.Exception.Message) }
                Res ([string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Installed' } }) -ne 'Installed') ('idioma quitado: ' + $c.Name)
            }
            Paso $idi.Count $idi.Count
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_lang.txt') -Value 'ok'
            Opt-Fin 'Paquetes de idioma borrados'
        }
    },
    @{
        Id = 'acc'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar las ayudas de accesibilidad y de voz? (SIN VUELTA ATRAS: lectura en voz alta, dictado, escritura a mano, OCR y Braille)'
        Hace = 'desinstala de Windows los componentes de voz (lector de pantalla y dictado), reconocimiento de escritura a mano, lector de texto en imagenes (OCR) y soporte Braille, para todos los idiomas incluido el tuyo. Tambien apaga los carteles de Teclas especiales, Filtro y Alternar que aparecen al apretar Shift 5 veces.'
        Favor = 'libera espacio y saca componentes que no usas si no necesitas esas ayudas.'
        Contra = 'NO TIENE RESTABLECIMIENTO desde la app: si algun dia los necesitas (Narrador, dictado por voz, lapiz), hay que bajarlos de nuevo desde Configuracion > Accesibilidad / Idioma. No es para quien usa estas ayudas.'
        S = {
            Opt-Ini 'Accesibilidad y voz'
            $ayu = @(@(try { Get-WindowsCapability -Online -ErrorAction Stop } catch { Log 'ATENCION' ('no se pudo leer los componentes de Windows: ' + $_.Exception.Message) }) | Where-Object { ($_.Name -match '^(Language\.(Speech|TextToSpeech|Handwriting|OCR)|Accessibility\.Braille)') -and ([string]$_.State -eq 'Installed') })
            $k = 0
            foreach ($c in $ayu) {
                Paso $k $ayu.Count; $k++
                try { Remove-WindowsCapability -Online -Name $c.Name -ErrorAction SilentlyContinue | Out-Null } catch { Log 'ATENCION' ('no se pudo quitar ' + $c.Name + ': ' + $_.Exception.Message) }
                Res ([string](& { try { (Get-WindowsCapability -Online -Name $c.Name -ErrorAction Stop).State } catch { 'Installed' } }) -ne 'Installed') ('quitado: ' + $c.Name)
            }
            Paso $ayu.Count $ayu.Count
            Reg-Set 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' 'REG_SZ' '506'
            Reg-Set 'HKCU:\Control Panel\Accessibility\Keyboard Response' 'Flags' 'REG_SZ' '122'
            Reg-Set 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags' 'REG_SZ' '58'
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_acc.txt') -Value 'ok'
            Opt-Fin 'Accesibilidad y voz borradas'
        }
    },
    @{
        Id = 'dfe'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar del disco las caracteristicas de Windows que estan apagadas? (SIN VUELTA ATRAS: para volver a activarlas hace falta internet; tarda varios minutos)'
        Hace = 'borra del disco los archivos de las caracteristicas de Windows que estan apagadas (las de "Activar o desactivar las caracteristicas de Windows"), como hace tiny11. No toca las que estan prendidas, ni DirectPlay, los componentes heredados ni .NET 3.5, que usan juegos viejos.'
        Favor = 'libera espacio en el disco de Windows: lo que nunca vas a prender deja de ocupar lugar.'
        Contra = 'NO TIENE RESTABLECIMIENTO: para volver a activar una de esas caracteristicas, Windows tiene que bajarla de Windows Update (hace falta internet, y en PCs de empresa con WSUS puede no andar).'
        S = {
            Opt-Ini 'Caracteristicas apagadas'
            $deja = @('DirectPlay', 'LegacyComponents', 'NetFx3')
            $fts = @(Get-WindowsOptionalFeature -Online -ErrorAction SilentlyContinue | Where-Object { ([string]$_.State -eq 'Disabled') -and ($deja -notcontains [string]$_.FeatureName) })
            if ($fts.Count -eq 0) { Ya-Estaba; Say '  No hay caracteristicas apagadas con archivos en el disco.' 'Yellow' }
            else {
                Say ('  Borrando del disco ' + $fts.Count + ' caracteristicas apagadas: puede tardar varios minutos...')
                $okN = 0; $malN = 0; $k = 0
                foreach ($f in $fts) {
                    Paso $k $fts.Count; $k++
                    try { Disable-WindowsOptionalFeature -Online -FeatureName $f.FeatureName -Remove -NoRestart -ErrorAction Stop | Out-Null; $okN++; Log 'OK' ('borrada del disco: ' + $f.FeatureName) }
                    catch { $malN++; Log 'INFO' ('no se pudo borrar ' + $f.FeatureName + ': ' + ($_.Exception.Message -replace '\s+', ' ')) }
                }
                Paso $fts.Count $fts.Count
                Res ($okN -gt 0) ('caracteristicas borradas del disco: ' + $okN + ' de ' + $fts.Count)
                if ($malN -gt 0) { Say ('  ' + $malN + ' no se pudieron borrar (Windows no lo permite en esas): mira el log.') 'Yellow' }
            }
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_dfe.txt') -Value 'ok'
            Opt-Fin 'Caracteristicas apagadas borradas del disco'
        }
    },
    @{
        Id = 'dvm'; Seccion = 'BORRAR PARTES DE WINDOWS (SIN VUELTA ATRAS)'
        Q = '- Desea borrar las maquinas virtuales de Windows? (SIN VUELTA ATRAS: Hyper-V, Windows Sandbox, WSL y la Plataforma de maquina virtual; pide reiniciar)'
        Hace = 'apaga y borra del disco Hyper-V, Windows Sandbox, el Subsistema de Windows para Linux (WSL), la Plataforma de maquina virtual y la Plataforma del hipervisor. No toca la seguridad basada en virtualizacion (VBS) ni la integridad de memoria: esas tienen sus propias opciones.'
        Favor = 'libera espacio y saca de Windows las maquinas virtuales que un gamer casi nunca usa.'
        Contra = 'NO TIENE RESTABLECIMIENTO: dejan de andar WSL, Docker, Windows Sandbox, las maquinas virtuales y los emuladores de Android que usan Hyper-V. Para volver a tenerlas hay que activarlas en "Activar o desactivar las caracteristicas de Windows", con internet.'
        S = {
            Opt-Ini 'Maquinas virtuales de Windows'
            $hayVm = 0
            $vms = @('Microsoft-Hyper-V-All', 'Containers-DisposableClientVM', 'Microsoft-Windows-Subsystem-Linux', 'VirtualMachinePlatform', 'HypervisorPlatform')
            for ($k = 0; $k -lt $vms.Count; $k++) {
                $f = $vms[$k]
                Paso $k $vms.Count
                $ft = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
                if (-not $ft) { Log 'OMITIDO' ($f + ' no existe en este Windows'); continue }
                $hayVm++
                if ([string]$ft.State -eq 'DisabledWithPayloadRemoved') { Ya-Estaba; continue }
                $okF = $true
                try { Disable-WindowsOptionalFeature -Online -FeatureName $f -Remove -NoRestart -ErrorAction Stop | Out-Null } catch { $okF = $false }
                Res $okF ('apagada y borrada: ' + $f)
            }
            Paso $vms.Count $vms.Count
            if ($hayVm -eq 0) { Log 'OMITIDO' 'este Windows no tiene maquinas virtuales para borrar' }
            $dm = Join-Path $env:ProgramData 'Brio'; if (-not (Test-Path $dm)) { New-Item -Path $dm -ItemType Directory -Force | Out-Null }
            Set-Content -Path (Join-Path $dm 'sv_dvm.txt') -Value 'ok'
            Opt-Fin 'Maquinas virtuales borradas (se aplica al reiniciar)'
        }
    },
    @{
        # Antes (v1.0.11) iba dentro de "rsv". Ahora va aparte, nunca en un perfil, y la app avisa antes de aplicarla.
        Id = 'xbs'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea apagar los servicios de Xbox? (SOLO si no usas Xbox, Game Pass, Minecraft ni joysticks de Xbox)'
        Hace = 'apaga los servicios de Xbox Live: inicio de sesion, guardado en la nube, red de Xbox y accesorios de Xbox. No toca Gaming Services.'
        Favor = 'unos pocos MB menos: estos servicios casi siempre estan parados si no usas Xbox.'
        Contra = 'Game Pass, Minecraft (Bedrock y el Launcher), los juegos de la Store con guardado en la nube, el chat de Xbox y la configuracion de los joysticks de Xbox dejan de andar hasta que lo restablezcas.'
        S = {
            Opt-Ini 'Servicios de Xbox'
            foreach ($n in $ServiciosXbox) {
                Svc $n 'disabled' '4'
                Svc-Parar $n
            }
            Opt-Fin 'Servicios de Xbox desactivados'
        }
        R = {
            Opt-Ini 'Servicios de Xbox (restaurar)'
            foreach ($n in $ServiciosXbox) { Svc $n 'demand' '3' }
            Opt-Fin 'Servicios de Xbox restaurados (manual, como vienen en Windows)'
        }
    },
    @{
        Id = 'svh'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea juntar los servicios de Windows en menos procesos? (Ahorra RAM; con menos de 4 GB Windows ya lo hace solo)'
        Hace = 'hace que Windows junte sus servicios en pocos procesos (svchost) en vez de uno por servicio, como ya hace solo en las PCs con menos de 3.5 GB de RAM.'
        Favor = 'ahorra varios cientos de MB de RAM y baja la cantidad de procesos.'
        Contra = 'si un servicio se cuelga puede arrastrar a los que comparten su proceso. Se aplica al reiniciar.'
        S = {
            Opt-Ini 'Servicios de Windows en menos procesos'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control' 'SvcHostSplitThresholdInKB' 'REG_DWORD' '67108864'
            Opt-Fin 'Servicios juntados en menos procesos (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Servicios de Windows en menos procesos (restaurar)'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control' 'SvcHostSplitThresholdInKB'
            Opt-Fin 'Servicios de Windows restaurados al valor por defecto (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'gpo'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea sacar trabajo de fondo con las directivas de Windows? (Las de gpedit.msc; anda tambien en Windows Home)'
        Hace = 'pone o quita las directivas de gpedit.msc (andan tambien en Windows Home) que elijas en una lista, todas de las que apagan trabajo de fondo: la telemetria y el seguimiento de los programas que instalas y abris, la ventana del Explorador que Windows 11 deja cargada de antemano en la RAM, el analisis de la memoria de los juegos que usan mucha, las trazas que Windows graba en cada arranque, apagado y suspension, el mantenimiento programado de diagnosticos, las apps que escuchan el microfono esperando una palabra clave, la descarga de modelos de voz y de fuentes, y el indexado de archivos cuando la notebook esta a bateria.'
        Favor = 'menos RAM, CPU, disco y red de fondo, sobre todo al prender y apagar la PC. No toca el antivirus, las actualizaciones ni las apps.'
        Contra = 'la primera ventana del Explorador puede tardar un instante mas. No podes despertar un asistente hablandole, algun documento puede no encontrar una fuente de internet y la busqueda de archivos se pone al dia recien al enchufar la notebook.'
        S = {
            Opt-Ini 'Directivas que sacan trabajo de fondo'
            # Sin lista (perfiles o consola) van todas. gpoon = las que marcaste para quitar
            $sel = Elegidos 'gpo'; $on = Elegidos 'gpoon'
            foreach ($x in $Directivas) {
                if (($null -ne $on) -and ($on -contains $x[3])) { Reg-Del $x[0] $x[1] }
                elseif (($null -eq $sel) -or ($sel -contains $x[3])) { Reg-Set $x[0] $x[1] 'REG_DWORD' $x[2] }
            }
            Opt-Fin 'Directivas de Windows al dia'
        }
        R = {
            Opt-Ini 'Directivas que sacan trabajo de fondo (restaurar)'
            foreach ($x in $Directivas) { Reg-Del $x[0] $x[1] }
            Opt-Fin 'Directivas quitadas: todo vuelve a como viene en Windows'
        }
    },
    @{
        Id = 'trz'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea apagar las grabaciones de fondo de Windows? (Libera RAM del nucleo que Windows reserva en cada arranque; pide reiniciar)'
        Hace = 'apaga grabaciones de diagnostico que Windows arranca solo cada vez que prendes la PC y que guardan datos en la RAM: las de telemetria (siguen grabando aunque el servicio de telemetria este apagado), las de red, WiFi y Escritorio remoto. Tambien apaga el contador de datos usados por cada programa (Ndu). No toca las del antivirus ni el Visor de eventos.'
        Favor = 'libera RAM del nucleo, que Windows no puede mandar al disco: unos 55 MB medidos en una PC con Windows 11 (en la tuya puede ser mas o menos).'
        Contra = 'Configuracion y el Administrador de tareas dejan de contar los datos que uso cada programa, y si falla el WiFi los informes de Windows traen menos detalle. Se aplica al reiniciar.'
        S = {
            Opt-Ini 'Grabaciones de fondo'
            $f = Join-Path $env:ProgramData 'Brio\trazas.txt'
            $ya = @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue)
            # Solo las que hoy arrancan. Se anotan para que Restablecer prenda esas y ninguna otra
            foreach ($n in @(Trazas-Fondo | Where-Object { $_.Start -eq 1 } | ForEach-Object { $_.Nombre })) {
                if ($ya -notcontains $n) {
                    New-Item -ItemType Directory -Path (Split-Path -Parent $f) -Force -ErrorAction SilentlyContinue | Out-Null
                    Add-Content -LiteralPath $f -Value $n
                }
                Traza-Poner $n 0
            }
            Svc 'Ndu' 'disabled' '4'
            Opt-Fin 'Grabaciones de fondo apagadas (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Grabaciones de fondo (restaurar)'
            $f = Join-Path $env:ProgramData 'Brio\trazas.txt'
            $hay = @(Trazas-Fondo | ForEach-Object { $_.Nombre })
            foreach ($n in @(Get-Content -LiteralPath $f -ErrorAction SilentlyContinue)) { if ($hay -contains $n) { Traza-Poner $n 1 } }
            Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
            Svc 'Ndu' 'auto' '2'
            Opt-Fin 'Grabaciones de fondo restauradas (se aplica al reiniciar)'
        }
    },
    @{
        Id = 'fab'; Seccion = 'APPS Y PROCESOS EN SEGUNDO PLANO'
        Q = '- Desea que tu placa y tus aparatos no instalen programas solos? (Armoury Crate, Razer Synapse y parecidos; pide reiniciar)'
        Hace = 'no deja que la placa madre ni los aparatos que enchufas instalen su programa solos: Windows deja de correr lo que el fabricante guardo en la BIOS (WPBT, asi vuelve Armoury Crate despues de formatear), de bajar la app de cada aparato y de abrir sus instaladores al conectarlo.'
        Favor = 'un mouse o una placa nueva ya no te deja un programa abierto todo el dia. Los drivers se instalan igual.'
        Contra = 'si queres el programa de la marca (luces, macros), lo bajas vos de su pagina. Lo que ya esta instalado no se borra. En notebooks con rastreo antirrobo en la BIOS (Absolute), ese rastreo no se reinstala solo.'
        S = {
            Opt-Ini 'Programas del fabricante'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager' 'DisableWpbtExecution' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Device Metadata' 'PreventDeviceMetadataFromNetwork' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Installer' 'DisableCoInstallers' 'REG_DWORD' '1'
            Opt-Fin 'La placa y los aparatos ya no instalan programas solos (se aplica al reiniciar)'
        }
        R = {
            Opt-Ini 'Programas del fabricante (restaurar)'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager' 'DisableWpbtExecution'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Device Metadata' 'PreventDeviceMetadataFromNetwork'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Installer' 'DisableCoInstallers'
            Opt-Fin 'La placa y los aparatos vuelven a instalar sus programas (se aplica al reiniciar)'
        }
    },
    @{
        # v1.0.13: "Rastreo y recopilacion de datos" (pv) se dividio en pv, pvu, pvw, pvs, pve, pvv, pvm y pvl. Despues se quitaron pvw (Wifi Sense, ya no existe) y pvl (DRM del Media Player viejo y Grupo Hogar, que ya no existe).
        # Cada una toca solo sus claves; quien ya tenia aplicada la opcion grande ve las ocho como aplicadas.
        Id = 'pv'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar el historial de actividad? (Windows deja de anotar y subir lo que abris)'
        Hace = 'apaga el historial de actividad: Windows deja de anotar los programas, archivos y paginas que abris y de subirlos a tu cuenta de Microsoft.'
        Favor = 'mas privacidad y una tarea menos en segundo plano.'
        Contra = 'no podes retomar en otro dispositivo lo que estabas haciendo en esta PC.'
        S = {
            Opt-Ini 'Historial de actividad'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'UploadUserActivities' 'REG_DWORD' '0'
            Opt-Fin 'Historial de actividad apagado'
        }
        R = {
            Opt-Ini 'Historial de actividad (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'UploadUserActivities'
            Opt-Fin 'Historial de actividad restaurado'
        }
    },
    @{
        Id = 'pvu'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar la ubicacion de Windows? (Las apps y las paginas ya no saben donde estas)'
        Hace = 'apaga el servicio de ubicacion de Windows (lfsvc) y el acceso de las apps y las paginas a tu ubicacion.'
        Favor = 'mas privacidad y un servicio menos en segundo plano.'
        Contra = 'las apps que usan la ubicacion, como el clima, los mapas o Buscar mi dispositivo, no la detectan.'
        S = {
            Opt-Ini 'Ubicacion de Windows'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocationScripting' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableWindowsLocationProvider' 'REG_DWORD' '1'
            Svc 'lfsvc' 'disabled' '4'
            Svc-Parar 'lfsvc'
            Opt-Fin 'Ubicacion de Windows apagada'
        }
        R = {
            Opt-Ini 'Ubicacion de Windows (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocationScripting'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableWindowsLocationProvider'
            Svc 'lfsvc' 'demand' '3'
            Opt-Fin 'Ubicacion de Windows restaurada'
        }
    },
    @{
        Id = 'pvs'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar la sincronizacion de ajustes en la nube? (Tema, idioma y contrasenas de wifi no se copian a tu cuenta)'
        Hace = 'apaga la copia de tus ajustes de Windows (tema, idioma, contrasenas de wifi y otras preferencias) a tu cuenta de Microsoft, y que el portapapeles pase a otros dispositivos.'
        Favor = 'mas privacidad y menos datos enviados.'
        Contra = 'tus ajustes no se copian a otras PCs con tu cuenta y el portapapeles no pasa entre dispositivos.'
        S = {
            Opt-Ini 'Sincronizacion de ajustes en la nube'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowCrossDeviceClipboard' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSync' 'REG_DWORD' '2'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSyncUserOverride' 'REG_DWORD' '1'
            Opt-Fin 'Sincronizacion de ajustes en la nube apagada'
        }
        R = {
            Opt-Ini 'Sincronizacion de ajustes en la nube (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowCrossDeviceClipboard'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSync'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSyncUserOverride'
            Opt-Fin 'Sincronizacion de ajustes en la nube restaurada'
        }
    },
    @{
        # v1.0.15: junta el aprendizaje de escritura (pve) y la voz en la nube (pvv). Con una sola parte aplicada sale "Desactualizada".
        Id = 'pve'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar el aprendizaje de escritura y la voz en la nube? (Windows deja de juntar lo que escribis y decis)'
        Hace = 'apaga la personalizacion de la escritura (Windows deja de juntar lo que escribis y dibujas con el lapiz, tus contactos y las sugerencias de texto), el reconocimiento de voz en linea y que las apps escuchen palabras clave de voz en segundo plano.'
        Favor = 'mas privacidad: lo que escribis no se usa para entrenar las sugerencias, tu voz no se manda a Microsoft y ninguna app queda escuchando.'
        Contra = 'el teclado tactil y la escritura a mano sugieren peor las palabras, y el dictado en linea y los asistentes por voz no andan hasta que lo restablezcas.'
        S = {
            Opt-Ini 'Aprendizaje de escritura y voz en la nube'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Input\TIPC' 'Enabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\input\Settings' 'InsightsEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAccepted' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps' 'AgentActivationEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps' 'AgentActivationLastUsed' 'REG_DWORD' '0'
            Opt-Fin 'Aprendizaje de escritura y voz en la nube apagados'
        }
        R = {
            Opt-Ini 'Aprendizaje de escritura y voz en la nube (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization'
            Reg-Set 'HKCU\Software\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Input\TIPC' 'Enabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\input\Settings' 'InsightsEnabled' 'REG_DWORD' '1'
            Reg-Del 'HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAccepted'
            Reg-Set 'HKCU\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps' 'AgentActivationEnabled' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps' 'AgentActivationLastUsed' 'REG_DWORD' '1'
            Opt-Fin 'Aprendizaje de escritura y voz en la nube restaurados'
        }
    },
    @{
        Id = 'pvm'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar la descarga automatica de mapas? (Windows deja de bajar y actualizar mapas por su cuenta)'
        Hace = 'apaga la descarga y la actualizacion automatica de los mapas sin conexion y el trafico de red de la pagina de Mapas de Configuracion.'
        Favor = 'menos descargas en segundo plano.'
        Contra = 'los mapas sin conexion que bajaste no se actualizan solos.'
        S = {
            Opt-Ini 'Descarga automatica de mapas'
            Reg-Set 'HKLM\SYSTEM\Maps' 'AutoUpdateEnabled' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AutoDownloadAndUpdateMapData' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AllowUntriggeredNetworkTrafficOnSettingsPage' 'REG_DWORD' '0'
            Opt-Fin 'Descarga automatica de mapas apagada'
        }
        R = {
            Opt-Ini 'Descarga automatica de mapas (restaurar)'
            Reg-Set 'HKLM\SYSTEM\Maps' 'AutoUpdateEnabled' 'REG_DWORD' '1'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AutoDownloadAndUpdateMapData'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AllowUntriggeredNetworkTrafficOnSettingsPage'
            Opt-Fin 'Descarga automatica de mapas restaurada'
        }
    },
    @{
        Id = 'ter'; Seccion = 'SERVICIOS Y FUNCIONES QUE CASI NADIE USA'
        Q = '- Desea desactivar Teredo? (Tunel IPv6 que puede sumar latencia; puede afectar el chat de Xbox en PC)'
        Hace = 'apaga Teredo, un tunel que Windows usa para tener IPv6 cuando tu internet solo tiene IPv4. Casi no se usa: solo para algunas conexiones directas entre PCs.'
        Favor = 'una conexion de red virtual menos, y ningun programa intenta conectarse por ese tunel, que es mas lento que tu conexion normal.'
        Contra = 'puede afectar el chat de grupo de Xbox y el tipo de NAT de los juegos de Xbox en PC.'
        S = {
            Opt-Ini 'Teredo'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\TCPIP\v6Transition' 'Teredo_State' 'REG_SZ' 'Disabled'
            & netsh.exe interface teredo set state disabled 2>&1 | Out-Null
            Log 'INFO' 'Teredo apagado tambien con netsh'
            Opt-Fin 'Teredo desactivado'
        }
        R = {
            Opt-Ini 'Teredo (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\TCPIP\v6Transition' 'Teredo_State'
            & netsh.exe interface teredo set state default 2>&1 | Out-Null
            Log 'INFO' 'Teredo vuelto a su estado por defecto con netsh'
            Opt-Fin 'Teredo restaurado'
        }
    },
    @{
        # v1.0.13: "Telemetria de programas" se dividio en tp (Office), tpn (NVIDIA) y tps (PowerShell 7). Despues tpn se junto con nvl en nvx.
        # v1.0.15: tps vuelve a tp (Office y PowerShell 7 en una). Con una sola parte aplicada sale "Desactualizada".
        Id = 'tp'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea apagar la telemetria de Office y PowerShell 7? (Si no los tenes instalados no cambia nada)'
        Hace = 'apaga la telemetria y los comentarios de Office y sus tareas de envio de datos, y le pide a PowerShell 7 que no mande datos de uso a Microsoft (variable POWERSHELL_TELEMETRY_OPTOUT).'
        Favor = 'menos datos enviados y menos tareas de fondo.'
        Contra = 'ninguno en el uso normal.'
        S = {
            Opt-Ini 'Telemetria de Office y PowerShell 7'
            Reg-Set 'HKCU\Software\Policies\Microsoft\office\common\clienttelemetry' 'DisableTelemetry' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Policies\Microsoft\office\16.0\common\clienttelemetry' 'DisableTelemetry' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Policies\Microsoft\office\16.0\common\clienttelemetry' 'SendTelemetry' 'REG_DWORD' '3'
            Reg-Set 'HKCU\Software\Policies\Microsoft\office\16.0\common\feedback' 'Enabled' 'REG_DWORD' '0'
            Tarea '\Microsoft\Office\OfficeTelemetryAgentFallBack2016' 'disable'
            Tarea '\Microsoft\Office\OfficeTelemetryAgentLogOn2016' 'disable'
            Reg-Set 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'POWERSHELL_TELEMETRY_OPTOUT' 'REG_SZ' '1'
            Opt-Fin 'Telemetria de Office y PowerShell 7 desactivada'
        }
        R = {
            Opt-Ini 'Telemetria de Office y PowerShell 7 (restaurar)'
            Reg-Del 'HKCU\Software\Policies\Microsoft\office\common\clienttelemetry' 'DisableTelemetry'
            Reg-Del 'HKCU\Software\Policies\Microsoft\office\16.0\common\clienttelemetry' 'DisableTelemetry'
            Reg-Del 'HKCU\Software\Policies\Microsoft\office\16.0\common\clienttelemetry' 'SendTelemetry'
            Reg-Del 'HKCU\Software\Policies\Microsoft\office\16.0\common\feedback' 'Enabled'
            Tarea '\Microsoft\Office\OfficeTelemetryAgentFallBack2016' 'enable'
            Tarea '\Microsoft\Office\OfficeTelemetryAgentLogOn2016' 'enable'
            Reg-Del 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'POWERSHELL_TELEMETRY_OPTOUT'
            Opt-Fin 'Telemetria de Office y PowerShell 7 restaurada'
        }
    },
    @{
        # Solo restaurar: Brio ya no toca el archivo hosts. Queda para quien lo aplico con una version vieja
        # (Herramientas > Quitar el bloqueo de telemetria viejo, y Actualizar Windows lo quita antes de actualizar).
        Id = 'hst'; Seccion = 'PRIVACIDAD Y TELEMETRIA'
        Q = '- Desea quitar las lineas de telemetria que una version vieja de Brio agrego al archivo hosts?'
        Hace = 'saca del archivo hosts solo las lineas que agrego una version vieja de Brio y deja el resto como estaba.'
        Saltar = { (Respuesta 'hst') -ne 'R' }
        R = {
            Opt-Ini 'Bloqueo de telemetria de una version vieja (quitar)'
            $h = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
            if (-not (Hosts-Tiene $h)) {
                $script:OptS++
                Log 'OK' 'no habia lineas de Brio en el archivo hosts'
                Opt-Fin 'Archivo hosts sin lineas de Brio'
                return
            }
            try { [IO.File]::WriteAllLines($h, [string[]](Hosts-SinBrio ([IO.File]::ReadAllLines($h, [Text.Encoding]::Default))), [Text.Encoding]::Default) } catch { }
            if (Hosts-Tiene $h) { $script:OptT++; $script:OptF++; Log 'FALLO' ('no se pudieron quitar las lineas de Brio del archivo hosts' + (Causa-Error)) }
            else {
                $script:OptT++; Log 'OK' 'lineas de Brio quitadas del archivo hosts'
                # La copia que hacia la version vieja ya no hace falta: el archivo quedo como estaba antes
                Remove-Item -LiteralPath ($h + '.xuca.bak') -Force -ErrorAction SilentlyContinue
            }
            & ipconfig.exe /flushdns 2>&1 | Out-Null
            Opt-Fin 'Archivo hosts sin lineas de Brio'
        }
    },
    @{
        # v1.0.13: una sola opcion para Edge y Brave: actua solo sobre el que este instalado (antes eran eb y ebb). v1.0.17: suma Chrome
        Id = 'eb'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea reducir el bloat del navegador? (Edge, Chrome y Brave: sin barra lateral, compras, rewards, cripto ni IA de fondo; no los desinstala)'
        Hace = 'en Chrome saca el modelo de IA que baja solo (Gemini Nano, unos 4 GB de disco) y no lo deja abierto de fondo cuando lo cerras; en Edge apaga la barra lateral, compras, rewards, recomendaciones, el arranque en segundo plano e IA (Copilot sin leer tus paginas ni tu historial, escritura con IA, temas con IA, IA de DevTools y modelos de IA locales); en Brave apaga las recompensas, la billetera de cripto, la VPN y el chat con IA (Leo). Solo actua sobre el navegador que tengas instalado y no los desinstala.'
        Favor = 'navegadores mas livianos, sin publicidad y, con Chrome, unos 4 GB libres en el disco.'
        Contra = 'perdes esas funciones si las usabas. El navegador va a decir que lo administra una organizacion: es por estos ajustes.'
        S = {
            Opt-Ini 'Bloat del navegador'
            $nav = @(Navegadores-Instalados)
            if ($nav -contains 'edge') {
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'HubsSidebarEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeShoppingAssistantEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ShowMicrosoftRewards' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'PersonalizationReportingEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'MetricsReportingEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeFollowEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ShowRecommendationsEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'SpotlightExperiencesAndRecommendationsEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'PromotionalTabsEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'CopilotPageContext' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'CopilotCDPPageContext' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeEntraCopilotPageContext' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'Microsoft365CopilotChatIconEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeHistoryAISearchEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ComposeInlineEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'GenAILocalFoundationalModelSettings' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'BuiltInAIAPIsEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'AIGenThemesEnabled' 'REG_DWORD' '0'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'DevToolsGenAiSettings' 'REG_DWORD' '2'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ShareBrowsingHistoryWithCopilotSearchAllowed' 'REG_DWORD' '0'
            }
            if ($nav -contains 'chrome') {
                # 1 = no bajar el modelo de IA (y Chrome borra solo el que ya bajo, en OptGuideOnDeviceModel)
                Reg-Set 'HKLM\SOFTWARE\Policies\Google\Chrome' 'GenAILocalFoundationalModelSettings' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled' 'REG_DWORD' '0'
            }
            if ($nav -contains 'brave') {
                Reg-Set 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveRewardsDisabled' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveWalletDisabled' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveVPNDisabled' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveAIChatEnabled' 'REG_DWORD' '0'
            }
            if ($nav.Count -eq 0) { Opt-Fin 'No hay Edge, Chrome ni Brave instalados: no habia nada que reducir' } else { Opt-Fin ('Bloat del navegador reducido: ' + ($nav -join ' y ')) }
        }
        R = {
            Opt-Ini 'Bloat del navegador (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'HubsSidebarEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeShoppingAssistantEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ShowMicrosoftRewards'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'PersonalizationReportingEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'MetricsReportingEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeFollowEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ShowRecommendationsEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'SpotlightExperiencesAndRecommendationsEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'PromotionalTabsEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'CopilotPageContext'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'CopilotCDPPageContext'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeEntraCopilotPageContext'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'Microsoft365CopilotChatIconEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'EdgeHistoryAISearchEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ComposeInlineEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'GenAILocalFoundationalModelSettings'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'BuiltInAIAPIsEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'AIGenThemesEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'DevToolsGenAiSettings'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Edge' 'ShareBrowsingHistoryWithCopilotSearchAllowed'
            Reg-Del 'HKLM\SOFTWARE\Policies\Google\Chrome' 'GenAILocalFoundationalModelSettings'
            Reg-Del 'HKLM\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveRewardsDisabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveWalletDisabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveVPNDisabled'
            Reg-Del 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveAIChatEnabled'
            Opt-Fin 'Politicas de Edge, Chrome y Brave restauradas'
        }
    },
    @{
        Id = 'su'; Seccion = 'ACTUALIZACIONES Y STORE'
        Q = '- Desea frenar las actualizaciones automaticas de las apps de la Store? (Se actualizan solo cuando vos lo pidas)'
        Hace = 'las apps de la Store se actualizan solo cuando vos lo pidas.'
        Favor = 'no descargan nada en medio de una partida.'
        Contra = 'tenes que actualizarlas a mano cada tanto. Tambien frena las actualizaciones de los juegos de Game Pass, de Minecraft y de Gaming Services: algunos juegos no dejan jugar online hasta que los actualices desde la app de Xbox o la Store.'
        S = {
            Opt-Ini 'Actualizaciones de apps de la Store'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\WindowsStore' 'AutoDownload' 'REG_DWORD' '2'
            Opt-Fin 'Actualizaciones automaticas de la Store desactivadas'
        }
        R = {
            Opt-Ini 'Actualizaciones de apps de la Store (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\WindowsStore' 'AutoDownload'
            Opt-Fin 'Actualizaciones automaticas de la Store restauradas'
        }
    },
    @{
        Id = 'cam'; Seccion = 'INTERFAZ Y COMODIDAD'
        Q = '- Desea permitir que varias apps usen la camara a la vez? (Opcion avanzada de la camara de Windows)'
        Hace = 'activa el modo Frame Server general de Windows y abre la pagina de tu camara para que actives ahi "Permitir que varias aplicaciones usen la camara al mismo tiempo" (en Windows 11 reciente es un interruptor por camara y Brio no lo puede cambiar solo).'
        Favor = 'podes usar la camara en OBS, Discord, Teams, etc. a la vez sin que una bloquee a la otra.'
        Contra = 'el interruptor de tu camara lo tenes que activar vos a mano en la ventana que se abre (Configuracion > Bluetooth y dispositivos > Camaras > tu camara > Opciones avanzadas). Si no lo activas, puede no funcionar.'
        S = {
            Opt-Ini 'Camara en varias apps'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows Media Foundation\Platform' 'EnableFrameServerMode' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows Media Foundation\Platform' 'EnableFrameServerMode' 'REG_DWORD' '1'
            Abrir-Pagina 'ms-settings:camera'
            Opt-Fin 'Se abrio la pagina de camaras: elegi tu camara > Opciones avanzadas y activa "Permitir que varias aplicaciones usen la camara al mismo tiempo" (reinicia las apps que usan la camara)'
        }
        R = {
            Opt-Ini 'Camara en varias apps (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows Media Foundation\Platform' 'EnableFrameServerMode'
            Reg-Del 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows Media Foundation\Platform' 'EnableFrameServerMode'
            Opt-Fin 'Camara restaurada al valor de Windows'
        }
    },
    @{
        # v1.0.13: "Funciones de IA" se dividio en ia (Windows), iap (Bloc de notas y Paint) e iao (Copilot en Word y Excel)
        Id = 'ia'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea apagar las funciones de IA de Windows? (Click to Do, agente de Configuracion y Copilot en la busqueda)'
        Hace = 'apaga Click to Do, el agente de IA de Configuracion, Copilot en la busqueda y el acceso de las apps a la IA generativa de Windows.'
        Favor = 'menos procesos de IA y mas privacidad.'
        Contra = 'no podes usar Click to Do, el agente de Configuracion ni Copilot desde la busqueda. La app de Copilot no se borra: eso lo hace "Apps del Sistema".'
        S = {
            Opt-Ini 'Funciones de IA de Windows'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableSettingsAgent' 'REG_DWORD' '1'
            Reg-Set 'HKCU\Software\Microsoft\Windows\Shell\Copilot\BingChat' 'IsUserEligible' 'REG_DWORD' '0'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI' 'Value' 'REG_SZ' 'Deny'
            Opt-Fin 'Funciones de IA de Windows desactivadas'
        }
        R = {
            Opt-Ini 'Funciones de IA de Windows (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableSettingsAgent'
            Reg-Del 'HKCU\Software\Microsoft\Windows\Shell\Copilot\BingChat' 'IsUserEligible'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI' 'Value' 'REG_SZ' 'Allow'
            Opt-Fin 'Funciones de IA de Windows restauradas'
        }
    },
    @{
        Id = 'iap'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea apagar la IA del Bloc de notas y de Paint? (Reescribir, creador de imagenes, Cocreator, relleno y borrado generativo)'
        Hace = 'apaga la IA del Bloc de notas (reescribir y resumir) y la de Paint (creador de imagenes, Cocreator, relleno y borrado generativo, quitar fondo).'
        Favor = 'menos procesos de IA y mas privacidad.'
        Contra = 'perdes esas funciones del Bloc de notas y de Paint.'
        S = {
            Opt-Ini 'IA del Bloc de notas y Paint'
            Reg-Set 'HKLM\SOFTWARE\Policies\WindowsNotepad' 'DisableAIFeatures' 'REG_DWORD' '1'
            Reg-Del 'HKCU\Software\Microsoft\Notepad' 'ShowRewriteButton'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableImageCreator' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableCocreator' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableGenerativeFill' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableGenerativeErase' 'REG_DWORD' '1'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableRemoveBackground' 'REG_DWORD' '1'
            if ((Act 'NOTEPAD_CHK') -ge 6) { $script:OptP++ }
            Opt-Fin 'IA del Bloc de notas y Paint desactivada'
        }
        R = {
            Opt-Ini 'IA del Bloc de notas y Paint (restaurar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\WindowsNotepad' 'DisableAIFeatures'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableImageCreator'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableCocreator'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableGenerativeFill'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableGenerativeErase'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint' 'DisableRemoveBackground'
            Opt-Fin 'IA del Bloc de notas y Paint restaurada'
        }
    },
    @{
        Id = 'iao'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea apagar Copilot en Word y Excel? (Si no tenes Office no cambia nada)'
        Hace = 'apaga Copilot dentro de Word y Excel.'
        Favor = 'menos funciones de IA y mas privacidad en tus documentos.'
        Contra = 'perdes Copilot en Word y Excel.'
        S = {
            Opt-Ini 'Copilot en Word y Excel'
            Reg-Set 'HKCU\Software\Microsoft\Office\16.0\Word\Options' 'EnableCopilot' 'REG_DWORD' '0'
            Reg-Set 'HKCU\Software\Microsoft\Office\16.0\Excel\Options' 'EnableCopilot' 'REG_DWORD' '0'
            Opt-Fin 'Copilot en Word y Excel desactivado'
        }
        R = {
            Opt-Ini 'Copilot en Word y Excel (restaurar)'
            Reg-Del 'HKCU\Software\Microsoft\Office\16.0\Word\Options' 'EnableCopilot'
            Reg-Del 'HKCU\Software\Microsoft\Office\16.0\Excel\Options' 'EnableCopilot'
            Opt-Fin 'Copilot en Word y Excel restaurado'
        }
    },
    @{
        Id = 'db'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea borrar apps del sistema (apps basura)? (OneDrive, Copilot, IA y apps de fabrica como Spotify, Netflix, Teams u Outlook; no toca WhatsApp, Xbox ni la Store)'
        Hace = 'borra apps del sistema: OneDrive, Copilot, los paquetes de IA y las apps que vienen de fabrica.'
        Favor = 'mas espacio, menos RAM y menos procesos.'
        Contra = 'no tiene R: si queres alguna, la reinstalas desde la Store. Tus archivos de OneDrive en la PC no se borran: antes de quitarlo, Brio te pregunta si los mueve a tus carpetas de siempre (Escritorio, Documentos, Imagenes) y borra la carpeta OneDrive vacia (sin vuelta automatica: las rutas de tus programas cambian).'
        S = {
            Opt-Ini 'Apps basura'
            Say '  Revisando y desinstalando, un momento...'
            # Si al aplicar un perfil dijiste que seguis usando Copilot y la IA (XKEEP_db), no se tocan
            $conIa = (@(([string]$env:XKEEP_db) -split "`t") -notcontains 'Copilot')
            if ($conIa) {
                Reg-Set 'HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 'REG_DWORD' '1'
                Reg-Set 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 'REG_DWORD' '1'
                Reg-Set 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 'REG_DWORD' '0'
            } else { Log 'INFO' 'Copilot y la IA de Windows se dejan: dijiste que los usas' }
            Resps (Act 'DEBLOAT')
            if ($conIa) {
                Resps (Act 'IA_PAQ')
                Resps (Act 'IA_ARCH')
            }
            Opt-Fin 'Apps basura quitadas'
        }
    },
    @{
        # v1.0.16: "Quitar Edge y Bing" ya no es una opcion: repetia lo de "Apps del Sistema" (Edge, Bing y Primeros pasos) y de
        # "bng" (la busqueda web). v1.0.18: tampoco esta en Apps del Sistema (lo hacen los desinstaladores de Apps recomendadas). Queda solo su vuelta, para Herramientas > Volver a instalar Microsoft Edge (sin tarjeta, como "av").
        Id = 'edge'; Seccion = 'APPS, NAVEGADORES E IA'
        Q = '- Desea volver a instalar Microsoft Edge? (Si lo quitaste con Apps del Sistema o con una version vieja de Brio)'
        Hace = 'saca el bloqueo que pone Brio para que Edge no vuelva solo y lo instala con winget.'
        Saltar = { (Respuesta 'edge') -ne 'R' }
        R = {
            Opt-Ini 'Microsoft Edge (volver a instalar)'
            Reg-Del 'HKLM\SOFTWARE\Policies\Microsoft\EdgeUpdate' 'Install{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}'
            Resps (Act 'EDGE_BACK')
            Opt-Fin 'Edge reinstalado.'
        }
    },
    @{
        Id = 'drv'; Seccion = 'DRIVERS'
        Q = '- Desea buscar los drivers recomendados para tu PC? (Solo los necesarios; se abre la pagina oficial de cada uno)'
        Hace = 'revisa tu PC y te recomienda solo los drivers que aportan algo: lo que no tiene driver, la placa de video, el chipset de AMD el programa de tu mouse, teclado o auriculares de marca, de tu SSD y de otros aparatos (impresora, tableta grafica, volante, microfono, Stream Deck, capturadora, webcam, joystick, antena USB). Tambien te avisa si la BIOS esta vieja.'
        Favor = 'te abre la pagina oficial de cada cosa, con la ultima version, sin programas de mas.'
        Contra = 'la BIOS no se actualiza sola: se hace a mano desde la pagina de tu placa.'
        S = {
            Opt-Ini 'Drivers recomendados'
            Resps (Act 'DRIVERS')
            Opt-Fin 'Revision de drivers terminada'
        }
    },
    @{
        Id = 'ms_acc'; Seccion = 'CUENTA'
        Q = '- Desea borrar una cuenta de esta PC? (Elegis cual: usuario de Windows, de escuela o trabajo, o cuenta de Microsoft vinculada)'
        Hace = 'te deja elegir una cuenta de la PC y borrarla.'
        Favor = 'limpia cuentas viejas que ya no usas.'
        Contra = 'si tambien borras su carpeta, se pierden sus archivos. Si hay que limpiar todo el cache de cuentas de Microsoft, se cierra la sesion de Xbox y de la Store.'
        Antes = {
            'AVISO: despues de borrar una cuenta, reinicia la PC para que Configuracion deje de mostrarla.'
            'AVISO: si quitar solo una cuenta de Microsoft falla y aceptas limpiar todo el cache de cuentas, se cierra la sesion de Xbox y de la Microsoft Store (y de Teams u Office): volve a entrar en la app de Xbox para usar Game Pass y Minecraft.'
        }
        S = {
            Opt-Ini 'Borrar cuentas'
            Resps (Act 'MS_ACC_REMOVE')
            Opt-Fin 'Borrado de cuentas finalizado'
        }
    },
    @{
        Id = 'al'; Seccion = 'CUENTA'
        Q = '- Desea entrar a Windows sin contrasena? (Tu cuenta pasa a local sin contrasena: tocas Iniciar sesion y entras)'
        Hace = 'tu cuenta pasa a ser local y sin contrasena.'
        Favor = 'entras directo a Windows.'
        Contra = 'cualquiera que prenda la PC entra, y no anda el Escritorio remoto. Si tu cuenta era de Microsoft, la app de Xbox y la Store te piden entrar de nuevo (podes entrar solo en esas apps y Game Pass sigue andando).'
        Antes = {
            'AVISO: sin contrasena entra cualquiera que prenda la PC, y no anda el Escritorio remoto.'
            'AVISO: si tu cuenta es de Microsoft, Windows cierra la sesion al terminar y esto se abre solo al volver a entrar.'
            'AVISO: con la cuenta local, la app de Xbox y la Microsoft Store te piden entrar con tu cuenta de Microsoft de nuevo (elegi entrar solo en esa app). Game Pass y Minecraft siguen andando.'
        }
        S = {
            Opt-Ini 'Entrar sin contrasena'
            Resps (Act 'LOCALPW_OFF')
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoAdminLogon' 'REG_SZ' '0'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'DefaultPassword'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device' 'DevicePasswordLessBuildVersion' 'REG_DWORD' '0'
            Opt-Fin 'Cuenta sin contrasena: al prender la PC tocas Iniciar sesion y entras'
        }
        R = {
            Opt-Ini 'Entrar sin contrasena (restaurar)'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoAdminLogon' 'REG_SZ' '0'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'DefaultPassword'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device' 'DevicePasswordLessBuildVersion' 'REG_DWORD' '2'
            Abrir-Pagina 'ms-settings:signinoptions'
            Opt-Fin 'Restos del inicio automatico borrados. Para poner contrasena nueva usa la pagina que se abrio'
        }
    },
    @{
        Id = 'cta'; Seccion = 'CONFIRMAR CAMBIO DE CUENTA'
        Q = '- Desea terminar de quitar la contrasena ahora? (Se confirma el cambio y el script se cierra)'
        Antes = {
            '  Windows cerro la sesion para pasar tu cuenta a local. Falta quitar la contrasena.'
        }
        Saltar = {
            # Solo cuando se abre sola despues de pasar la cuenta a local
            return (-not $script:ModoCuenta)
        }
        Preguntar = $true
        N = {
            Log 'INFO' 'el usuario cancelo la confirmacion de la cuenta'
            Say '  Cancelado: tu cuenta sigue como estaba. Cuando quieras, volve a usar "Entrar sin contrasena" en la app.' 'Yellow'
        }
        S = {
            Opt-Ini 'Entrar sin contrasena'
            Resps (Act 'LOCALPW_FIN')
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoAdminLogon' 'REG_SZ' '0'
            Reg-Del 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'DefaultPassword'
            Reg-Set 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device' 'DevicePasswordLessBuildVersion' 'REG_DWORD' '0'
            Opt-Fin 'Cuenta sin contrasena: al prender la PC tocas Iniciar sesion y entras'
        }
    }
)

# Lo que llama la app (en otro hilo, con Comun.ps1 cargado). $salida = archivo donde la app lee el progreso.
function Correr-Debloat([string]$salida, [string]$carpeta) {
    $script:RpApagado = $false; $script:ModoCuenta = $false
    Correr-Opciones -Nombre 'debloat' -Titulo 'WINDOWS DEBLOAT' -Lista @($ListaOpciones | Where-Object { $_.Id -ne 'cta' }) -Rein $ReinDebloat -Salida $salida -Carpeta $carpeta
}

# Ventana de PowerShell a la vista, para lo que te pide datos:
#   -Consola herr: las herramientas de la app (la respuesta de cada una viene en XR_<id>, como siempre)
#   -Consola cta:  se abre sola al volver a entrar a Windows, despues de pasar tu cuenta a local
function Correr-DebloatConsola([string]$modo, [string]$carpeta) {
    $script:XConsola = $true
    $script:RpApagado = $false
    $script:ModoCuenta = ($modo -eq 'cta')
    try { $Host.UI.RawUI.WindowTitle = ('Br' + [string][char]0xED + 'o') } catch { }
    $ids = $(if ($script:ModoCuenta) { @('cta') } else { @('rp', 'ver', 'ms_acc', 'al') })
    Correr-Opciones -Nombre 'debloat' -Titulo 'WINDOWS DEBLOAT' -Lista @($ListaOpciones | Where-Object { $ids -contains $_.Id }) -Rein $ReinDebloat -Salida '' -Carpeta $carpeta
    if ($script:ModoCuenta -and $script:Reinicio) {
        Write-Host ''
        if ((Read-Host 'Desea reiniciar ahora? [S] Si  [N] No') -match '^[sS]') {
            Write-Host 'Reiniciando en 10 segundos...'
            & shutdown.exe /r /t 10
        } else { Write-Host 'Reinicia cuando puedas.' }
    }
    Write-Host ''
    [void](Read-Host 'Listo. Presiona Enter para cerrar esta ventana')
}

if ($Consola) {
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) {
        Write-Host 'Pidiendo permisos de administrador...'
        try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Consola ' + $Consola) } catch { }
        exit
    }
    . ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Comun.ps1'))))
    Correr-DebloatConsola $Consola $PSScriptRoot
}

# Mapa de Brío

Para saber qué tocar sin releer todo. Está hecho sobre el commit `38f5a87` (548 funciones y archivos, 1726 relaciones, 19 grupos). Los nombres de función no cambian seguido; los números de línea sí, así que buscá por nombre.

## Cómo se conectan los archivos

```mermaid
flowchart TD
    bat["Brio.bat / install.ps1"] --> app["Brio.ps1<br/>ventana, páginas y chequeos<br/>301 funciones"]
    app -->|"listas de juegos, energía, afinidad"| gam["scripts/Gaming.ps1<br/>opciones de rendimiento"]
    app -->|"navegadores, programas de inicio"| deb["scripts/Debloat.ps1<br/>servicios, directivas, privacidad"]
    app -->|"qué hay instalado y qué va en esta PC"| sui["scripts/Suite.ps1<br/>Suite Optimizada"]
    app -->|"variables CLEAN_*"| lim["scripts/Limpieza.ps1"]
    gam ==> com["scripts/Comun.ps1<br/>registro, servicios, tareas, log<br/>73 funciones"]
    deb ==> com
    sui --> com
    lim --> com
    lang["lang/en-en<br/>opciones.txt y textos.txt"] -.->|"Traducir"| app
```

Las flechas gruesas son las dependencias más fuertes (Gaming 49, Debloat 43, Suite 7, Limpieza 3): un cambio en `Comun.ps1` afecta a los cuatro scripts.

## Los tres recorridos que más se tocan

```mermaid
flowchart LR
    subgraph Opciones
        A1["Aplicar-Seleccion"] --> A2["Revisar-Conflictos"] --> A3["Submenu-Opcion"] --> A4["Preguntar-Punto"] --> A5["Correr"] --> A6["Correr-Opciones<br/>(Comun.ps1)"]
    end
    subgraph Suite
        S1["Instalar-Suite"] --> S2["Preguntar-Suite"] --> S3["Correr"] --> S4["Correr-Suite<br/>(Suite.ps1)"] --> S5["Resultado-Suite"] --> S6["Elegir-Predeterminadas"]
    end
    subgraph BIOS
        B1["Abrir-Bios"] --> B2["Leer-Bios"] --> B3["Compat-Bios<br/>Ruta-Bios<br/>Item-Bios"]
        B2 --> B4["Contar-Bios<br/>Resultado-Bios"]
    end
```

## Quiero cambiar…

| Qué | Dónde |
|---|---|
| Una opción de rendimiento (mouse, antivirus, Nitro, plan de energía) | `scripts/Gaming.ps1`: buscá `Id = '...'`. La acción que ejecuta está en `Gaming-Act` |
| Una opción de limpieza de Windows, un servicio o una directiva | `scripts/Debloat.ps1`: `Id = '...'`, `Elegible '...'` (servicios) o `$Directivas` |
| Si una opción figura aplicada, sin aplicar o desactualizada | `Brio.ps1`: `$Chequeos` |
| Opciones que se pisan entre sí | `Brio.ps1`: `$Conflictos` e `$Hijas` |
| Orden de las opciones y perfiles | `Brio.ps1`: `$OrdenOpc`, `$OrdenSec`, `$Perfiles` |
| Programas de la Suite Optimizada | `scripts/Suite.ps1`: `$SuiteApps`. La pantalla está en `Brio.ps1`: `Nueva-TarjetaSuite`, `Actualizar-Suite`, `Preguntar-Suite` |
| Apps recomendadas (solo un enlace) | `Brio.ps1`: `$AppsRec` |
| Revisión de la BIOS | `Brio.ps1`: `$BiosMarcas` (dónde está cada ajuste por marca) y `Leer-Bios` |
| Lo que borra la limpieza | `scripts/Limpieza.ps1`. Los textos están en `Brio.ps1`: `$Limp` |
| Textos en inglés | `lang/en-en/opciones.txt` (opciones) y `lang/en-en/textos.txt` (todo lo demás, en pares `es:` / `en:`) |

## Reglas que se olvidan fácil

- Los textos se escriben sin tildes ni eñes: `Con-Enie` las pone al mostrarlos.
- Si cambia lo que aplica una opción (`S`), su chequeo tiene que devolver `'vieja'` para quien ya la tenía: así sale como Desactualizada.
- Cada opción lleva `Hace`, `Favor`, `Contra` y su forma de volver atrás (`R`).
- Una app nueva en la Suite también va en `$InicioSuite` (`Debloat.ps1`), para que Limpiar arranque no la apague.
- Tiene que andar en Windows PowerShell 5.1.
- Lo que ve la gente va en `CHANGELOG.md` y en `lang/en-en/CHANGELOG.md`.
- Antes de cerrar: `tests\Verificar-Opciones.ps1`, `tests\Verificar-Textos.ps1` y `tests\Probar-Quitar.ps1` (cuentas y desinstalador) (carpeta local, no está en GitHub).

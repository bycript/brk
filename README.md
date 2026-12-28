# Broke Strike

FPS táctico competitivo estilo CS:GO construido en **Unity 2021.3.45f2 (C#)** y optimizado para **PCs de bajos recursos (4 GB RAM / gráficos integrados)**. Multijugador con [Alteruna Multiplayer SDK](https://github.com/Alteruna/multiplayer-sdk-unity-package) mediante códigos de sala `BRK-XXXX`, más modo **offline con bots**.

## Características

- **Personajes humanos reales riggeados** (GLB con esqueleto, sin cubos ni cápsulas) con variantes de uniforme por bando (CT/T: urbano, desierto, fuerzas especiales).
- **Armas 3D reales** (AK-47, M4, MP5, AWP, USP, Glock, Deagle, cuchillo, granadas HE/Flash/Smoke, C4) con anclas `GripPoint`, `ForegripPoint` y `MuzzlePoint`.
- Balística con **caída de bala visible (trazadora en arco)**, retroceso progresivo, impactos por material y multiplicadores de daño por zona (cabeza 400%, pecho 100%, estómago 115%, brazos 75%, piernas 60% + reducción por chaleco).
- **Mira telescópica correcta**: al equipar el sniper SIEMPRE arranca sin zoom (FOV restaurado, overlay oculto); el zoom se abre SOLO con click derecho y se resetea al disparar/recargar/cambiar de arma/morir.
- **Agacharse manteniendo Ctrl** (hold-to-crouch, no toggle) con chequeo de techo antes de levantarse; velocidad de animación acoplada a `velocity` (sin foot sliding).
- **Loot de cuerpos** con mochila animada (flotación/rotación/brillo), prompt `[E] Abrir mochila / Lootear` y panel de recolección.
- **Granadas estilo CS:GO** (equipar primero, LMB larga / RMB corta, rebotes por superficie con cooldown, humo volumétrico ~16 s, flash con línea de visión y ángulo).
- **3 mapas** (`de_warehouse`, `de_dustyard`, `aim_map`) con spawns CT/T únicos (≥ 1.6 m), bombsites A/B y grafo de waypoints para bots con A*.
- **Bots offline** (Easy/Medium/Hard): patrullan, avanzan, se agachan, recargan, tiran granadas y plantan/desactivan C4.
- **UI completa estilo Rockstar**: menú principal con personaje 3D en vivo, DEPLOY pre-partida, lista de servidores, LOCKER con visor, HUD competitivo, scoreboard (Tab), editor de mirillas con vista previa, remapeo de controles, idiomas EN/ES/PT.
- **Cámara 1P/3P**: selector visible en el menú y en DEPLOY, ajustes, y tecla `V` en caliente; persistido en `settings.cfg`.
- **Sprays (T)** con decal replicado por red y limpieza por ronda.
- Sonidos reales CC0 (disparos, recargas, cuchillo, pasos por superficie, explosiones, tinnitus) con variación de pitch.

## Controles por defecto

| Acción | Tecla |
|---|---|
| Moverse | `W A S D` |
| Saltar | `Espacio` |
| Agacharse (mantener) | `Ctrl Izq` |
| Caminar sigiloso | `Shift Izq` |
| Disparar / cuchillo / lanzar largo | `Click Izq` |
| Zoom sniper / lanzar corto | `Click Der` |
| Recargar | `R` |
| Granadas / slots | `4` `5` `6` (`1-2` armas, `3` cuchillo, `7` C4) |
| Lootear / desactivar C4 | `E` |
| Spray | `T` |
| Cámara 1P/3P | `V` |
| Scoreboard | `Tab` |
| Pausa | `Esc` |
| Espectador siguiente | `Click Izq/Der` o `Q/E` |

(Todo remapeable en `SETTINGS > CONTROLES`.)

## Build con GitHub Actions (GameCI)

El workflow `.github/workflows/build.yml` compila `BrokeStrike-Windows` (`StandaloneWindows64`) en cada push a `main` usando **game-ci/unity-builder@v4** con caché de `Library`.

### 1. Configurar la licencia de Unity (una sola vez)

1. Abrí una cuenta en [unity.com](https://id.unity.com) (Personal es gratis).
2. Generá la licencia personal (`*.ulf`):
   ```bash
   docker run -it --rm \
     -e "UNITY_LICENSE=" \
     -v "$(pwd)":/root \
     unityci/editor ubuntu-2021.3.45f2-windows64-v2 \
     bash -c "\
     unity-editor -nographics -logFile /dev/stdout \
     -quit -serial <TU_PERSONAL_SERIAL> -username '<EMAIL>' -password '<PASSWORD>' && \
     cat /root/Unity_lic.ulf"
   ```
   (También podés usar el modo manual documentado en [game.ci documentation](https://game.ci/docs/github/activation).)
3. En GitHub → **Settings → Secrets and variables → Actions** cargá:
   - `UNITY_LICENSE` → contenido completo del archivo `.ulf`
   - `UNITY_EMAIL` → tu email de Unity
   - `UNITY_PASSWORD` → tu contraseña de Unity

### 2. Descargar el ejecutable

1. Andá a la pestaña **Actions** del repo.
2. Elegí el run más reciente de **Build BrokeStrike (Windows)**.
3. En **Artifacts** descargá `BrokeStrike-Windows` y descomprimilo.
4. Ejecutá `BrokeStrike.exe`.

> Nota: el multijugador Alteruna por internet requiere registrar la App ID del proyecto (`Window → Alteruna → Register license` en el editor). El modo LAN y el modo offline con bots funcionan sin registro.

## Sumar modelos / skins manualmente

1. Abrí el proyecto en Unity Hub (Unity **2021.3.45f2**).
2. Copiá tus `.glb` (personajes) en `Assets/BrokeStrike/Models/Characters/Resources/` y armas en `.../Weapons/Resources/`.
3. Para agregar un operador: editá el array `GameConfig.Operators` en `Assets/BrokeStrike/Scripts/GameConfig.cs` (equipo, tinte de uniforme, modelo showcase).
4. Para agregar mapas: implementá el layout en `Scripts/MapData.cs` (pinceles, spawns, bombsites, waypoints) y agregalo a `MapNames`.
5. Los sonidos van en `Assets/BrokeStrike/Audio/Resources/` con los nombres que usa `AudioManager`.

## Estructura

```
Assets/BrokeStrike/
├── Scenes/Boot.unity          # única escena: bootstrap en runtime (menús, mapas y match se construyen por código)
├── Scripts/                   # ~30 scripts C# (movimiento, armas, balística, bots, red Alteruna, UI)
├── Models/                    # GLB reales riggeados (glTFast)
├── Audio/Resources/           # SFX CC0 44.1kHz mono
├── Textures/Resources/        # texturas procedurales de mapas y FX (≤1024px)
├── Sprays/Resources/          # sprays PNG
├── Prefabs/PlayerRoot.prefab  # avatar de red Alteruna
└── CREDITS.md                 # fuentes y licencias de todos los assets
```

## Optimización 4 GB

- Built-in RP sin post-procesado, sin sombras dinámicas (sombra blob por personaje), niebla ligera.
- Texturas procedurales ≤1024px (props 512px), materiales compartidos y pools para trazadoras/casquillos/impactos/humo.
- Objetivos: ≤120 partículas por nube, 1 luz direccional, 60 FPS, `targetFrameRate` fijo.

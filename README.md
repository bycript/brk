# Broke Strike

![Build](https://github.com/bycript/brk/actions/workflows/build.yml/badge.svg)

**Broke Strike** es un shooter tactico multijugador estilo CS 1.6 modernizado, hecho en **Godot 4.8** con renderizador **GL Compatibility (OpenGL 3)** para correr fluido en PCs de bajos recursos (4 GB RAM / graficos integrados). Se distribuye como **ejecutable standalone de Windows** compilado por GitHub Actions, y toda la capa de red esta desacoplada para integrar Steamworks/GodotSteam mas adelante.

- Motor: Godot 4.8 stable (features `4.8` + `GL Compatibility`)
- Idiomas: EN / ES / PT con deteccion automatica del SO (`OS.get_locale_language()`)

## v1.7 - Personajes humanos reales + mapas externos + fixes de gameplay

**Personajes (adios a los "cuadrados"):**
- ELIMINADOS los maniquies `character_male/female/universal` (Kenney Mini / Quaternius) y el fallback de primitivas (`CapsuleMesh`/`BoxMesh`). Si un GLB faltara, se monta el soldado Magdump real: NUNCA primitivas ni cajas.
- Roster 100% humanos riggeados: 5 soldados (TinyStrike CT/T, Magdump MP y el soldado **tactico** de 17 texturas militares con animaciones retargeteadas en runtime desde el rig Magdump) + 4 estilizados KayKit tipo "Fortnite". Verificado por autotest: `operadores_solo_humanos_glb`, `sin_operadores_maniqui`, `tac_soldier_retarget`.

**Mapas 3D reales de GitHub (MIT):**
- `dm_cargo_yard`: patio de containers 40x40 m del **FPS-Multiplayer-Template de TheDahoom** (GLB real del mapa, materiales PBR por nombre de nodo).
- `dm_jeheno_range`: campo de tiro del **simple-FPS-weapon-system de Jeh3no** (45x56 + 30x43 m, reconstruido en CSG con PBR).
- Ambos con `spawn_ct` / `spawn_t` / `waypoints` / bombsites y verificado en CI: spawns con capsula libre y grafo de navegacion con enlaces (`spawns_libres_*`, `nav_*`).

**Fixes de gameplay:**
- **Mira del sniper**: ya no se activa sola al equipar el arma (faltaba el gate de `Input.is_action_just_pressed("aim")`: el zoom ciclaba 1x/2x cada frame y bugeaba camara/UI). El zoom SOLO con click derecho; se resetea al cambiar/recargar/disparar/morir.
- **Agacharse = MANTENER Ctrl** (hold, sin toggle) y los bots hacen *crouch tactico* al disparar en combate.
- **Bots de frente**: el cuerpo y la cabeza de los bots ahora siguen su aim (`look_yaw/look_pitch`): antes el modelo quedaba mirando a -Z mundial mientras caminaba/disparaba hacia otro lado ("avatar en direccion incorrecta").
- **Arma 3P nunca al reves**: pose determinista por frame alineada a la mira (`_pose_weapons_3p`) con la empuñadura clavada en la mano derecha + anclas `GripPoint` / `ForegripPoint` / `MuzzlePoint` en cada arma y validacion de orientacion global (dot contra el frente de camara).
- **Locomocion sin foot-sliding**: velocidad de animacion acoplada a `velocity.length()` en walk/sprint/caminata agachada (el soldado Magdump trae `aim_crouch_walk` reales).
- **Loot con prompt `[E]`**: "[E] Recoger AK-47" / "[E] Intercambiar por ..." flotante en HUD + foley y gesto de dibujado al recoger.
- **Impactos por superficie**: chispas CPU livianas + sonido real metal/madera/generico segun el nodo golpeado (trazadoras en arco por bullet drop ya existentes).
- **Selector 1P/3P visible en el menu**: en Play Offline, Create Server y en la pantalla DEPLOY (ademas de Settings y la tecla V en partida); se guarda en `user://settings.cfg` y la partida arranca en el modo elegido.
- **Disparos nuevos**: los WAV de `assets/audio/real/` se regeneraron desde las tomas crudas 96 kHz de FreeFirearmsSFXLibrary (CC0): recorte por pico, mono 44.1 kHz, normalizados. El autotest ahora valida que CADA disparo/foley cargue (`stream != null`) y dure > 0.05 s.

## v1.6 - Correccion de crashes + orientacion + contenido nuevo

**Estabilidad (PCs de bajos recursos):**
- Causa principal de los crasheos corregida: TODAS las texturas 3D se importaban **sin compresion VRAM (RGBA crudo ~4 MB/textura) y sin mipmaps** (aliasing + consumo brutal de VRAM y ancho de banda en GPU integrada -> reset del driver). Ahora: `compress/mode=2` (VRAM) + mipmaps en las ~280 texturas 3D; UI/sprays quedan lossless.
- Limite de FPS (`run/max_fps=60`) + VSync forzado (`vsync_mode=1`) en project.godot: la GPU ya no renderiza a miles de FPS.
- La pantalla de carga inicial ya NO precarga los 2 mapas a la vez en RAM y no bloquea el hilo principal al cerrar (`load_threaded_get` solo sobre recursos ya terminados).
- Quitar advertencias de material invalido en la humareda (noise_scale).

**Orientacion (verificada con probes matematicos headless):**
- Armas en primera persona apuntaban hacia el jugador: `hand_rot` del rig de brazos era (-90,0,0) -> el cañon quedaba a +0.99 Z (a la cara). Corregido a **(80,0,0)**: cañon a -0.999 Z de camara (dot 0.98 medido). El agarre (GUN_OFFSET) recalibrado a la palma.
- Avatares de espaldas: TODOS los GLB (Kenney/Quaternius/TinyStrike/Magdump) miran a +Z (probe: hueso derecho en x negativa); `NEEDS_YAW` ahora incluye a los soldados Tiny/Magdump que faltaban.
- Arma en mano (3P): re-escrito `attach_to_right_hand` con base ortonormal calculada en runtime (direccion "dedos" = hueso hijo - hueso padre), escala que cancela la heredada del rig (funciona con Mixamo en cm y con rigs ~3.4 u). Antes: rotacion fija -180 y escala fija (arma invertida/flotante en algunos rigs).

**Pantalla de carga de partida:**
- La barra mostraba el ENUM de estado de `load_threaded_get_status` (0..4) en vez del progreso -> quedaba clavada en 2%. Ahora lee el array de progreso real.

**Bots:**
- Los bots se clavaban contra las paredes: ahora tienen evasion de pared por raycast (45/80/120 grados) y watchdog anti-trabado (si en 1.2 s con input avanzo < 0.45 m -> recalcula camino + empujon hacia la direccion libre).

**Contenido nuevo:**
- 4 operadores estilizados tipo "Fortnite" (KayKit Adventurers, CC0, rig con 76 animaciones): Knight y Rogue (CT), Barbarian y Mage (T). Los bots usan los operadores estilo RCON (mp_soldier) por defecto.
- 2 mapas nuevos: **de_oasis** (defuse, sitios A/B, mid con edificio, longs) y **dm_sandstorm** (deathmatch, arena con torre central y contenedores), con spawns verificados contra geometria y grafo de navegacion probado (48/36 enlaces).
- Libreria de animaciones KayKit integrada por familia de rig (Idle/Walking/Running/Jump_Start/Idle/Land, disparo 1H, recarga, melee, muerte, PickUp).

- Red: ENet multijugador con **"Server Code"** (sin compartir IP publica) + modo mock local
- Offline: partida contra bots con dificultad Easy / Medium / Hard
- CI: build automatico de `BrokeStrike.exe` (embed_pck) y **Linux Dedicated Server** headless
- v1.1: modelos 3D animados (Kenney CC0), trazadoras visibles, cadaveres + loot, espectador de equipo, pantalla de carga, menu rediseñado y modo Fullscreen/Windowed

---

## 1. Descargar y jugar `BrokeStrike.exe` (GitHub Actions)

1. Entrar a la pestana **Actions** del repo `bycript/brk`.
2. Abrir el workflow mas reciente de **Build BrokeStrike** (verde).
3. En la seccion **Artifacts** bajar:
   - `BrokeStrike-Windows` -> contiene `BrokeStrike.exe` (todo el juego embebido en un unico ejecutable).
   - `BrokeStrike-LinuxServer` -> servidor dedicado headless (opcional).
4. Descomprimir el ZIP, correr `BrokeStrike.exe` y jugar. No requiere instalacion ni Steam.

Tambien se puede re-lanzar el build manualmente con **Run workflow** (`workflow_dispatch`).

## 2. Compilar localmente (opcional)

1. Instalar [Godot 4.8 stable](https://godotengine.org/download) (la version standard, no .NET).
2. Abrir el proyecto (carpeta con `project.godot`) y esperar el primer import.
3. `Project > Export...` -> preset **Windows Desktop** -> `Export Project`. El preset ya tiene `binary_format/embed_pck=true` y ruta `build/windows/BrokeStrike.exe`.

Los export templates se descargan aparte desde la misma pagina de Godot.

## 3. Primer inicio e idioma

El juego detecta el idioma del sistema (`auto`): si es espanol o portugues lo aplica automaticamente, si no cae a ingles. En **Settings > Language** podes forzar `Auto / EN / ES / PT`. La preferencia se guarda en `user://settings.cfg`.

## 4. Controles

| Accion | Tecla |
| --- | --- |
| Moverse | `W A S D` |
| Caminar (silencioso) | `Shift` |
| Agacharse | `Ctrl` |
| Saltar | `Espacio` |
| Disparar | Click izquierdo |
| Recargar | `R` |
| Armas (rifle / pistola / cuchillo / escopeta) | `1` `2` `3` `7` o rueda del mouse |
| Sniper (alterna con el rifle) | `1` de nuevo |
| Zoom telescopico sniper (sin zoom / 1x / 2x) | Click derecho |
| Granada HE / Flashbang / Smoke (equipar en mano) | `4` / `5` / `6` |
| Lanzar granada: tiro largo / lob corto | Click izquierdo / Click derecho |
| Usar (plantar / desactivar C4, mantener) | `E` |
| Tirar el C4 al piso | `G` |
| Scoreboard | `Tab` (mantener) |
| Panel de admin | `F6` |
| Menu de pausa | `Esc` |
| **Espectador: cambiar companero** | `Q` / `E` o Click izquierdo / derecho |
| **Loot: recoger arma** | Pisar el loot (auto si el slot esta libre) |
| **Loot: intercambiar arma** | `E` cerca del loot |
| **Camara 1P / 3P** | `V` (alternar en caliente) |
| **Spray** | `T` (marca en la superficie apuntada; 1 activo por jugador) |

El C4 se planta manteniendo `E` dentro de una zona de bomba (sitios A/B) siendo Terrorista; los CT lo desactivan manteniendo `E` cerca de la bomba plantada.

### Espectador y loot (v1.1)

- Al morir con la ronda activa pasas automaticamente a **camara espectador en tercera persona** que solo sigue a **companeros vivos de tu equipo** (nunca rivales). Cambias de companero con `Q`/`E` o clicks del mouse; el HUD muestra el nombre, HP y arma del companero espectado. Si no queda ninguno vivo, la camara queda libre en tu punto de muerte.
- Al morir, el cuerpo deja un **cadaver visible** (animacion de muerte, sin colision) que permanece hasta el reinicio de la ronda (en deathmatch se limpia solo).
- El muerto **suelta su loot**: rifle, pistola, granadas y el C4 si lo llevaba. Los vivos lo recogen **pisandolo** si tienen el slot libre, o con `E` para **intercambiar** el arma actual. La recogida la valida el servidor con autoridad.

### Pantalla y carga (v1.1)

- El juego inicia en **pantalla completa**. En **Settings > Display mode** (o el boton FS/WIN de la barra del menu) podes cambiar a **Windowed (1280x720)** en caliente; se guarda en `user://settings.cfg`.
- Al abrir el juego hay una **pantalla de carga** con el logo y precarga en segundo plano de los recursos (menu, mapas, modelos) antes de mostrar el menu principal.

### Novedades v1.2

- **Respawn corregido**: offset de +0.15 m sobre el marcador con anti-clipping (si la capsula queda dentro de geometria se eleva sola), reset total de estado (velocidad, agachado, recarga, flash, recoil, camara) y **spawns unicos** por rotacion + distancia minima (nunca naces dentro de otro jugador; el servidor fija la posicion y la sincroniza). El modelo ya no queda congelado en pose de muerte tras respawnear.
- **Camara 1P / 3P**: alternas en caliente con `V`. En 1P ves el viewmodel y tu cuerpo esta oculto; en 3P la camara va sobre el hombro con `SpringArm3D` (no atraviesa paredes), ves tu personaje completo animado con el arma colgada de la mano. El modo por defecto se elige en **Settings > Camera mode** y queda guardado. El disparo sale siempre del ojo hacia el centro del crosshair (mismo bullet drop en ambos modos).
- **HUD competitivo**: panel superior con vivos por equipo + score + reloj, killfeed arriba a la derecha (nombres por color de equipo, marca HS), HP/chaleco/estado abajo-izquierda, tira de slots abajo-derecha (rifle/pistola/cuchillo/granadas/C4) con el activo resaltado, **radar** arriba-izquierda (companeros + C4 plantada, nunca enemigos), crosshair dinamico que se abre al moverse/disparar, hitmarker, barra de recarga/plantar/desactivar, banner de ronda e indicador de camara (1P/3P).
- **Sprays (tecla T)**: decal sobre la superficie apuntada; solo **1 spray activo por jugador** (el nuevo reemplaza al anterior), replicado en red y limpiado al reiniciar la ronda. Elegis el diseño en **Settings > Spray**.
- **Tercer personaje "Universal"** (Locker > Characters): modelo Quaternius con animaciones completas (recarga, salto, agachado, muerte reales).
- **Sonidos**: disparo de rifle y cuchillo de una libreria CC0 real, y sonidos de cambio de arma / salto / aterrizaje de Kenney Starter Kit FPS.
- **Mapas texturizados**: suelos, paredes y sitios de bomba con texturas grid de Kenney Prototype Textures (CC0).

### Novedades v1.4 — modelos y sonidos reales (CS:GO style)

- **Armas 3D militares reales** (GLB del juego demo Magdump, MIT, con texturas PBR embebidas): AK-47 con madera laminada, M4A1, P226, M1911, M24, AWM y **escopeta nueva** (`7` o rueda, 8 postas por disparo). Skins alternativos que cambian el modelo: rifle_arctic / escopeta y pistola usan los GLB del addon MIT de Jeh3no; rifle_gold equipa M4A1/AWM/M1911.
- **Brazos FPS animados** (rig gdquest MIT): el arma se cuelga del hueso de la mano derecha y sigue la mano en el disparo y la recarga de cargador; sway al mover el mouse, bob al caminar, fogonazo y casquillo real (GLB de lata de laton).
- **Operadores reales**: pantalla previa de **seleccion de operador** (CT / T) con **visor 3D en tiempo real** (SubViewport) antes de aparecer en el mapa, en Play Offline, al unirse por codigo y al crear servidor; **DEPLOY** entra a la partida con el operador elegido. Minimo 3 operadores por bando: soldados riggeados de TinyStrike (ISC, 17 animaciones) y Magdump (MIT, 50 animaciones: aim/crouch/shoot/reload/death...), mas los clasicos Kenney/Quaternius. Los bots tambien usan operadores reales por equipo.
- **Mapas nuevos**: `de_dustyard` (estilo CS: sitios A/B, contenedores, barriles, generador, auto quemada, cielo HDRI real de atardecer + ReflectionProbe) y `aim_range` (campo de practica adaptado del addon de Jeh3no: blancos fijos y **blancos moviles** que se abaten al recibir impactos). Los props del mapa son modelos GLB reales con colision (cero cajas planas).
- **Iluminacion realista para 4 GB**: cielo HDRI + tonemap Filmic + glow sutil + niebla ligera; texturas PBR (Albedo + Normal + Roughness) limitadas a 1024 px.
- **Sonidos 100% reales**: grabaciones CC0 de buddingmonkey "FreeFirearmsSFXLibrary" (AK-47, AR-15, Mosin, Mossberg, 1911, Walther PPQ + mecanica completa: cargadores, cerrojos, dry fire) y del juego Magdump (disparos por arma near/world/distant, pasos concreto/madera/pasto, impactos, explosiones, clicks de UI). Pitch aleatorio por disparo: ningun tiro suena igual.
- **Granadas realistas** (modelos TinyStrike): se equipan en la mano con `4/5/6` (no se tiran solas), click izquierdo lanza fuerte y click derecho lanza lob corto; fisica RigidBody3D con rebote por superficie (metal/madera/concreto) y skins de granada seleccionables en el Locker.
- **Tema Rockstar compartido**: `assets/ui/rockstar_theme.tres` aplica la paleta negra/carbono + ambar `#fcaf17` a menu, HUD, pantalla de carga, scoreboard, pausa, admin y Settings (incluido el editor de mirillas con vista previa).

## 5. Play Offline (vs Bots)

Menu > **Play Offline (vs Bots)**: elegir mapa (`Defusal: Warehouse` o `Deathmatch: Crossfire`), dificultad (`Easy`, `Medium`, `Hard`) y cantidad de bots por equipo. Los bots ajustan tiempo de reaccion, error de punteria, ritmo de rafaga, FOV, strafe y punteria a la cabeza segun dificultad; en modo bomba los T llevan y plantan el C4 y los CT patrullan y lo desactivan.

## 6. Multijugador por "Server Code" (sin exponer tu IP)

El cliente nunca comparte la IP del host. En el menu: **Join by Server Code** e ingresar un codigo `BRK-XXXX` (o una IP de LAN para pruebas directas, ej `192.168.1.5:7777`).

- **Modo mock (actual):** sin backend, `BRK-4821` resuelve a `127.0.0.1:7777`, listo para probar en la misma maquina o LAN con **Create Server**.
- **Relay real (futuro):** configurar el endpoint en `user://resolver.cfg` (o la variable de entorno `SERVER_RESOLVER_URL`). Contrato:

```
GET {SERVER_RESOLVER_URL}?code=BRK-4821

200 OK
{
  "ok": true,
  "address": "relay.brokestrike.net",  // endpoint del relay/proxy, NUNCA la IP del host
  "port": 7777,
  "token": "sesion-opaca",
  "region": "sa-east-1"
}
```

Esto esta pensado para el modelo donde el jugador paga un servidor mensual en la store del juego: el backend emite el codigo y solo expone el relay.

### Crear servidor

Menu > **Create Server**: nombre, mapa, modo, dificultad de bots, contrasena opcional, `admin_token` y puerto. Tambien hay **servidor dedicado headless** (build Linux):

```bash
./BrokeStrikeServer.x86_64 --headless -- +server map=de_warehouse bots=2 difficulty=medium port=7777 password=secreta admin_token=brk-admin
```

## 7. Administracion (dueño del servidor)

Con `F6` (o desde pausa) se abre el panel de admin: solo el **host** o clientes cuyo `admin_token` (Settings) coincida con el del servidor.

- **Kick** / **Ban** / **Slay** sobre el jugador seleccionado.
- **Votemap**: iniciara una votacion de cambio de mapa para todos los jugadores (20 s, la gana el mapa con mas votos; empates al azar).
- **Bots**: agregar/quitar bots y cambiar su dificultad en caliente.
- Los **bans persisten** en `user://bans.cfg` del servidor (por nombre; con el relay real se sumaran IP/cuenta).

## 8. Modos y "plugins" (feature flags por licencia)

En vez de cargar scripts externos inseguros, los modos son modulos internos activados por licencia (mock por ahora, real con la store):

| Plugin | Estado mock |
| --- | --- |
| `bomb` (defuse) | Siempre activo (core) |
| `deathmatch` | Activo (gratis) |
| `mix` (5v5 competitivo) | Requiere licencia |
| `capture_the_flag` | Requiere licencia |
| `extra_slots` | Sube los slots del servidor de 16 a 32 |

En **Locker > Plugins** se pueden "comprar" con monedas mock para probar el flujo completo (la compra real reemplazara `StoreManager.buy()` por la validacion de recibo).

## 9. Store / Locker (preview)

**Locker / Store**: skins de personajes (Hombre/Mujer x default/navy/desert), skins de armas (rifle/pistola/cuchillo) y mochilas. Solo se transmite por red el `skin_id` (un string corto), nunca modelos pesados. Moneda mock: 5000 CC iniciales.

## 10. Sonidos personalizados (MP3, max 10 segundos)

`SoundPlayer` carga MP3 externos con `AudioStreamMP3.load_from_file()` y **valida la duracion estrictamente**: si supera **10.0 s** se rechaza con aviso en pantalla y log.

Pegar los `.mp3` en la carpeta de datos del juego:

| SO | Ruta `user://` |
| --- | --- |
| Windows | `%APPDATA%\Godot\app_userdata\Broke Strike\sounds\` |
| Linux | `~/.local/share/godot/app_userdata/Broke Strike/sounds/` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Broke Strike/sounds/` |

Los sonidos se indexan al iniciar y pueden dispararse con `SoundPlayer.play_external("nombre")`.

## 11. Agregar contenido

### Mapas

1. Crear `scenes/maps/mi_mapa.tscn` con raiz `Node3D` + script `res://scripts/match/map_base.gd` (geometria CSG con `use_collision = true`).
2. Incluir los grupos requeridos:
   - `spawn_ct` y `spawn_t`: nodos `Marker3D` de spawn.
   - `waypoints`: `Marker3D` para el grafo de navegacion de bots (se auto-conectan con linea de vista <= 10 m).
   - `bombsite_a` / `bombsite_b`: `Area3D` (collision layer 32) con `metadata/site = "A"` / `"B"` (solo modo bomba).
3. Registrar en `scripts/match/map_registry.gd` (id, escena, clave de traduccion, modo).
4. Agregar las traducciones del nombre en `localization/translations.csv`.

### Skins

Agregar paletas en `scripts/gameplay/skins.gd` (`CHAR_SKINS`, `WEAPON_SKINS`, `BACKPACKS`) y el item al catalogo de `scripts/autoload/store_manager.gd`. El equipado se guarda en `settings.cfg` y viaja por red como `skin_id`.

### Traducciones

`localization/translations.csv` (columnas `keys,en,es,pt`). Al abrir el proyecto el editor importa y genera los `.translation` automaticamente; en CI el paso `--import` lo hace antes de exportar.

## 12. Arquitectura

```
brk/
  .github/workflows/build.yml   # CI: export Windows + Linux server
  project.godot                 # GL Compatibility, autoloads, input map
  export_presets.cfg            # Windows Desktop (embed_pck) + Linux Server (dedicated)
  config/resolver_default.cfg   # endpoint del ServerResolver (mock por defecto)
  localization/translations.csv # EN / ES / PT
  scripts/
    autoload/                   # Settings, GameEvents, SoundPlayer, ServerResolver,
                                # NetworkManager, AdminManager, Store, Plugins, Bootstrap
    core/utils.gd               # raycasts, humo, constantes de equipos/estados
    gameplay/                   # WeaponDB (balistica), Skins (materiales por skin_id),
                                # character_model.gd (GLB riggeado + animaciones),
                                # loot_pickup.gd, corpse.gd
    player/player.gd            # movimiento CS, armas, granadas, C4, sync red
    weapons/                    # weapon.gd, bullet.gd (bullet drop), grenade.gd,
                                # smoke_zone.gd, c4.gd
    bots/bot_controller.gd      # IA Easy/Medium/Hard sobre waypoints
    match/                      # match_manager.gd (rondas/C4/scores), map_base.gd, map_registry.gd
    ui/                         # main_menu.gd (estilo Rockstar), hud.gd, admin_panel.gd,
                                # loading_screen.gd (precarga threaded)
  scenes/                       # player, weapons, maps (CSG), ui
  assets/
    audio/                      # WAVs procedurales (tools/gen_sounds.py)
    models/                     # GLB low-poly CC0 de Kenney (personajes, armas, props)
    ui/                         # logo + fuente Archivo Black (OFL)
  assets/CREDITS.md             # fuentes y licencias de cada asset
  tools/gen_sounds.py
  tools/screenshot.gd           # captura de pantalla para verificacion local
```

Puntos de diseño:

- **Autoridad del servidor**: dano, rondas, C4 y bots solo se ejecutan en el host; los clientes piden (`rpc_request_damage`, `request_plant`...) y aplican estados broadcasteados.
- **Replicacion manual liviana**: el peer con autoridad envia su transform a 20 Hz (`rpc_state` unreliable); los remotos interpolan. No se usan MultiplayerSynchronizer para tener control total del trafico.
- **Granadas**: cada peer simula su copia fisica local; la detonacion la reporta la instancia del tirador al servidor, que calcula dano HE (con linea de vision), ceguera de flash (angulo/distancia) y broadcastea efectos.
- **Vision y humo**: `Utils.vision_clear()` combina raycast contra el mundo + esferas de humo registradas en `GameEvents.smoke_zones`; lo usan bots y flashes.
- **Desacoplado para Steam**: el matching vive en `ServerResolver`; para GodotSteam solo se reemplaza esa pieza.

## 13. Tests headless (CI y local)

```bash
godot --headless --path . --import              # import + traduccion
godot --headless --path . -- +autotest          # smoke test E2E (partida offline con bots)
godot --headless --path . -- +server port=7777  # servidor dedicado local
godot --headless --path . -- +autotest_net code=BRK-4821   # cliente de prueba (otra terminal)
```

El workflow ejecuta `--import`, `+autotest` y exporta ambos targets en cada push a `main`.

## 13b. Correcciones v1.5 (gameplay, visual y audio)

- **Orientacion de armas y granadas corregida**: cada GLB usa yaw explicito verificado (SteelTide -Z, Jeh3no +X, blaster +Z), pivot del modelo en la empuadura y chequeo matematico runtime (canion vs -Z de la camara, producto punto > 0.9, con autocorreccion).
- **Recarga realista**: mag out -> el cargador vacio cae al piso como `RigidBody3D` (malla real del GLB, se borra a los 4 s) -> mag in -> cerrojo, con foley sincronizado.
- **Mira estilo CS:GO** visible y ajustable (color/tamano/grosor/hueco/punto/contorno/dinamica), en `CanvasLayer` alta, oculta con zoom de sniper/pausa/muerte y aplicada en vivo desde Settings (persistida en `user://settings.cfg`).
- **Dano por zona**: cabeza one-shot (rifle/sniper incluso con casco), pecho 100%, estomago 115%, brazos 75%, piernas 60% + icono de headshot en el killfeed.
- **Cuchillo**: click izq tajo rapido (35), click der punalada fuerte (65) y 100 por la espalda.
- **Granadas estilo CS**: impulso moderado (long ~22 m, lob corto), bounce 0.5 / friction 0.6 y sonido de rebote por superficie con cooldown de 0.12 s.
- **Sonidos de disparo arreglados**: pool de 24 `AudioStreamPlayer` (rafagas sin cortes), tiro propio 2D presente y disparos ajenos 3D atenuados, alias del humo, y WAV `footstep`/`beep` que faltaban en el repo.
- **Spawns sin superposicion**: asignacion unica por ronda, grilla radial con shapecast (>= 2.0 m de actores y sin pared), offset +0.15 m, reset total de fisica y gracia de colision jugador-jugador 0.3 s.
- **Pantalla de carga con progreso real** (Play Offline / Join / Create / cambio de mapa): overlay estilo Rockstar con barra dorada alimentada por `ResourceLoader.load_threaded_request/get_status`.
- **Smoke estilo CS:GO**: nube densa multicapa con textura organica, ~16 s con disipacion gradual y overlay gris cuando el jugador entra en la nube.
- **Flashbang funcional offline y online**: intensidad por distancia/angulo/LOS (paredes y humo ocluyen), pantalla blanca en capa alta con fade 1.5-4.0 s y tinnitus.

## 14. Simplificaciones conocidas / roadmap

- El dano de clientes al servidor es "confiado" (modelo tipico de shooters cooperativos); para competitivo serio habra validacion server-side de trayectorias.
- Personajes y armas son GLB low-poly CC0 (Kenney) con animaciones; los props decoran los mapas. El pipeline de skins aplica paletas por equipo sobre los materiales.
- `mix` y `capture_the_flag` estan como plugins licenciables con UI, pendientes de reglas de juego propias.
- Roadmap: backend relay real + pagos en store, GodotSteam (lobby y overlay), bans por IP/cuenta via relay, ranked 5v5.

## 15. Assets y creditos

Todos los modelos 3D provienen de packs gratuitos (CC0/MIT: Kenney, Magdump, TinyStrike, KayKit, GDQuest, TheDahoom, Jeh3no) y la tipografia es **Archivo Black** (OFL 1.1). Fuente, licencias y notas de integracion: [assets/CREDITS.md](assets/CREDITS.md).

## 16. Licencia

Uso interno de bycript. Todos los derechos reservados hasta definicion final.

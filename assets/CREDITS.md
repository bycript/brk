# Créditos de assets (Broke Strike)

Todos los assets de terceros usados en este proyecto son **gratuitos para uso
comercial** (CC0 / dominio público o licencia de fuente abierta). Se listan
fuente, licencia y uso para cada uno.

## Modelos 3D — Kenney (https://kenney.nl)

Licencia de todos los packs: **CC0 1.0 Universal (dominio público)**
https://creativecommons.org/publicdomain/zero/1.0/ — uso comercial permitido
sin atribución obligatoria (se acredita por cortesía).

| Pack | Fuente | Archivos en el proyecto |
| --- | --- | --- |
| ~~Mini Characters (2.0)~~ | https://kenney.nl/assets/mini-characters | **RETIRADO en v1.7** (eran los "personajes cuadrados" tipo maniqui reportados por el jugador; los archivos fueron borrados del repo) |
| Blaster Kit | https://kenney.nl/assets/blaster-kit | `assets/models/weapons/weapon_rifle.glb` (blaster-e), `weapon_pistol.glb` (blaster-a) |
| Weapon Pack | https://kenney.nl/assets/weapon-pack | `assets/models/weapons/weapon_knife.glb` (knife-sharp, v1.2) |
| Factory Kit | https://kenney.nl/assets/factory-kit | `grenade_he.glb` / `grenade_smoke.glb` (grenade-a), `grenade_flash.glb` (grenade-b), `c4_pack.glb` (box-small) y props de `assets/models/props/`: cajas, crates, contenedores, tuberías, catwalk, máquina, chimenea, tanque, tolva, brazo robótico, water-tower, panel de screen, warnings, suelo, humo |
| City Kit (Industrial) | https://kenney.nl/assets/city-kit-industrial | `assets/models/props/building-*.glb`, `structure-*.glb`, `door-wide-open.glb`, `item-luggage.glb`, `warning-traffic.glb` |
| Prototype Textures 1.0 | https://kenney-assets.itch.io/prototype-textures (descargado por itch.io el 2026-12-26) | `assets/textures/tex_dark.png`, `tex_light.png`, `tex_orange.png` (grid 512x512, remuestreado desde 1024px) aplicados a suelos/paredes/sitios de `de_warehouse` y `dm_crossfire` |

## Personaje y animaciones — Quaternius (https://quaternius.com)

| Pack | Licencia | Archivos en el proyecto |
| --- | --- | --- |
| ~~Universal Animation Library~~ | CC0 | **RETIRADO en v1.7** junto con los maniquies Kenney (mismo motivo). El slot del Locker ahora usa soldados 3D reales. |

Notas de integración Quaternius:
- El GLB trae el rig Universal (huesos `hand_r`, `upperarm_r`...). `character_model.gd` selecciona el set de animaciones Quaternius cuando `character_id == "universal"` y monta el arma en `hand_r`.
- Archivo de 7.6 MB sin texturas (vertex colors): no impacta VRAM y mantiene el PCK liviano frente a alternativas con atlas 2K.

Notas de integración Kenney:
- Las texturas `colormap.png` de cada pack se **embebieron dentro de cada
  .glb** (script `scripts/embed_glb_texture.py`) para que la importación no
  dependa de archivos externos.
- Los personajes Kenney miran hacia **+Z**; `character_model.gd` aplica una
  corrección de 180° en Y y normaliza la altura a 1.75 m por AABB.
- Los GLB se reescalan a tamaño de juego (arma ~0.55 m, granada ~0.14 m,
  C4 ~0.30 m) en código, sin modificar los archivos originales.

## Tipografía

| Fuente | Licencia | Archivo |
| --- | --- | --- |
| Archivo Black (Omnibus-Type) — usada en menú/UI para títulos y botones | **SIL Open Font License 1.1** https://openfontlicense.org | `assets/ui/fonts_archivo_black.ttf` (descargada de https://github.com/google/fonts/tree/main/ofl/archivoblack) |

## Logo e iconos

| Asset | Origen |
| --- | --- |
| `assets/ui/logo_broke_strike.png` y `assets/ui/logo_banner.png` | Generados con IA (generación de imágenes Z.ai) a pedido de este proyecto, sin contenido de terceros. Uso libre dentro de Broke Strike. |
| `icon.svg` | Creado para este proyecto (sin terceros). |

## Audio

| Asset | Origen |
| --- | --- |
| `assets/audio/shot_rifle.ogg` (disparo de rifle) | Recorte (0.8 s, fade-out) de `ppsh_P_22P.ogg` — **PanderMusubi / sound-effects-library-weapons**, **CC0 1.0** https://github.com/PanderMusubi/sound-effects-library-weapons |
| `assets/audio/knife.ogg` (tajo/cuchillo) | Recorte (0.6 s, fade-out) de `axe-norse-sword-blade-on-blade.ogg` — misma fuente CC0 |
| `assets/audio/weapon_change.ogg`, `assets/audio/jump.ogg`, `assets/audio/land.ogg` | **Kenney Starter Kit FPS** https://github.com/KenneyNL/Starter-Kit-FPS — sonados Kenney **CC0** (repo MIT para el código; los .ogg son assets CC0 de Kenney) |
| `assets/audio/*.wav` (resto) | Generados proceduralmente por `tools/gen_sounds.py` para este proyecto (sin terceros). |
| `assets/sprays/*.png` (spray_logo/skull/target/tag) | Generados por `tools/gen_sprays.py` para este proyecto (sin terceros). |

## Fuentes evaluadas e NO integradas (v1.2)

Se auditaron y NO se integraron para mantener el ejecutable liviano:

| Fuente | Motivo |
| --- | --- |
| https://github.com/zees-games/zee-dot-weapons | El repo NO incluye los .glb (solo metadata `.import`; el arte se sincroniza aparte con `tools/sync-art.sh`). Evaluar de nuevo si se venden los GLB. |
| https://github.com/maximilianfeix/plinkfx | **CC0** confirmado, pero los sonidos se sintetizan en runtime (WebAudio); el repo no contiene archivos de audio descargables. |
| https://github.com/TheDahoom/FPS-Multiplayer-Template | Su música es de Freesound con licencias por-muestra (atribución requerida); se evitó para no sumar obligaciones de crédito. |
| `k-prototype-*.glb` de https://github.com/Touhid-HZ/shooter-asset-library | CC0 confirmado, pero los GLB referencian un atlas externo `Textures/colormap.png` del Prototype Kit que kenney.nl bloquea al sandbox (403); en su lugar se integraron las texturas del pack oficial Prototype Textures (itch.io). |

## Verificación de licencias

- Kenney: CC0 confirmado en cada página de asset ("CC0 License") al momento
  de la descarga (2026-12); Prototype Textures trae `License.txt` CC0 dentro
  del zip.
- Quaternius Universal Animation Library: `License.txt` CC0 1.0 dentro del
  zip descargado de itch.io (2026-12-26).
- PanderMusubi sound-effects-library-weapons: LICENSE = CC0 1.0 en el repo.
- Kenney Starter Kit FPS: LICENSE.md (MIT para código) + assets CC0 de Kenney.
- Archivo Black: OFL 1.1 en el repositorio google/fonts (`ofl/archivoblack`).

## v1.3.0 — Acabado realista CS:GO (texturas PBR, brazos FPS, armas y sonidos)

### Texturas PBR — Poly Haven (https://polyhaven.com)

Licencia de todas las texturas: **CC0 1.0 Universal (dominio publico)**
https://creativecommons.org/publicdomain/zero/1.0/ — descargadas via
`https://dl.polyhaven.org/...` en resolucion **1K JPG** (albedo + normal
OpenGL + roughness) y comprimidas por el importador de Godot (VRAM/S3TC).

| Textura | Archivos en `assets/textures/pbr/` | Uso |
| --- | --- | --- |
| Concrete Floor Painted | `concrete_floor_painted_{diff,nor_gl,rough}_1k.jpg` | pisos de `de_warehouse` |
| Concrete Block Wall 02 | `concrete_block_wall_02_{diff,nor_gl,rough}_1k.jpg` | paredes/bloques |
| Wood Planks Dirt | `wood_planks_dirt_{diff,nor_gl,rough}_1k.jpg` | cajas y crates |
| Corrugated Iron 02 | `corrugated_iron_02_{diff,nor_gl,rough}_1k.jpg` | contenedores metalicos |
| Painted Metal Shutter | `painted_metal_shutter_{diff,nor_gl,rough}_1k.jpg` | persianas/puertas metalicas |
| Green Metal Rust | `green_metal_rust_{diff,nor_gl,rough}_1k.jpg` | tuberias/metal oxidado |
| Asphalt Floor | `asphalt_floor_{diff,nor_gl,rough}_1k.jpg` | calle/exterior `dm_crossfire` |
| Chipped Concrete | `chipped_concrete_{diff,nor_gl,rough}_1k.jpg` | sitios de bomba A/B |
| Plywood | `plywood_{diff,nor_gl,rough}_1k.jpg` | tapas de cajas |
| Rusty Metal 02 | `rusty_metal_02_{diff,nor_gl,rough}_1k.jpg` | plataformas/catwalks |

Aplicadas en runtime por `scripts/match/map_base.gd` (triplanar mundial,
normal map + roughness reales) a `de_warehouse` y `dm_crossfire`.

### Brazos FPS — GDQuest "godot-4-FPS-arms" (https://github.com/gdquest-demos/godot-4-FPS-arms)

| Asset | Licencia | Archivo |
| --- | --- | --- |
| Rig de brazos FPS con guantes (malla skinned + animaciones Fire/Idle/ReloadMag/ReloadTop/Walk/Shake/GroundImpact) | **MIT** https://github.com/gdquest-demos/godot-4-FPS-arms/blob/main/LICENSE | `assets/models/arms/fps_arms.glb` |
| Shader de color por vertex-colors `arms_color.gdshader` | **MIT** (mismo repo, adaptado: guantes tactico oscuro, rim reducido) | `scripts/weapons/arms_color.gdshader` |

Integracion: `scripts/weapons/viewmodel_arms.gd` instancia el rig en la
camara del jugador local; el arma se cuelga del hueso `DEF-hand.R` via
`BoneAttachment3D` (igual que el demo), por lo que sigue la mano en el
retroceso y en la recarga esqueletal.

### Armas realistas — shooter-asset-library (https://github.com/Touhid-HZ/shooter-asset-library)

Licencia de los packs usados: **CC0 1.0** (Quaternius "Ultimate Low Poly
Guns Pack" via https://opengameart.org/content/low-poly-guns-pack y Kenney
Weapon Pack https://kenney.nl/assets/weapon-pack).

| Modelo | Archivo en `assets/models/weapons/` |
| --- | --- |
| Assault Rifle (Quaternius q-guns50-assaultrifle-2) | `weapon_rifle_new.glb` |
| Pistol (Quaternius q-guns50-pistol-5) | `weapon_pistol_new.glb` |
| Sniper (Kenney weapon-pack `k-weapon-sniper`) | `weapon_sniper_new.glb` |
| Scope accesorio (Quaternius q-guns50-scope-2) | `weapon_scope.glb` |

Materiales PBR por malla (gunmetal metalico, polimero/madera) aplicados en
`scripts/weapons/weapon.gd::_apply_realistic_materials()`.

### Sonidos de armas reales — buddingmonkey "FreeFirearmsSFXLibrary" (v1.4)

Repo: https://github.com/buddingmonkey/FreeFirearmsSFXLibrary — Licencia
**CC0 1.0 Universal** (`LICENSE` en el repo). Grabaciones reales de fuego y
mecanica de armas, recortadas (~0.2-2 s), mono 44.1 kHz 16-bit, normalizadas.

| Sonido | Archivo | Origen |
| --- | --- | --- |
| AK-47 (rifle, 7.62x39) cerca/medio | `assets/audio/real/ak47_near.wav`, `ak47_mid.wav` | `Prepared SFX/AK-47/C_27P.wav`, `C_28P.wav` (**re-tomas nuevas v1.7**: recorte del disparo por pico de energia, mono 44.1 kHz 16-bit, normalizado) |
| AR-15/M4 (rifle alternativo) | `assets/audio/real/ar15_near.wav` | `Prepared SFX/AR-15/D_24P.wav` (re-toma v1.7) |
| Mosin Nagant (sniper 7.62x54) cerca/medio | `assets/audio/real/mosin_near.wav`, `mosin_mid.wav` | `Prepared SFX/Mosin Nagant/M_26P.wav`, `M_21P.wav` (re-tomas v1.7) |
| Mossberg 190 (escopeta 12g) | `assets/audio/real/mossberg_near.wav` | `Prepared SFX/Mossberg/N_26P.wav` (re-toma v1.7) |
| 1911 (pistola .45) cerca/medio | `assets/audio/real/1911_near.wav`, `1911_mid.wav` | `Prepared SFX/1911/A_42P.wav`, `A_34P.wav` (re-tomas v1.7) |
| Walther PPQ (pistola 9mm) | `assets/audio/real/ppq_near.wav` | `Prepared SFX/Walther PPQ/X_39P.wav` |
| Carl Gustav M45 (SMG 9mm) | `assets/audio/real/cg45_near.wav` | `Prepared SFX/Carl Gustav M45/G_31P.wav` |
| Mecanica 1911 (cargador fuera/dentro, corredera, dry fire) | `assets/audio/real/1911_*.wav` | `Master Tracks/1911/A_{0,1,4,6,15,19}.wav` |
| Mecanica AK-47 (slide, cargadores, full cycle, dry fire) | `assets/audio/real/ak47_*.wav` | `Master Tracks/AK-47/C_{0,1,7,10,11,14}.wav` |
| Mecanica Mosin (cerrojo up/back/fwd/down, dry fire) | `assets/audio/real/mosin_*.wav` | `Master Tracks/Mosin Nagant/M_{1,2,4,6,7,10}.wav` |
| Mecanica Mossberg (carga, full cycle, dry fire) | `assets/audio/real/mossberg_*.wav` | `Master Tracks/Mossberg/N_{0,15,18}.wav` |
| Mecanica Walther PPQ (cargador, corredera, dry fire) | `assets/audio/real/ppq_*.wav` | `Master Tracks/Walther PPQ/X_{2,6,18}.wav` |
| Mecanica AR-15 (carga/descarga, dry fire) | `assets/audio/real/ar15_*.wav` | `Master Tracks/AR-15/D_{0,1,16}.wav` |

### Sonidos de armas/mundo reales — Magdump (v1.4)

Repo: https://github.com/MoLing14725/Magdump — Licencia **MIT** (`LICENSE`,
Copyright (c) 2026 Kwuang Tang). Juego FPS demo con assets profesionales
(muchos derivados de librerias CC0 estilo ambientCG; el repo completo es MIT).

| Grupo | Archivos | Uso |
| --- | --- | --- |
| Disparos por arma (near/world/distant) | `assets/audio/guns/*.ogg` (32) | disparos de otros jugadores con atenuacion 3D |
| Foley mecanico | `assets/audio/foley/*.ogg` (17) | recargas reales por tipo de arma (ak/rifle/pistol/shotgun mag in-out, cerrojos, bomba, switch) |
| Impactos | `assets/audio/impacts/*.ogg` (17) | rebotes de granada por superficie, casquillos, hurt |
| Pasos | `assets/audio/steps/*.ogg` (15) | pasos reales concreto/madera/pasto |
| Explosion | `assets/audio/explosion/*.ogg` (7) | HE/C4 (crunch + low frequency) |
| UI | `assets/audio/ui/*.ogg` (7) | clicks/confirmaciones/ticks de menu |

### Modelos 3D reales — Magdump (v1.4, MIT)

Repo: https://github.com/MoLing14725/Magdump — **MIT**.

| Grupo | Archivos | Uso |
| --- | --- | --- |
| Armas militares (texturas PBR embebidas) | `assets/models/weapons/wp/wp_{ak47,m4a1,p226,m1911,awm,m24,shotgun}.glb` | armas 1P/3P reales (AK-47, M4A1, P226, M1911, AWM, M24, escopeta) |
| Soldados riggeados | `assets/models/characters/char_soldier.glb` (50 anims: aim_*, crouch_walk, death, reload, shoot, throw...), `char_soldier_tac.glb` (88 huesos Mixamo + 17 texturas militares PBR; SIN anims embebidas: el runtime le retargetea las del soldado Magdump, tracks renombrados por prefijo) | operadores MP/Tactical y blancos del aim_range |

### Modelos 3D reales — TinyStrike (v1.4, ISC)

Repo: https://github.com/guyz/tinystrike — **ISC License** (Copyright (c) 2026
Guy Zyskind).

| Grupo | Archivos | Uso |
| --- | --- | --- |
| Soldados con 17 animaciones | `assets/models/characters/char_soldier_ct.glb`, `char_soldier_t.glb` (Idle/Run/Run_Gun/Duck/Jump/Death/Punch...) | operadores CT y T |
| Viewmodels realistas | `assets/models/weapons/vm_{knife,hegrenade,flashbang,smokegrenade}.glb` | cuchillo y granadas de mano con PBR (gunmetal/oliva/acero) |

### Modelos 3D — Jeh3no "Godot-simple-FPS-weapon-system" (v1.4, MIT)

Repo: https://github.com/Jeh3no/Godot-simple-FPS-weapon-system — **MIT**
(Copyright (c) 2024 Jeh3no). Modelos extraidos a .glb con script headless de
Godot (GLTFDocument) desde `weapons_models_scene.tscn`; paleta compartida
ImphenziaPalette01-256-Gradient (incluida en el repo).

| Archivo | Uso |
| --- | --- |
| `assets/models/weapons/jeh3no/pistol.glb` | skin alternativo de pistola (pistol_carbon) |
| `assets/models/weapons/jeh3no/assault_rifle.glb` | skin alternativo de rifle (rifle_arctic) |
| `assets/models/weapons/jeh3no/shotgun.glb` | skin alternativo de escopeta |
| `assets/models/weapons/jeh3no/sniper.glb` | skin alternativo de sniper |
| `assets/models/props/real/target.glb` (ShootingRangeTarget) | blancos del mapa `aim_range` |
| `scenes/maps/aim_range.tscn` (adaptado del shooting_range_scene del addon) | mapa de practica con blancos fijos y moviles |

### Brazos FPS viewmodel — GDQuest (MIT)

Repo: https://github.com/gdquest-demos/godot-4-FPS-arms — **MIT**.
`assets/models/arms/fps_arms.glb`: rig de brazos en primera persona con
animaciones reales de disparo (Fire), recarga de cargador (ReloadMag), idle,
caminar y apuntar. El arma se cuelga del hueso DEF-hand.R y sigue la mano.

### Texturas PBR de mapas — Magdump (v1.4, MIT, sets estilo ambientCG)

`assets/textures/pbr/<Set>/{color,normal,roughness}.webp` (25 sets, remuestreados
a max 1024 px): Ground110, Concrete048, concrete_floor, Concrete034, Concrete047A,
Asphalt031, PavingStones138, Bricks097, Plaster003, PaintedPlaster015, Facade018A,
Facade020A, Wood092, WeatheredPlanks, Wood051, Metal055A, Metal063, Metal046B,
RustyCorrugated, corrugated_iron, rusty_painted_metal, MetalWalkway013, Tiles139,
Fence006 (ColorA), Leaking003 (ColorA).

### Cielo HDRI — bambanani_sunset_2k.hdr (v1.4)

Fuente: repo Magdump (MIT), original de Poly Haven (CC0). Uso:
`assets/env/sky_sunset.hdr` como PanoramaSkyMaterial de `de_dustyard`.

## Operadores estilizados — KayKit (Kay Lousberg, https://kaylousberg.com)

| Pack | Licencia | Archivos en el proyecto |
| --- | --- | --- |
| Character Pack: Adventurers 1.0 (GLB) | **CC0** ("Free for personal and commercial use, no attribution required") — LICENSE.txt del pack incluida en `assets/models/characters/kaykit/LICENSE.txt` | `kaykit_knight.glb`, `kaykit_rogue.glb` (Rogue_Hooded), `kaykit_barbarian.glb`, `kaykit_mage.glb` — 4 operadores estilizados riggeados con **76 animaciones** cada uno (locomocion, combate 1H/2H, Jump_Start/Idle/Land, Death_A/B, PickUp, Hit, Cheer...). Descargado del repo oficial https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 (2026-12-27) |

Notas de integracion KayKit:
- Rig propio (`hand.r`, `handslot.r`, 41 huesos) mirando a +Z como el resto; el juego aplica yaw 180 y mapea la familia `Rig.KAYKIT` en `character_model.gd`.
- Atlas de textura unico 1024x1024 embebido en el GLB (importado con compresion VRAM + mipmaps).

## v1.7 — Personajes humanos reales, mapas externos y disparos nuevos

### Personajes: SOLO humanos riggeados (cambio de roster)

- **ELIMINADOS del repo**: `character_male.glb`, `character_female.glb`
  (Kenney Mini Characters) y `character_universal.glb` (Quaternius): eran los
  "personajes cuadrados" que reporto el jugador. El fallback de primitivas
  (`CapsuleMesh`/`BoxMesh`/`SphereMesh`) tambien se borro de `skins.gd`; si
  faltara un GLB se monta el soldado Magdump real (nunca primitivas).
- Roster final (LOCKER + pantalla DEPLOY): `op_ct_sgt` (TinyStrike CT),
  `op_ct_recon` / `op_t_coyote` (Magdump MP), `op_ct_tac` / `op_t_raider`
  (Magdump soldado tactico con 17 texturas militares, anims retargeteadas en
  runtime), `op_ct_knight` / `op_ct_rogue` / `op_t_barbarian` / `op_t_mage`
  (KayKit estilizados tipo "Fortnite") y `op_t_bravo` (TinyStrike T).

### Mapas 3D externos (MIT)

| Mapa | Origen | Licencia | Archivos |
| --- | --- | --- | --- |
| `dm_cargo_yard` (patio de containers 40x40 m) | https://github.com/TheDahoom/FPS-Multiplayer-Template — mapa `imports/map.glb` (geometria Blender; sin musica/sounds del repo) | **MIT** (c) 2024 Dahoom AlShaya; texturas Kenney CC0 | `assets/models/maps/dahoom_cargo_yard.glb` + `scenes/maps/dm_cargo_yard.tscn` |
| `dm_jeheno_range` (campo de tiro 45x56 + 30x43 m) | https://github.com/Jeh3no/Godot-simple-FPS-weapon-system — layout `template_map_scene.tscn` reconstruido en CSG con materiales PBR propios | **MIT** (c) 2024 Jeh3no | `scenes/maps/dm_jeheno_range.tscn` |

Ambos registrados en `scripts/match/map_registry.gd` con grupos `spawn_ct`,
`spawn_t`, `waypoints` y bombsites A/B verificados por el autotest
(spawns con capsula libre + grafo de navegacion con enlaces).

### Disparos re-emplazados (v1.7)

Los WAV de disparo de `assets/audio/real/` se regeneraron desde las tomas
crudas 96 kHz/24-bit de **buddingmonkey FreeFirearmsSFXLibrary (CC0)**:
recorte de un disparo por pico de energia (+60 ms de pre-roll), ventana
0.6-0.9 s, mono 44.1 kHz 16-bit, normalizado a ~-3.5 dBFS (script
`scripts/make_shots.py`). El pipeline (`SHOT_SETS`, `SoundPlayer`) no cambio:
las rutas son las mismas.

### Correcciones de gameplay v1.7

- Mira del sniper: el zoom ya NO se dispara solo al equipar (faltaba el
  chequeo de `Input.is_action_just_pressed("aim")`; ciclaba 1x/2x cada frame).
- Agacharse `Ctrl` es HOLD (mantener) y los bots lo usan como crouch tactico.
- Bots: el cuerpo/cabeza ahora siguen su `look_yaw/look_pitch` (antes el
  modelo quedaba mirando a -Z mundial = "avatar moviendose al reves").
- Armas 3P: pose determinista alineada a la mira (`_pose_weapons_3p`,
  GripPoint/ForegripPoint/MuzzlePoint por arma) — nunca al reves.
- Loot: prompt flotante `[E] Recoger/Intercambiar <arma>` con nombre del item
  y foley + gesto de dibujado al recoger.
- Impactos de bala por superficie (chispas CPU + sonido metal/madera/generico).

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
| Mini Characters (2.0) | https://kenney.nl/assets/mini-characters | `assets/models/characters/character_male.glb`, `character_female.glb` (personajes low-poly riggeados con animaciones idle/walk/sprint/jump/fall/crouch/die/holding-*/attack-melee/pick-up) |
| Blaster Kit | https://kenney.nl/assets/blaster-kit | `assets/models/weapons/weapon_rifle.glb` (blaster-e), `weapon_pistol.glb` (blaster-a) |
| Weapon Pack | https://kenney.nl/assets/weapon-pack | `assets/models/weapons/weapon_knife.glb` (knife-sharp, v1.2) |
| Factory Kit | https://kenney.nl/assets/factory-kit | `grenade_he.glb` / `grenade_smoke.glb` (grenade-a), `grenade_flash.glb` (grenade-b), `c4_pack.glb` (box-small) y props de `assets/models/props/`: cajas, crates, contenedores, tuberías, catwalk, máquina, chimenea, tanque, tolva, brazo robótico, water-tower, panel de screen, warnings, suelo, humo |
| City Kit (Industrial) | https://kenney.nl/assets/city-kit-industrial | `assets/models/props/building-*.glb`, `structure-*.glb`, `door-wide-open.glb`, `item-luggage.glb`, `warning-traffic.glb` |
| Prototype Textures 1.0 | https://kenney-assets.itch.io/prototype-textures (descargado por itch.io el 2026-12-26) | `assets/textures/tex_dark.png`, `tex_light.png`, `tex_orange.png` (grid 512x512, remuestreado desde 1024px) aplicados a suelos/paredes/sitios de `de_warehouse` y `dm_crossfire` |

## Personaje y animaciones — Quaternius (https://quaternius.com)

| Pack | Licencia | Archivos en el proyecto |
| --- | --- | --- |
| Universal Animation Library (Standard, Unreal-Godot GLB, 43 animaciones) | **CC0 1.0 Universal** https://creativecommons.org/publicdomain/zero/1.0/ (License.txt incluida en el zip original) | `assets/models/characters/character_universal.glb` — tercer personaje jugable (Locker: "Universal") con animaciones reales: Idle/Walk/Jog/Sprint, Jump_Start/Jump_Loop, Crouch_Idle/Fwd, Pistol_Shoot, **Pistol_Reload**, Sword_Attack, PickUp_Table, Death01, Hit_Head/Chest, etc. Descargado de https://quaternius.itch.io/universal-animation-library (2026-12-26) |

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

### Sonidos de armas reales — buddingmonkey "FreeFirearmsSFXLibrary"

Repo: https://github.com/buddingmonkey/FreeFirearmsSFXLibrary — Licencia
**CC0 1.0 Universal** (`LICENSE` en el repo). Grabaciones reales de fuego:
recortadas (~1-2 s), mono 32 kHz, normalizadas con ffmpeg.

| Sonido | Archivo | Origen |
| --- | --- | --- |
| Disparos de rifle (AK-47, 3 variantes) | `assets/audio/shot_rifle_{1,2,3}.ogg` | `Prepared SFX/AK-47/C_{27,28,29}P.wav` |
| Disparos de pistol (1911, 2 variantes) | `assets/audio/shot_pistol_{1,2}.ogg` | `Prepared SFX/1911/A_{34,42}P.wav` |
| Disparos de sniper (Mosin Nagant, 2 variantes) | `assets/audio/shot_sniper_{1,2}.ogg` | `Prepared SFX/Mosin Nagant/M_{21,26}P.wav` |
| Rifle alternativo (AR-15) | `assets/audio/shot_rifle_ar.ogg` | `Prepared SFX/AR-15/D_24P.wav` |

### Foley mecanico — generado proceduralmente para este proyecto (CC0)

`mag_out`, `mag_in`, `bolt_pull`, `bolt_release`, `dry_fire`, `pin_pull`,
`knife_swipe`, `knife_stab`, `draw`, `bounce_metal`, `bounce_concrete`,
`bounce_dirt`, `step_concrete_1/2`, `step_metal_1/2`, `shell_drop`:
sintetizados con Python/NumPy (tonos metalicos amortiguados + ruido
filtrado) por `scripts/process_audio.py`. Sin contenido de terceros.

### FX visuales — generados proceduralmente para este proyecto (CC0)

`assets/textures/fx/muzzle_flash.png` (fogonazo), `smoke_puff.png` y
`spark.png`: generados con NumPy/PIL en `scripts/gen_fx_textures.py`.
Sin contenido de terceros.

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
| Factory Kit | https://kenney.nl/assets/factory-kit | `assets/models/weapons/weapon_knife.glb` (weapon-sword reescalado), `grenade_he.glb` / `grenade_smoke.glb` (grenade-a), `grenade_flash.glb` (grenade-b), `c4_pack.glb` (box-small) y props de `assets/models/props/`: cajas, crates, contenedores, tuberías, catwalk, máquina, chimenea, tanque, tolva, brazo robótico, water-tower, panel de screen, warnings, suelo, humo |
| City Kit (Industrial) | https://kenney.nl/assets/city-kit-industrial | `assets/models/props/building-*.glb`, `structure-*.glb`, `door-wide-open.glb`, `item-luggage.glb`, `warning-traffic.glb` |

Notas de integración:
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
| `assets/audio/*.wav` | Generados proceduralmente por `tools/gen_sounds.py` para este proyecto (sin terceros). |

## Verificación de licencias

- Kenney: CC0 confirmado en cada página de asset ("CC0 License") al momento
  de la descarga (2026-12).
- Archivo Black: OFL 1.1 en el repositorio google/fonts (`ofl/archivoblack`).

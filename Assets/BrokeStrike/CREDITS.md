# Broke Strike — Créditos y licencias de assets

Todos los assets de terceros usados por este proyecto son gratuitos y de uso comercial permitido
(CC0 / CC-BY / ISC). Este archivo documenta la fuente y licencia de cada uno.

## Personajes (humanos reales riggeados)

| Archivo | Fuente | Licencia |
|---|---|---|
| `Models/Characters/Resources/Soldier.glb` | [three.js examples](https://github.com/mrdoob/three.js/blob/master/examples/models/gltf/Soldier.glb) (modelo Mixamo) | Mixamo free-use; repo three.js MIT |
| `Models/Characters/Resources/Soldier_CT_TinyStrike.glb` | [Quaternius Toon Shooter Game Kit](https://quaternius.com/packs/toonshootergamekit.html) (vía TinyStrike) | CC0 1.0 |
| `Models/Characters/Resources/Soldier_T_TinyStrike.glb` | Quaternius Toon Shooter Game Kit (vía TinyStrike) | CC0 1.0 |
| `Models/Characters/Resources/Arms_FPS.glb` | Derivado de `soldier_ct.glb` de Quaternius (vía TinyStrike, cuerpo eliminado) | CC0 1.0 |
| `Models/Characters/Resources/Soldier_Magdump_CCBY4.glb` | [Magdump SFX/Models pack](https://github.com/Magdump) | CC-BY 4.0 |
| `Models/Characters/Resources/Soldier_Tac_Magdump_CCBY4.glb` | Magdump | CC-BY 4.0 |
| `Models/Characters/Resources/CesiumMan.glb` | [KhronosGroup glTF-Sample-Models](https://github.com/KhronosGroup/glTF-Sample-Models) (copia de respaldo) | CC-BY 3.0 / dominio público según fuente |

Los uniformes por operador son variantes de tinte (CT urbano/desierto/negro, T urbano/desierto/negro)
generadas en runtime sobre la textura del modelo.

## Armas y props (GLB)

| Archivos | Fuente | Licencia |
|---|---|---|
| `Rifle_AK47.glb`, `Rifle.glb`, `SMG_MP5.glb`, `Sniper.glb`, `Pistol.glb`, `Pistol_Glock.glb`, `Pistol_Deagle.glb` | poly.pizza (modelos CC0 de Quaternius y autores CC0) | CC0 1.0 |
| `Knife_Grab3D_CC0.glb` | [grab3d.com](https://grab3d.com/models/characters/soldier/) — cuchillo táctico | CC0 |
| `Magazine.glb`, `Scope.glb`, `Silencer.glb` | poly.pizza (CC0) | CC0 1.0 |
| `Crate.glb`, `Crate_Wooden.glb`, `Barrel.glb`, `Box.glb`, `Sandbag.glb`, `AmmoBox.glb`, `Jerrycan.glb`, `PropaneTank.glb`, `Trashbag.glb`, `Grenade.glb`, `Grenade_Flash.glb`, `Grenade_Smoke.glb`, `Backpack.glb` | poly.pizza (CC0) | CC0 1.0 |
| `Crate_Wide_Kenney.glb` | [Kenney.nl](https://kenney.nl/assets/weapon-pack) | CC0 1.0 |

## Audio (WAV mono 44.1 kHz)

| Categoría | Fuente | Licencia |
|---|---|---|
| Disparos pistola/rifle/sniper/smg, recargas, bolt, dry fire | [buddingmonkey/FreeFirearmsSFXLibrary](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary) | CC0 (dominio público, descrito en el repo) |
| Foley de recarga (mag out/in, slide, switch), UI ticks, confirmación | Magdump SFX (src2_magdump) | CC0 |
| Impactos por material y pasos (concreto/madera/pasto) | [Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds) | CC0 1.0 |
| Golpe de cuchillo (espada) | [PanderMusubi/sound-effects-library-weapons](https://github.com/PanderMusubi/sound-effects-library-weapons) | CC0 |
| Pasos metal, explosiones, tinnitus de flash, rebotes de granada, beeps C4, UI extra, hitmarker, rondas | Generados proceduralmente (numpy) para Broke Strike | Uso libre del proyecto |

Manifiesto completo con duraciones en el log de arranque (`[Audio][autotest]`).

## Texturas

Todas las texturas de mapas, FX, logo y sprays son **generadas proceduralmente** por los scripts del
proyecto (PIL/numpy) y no requieren atribución. Límite: 1024px mapas / 512px props (presupuesto de 4 GB).

## SDK y templates

| Componente | Fuente | Licencia |
|---|---|---|
| Alteruna Multiplayer SDK 2.2.6 | [Alteruna/multiplayer-sdk-unity-package](https://github.com/Alteruna/multiplayer-sdk-unity-package.git) | Alteruna SDK EULA (gratuita) |
| glTFast 6.9.1 (importación GLB) | [Unity glTFast](https://docs.unity3d.com/Packages/com.unity.cloud.gltfast@6.9) | Unity Companion License |
| TextMesh Pro Essentials | incluido en el proyecto | Unity Companion License |

## Red de matchmaking

Alteruna Multiplayer usa los servidores públicos de Alteruna (sin exponer IP); el modo LAN funciona
con `Host()` + `JoinLan()` sin registro. Ver `README.md` para el registro de App ID.

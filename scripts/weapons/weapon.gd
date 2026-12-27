## Arma (Node3D): logica de disparo con retroceso, dispersion acumulativa y
## caida de bala. Se usa como viewmodel (jugador local) y como arma en mano
## (peers remotos y bots, colgada del hueso de la mano). El dano lo calcula
## el peer con autoridad y lo pide al servidor via MatchManager.
##
## Realismo v1.4 (estilo CS:GO):
##  - Modelos de armas realistas (GLB MIT del juego Magdump: AK-47, M4A1,
##    P226, M1911, M24, AWM y escopeta, con texturas PBR incluidas en el GLB).
##    El cuchillo y las granadas de mano usan los viewmodels realistas de
##    TinyStrike (ISC). Los acabados alternativos usan los modelos del addon
##    MIT de Jeh3no (pistola/rifle/escopeta/sniper).
##  - Viewmodel con brazos y guantes tacticos (rig fps_arms.glb MIT): el arma
##    se cuelga del hueso DEF-hand.R y sigue la mano en Fire/ReloadMag.
##  - Sonidos: grabaciones reales CC0 (buddingmonkey FreeFirearmsSFXLibrary +
##    Magdump) por arma (variantes + pitch aleatorio), recarga mecanica por
##    etapas con foley real por tipo de arma (cargador, cerrojo, bomba).
##  - FX de viewmodel: fogonazo (sprite + luz) y casquillo con fisica visual.
extends Node3D

const BULLET_SCENE := preload("res://scenes/weapons/bullet.tscn")
const SkinsLib := preload("res://scripts/gameplay/skins.gd")

@export var weapon_id := "rifle"

## Tuning del modelo GLB por arma: escalar a tamano de juego, corregir
## orientacion y pose de agarre en la mano derecha del rig de brazos.
## hand_rot (80,0,0) verificado por probe headless: con el rig girado 180 en
## yaw, el cañon queda a -0.999 Z de camara (antes -90 invertia el arma).
## hand_pos/hand_rot: offset del arma respecto al ancla del hueso. El pivot
## del modelo se centra en la EMPUNADURA (nodo MagazineGrip* del GLB), asi
## las manos agarran el arma desde el mango y no flota ni queda atravesada.
## "path_skin" reemplaza el modelo cuando el jugador equipa el skin
## alternativo (modelos del addon MIT de Jeh3no).
const MODEL_TUNE := {
        "rifle": {"path": "res://assets/models/weapons/wp/wp_ak47.glb", "scale": 1.0,
                "path_skin": {"rifle_arctic": "res://assets/models/weapons/jeh3no/assault_rifle.glb",
                                "rifle_gold": "res://assets/models/weapons/wp/wp_m4a1.glb"},
                "hand_pos": Vector3(0, 0, 0), "hand_rot": Vector3(80, 0, 0)},
        "sniper": {"path": "res://assets/models/weapons/wp/wp_m24.glb", "scale": 1.0,
                "path_skin": {"rifle_gold": "res://assets/models/weapons/wp/wp_awm.glb"},
                "hand_pos": Vector3(0, 0, 0), "hand_rot": Vector3(80, 0, 0)},
        "shotgun": {"path": "res://assets/models/weapons/wp/wp_shotgun.glb", "scale": 1.0,
                "path_skin": {"rifle_arctic": "res://assets/models/weapons/jeh3no/shotgun.glb"},
                "hand_pos": Vector3(0, 0, 0), "hand_rot": Vector3(80, 0, 0)},
        "pistol": {"path": "res://assets/models/weapons/wp/wp_p226.glb", "scale": 1.35,
                "path_skin": {"pistol_carbon": "res://assets/models/weapons/jeh3no/pistol.glb",
                                "rifle_gold": "res://assets/models/weapons/wp/wp_m1911.glb"},
                "hand_pos": Vector3(0, 0, 0), "hand_rot": Vector3(80, 0, 0)},
        "knife": {"path": "res://assets/models/weapons/vm_knife.glb", "scale": 1.6,
                "hand_pos": Vector3(0, 0, 0), "hand_rot": Vector3(80, 0, 0)},
}

## Orientacion fisica de cada GLB (verificada por probe de nodos/vuertos):
## el canion tiene que apuntar a -Z del arma. Los SteelTide (wp_*) ya apuntan
## a -Z; los Jeh3no apuntan a +X (yaw +90); el blaster-e viejo apunta a +Z
## (yaw 180). El auto-align por Muzzle/Tip completa el ajuste fino y el
## chequeo runtime (producto punto contra -Z de la camara > 0.9) corrige
## cualquier inversion restante.
const MODEL_YAW := {
        "res://assets/models/weapons/wp/wp_ak47.glb": 0.0,
        "res://assets/models/weapons/wp/wp_m4a1.glb": 0.0,
        "res://assets/models/weapons/wp/wp_m24.glb": 0.0,
        "res://assets/models/weapons/wp/wp_awm.glb": 0.0,
        "res://assets/models/weapons/wp/wp_p226.glb": 0.0,
        "res://assets/models/weapons/wp/wp_m1911.glb": 0.0,
        "res://assets/models/weapons/wp/wp_shotgun.glb": 0.0,
        "res://assets/models/weapons/jeh3no/assault_rifle.glb": 90.0,
        "res://assets/models/weapons/jeh3no/pistol.glb": 90.0,
        "res://assets/models/weapons/jeh3no/shotgun.glb": 90.0,
        "res://assets/models/weapons/jeh3no/sniper.glb": 90.0,
        "res://assets/models/weapons/vm_knife.glb": 0.0,
        "res://assets/models/weapons/weapon_rifle.glb": 180.0,
        "res://assets/models/weapons/weapon_pistol.glb": 180.0,
        "res://assets/models/weapons/weapon_shotgun.glb": 180.0,
        "res://assets/models/weapons/weapon_sniper_new.glb": 180.0,
}

## Dano y tiempos del cuchillo: click izq = tajo rapido (35), click der =
## punalada fuerte (65) y 100 por la espalda (angulo trasero del objetivo).
const KNIFE_LIGHT_DAMAGE := 35.0
const KNIFE_HEAVY_DAMAGE := 65.0
const KNIFE_BACKSTAB_DAMAGE := 100.0
const KNIFE_HEAVY_RATE := 1.0
## Backstab: el objetivo mira en la misma direccion que el atacante (dot > 0.4).
const BACKSTAB_DOT := 0.4

## Foley mecanico REAL (grabaciones CC0) por tipo de arma. Claves del
## SoundPlayer: cargador fuera / cargador dentro / cerrojo final / dry fire.
const MECH_SOUNDS := {
        "rifle": {"mag_out": "foley/ak_magout", "mag_in": "foley/ak_magin",
                "bolt": "foley/ak_rack", "dry": "real/ak47_dryfire"},
        "sniper": {"mag_out": "foley/rifle_magout", "mag_in": "foley/rifle_magin",
                "bolt": "foley/bolt_fwd", "dry": "real/mosin_dryfire"},
        "shotgun": {"mag_out": "foley/shotgun_shell", "mag_in": "foley/shotgun_shell",
                "bolt": "foley/shotgun_pump", "dry": "real/mossberg_dryfire"},
        "pistol": {"mag_out": "foley/pistol_magout", "mag_in": "foley/pistol_magin",
                "bolt": "foley/pistol_slide", "dry": "foley/pistol_dry"},
        "knife": {"mag_out": "", "mag_in": "", "bolt": "", "dry": ""},
}

var stats := {}
var owner_player: Node = null
var mag := 0
var reserve := 0
var cooldown := 0.0
var reloading := false
var reload_left := 0.0
var spread := 0.0
var has_arms := false
var _skin_id := ""
var _model_root: Node3D = null
var _model_inst: Node3D = null
var _arms: ViewModelArms = null
var _base_transform := Transform3D.IDENTITY
var _base_mag_pos := Vector3.ZERO
var _reload_tween: Tween = null
var _mag_tween: Tween = null
var _flash_light: OmniLight3D = null
var _flash_sprite: MeshInstance3D = null
var _muzzle_tip: Node3D = null
var _mag_node: Node3D = null
var _orientation_checked := false
var _orient_retries := 0
## Anclas de agarre (v1.7): puntos deterministas dentro del nodo arma.
## GripPoint = empunadura (origen del arma: el pivot se centra ahi),
## ForegripPoint = guardamanos (donde apoya la mano izquierda en rifle /
## sniper / escopeta) y MuzzlePoint = punta del canion (-Z).
var grip_point: Node3D = null
var foregrip_point: Node3D = null
var muzzle_point: Node3D = null


func setup(player: Node, skin_id: String) -> void:
        owner_player = player
        _skin_id = skin_id
        stats = WeaponDB.get_stats(weapon_id)
        mag = int(stats["mag"])
        reserve = int(stats["reserve"])
        spread = float(stats["spread_base"])
        _build_visual()
        _base_transform = transform
        var mag_node := get_node_or_null("Mag")
        if mag_node != null:
                _base_mag_pos = mag_node.position
        Skins.apply_weapon_skin(self, weapon_id, skin_id)
        SkinsLib.tint_weapon_meshes(self, weapon_id, skin_id)
        if owner_player != null and owner_player.is_local:
                build_viewmodel_arms()


func _build_visual() -> void:
        # Oculta los anclas del .tscn si hay modelo GLB disponible.
        var tune: Dictionary = MODEL_TUNE.get(weapon_id, {})
        var path := str(tune.get("path", ""))
        # Skin con modelo alternativo (Jeh3no): si el jugador equipa un skin
        # con GLB propio, ese modelo reemplaza al base.
        if owner_player != null and tune.has("path_skin"):
                var skin_map: Dictionary = tune["path_skin"]
                var key := _weapon_skin_key()
                if key != "" and skin_map.has(key) and ResourceLoader.exists(str(skin_map[key])):
                        path = str(skin_map[key])
        if path != "" and ResourceLoader.exists(path):
                for c in get_children():
                        if c is MeshInstance3D:
                                (c as MeshInstance3D).visible = false
                var packed: PackedScene = load(path)
                if packed != null:
                        _model_root = Node3D.new()
                        _model_root.name = "ModelGLB"
                        add_child(_model_root)
                        var inst: Node3D = packed.instantiate()
                        _model_root.add_child(inst)
                        _model_inst = inst
                        # Orientacion base del GLB segun su convencion de export.
                        inst.rotation_degrees = Vector3(0.0, float(MODEL_YAW.get(path, 0.0)), 0.0)
                        inst.scale = Vector3.ONE * float(tune.get("scale", 1.0))
                        # Los cargadores de reserva flotantes del GLB se ocultan
                        # ANTES de medir el AABB (no son parte del arma en mano
                        # y desplazarian el pivot si se midieran).
                        _hide_spare_mags(inst)
                        var aabb := _merged_aabb(inst)
                        # Pivot en la EMPUNADURA: las manos agarran el arma desde
                        # el mango (nodo MagazineGrip* / grip del GLB).
                        var grip := _grip_reference(inst, aabb)
                        inst.position = -grip * float(tune.get("scale", 1.0))
                        # Auto-alineacion fina del canion a -Z usando el nodo
                        # Muzzle/Tip del GLB (si existe) y validacion con
                        # producto punto contra -Z (nunca invertida).
                        _auto_align_muzzle(inst, aabb)
                        _model_root.scale = Vector3.ONE * 0.62
                        _apply_realistic_materials()
                        _build_muzzle_fx()
                        # Referencias para la recarga realista (cargador que cae)
                        # y el chequeo de orientacion en runtime.
                        _mag_node = _find_mag_node(inst)
                        _build_grip_anchors()
                        call_deferred("_validate_orientation")


## Crea los Marker3D de agarre dentro del arma (posiciones YA en el espacio
## del nodo arma, con el pivot en la empuadura). ForegripPoint queda a lo
## largo del canion (~55% hacia la punta) y algo por debajo: ahi apoya la
## mano izquierda. MuzzlePoint replica la punta detectada del GLB.
func _build_grip_anchors() -> void:
        grip_point = Marker3D.new()
        grip_point.name = "GripPoint"
        add_child(grip_point)
        var aabb := _merged_aabb(_model_inst) if _model_inst != null else AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
        var muzzle_z := -aabb.size.z * 0.5
        if _muzzle_tip != null and _model_inst != null:
                var xf := _accumulated_xform(_model_inst, _muzzle_tip)
                muzzle_z = clampf(xf.origin.z * float(MODEL_TUNE.get(weapon_id, {}).get("scale", 1.0)) + _model_inst.position.z, -aabb.size.z, 0.0)
        foregrip_point = Marker3D.new()
        foregrip_point.name = "ForegripPoint"
        foregrip_point.position = Vector3(0.0, -0.015, lerpf(-0.02, muzzle_z, 0.55))
        add_child(foregrip_point)
        muzzle_point = Marker3D.new()
        muzzle_point.name = "MuzzlePoint"
        muzzle_point.position = Vector3(0.0, 0.0, muzzle_z - 0.02)
        add_child(muzzle_point)


## Direccion global del canion (desde la empuadura hacia MuzzlePoint).
func muzzle_global_dir() -> Vector3:
        var ref: Node3D = muzzle_point if muzzle_point != null else foregrip_point
        if ref == null or not is_inside_tree():
                return Vector3.ZERO
        var d: Vector3 = ref.global_position - global_position
        d.y *= 0.35
        if d.length_squared() < 0.0001:
                return Vector3.ZERO
        return d.normalized()


## Punto global del canion (para trazadoras/fogonazo de terceros).
func muzzle_global_pos() -> Vector3:
        var ref: Node3D = muzzle_point if muzzle_point != null else foregrip_point
        if ref != null and is_inside_tree():
                return ref.global_position
        return global_position


func _grip_reference(inst: Node3D, aabb: AABB) -> Vector3:
        # Punto de agarre: el GLB de SteelTide trae MagazineGrip/MagazineGripSocket
        # justo en el puente gatillo-empunadura. Si no hay, centro del AABB.
        var grip := _find_by_prefix(inst, ["MagazineGrip", "MagazineGripSocket", "Grip", "Handle"])
        if grip != null and grip is Node3D:
                var xf := _accumulated_xform(inst, grip)
                var p: Vector3 = xf.origin
                if p.distance_to(aabb.get_center()) < aabb.size.length() * 0.6:
                        return p
        return aabb.get_center()


## Transform acumulado de `node` respecto a `root` (recorriendo padres).
func _accumulated_xform(root: Node3D, node: Node3D) -> Transform3D:
        var xf := Transform3D.IDENTITY
        var n: Node = node
        var chain: Array = []
        while n != null and n != root:
                chain.append(n)
                n = n.get_parent()
        for i in range(chain.size() - 1, -1, -1):
                if chain[i] is Node3D:
                        xf = xf * (chain[i] as Node3D).transform
        return xf


## Clave del skin de ESTA arma (rifle_* / pistol_* / knife_*).
func _weapon_skin_key() -> String:
        if _skin_id == "" or _skin_id.ends_with("_default"):
                return ""
        return _skin_id


## Materiales PBR realistas: recorre las mallas del modelo y reparte
## gunmetal oscuro (canon/cuerpo), polimero (empunadura) y madera/acento
## segun el indice de malla. Metallic/roughness dan el acabado CS:GO.
func _merged_aabb(root: Node3D) -> AABB:
        # AABB de todas las mallas expresado en el espacio de `root`
        # (multiplicando por la transformacion acumulada de cada nodo, sino
        # modelos con partes anidadas quedan mal centrados).
        var total := AABB(Vector3.ZERO, Vector3.ZERO)
        var first := true
        var stack: Array = [[root, Transform3D.IDENTITY]]
        while not stack.is_empty():
                var entry: Array = stack.pop_back()
                var n: Node = entry[0]
                var xf: Transform3D = entry[1]
                if n is Node3D:
                        xf = xf * (n as Node3D).transform if n != root else xf
                if n is MeshInstance3D:
                        var ab: AABB = xf * (n as MeshInstance3D).get_aabb()
                        total = ab if first else total.merge(ab)
                        first = false
                for c in n.get_children():
                        stack.append([c, xf])
        if first:
                total = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
        return total


## Busca un nodo cuyo nombre empiece por alguno de los prefijos (BFS).
func _find_by_prefix(root: Node, prefixes: Array) -> Node:
        var stack: Array = [root]
        while not stack.is_empty():
                var n: Node = stack.pop_front()
                for p in prefixes:
                        if str(n.name).begins_with(str(p)):
                                return n
                for c in n.get_children():
                        stack.append(c)
        return null


## Orienta el modelo para que el canion apunte a -Z (el frente de la camara).
## Busca el nodo de punta mas especifico (MuzzleDeviceTip / SuppressorTip /
## cualquier *Tip, luego Muzzle*): el MuzzleDevice padre a veces esta en el
## origen, lo que invertia el AK-47 por completo.
func _auto_align_muzzle(inst: Node3D, aabb: AABB) -> void:
        _muzzle_tip = null
        # 1) Nodo de punta explicito (el mas lejano del origen = punta real).
        var tip := _find_muzzle_tip(inst)
        if tip != null:
                _muzzle_tip = tip
                var xf := _accumulated_xform(inst, tip)
                var mpos: Vector3 = xf.origin
                # Eje largo del arma (X o Z); el canion apunta hacia el extremo
                # donde esta la punta.
                var axis := 2
                if aabb.size.x > aabb.size.z:
                        axis = 0
                var delta: float = mpos[axis] - aabb.get_center()[axis]
                if absf(delta) < 0.02:
                        return  # punta ambigua: confiar en el yaw explicito
                # Mapear la direccion del canion a -Z: +Z->180, +X->+90, -X->-90.
                var want := 0.0
                if axis == 2:
                        want = 0.0 if delta < 0.0 else 180.0
                else:
                        want = 90.0 if delta > 0.0 else -90.0
                inst.rotation = Basis(Vector3.UP, deg_to_rad(want)) * inst.rotation
                return
        # 2) Sin nodo de punta: heuristica geometrica (el extremo del eje largo
        # con menor seccion transversal es el canion).
        var dir := _thin_end_axis(inst, aabb)
        if dir != Vector3.ZERO:
                var yaw2 := atan2(dir.x, -dir.z)
                inst.rotation = Basis(Vector3.UP, yaw2) * inst.rotation


## Busca la punta del canion: primero nombres que terminan en "Tip"
## (MuzzleDeviceTip, SuppressorTip), luego Muzzle*.
func _find_muzzle_tip(inst: Node3D) -> Node3D:
        var candidates: Array = []
        var stack: Array = [inst]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                var lname := str(n.name).to_lower()
                if n is Node3D and n != inst:
                        if lname.ends_with("tip") or lname.begins_with("muzzle"):
                                candidates.append(n)
                for c in n.get_children():
                        stack.append(c)
        if candidates.is_empty():
                return null
        # El mas lejano del origen (la punta real del canion).
        var best: Node3D = null
        var best_d := -1.0
        for c in candidates:
                var xf := _accumulated_xform(inst, c)
                var d: float = xf.origin.length()
                if d > best_d:
                        best_d = d
                        best = c
        return best


## Detecta en que extremo del eje largo esta el canion (seccion mas fina).
## Devuelve la direccion del canion en el espacio del modelo (o ZERO) y la
## guarda en _model_axis_dir para la validacion de modelos sin nodo Muzzle.
var _model_axis_dir := Vector3.ZERO


func _thin_end_axis(inst: Node3D, aabb: AABB) -> Vector3:
        var pts := _mesh_points(inst)
        if pts.size() < 50:
                _model_axis_dir = Vector3.ZERO
                return Vector3.ZERO
        var axis := 2
        if aabb.size.x > aabb.size.z:
                axis = 0
        var lo: float = aabb.position[axis]
        var span := maxf(aabb.size[axis], 0.0001)
        var bins := 6
        var thick := []
        for i in bins:
                thick.append([1e9, -1e9, 1e9, -1e9])
        var other := 0 if axis == 2 else 2
        for p in pts:
                var t := clampi(int((p[axis] - lo) / span * bins), 0, bins - 1)
                var b: Array = thick[t]
                b[0] = minf(float(b[0]), p[1])
                b[1] = maxf(float(b[1]), p[1])
                b[2] = minf(float(b[2]), p[other])
                b[3] = maxf(float(b[3]), p[other])
        # Grosor = suma de seccion vertical + horizontal de las 2 secciones de
        # cada extremo (mas estable que 1 seccion sola: el fondo del mango de
        # una pistola tambien es fino).
        var w0 := _bin_thickness(thick[0]) + _bin_thickness(thick[1])
        var w1 := _bin_thickness(thick[bins - 1]) + _bin_thickness(thick[bins - 2])
        if absf(w0 - w1) < 0.03:
                _model_axis_dir = Vector3.ZERO
                return Vector3.ZERO
        if axis == 2:
                _model_axis_dir = (Vector3(0, 0, -1) if w1 > w0 else Vector3(0, 0, 1))
        else:
                _model_axis_dir = (Vector3(1, 0, 0) if w1 > w0 else Vector3(-1, 0, 0))
        return _model_axis_dir


func _bin_thickness(b: Array) -> float:
        return (float(b[1]) - float(b[0])) + (float(b[3]) - float(b[2]))


## Puntos de malla (vertices) del modelo acumulados en su espacio.
func _mesh_points(inst: Node3D) -> PackedVector3Array:
        var pts := PackedVector3Array()
        var stack: Array = [[inst, Transform3D.IDENTITY]]
        while not stack.is_empty():
                var e: Array = stack.pop_back()
                var n: Node = e[0]
                var xf: Transform3D = e[1]
                if n is Node3D and n != inst:
                        xf = xf * (n as Node3D).transform
                if n is MeshInstance3D:
                        var mesh: Mesh = (n as MeshInstance3D).mesh
                        if mesh != null:
                                var faces := mesh.get_faces()
                                for i in faces.size():
                                        pts.append(xf * faces[i])
                for c in n.get_children():
                        stack.append([c, xf])
        return pts


## Chequeo matematico pedido: el canion (Muzzle/Tip) tiene que apuntar a -Z
## del nodo arma (el frente de la camara en 1P, donde el arma cuelga con
## rotacion identidad bajo la Head). Se valida la pose SIN montar en la mano
## (determinista): la orientacion modelo-vs-nodo es la que puede estar
## invertida por el GLB; la pose de la mano la fija hand_rot. Si el producto
## punto queda bajo 0.9 el modelo quedo invertido: se corrige girando 180
## grados el pivot (y se revierte si el giro empeora el resultado).
func _validate_orientation() -> void:
        if _orientation_checked or _muzzle_tip == null or _model_inst == null \
                        or not is_inside_tree():
                return
        # Esperar a que el modelo este montado en la mano (pose final): la
        # validacion corre despues del attach al rig de brazos. Si el rig
        # todavia no esta listo, re-intentar en el proximo frame (hasta 5).
        if _arms != null and not _arms.is_node_ready():
                _orient_retries += 1
                if _orient_retries < 5:
                        call_deferred("_validate_orientation")
                return
        _orientation_checked = true
        # Frecho REAL del arma en global (para el viewmodel local es el frente
        # de la camara: comparten la transform de la Head).
        var desired := (-global_transform.basis.z).normalized()
        var dir := _muzzle_global_dir_checked()
        if dir == Vector3.ZERO:
                dir = _muzzle_local_dir()
                if dir == Vector3.ZERO:
                        return
        var dotv := dir.dot(desired)
        if dotv < 0.9:
                # Invertida o cruzada: probar el giro de 180 grados en yaw.
                _model_inst.rotation = Basis(Vector3.UP, PI) * _model_inst.rotation
                var dir2 := _muzzle_global_dir_checked()
                if dir2 != Vector3.ZERO and dir2.dot(desired) < dotv:
                        # El giro empeoro: revertir.
                        _model_inst.rotation = Basis(Vector3.UP, PI) * _model_inst.rotation
                        dotv = dir2.dot(desired)
                if dotv < 0.9:
                        print("[Weapon] aviso: %s no se pudo alinear (dot %.2f)" % [weapon_id, dotv])
                        return
        print("[Weapon] orientacion verificada: %s (dot %.2f)" % [weapon_id, dotv])


## Direccion del canion en el ESPACIO GLOBAL: para el viewmodel local compara
## contra el frente REAL de la camara (el arma cuelga bajo Head con rotacion
## identidad, su -Z == frente de camara); esto detecta el "arma al reves"
## aunque la pose del hueso la rote. Vertical amortiguada como en local.
func _muzzle_global_dir_checked() -> Vector3:
        if _muzzle_tip == null or not is_inside_tree():
                return Vector3.ZERO
        var tip_g: Vector3 = _muzzle_tip.global_position
        var d := tip_g - global_position
        d.y *= 0.35
        if d.length_squared() < 0.0001:
                return Vector3.ZERO
        return d.normalized()


func _muzzle_local_dir() -> Vector3:
        if _muzzle_tip != null and is_inside_tree():
                var tip_global: Vector3 = _muzzle_tip.global_position
                var dir := tip_global - global_position
                dir.y *= 0.35
                if dir.length_squared() < 0.0001:
                        return Vector3.ZERO
                return global_transform.basis.inverse() * dir.normalized()
        if _model_axis_dir != Vector3.ZERO and _model_inst != null:
                var d2 := _model_inst.basis * _model_axis_dir
                d2.y *= 0.35
                if d2.length_squared() < 0.0001:
                        return Vector3.ZERO
                return global_transform.basis.inverse() * d2.normalized()
        return Vector3.ZERO


## Encuentra el cargador insertado del GLB (Magazine, NO SpareMagazine).
func _find_mag_node(inst: Node3D) -> Node3D:
        var stack: Array = [inst]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                if n != inst and str(n.name).to_lower() == "magazine":
                        return n
                for c in n.get_children():
                        stack.append(c)
        return null


## Oculta cargadores de reserva / partes sueltas del GLB de origen.
func _hide_spare_mags(inst: Node3D) -> void:
        var stack: Array = [inst]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                var lname := str(n.name).to_lower()
                if lname.begins_with("spare") or lname.contains("sparemagazine"):
                        if n is Node3D:
                                (n as Node3D).visible = false
                                continue
                for c in n.get_children():
                        stack.append(c)


func _apply_realistic_materials() -> void:
        if _model_root == null:
                return
        # Los modelos Magdump/Jeh3no ya traen materiales PBR realistas en el
        # GLB: no se repintan (solo se tine con el skin si no es default).
        var tune: Dictionary = MODEL_TUNE.get(weapon_id, {})
        if _weapon_skin_key() == "" and not str(tune.get("path", "")).contains("weapon_"):
                return
        var meshes := _find_meshes(_model_root)
        var wood := weapon_id == "rifle"
        var i := 0
        for c in meshes:
                var mi := c as MeshInstance3D
                var m := StandardMaterial3D.new()
                if i == 0:
                        # Cuerpo metalico: acero pavonado oscuro.
                        m.albedo_color = Color(0.135, 0.135, 0.145)
                        m.metallic = 0.9
                        m.metallic_specular = 0.6
                        m.roughness = 0.38
                elif i == 1:
                        # Empunadura / culata: polimero o madera segun arma.
                        if wood:
                                m.albedo_color = Color(0.24, 0.135, 0.07)
                                m.roughness = 0.62
                                m.metallic = 0.0
                        else:
                                m.albedo_color = Color(0.075, 0.075, 0.08)
                                m.roughness = 0.72
                                m.metallic = 0.15
                else:
                        m.albedo_color = Color(0.16, 0.16, 0.17)
                        m.roughness = 0.55
                        m.metallic = 0.5
                m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
                mi.material_override = m
                i += 1


func _find_meshes(n: Node) -> Array:
        var out := []
        if n is MeshInstance3D:
                out.append(n)
        for c in n.get_children():
                out.append_array(_find_meshes(c))
        return out


## ------------------------------------------------------------------ brazos FPS
## Solo para el viewmodel del jugador local: cuelga el rig de brazos
## (fps_arms.glb) y mueve el modelo del arma al ancla del hueso de la mano
## derecha, para que el arma siga las manos en el retroceso y la recarga.
func build_viewmodel_arms() -> void:
        if _arms != null:
                return
        _arms = ViewModelArms.new()
        _arms.name = "Arms"
        add_child(_arms)
        # El rig puede tardar 1 frame en estar ready (si el arma se crea
        # durante la carga del mapa): colgar el modelo cuando emita rig_ready.
        if _arms.is_node_ready():
                _attach_model_to_arms()
        else:
                _arms.rig_ready.connect(_attach_model_to_arms)
        has_arms = true


## Mueve el modelo del arma al ancla del hueso DEF-hand.R del rig.
## El movimiento real se difiere: si llega via rig_ready (dentro de la
## cascada de _ready) el arbol esta ocupado y add/remove_child fallaria.
func _attach_model_to_arms() -> void:
        if _arms == null or _model_root == null:
                return
        var slot: Node3D = _arms.gun_slot()
        if slot == null:
                return
        call_deferred("_do_attach_model", slot)


func _do_attach_model(slot: Node3D) -> void:
        if _arms == null or _model_root == null or not is_instance_valid(slot):
                return
        var tune: Dictionary = MODEL_TUNE.get(weapon_id, {})
        var holder := slot.get_node_or_null("GunHolder") as Node3D
        if holder == null:
                holder = Node3D.new()
                holder.name = "GunHolder"
                slot.add_child(holder)
        holder.position = tune.get("hand_pos", Vector3.ZERO)
        holder.rotation_degrees = tune.get("hand_rot", Vector3.ZERO)
        if _model_root.get_parent() != holder:
                var old_parent := _model_root.get_parent()
                if old_parent != null:
                        old_parent.remove_child(_model_root)
                holder.add_child(_model_root)
        _model_root.visible = true


func set_arms_visible(v: bool) -> void:
        if _arms != null:
                _arms.visible = v
        if _model_root != null:
                _model_root.visible = v


## Cambia entre modo viewmodel 1P (brazos activos, modelo en la mano del rig)
## y modo mundo 3P (modelo pegado al root del arma, colgado de la mano del
## personaje). El jugador local alterna con la tecla V.
func set_viewmodel_mode(on: bool) -> void:
        if on and not has_arms and owner_player != null and owner_player.is_local:
                build_viewmodel_arms()
        if _arms != null:
                _arms.visible = on
        if _model_root == null:
                return
        if on:
                if _model_root.get_parent() != self and _arms != null:
                        var slot: Node3D = _arms.gun_slot()
                        var holder := slot.get_node_or_null("GunHolder") as Node3D
                        if holder != null:
                                var old := _model_root.get_parent()
                                if old != null:
                                        old.remove_child(_model_root)
                                holder.add_child(_model_root)
                _model_root.visible = true
        else:
                if _model_root.get_parent() != self:
                        var old2 := _model_root.get_parent()
                        if old2 != null:
                                old2.remove_child(_model_root)
                        add_child(_model_root)
                        _model_root.position = Vector3.ZERO
                        _model_root.rotation = Vector3.ZERO
                _model_root.visible = true


func notify_local_fire() -> void:
        if _arms != null:
                _arms.fire()
        _play_muzzle_fx()
        _eject_shell()


func notify_local_reload() -> void:
        if _arms != null:
                _arms.reload()


func notify_local_draw() -> void:
        if _arms != null:
                _arms.draw()
        if owner_player != null and owner_player.is_local:
                SoundPlayer.play_ui("draw", -10.0, randf_range(0.95, 1.05))


## ------------------------------------------------------------------ FX de viewmodel
func _build_muzzle_fx() -> void:
        if weapon_id == "knife":
                return
        # Posicion del fogonazo: en la punta del canion del GLB si existe.
        var mpos := Vector3(0, 0.04, -0.62)
        if _muzzle_tip != null:
                var xf := _accumulated_xform(_model_inst, _muzzle_tip)
                var tip_local: Vector3 = xf.origin * float(MODEL_TUNE.get(weapon_id, {}).get("scale", 1.0))
                tip_local += _model_inst.position
                mpos = (Vector3(tip_local.x, tip_local.y, tip_local.z) - Vector3(0, 0, 0.06))
        # Luz de fogonazo (energia 0 hasta disparar).
        _flash_light = OmniLight3D.new()
        _flash_light.name = "MuzzleLight"
        _flash_light.light_color = Color(1.0, 0.78, 0.42)
        _flash_light.light_energy = 0.0
        _flash_light.omni_range = 7.0
        _flash_light.shadow_enabled = false
        _flash_light.position = mpos
        add_child(_flash_light)
        # Sprite del fogonazo.
        _flash_sprite = MeshInstance3D.new()
        _flash_sprite.name = "MuzzleSprite"
        var qm := QuadMesh.new()
        qm.size = Vector2(0.30, 0.30)
        _flash_sprite.mesh = qm
        var mat := StandardMaterial3D.new()
        var tex := load("res://assets/textures/fx/muzzle_flash.png") as Texture2D
        if tex != null:
                mat.albedo_texture = tex
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
        mat.albedo_color = Color(1, 1, 1, 1)
        _flash_sprite.material_override = mat
        _flash_sprite.position = mpos + Vector3(0, 0, -0.04)
        _flash_sprite.visible = false
        add_child(_flash_sprite)


func _play_muzzle_fx() -> void:
        if _flash_light == null:
                return
        _flash_sprite.visible = true
        _flash_sprite.rotation_degrees.z = randf_range(0.0, 360.0)
        _flash_sprite.scale = Vector3.ONE * randf_range(0.85, 1.2)
        _flash_light.light_energy = 2.6
        var tw := create_tween()
        tw.tween_property(_flash_light, "light_energy", 0.0, 0.07)
        tw.parallel().tween_callback(func() -> void: _flash_sprite.visible = false).set_delay(0.05)


## Casquillo expulsado: modelo GLB real de lata de laton (shell.glb) con
## trayectoria parabolica falsa (tween), ligero y sin coste de fisica.
## Solo el jugador local.
func _eject_shell() -> void:
        if weapon_id == "knife" or owner_player == null:
                return
        var scene := get_tree().current_scene
        if scene == null:
                return
        var shell: Node3D
        var packed: PackedScene = load("res://assets/models/weapons/shell.glb")
        if packed != null:
                shell = packed.instantiate()
        else:
                shell = MeshInstance3D.new()
        scene.add_child(shell)
        var start := global_position + global_transform.basis.x * 0.12
        shell.global_position = start
        var side := global_transform.basis.x * randf_range(0.35, 0.55)
        var up := Vector3.UP * randf_range(0.35, 0.6)
        var end := start + side + Vector3(0, -1.2, 0)
        shell.rotation = Vector3(randf() * 3.0, randf() * 3.0, randf() * 3.0)
        var tw := shell.create_tween()
        tw.set_parallel(true)
        tw.tween_property(shell, "global_position", end, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_property(shell, "rotation", shell.rotation + Vector3(14, 9, 6), 0.55)
        tw.chain().tween_callback(shell.queue_free)
        if owner_player.is_local:
                var timer := get_tree().create_timer(randf_range(0.3, 0.45))
                timer.timeout.connect(func() -> void:
                        if is_instance_valid(shell):
                                SoundPlayer.play_at_3d("shell_drop", shell.global_position, -12.0, 8.0))


func tick(delta: float) -> void:
        cooldown = maxf(0.0, cooldown - delta)
        if reloading:
                reload_left -= delta
                if reload_left <= 0.0:
                        reloading = false
                        _finish_reload()
        if not bool(stats.get("melee", false)):
                spread = maxf(spread - float(stats["spread_recovery"]) * delta, float(stats["spread_base"]))
        if _arms != null and owner_player != null:
                var hs := Vector2(owner_player.velocity.x, owner_player.velocity.z).length()
                _arms.update_locomotion(delta, hs, owner_player.is_on_floor())


func try_fire() -> bool:
        if owner_player == null or stats.is_empty():
                return false
        if not owner_player.alive or reloading or cooldown > 0.0:
                return false
        cooldown = float(stats["fire_rate"])
        if bool(stats["melee"]):
                _melee_attack(false)
                if owner_player.has_method("play_character_action"):
                        owner_player.play_character_action("melee")
                return true
        if mag <= 0:
                if owner_player.is_local:
                        SoundPlayer.play_ui(_mech("dry"), -6.0, randf_range(0.95, 1.05))
                        if owner_player.has_method("_set_zoom"):
                                owner_player._set_zoom(0)
                try_reload()
                return false
        mag -= 1
        spread = minf(spread + float(stats["spread_per_shot"]), float(stats["spread_max"]))
        owner_player.apply_recoil(float(stats["recoil"]))
        if owner_player.is_local:
                # Disparo realista: variante aleatoria + pitch por tiro.
                SoundPlayer.play_shot(weapon_id, null, -4.0)
        if owner_player._is_authority():
                var origin: Vector3 = owner_player.get_eye_pos()
                var base_dir: Vector3 = owner_player.aim_dir()
                # Escopeta: postas multiples con dispersion por postas.
                var pellets := maxi(1, int(stats.get("pellets", 1)))
                for p in pellets:
                        var dir: Vector3 = base_dir if pellets == 1 \
                                        else _apply_spread(base_dir, 2.2)
                        _spawn_bullet(origin, dir, false)
                owner_player.rpc("rpc_fire_fx", origin, base_dir, weapon_id)
        if owner_player.has_method("play_character_action"):
                owner_player.play_character_action("shoot")
        if owner_player.is_local:
                notify_local_fire()
        _kick()
        return true


## Cuchillo: click derecho = punalada fuerte (lenta, animacion marcada, mas
## dano: 65 de frente y 100 por la espalda).
func try_fire_secondary() -> bool:
        if owner_player == null or stats.is_empty():
                return false
        if not bool(stats.get("melee", false)):
                return false
        if not owner_player.alive or reloading or cooldown > 0.0:
                return false
        cooldown = KNIFE_HEAVY_RATE
        _melee_attack(true)
        if owner_player.has_method("play_character_action"):
                owner_player.play_character_action("melee")
        return true


func try_reload() -> void:
        if reloading or bool(stats.get("melee", false)):
                return
        if mag >= int(stats["mag"]) or reserve <= 0:
                return
        if owner_player == null or not owner_player.alive:
                return
        reloading = true
        reload_left = float(stats["reload_time"])
        _start_reload_anim()


func reset_ammo() -> void:
        mag = int(stats["mag"])
        reserve = int(stats["reserve"])
        reloading = false
        cooldown = 0.0
        spread = float(stats["spread_base"])
        _kill_reload_tweens()
        transform = _base_transform
        var mag_node := get_node_or_null("Mag")
        if mag_node != null:
                mag_node.position = _base_mag_pos
        _set_mag_visible(true)


func _kill_reload_tweens() -> void:
        if _reload_tween != null and _reload_tween.is_valid():
                _reload_tween.kill()
                _reload_tween = null
        if _mag_tween != null and _mag_tween.is_valid():
                _mag_tween.kill()
                _mag_tween = null


## Desactiva sombras en las mallas del viewmodel (jugador local).
func set_viewmodel_shadows(off: bool) -> void:
        var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if off else \
                        GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        for c in get_children():
                if c is MeshInstance3D:
                        (c as MeshInstance3D).cast_shadow = mode
        if _model_root != null:
                for c in _find_meshes(_model_root):
                        (c as MeshInstance3D).cast_shadow = mode


## ------------------------------------------------------------------ interna
## Clave de sonido mecanico REAL del arma (MECH_SOUNDS).
func _mech(kind: String) -> String:
        var mech: Dictionary = MECH_SOUNDS.get(weapon_id, {})
        return str(mech.get(kind, ""))


## Recarga realista por etapas: 1) saca el cargador (sonido mag_out) y lo
## instancia como RigidBody3D que cae al piso (se borra a los pocos segundos);
## 2) coloca el cargador nuevo (mag_in, la malla Magazine vuelve a verse);
## 3) corredera/cerrojo (bolt). Con brazos FPS la animacion ReloadMag del rig
## lleva el movimiento; sin brazos se anima proceduralmente el pivot.
func _start_reload_anim() -> void:
        var t := maxf(float(stats["reload_time"]), 0.6)
        if owner_player != null and owner_player.is_local:
                SoundPlayer.play_ui(_mech("mag_out"), -6.0, randf_range(0.95, 1.05))
                # Etapa 1: el cargador vacio sale del arma y cae al piso.
                var t_drop := get_tree().create_timer(maxf(t * 0.12, 0.12))
                t_drop.timeout.connect(func() -> void:
                        if reloading:
                                _drop_magazine_prop())
                # Etapa 2: cargador nuevo entra.
                var t_out := get_tree().create_timer(t * 0.55)
                t_out.timeout.connect(func() -> void:
                        if reloading:
                                SoundPlayer.play_ui(_mech("mag_in"), -5.0, randf_range(0.95, 1.05))
                                _set_mag_visible(true))
                # Etapa 3: cerrojo / corredera.
                var t_bolt := get_tree().create_timer(t * 0.82)
                t_bolt.timeout.connect(func() -> void:
                        if reloading:
                                SoundPlayer.play_ui(_mech("bolt"), -7.0, randf_range(0.95, 1.05)))
                # La malla del cargador se oculta mientras se cambia.
                _set_mag_visible(false)
        if owner_player != null and owner_player.is_local:
                notify_local_reload()
        if owner_player != null and owner_player.has_method("play_character_action"):
                owner_player.play_character_action("reload")
        if owner_player != null and not owner_player.is_local:
                return  # tercera persona: la animacion la lleva el personaje
        if has_arms:
                return  # la recarga visual la llevan los brazos (ReloadMag)
        _kill_reload_tweens()
        _reload_tween = create_tween()
        _reload_tween.tween_property(self, "rotation_degrees:x", 26.0, t * 0.22) \
                        .set_trans(Tween.TRANS_SINE)
        _reload_tween.parallel().tween_property(self, "position:y",
                        _base_transform.origin.y - 0.06, t * 0.22)
        _reload_tween.tween_property(self, "rotation_degrees:x", 26.0, t * 0.48)
        _reload_tween.tween_property(self, "rotation_degrees:x", 0.0, t * 0.3) \
                        .set_trans(Tween.TRANS_SINE)
        _reload_tween.parallel().tween_property(self, "position:y",
                        _base_transform.origin.y, t * 0.3)
        var mag_node := get_node_or_null("Mag")
        if mag_node != null:
                var base_y := _base_mag_pos.y
                _mag_tween = create_tween()
                _mag_tween.tween_property(mag_node, "position:y", base_y - 0.16, t * 0.3)
                _mag_tween.tween_property(mag_node, "position:y", base_y, t * 0.35)


## Muestra/oculta la malla del cargador insertado del GLB (Magazine).
func _set_mag_visible(v: bool) -> void:
        if _mag_node != null and is_instance_valid(_mag_node):
                (_mag_node as Node3D).visible = v


## Instancia el cargador vacio que cae al piso: usa la malla real del
## Magazine del GLB; si el modelo no tiene cargador separado, usa la caja de
## municiones como prop liviano. RigidBody3D con fisica simple, se borra solo.
func _drop_magazine_prop() -> void:
        if owner_player == null or weapon_id == "knife":
                return
        var scene := get_tree().current_scene
        if scene == null:
                return
        var body := RigidBody3D.new()
        body.name = "DroppedMagazine"
        body.mass = 0.25
        body.collision_layer = 8
        body.collision_mask = 1
        body.linear_damp = 0.2
        body.angular_damp = 1.2
        var pm := PhysicsMaterial.new()
        pm.friction = 0.8
        pm.bounce = 0.15
        body.physics_material_override = pm
        var mesh_inst: MeshInstance3D = null
        if _mag_node != null and is_instance_valid(_mag_node):
                mesh_inst = _extract_mag_mesh(_mag_node)
        if mesh_inst == null:
                # Fallback: prop real de caja de municiones escalado a cargador.
                if not ResourceLoader.exists("res://assets/models/props/real/ammo_box.glb"):
                        return
                var packed: PackedScene = load("res://assets/models/props/real/ammo_box.glb")
                if packed == null:
                        return
                mesh_inst = packed.instantiate() as MeshInstance3D
                if mesh_inst == null:
                        var holder := packed.instantiate() as Node3D
                        if holder == null:
                                return
                        for c in holder.get_children():
                                if c is MeshInstance3D:
                                        mesh_inst = c
                                        break
                        mesh_inst.position = Vector3.ZERO
                mesh_inst.scale = Vector3.ONE * 0.18
        body.add_child(mesh_inst)
        var cs := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = Vector3(0.07, 0.20, 0.06)
        cs.shape = shape
        cs.position = Vector3(0, 0.06, 0)
        body.add_child(cs)
        scene.add_child(body)
        # Posicion: donde esta la malla del cargador ahora mismo (puede venir
        # de la mano del viewmodel o del modelo 3P).
        if _mag_node != null and is_instance_valid(_mag_node):
                body.global_transform = (_mag_node as Node3D).global_transform
        else:
                body.global_position = global_position + global_transform.basis.y * -0.1
        # Impulso de extraccion: cae hacia abajo y un poco al frente con giro.
        var fwd := -global_transform.basis.z
        body.linear_velocity = fwd * randf_range(0.4, 0.9) + Vector3(0, -0.6, 0)
        body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))
        # Autolimpieza a los pocos segundos (fisica liviana).
        var timer := get_tree().create_timer(4.0)
        timer.timeout.connect(func() -> void:
                if is_instance_valid(body):
                        body.queue_free())


## Duplica la malla del cargador (Magazine/MagazineGeometry) para el prop
## que cae, conservando su transform local interno.
func _extract_mag_mesh(mag_root: Node3D) -> MeshInstance3D:
        var stack: Array = [mag_root]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                if n is MeshInstance3D:
                        var mi := MeshInstance3D.new()
                        mi.name = "MagMesh"
                        mi.mesh = (n as MeshInstance3D).mesh
                        mi.transform = (n as MeshInstance3D).transform
                        mi.scale = (n as MeshInstance3D).scale
                        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
                        var mat: Material = (n as MeshInstance3D).get_active_material(0)
                        if mat == null and mi.mesh != null:
                                mat = mi.mesh.surface_get_material(0)
                        if mat != null:
                                mi.material_override = mat
                        return mi
                for c in n.get_children():
                        stack.append(c)
        return null


func _finish_reload() -> void:
        var need := int(stats["mag"]) - mag
        var take := mini(need, reserve)
        mag += take
        reserve -= take
        _kill_reload_tweens()
        transform = _base_transform
        var mag_node := get_node_or_null("Mag")
        if mag_node != null:
                mag_node.position = _base_mag_pos
        _set_mag_visible(true)
        if owner_player != null and owner_player.is_local:
                GameEvents.local_weapon_changed.emit(weapon_id, mag, reserve)
                SoundPlayer.play_ui(_mech("bolt"), -10.0)


func _effective_spread() -> float:
        var s := spread
        if owner_player != null:
                var hs := Vector2(owner_player.velocity.x, owner_player.velocity.z).length()
                s += clampf(hs * 0.35, 0.0, 1.6)
                if not owner_player.is_on_floor():
                        s += 2.0
                if owner_player.in_crouch and owner_player.is_on_floor():
                        s *= 0.6
        return s


func _apply_spread(dir: Vector3, extra_deg: float = 0.0) -> Vector3:
        var deg := _effective_spread() + extra_deg
        if deg <= 0.01:
                return dir.normalized()
        var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
        var right := dir.cross(up).normalized()
        var upv := right.cross(dir).normalized()
        var ang := deg_to_rad(randf_range(0.0, deg))
        var phi := randf() * TAU
        return (dir + right * (sin(phi) * tan(ang)) + upv * (cos(phi) * tan(ang))).normalized()


func _spawn_bullet(origin: Vector3, dir: Vector3, visual_only: bool) -> void:
        var scene := get_tree().current_scene
        if scene == null:
                return
        var b: Node3D = BULLET_SCENE.instantiate()
        b.visual_only = visual_only
        b.velocity = dir * float(stats["bullet_speed"])
        b.drop_factor = float(stats["bullet_drop"])
        b.remaining_range = float(stats["range"])
        b.weapon_id = weapon_id
        b.damage = float(stats["damage"])
        b.shooter = owner_player
        if owner_player != null and owner_player.has_method("get_exclude_rids"):
                b.shooter_rids = owner_player.get_exclude_rids()
        scene.add_child(b)
        b.global_position = origin + dir * 0.5


## Ataque de cuchillo. heavy=false: tajo rapido (35). heavy=true: punalada
## fuerte y lenta (65 de frente, 100 por la espalda segun el angulo del
## objetivo). El dano se envia como override al servidor.
func _melee_attack(heavy: bool) -> void:
        if owner_player == null:
                return
        # Tajo/punalada: whoosh del cuchillo (siempre) + animacion del viewmodel.
        if owner_player.is_local:
                var swipe_pitch := 0.85 if heavy else randf_range(0.95, 1.1)
                SoundPlayer.play_ui("knife_swipe", -5.0 if heavy else -6.0, swipe_pitch)
                if has_arms:
                        notify_local_fire()
                        if heavy and _arms != null:
                                _arms.pump_animation("ReloadTop")
        owner_player.rpc("rpc_fire_fx", owner_player.get_eye_pos(), owner_player.aim_dir(), "knife")
        if owner_player.is_local:
                var tw := create_tween()
                var reach := -36.0 if heavy else -28.0
                var back_t := 0.26 if heavy else 0.16
                tw.tween_property(self, "rotation_degrees:x", reach, 0.09 if heavy else 0.08)
                tw.tween_property(self, "rotation_degrees:x", 0.0, back_t)
        if not owner_player._is_authority():
                return
        var space: PhysicsDirectSpaceState3D = owner_player.get_world_3d().direct_space_state
        var origin: Vector3 = owner_player.get_eye_pos()
        var to: Vector3 = origin + owner_player.aim_dir() * float(stats["range"])
        var res := Utils.world_ray(space, origin, to, owner_player.get_exclude_rids(), true)
        if not bool(res["hit"]):
                return
        if owner_player.is_local:
                SoundPlayer.play_ui("knife_stab", -7.0 if heavy else -8.0)
        var col: Object = res["collider"]
        if col is Area3D and (col as Area3D).has_meta("zone"):
                var victim: Node = (col as Area3D).get_meta("owner_player")
                if victim != null and victim != owner_player and victim.alive:
                        # Backstab: el objetivo mira en la misma direccion que
                        # el atacante (le damos la espalda).
                        var backstab := false
                        if victim.has_method("aim_dir") and is_instance_valid(victim):
                                backstab = victim.aim_dir().dot(owner_player.aim_dir()) > BACKSTAB_DOT
                        var dmg := KNIFE_HEAVY_DAMAGE if heavy else KNIFE_LIGHT_DAMAGE
                        if backstab:
                                dmg = KNIFE_BACKSTAB_DAMAGE
                        var mm: Node = GameEvents.match_manager
                        if mm != null:
                                mm.request_damage(victim.net_id, str((col as Area3D).get_meta("zone")),
                                                "knife", res["pos"], owner_player.net_id, dmg)


func _kick() -> void:
        if owner_player == null or not owner_player.is_local:
                return
        var base_z := position.z
        var tw := create_tween()
        tw.tween_property(self, "position:z", base_z + 0.06, 0.03)
        tw.tween_property(self, "position:z", base_z, 0.09)

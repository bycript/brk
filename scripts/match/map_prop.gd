## MapProp: coloca un modelo GLB real (props del mapa) con colision estatica
## generada desde su AABB. Regla del proyecto: cero primitivas para props,
## todo prop del mapa es un modelo .glb (Magdump MIT / Kenney CC0 / Jeh3no MIT).
## Uso en un .tscn:
##   [node name="Crate1" type="Node3D" parent="Props"]
##   script = ExtResource("prop_spawner")
##   glb_path = "res://assets/models/props/real/old_military_crate.glb"
class_name MapProp
extends Node3D

@export_file("*.glb") var glb_path := ""
@export var prop_scale := 1.0
@export var yaw_deg := 0.0
@export var with_collision := true
## Parte fisica para sonidos de granada (metal/wood/concrete en el nombre).
@export var surface_hint := ""


func _ready() -> void:
        if glb_path == "" or not ResourceLoader.exists(glb_path):
                push_warning("MapProp sin glb_path valido: " + str(name))
                return
        var packed: PackedScene = load(glb_path)
        if packed == null:
                return
        var inst: Node3D = packed.instantiate()
        add_child(inst)
        rotation_degrees.y = yaw_deg
        # Normalizar: base del modelo en y=0, centrado en el origen del nodo.
        var aabb := _aabb_of(inst)
        inst.position = Vector3(-aabb.get_center().x, -aabb.position.y,
                        -aabb.get_center().z) * prop_scale
        inst.scale = Vector3.ONE * prop_scale
        if with_collision:
                var body := StaticBody3D.new()
                body.collision_layer = 1
                body.collision_mask = 0
                if surface_hint != "":
                        body.name = surface_hint
                var cs := CollisionShape3D.new()
                var shape := BoxShape3D.new()
                shape.size = Vector3(maxf(aabb.size.x, 0.1), maxf(aabb.size.y, 0.1),
                                maxf(aabb.size.z, 0.1)) * prop_scale
                cs.shape = shape
                cs.position = Vector3(0, shape.size.y * 0.5, 0)
                body.add_child(cs)
                add_child(body)


func _aabb_of(root: Node3D) -> AABB:
        var total := AABB(Vector3.ZERO, Vector3.ZERO)
        var first := true
        var stack: Array = [[root, Transform3D.IDENTITY]]
        while not stack.is_empty():
                var entry: Array = stack.pop_back()
                var n: Node = entry[0]
                var xf: Transform3D = entry[1]
                if n is Node3D and n != root:
                        xf = xf * (n as Node3D).transform
                if n is MeshInstance3D:
                        var ab: AABB = xf * (n as MeshInstance3D).get_aabb()
                        total = ab if first else total.merge(ab)
                        first = false
                for c in n.get_children():
                        stack.append([c, xf])
        if first:
                total = AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 0.6, 0.6))
        return total

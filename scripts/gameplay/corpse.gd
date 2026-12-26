## Corpse: cadaver visible del personaje al morir. Usa el mismo CharacterModel
## (GLB riggeado) y reproduce la animacion "die" congelandose al final. Sin
## colision para no trabar el paso. En modo bomba permanece hasta el reinicio
## de ronda (grupo "corpses"); en deathmatch se limpia solo tras un tiempo.
extends Node3D

const CHARACTER_MODEL := preload("res://scripts/gameplay/character_model.gd")
const DM_LIFETIME := 15.0

var auto_free := false


func _ready() -> void:
        add_to_group("corpses")


func setup_look(character_id: String, skin_id: String, team: int, backpack_id: String) -> void:
        var m: Node = CHARACTER_MODEL.new()
        add_child(m)
        m.build(character_id, skin_id, team, backpack_id)
        m.play_death()


func _process(delta: float) -> void:
        if not auto_free:
                return
        set_meta("brk_age", float(get_meta("brk_age", 0.0)) + delta)
        if float(get_meta("brk_age", 0.0)) >= DM_LIFETIME:
                auto_free = false
                queue_free()

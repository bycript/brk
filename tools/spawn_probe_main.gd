extends Node
## Sonda de spawns (corre con autoloads): godot --headless --path . res://tools/spawn_probe_main.tscn

func _ready() -> void:
	await get_tree().process_frame
	var maps := ["res://scenes/maps/de_oasis.tscn", "res://scenes/maps/dm_sandstorm.tscn"]
	for m in maps:
		if not ResourceLoader.exists(m):
			print("NO_EXISTE ", m)
			continue
		var ps: PackedScene = load(m)
		var map := ps.instantiate()
		add_child(map)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
		print("== ", m.get_file())
		for pair in [["CT", map.get_tree().get_nodes_in_group("spawn_ct")],
				["T", map.get_tree().get_nodes_in_group("spawn_t")]]:
			var arr: Array = pair[1]
			for i in arr.size():
				var p: Vector3 = (arr[i] as Node3D).global_position
				var params := PhysicsShapeQueryParameters3D.new()
				var cap := CapsuleShape3D.new()
				cap.radius = 0.35
				cap.height = 1.75
				params.shape = cap
				params.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
				params.collision_mask = 1
				var hits: Array = space.intersect_shape(params, 6)
				var names := []
				for h in hits:
					if h.collider is Node:
						names.append((h.collider as Node).name)
				var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p + Vector3(0, -3, 0), 1)
				var floor_hit: Dictionary = space.intersect_ray(rq)
				var floor_y: float = 999.0
				if floor_hit.has("position"):
					floor_y = (floor_hit["position"] as Vector3).y
				print("  spawn_%s[%d] pos=%s blocked=%s colliders=%s floorY=%.2f markerY=%.2f" % [
					pair[0], i, str(p.round()), hits.size() > 0, str(names), floor_y, p.y])
		await get_tree().process_frame
		await get_tree().process_frame
		var links: int = 0
		if map.nav_links != null:
			for k in map.nav_links:
				links += (map.nav_links[k] as Array).size()
		print("  nav_links_total=", links, " waypoints=", map.waypoints.size(), " sites=", str(map.site_centers.keys()))
		map.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)

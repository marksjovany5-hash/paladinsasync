extends SceneTree

const Castles = preload("res://game/fortifications.gd")
const Rules = preload("res://game/ring_match.gd")

func _initialize():
	var kit := Castles.new()
	var seen := {}
	for race in Rules.FACTIONS.size():
		for model in [kit.walls(race),kit.guards(race),kit.doors(race)]:
			assert(not seen.has(model.mesh) and model.get_child_count()==1)
			seen[model.mesh] = true
			model.free()
		for level in range(1,Rules.MAX_CASTLE+1):
			var keep := kit.castle(race,0,level)
			var same := kit.castle(race,0,level)
			var rival := kit.castle(race,7,level)
			assert(keep.mesh == same.mesh and keep.mesh != rival.mesh)
			assert(not seen.has(keep.mesh))
			seen[keep.mesh] = true
			var box := keep.get_aabb()
			assert(box.size.y > 100 and box.size.x < 190 and box.size.z < 160)
			assert(keep.get_child_count() == 1)
			for node in [keep,same,rival]:
				node.free()
	print("OK: distinct walls, gates, guards and castle meshes for all factions and levels, owner colours and cached outlines")
	quit()

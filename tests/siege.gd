extends SceneTree

const Layout = preload("res://game/sprite_layout.gd")

func _initialize():
	check.call_deferred()

func check():
	var main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.handle("race",1)
	var g = main.game
	var field = main.field
	await process_frame
	var earth = field.valley.provinces.get_child(0).mesh
	var first_door = field.panels[0].mesh
	var rival_door = field.panels[1].mesh
	assert(first_door==rival_door and field.valley.provinces.get_child(1).mesh==earth)
	assert(g.use_snapshot({"id":"visitor","race":2,"round":1,"castle":1,"board":{}}))
	main.refresh()
	await process_frame
	assert(field.panels[0].mesh==first_door and field.panels[1].mesh!=rival_door)
	assert(field.valley.provinces.get_child(1).mesh!=earth)
	var changed = field.panels[1].mesh
	main.refresh()
	assert(field.panels[1].mesh==changed)
	for key in g.CARDS:
		if g.CARDS[key].kind == g.Kind.BARRACKS:
			assert(key in Layout.KEYS)
	for tier in range(1,4):
		for key in Layout.KEYS:
			var sprite = field.fighters.soldier(key,0,tier)
			assert(sprite.texture.get_size() == Vector2(Layout.CELL)*Vector2(24,Layout.KEYS.size()))
			for action in 3:
				for i in 8:
					sprite.pose(action,i/8.0,false)
					assert(sprite.frame_coords==Vector2i(8*action+i,Layout.KEYS.find(key)))
			sprite.free()
	g.alive = [0,3,7]
	g.circuit.rebuild(g.alive)
	for board in g.boards:
		board.clear()
	g.boards[0][5] = g.building("axes")
	main.handle("battle",-1)
	assert(field.focus == field.SPLIT and field.targets == [0,3])
	assert(field.valley.count==3 and field.panels.size()==3 and field.panels[0].mesh==first_door)
	assert(field.lenses[0].get_world_3d() == field.lenses[1].get_world_3d())
	g.shots = g.shots.filter(func(s): return s.slot == -2)
	var gate: Vector3 = field.lenses[0].position
	var other: Vector3 = field.lenses[1].position
	var actions := {}
	for i in 900:
		main._process(main.TICK)
		if i == 150:
			main.handle("view",-1)
			assert(field.focus == -1 and not root.disable_3d)
			main.handle("split",-1)
		var actor = field.units[0]
		if actor.visible:
			actions[actor.frame_coords.x/8] = true
		if g.phase == g.Phase.RESULT:
			break
	assert(actions.size()==3 and g.phase==g.Phase.RESULT)
	assert(field.lenses[0].position.is_equal_approx(gate))
	assert(field.lenses[1].position.distance_to(other)>450)
	main.handle("play",-1)
	assert(field.focus == 0 and not root.disable_3d)
	print("OK: all fighter sheets, independent gate cameras, restored view, breach and death")
	quit()

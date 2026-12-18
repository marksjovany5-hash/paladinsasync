extends "res://game/field.gd"

const Castles = preload("res://game/fortifications.gd")
const Ground = preload("res://game/ring_land.gd")
const Circuit = preload("res://game/circuit.gd")
var castles := Castles.new()
var layout: Circuit
var focus := -1
var panels := {}
var flames := []
var debris_wave := -1
var debris_epoch := 0
var debris := Node3D.new()
var clock := 0.0
var setup_key := []
var static_layer := Node3D.new()
var death_marks := {}
const SPLIT := -2
var views: Array[SubViewport] = []
var lenses: Array[Camera3D] = []
var targets := []
var tracking := []

func _ready():
	valley.paths.free()
	valley.free()
	valley = Ground.new()
	super()
	add_child(static_layer)
	add_child(debris)
	camera.far = 11000
	for i in 2:
		var screen := SubViewport.new()
		screen.size = Vector2i(800,900)
		screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
		screen.msaa_3d = Viewport.MSAA_2X
		add_child(screen)
		views.append(screen)
		var lens := Camera3D.new()
		lens.projection = Camera3D.PROJECTION_ORTHOGONAL
		lens.far = 5000
		lens.size = 500
		screen.add_child(lens)
		lenses.append(lens)
	for kit in [models,castles]:
		kit.paint.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		kit.ink.albedo_color = Color("261d32")
	for child in get_children():
		if child is DirectionalLight3D:
			child.directional_shadow_max_distance = 8700
			child.light_energy = 0.31

func slot_center(side: int, slot: int) -> Vector3:
	return layout.slot(side,slot)

func slot_point(side: int, slot: int) -> Vector2:
	return camera.unproject_position(layout.slot(side,slot))

func castle_point(side: int) -> Vector2:
	return camera.unproject_position(layout.local(side,0,0))

func gate_point(side: int) -> Vector2:
	return camera.unproject_position(layout.local(side,-Circuit.WALL,0))

func actor_size() -> float:
	return clampf(layout.radius/875.0,1.04,2.1) if focus == -1 else 1.0

func split(game):
	var home: int = 0 if 0 in game.alive else game.alive[0]
	targets = [home,layout.following(home)]
	tracking = [-Circuit.WALL-57,-Circuit.WALL-57]
	focus = SPLIT
	get_viewport().disable_3d = true
	for screen in views:
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for actor in units:
		actor.scale = actor.get_meta("size")
	track_sieges(game)

func track_sieges(game):
	for i in 2:
		var id: int = targets[i]
		# After a breach keep the furthest advance in frame, even if the leader dies.
		if game.gates[id].hp == 0:
			for u in game.troops:
				if u.target == id:
					var x: float = -Circuit.WALL+u.distance-layout.gate_distance
					tracking[i] = maxf(tracking[i],minf(-103,x-33))
		var rot: Basis = layout.bases[id].basis*Basis(Vector3.UP,-0.57)*Basis(Vector3.RIGHT,-0.84)
		var center := layout.local(id,tracking[i],0,25)
		lenses[i].global_transform = Transform3D(rot,center+rot.z*2080)

func view(side: int):
	get_viewport().disable_3d = false
	for screen in views:
		screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	focus = side
	var angle := 0.91 if side < 0 else 0.78
	var base := Transform3D.IDENTITY if side < 0 else layout.bases[side] as Transform3D
	var rot := base.basis*Basis(Vector3.RIGHT,-angle)
	camera.size = maxf(1790,layout.radius*2.37+300) if side < 0 else 826.0
	camera.global_transform = Transform3D(rot,base.origin+rot.z*(6000 if side < 0 else 2080))
	for actor in units:
		actor.scale = actor.get_meta("size") * actor_size()

func clear_layer(layer: Node3D):
	for node in layer.get_children():
		node.queue_free()

func arrange(game, _preparing: bool):
	layout = game.circuit
	clear_layer(projectiles)
	clear_layer(buildings)
	clear_units()
	var key := [layout.order,game.races]
	if setup_key != key:
		setup_key = key.duplicate(true)
		valley.build(layout,game.races)
		clear_layer(static_layer)
		panels.clear()
		for side in layout.order:
			fortify(side,game.races[side])
	if debris_wave != game.wave:
		debris_wave = game.wave
		debris_epoch += 1
		clear_layer(debris)
	flames.clear()
	death_marks.clear()
	for side in layout.order:
		var base = layout.bases[side]
		var castle := castles.castle(game.races[side],side,game.levels[side])
		buildings.add_child(castle)
		castle.transform = base
		castle.rotate_object_local(Vector3.UP,-0.17)
		castle.scale *= 1.06
		panels[side].visible = game.gates[side].hp > 0
		if not panels[side].visible:
			rubble(side)
		if game.hp[side] <= game.max_hp(side)*0.5:
			burn(layout.local(side,-40,15,60))
			death_marks[side] = true
		for slot in game.boards[side]:
			var item = game.boards[side][slot]
			var mesh := models.landmark(item.id,side)
			buildings.add_child(mesh)
			mesh.transform = base
			mesh.position = layout.slot(side,slot)
			mesh.rotate_object_local(Vector3.UP,-0.36)
			mesh.scale *= 0.87+0.036*(item.level-1)
			if item.level > 1:
				rank_trim(mesh,item.level,Rules.defense(slot))
	view(focus if focus in layout.order else -1)

func solid(parent: Node3D, source: Node3D, outline := 1.3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = models.combine(source)
	parent.add_child(mesh)
	var ink := MeshInstance3D.new()
	ink.mesh = mesh.mesh.create_outline(outline)
	ink.material_override = models.ink
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.add_child(ink)
	return mesh

func rank_trim(mesh: Node3D, tier: int, tower: bool):
	var n := Node3D.new()
	var metal: Color = [Models.SLATE,Models.STONE,Color("c3dfec"),Models.BRASS,Color("ffa134"),Color("72faff")][tier]
	models.round_part(n,0,5,0,77,9,metal,0.9)
	for i in tier:
		var a := TAU*i/tier
		models.round_part(n,32*cos(a),14,32*sin(a),9,27,metal,0.1,5)
	if tower and tier >= 3:
		for s in [-1,1]:
			models.block(n,s*24,34,-16,5,68+5*tier,5,metal)
			models.block(n,s*29,58,-16,12,19,4,metal)
			if tier >= 4:
				models.round_part(n,s*24,84,-16,12,32,metal,0,5)
		if tier == 5:
			models.round_part(n,0,108,0,16,19,metal,0,5)
	solid(mesh,n,0.8)

func fortify(side: int, race: int):
	for mesh in [castles.walls(race),castles.standards(side),castles.guards(race)]:
		static_layer.add_child(mesh)
		mesh.transform = layout.bases[side]
	var gate := castles.doors(race)
	static_layer.add_child(gate)
	gate.transform = layout.bases[side]
	gate.position = layout.local(side,-Circuit.WALL,0)
	panels[side] = gate

func rubble(side: int):
	var n := Node3D.new()
	for j in 8:
		models.block(n,sin(j*5)*23,3,j*8-29,22,7,6,Models.TIMBER).rotation.y = j*1.3
	var bits := solid(buildings,n,0.8)
	bits.transform = layout.bases[side]
	bits.position = layout.local(side,-Circuit.WALL,0)
	burn(layout.local(side,-Circuit.WALL,29,6))

func burn(at: Vector3):
	for j in 8:
		var tint: Color = [Color("ef4317"),Color("ff9117"),Color("fff578"),Color("4f434c")][j%4]
		var p := projectiles.part(buildings,"orb",tint,Vector3.ONE*12)
		flames.append([p,at,j])

func _process(delta):
	clock += delta
	for f in flames:
		var t := fmod(clock*(0.95 if f[2]%4 == 3 else 1.86)+0.233*f[2],1.0)
		var smoke: bool = f[2]%4 == 3
		f[0].position = f[1]+Vector3(cos(f[2]*7)*12+t*14,t*(97 if smoke else 48),sin(f[2]*4)*10)
		f[0].scale = (Vector3.ONE*(12+18*t) if smoke else Vector3(22,38,22))*(1.0-t*t)

func burst(at: Vector3, bone: bool, rise := false, epoch := -1):
	if epoch != -1 and debris_epoch != epoch:
		return
	var color := Color("73ffbe") if rise else (Color("eee3bd") if bone else Color("af1128"))
	for i in 9:
		var drop := projectiles.part(debris,"rod" if bone else "orb",color,Vector3(5,12 if bone else 6,5),at)
		var v := Vector3(sin(i*7.7)*55,50+i*7,cos(i*7.7)*50)
		var tween := drop.create_tween()
		tween.tween_method(func(t: float):
			drop.position = at+v*t+Vector3.DOWN*165*t*t
			drop.rotation.z = t*i
		,0.0,0.65,0.45)
		tween.tween_callback(drop.queue_free)
	if not bone and not rise:
		for i in 5:
			var p := Vector3(at.x+cos(i*5)*i*4,0.65,at.z+sin(i*5)*i*4)
			projectiles.part(debris,"rod",Color("861629"),Vector3(23-i*3,0.7,15-i*2),p)

func show_event(event,game,speed: int):
	if event.has("shot"):
		var shot = event.shot
		var fx: String = {"volcano":"brazier","crystal":"arcane","scatter":"repeater","kiln":"totem",
			"shroud":"arcane","grave":"arcane","lich":"arcane"}.get(shot.key,shot.key)
		var muzzle: Vector3 = shot.position+Vector3.UP*72
		if shot.slot == -1:
			muzzle = shot.position+layout.bases[shot.side].basis*Vector3(-37,67,0)
		elif shot.slot == -2:
			muzzle = layout.local(shot.side,-52,0,107)
		if not event.has("splash"):
			projectiles.launch(fx,event.get("origin",muzzle),event.end,shot.flight/speed,shot.fire>0,event.get("blast_radius",0))
		if event.dead:
			debris.create_tween().tween_callback(burst.bind(event.end,event.bone,false,debris_epoch)).set_delay(shot.flight/speed)
	elif event.has("rise"):
		burst(event.at+Vector3.UP*10,true,true)
	else:
		var side = event.side
		if event.broken:
			var origin := layout.local(side,-Circuit.WALL,0,22)
			for j in 8:
				var splinter := projectiles.part(debris,"rod",Models.WOOD,Vector3(9,36,8),origin)
				var tween := splinter.create_tween()
				var offset := layout.bases[side].basis*Vector3(sin(j*7)*48,52+j*3,cos(j*4)*39) as Vector3
				tween.tween_property(splinter,"position",origin+offset,0.22)
				tween.parallel().tween_property(splinter,"rotation",Vector3(2,j,3),0.22)
				tween.tween_property(splinter,"position",origin+offset*1.5-Vector3.UP*137,0.3)
				tween.tween_callback(splinter.queue_free)
			panels[side].hide()
			rubble(side)
		if not death_marks.has(side) and game.hp[side] <= game.max_hp(side)*0.5:
			death_marks[side] = true
			burn(layout.local(side,-40,15,60))
		if game.hp[side] == 0:
			burn(layout.local(side,33,-6,93))

func animate(game):
	if focus == SPLIT:
		track_sieges(game)
	if wave != game.wave:
		clear_units()
		wave = game.wave
		for unit in game.troops:
			var actor := fighters.soldier(unit.id,unit.side,unit.level)
			actor.set_meta("size",actor.scale*1.1)
			actor.scale *= actor_size()*1.1
			pieces.add_child(actor)
			units.append(actor)
	for i in units.size():
		var actor = units[i]
		var u = game.troops[i]
		actor.visible = game.time >= u.start and not (u.halted and u.distance == 0) and (u.hp > 0 or game.time < u.vanish)
		if not actor.visible:
			continue
		actor.position = game.unit_position(u)+Vector3.UP*2
		var dir: Vector3 = layout.lane(u.side,u.distance+1)-layout.lane(u.side,u.distance)
		var left: bool = focus != SPLIT and dir.dot(camera.global_basis.x)<0
		if u.hp <= 0 and game.time >= u.death_at:
			actor.pose(SpriteLayout.FALL,(game.time-u.death_at)/game.FALL_TIME,left)
		elif u.halted:
			actor.pose(SpriteLayout.RUN,0,left)
		elif u.swing >= 0:
			actor.pose(SpriteLayout.ATTACK,fposmod(game.time-u.swing,game.SWING)/game.SWING,left)
		else:
			actor.pose(SpriteLayout.RUN,fposmod(u.distance/95.0,1.0),left)

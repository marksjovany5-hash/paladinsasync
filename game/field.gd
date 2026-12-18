extends Node3D

const SpriteLayout = preload("res://game/sprite_layout.gd")
const Models = preload("res://game/models.gd")
const Valley = preload("res://game/valley.gd")
const Rules = preload("res://game/match.gd")
const AttackFX = preload("res://game/attack_fx.gd")
const ANGLE = 0.84
var models := Models.new()
var fighters := preload("res://game/fighters.gd").new()
var camera := Camera3D.new()
var valley := Valley.new()
var buildings := Node3D.new()
var pieces := Node3D.new()
var projectiles := AttackFX.new()
var units := []
var wave := -1

func slot_center(side: int, slot: int) -> Vector3:
	return Rules.slot_position(side,slot)

func slot_point(side: int, slot: int) -> Vector2:
	return camera.unproject_position(Rules.slot_position(side,slot))

func castle_point(side: int) -> Vector2:
	return camera.unproject_position(Vector3(0,0,Valley.ROAD_Z if side == 0 else -Valley.ROAD_Z))

func _ready():
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 900
	camera.far = 4000
	camera.position = Vector3(0, sin(ANGLE), cos(ANGLE)) * 2000
	camera.rotation.x = -ANGLE
	add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, 37, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3200
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_color = Color("fff1dd")
	sun.light_energy = 0.4
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("cddaff")
	env.environment.ambient_light_energy = 0.47
	add_child(env)
	add_child(valley)
	add_child(projectiles)
	add_child(buildings)
	add_child(pieces)

func arrange(game, preparing: bool):
	var pitch := 0.68 if preparing else ANGLE
	camera.size = 978 if preparing else 900
	camera.rotation.x = -pitch
	camera.position = Vector3(0,sin(pitch),cos(pitch))*2000
	if preparing:
		camera.position.z -= 17.0/sin(pitch)
	for old in projectiles.get_children():
		old.queue_free()
	for old in buildings.get_children():
		old.queue_free()
	var centers := []
	for side in 2:
		var castle := models.landmark("keep",side,game.castle if side == 0 else game.opponent.get("castle",1))
		buildings.add_child(castle)
		castle.scale = Vector3(0.99,0.84,0.91)
		castle.rotation.y = -0.20
		castle.position.z = Valley.ROAD_Z if side == 0 else -Valley.ROAD_Z
		for slot in game.boards[side]:
			var mesh := models.landmark(game.boards[side][slot].id, side)
			buildings.add_child(mesh)
			mesh.position = Rules.slot_position(side, slot)
			centers.append(mesh.position)
			mesh.scale *= 0.86
			mesh.rotation.y = -0.42 + 0.09 * ((slot * 7) % 4)
	valley.approaches(centers)
	clear_units()

func clear_units():
	wave = -1
	for old in pieces.get_children():
		old.queue_free()
	units.clear()

func shoot(event, game):
	var tower = game.boards[event.side][event.slot]
	var fx: String = {"volcano":"brazier","crystal":"arcane","scatter":"repeater","kiln":"totem"}.get(tower.id,tower.id)
	var height := 75 if fx in ["arcane","storm","brazier","repeater","totem"] else 60
	var start := Rules.slot_position(event.side,event.slot) + Vector3.UP * height
	if not event.has("splash"):
		projectiles.launch(fx,event.get("origin",start),event.end,event.flight,tower.fire > 0,event.get("blast_radius",0))

func animate(game):
	if wave != game.wave:
		clear_units()
		wave = game.wave
		for unit in game.troops:
			var actor := fighters.soldier(unit.id,unit.side,unit.level)
			actor.scale *= 1.32
			pieces.add_child(actor)
			units.append(actor)
	for i in units.size():
		var actor = units[i]
		var unit = game.troops[i]
		var age: float = game.time - unit.start
		actor.visible = age >= 0 and (unit.hp > 0 or (game.phase == Rules.Phase.BATTLE and game.time < unit.vanish)) and not unit.arrived
		if not actor.visible:
			continue
		var t: float = (minf(game.time,unit.get("death_at",game.time))-unit.start) / unit.travel
		var position_3d := Rules.path(unit.side, t)
		var direction := Rules.path(unit.side, t + 0.001) - position_3d
		actor.position = position_3d + Vector3.UP*2
		if unit.hp <= 0 and game.time >= unit.death_at:
			actor.pose(SpriteLayout.FALL,(game.time-unit.death_at)/0.58,direction.x<0)
		elif unit.travel-age < 0.32:
			actor.pose(SpriteLayout.ATTACK,(age-unit.travel+0.32)/0.8,direction.x<0)
		else:
			actor.pose(SpriteLayout.RUN,fposmod(age*2.6,1),direction.x<0)

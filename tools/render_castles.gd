extends SceneTree

# Transparent portraits made from the same level I meshes used on the board.
const Castles = preload("res://game/castles.gd")
const PITCH := 0.53

func _initialize():
	render.call_deferred()

func render():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1440,400)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 198
	camera.rotation.x = -PITCH
	camera.position = Vector3(0,55,0)+camera.basis.z*580
	viewport.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49,37,0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 0.33
	viewport.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d8e5ff")
	env.environment.ambient_light_energy = 0.62
	viewport.add_child(env)
	var kit := Castles.new()
	kit.paint.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	kit.ink.albedo_color = Color("261d32")
	for race in 3:
		var keep := kit.castle(race,0,1)
		keep.rotation.y = -0.36
		keep.position.x = (race-1)*camera.size*1.2
		viewport.add_child(keep)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	quit(viewport.get_texture().get_image().save_png("res://art/castles.png"))

extends SceneTree

# Render with a graphics driver after changing the building models.
const Models = preload("res://game/models.gd")
const Match = preload("res://game/match.gd")
const ANGLE := 0.62

func _initialize():
	render.call_deferred()

func render():
	var view := SubViewport.new()
	var rows := 1 + int(Match.CARDS.values().map(func(c): return c.art).max()) / 4
	view.size = Vector2i(1600,300*rows)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 120 * rows
	camera.far = 4000
	camera.position = Vector3(0,sin(ANGLE),cos(ANGLE))*1800
	camera.rotation.x = -ANGLE
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-54,39,0)
	light.light_color = Color("fff2df")
	light.light_energy = 0.41
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 3200
	view.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d3e2ff")
	env.environment.ambient_light_energy = 0.51
	view.add_child(env)
	var models := Models.new()
	var floor_node := Node3D.new()
	view.add_child(floor_node)
	models.block(floor_node,0,-3,0,1400,5,2500,Color("bca882"))
	for key in Match.CARDS:
		var idx: int = Match.CARDS[key].art
		var model := models.landmark(key,0)
		var box := model.get_aabb()
		model.rotation.y = -0.56 if key not in ["steel","fire","haste","repair"] else -0.18
		model.scale *= 0.94 if key in ["brazier","breakers"] else 1.04
		model.position.x = (idx%4-1.5)*160 + 3
		model.position.z = ((idx/4-(rows-1)*0.5)*120 - 4 + box.get_center().y * model.scale.y * cos(ANGLE)) / sin(ANGLE)
		view.add_child(model)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image().save_png("res://art/town.png")
	quit(result)

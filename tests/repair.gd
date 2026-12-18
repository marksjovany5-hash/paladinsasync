extends SceneTree

func _initialize():
	run.call_deferred()

func mouse(hud, at: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	hud._gui_input(event)

func move(hud, at: Vector2):
	var event := InputEventMouseMotion.new()
	event.position = at
	hud._gui_input(event)

func capture(name: String):
	await process_frame
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/"+name+".png")

func run():
	var main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.handle("race",0)
	var g = main.game
	var hud = main.hud
	var field = main.field
	g.round_no = 15
	g.wave = 15
	g.shop[1] = "repair"
	g.gates[0] = {"hp":0,"armor":0}
	main.refresh()
	var offer: Vector2 = hud.offer_rect(1).get_center()
	var gate: Vector2 = field.gate_point(0)
	assert(not field.panels[0].visible)
	move(hud,offer)
	await capture("gate-offer")
	mouse(hud,offer,true)
	move(hud,gate)
	await capture("gate-drag")
	assert(hud.dragging and hud.drop_target()==g.GATE_SLOT)
	mouse(hud,gate,false)
	assert(g.gold==3 and g.shop[1]=="" and g.hand.is_empty())
	assert(field.panels[0].visible and g.gates[0]==g.intact_gate())
	await capture("gate-repaired")
	g.hand = ["repair"]
	g.gates[0].armor = 0
	main.refresh()
	var card: Vector2 = hud.hand_pose(0,1,0).origin
	mouse(hud,card,true)
	mouse(hud,card,false)
	await capture("gate-selected")
	# The headless renderer skips CanvasItem._draw.
	if DisplayServer.get_name()=="headless":
		assert(g.selected==0)
		main.handle("place",g.GATE_SLOT)
	else:
		mouse(hud,gate,true)
		mouse(hud,gate,false)
	assert(g.hand.is_empty() and g.gates[0].armor == 3 and g.gold == 3)
	print("OK: drag repair from shop, select in hand, click gate and restore model")
	quit()

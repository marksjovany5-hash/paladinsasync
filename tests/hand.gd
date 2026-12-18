extends SceneTree

const Main = preload("res://game/main.tscn")

func _initialize():
	run.call_deferred()

func mouse(hud, at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT):
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = down
	hud._gui_input(event)

func move(hud, at: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = at
	hud._gui_input(motion)

func check_drag(main):
	var hud = main.hud
	var game = main.game
	assert(hud.HAND_RECT.size.x * 7 == hud.HAND_RECT.size.y * 5)
	assert(hud.offer_rect(0).size == hud.HAND_RECT.size)
	game.hand = ["axes","haste","watch"]
	game.selected = 0
	hud.hand_offset = 0
	main.refresh()
	var tower: Vector2 = main.field.slot_point(0,1)
	var barracks: Vector2 = main.field.slot_point(0,15)
	var watch: Vector2 = hud.hand_pose(2,3,0).origin
	var offer: Vector2 = hud.offer_rect(0).get_center()
	mouse(hud,watch,true)
	move(hud,barracks)
	assert(hud.dragging)
	mouse(hud,barracks,false)
	assert(not hud.dragging and game.hand.size()==3 and game.selected==0 and game.boards[0].is_empty())
	mouse(hud,watch,true)
	move(hud,tower)
	mouse(hud,tower,true,MOUSE_BUTTON_RIGHT)
	mouse(hud,tower,false)
	assert(game.hand.size()==3 and game.selected==0 and game.boards[0].is_empty())
	mouse(hud,watch,true)
	move(hud,tower)
	mouse(hud,tower,false)
	assert(game.hand==["axes","haste"] and game.boards[0][1].level==1)
	assert(hud.upgrade_levels("watch")==[2] and hud.perk_text("watch",2).contains("16"))
	mouse(hud,offer,true)
	move(hud,barracks)
	mouse(hud,barracks,false)
	assert(game.shop[0]=="watch" and game.gold==5 and game.hand==["axes","haste"])
	mouse(hud,offer,true)
	move(hud,tower)
	assert(game.shop[0]=="watch" and game.gold==5)
	mouse(hud,tower,false)
	assert(game.boards[0][1].level==2 and game.shop[0]=="" and game.gold==3 and game.hand.size()==2)
	assert(hud.upgrade_levels("watch").is_empty())
	mouse(hud,hud.hand_pose(1,2,0).origin,true)
	mouse(hud,tower,false)
	assert(game.hand==["axes"] and game.boards[0][1].haste==1)
	mouse(hud,hud.offer_rect(5).get_center(),true)
	move(hud,tower)
	mouse(hud,tower,false)
	assert(game.shop[5]=="haste" and game.gold==3)
	mouse(hud,hud.hand_pose(0,1,0).origin,true)
	move(hud,barracks)
	mouse(hud,barracks,false)
	assert(game.hand.is_empty() and game.boards[0][15].id=="axes")
	var recruits: Vector2 = hud.offer_rect(3).get_center()
	mouse(hud,recruits,true)
	mouse(hud,recruits+Vector2(2,2),false)
	assert(game.gold==0 and game.hand==["recruits"] and game.selected==0)
	mouse(hud,hud.offer_rect(1).get_center(),true)
	assert(hud.pressed_index==-1)
	print("OK: 5:7 cards, hand drag, shop drag, click, cancel, upgrades and invalid drops")

func run():
	var main = Main.instantiate()
	root.add_child(main)
	main.handle("duel",-1)
	var game = main.game
	var hud = main.hud
	game.hand = ["watch","axes","steel","haste","band","swords","ballista","fire","axes","knights","watch"]
	main.refresh()
	await process_frame
	for i in 9:
		var center: Vector2 = hud.hand_pose(i,9,0).origin
		assert(hud.hand_at(center)==i)
		var motion := InputEventMouseMotion.new()
		motion.position = center
		hud._gui_input(motion)
		await process_frame
		await process_frame
		hud.advance(0.2)
		assert(hud.hovered_hand == i and hud.lifts[i] == 1)
		var raised: Transform2D = hud.hand_pose(i,9,1)
		assert(raised.origin.y < center.y and is_zero_approx(raised.get_rotation()))
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = raised*Vector2(0,-62)
		hud._gui_input(event)
		event.pressed = false
		hud._gui_input(event)
		assert(game.selected == i)
		await process_frame
	var next := InputEventMouseButton.new()
	next.button_index = MOUSE_BUTTON_LEFT
	next.pressed = true
	next.position = Vector2(1300,810)
	hud._gui_input(next)
	assert(hud.hand_offset == 1)
	await process_frame
	assert(hud.hand_at(hud.hand_pose(8,9,0).origin) == 9)
	hud._gui_input(next)
	assert(hud.hand_offset == 2)
	assert(hud.hand_at(hud.hand_pose(8,9,0).origin) == 10)
	next.position = Vector2(294,810)
	await process_frame
	hud._gui_input(next)
	assert(hud.hand_offset == 1)
	check_drag(main)
	print("OK: fan hover, raised card click, scroll in both directions")
	quit()

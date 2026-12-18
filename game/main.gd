extends Node3D

const Match = preload("res://game/match.gd")
const Ring = preload("res://game/ring_match.gd")
const RingField = preload("res://game/ring_field.gd")
const RingHud = preload("res://game/ring_hud.gd")
const Field = preload("res://game/field.gd")
const Hud = preload("res://game/hud.gd")
const Pool = preload("res://game/pool.gd")
const History = preload("res://game/history.gd")
var history: History
var pool := Pool.new()
var game
var field
var hud
var overlay := CanvasLayer.new()
var ring := true
var accumulator := 0.0
var spectator_delay := 0.0
const TICK := 1.0 / 60

func _ready():
	add_child(pool)
	var args := OS.get_cmdline_user_args()
	if args.has("--pool-server"):
		set_process(false)
		pool.serve("0.0.0.0" if args.has("--lan") else "127.0.0.1",Pool.PREVIEW_PORT if args.has("--preview") else Pool.PORT)
		return
	history = History.new()
	var url := ""
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("location")
		if location.protocol == "http:":
			var query := str(location.search).trim_prefix("?").split("&")
			if "pool=preview" in query or "pool=1" in query:
				url = "ws://%s:%d" % [location.hostname,Pool.PREVIEW_PORT if "pool=preview" in query else Pool.PORT]
	for arg in args:
		if arg.begins_with("--pool="):
			url = arg.trim_prefix("--pool=")
	if not url.is_empty():
		pool.opponent_found.connect(use_snapshot)
		pool.connect_pool(url)
	add_child(overlay)
	mode(true)

func mode(use_ring: bool):
	if field:
		field.queue_free()
		hud.queue_free()
	spectator_delay = 0.0
	ring = use_ring
	game = Ring.new() if ring else Match.new()
	field = RingField.new() if ring else Field.new()
	hud = RingHud.new() if ring else Hud.new()
	add_child(field)
	field.camera.current = true
	overlay.add_child(hud)
	hud.size = Vector2(1600,900)
	hud.field = field
	hud.action.connect(handle)
	hud.card_dropped.connect(play_card)
	refresh()

func use_snapshot(snapshot: Dictionary):
	if ring != snapshot.has("race"):
		return
	if game.use_snapshot(snapshot):
		pool.last_opponent = snapshot.id
		if ring:
			field.arrange(game,true)
			hud.queue_redraw()
		else:
			refresh()

func refresh():
	field.arrange(game, game.phase == Match.Phase.PREPARE)
	hud.game = game
	hud.reset()

func play_card(slot: int, index: int, from_shop: bool):
	if game.play_card(slot,index,from_shop):
		hud.hand_offset = mini(hud.hand_offset,maxi(0,game.hand.size()-Hud.HAND_VISIBLE))
		refresh()

func handle(command: String, index: int):
	match command:
		"duel":
			mode(false)
			handle("play",-1)
		"race":
			game.choose(index)
			pool.request_opponent(1,true)
			refresh()
			field.view(0)
		"view":
			hud.cancel_drag()
			hud.hovered_hand = -1
			field.view(index)
		"split":
			field.split(game)
		"speed":
			hud.speed = {1:2,2:4,4:1}[hud.speed]
		"play":
			if game.finished():
				mode(true)
				return
			if ring:
				if game.phase == Match.Phase.MENU:
					return
				game.prepare()
				pool.request_opponent(game.wave,true)
				refresh()
				field.view(0 if 0 in game.alive else -1)
				if 0 not in game.alive:
					spectator_delay = 0.85
			else:
				game.prepare(history.sample(game.round_no+1))
				pool.request_opponent(game.round_no)
				refresh()
		"upgrade":
			if game.upgrade_castle():
				refresh()
		"sell":
			if game.sell(index):
				refresh()
		"refresh":
			game.refresh_shop()
		"buy":
			if game.buy(index):
				hud.hand_offset = maxi(0, game.hand.size() - Hud.HAND_VISIBLE)
		"select":
			game.selected = -1 if game.selected == index else index
		"place":
			play_card(index,game.selected,false)
		"battle":
			if game.phase != Match.Phase.PREPARE:
				return
			if not ring:
				history.remember(game.round_no,game.boards[0],game.castle,game.total_rewards)
				pool.publish(game.round_no,game.boards[0],game.castle,-1,false,game.total_rewards)
			elif 0 in game.alive:
				pool.publish(game.round_no,game.boards[0],game.castle,game.races[0],game.repaired,game.total_rewards)
			spectator_delay = 0.0
			game.start()
			accumulator = 0
			refresh()
			if ring:
				field.split(game)
	hud.queue_redraw()

func _process(delta):
	hud.advance(delta)
	if spectator_delay > 0:
		spectator_delay -= delta
		if spectator_delay <= 0:
			handle("play" if game.phase == Match.Phase.RESULT else "battle",-1)
		return
	if game.phase != Match.Phase.BATTLE:
		return
	accumulator += delta * (hud.speed if ring else 1)
	while accumulator >= TICK and game.phase == Match.Phase.BATTLE:
		accumulator -= TICK
		for event in game.step(TICK):
			hud.effect(event)
	field.animate(game)
	if ring and game.phase == Match.Phase.RESULT and not game.finished() and 0 not in game.alive:
		spectator_delay = 3.0
		if 0 in game.falls:
			hud.speed = 2
	hud.queue_redraw()

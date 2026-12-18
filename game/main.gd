extends Node3D

const Match = preload("res://game/match.gd")
const Field = preload("res://game/field.gd")
const Hud = preload("res://game/hud.gd")
const Pool = preload("res://game/pool.gd")
const History = preload("res://game/history.gd")
var history: History
var pool := Pool.new()
var game := Match.new()
var field: Field
var hud: Hud
var accumulator := 0.0
const TICK := 1.0 / 60

func _ready():
	add_child(pool)
	var args := OS.get_cmdline_user_args()
	if args.has("--pool-server"):
		set_process(false)
		pool.serve("0.0.0.0" if args.has("--lan") else "127.0.0.1")
		return
	history = History.new()
	var url := ""
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("location")
		if location.protocol == "http:" and str(location.search).contains("pool=1"):
			url = "ws://%s:%d" % [location.hostname,Pool.PORT]
	for arg in args:
		if arg.begins_with("--pool="):
			url = arg.trim_prefix("--pool=")
	if not url.is_empty():
		pool.opponent_found.connect(use_snapshot)
		pool.connect_pool(url)
	field = Field.new()
	hud = Hud.new()
	add_child(field)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(hud)
	hud.size = Vector2(1600,900)
	hud.field = field
	hud.action.connect(handle)
	hud.card_dropped.connect(play_card)
	refresh()

func use_snapshot(snapshot: Dictionary):
	if game.use_snapshot(snapshot):
		pool.last_opponent = snapshot.id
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
		"play":
			if game.finished():
				game = Match.new()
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
			history.remember(game.round_no,game.boards[0],game.castle)
			pool.publish(game.round_no,game.boards[0],game.castle)
			game.start()
			accumulator = 0
			refresh()
	hud.queue_redraw()

func _process(delta):
	hud.advance(delta)
	if game.phase != Match.Phase.BATTLE:
		return
	accumulator += delta
	while accumulator >= TICK and game.phase == Match.Phase.BATTLE:
		accumulator -= TICK
		for event in game.step(TICK):
			hud.effect(event)
	field.animate(game)
	hud.queue_redraw()

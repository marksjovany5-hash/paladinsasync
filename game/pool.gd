extends Node

# A round snapshot lets a later player fight without waiting for its owner.
signal opponent_found(snapshot: Dictionary)

const Rules = preload("res://game/match.gd")
const CAPACITY := 128
const PORT := 8714
const PREVIEW_PORT := 8716 # Separate snapshots while testing new prices and rewards.
var listener: TCPServer
var peers := []
var snapshots := []
var socket: WebSocketPeer
var player_id := Crypto.new().generate_random_bytes(8).hex_encode()
var last_opponent := ""
var waiting_round := 0
var ring_request := false

func serve(address: String, port := PORT):
	listener = TCPServer.new()
	var error := listener.listen(port, address)
	if error != OK:
		push_error("Pool listen failed: " + error_string(error))
		get_tree().quit(1)
	else:
		print("Paladins Async: ws://%s:%d" % [address,listener.get_local_port()])

func connect_pool(url: String):
	socket = WebSocketPeer.new()
	if socket.connect_to_url(url) != OK:
		socket = null

func request_opponent(number: int, ring := false):
	ring_request = ring
	waiting_round = number
	send_request()

func send_request():
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN and waiting_round > 0:
		socket.send_text(JSON.stringify({"player":player_id,"round":waiting_round,"skip":last_opponent,"ring":ring_request}))
		last_opponent = ""
		waiting_round = 0

func publish(number: int, board: Dictionary, castle := 1, race := -1, repaired := false, rewards := 0):
	waiting_round = 0
	if not socket or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var data := pack_board(player_id,number,board,castle,rewards)
	if race >= 0:
		data.race = race
		if repaired:
			data.repaired = true
	socket.send_text(JSON.stringify(data))

static func pack_board(id: String, number: int, board: Dictionary, castle: int, rewards := 0) -> Dictionary:
	var slots := []
	for i in Rules.SLOT_COUNT:
		var item = board.get(i)
		if item == null:
			slots.append(null)
		else:
			slots.append({"id":item.id,"level":item.level,"battles":item.battles,"armor":item.armor,"haste":item.haste,"fire":item.fire})
	return {"player":id,"round":number,"slots":slots,"castle":castle,"rewards":rewards}

static func unpack_board(data: Dictionary) -> Dictionary:
	var board := {}
	for i in data.slots.size():
		var item = data.slots[i]
		if item != null:
			var building := Rules.building(item.id,int(item.level),Rules.RING_TOWER_LIMIT if data.has("race") else Rules.MAX_TOWER)
			building.battles = int(item.get("battles",0))
			building.armor = int(item.armor)
			building.haste = int(item.get("haste",0))
			building.fire = int(item.get("fire",0))
			board[i] = building
	var result := {"id":data.player,"round":int(data.round),"board":board,"castle":int(data.get("castle",1))}
	if data.has("race"):
		result.race = int(data.race)
		result.repaired = data.get("repaired",false)
	return result

func _process(_delta):
	if listener:
		poll_server()
	elif socket:
		socket.poll()
		if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			socket = null
			return
		send_request()
		while socket.get_available_packet_count():
			var data = JSON.parse_string(socket.get_packet().get_string_from_utf8())
			if valid(data) and data.has("slots"):
				opponent_found.emit(unpack_board(data))

func poll_server():
	if listener.is_connection_available():
		var connection := listener.take_connection()
		if peers.size() < CAPACITY:
			var peer := WebSocketPeer.new()
			peer.inbound_buffer_size = 8192
			if peer.accept_stream(connection) == OK:
				peers.append(peer)
	for i in range(peers.size()-1,-1,-1):
		var peer: WebSocketPeer = peers[i]
		peer.poll()
		if peer.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			peers.remove_at(i)
			continue
		if peer.get_available_packet_count() == 0:
			continue
		var data = JSON.parse_string(peer.get_packet().get_string_from_utf8())
		if not valid(data):
			continue
		if data.has("slots"):
			snapshots.append(data)
			if snapshots.size() > CAPACITY:
				snapshots.pop_front()
		else:
			var ring: bool = data.get("ring",false)
			var sent := {}
			for j in range(snapshots.size()-1,-1,-1):
				var entry = snapshots[j]
				if ring != entry.has("race") or sent.has(entry.player):
					continue
				if entry.round == data.round and entry.player != data.player and (ring or entry.player != data.get("skip")):
					peer.send_text(JSON.stringify(entry))
					sent[entry.player] = true
					if not ring or sent.size() >= 7:
						break

static func valid(data, legacy_local := false) -> bool:
	if not data is Dictionary or not data.get("player") is String or data.player.length() != 16:
		return false
	if not data.get("round") is float or data.round < 1 or data.round > 10000 or data.round != int(data.round):
		return false
	if not data.has("slots"):
		return data.get("ring",false) is bool
	var ring: bool = data.has("race")
	if ring and (not data.race is float or data.race not in [0.0,1.0,2.0]):
		return false
	if not data.slots is Array or data.slots.size() not in [Rules.ROW_SIZE, Rules.SLOT_COUNT]:
		return false
	var castle = data.get("castle",1.0)
	if not castle is float or castle < 1 or castle > Rules.MAX_CASTLE or castle != int(castle):
		return false
	if data.has("repaired") and (not ring or not data.repaired is bool or (data.repaired and data.round < 2)):
		return false
	var spent: int = Rules.CARDS.repair.price if data.get("repaired",false) else 0
	for i in data.slots.size():
		var item = data.slots[i]
		if item == null:
			continue
		if not item is Dictionary or not item.get("id") is String or not Rules.CARDS.has(item.id):
			return false
		var kind = Rules.CARDS[item.id].kind
		if ring and item.id not in Rules.NEUTRAL and Rules.CARDS[item.id].race != Rules.FACTIONS[int(data.race)]:
			return false
		if not ring and Rules.CARDS[item.id].race == "Нежить":
			return false
		if kind > Rules.Kind.FORGE or (kind == Rules.Kind.TOWER) != Rules.defense(i):
			return false
		if not item.get("level") is float or not item.get("armor") is float:
			return false
		if item.level < 1 or item.armor < 0 or item.level + item.armor > 500:
			return false
		if item.level != int(item.level) or item.armor != int(item.armor):
			return false
		if kind == Rules.Kind.BARRACKS and item.level > Rules.MAX_BARRACKS and not legacy_local:
			return false
		if item.armor > 0 and kind != Rules.Kind.BARRACKS:
			return false
		var battles = item.get("battles",0.0)
		if not battles is float or battles < 0 or battles >= data.round or battles != int(battles):
			return false
		var haste = item.get("haste",0.0)
		var fire = item.get("fire",0.0)
		if not haste is float or not fire is float or haste not in [0.0,1.0] or fire not in [0.0,1.0]:
			return false
		if kind == Rules.Kind.TOWER:
			if item.level > (Rules.RING_TOWER_LIMIT if ring else Rules.MAX_TOWER) or haste + fire > 1:
				return false
		elif haste + fire > 0:
			return false
		if data.has("castle") and Rules.CARDS[item.id].tier > castle:
			return false
		spent += int(haste) * Rules.CARDS.haste.price + int(fire) * Rules.CARDS.fire.price
		spent += int(item.level) * Rules.CARDS[item.id].price + int(item.armor) * Rules.CARDS.steel.price
	# Only income already collected before this preparation can fund a board.
	# Legacy snapshots used a flat ceiling of four per previous fight.
	var rewards = data.get("rewards",4.0*(data.round-1))
	if not rewards is float or rewards < 0 or rewards != int(rewards):
		return false
	if data.round == 1 and rewards != 0:
		return false
	# At most 40 units in a ring wave. Each can carry enhancements up to
	# the building limits checked above. Duels may span many waves.
	if ring and rewards > (data.round-1)*((Rules.ROW_SIZE*3+10)*(500*Rules.ROW_SIZE+Rules.MAX_CASTLE+3)+Rules.KEEP_REWARD+1):
		return false
	if ring and data.round == 2 and rewards > Rules.INCOME + Rules.KEEP_REWARD + 1:
		return false
	return spent <= data.round * mini(Rules.GOLD_CAP, Rules.INCOME + int(castle) - 1) + rewards

extends SceneTree
const Pool = preload("res://game/pool.gd")
const Ring = preload("res://game/ring_match.gd")
var received := []
func _initialize():
	run.call_deferred()

func run():
	var server := Pool.new()
	root.add_child(server)
	server.serve("127.0.0.1",0)
	var url := "ws://127.0.0.1:%d" % server.listener.get_local_port()
	var users := []
	for i in 8:
		var player := Pool.new()
		users.append(player)
		root.add_child(player)
		player.connect_pool(url)
	await create_timer(0.45).timeout
	for i in 7:
		users[i].publish(1,{5:Ring.building(["runners","axes","bones"][i%3])},1,i%3)
	users[0].publish(1,{0:Ring.building("watch")},1)
	await create_timer(0.2).timeout
	assert(server.snapshots.size()==8)
	# A player can carry the previous preparation's income into buildings
	# and spend the actual gold earned from kills on the next board.
	var board := {0:Ring.building("watch",2),1:Ring.building("watch",2),
		5:Ring.building("looters"),6:Ring.building("axes")}
	var snapshot = Pool.pack_board(users[0].player_id,2,board,1,5)
	snapshot.race = 1
	assert(Pool.valid(JSON.parse_string(JSON.stringify(snapshot))))
	snapshot.rewards = 4.5
	assert(not Pool.valid(JSON.parse_string(JSON.stringify(snapshot))))
	snapshot.rewards = 5
	snapshot.slots[2] = snapshot.slots[0]
	assert(not Pool.valid(JSON.parse_string(JSON.stringify(snapshot))))
	var g := Ring.new()
	g.choose(2)
	users[7].opponent_found.connect(func(data): received.append(data))
	users[7].request_opponent(1,true)
	await create_timer(0.32).timeout
	assert(received.size()==7)
	for entry in received:
		assert(g.use_snapshot(entry))
	assert(g.owners.size()==7)
	for id in range(1,8):
		assert(g.eligible(g.boards[id][5].id,id))
	received.clear()
	users[7].request_opponent(1)
	await create_timer(0.2).timeout
	assert(received.size()==1 and not received[0].has("race"))
	received.clear()
	g.gates[1] = {"hp":0,"armor":0}
	g.gates[2] = {"hp":2,"armor":0}
	g.phase = Ring.Phase.RESULT
	g.prepare()
	for i in 7:
		var side: int = g.owners[users[i].player_id]
		if side > 2:
			continue
		users[i].publish(2,{},1,i%3,side==1)
		# A fallback bot may have bought a repair while the real layout was loading.
		g.gates[side] = g.intact_gate()
	await create_timer(0.2).timeout
	users[7].request_opponent(2,true)
	await create_timer(0.3).timeout
	assert(received.size()==2)
	for data in received:
		assert(g.use_snapshot(data))
	assert(g.gates[1]==g.intact_gate() and g.gates[2].hp==2)
	print("OK: eight connected clients, gate repair, separate duel pool")
	quit()

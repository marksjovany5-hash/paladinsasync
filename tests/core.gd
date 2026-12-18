extends SceneTree

const Match = preload("res://game/match.gd")
const STEP := 1.0 / 60.0

# Exact historical battle fixtures use nominal rolls. Check the real
# distribution and combat integration separately with a reproducible seed.
class NominalMatch extends Match:
	func roll_volley(shot: Dictionary) -> Dictionary:
		return shot


func _initialize():
	check_shop()
	check_castle()
	check_history()
	check_armor()
	check_sale()
	check_upgrades()
	check_barracks_limit()
	check_reinforcements()
	check_decay()
	check_progression()
	check_loot()
	check_bounties()
	check_speed()
	check_firing()
	check_damage_rolls()
	check_slots()
	check_battle()
	check_outcomes()
	print("OK: battle progression, loot, wave decay, speed, targeting, barracks limit and ranks, snapshots, rival tiers and slots, armor, castle HP, offers, sales, upgrades, tower limits, fire rates, range, spawn order, reinforcements, honor")
	quit()

func check_shop():
	var game := Match.new()
	assert(not game.refresh_shop())
	game.prepare()
	assert(game.gold == 5 and game.honor == 10)
	assert(game.buy(5) and game.buy(0) and game.gold == 1 and game.hand == ["haste","watch"])
	assert(not game.buy(0) and game.gold == 1)
	assert(game.refresh_shop() and game.gold == 0)
	assert(game.shop.size() == 6 and not game.shop.has(""))
	assert(game.hand == ["haste","watch"] and game.selected == 1)
	var frozen := game.shop.duplicate()
	assert(not game.refresh_shop() and frozen == game.shop)
	assert(game.place(10))
	game.selected = 0
	assert(not game.place(15) and game.place(10))
	assert(game.boards[0][10].haste == 1)
	var store := Match.new()
	store.prepare()
	assert(store.buy(0) and store.place(10))
	assert(store.buy(3) and store.gold == 0)
	assert(not store.refresh_shop())
	store.gold = 1
	assert(store.refresh_shop() and store.boards[0][10].id == "watch")
	assert(store.hand == ["recruits"] and store.gold == 0)
	store.start()
	for tick in 3300:
		store.step(STEP)
	store.prepare()
	assert(store.round_no == 2 and store.hand == ["recruits"] and store.boards[0].has(10))

func check_castle():
	var game := Match.new()
	game.prepare()
	for i in 7:
		assert(game.upgrade_price() == maxi(1,7-2*i))
		game.phase = Match.Phase.RESULT
		game.prepare()
	game.shop = Match.OPENING.duplicate()
	assert(game.buy(0) and game.buy(2) and game.gold == 0)
	assert(game.upgrade_price() == 1 and not game.upgrade_castle())
	game.gold = 1
	assert(game.upgrade_castle() and game.gold == 0)
	assert(game.castle == 2 and game.upgrade_price() == 10)
	assert(game.hp[0] == 12 and game.hp[1] == game.max_hp(1) and game.opponent.castle > 1)
	assert(not game.upgrade_castle())
	game.phase = Match.Phase.RESULT
	game.prepare()
	assert(game.gold == 6 and game.upgrade_price() == 8)
	assert(game.hp[0] == 12 and game.hp[1] == game.max_hp(1) and game.opponent.castle > 1)
	assert(game.use_snapshot({"round":game.round_no,"id":"test","board":{},"castle":3}))
	assert(game.hp == [12,15])
	for tier in range(1,Match.MAX_CASTLE+1):
		game.castle = tier
		game.discount = 0
		game.gold = game.income()
		for n in 12:
			var offers := game.offers()
			assert(offers.size() == 6)
			assert(offers.any(func(id): return Match.CARDS[id].tier == tier))
			for id in offers:
				assert(Match.CARDS[id].tier <= tier)
		assert(game.gold == 4 + tier)
		if tier < Match.MAX_CASTLE:
			assert(game.upgrade_price() == [7,10,16,24,34][tier-1])
			assert(game.upgrade_price() > game.gold)
			game.gold = game.upgrade_price()
			assert(game.upgrade_castle() and game.gold == 0)
			assert(game.hp[0] == [10,12,15,19,24,30][tier])
	assert(game.gold == 10 and not game.upgrade_castle())

func check_history():
	const History = preload("res://game/history.gd")
	var game := Match.new()
	var file := "user://test-armies-%s.json" % Time.get_ticks_usec()
	var saved := History.new(file)
	var army := {}
	for slot in Match.SLOT_COUNT:
		army[slot] = Match.building("watch" if Match.defense(slot) else "knights",2)
	army[0].fire = 1
	army[1].haste = 1
	army[5].armor = 1
	army[5].battles = 8
	saved.remember(20,army,4,50)
	army.clear()
	var restored := History.new(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var sample := restored.sample(21)
	assert(sample.board[5].battles == 8)
	assert(sample.castle == 4 and sample.board.size() == 20)
	assert(sample.board[0].fire == 1 and sample.board[1].haste == 1 and sample.board[5].armor == 1)
	assert(restored.sample(19).is_empty() and restored.sample(20).round == 20)
	game.round_no = 20
	game.prepare(sample)
	assert(game.opponent.castle >= 4 and game.hp[1] == game.max_hp(1))
	assert(game.boards[1].size() == 20 and game.boards[1] != sample.board)
	for slot in Match.SLOT_COUNT:
		var item = game.boards[1][slot]
		assert(Match.CARDS[item.id].kind == (Match.Kind.TOWER if Match.defense(slot) else Match.Kind.BARRACKS))
	assert(sample.board[5].id == "knights" and sample.board[0].id == "watch")
	var fresh := Match.new()
	fresh.round_no = 16
	assert(fresh.enemy_board(3).size() == 20 and fresh.rivals[3].castle == 6)

func check_armor():
	var game := Match.new()
	game.prepare()
	game.boards[0] = {0:Match.building("ballista"),1:Match.building("cannon")}
	game.boards[1] = {5:Match.building("knights")}
	game.start()
	var knight = game.troops[0]
	assert(knight.hp == 5 and knight.armor == 4)
	Match.strike(knight,{"damage":2,"pierce":2})
	assert(knight.hp == 5 and knight.armor == 2)
	Match.strike(knight,game.shots[0])
	assert(knight.hp == 4 and knight.armor == 0)
	Match.strike(knight,game.shots[1])
	assert(knight.hp == 2)
	game.next_wave()
	assert(game.troops[0].hp == 5 and game.troops[0].armor == 4)
	for shot in game.shots:
		assert(shot.pierce > shot.damage)
	assert(Match.armor_damage("cannon",2,1) == 9 and Match.tower_damage("cannon",2,1) == 4)
	for tick in 290:
		game.step(STEP)
		if game.wave > 2:
			break
	assert(game.wave > 2 or game.troops[0].armor == 0)

func check_sale():
	var game := Match.new()
	game.prepare()
	assert(game.buy(0) and game.place(0))
	assert(game.buy(5) and game.place(0))
	game.hand = ["watch"]
	game.selected = 0
	assert(game.place(0))
	assert(game.sale_value(0) == 1 and game.sell(0))
	assert(game.gold is int and game.gold == 2 and not game.sell(0))
	assert(not game.buy(2))
	game.boards[0][15] = Match.building("axes",3)
	game.boards[0][15].armor = 2
	assert(game.sale_value(15) == 1)
	var refunds := {"runners":1,"champion":7,"watch":1,"storm":7,"arcane":4,"kiln":3}
	for key in refunds:
		var slot := 0 if Match.CARDS[key].kind == Match.Kind.TOWER else 5
		game.boards[0][slot] = Match.building(key)
		assert(game.sale_value(slot) == refunds[key])
	game.boards[0][0] = Match.building("storm")
	game.gold = 9
	assert(game.sale_value(0) == 1 and game.sell(0) and game.gold == 10)
	game.gold = 10
	assert(not game.sell(15) and game.boards[0].has(15))
	game.start()
	assert(not game.sell(15) and not game.upgrade_castle())

func check_upgrades():
	var game := Match.new()
	game.prepare()
	game.hand = ["watch","fire","watch","watch","fire","haste"]
	for i in 3:
		game.selected = 0
		assert(game.place(2))
	for i in 3:
		game.selected = i
		assert(not game.place(2))
	assert(game.hand == ["watch","fire","haste"])
	assert(game.boards[0][2].level == 2 and game.boards[0][2].fire == 1)
	assert(Match.building("watch",5).level == 2)
	game.hand = ["watch","watch","haste","haste"]
	for i in 3:
		game.selected = 0
		assert(game.place(3))
	game.selected = 0
	assert(not game.place(3))
	game.hand = ["band","band","band","steel","forge","foundry"]
	for slot in [5,5,5,5,6,7]:
		game.selected = 0
		assert(game.place(slot))
	game.boards[1] = {}
	game.start()
	assert(game.shots[0].damage == 3 and game.shots[1].damage == 2)
	assert(game.shots[0].radius == Match.CARDS.watch.radius + Match.RANGE_GAIN)
	assert(game.troops.size() == 2)
	for unit in game.troops:
		assert(unit.damage == 4 and unit.hp == 5 and unit.armor == 2)

func check_barracks_limit():
	const Pool = preload("res://game/pool.gd")
	const History = preload("res://game/history.gd")
	var game := Match.new()
	game.prepare()
	for key in Match.CARDS:
		if Match.CARDS[key].kind != Match.Kind.BARRACKS:
			continue
		game.boards = [{},{}]
		game.hand = [key,key,key,key]
		for level in range(1,4):
			game.selected = 0
			assert(game.place(5) and game.boards[0][5].level == level)
		game.selected = 0
		assert(not game.can_place(5) and not game.place(5))
		assert(game.hand == [key] and game.selected == 0)
		assert(game.place(15))
		game.boards[1][5] = Match.building(key,2)
		game.next_wave()
		var count: int = Match.CARDS[key].count
		assert(game.troops.size() == 3 * count)
		for i in game.troops.size():
			var level: int = [3,1,2][i/count]
			assert(game.troops[i].level == level)
			assert(game.troops[i].damage == Match.CARDS[key].attack+level-1)
			assert(game.troops[i].hp == Match.CARDS[key].hp+level-1)
		game.wave = 0
	assert(Match.building("swords",5).level == 3)
	assert(Match.building("forge",5).level == 5)
	var entry := Pool.pack_board("legacy_barracks1",8,{5:Match.building("axes",3)},3)
	assert(Pool.valid(JSON.parse_string(JSON.stringify(entry))))
	entry.slots[5].level = 5
	assert(not Pool.valid(JSON.parse_string(JSON.stringify(entry))))
	var path := "user://test-legacy-%s.json" % Time.get_ticks_usec()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify([entry]))
	file.close()
	var history := History.new(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert(history.sample(8).board[5].level == 3)

func check_reinforcements():
	var game := Match.new()
	game.prepare()
	game.boards = [{},{}]
	assert(not game.available("repair"))
	game.start()
	for i in 17:
		assert(game.troops.is_empty() and game.wave == i+1)
		assert(game.step(1.0).is_empty() and game.hp == [10,10])
	assert(game.wave == 18 and game.troops.size()==2)
	assert(game.troops.all(func(u): return u.id=="champion" and u.hp==12))
	game.step(6.0)
	assert(game.hp == [6,6] and game.wave == 19 and game.troops.size()==2)
	game.step(6.0)
	assert(game.hp == [2,2] and game.wave == 20 and game.troops.size()==2)
	game.step(6.0)
	assert(game.result == "Ничья" and game.honor == 10)

func check_decay():
	var game := Match.new()
	game.prepare()
	game.shop[1] = "brazier"
	assert(game.buy(1) and game.place(1) and game.buy(4) and game.place(5))
	assert(game.gold == 2 and game.boards[0][1].id == "brazier" and game.boards[0][5].id == "runners")
	game.boards[0][2] = Match.building("repeater")
	game.boards[0][6] = Match.building("breakers")
	game.boards[1] = game.boards[0].duplicate(true)
	game.boards[1][1].level = 2
	game.boards[1][1].fire = 1
	game.boards[1][2].haste = 1
	game.boards[1][6].level = 3
	game.boards[1][7] = Match.building("forge")
	game.start()
	for i in 6:
		assert(game.wave == i+1)
		var heat: int = [3,2,1,1,1,1][i]
		var rate: float = [2.0,1.7,1.4,1.1,0.8,0.8][i]
		var speed := 140
		var power: int = [5,4,3,2,1,1][i]
		assert(game.shots.size() == 4 and game.troops.size() == 4)
		for side in 2:
			var j: int = side*2
			assert(game.shots[j].damage == heat + side*2 and game.shots[j].pierce == heat + side*2)
			assert(is_equal_approx(game.shots[j+1].interval,1.0/(rate*(1+side*0.5))))
			assert(is_equal_approx(game.troops[j].travel,Match.TRAVEL*100/speed))
			assert(game.troops[j+1].damage == power + side*3)
			assert(game.troops[j+1].travel == Match.TRAVEL)
			assert(game.troops[j+1].hp == 4 + side*2)
		game.next_wave()
	game.end_battle()
	game.prepare()
	game.start()
	assert(game.wave == 1 and game.shots[0].damage == 3 and game.troops[1].damage == 5)
	assert(is_equal_approx(game.troops[0].travel,Match.TRAVEL/1.2))

func check_progression():
	const Pool = preload("res://game/pool.gd")
	var game := Match.new()
	game.prepare()
	assert(game.buy(4) and game.place(5) and game.buy(1) and game.place(0))
	var board: Dictionary = game.boards[0]
	for slot in [1,2,3,6,7,8,9]:
		board[slot] = Match.building({1:"crystal",2:"scatter",3:"kiln",6:"mercs",7:"recruits",8:"giants",9:"guards"}[slot])
	board[2].haste = 1
	board[0].fire = 1
	board[15] = Match.building("foundry")
	board[16] = Match.building("forge")
	game.hand = ["runners","volcano","runners"]
	for i in 6:
		if i == 1:
			assert(game.play_card(5,0,false) and game.play_card(0,0,false))
		game.boards[1] = board.duplicate(true)
		game.start()
		var rank := mini(1,i)
		var speed: int = [140,120,100,80,60,60][i]
		for j in 4:
			assert(game.wave == j + 1 and board[5].battles == i)
			for side in 2:
				var t: int = 4 * side
				var u: int = 5 * side
				assert(game.shots[t].damage == maxi(3-i,1)+1+rank)
				assert(game.shots[t].pierce == game.shots[t].damage)
				assert(game.shots[t+1].damage == mini(1+i,4))
				assert(is_equal_approx(game.shots[t+2].interval,1.0/(maxf(1.8-0.3*i,0.6)*1.5)))
				assert(is_equal_approx(game.shots[t+3].interval,1.0/minf(0.7+0.35*i,2.1)))
				assert(is_equal_approx(game.troops[u].travel,Match.TRAVEL*100/speed))
				assert(game.troops[u].hp == 3+rank)
				assert(game.troops[u+1].damage == maxi(4-i,1)+1)
				assert(game.troops[u+2].damage == mini(1+i,4)+1)
				assert(game.troops[u+3].hp == maxi(18-3*i,6)+1)
				assert(game.troops[u+4].hp == mini(4+2*i,12)+1)
			game.next_wave()
		game.end_battle()
		game.prepare()
	assert(game.sell(5) and game.play_card(5,0,false))
	assert(board[5].battles == 0 and board[0].battles == 6)
	var data = JSON.parse_string(JSON.stringify(Pool.pack_board("local_historical",7,{0:board[0],5:board[5]},1)))
	assert(Pool.valid(data) and Pool.unpack_board(data).board[0].battles == 6)
	for bad in [-1.0,0.5,7.0,"3"]:
		data.slots[0].battles = bad
		assert(not Pool.valid(data))
	data.slots[0].erase("battles")
	assert(Pool.valid(data) and Pool.unpack_board(data).board[0].battles == 0)

func check_bounties():
	var g := Match.new()
	g.prepare()
	g.boards = [{0:Match.building("cannon")},{5:Match.building("swords",2),6:Match.building("forge")}]
	g.start()
	for i in 3:
		assert(g.troops[0].bounty == 3)
		g.shots[0].radius = 3000
		g.shots[0].damage = 20
		g.shots[0].pierce = 20
		var events := g.step(STEP)
		assert(events.size() == 1 and events[0].bounty == 3)
		assert(g.pending_bonus() == (i+1)*3)
		g.next_wave()
	g.end_battle()
	g.prepare()
	assert(g.gold == 14 and g.total_rewards == 9)
	g.start()
	assert(g.pending_bonus() == 0)
	g.end_battle()
	g.prepare()
	assert(g.gold == 5 and g.total_rewards == 9)

func check_loot():
	var opening := NominalMatch.new()
	opening.prepare()
	assert(opening.play_card(10,0,true) and opening.play_card(5,2,true))
	opening.start()
	for tick in 3600:
		opening.step(STEP)
	assert(opening.wave == 10 and opening.result == "Ничья" and opening.loot_pending)
	opening.prepare()
	assert(opening.gold == 8 and opening.honor == 10)
	var game := NominalMatch.new()
	game.prepare()
	assert(game.play_card(5,2,true))
	game.boards[0][6] = Match.building("looters")
	game.boards[1].clear()
	game.start()
	for tick in 2000:
		game.step(STEP)
	assert(game.phase == Match.Phase.RESULT and game.wave > 1 and game.loot_pending)
	game.prepare()
	assert(game.gold == 8 and game.loot_paid and not game.loot_pending)
	game.boards = [{},{5:Match.building("looters")}]
	game.start()
	for tick in 3600:
		game.step(STEP)
	game.prepare()
	assert(game.gold == 5 and not game.loot_paid)
	game.castle = Match.MAX_CASTLE
	game.boards = [{5:Match.building("looters")},{0:Match.building("volcano")}]
	game.start()
	for tick in 340:
		game.step(STEP)
	assert(not game.loot_pending and game.hp[1] == game.max_hp(1))
	game.boards[1].clear()
	game.next_wave()
	game.hp[1] = 1
	game.step(6)
	assert(game.loot_pending and game.result == "Победа")
	game.prepare()
	assert(game.income() == 10 and game.gold == 13 and game.sale_value(5) == 0)
	game.boards = [{5:Match.building("axes"),6:Match.building("looters")},{}]
	game.hp[1] = 1
	game.start()
	game.step(6)
	assert(not game.loot_pending)

func check_speed():
	var game := Match.new()
	game.prepare()
	game.boards = [{5:Match.building("swords"),6:Match.building("runners")},{0:Match.building("watch")}]
	game.start()
	# The runner leaves second but passes the swordsman before entering tower range.
	var target := -1
	for i in 220:
		for event in game.step(STEP):
			if event.has("target") and target < 0:
				target = event.target
				var runner = game.troops[1]
				var point := Match.path(0,(game.time-runner.start+event.flight)/runner.travel)
				assert(event.end.is_equal_approx(point+Vector3.UP*17))
	assert(target == 1)
	game.boards[1].clear()
	game.boards[0][6].battles = 4
	game.wave = 4
	game.next_wave()
	for i in 375:
		game.step(STEP)
	assert(game.wave == 5 and game.troops[0].arrived and not game.troops[1].arrived)
	var hp: int = game.hp[1]
	for i in 140:
		game.step(STEP)
	assert(game.wave == 6 and game.hp[1] == hp-1)

func check_firing():
	var counts := []
	for haste in [0,1]:
		var game := Match.new()
		game.prepare()
		game.boards[0][1] = Match.building("watch")
		game.boards[0][1].haste = haste
		game.boards[1] = {5:Match.building("brute")}
		game.start()
		var previous := -5.0
		var count := 0
		for tick in 299:
			for event in game.step(STEP):
				assert(event.side == 0 and event.target == 0)
				var point := Match.path(1,game.time/Match.TRAVEL)
				point.y = 0
				assert(point.distance_to(Match.slot_position(0,1)) <= Match.CARDS.watch.radius)
				assert(game.time - previous + 0.00001 >= 1.0/Match.rate("watch",haste))
				previous = game.time
				count += 1
		counts.append(count)
	assert(counts[1] >= 2 and counts[1] > counts[0])

func check_damage_rolls():
	var game := Match.new()
	game.prepare()
	game.combat_rng.seed = 1969
	var critical := {"totem":10,"ballista":20,"repeater":12,"lich":15,"storm":15}
	for key in Match.TOWER_UPGRADES:
		game.shots.clear()
		game.add_tower(0,0,Vector3.ZERO,Match.building(key))
		var source = game.shots[0]
		var original = source.duplicate()
		var armor := Match.damage_range(key,1,0,1,true)
		var counts := {}
		var crits := 0
		for i in 4000:
			var rolled := game.roll_volley(source)
			counts[rolled.damage] = counts.get(rolled.damage,0)+1
			crits += int(rolled.critical)
			assert(rolled.pierce >= armor.x and rolled.pierce <= armor.y)
			assert(rolled.pierce-rolled.damage == source.pierce-source.damage)
		assert(source == original)
		assert(counts.keys().min() == maxi(1,source.damage-1))
		assert(counts.keys().max() == source.damage+1)
		assert(absf(counts[source.damage]/4000.0 - (0.9 if source.damage==1 else 0.5)) < 0.04)
		assert(absf(crits/40.0 - critical.get(key,0)) < 2.5)
		assert((crits > 0) == critical.has(key))
	assert(Match.damage_range("brazier",2,1,1) == Vector2i(4,6))
	assert(Match.damage_range("brazier",2,1,4) == Vector2i(3,4))
	assert(Match.damage_range("ballista",2,1,1,true) == Vector2i(9,11))
	game.boards = [{0:Match.building("storm")},{5:Match.building("brute"),6:Match.building("brute")}]
	game.start()
	game.shots[0].crit = 100
	game.shots[0].radius = 3000
	game.shots[0].ready = 0.2
	var events := game.step(0.25)
	assert(events.size() == 2 and events[0].critical and not events[1].has("critical"))
	var total: int = 5 + 18 - game.troops[0].armor - game.troops[0].hp
	var secondary: int = 5 + 18 - game.troops[1].armor - game.troops[1].hp
	assert(total in [6,8,10] and secondary == 2*(total >> 2))

func check_slots():
	var game := Match.new()
	game.prepare()
	for slot in Match.SLOT_COUNT:
		var blue := Match.slot_position(0,slot)
		assert(Match.slot_position(1,slot) == -blue)
		assert((blue.x < 0) == Match.defense(slot))
		assert((blue.z < Match.Valley.ROAD_Z) == (slot < Match.ROW_SIZE))
		game.hand = ["watch" if Match.defense(slot) else "axes"]
		game.selected = 0
		assert(not game.place((slot + Match.COLUMNS) % Match.SLOT_COUNT))
		assert(game.place(slot))
	game.boards[1] = game.boards[0].duplicate(true)
	game.start()
	assert(game.troops.size() == 20 and game.shots.size() == 20)
	var ordered := {8:Match.building("brute"),15:Match.building("band"),
		6:Match.building("pikes"),5:Match.building("axes"),17:Match.building("knights")}
	game.boards = [ordered, ordered.duplicate(true)]
	game.next_wave()
	var expected := ["axes","band","band","pikes","pikes","pikes","knights","brute"]
	for side in 2:
		for i in expected.size():
			var unit = game.troops[side*expected.size()+i]
			assert(unit.side == side and unit.id == expected[i] and unit.start == i * Match.SPACING)

func check_battle():
	var game := NominalMatch.new()
	game.prepare()
	game.shop[2] = "axes"
	assert(game.buy(0) and game.place(10))
	assert(game.buy(2) and game.place(5))
	assert(game.gold == 0)
	game.start()
	assert(not game.refresh_shop() and not game.place(0))
	for tick in 360:
		game.step(STEP)
	assert(game.wave == 2 and game.hp == [9,8])
	for tick in 1700:
		game.step(STEP)
	assert(game.wave == 5 and game.result == "Победа")
	assert(game.honor == 10 and game.rivals[0].honor == 9)
	game.prepare()
	assert(game.rival != 0 and game.hp == [10,10] and game.gold == 7)
	assert(game.boards[0].size() == 2)
	game.hand = ["fire","steel","forge","foundry","ballista","knights"]
	for slot in [10,5,16,7,0,19]:
		game.selected = 0
		assert(game.place(slot))
	assert(game.boards[0][10].level == 1 and game.boards[0][10].fire == 1)
	game.start()
	assert(game.troops[0].hp == 4 and game.troops[0].armor == 2 and game.troops[0].damage == 3)
	assert(game.troops[1].hp == 6 and game.troops[1].id == "knights")
	assert(game.shots[0].damage == 2 and game.shots[0].pierce == 6) # Ballista in slot 0.

func check_outcomes():
	var loss := Match.new()
	for i in 10:
		loss.prepare()
		loss.start()
		for tick in 3300:
			loss.step(STEP)
		assert(loss.honor == 9 - i and loss.result == "Поражение")
	assert(loss.finished())
	var tie := NominalMatch.new()
	tie.prepare()
	tie.boards = [{0:tie.building("watch",2)}, {0:tie.building("watch",2)}]
	tie.start()
	for tick in 3300:
		tie.step(STEP)
	assert(tie.wave >= Match.REINFORCEMENT_WAVE)
	assert(tie.result == "Ничья" and tie.honor == 10 and tie.rivals[0].honor == 10)


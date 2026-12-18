extends "res://game/match.gd"

const Circuit = preload("res://game/circuit.gd")
const PLAYERS := 8
const GATE_SLOT := SLOT_COUNT
const GATE_HP := 12
const GATE_ARMOR := 3
const START_HP := 20
const SWING := 0.9
const CONTACT := SWING * 3.0/8.0
const FALL_TIME := 0.58
const KEEP_RANGE := 156.0
# Spread sprites around the contact point without imposing a queue.
const FORMATION := [
	Vector2(0,-23),Vector2(0,23),Vector2(-19,0),Vector2(-21,-43),
	Vector2(-21,43),Vector2(-38,-22),Vector2(-38,22),Vector2(3,0)
]
const FIRST = [
	["watch","swords","recruits","runners","forge","haste"],
	["watch","axes","looters","volcano","totem","haste"],
	["watch","bones","ghouls","grave","forge","haste"]
]
const COLORS = ["3899ea","e35b45","a469e0","e6a031","30baa4","e05e94","95b440","7174dd"]
var circuit := Circuit.new()
var alive := []
var races := []
var levels := []
var gates := []
var names := ["Вы","Рогнар","Мора","Эдрик","Громм","Веста","Бран","Торгар"]
var owners := {}
var remote_wave := {}
var previous_levels := []
var level_since := []
var previous_since := []
var previous_gates := []
var tie_break := false
var falls := []
var damage_done := []
var eliminated := []
var bot_gold := []
var repaired := false
var gate_hits := 0
var keep_hits := 0
var received := 0
var rng := RandomNumberGenerator.new()

func _init():
	boards.clear()
	hp.clear()
	rng.randomize()
	for id in PLAYERS:
		alive.append(id)
		boards.append({})
		levels.append(1)
		level_since.append(1)
		races.append(id%3)
		hp.append(START_HP)
		gates.append(intact_gate())
		damage_done.append(0)
		bot_gold.append(false)
	circuit.rebuild(alive)

func choose(index: int):
	if phase != Phase.MENU or index < 0 or index >= FACTIONS.size():
		return
	races[0] = index
	prepare()

func finished() -> bool:
	return alive.size() == 1

func trait_description(key: String) -> String:
	if CARDS[key].kind != Kind.BARRACKS:
		return ""
	if CARDS[key].get("revive",false):
		return "Возрождается один раз с полным здоровьем"
	match affiliation(key):
		"Орки": return "+1 урона по воротам"
		"Люди": return "Бонус людей • +1 брони уже учтён"
		"Нежить": return "Скорость 135% • без возрождения"
	return ""

func preparation_wave() -> int:
	return wave

func turn_title() -> String:
	return "Волна %d" % wave

func battle_title() -> String:
	return "Начать волну"

func offers() -> Array:
	var next := super.offers()
	# Reserve one faction offer without losing the newest tier or either role.
	if next.all(func(key): return key in NEUTRAL):
		for i in next.size():
			var card = CARDS[next[i]]
			var racial := CARDS.keys().filter(func(key):
				return key not in NEUTRAL and available(key) and CARDS[key].kind == card.kind)
			if card.tier != castle and not racial.is_empty():
				next[i] = racial.pick_random()
				break
	return next

func tower_limit() -> int:
	return RING_TOWER_LIMIT

func affiliation(key: String) -> String:
	return "Нейтральная" if key in NEUTRAL else CARDS[key].race

func eligible(key: String, side: int) -> bool:
	return key in NEUTRAL or CARDS[key].race == FACTIONS[races[side]]

func available(key: String) -> bool:
	return CARDS[key].tier <= castle and eligible(key,0)

func can_play(slot: int, index: int, from_shop: bool) -> bool:
	if not super.can_play(slot,index,from_shop):
		return false
	return alive.has(0) and available(shop[index] if from_shop else hand[index])

static func intact_gate() -> Dictionary:
	return {"hp":GATE_HP,"armor":GATE_ARMOR}

func can_repair(slot: int) -> bool:
	return slot == GATE_SLOT and (gates[0].hp < GATE_HP or gates[0].armor < GATE_ARMOR)

func resolve_card(slot: int, key: String):
	if slot == GATE_SLOT:
		gates[0] = intact_gate()
		repaired = true
	else:
		super(slot,key)

func max_hp(side: int) -> int:
	return START_HP + castle_health(castle if side == 0 else levels[side]) - LIFE

func upgrade_castle() -> bool:
	if not alive.has(0):
		return false
	var before: int = hp[0]
	if not super.upgrade_castle():
		return false
	levels[0] = castle
	hp[0] = before + castle
	return true

func unit_stats(side: int, key: String, level := 1, armor := 0, number := 1) -> Dictionary:
	var stats := super.unit_stats(side,key,level,armor,number)
	if affiliation(key) == "Люди":
		stats.armor += 1
	return stats

func prepare(_sample := {}):
	if phase != Phase.MENU and (phase != Phase.RESULT or finished()):
		return
	round_no += 1
	wave = round_no
	repaired = false
	phase = Phase.PREPARE
	selected = -1
	if wave > 1:
		advance_discount()
		for side in alive:
			for item in boards[side].values():
				item.battles += 1
	circuit.rebuild(alive)
	collect_income()
	previous_levels = levels.duplicate()
	previous_since = level_since.duplicate()
	previous_gates = gates.duplicate(true)
	shop = FIRST[races[0]].duplicate() if wave == 1 else offers()
	for side in alive:
		if side != 0:
			if side in owners.values():
				names[side] = "Бот " + str(side)
			develop(side)

# Build on the same slots and budget as the human. Each rival favours a
# different mix of offence and defence. Remote armies supersede this fallback.
func develop(side: int):
	var budget: int = INCOME + levels[side]-1 + int(bot_gold[side]) + combat_bonus(side)
	bot_gold[side] = false
	var board: Dictionary = boards[side]
	if wave > 1 and levels[side] < MAX_CASTLE and wave >= levels[side]*3 + side%3 - 1:
		var cost := castle_price(levels[side],(wave-level_since[side])*UPGRADE_DISCOUNT)
		if budget >= cost:
			budget -= cost
			levels[side] += 1
			level_since[side] = wave
			hp[side] += levels[side]
	if gates[side].hp <= GATE_HP/2 and budget >= CARDS.repair.price and rng.randf() < 0.25:
		budget -= CARDS.repair.price
		gates[side] = intact_gate()
	for purchase in 5:
		if budget < 1:
			break
		var attack := (wave == 1 and purchase == 0) or rng.randf() < 0.47 + 0.08*(side%3)
		if wave == 1 and purchase == 1:
			attack = false
		var spaces := []
		var upgrades := []
		for slot in SLOT_COUNT:
			if defense(slot) == attack:
				continue
			if not board.has(slot):
				spaces.append(slot)
			else:
				var item = board[slot]
				if item.level < (MAX_BARRACKS if attack else tower_limit()) and CARDS[item.id].price <= budget:
					upgrades.append(slot)
		if not upgrades.is_empty() and (spaces.is_empty() or rng.randf() < 0.27):
			var item = board[upgrades.pick_random()]
			item.level += 1
			budget -= CARDS[item.id].price
			continue
		var choices := []
		for key in CARDS:
			var card = CARDS[key]
			if card.kind != (Kind.BARRACKS if attack else Kind.TOWER) or not eligible(key,side):
				continue
			if card.tier <= levels[side] and card.price <= budget:
				choices.append(key)
		if choices.is_empty() or spaces.is_empty():
			continue
		var key: String = choices.pick_random()
		board[spaces.pick_random()] = building(key)
		budget -= CARDS[key].price

func use_snapshot(snapshot: Dictionary) -> bool:
	if phase != Phase.PREPARE or snapshot.round != wave or not snapshot.has("race"):
		return false
	var side: int = owners.get(snapshot.id,-1)
	if side == -1:
		for id in alive:
			if id != 0 and not owners.values().has(id) and (wave == 1 or races[id] == snapshot.race):
				side = id
				break
	if side < 1 or not alive.has(side) or remote_wave.get(side,0) == wave:
		return false
	if wave > 1 and (races[side] != snapshot.race or snapshot.castle < previous_levels[side]):
		return false
	owners[snapshot.id] = side
	remote_wave[side] = wave
	names[side] = "Игрок " + snapshot.id.left(4)
	races[side] = snapshot.race
	hp[side] += castle_health(snapshot.castle) - castle_health(levels[side])
	level_since[side] = wave if snapshot.castle > previous_levels[side] else previous_since[side]
	levels[side] = snapshot.castle
	boards[side] = snapshot.board
	# Replace the fallback bot's repair decision together with its layout.
	gates[side] = intact_gate() if snapshot.get("repaired",false) else previous_gates[side].duplicate()
	return true

func keep_damage(side: int) -> int:
	return 1 + floori((levels[side]-1)/2.0)

func spawn_troop(side: int, n: int, key: String, level: int, stats: Dictionary):
	troops.append({"side":side,"target":circuit.following(side),"id":key,"level":level,
		"bounty":stats.bounty,"hp":stats.hp,"max_hp":stats.hp,"armor":stats.armor,"max_armor":stats.armor,
		"damage":stats.damage,"speed":stats.speed*2.65,"start":n*0.24,"distance":0.0,
		"halted":false,"formation":formation_offset(n),"swing":-1.0,"gate":false,"death_at":0.0,"vanish":0.0,
		"revive":CARDS[key].get("revive",false),"rising":0.0})

func start():
	if phase != Phase.PREPARE:
		return
	phase = Phase.BATTLE
	begin_combat()
	selected = -1
	time = 0
	troops.clear()
	shots.clear()
	falls.clear()
	gate_hits = 0
	keep_hits = 0
	received = 0
	for side in alive:
		var n := 0
		for col in COLUMNS:
			for row in 2:
				var item = boards[side].get(row*ROW_SIZE+COLUMNS+col)
				if item == null or CARDS[item.id].kind != Kind.BARRACKS:
					continue
				var stats := unit_stats(side,item.id,item.level,item.armor,period(item,wave))
				for j in CARDS[item.id].count:
					spawn_troop(side,n,item.id,item.level,stats)
					n += 1
		for j in reinforcement_count():
			spawn_troop(side,n+j,"champion",1,reinforcement_stats(side))
		var power := keep_damage(side)
		shots.append({"side":side,"slot":-2,"key":["watch","totem","arcane"][races[side]],
			"fire":0,"damage":power,"pierce":power,"flight":0.16,"position":circuit.local(side,0,0),
			"radius":KEEP_RANGE,"interval":0.9,"ready":0.0,"aiming":false})
		for slot in boards[side]:
			if defense(slot):
				add_tower(side,slot,circuit.slot(side,slot),boards[side][slot])
		for z in Circuit.SENTRY_OFFSETS:
			add_tower(side,-1,circuit.local(side,-Circuit.WALL,z),building("watch"))

func impact(side: int, amount: int, source: int, events: Array):
	var gate = gates[side]
	var blocked: bool = gate.hp > 0
	var actual: int
	if blocked:
		actual = mini(amount,gate.hp + gate.armor)
		var absorbed := mini(actual,gate.armor)
		gate.armor -= absorbed
		gate.hp -= actual-absorbed
		if source == 0:
			gate_hits += actual
	else:
		actual = mini(amount,hp[side])
		hp[side] -= actual
		if source >= 0 and actual > 0:
			breaches[source] = true
		if source == 0:
			keep_hits += actual
	if source >= 0:
		damage_done[source] += actual
	if side == 0:
		received += actual
	if actual > 0:
		events.append({"side":side,"hit":actual,"gate":blocked,"broken":blocked and gate.hp == 0})

static func formation_offset(index: int) -> Vector2:
	var offset: Vector2 = FORMATION[index % FORMATION.size()]
	if index >= FORMATION.size():
		offset += Vector2.from_angle(index*2.4)*8
	return offset

func unit_position(u: Dictionary, ahead := 0.0) -> Vector3:
	var d: float = u.distance+ahead
	var spread := smoothstep(circuit.gate_distance-250,circuit.gate_distance-55,d)
	var contact := maxf(0,1-minf(absf(d-siege_position(true)),absf(d-siege_position(false)))/120.0)
	var offset := Vector3(u.formation.x*contact,0,u.formation.y*spread)
	return circuit.lane(u.side,d) + circuit.bases[u.target].basis*offset

func siege_position(gated: bool) -> float:
	return circuit.gate_distance-34 if gated else circuit.length-30

func advance_unit(u: Dictionary, delta: float, events: Array):
	var gated: bool = gates[u.target].hp > 0
	var goal := siege_position(gated)
	u.distance = minf(goal,u.distance+delta*u.speed)
	if u.distance < goal:
		u.swing = -1.0
		return
	if u.swing < 0 or u.gate != gated:
		u.gate = gated
		u.swing = time
		u.hit_at = time+CONTACT
	if time < u.hit_at:
		return
	u.hit_at += SWING
	var extra := int(gated and affiliation(u.id) == "Орки")
	impact(u.target,u.damage + extra,u.side,events)
	if not gated and u.id == "looters":
		if u.side == 0:
			loot_pending = true
		else:
			bot_gold[u.side] = true

func step(delta: float) -> Array:
	var events := []
	if phase != Phase.BATTLE:
		return events
	time += delta
	var pending := false
	# Each lane shares target positions for this tick, even during mass attacks.
	var incoming := {}
	for side in alive:
		incoming[side] = []
	for u in troops:
		if u.hp <= 0:
			if u.rising > 0 and time >= u.rising and hp[u.target] > 0:
				u.hp = u.max_hp
				u.rising = 0.0
				u.swing = -1.0
				events.append({"rise":true,"at":unit_position(u)})
			else:
				pending = pending or (u.rising > 0 and hp[u.target] > 0) or time < u.vanish
				continue
		if hp[u.target] <= 0:
			u.swing = -1.0
			u.halted = true
			continue
		pending = true
		if time >= u.start:
			advance_unit(u,delta,events)
			incoming[u.target].append({"unit":u,"point":unit_position(u),"progress":u.distance})
	for shot in shots:
		if shot.ready > time or hp[shot.side] <= 0:
			continue
		var candidates := []
		for enemy in incoming[shot.side]:
			if enemy.unit.hp > 0 and enemy.point.distance_squared_to(shot.position) <= shot.radius*shot.radius:
				candidates.append(enemy)
		if candidates.is_empty():
			if shot.slot == -2:
				shot.aiming = false
			continue
		if shot.slot == -2 and not shot.aiming:
			shot.aiming = true
			shot.ready = time+0.72
			continue
		shot.ready = time+shot.interval
		var targets := volley(shot,candidates)
		var rolled := roll_volley(shot)
		for j in targets.size():
			var event := hit_event(rolled,targets,j)
			var target = targets[j].unit
			var dead: bool = target.hp <= 0
			var stop := siege_position(gates[target.target].hp > 0)
			var ahead := 0.0 if dead else clampf(stop-target.distance,0,shot.flight*target.speed)
			var at := unit_position(target,ahead)
			if dead:
				target.death_at = time + shot.flight
				target.vanish = target.death_at + FALL_TIME
				if target.revive:
					target.revive = false
					target.rising = target.vanish + 0.1
				else:
					credit_kill(shot.side,target,event)
			event.merge({"shot":rolled,"end":at+Vector3.UP*17,"dead":dead,"bone":CARDS[target.id].get("revive",false)})
			events.append(event)
	if not pending and time >= 0.8:
		finish_wave(events)
	return events

func finish_wave(_events: Array):
	# Resolve all lanes before removing anyone.
	var ranked := alive.duplicate()
	ranked.sort_custom(func(a,b):
		if damage_done[a] != damage_done[b]:
			return damage_done[a] > damage_done[b]
		if levels[a] != levels[b]:
			return levels[a] > levels[b]
		return a < b)
	if alive.all(func(id): return hp[id] <= 0):
		tie_break = true
		hp[ranked[0]] = 1
	for side in ranked:
		if hp[side] <= 0:
			falls.append(side)
			alive.erase(side)
	eliminated = falls + eliminated
	phase = Phase.RESULT
	result = "Волна %d завершена" % wave
	if finished():
		result = "Победа!" if alive[0] == 0 else "Победитель • "+names[alive[0]]
	elif 0 in falls:
		result = "Вы выбыли • место %d" % (eliminated.find(0)+alive.size()+1)

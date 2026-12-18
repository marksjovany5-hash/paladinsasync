extends RefCounted

enum Phase { MENU, PREPARE, BATTLE, RESULT }
enum Kind { TOWER, BARRACKS, FORGE, ARROWS, ARMOR, HASTE }
const Valley = preload("res://game/valley.gd")

const CARDS = {
	"watch": {"name":"Дозорная", "race":"Люди", "kind":Kind.TOWER, "art":0, "tier":1, "price":2,
		"damage":1, "radius":135, "rate":1.5},
	"totem": {"name":"Сторожевая", "race":"Орки", "kind":Kind.TOWER, "art":5, "tier":1, "price":3,
		"damage":2, "radius":120, "rate":1.2},
	"ballista": {"name":"Баллиста", "race":"Люди", "kind":Kind.TOWER, "art":8, "tier":3, "price":4,
		"damage":2, "pierce":6, "radius":205, "rate":0.9},
	"cannon": {"name":"Пушка", "race":"Люди", "kind":Kind.TOWER, "art":13, "tier":4, "price":5,
		"damage":3, "pierce":10, "radius":175, "rate":1.0},
	"arcane": {"name":"Чародейская", "race":"Люди", "kind":Kind.TOWER, "art":16, "tier":5, "price":6,
		"damage":2, "radius":190, "rate":3.0},
	"storm": {"name":"Грозовая", "race":"Орки", "kind":Kind.TOWER, "art":18, "tier":6, "price":8,
		"damage":4, "radius":235, "rate":2.0},
	"brazier": {"name":"Жаровня", "race":"Орки", "kind":Kind.TOWER, "art":20, "tier":1, "price":3,
		"damage":4, "radius":130, "rate":1.0, "change":{"period":"wave","stat":"damage","step":-1,"limit":1}},
	"repeater": {"name":"Самострел", "race":"Люди", "kind":Kind.TOWER, "art":21, "tier":3, "price":4,
		"damage":2, "radius":165, "rate":3.0, "change":{"period":"wave","stat":"rate","step":-0.5,"limit":1.0}},
	"runners": {"name":"Скороходы", "race":"Люди", "kind":Kind.BARRACKS, "art":22, "tier":1, "price":2,
		"unit":"Скороход", "attack":1, "hp":2, "count":1, "speed":140, "change":{"period":"battle","stat":"speed","step":-20,"limit":60}},
	"breakers": {"name":"Крушители", "race":"Орки", "kind":Kind.BARRACKS, "art":23, "tier":2, "price":4,
		"unit":"Крушитель", "attack":5, "hp":4, "count":1, "change":{"period":"wave","stat":"attack","step":-1,"limit":1}},
	"volcano": {"name":"Вулкан", "race":"Орки", "kind":Kind.TOWER, "art":24, "tier":1, "price":3,
		"damage":4, "radius":135, "rate":1.2, "change":{"period":"battle","stat":"damage","step":-1,"limit":1}},
	"crystal": {"name":"Кристалл", "race":"Люди", "kind":Kind.TOWER, "art":25, "tier":2, "price":3,
		"damage":1, "radius":155, "rate":1.35, "change":{"period":"battle","stat":"damage","step":1,"limit":4}},
	"scatter": {"name":"Картечница", "race":"Люди", "kind":Kind.TOWER, "art":26, "tier":3, "price":4,
		"damage":2, "radius":165, "rate":3.0, "change":{"period":"battle","stat":"rate","step":-0.5,"limit":1.0}},
	"kiln": {"name":"Горнило", "race":"Орки", "kind":Kind.TOWER, "art":27, "tier":4, "price":5,
		"damage":3, "radius":170, "rate":1.0, "change":{"period":"battle","stat":"rate","step":0.5,"limit":3.0}},
	"mercs": {"name":"Наёмники", "race":"Люди", "kind":Kind.BARRACKS, "art":28, "tier":2, "price":3,
		"unit":"Наёмник", "attack":4, "hp":4, "count":1, "change":{"period":"battle","stat":"attack","step":-1,"limit":1}},
	"recruits": {"name":"Рекруты", "race":"Люди", "kind":Kind.BARRACKS, "art":29, "tier":1, "price":2,
		"unit":"Рекрут", "attack":1, "hp":2, "count":1, "change":{"period":"battle","stat":"attack","step":1,"limit":4}},
	"giants": {"name":"Титаны", "race":"Орки", "kind":Kind.BARRACKS, "art":30, "tier":4, "price":5,
		"unit":"Титан", "attack":4, "hp":18, "count":1, "change":{"period":"battle","stat":"hp","step":-3,"limit":6}},
	"guards": {"name":"Гвардия", "race":"Люди", "kind":Kind.BARRACKS, "art":31, "tier":3, "price":4,
		"unit":"Гвардеец", "attack":2, "hp":4, "count":1, "change":{"period":"battle","stat":"hp","step":2,"limit":12}},
	"looters": {"name":"Мародёры", "race":"Орки", "kind":Kind.BARRACKS, "art":32, "tier":1, "price":3,
		"unit":"Мародёр", "attack":1, "hp":3, "count":1},
	"axes": {"name":"Топорщики", "race":"Орки", "kind":Kind.BARRACKS, "art":1, "tier":1, "price":3,
		"unit":"Орк с топором", "attack":2, "hp":3, "count":1},
	"swords": {"name":"Мечники", "race":"Люди", "kind":Kind.BARRACKS, "art":3, "tier":1, "price":2,
		"unit":"Мечник", "attack":1, "hp":2, "count":1},
	"band": {"name":"Дружина", "race":"Орки", "kind":Kind.BARRACKS, "art":9, "tier":2, "price":4,
		"unit":"Налётчик", "attack":1, "hp":2, "count":2},
	"knights": {"name":"Рыцари", "race":"Люди", "kind":Kind.BARRACKS, "art":10, "tier":3, "price":4,
		"unit":"Рыцарь", "armor":4, "attack":2, "hp":5, "count":1},
	"pikes": {"name":"Пикинёры", "race":"Люди", "kind":Kind.BARRACKS, "art":15, "tier":3, "price":5,
		"unit":"Пикинёр", "armor":1, "attack":1, "hp":3, "count":3},
	"berserk": {"name":"Берсерки", "race":"Орки", "kind":Kind.BARRACKS, "art":14, "tier":4, "price":5,
		"unit":"Берсерк", "attack":3, "hp":5, "count":2},
	"brute": {"name":"Громила", "race":"Орки", "kind":Kind.BARRACKS, "art":17, "tier":5, "price":6,
		"unit":"Громила", "armor":5, "attack":4, "hp":18, "count":1},
	"champion": {"name":"Чемпионы", "race":"Люди", "kind":Kind.BARRACKS, "art":19, "tier":6, "price":8,
		"unit":"Чемпион", "armor":6, "attack":4, "hp":12, "count":2},
	"forge": {"name":"Кузница", "race":"Люди", "kind":Kind.FORGE, "art":2, "tier":1, "price":3},
	"foundry": {"name":"Литейная", "race":"Орки", "kind":Kind.FORGE, "art":11, "tier":2, "price":3},
	"fire": {"name":"Поджог", "race":"Орки", "kind":Kind.ARROWS, "art":4, "tier":1, "price":2},
	"steel": {"name":"Доспехи", "race":"Люди", "kind":Kind.ARMOR, "art":6, "tier":2, "price":2},
	"haste": {"name":"Беглый огонь", "race":"Люди", "kind":Kind.HASTE, "art":12, "tier":1, "price":2},
}
const COLUMNS = 5
const ROW_SIZE = COLUMNS * 2
const SLOT_COUNT = ROW_SIZE * 2
const LIFE = 10
const MAX_TOWER = 2
const MAX_BARRACKS = 3
const INCOME = 5
const GOLD_CAP = 10
const MAX_CASTLE = GOLD_CAP - INCOME + 1
const REFRESH_PRICE = 1
const NAMES = ["Бран", "Рогнар", "Эдрик", "Громм", "Альрик", "Торгар"]
const OPENING = ["watch", "volcano", "looters", "recruits", "runners", "haste"]
const TRAVEL = 5.0
const SPACING = 0.17
# Combat resolves at firing time. Keep a defeated model until its projectile arrives.
const FLIGHT = {"watch":0.105, "totem":0.145, "ballista":0.12, "cannon":0.19, "arcane":0.13, "storm":0.0, "brazier":0.15, "repeater":0.095,
	"volcano":0.15, "crystal":0.13, "scatter":0.095, "kiln":0.145}

var phase := Phase.MENU
var round_no := 0
var gold := 0.0
var loot_pending := false
var loot_paid := false
var castle := 1
var discount := 0
var shop := []
var hand := []
var selected := -1
var boards := [{}, {}]
var honor := LIFE
var rivals := []
var rival := 0
var opponent := {}
var visitors := {}
var hp := [LIFE, LIFE]
var wave := 0
var time := 0.0
var troops := []
var shots := []
var result := ""

func _init():
	for name in NAMES:
		rivals.append({"name": name, "honor": LIFE})
	boards[1] = enemy_board(0)
	opponent = rivals[0]

static func defense(slot: int) -> bool:
	return slot % ROW_SIZE < COLUMNS

static func column(slot: int) -> int:
	return slot % COLUMNS

static func slot_position(side: int, slot: int) -> Vector3:
	var x := -459 + column(slot) * 83 if defense(slot) else 127 + column(slot) * 83
	var z := Valley.ROAD_Z + (-92 if slot < ROW_SIZE else 92)
	return Vector3(x, 0, z) * (1 if side == 0 else -1)

static func path(side: int, progress: float) -> Vector3:
	var distance := lerpf(60,2 * Valley.HALF_LENGTH - 60,clampf(progress,0,1))
	var point := Valley.lane(distance) * (1 if side == 0 else -1)
	point.y = Valley.deck_height(point.z)
	return point

func enemy_board(index: int, sample := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (index + 1) * 113 + round_no * 787
	var pace := mini(MAX_CASTLE,1 + round_no / 3)
	var tier: int = sample.get("castle",pace)
	# The sample is from this round in a past game, or the preceding round.
	if tier < pace and (index + round_no) % 3 != 0:
		tier += 1
	tier = maxi(tier,rivals[index].get("castle",1))
	rivals[index].castle = tier
	var army := {}
	for defend in [false,true]:
		var spaces := []
		for slot in SLOT_COUNT:
			if defense(slot) == defend:
				spaces.append(slot)
		var catalog := []
		for key in CARDS:
			if CARDS[key].kind == (Kind.TOWER if defend else Kind.BARRACKS) and CARDS[key].tier <= tier:
				catalog.append(key)
		var group := []
		var source: Dictionary = sample.get("board",{})
		for slot in source:
			if defense(slot) == defend:
				var copy: Dictionary = source[slot].duplicate()
				copy.battles = copy.get("battles",0) + maxi(0,round_no + 1 - sample.round)
				group.append(copy)
		var size := group.size()
		if sample.is_empty():
			size = mini(spaces.size(),1 + (round_no * 2 + index % 3) / 3)
		elif sample.round < round_no + 1 and (index + round_no) % 2 == int(defend):
			size = mini(spaces.size(),size + 1)
		if size == 0 and (round_no >= 2 or (source.is_empty() and tier == 1)):
			size = 1
		if group.size() > 0:
			# Vary one purchase, preserving the role, level and enhancements.
			var variant = group[rng.randi_range(0,group.size()-1)]
			var choices := catalog.filter(func(id): return id != variant.id and absi(CARDS[id].price - CARDS[variant.id].price) <= 1)
			if CARDS[variant.id].kind != Kind.FORGE and not choices.is_empty():
				variant.id = choices[rng.randi_range(0,choices.size()-1)]
				variant.battles = 0
		while group.size() < size:
			var key = catalog[rng.randi_range(0,catalog.size()-1)]
			if round_no == 0:
				key = "watch" if defend else "swords"
			var fresh := building(key)
			if sample.is_empty() and round_no > 0:
				fresh.battles = rng.randi_range(0,round_no)
			group.append(fresh)
		for item in group:
			var pick := 0 if round_no == 0 and sample.is_empty() else rng.randi_range(0,spaces.size()-1)
			army[spaces.pop_at(pick)] = item
	return army

static func building(key: String, level := 1) -> Dictionary:
	if CARDS[key].kind == Kind.TOWER:
		level = mini(level,MAX_TOWER)
	elif CARDS[key].kind == Kind.BARRACKS:
		level = mini(level,MAX_BARRACKS)
	return {"id":key, "level":level, "battles":0, "armor":0, "haste":0, "fire":0}

static func castle_health(level: int) -> int:
	return LIFE + level * (level + 1) / 2 - 1

func max_hp(side: int) -> int:
	return castle_health(castle if side == 0 else opponent.get("castle",1))

static func attrition(number: int) -> int:
	return 0 if number < 5 else 2 + (number - 5) / 2

func income() -> int:
	return mini(GOLD_CAP, INCOME + castle - 1)

func upgrade_price() -> int:
	return maxi(0, INCOME + castle - 1 - discount)

func upgrade_castle() -> bool:
	if phase != Phase.PREPARE or castle >= MAX_CASTLE or gold < upgrade_price():
		return false
	gold -= upgrade_price()
	castle += 1
	hp[0] = max_hp(0)
	discount = 0
	return true

func sale_value(slot: int) -> float:
	var item = boards[0].get(slot)
	if item == null:
		return 0
	return snappedf(minf(maxf(0,GOLD_CAP - gold), CARDS[item.id].price * 0.3),0.1)

func sell(slot: int) -> bool:
	var value := sale_value(slot)
	if phase != Phase.PREPARE or value <= 0:
		return false
	gold = snappedf(gold + value,0.1)
	boards[0].erase(slot)
	return true

func finished() -> bool:
	return honor <= 0 or rivals.all(func(r): return r.honor <= 0)

func prepare(sample := {}):
	if phase != Phase.MENU and (phase != Phase.RESULT or finished()):
		return
	if round_no > 0:
		for item in boards[0].values():
			item.battles += 1
		discount = mini(discount + 1, INCOME + castle - 1)
		rival = (rival + 1) % rivals.size()
		while rivals[rival].honor <= 0:
			rival = (rival + 1) % rivals.size()
	boards[1] = enemy_board(rival,sample)
	opponent = rivals[rival]
	round_no += 1
	phase = Phase.PREPARE
	hp = [max_hp(0), max_hp(1)]
	loot_paid = loot_pending
	loot_pending = false
	gold = income() + int(loot_paid)
	selected = -1
	shop = OPENING.duplicate() if round_no == 1 else offers()

func offers() -> Array:
	var deck := CARDS.keys().filter(func(id): return CARDS[id].tier <= castle)
	deck.shuffle()
	var next := []
	# One offer from the newest tier and at least one tower and barracks.
	for key in deck:
		if CARDS[key].tier == castle:
			next.append(key)
			break
	for kind in [Kind.TOWER,Kind.BARRACKS]:
		if CARDS[next[0]].kind != kind:
			for key in deck:
				if CARDS[key].kind == kind:
					next.append(key)
					break
	for key in deck:
		if next.size() == OPENING.size():
			break
		if not next.has(key):
			next.append(key)
	if shop.all(func(id): return next.has(id)):
		for key in deck:
			if not next.has(key):
				next[-1] = key
				break
	next.shuffle()
	return next

func refresh_shop() -> bool:
	if phase != Phase.PREPARE or gold < REFRESH_PRICE:
		return false
	shop = offers()
	gold -= REFRESH_PRICE
	return true

func use_snapshot(snapshot: Dictionary) -> bool:
	if phase != Phase.PREPARE or snapshot.round != round_no:
		return false
	if not visitors.has(snapshot.id):
		visitors[snapshot.id] = {"name":"Игрок " + snapshot.id.left(4), "honor":LIFE}
	if visitors[snapshot.id].honor <= 0:
		return false
	opponent = visitors[snapshot.id]
	opponent.castle = snapshot.get("castle",1)
	hp[1] = max_hp(1)
	boards[1] = snapshot.board
	return true

func can_buy(index: int) -> bool:
	if phase != Phase.PREPARE or index < 0 or index >= shop.size() or shop[index] == "":
		return false
	var card = CARDS[shop[index]]
	return card.price <= gold and card.tier <= castle

func buy(index: int) -> bool:
	if not can_buy(index):
		return false
	var price: int = CARDS[shop[index]].price
	hand.append(shop[index])
	shop[index] = ""
	gold -= price
	selected = hand.size() - 1
	return true

func can_place(slot: int) -> bool:
	return can_play(slot,selected,false)

# Check the source without buying or changing the selection during a drag.
func can_play(slot: int, index: int, from_shop: bool) -> bool:
	if phase != Phase.PREPARE or slot < 0 or slot >= SLOT_COUNT:
		return false
	if from_shop:
		if not can_buy(index):
			return false
	elif index < 0 or index >= hand.size():
		return false
	var key = shop[index] if from_shop else hand[index]
	var kind = CARDS[key].kind
	var current = boards[0].get(slot)
	# Reserve a spawn slot if the player has only built forges.
	if kind == Kind.FORGE and current == null and boards[0].values().filter(
		func(item): return CARDS[item.id].kind == Kind.FORGE
	).size() >= COLUMNS * 2 - 1:
		return false
	if kind in [Kind.ARROWS,Kind.HASTE]:
		return current != null and defense(slot) and current.haste == 0 and current.fire == 0
	if kind == Kind.ARMOR:
		return current != null and CARDS[current.id].kind == Kind.BARRACKS
	if (kind == Kind.TOWER) != defense(slot):
		return false
	if current == null:
		return true
	if current.id != key:
		return false
	match kind:
		Kind.TOWER: return current.level < MAX_TOWER
		Kind.BARRACKS: return current.level < MAX_BARRACKS
	return true

func place(slot: int) -> bool:
	return play_card(slot,selected,false)

func play_card(slot: int, index: int, from_shop: bool) -> bool:
	if not can_play(slot,index,from_shop):
		return false
	if from_shop:
		if not buy(index):
			return false
		index = selected
	var key = hand.pop_at(index)
	var current = boards[0].get(slot)
	if current == null:
		boards[0][slot] = building(key)
	else:
		match CARDS[key].kind:
			Kind.ARMOR: current.armor += 1
			Kind.HASTE: current.haste = 1
			Kind.ARROWS: current.fire = 1
			_: current.level += 1
	selected = -1
	return true

func bonus(side: int, key: String) -> int:
	var amount := 0
	for item in boards[side].values():
		if item.id == key:
			amount += item.level
	return amount

static func period(item: Dictionary, wave_number: int) -> int:
	var card = CARDS[item.id]
	return item.battles + 1 if card.has("change") and card.change.period == "battle" else wave_number

# Apply progression to the base stat before upgrades and permanent modifiers.
static func stat_value(key: String, stat: String, number: int) -> float:
	var card = CARDS[key]
	var base: float = card.get("speed",100) if stat == "speed" else card[stat]
	if not card.has("change") or card.change.stat != stat:
		return base
	var change = card.change
	var value: float = base + maxi(0,number-1) * change.step
	return clampf(value,minf(base,change.limit),maxf(base,change.limit))

func unit_stats(side: int, key: String, level := 1, armor := 0, number := 1) -> Dictionary:
	var card = CARDS[key]
	return {"damage":int(stat_value(key,"attack",number)) + level - 1 + bonus(side,"forge"),
		"speed":int(stat_value(key,"speed",number)),
		"hp":int(stat_value(key,"hp",number)) + level - 1 + bonus(side,"foundry"), "armor":card.get("armor",0) + armor * 2}

static func tower_damage(key: String, level: int, fire := 0, number := 1) -> int:
	return int(stat_value(key,"damage",number)) + level - 1 + fire

static func armor_damage(key: String, level: int, fire := 0, number := 1) -> int:
	if not CARDS[key].has("pierce"):
		return tower_damage(key,level,fire,number)
	return CARDS[key].pierce + level - 1 + fire

static func strike(unit: Dictionary, shot: Dictionary):
	var absorbed := mini(unit.armor,shot.pierce)
	unit.armor -= absorbed
	# Carry only the unused fraction of the hit into health.
	unit.hp -= int(shot.damage * (shot.pierce - absorbed) / shot.pierce)

static func rate(key: String, haste: int, number := 1) -> float:
	return stat_value(key,"rate",number) * (1.0 + 0.5 * haste)

func changing_value(side: int, key: String, number: int, level := 1, haste := 0, fire := 0) -> float:
	match CARDS[key].change.stat:
		"hp": return unit_stats(side,key,level,0,number).hp
		"attack": return unit_stats(side,key,level,0,number).damage
		"damage": return tower_damage(key,level,fire,number)
		"rate": return rate(key,haste,number)
		_: return stat_value(key,"speed",number)

func start():
	if phase != Phase.PREPARE:
		return
	selected = -1
	phase = Phase.BATTLE
	wave = 0
	next_wave()

func next_wave() -> Array:
	var events := []
	wave += 1
	time = 0.0
	troops.clear()
	shots.clear()
	var loss := attrition(wave)
	if loss > 0:
		for side in 2:
			hp[side] = maxi(0, hp[side] - loss)
			events.append({"side":side, "hit":loss, "attrition":true})
		if hp.min() == 0:
			end_battle()
			return events
	for side in 2:
		var n := 0
		# Walk columns from the keep outwards, inner row first for equal distances.
		for col in COLUMNS:
			for row in 2:
				var slot := row * ROW_SIZE + COLUMNS + col
				var item = boards[side].get(slot)
				if item == null or CARDS[item.id].kind != Kind.BARRACKS:
					continue
				var stats := unit_stats(side,item.id,item.level,item.armor,period(item,wave))
				for j in CARDS[item.id].count:
					troops.append({"side":side, "id":item.id, "level":item.level, "hp":stats.hp,
						"armor":stats.armor, "max_armor":stats.armor, "max_hp":stats.hp,
						"travel":TRAVEL * 100.0 / stats.speed, "damage":stats.damage, "start":n * SPACING, "arrived":false, "vanish":0.0})
					n += 1
		for slot in SLOT_COUNT:
			if not defense(slot) or not boards[side].has(slot):
				continue
			var tower = boards[side][slot]
			var number := period(tower,wave)
			shots.append({"side":side, "slot":slot, "damage":tower_damage(tower.id,tower.level,tower.fire,number),
				"pierce":armor_damage(tower.id,tower.level,tower.fire,number),
				"flight":FLIGHT[tower.id], "position":slot_position(side,slot), "radius":CARDS[tower.id].radius,
				"interval":1.0 / rate(tower.id,tower.haste,number), "ready":0.0})
	return events

func step(delta: float) -> Array:
	var events := []
	if phase != Phase.BATTLE:
		return events
	time += delta
	# Faster units may pass earlier spawns. Aim at the frontmost enemy in range.
	for shot in shots:
		if time < shot.ready:
			continue
		var target := -1
		var furthest := -1.0
		for i in troops.size():
			var unit = troops[i]
			if unit.side == shot.side or unit.hp <= 0 or unit.arrived:
				continue
			var progress: float = (time-unit.start)/unit.travel
			if progress <= furthest or progress < 0 or progress >= 1:
				continue
			var point := path(unit.side,progress)
			point.y = 0
			if point.distance_squared_to(shot.position) <= shot.radius * shot.radius:
				furthest = progress
				target = i
		if target < 0:
			continue
		var victim = troops[target]
		shot.ready = time + shot.interval
		strike(victim,shot)
		var flight := minf(shot.flight,victim.travel*(1.0-furthest))
		if victim.hp <= 0:
			victim.vanish = time + flight
		var point_of_impact := path(victim.side,furthest + flight/victim.travel) + Vector3.UP * 17
		events.append({"slot":shot.slot, "side":shot.side, "target":target, "end":point_of_impact, "flight":flight})
	var pending := false
	for unit in troops:
		if unit.hp <= 0 or unit.arrived:
			pending = pending or unit.vanish > time
			continue
		if time < unit.start + unit.travel:
			pending = true
			continue
		unit.arrived = true
		var side = 1 - unit.side
		if unit.side == 0 and unit.id == "looters" and unit.damage > 0 and hp[side] > 0:
			loot_pending = true
		hp[side] = maxi(0, hp[side] - unit.damage)
		events.append({"side": side, "hit": unit.damage})
	if hp.min() == 0:
		end_battle()
	elif not pending and time >= 0.8:
		events.append_array(next_wave())
	return events

func end_battle():
	phase = Phase.RESULT
	if hp[0] == hp[1]:
		result = "Ничья"
	elif hp[0] == 0:
		honor -= 1
		result = "Поражение"
	else:
		opponent.honor -= 1
		result = "Победа"

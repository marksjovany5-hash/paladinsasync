extends RefCounted

enum Phase { MENU, PREPARE, BATTLE, RESULT }
enum Kind { TOWER, BARRACKS, FORGE, ARROWS, ARMOR, HASTE, REPAIR }
const Valley = preload("res://game/valley.gd")

const FACTIONS = ["Люди","Орки","Нежить"]
const NEUTRAL = ["watch","forge","fire","haste","steel","foundry","mercs","cannon","ballista","champion","brute","repair"]
const RING_TOWER_LIMIT = 5
const REINFORCEMENT_WAVE := 18
const REINFORCEMENT_INTERVAL := 4
# One cumulative effect per extra copy, from level II to V.
const TOWER_UPGRADES := {
	"watch": ["reach","tempo","extra","finish"],
	"totem": ["opening","reach","tempo","extra"],
	"grave": ["finish","tempo","reach","extra"],
	"shroud": ["rend","extra","reach","tempo"],
	"lich": ["extra","finish","tempo","reach"],
	"ballista": ["rend","reach","extra","tempo"],
	"cannon": ["wide","rend","extra","reach"],
	"arcane": ["extra","tempo","finish","reach"],
	"storm": ["link","extra","tempo","finish"],
	"brazier": ["blast","wide","tempo","extra"],
	"repeater": ["tempo","rend","reach","extra"],
	"volcano": ["extra","wide","reach","tempo"],
	"crystal": ["reach","extra","finish","tempo"],
	"scatter": ["extra","reach","tempo","rend"],
	"kiln": ["blast","tempo","wide","extra"],
}
const RANGE_GAIN := 16
const RATE_PERCENT := 15
const ARMOR_GAIN := 2
const BLAST_GAIN := 24
const CHAIN_GAIN := 35
const CARDS = {
	"repair": {"name":"Ремонт ворот","race":"Нейтральная","kind":Kind.REPAIR,"art":40,"tier":1,"price":2},
	"bones": {"name":"Скелеты","race":"Нежить","kind":Kind.BARRACKS,"art":33,"tier":1,"price":3,
		"unit":"Скелет","attack":2,"hp":2,"count":1,"revive":true},
	"grave": {"name":"Усыпальница","race":"Нежить","kind":Kind.TOWER,"art":34,"tier":1,"price":3,
		"damage":2,"mode":"weak","rate":0.90,"radius":138},
	"ghouls": {"name":"Вурдалаки","race":"Нежить","kind":Kind.BARRACKS,"art":35,"tier":1,"price":2,
		"unit":"Вурдалак","attack":1,"hp":3,"speed":135,"count":1},
	"shroud": {"name":"Обелиск","race":"Нежить","kind":Kind.TOWER,"art":36,"tier":2,"price":5,
		"damage":1,"mode":"armor","pierce":4,"rate":1.40,"radius":155},
	"wights": {"name":"Костяки","race":"Нежить","kind":Kind.BARRACKS,"art":37,"tier":3,"price":8,
		"unit":"Костяк","attack":2,"hp":3,"armor":1,"count":2,"revive":true},
	"reaper": {"name":"Жнец","race":"Нежить","kind":Kind.BARRACKS,"art":38,"tier":4,"price":11,
		"unit":"Жнец","attack":5,"hp":6,"count":1,"revive":true},
	"lich": {"name":"Башня лича","race":"Нежить","kind":Kind.TOWER,"art":39,"tier":5,"price":16,
		"crit":15,"damage":3,"mode":"weak","rate":1.00,"radius":200},
	"watch": {"name":"Дозорная", "race":"Люди", "kind":Kind.TOWER, "art":0, "tier":1, "price":2,
		"damage":1, "radius":132, "rate":1.40},
	"totem": {"name":"Сторожевая", "race":"Орки", "kind":Kind.TOWER, "art":5, "tier":1, "price":3,
		"crit":10,"damage":2,"mode":"strong", "radius":118, "rate":0.85},
	"ballista": {"name":"Баллиста", "race":"Люди", "kind":Kind.TOWER, "art":8, "tier":3, "price":7,
		"crit":20,"damage":2,"mode":"armor", "pierce":6, "radius":190, "rate":0.65},
	"cannon": {"name":"Пушка", "race":"Люди", "kind":Kind.TOWER, "art":13, "tier":4, "price":11,
		"damage":2,"mode":"blast", "pierce":7, "radius":165, "rate":0.60},
	"arcane": {"name":"Чародейская", "race":"Люди", "kind":Kind.TOWER, "art":16, "tier":5, "price":16,
		"damage":2,"mode":"twin", "radius":180, "rate":1.50},
	"storm": {"name":"Грозовая", "race":"Орки", "kind":Kind.TOWER, "art":18, "tier":6, "price":24,
		"crit":15,"damage":4,"mode":"chain", "radius":215, "rate":0.90},
	"brazier": {"name":"Жаровня", "race":"Орки", "kind":Kind.TOWER, "art":20, "tier":1, "price":2,
		"damage":3, "radius":125, "rate":0.80, "change":{"period":"wave","stat":"damage","step":-1,"limit":1}},
	"repeater": {"name":"Самострел", "race":"Люди", "kind":Kind.TOWER, "art":21, "tier":3, "price":6,
		"crit":12,"damage":2, "radius":155, "rate":2.00, "change":{"period":"wave","stat":"rate","step":-0.3,"limit":0.8}},
	"runners": {"name":"Скороходы", "race":"Люди", "kind":Kind.BARRACKS, "art":22, "tier":1, "price":1,
		"unit":"Скороход", "attack":1, "hp":2, "count":1, "speed":140, "change":{"period":"battle","stat":"speed","step":-20,"limit":60}},
	"breakers": {"name":"Крушители", "race":"Орки", "kind":Kind.BARRACKS, "art":23, "tier":2, "price":4,
		"unit":"Крушитель", "attack":5, "hp":4, "count":1, "change":{"period":"wave","stat":"attack","step":-1,"limit":1}},
	"volcano": {"name":"Вулкан", "race":"Орки", "kind":Kind.TOWER, "art":24, "tier":1, "price":2,
		"damage":3,"mode":"blast", "radius":125, "rate":0.75, "change":{"period":"battle","stat":"damage","step":-1,"limit":1}},
	"crystal": {"name":"Кристалл", "race":"Люди", "kind":Kind.TOWER, "art":25, "tier":2, "price":5,
		"damage":1, "radius":145, "rate":1.00, "change":{"period":"battle","stat":"damage","step":1,"limit":4}},
	"scatter": {"name":"Картечница", "race":"Люди", "kind":Kind.TOWER, "art":26, "tier":3, "price":6,
		"damage":2,"mode":"twin", "radius":150, "rate":1.80, "change":{"period":"battle","stat":"rate","step":-0.3,"limit":0.6}},
	"kiln": {"name":"Горнило", "race":"Орки", "kind":Kind.TOWER, "art":27, "tier":4, "price":12,
		"damage":3, "radius":160, "rate":0.70, "change":{"period":"battle","stat":"rate","step":0.35,"limit":2.1}},
	"mercs": {"name":"Наёмники", "race":"Люди", "kind":Kind.BARRACKS, "art":28, "tier":2, "price":3,
		"unit":"Наёмник", "attack":4, "hp":4, "count":1, "change":{"period":"battle","stat":"attack","step":-1,"limit":1}},
	"recruits": {"name":"Рекруты", "race":"Люди", "kind":Kind.BARRACKS, "art":29, "tier":1, "price":3,
		"unit":"Рекрут", "attack":1, "hp":2, "count":1, "change":{"period":"battle","stat":"attack","step":1,"limit":4}},
	"giants": {"name":"Титаны", "race":"Орки", "kind":Kind.BARRACKS, "art":30, "tier":4, "price":10,
		"unit":"Титан", "attack":4, "hp":18, "count":1, "change":{"period":"battle","stat":"hp","step":-3,"limit":6}},
	"guards": {"name":"Гвардия", "race":"Люди", "kind":Kind.BARRACKS, "art":31, "tier":3, "price":8,
		"unit":"Гвардеец", "attack":2, "hp":4, "count":1, "change":{"period":"battle","stat":"hp","step":2,"limit":12}},
	"looters": {"name":"Мародёры", "race":"Орки", "kind":Kind.BARRACKS, "art":32, "tier":1, "price":3,
		"unit":"Мародёр", "attack":1, "hp":3, "count":1},
	"axes": {"name":"Топорщики", "race":"Орки", "kind":Kind.BARRACKS, "art":1, "tier":1, "price":3,
		"unit":"Орк с топором", "attack":2, "hp":3, "count":1},
	"swords": {"name":"Мечники", "race":"Люди", "kind":Kind.BARRACKS, "art":3, "tier":1, "price":2,
		"unit":"Мечник", "attack":1, "hp":2, "count":1},
	"band": {"name":"Дружина", "race":"Орки", "kind":Kind.BARRACKS, "art":9, "tier":2, "price":5,
		"unit":"Налётчик", "attack":1, "hp":2, "count":2},
	"knights": {"name":"Рыцари", "race":"Люди", "kind":Kind.BARRACKS, "art":10, "tier":3, "price":7,
		"unit":"Рыцарь", "armor":4, "attack":2, "hp":5, "count":1},
	"pikes": {"name":"Пикинёры", "race":"Люди", "kind":Kind.BARRACKS, "art":15, "tier":3, "price":8,
		"unit":"Пикинёр", "armor":1, "attack":1, "hp":3, "count":3},
	"berserk": {"name":"Берсерки", "race":"Орки", "kind":Kind.BARRACKS, "art":14, "tier":4, "price":11,
		"unit":"Берсерк", "attack":3, "hp":5, "count":2},
	"brute": {"name":"Громила", "race":"Орки", "kind":Kind.BARRACKS, "art":17, "tier":5, "price":16,
		"unit":"Громила", "armor":5, "attack":4, "hp":18, "count":1},
	"champion": {"name":"Чемпионы", "race":"Люди", "kind":Kind.BARRACKS, "art":19, "tier":6, "price":24,
		"unit":"Чемпион", "armor":6, "attack":4, "hp":12, "count":2},
	"forge": {"name":"Кузница", "race":"Люди", "kind":Kind.FORGE, "art":2, "tier":1, "price":3},
	"foundry": {"name":"Литейная", "race":"Орки", "kind":Kind.FORGE, "art":11, "tier":2, "price":4},
	"fire": {"name":"Поджог", "race":"Орки", "kind":Kind.ARROWS, "art":4, "tier":1, "price":2},
	"steel": {"name":"Доспехи", "race":"Люди", "kind":Kind.ARMOR, "art":6, "tier":2, "price":3},
	"haste": {"name":"Беглый огонь", "race":"Люди", "kind":Kind.HASTE, "art":12, "tier":1, "price":2},
}
const COLUMNS = 5
const ROW_SIZE = COLUMNS * 2
const SLOT_COUNT = ROW_SIZE * 2
const LIFE = 10
const MAX_TOWER = 2
const MAX_BARRACKS = 3
const INCOME = 5
const UPGRADE_DISCOUNT := 2
const MIN_UPGRADE_PRICE := 1
const GOLD_CAP = 10
const KEEP_REWARD := 2
const CASTLE_PRICES := [7,10,16,24,34]
const BLAST_RADIUS := 84
const CHAIN_RANGE := 110
const MAX_CASTLE = GOLD_CAP - INCOME + 1
const REFRESH_PRICE = 1
const NAMES = ["Бран", "Рогнар", "Эдрик", "Громм", "Альрик", "Торгар"]
const OPENING = ["watch", "volcano", "looters", "recruits", "runners", "haste"]
const TRAVEL = 5.0
const SPACING = 0.17
# Combat resolves at firing time. Keep a defeated model until its projectile arrives.
const FLIGHT = {"watch":0.105, "totem":0.145, "ballista":0.12, "cannon":0.19, "arcane":0.13, "storm":0.0, "brazier":0.15, "repeater":0.095,
	"grave":0.13,"shroud":0.13,"lich":0.13,"volcano":0.15, "crystal":0.13, "scatter":0.095, "kiln":0.145}

# Combat rolls are independent of shop shuffles, bot decisions and visuals.
var combat_rng := RandomNumberGenerator.new()
var phase := Phase.MENU
var round_no := 0
var gold := 0
var loot_pending := false
var loot_paid := false
var paid_bonus := 0
var breaches := {}
var kills := {}
var kill_gold := {}
var total_rewards := 0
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
			if CARDS[key].race != "Нежить" and CARDS[key].kind == (Kind.TOWER if defend else Kind.BARRACKS) and CARDS[key].tier <= tier:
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

static func building(key: String, level := 1, tower_cap := MAX_TOWER) -> Dictionary:
	if CARDS[key].kind == Kind.TOWER:
		level = mini(level,tower_cap)
	elif CARDS[key].kind == Kind.BARRACKS:
		level = mini(level,MAX_BARRACKS)
	return {"id":key, "level":level, "battles":0, "armor":0, "haste":0, "fire":0}

static func castle_health(level: int) -> int:
	return LIFE + level * (level + 1) / 2 - 1

func max_hp(side: int) -> int:
	return castle_health(castle if side == 0 else opponent.get("castle",1))

func reinforcement_count() -> int:
	if wave < REINFORCEMENT_WAVE:
		return 0
	return mini(10,1+(wave-REINFORCEMENT_WAVE)/REINFORCEMENT_INTERVAL)

func reinforcement_stats(side: int) -> Dictionary:
	var stats := unit_stats(side,"champion")
	# Increase durability even after the column reaches its maximum length.
	stats.hp += 4 * maxi(0,wave-REINFORCEMENT_WAVE)
	return stats

func income() -> int:
	return mini(GOLD_CAP, INCOME + castle - 1)

static func castle_price(level: int, reduction: int) -> int:
	return maxi(MIN_UPGRADE_PRICE, CASTLE_PRICES[level-1] - reduction) if level < MAX_CASTLE else 0

func upgrade_price() -> int:
	return castle_price(castle,discount)

func advance_discount():
	if castle < MAX_CASTLE:
		discount = mini(discount + UPGRADE_DISCOUNT, CASTLE_PRICES[castle-1] - MIN_UPGRADE_PRICE)

func upgrade_castle() -> bool:
	if phase != Phase.PREPARE or castle >= MAX_CASTLE or gold < upgrade_price():
		return false
	gold -= upgrade_price()
	castle += 1
	hp[0] = max_hp(0)
	discount = 0
	return true

func sale_value(slot: int) -> int:
	var item = boards[0].get(slot)
	if item == null:
		return 0
	var refund := maxi(1,floori(CARDS[item.id].price * 0.3))
	return mini(maxi(0,GOLD_CAP - gold),refund)

func sell(slot: int) -> bool:
	var value := sale_value(slot)
	if phase != Phase.PREPARE or value <= 0:
		return false
	gold += value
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
		advance_discount()
		rival = (rival + 1) % rivals.size()
		while rivals[rival].honor <= 0:
			rival = (rival + 1) % rivals.size()
	boards[1] = enemy_board(rival,sample)
	opponent = rivals[rival]
	round_no += 1
	phase = Phase.PREPARE
	hp = [max_hp(0), max_hp(1)]
	collect_income()
	selected = -1
	shop = OPENING.duplicate() if round_no == 1 else offers()

# Credit only the last life. The bounty was fixed at spawn, before armor loss.
func credit_kill(side: int, unit: Dictionary, event: Dictionary):
	kills[side] = kills.get(side,0) + 1
	kill_gold[side] = kill_gold.get(side,0) + unit.bounty
	event.bounty = unit.bounty

func combat_bonus(side: int) -> int:
	return (KEEP_REWARD if breaches.has(side) else 0) + kill_gold.get(side,0)

func pending_bonus() -> int:
	return combat_bonus(0) + int(loot_pending)

func collect_income():
	paid_bonus = pending_bonus()
	total_rewards += paid_bonus
	loot_paid = loot_pending
	loot_pending = false
	gold = income() + paid_bonus

# In a duel several waves share a single preparation and a single payout.
func begin_combat():
	kill_gold.clear()
	kills.clear()
	breaches.clear()

func offers() -> Array:
	var deck := CARDS.keys().filter(func(id): return available(id))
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

func trait_description(_key: String) -> String:
	return ""

func preparation_wave() -> int:
	return 1

func turn_title() -> String:
	return "Раунд %d" % round_no

func battle_title() -> String:
	return "В бой"

func tower_limit() -> int:
	return MAX_TOWER

func affiliation(key: String) -> String:
	return CARDS[key].race

func available(key: String) -> bool:
	return CARDS[key].tier <= castle and CARDS[key].race != "Нежить" and CARDS[key].kind != Kind.REPAIR

func can_buy(index: int) -> bool:
	if phase != Phase.PREPARE or index < 0 or index >= shop.size() or shop[index] == "":
		return false
	var card = CARDS[shop[index]]
	return card.price <= gold and available(shop[index])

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
	if phase != Phase.PREPARE:
		return false
	if from_shop:
		if not can_buy(index):
			return false
	elif index < 0 or index >= hand.size():
		return false
	var key = shop[index] if from_shop else hand[index]
	var kind = CARDS[key].kind
	if kind == Kind.REPAIR:
		return can_repair(slot)
	if slot < 0 or slot >= SLOT_COUNT:
		return false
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
		Kind.TOWER: return current.level < tower_limit()
		Kind.BARRACKS: return current.level < MAX_BARRACKS
	return true

func can_repair(_slot: int) -> bool:
	return false

func place(slot: int) -> bool:
	return play_card(slot,selected,false)

func play_card(slot: int, index: int, from_shop: bool) -> bool:
	if not can_play(slot,index,from_shop):
		return false
	if from_shop:
		if not buy(index):
			return false
		index = selected
	resolve_card(slot,hand.pop_at(index))
	selected = -1
	return true

func resolve_card(slot: int, key: String):
	var current = boards[0].get(slot)
	if current == null:
		boards[0][slot] = building(key)
	else:
		match CARDS[key].kind:
			Kind.ARMOR: current.armor += 1
			Kind.HASTE: current.haste = 1
			Kind.ARROWS: current.fire = 1
			_: current.level += 1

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
	var forge := bonus(side,"forge")
	var foundry := bonus(side,"foundry")
	var bounty: int = card.tier + level - 1 + armor + forge + foundry
	if card.has("change") and card.change.step > 0:
		var stat: String = card.change.stat
		bounty += roundi((stat_value(key,stat,number)-card[stat])/card.change.step)
	return {"damage":int(stat_value(key,"attack",number)) + level - 1 + forge,
		"speed":int(stat_value(key,"speed",number)), "bounty":bounty,
		"hp":int(stat_value(key,"hp",number)) + level - 1 + foundry, "armor":card.get("armor",0) + armor * 2}

static func tower_damage(key: String, level: int, fire := 0, number := 1) -> int:
	return int(stat_value(key,"damage",number)) + level - 1 + fire

# Roll around the age-adjusted base. Upgrades shift both ends by +1.
static func damage_range(key: String, level: int, fire := 0, number := 1, armor := false) -> Vector2i:
	var base := tower_damage(key,1,0,number)
	var nominal := armor_damage(key,level,fire,number) if armor else tower_damage(key,level,fire,number)
	return Vector2i(nominal-int(base > 1),nominal+1)

static func has_upgrade(key: String, level: int, effect: String) -> bool:
	var index: int = TOWER_UPGRADES[key].find(effect)
	return index >= 0 and index < level - 1

static func tower_radius(key: String, level: int) -> int:
	return CARDS[key].radius + (RANGE_GAIN if has_upgrade(key,level,"reach") else 0)

static func armor_damage(key: String, level: int, fire := 0, number := 1) -> int:
	var damage := tower_damage(key,level,fire,number)
	if CARDS[key].has("pierce"):
		damage = CARDS[key].pierce + level - 1 + fire
	return damage + (ARMOR_GAIN if has_upgrade(key,level,"rend") else 0)

static func target_count(key: String, level: int) -> int:
	var count := 1
	match CARDS[key].get("mode","front"):
		"chain": count = 3
		"blast": count = 2 if key == "volcano" else 3
		"twin": count = 2
	if has_upgrade(key,level,"blast"):
		count = 2
	return count + int(has_upgrade(key,level,"extra"))

static func effect_radius(key: String, level: int) -> int:
	if CARDS[key].get("mode") == "chain":
		return CHAIN_RANGE + (CHAIN_GAIN if has_upgrade(key,level,"link") else 0)
	if CARDS[key].get("mode") == "blast" or has_upgrade(key,level,"blast"):
		return BLAST_RADIUS + (BLAST_GAIN if has_upgrade(key,level,"wide") else 0)
	return 0

# Build the same attack profile for duels, ring battles and gate sentries.
func add_tower(side: int, slot: int, pos: Vector3, item: Dictionary):
	var key: String = item.id
	var level: int = item.level
	var number := period(item,wave)
	shots.append({"side":side,"slot":slot,"key":key,"fire":item.fire,
		"damage":tower_damage(key,level,item.fire,number),
		"pierce":armor_damage(key,level,item.fire,number),
		"flight":FLIGHT[key],"position":pos,"radius":tower_radius(key,level),
		"targets":target_count(key,level),"reach":effect_radius(key,level),
		"spread":damage_range(key,level,item.fire,number),"crit":CARDS[key].get("crit",0),
		"opening":has_upgrade(key,level,"opening"),"finish":has_upgrade(key,level,"finish"),
		"interval":1.0/rate(key,item.haste,number,level),"ready":0.0})

# One independent roll per volley. Never change the tower's base profile.
func roll_volley(shot: Dictionary) -> Dictionary:
	if shot.slot == -2:
		return shot
	var rolled := shot.duplicate()
	var roll := combat_rng.randi_range(0,99)
	var spread: Vector2i = shot.spread
	var offset := 0
	if spread.x == shot.damage:
		offset = int(roll < 10)
	elif roll < 25:
		offset = -1
	elif roll >= 75:
		offset = 1
	rolled.damage += offset
	rolled.pierce += offset
	rolled.critical = shot.crit > 0 and combat_rng.randi_range(0,99) < shot.crit
	return rolled

static func strike(unit: Dictionary, shot: Dictionary):
	var absorbed := mini(unit.armor,shot.pierce)
	unit.armor -= absorbed
	# Carry only the unused fraction of the hit into health.
	unit.hp -= int(shot.damage * (shot.pierce - absorbed) / shot.pierce)

static func firing_mode(shot: Dictionary) -> String:
	# The keep borrows a projectile appearance, never a tower ability.
	return "front" if shot.slot == -2 else CARDS[shot.key].get("mode","front")

static func priority(mode: String, unit: Dictionary) -> int:
	match mode:
		"weak": return -unit.hp
		"strong": return unit.hp
		"armor": return unit.armor
	return 0

# Candidates are living enemies inside the firing radius. Lock the whole
# volley before applying any damage, with frontmost first on priority ties.
static func volley(shot: Dictionary, candidates: Array) -> Array:
	var mode := firing_mode(shot)
	candidates.sort_custom(func(a,b):
		var pa := priority(mode,a.unit)
		var pb := priority(mode,b.unit)
		if pa == pb and a.progress == b.progress:
			return a.unit.start < b.unit.start
		return a.progress > b.progress if pa == pb else pa > pb)
	var targets := [candidates.pop_front()]
	var limit: int = shot.get("targets",1)
	if limit == 1:
		return targets
	if shot.reach == 0:
		targets.append_array(candidates.slice(0,limit-1))
	else:
		var reach: int = shot.reach
		while targets.size() < limit:
			var center: Vector3 = targets.back().point if mode == "chain" else targets.front().point
			var closest := -1
			var best := float(reach*reach)
			for i in candidates.size():
				var distance := center.distance_squared_to(candidates[i].point)
				if distance <= best:
					closest = i
					best = distance
			if closest == -1:
				break
			targets.append(candidates.pop_at(closest))
	return targets

static func hit_event(shot: Dictionary, targets: Array, index: int) -> Dictionary:
	var event := {}
	var hit := shot
	var mode := firing_mode(shot)
	var victim = targets[index].unit
	var blast: bool = mode != "chain" and shot.get("reach",0) > 0
	if index > 0:
		# Auxiliary hits share a cooldown and cannot hit the primary again.
		var shift := index if mode == "chain" else 1
		hit = {"damage":maxi(1,shot.damage >> shift),"pierce":maxi(1,shot.pierce >> shift)}
		if mode == "chain":
			event.origin = targets[index-1].point + Vector3.UP*17
		elif blast:
			event.splash = true
	elif blast:
		event.blast_radius = shot.reach
	var bonus_damage := 0
	if shot.get("opening",false) and victim.hp == victim.max_hp:
		bonus_damage = 1
	if shot.get("finish",false) and victim.hp*2 <= victim.max_hp:
		bonus_damage = 2
	if bonus_damage > 0:
		hit = {"damage":hit.damage+bonus_damage,"pierce":hit.pierce+bonus_damage}
	# Resolve the critical after falloff and conditional perks, before armor.
	if shot.get("critical",false):
		hit = {"damage":hit.damage*2,"pierce":hit.pierce*2}
		if index == 0:
			event.critical = true
	strike(victim,hit)
	return event

static func rate(key: String, haste: int, number := 1, level := 1) -> float:
	var multiplier := 1.0 + RATE_PERCENT / 100.0 if has_upgrade(key,level,"tempo") else 1.0
	return stat_value(key,"rate",number) * multiplier * (1.0 + 0.5 * haste)

func changing_value(side: int, key: String, number: int, level := 1, haste := 0, fire := 0) -> float:
	match CARDS[key].change.stat:
		"hp": return unit_stats(side,key,level,0,number).hp
		"attack": return unit_stats(side,key,level,0,number).damage
		"damage": return tower_damage(key,level,fire,number)
		"rate": return rate(key,haste,number,level)
		_: return stat_value(key,"speed",number)

func start():
	if phase != Phase.PREPARE:
		return
	selected = -1
	phase = Phase.BATTLE
	begin_combat()
	wave = 0
	next_wave()

func spawn_duelist(side: int, n: int, key: String, level: int, stats: Dictionary):
	troops.append({"side":side,"id":key,"level":level,"bounty":stats.bounty,"hp":stats.hp,"armor":stats.armor,
		"max_armor":stats.armor,"max_hp":stats.hp,"travel":TRAVEL*100.0/stats.speed,
		"damage":stats.damage,"start":n*SPACING,"arrived":false,"vanish":0.0})

func next_wave() -> Array:
	var events := []
	wave += 1
	time = 0.0
	troops.clear()
	shots.clear()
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
					spawn_duelist(side,n,item.id,item.level,stats)
					n += 1
		for j in reinforcement_count():
			spawn_duelist(side,n+j,"champion",1,reinforcement_stats(side))
		for slot in SLOT_COUNT:
			if not defense(slot) or not boards[side].has(slot):
				continue
			add_tower(side,slot,slot_position(side,slot),boards[side][slot])
	return events

func step(delta: float) -> Array:
	var events := []
	if phase != Phase.BATTLE:
		return events
	time += delta
	# Faster units can pass earlier spawns.
	for shot in shots:
		if time < shot.ready:
			continue
		var candidates := []
		for i in troops.size():
			var unit = troops[i]
			if unit.side == shot.side or unit.hp <= 0 or unit.arrived:
				continue
			var progress: float = (time-unit.start)/unit.travel
			if progress < 0 or progress >= 1:
				continue
			var point := path(unit.side,progress)
			point.y = 0
			if point.distance_squared_to(shot.position) <= shot.radius * shot.radius:
				candidates.append({"index":i,"unit":unit,"point":point,"progress":progress})
		if candidates.is_empty():
			continue
		shot.ready = time + shot.interval
		var targets := volley(shot,candidates)
		var rolled := roll_volley(shot)
		for j in targets.size():
			var event := hit_event(rolled,targets,j)
			var victim = targets[j].unit
			var progress: float = targets[j].progress
			var flight := minf(shot.flight,victim.travel*(1.0-progress))
			if victim.hp <= 0:
				victim.death_at = time + flight
				victim.vanish = victim.death_at + 0.58
				credit_kill(shot.side,victim,event)
			var point_of_impact := path(victim.side,progress + flight/victim.travel) + Vector3.UP * 17
			event.merge({"slot":shot.slot, "side":shot.side, "target":targets[j].index, "end":point_of_impact, "flight":flight})
			events.append(event)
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
		if unit.damage > 0 and hp[side] > 0:
			breaches[unit.side] = true
			if unit.side == 0 and unit.id == "looters":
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

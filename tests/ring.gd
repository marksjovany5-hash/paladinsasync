extends SceneTree
const Ring = preload("res://game/ring_match.gd")
const Pool = preload("res://game/pool.gd")

func _initialize():
	seed(9901)
	geometry()
	races()
	upgrade_prices()
	defences()
	volleys()
	tower_upgrades()
	free_movement()
	rewards()
	gate_sentries()
	repair()
	reinforcements()
	revive()
	winner()
	for i in 3:
		full_game(i)
	print("OK: circuit, all shops, tower ranks, gates, repairs, reinforcements, skeletons, victory and spectators")
	quit()

func geometry():
	var c = Ring.Circuit.new()
	var previous_radius := 9999.0
	for n in range(8,1,-1):
		c.rebuild(range(n))
		assert(c.radius < previous_radius)
		previous_radius = c.radius
		assert(c.following(n-1)==0 and c.previous(0)==n-1)
		for side in n:
			assert(c.lane(side,0).is_equal_approx(c.local(side,c.KEEP,0)))
			assert(c.lane(side,c.length).is_equal_approx(c.local(c.following(side),-c.KEEP,0)))
			var p = c.lane(side,0)
			for j in range(1,201):
				var q = c.lane(side,c.length*j/200.0)
				assert(p.cross(q).y>0 and p.distance_to(q) < c.length/199)
				p = q
			for k in 20:
				var pos: Vector3 = c.bases[side].affine_inverse()*c.slot(side,k)
				assert(absf(pos.x) < c.WALL-40 and absf(pos.z) < c.EDGE-40)

func races():
	for race in 3:
		var g = Ring.new()
		g.choose(race)
		assert(g.alive.size()==8 and g.shop.size()==6 and g.wave==1)
		for key in g.shop:
			assert(g.eligible(key,0))
		for level in range(1,7):
			g.castle = level
			for j in 20:
				var offer = g.offers()
				assert(offer.size()==6)
				for key in offer:
					assert(g.eligible(key,0) and g.CARDS[key].tier<=level)
		g.shop[0] = ["axes","bones","swords"][race]
		assert(not g.can_buy(0))
		assert(g.unit_stats(0,"swords").armor == 1 and g.unit_stats(0,"mercs").armor == 0)
		g.hand = ["watch","watch","watch","watch","watch","watch"]
		assert(not g.play_card(-1,0,false) and not g.play_card(20,0,false))
		assert(not g.play_card(5,0,false))
		for level in range(1,6):
			assert(g.play_card(0,0,false) and g.boards[0][0].level==level)
		assert(not g.play_card(0,0,false))
		var data = JSON.parse_string(JSON.stringify(Pool.pack_board("1234567890123456",3,g.boards[0],1)))
		assert(not Pool.valid(data))
		data.race = float(race)
		assert(Pool.valid(data) and Pool.unpack_board(data).board[0].level==5)
		data.slots[0].id = "grave" if race != 2 else "totem"
		assert(not Pool.valid(data))

func blank(race):
	var g = Ring.new()
	g.combat_rng.seed = 71
	g.choose(race)
	for board in g.boards:
		board.clear()
	return g

func play_wave(g):
	for tick in 2100:
		if g.phase==Ring.Phase.RESULT:
			return
		g.step(1.0/60)
	assert(false,"Wave timed out")

func upgrade_prices():
	var g = blank(0)
	for cost in [7,5,3,1,1]:
		assert(g.upgrade_price()==cost)
		g.phase = Ring.Phase.RESULT
		g.prepare()
	g.gold = 0
	assert(not g.upgrade_castle())
	g.gold = 1
	assert(g.upgrade_castle() and g.gold==0)
	for cost in [10,8,6,4,2,1,1]:
		assert(g.upgrade_price()==cost)
		g.phase = Ring.Phase.RESULT
		g.prepare()

func defences():
	var g = blank(1)
	g.boards[0][5] = Ring.building("axes")
	g.start()
	assert(g.shots.size()==24)
	for shot in g.shots:
		if shot.slot == -2:
			assert(is_same(g.roll_volley(shot),shot))
		else:
			assert(shot.spread == Vector2i(1,2) and shot.crit == 0)
	# Isolate the keep. One axe fighter must stay for five gate hits,
	# advance through the breach and exchange multiple hits with the keep.
	g.shots = g.shots.filter(func(s): return s.slot == -2)
	var blows := []
	var returns := 0
	var u = g.troops[0]
	for tick in 1200:
		for event in g.step(1.0/60):
			if event.has("hit"):
				blows.append(event.gate)
				assert(u.swing >= 0)
				assert(absf(fposmod(g.time-u.swing,g.SWING)-g.CONTACT)<0.018)
			if event.has("shot"):
				assert(event.shot.side==1 and event.shot.slot==-2)
				assert(g.gates[1].hp==0 and g.unit_position(u).distance_to(event.shot.position)<=g.KEEP_RANGE)
				returns += 1
		if g.phase==Ring.Phase.RESULT:
			break
	assert(g.phase==Ring.Phase.RESULT and g.time>=u.vanish and u.hp==0)
	assert(returns==3 and blows==[true,true,true,true,true,false,false,false])
	assert(g.keep_hits==6 and g.gate_hits==15 and g.hp[1]==14)
	g.prepare()
	g.boards[0].clear()
	g.boards[0][5] = Ring.building("looters")
	g.gates[1] = {"hp":0,"armor":0} # Keep the route open even if the bot repaired it.
	for side in range(1,8):
		g.boards[side].clear()
	g.start()
	g.shots = g.shots.filter(func(s): return s.slot == -2)
	play_wave(g)
	assert(g.hp[1]==11 and g.loot_pending)
	g.prepare()
	assert(g.gold==8 and g.hp[1]==g.max_hp(1)-9)
	g.hp[0] = 7
	assert(g.upgrade_castle() and g.hp[0]==9)
	g.start()
	assert(g.shots.filter(func(s): return s.slot == -1).size()==2*g.alive.size())
	var gates = blank(0)
	gates.gates[1] = {"armor":0,"hp":1}
	gates.impact(1,14,0,[])
	assert(gates.gates[1].hp==0 and gates.hp[1]==20)

func free_movement():
	var g = blank(0)
	for i in 5:
		g.boards[0][5+i] = Ring.building("runners" if i == 2 else "swords")
	g.start()
	g.shots.clear()
	g.gates[1].hp = 500
	# The third spawn overtakes the first even when the second is reviving.
	g.troops[1].hp = 0
	g.troops[1].rising = 2.0
	for i in 110:
		g.step(1.0/60)
	assert(g.troops[2].distance > g.troops[0].distance)
	assert(g.troops[3].distance > g.troops[1].distance)
	for gated in [true,false]:
		if not gated:
			g.gates[1] = {"hp":0,"armor":0}
			g.hp[1] = 500
		for i in 360:
			g.step(1.0/60)
		var positions := []
		for u in g.troops:
			assert(u.distance == g.siege_position(gated) and u.swing >= 0 and u.gate == gated)
			assert(not positions.has(g.unit_position(u)))
			positions.append(g.unit_position(u))
		var hits: int = g.gate_hits if gated else g.keep_hits
		for i in 54:
			g.step(1.0/60)
		assert((g.gate_hits if gated else g.keep_hits)-hits == 5)

func tower_upgrades():
	var g = blank(0)
	var count := 0
	for key in Ring.CARDS:
		if Ring.CARDS[key].kind != Ring.Kind.TOWER:
			continue
		count += 1
		var tower := Ring.building(key)
		g.shots.clear()
		g.add_tower(0,0,Vector3.ZERO,tower)
		var prev = g.shots.back()
		for level in range(2,g.tower_limit()+1):
			tower.level = level
			g.add_tower(0,0,Vector3.ZERO,tower)
			var shot = g.shots.back()
			assert(shot.damage == prev.damage+1)
			match Ring.TOWER_UPGRADES[key][level-2]:
				"reach": assert(shot.radius == prev.radius+16)
				"tempo": assert(is_equal_approx(shot.interval,prev.interval/1.15))
				"rend": assert(shot.pierce == prev.pierce+3)
				"blast": assert(shot.reach == 84 and shot.targets == 2)
				"wide": assert(shot.reach == prev.reach+24)
				"link": assert(shot.reach == prev.reach+35)
				"extra": assert(shot.targets == prev.targets+1)
				"opening": assert(shot.opening and not prev.opening)
				"finish": assert(shot.finish and not prev.finish)
				_: assert(false,"Unknown upgrade")
			var candidates := []
			for i in 5:
				candidates.append({"unit":{"hp":50,"armor":0,"max_hp":100},"progress":5-i,"point":Vector3.RIGHT*i*12})
			var targets := Ring.volley(shot,candidates)
			assert(targets.size() == shot.targets)
			var e = Ring.hit_event(shot,targets,0)
			assert(targets[0].unit.hp == 50-shot.damage-(2 if shot.finish else 0))
			targets[0].unit.hp = 100
			Ring.hit_event(shot,targets,0)
			assert(targets[0].unit.hp == 100-shot.damage-int(shot.opening))
			if shot.reach and key != "storm":
				assert(e.blast_radius == shot.reach)
				assert(Ring.hit_event(shot,targets,1).splash)
			prev = shot
	assert(count == 15)

func volleys():
	# Point spacing allows a chain to travel farther than a single blast.
	for key in ["arcane","scatter","cannon","volcano","storm","totem","grave","lich","shroud","ballista"]:
		var g = blank(0)
		g.boards[0][0] = Ring.building(key)
		for i in 4:
			g.boards[7][5+i] = Ring.building("axes")
		g.start()
		var shot = g.shots.filter(func(s): return s.slot == 0)[0]
		var candidates := []
		for i in 4:
			var u = g.troops[i]
			u.hp = [10,8,15,11][i]
			u.armor = 3 if i == 3 else 0
			candidates.append({"unit":u,"point":Vector3.RIGHT*[0,50,80,165][i],"progress":4-i})
		var targets = Ring.volley(shot,candidates)
		var primary := {"totem":2,"grave":1,"lich":1,"shroud":3,"ballista":3}
		assert(is_same(targets[0].unit,g.troops[primary.get(key,0)]))
		var count := 1 if primary.has(key) else (3 if key in ["storm","cannon"] else 2)
		assert(targets.size() == count)
		for j in count:
			var e = Ring.hit_event(shot,targets,j)
			if j == 0:
				continue
			assert(is_same(targets[j].unit,g.troops[j]))
			assert(e.has("origin") == (key=="storm"))
			assert(e.has("splash") == (key in ["cannon","volcano"]))
			assert(g.troops[j].hp == [10,8,15][j] - (2 if key=="storm" and j==1 else 1))
		if key in ["storm","cannon"]:
			candidates = [{"unit":g.troops[0],"point":Vector3.ZERO,"progress":3},
				{"unit":g.troops[1],"point":Vector3.RIGHT*80,"progress":2},
				{"unit":g.troops[2],"point":Vector3.RIGHT*165,"progress":1}]
			assert(Ring.volley(shot,candidates).size() == (3 if key=="storm" else 2))

func rewards():
	var g = blank(0)
	g.impact(1,20,0,[])
	assert(g.pending_bonus()==0) # Broken gate alone.
	g.impact(1,0,0,[])
	assert(g.pending_bonus()==0)
	for i in 3:
		g.impact(1,1,0,[])
	assert(g.pending_bonus()==2 and g.combat_bonus(1)==0)
	# Pay every kill once, and pay nothing for an empty lane.
	for n in [2,5,0]:
		for b in g.boards:
			b.clear()
		for i in n:
			g.boards[7][i+5] = Ring.building("swords")
		g.start()
		play_wave(g)
		assert(g.kills.get(0,0)==n)
		assert(g.pending_bonus()==n)
		g.prepare()
		assert(g.gold==5+n)
	assert(g.total_rewards==7)
	# Same base card, different barracks ranks and support stacks.
	var boosted = blank(0)
	boosted.boards[7][5] = Ring.building("knights",2)
	boosted.boards[7][5].armor = 2
	boosted.boards[7][6] = Ring.building("forge",2)
	boosted.boards[7][7] = Ring.building("foundry")
	assert(boosted.unit_stats(7,"knights").bounty==6)
	assert(boosted.unit_stats(7,"knights",3,2).bounty==10)
	assert(boosted.unit_stats(7,"guards",1,0,8).bounty==10)
	boosted.start()
	assert(boosted.troops[0].bounty==9)
	boosted.shots = [boosted.shots[0]]
	boosted.shots[0].radius = 3000
	boosted.shots[0].damage = 50
	boosted.shots[0].pierce = 50
	play_wave(boosted)
	assert(boosted.kill_gold=={0:9} and boosted.kills=={0:1})
	boosted.prepare()
	assert(boosted.gold==14 and boosted.paid_bonus==9)

func gate_sentries():
	for number in [1,3,15]:
		var g = blank(0)
		g.wave = number
		for i in 3:
			g.boards[7][5+i] = Ring.building("axes")
		assert(g.gates[0]=={"hp":12,"armor":3})
		g.start()
		var towers = g.shots.filter(func(s): return s.side==0 and s.slot==-1)
		assert(towers.size()==2 and g.boards[0].is_empty())
		for i in 2:
			var tower = towers[i]
			assert(tower.key=="watch" and tower.damage==1 and tower.radius==Ring.CARDS.watch.radius)
			assert(is_equal_approx(tower.interval,1.0/Ring.CARDS.watch.rate))
			assert(tower.position==g.circuit.local(0,-Ring.Circuit.WALL,Ring.Circuit.SENTRY_OFFSETS[i]))
		var fired := {}
		for tick in 360:
			for event in g.step(1.0/60):
				if event.has("shot") and event.shot.side==0 and event.shot.slot==-1:
					fired[event.shot.position] = true
		assert(fired.size()==2)
		if number==3:
			play_wave(g)
			assert(g.gates[0].hp>=3 and g.hp[0]==g.max_hp(0))

func repair():
	for race in 3:
		var g = blank(race)
		assert(g.eligible("repair",0) and g.affiliation("repair")=="Нейтральная")
		assert(range(100).any(func(_i): return "repair" in g.offers()))
		g.shop[0] = "repair"
		assert(not g.play_card(g.GATE_SLOT,0,true) and g.gold==5)
		g.gates[0].armor = 1
		assert(not g.play_card(5,0,true) and g.gold==5)
		assert(g.play_card(g.GATE_SLOT,0,true) and g.gold==3)
		assert(g.repaired and g.gates[0]==g.intact_gate() and g.boards[0].is_empty())
		g.gates[0] = {"hp":0,"armor":0}
		g.hp[0] = 7
		g.hand = ["repair","repair"]
		assert(g.play_card(g.GATE_SLOT,0,false) and g.gates[0]==g.intact_gate())
		assert(g.hp[0]==7 and g.hand==["repair"] and not g.play_card(g.GATE_SLOT,0,false))
		g.start()
		assert(not g.play_card(g.GATE_SLOT,0,false))
		play_wave(g)
		g.prepare()
		assert(not g.repaired and g.hand==["repair"])

func reinforcements():
	var g = blank(0)
	g.alive = [0,3,7]
	g.circuit.rebuild(g.alive)
	g.gates[0].armor = 1
	g.gates[3] = {"hp":0,"armor":0}
	for number in [5,10,14,15,16,17]:
		g.wave = number
		g.phase = Ring.Phase.PREPARE
		g.start()
		assert(g.troops.is_empty())
		play_wave(g)
		assert(g.hp[3]==20 and g.gates[0].armor==1 and g.received==0)
	g.boards[0][5] = Ring.building("swords")
	var counts := {18:1,19:1,20:1,21:1,22:2,25:2,26:3,29:3,30:4,53:9,54:10,58:10}
	for number in counts:
		g.wave = number
		g.phase = Ring.Phase.PREPARE
		g.start()
		var n: int = counts[number]
		assert(g.troops.size()==3*n+1 and g.troops[0].id=="swords")
		for side in g.alive:
			var extra = g.troops.filter(func(u): return u.side==side and u.id=="champion")
			assert(extra.size()==n and extra[0].target==g.circuit.following(side))
			assert(extra[0].hp==12+4*(number-18) and extra[0].armor==6)
			assert(extra[0].start==(0.24 if side==0 else 0.0))
	play_wave(g)
	assert(g.finished())

func revive():
	var g = blank(2)
	g.boards[0][5] = Ring.building("bones")
	g.start()
	var shot = g.shots[0]
	shot.side = 1
	shot.damage = 10
	shot.radius = 3000
	shot.interval = 0.8
	g.shots = [shot]
	var rises := 0
	var kills := 0
	for i in 200:
		for e in g.step(1.0/60):
			rises += int(e.has("rise"))
			kills += int(e.get("dead",false))
	assert(kills==2 and rises==1 and g.phase==Ring.Phase.RESULT)
	assert(g.kills == {1:1} and g.kill_gold == {1:1})
	assert(g.gates[1].armor==3)

func winner():
	var g = blank(0)
	g.hp[1]=0
	g.hp[2]=0
	g.finish_wave([])
	g.prepare()
	assert(g.alive.size()==6 and g.circuit.following(0)==3)
	g.hp.fill(0)
	g.damage_done[4] = 99
	g.finish_wave([])
	assert(g.alive==[4] and g.finished() and g.hp[4]==1)

func full_game(race):
	var g := Ring.new()
	g.rng.seed = 5+race
	g.combat_rng.seed = 50+race
	g.choose(race)
	while not g.finished() and g.wave<35:
		if g.phase == Ring.Phase.RESULT:
			g.prepare()
		if 0 in g.alive:
			if g.wave%3==0:
				g.upgrade_castle()
			for i in g.shop.size():
				for slot in 20:
					if g.play_card(slot,i,true):
						break
		g.start()
		play_wave(g)
	assert(g.finished() and g.eliminated.size()==7)
	print("Faction ",race,". Winner seat ",g.alive[0]," after ",g.wave," waves")

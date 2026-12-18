extends "res://game/hud.gd"

const CASTLE_ART = preload("res://art/castles.png")
const RACE_TINT = [Color("73caff"),Color("ffae65"),Color("c8a0ff")]
const RACE_NAMES = Rules.FACTIONS
const TEAL = Color("8ff1d4")
const PANEL = Color("172933f5")
var speed := 1

func _gui_input(event):
	if game.phase == Phase.PREPARE and (field.focus != 0 or 0 not in game.alive):
		if event is InputEventMouseMotion:
			pointer = event.position
			queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			for hit in hits:
				if hit.rect.has_point(event.position):
					action.emit(hit.command,hit.index)
					break
		return
	super(event)

func effect(event):
	field.show_event(event,game,speed)
	if event.has("critical"):
		effects.append({"at":event.end,"critical":true,"age":-event.shot.flight/speed,"life":0.65})
	if event.has("hit"):
		for fx in effects:
			if fx.get("side",-1) == event.side and fx.gate == event.gate and fx.age < 0.43:
				fx.damage += event.hit
				fx.broken = event.broken
				fx.age = 0.0
				return
		effects.append({"side":event.side,"gate":event.gate,"damage":event.hit,"age":0.0,"life":0.72,"broken":event.broken})
	elif event.has("rise"):
		effects.append({"at":event.at,"age":0.0,"life":0.66,"tint":TEAL,"text":"Восстал"})
	elif event.has("shot") and event.dead:
		effects.append({"at":event.end,"age":-event.shot.flight/speed,"life":0.25,
			"tint":PAPER if event.bone else Color("fa3841"),"text":""})
		if event.shot.side == 0 and event.has("bounty"):
			effects.append({"at":event.end,"age":-event.shot.flight/speed,"life":0.72,
				"tint":GOLD,"text":"+%d зол." % event.bounty})

func _draw():
	if game == null:
		return
	hits.clear()
	if game.phase == Phase.MENU:
		race_menu()
		return
	if game.phase == Phase.PREPARE and field.focus == 0 and 0 in game.alive:
		side_status()
		preparation()
		return
	if field.focus == field.SPLIT:
		siege_view()
		if game.phase == Phase.RESULT:
			wave_report()
		return
	if field.focus == -1:
		overview_labels()
	else:
		focus_labels()
	if game.phase == Phase.RESULT:
		wave_report()
		return
	frame(Rect2(466,8,668,57),PANEL,BRONZE,14)
	label("Волна %d     •     В строю %d / 8     •     %s" % [game.wave,game.alive.size(),
		"Подготовка" if game.phase == Phase.PREPARE else "Бой"],478,36,644,24,GOLD,true)
	if field.focus != -1:
		button(Rect2(12,11,220,50),"Обзор круга","view",-1)
		if game.phase == Phase.BATTLE or field.focus != 0:
			button(Rect2(12,70,220,43),"Следующий замок","view",game.circuit.following(field.focus))
	if 0 in game.alive and field.focus != 0:
		button(Rect2(1365,11,222,50),"К моей базе","view",0)
	if game.phase == Phase.BATTLE:
		if field.focus == -1 and 0 in game.alive:
			button(Rect2(1365,71,222,46),"К цели атаки","view",game.circuit.following(0))
		button(Rect2(12,765,202,47),"Две камеры","split")
		button(Rect2(1382,831,200,52),"Скорость ×%d" % speed,"speed")
		if 0 in game.alive:
			frame(Rect2(16,826,290,53),PANEL,GOLD)
			label(bonus_line(),22,852,278,20,GOLD,true)
		combat_effects(field.camera)
	if game.phase == Phase.PREPARE and 0 not in game.alive:
		button(Rect2(1285,821,300,61),"Следующая волна","battle")
	if field.focus == -1:
		frame(Rect2(515,837,570,45),PANEL,BRONZE)
		label("Нажмите на замок, чтобы приблизить базу",530,859,540,19,WHITE)

func combat_effects(lens: Camera3D, side := -1, x := 0):
	for fx in effects:
		if fx.age < 0:
			continue
		var p: Vector2
		if fx.has("at"):
			if field.focus == -1:
				continue
			p = lens.unproject_position(fx.at)
		else:
			if side >= 0 and fx.side != side:
				continue
			p = lens.unproject_position(game.circuit.local(fx.side,-game.circuit.WALL if fx.gate else 0,0,32))
		if side >= 0 and (p.x < 45 or p.x > 755):
			continue
		p.x += x
		if fx.has("at"):
			if fx.has("critical"):
				critical_label(p,fx.age)
			elif fx.text.is_empty():
				flash(p,fx.tint,fx.age/fx.life)
			else:
				label(fx.text,p.x-64,p.y-42-fx.age*60,128,21,fx.tint,true)
			continue
		if field.focus != -1 and fx.age < 0.31:
			flash(p-Vector2(0,20),GOLD,fx.age/0.31)
		var text := "Пролом!" if fx.broken else "-%d" % fx.damage
		if side >= 0:
			p += Vector2(58,-50)
			frame(Rect2(p.x-57,p.y-65-fx.age*80,114,35),PANEL,BRONZE,8,1)
		label(text,p.x-78,p.y-48-fx.age*80,156,23 if field.focus == -1 else 26,Color("ffc485"),true)

func siege_view():
	for i in 2:
		var x := i*800
		var side: int = field.targets[i]
		var lens: Camera3D = field.lenses[i]
		draw_texture_rect(field.views[i].get_texture(),Rect2(x,0,800,900),false)
		for j in field.units.size():
			var actor = field.units[j]
			var u = game.troops[j]
			if not actor.visible or u.hp <= 0 or u.target != side:
				continue
			var p := lens.unproject_position(actor.position)
			if p.x < 30 or p.x > 770:
				continue
			p += Vector2(x-22,-actor.bar_height*1.51)
			draw_rect(Rect2(p,Vector2(44,11)),INK)
			draw_rect(Rect2(p+Vector2(2,4),Vector2(40.0*u.hp/u.max_hp,5)),Color("93e565") if u.side==0 else Color("ff7960"))
			if u.armor > 0:
				draw_rect(Rect2(p+Vector2(2,1),Vector2(40.0*u.armor/u.max_armor,3)),CYAN)
			if u.revive:
				draw_circle(p+Vector2(-5,5),4,TEAL)
		var advance := 0.0
		var active := 0
		for u in game.troops:
			if u.target == side and (u.hp>0 or u.rising>0) and not u.halted:
				active += 1
				advance = maxf(advance,u.distance)
		if game.phase == Phase.BATTLE and advance < game.circuit.gate_distance-280:
			frame(Rect2(x+226,667,348,55),PANEL,BRONZE,10,1)
			var status := "На подступах   •   %d" % active if active else "Нет атакующих"
			label(status,x+236,690,328,20,WHITE,true)
			if active:
				draw_rect(Rect2(x+247,708,306,5),INK)
				draw_rect(Rect2(x+247,708,306*advance/(game.circuit.gate_distance-280),5),GOLD)
		combat_effects(lens,side,x)
		var tint := Color("9bdcff") if i==0 else Color("ffad82")
		var prev: int = game.circuit.previous(side)
		var heading := "ОБОРОНА" if i==0 else "АТАКА"
		var gate = game.gates[side]
		frame(Rect2(x+80,20,640,99),PANEL,BRONZE,13,2)
		label(heading,x+97,48,176,24,tint,true)
		label(game.names[prev],x+280,48,187,23,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_line(Vector2(x+477,48),Vector2(x+500,48),GOLD,3,true)
		chevron(Vector2(x+499,48),Vector2.RIGHT,7,GOLD)
		label(game.names[side],x+513,48,186,23,WHITE,true,HORIZONTAL_ALIGNMENT_LEFT)
		draw_line(Vector2(x+106,69),Vector2(x+694,69),BRONZE,1)
		if gate.hp>0:
			label("Ворота",x+95,92,118,20,PAPER)
			stats_row([["heart",gate.hp],["shield",gate.armor]],Vector2(x+285,92),20,73)
		else:
			label("Ворота разрушены",x+95,92,260,20,Color("ffad82"),true)
		frame(Rect2(x+382,77,313,31),INK,BRONZE,5,1)
		draw_rect(Rect2(x+385,80,307.0*game.hp[side]/game.max_hp(side),25),Color("347761"))
		label("Замок %s     %d / %d" % [TIERS[game.levels[side]],game.hp[side],game.max_hp(side)],x+382,92,313,19,WHITE,true)
		if game.reinforcement_count() > 0:
			frame(Rect2(x+258,126,284,38),PANEL,BRONZE,9,1)
			label("Подкрепление   •   +%d" % game.reinforcement_count(),x+262,145,276,19,GOLD,true)
	draw_rect(Rect2(796,0,8,900),INK)
	draw_rect(Rect2(799,0,2,900),BRONZE)
	if game.phase != Phase.BATTLE:
		return
	frame(Rect2(481,820,638,63),PANEL,BRONZE,13)
	button(Rect2(492,828,190,47),"Обзор круга","view",-1)
	label("Волна %d" % game.wave,688,851,224,25,GOLD,true)
	button(Rect2(918,828,190,47),"Скорость ×%d" % speed,"speed")
	if 0 in game.alive:
		frame(Rect2(1257,828,300,47),PANEL,GOLD)
		label(bonus_line(),1262,851,290,20,GOLD,true)

func flash(point: Vector2, tint: Color, t: float):
	var outline := PackedVector2Array()
	var r := 33.0*sin(t*PI)
	for i in 20:
		var angle := TAU*i/20.0
		var ray := r*(0.39 if i%2 else 1.0+0.18*sin(i*7))
		outline.append(point+Vector2(cos(angle),sin(angle))*ray)
	if r < 1.0:
		return
	draw_colored_polygon(outline,tint)
	outline.append(outline[0])
	draw_polyline(outline,Color("2b1b32"),2.3,true)
	draw_circle(point,r*0.23,Color("fff8cf"))

func race_menu():
	draw_rect(Rect2(0,0,1600,900),Color("0b16269a"))
	frame(Rect2(194,84,1212,716),Color("142734fa"),Color("33222a"),26,5)
	frame(Rect2(202,92,1196,700),Color.TRANSPARENT,BRONZE,22,2)
	label("КОЛЬЦО  ОСАДЫ",224,155,1152,52,PAPER,true)
	label("8 замков   •   Отряды идут против часовой стрелки   •   Побеждает последний выживший",245,215,1110,23,GOLD)
	var motto := ["Стальная гвардия","Ярость штурма","Второе дыхание"]
	var traits := ["+1 к броне бойцов","Орки наносят воротам","Скелеты воскресают"]
	var lines := ["вашей расы","+1 урона за удар","один раз за волну"]
	for i in 3:
		var x := 251 + i*375
		var rect := Rect2(x,268,348,386)
		var tint: Color = RACE_TINT[i]
		var hover := rect.has_point(pointer)
		frame(rect,Color("293b46").lerp(tint,0.2 if hover else 0.045),tint if hover else BRONZE,16,3)
		var center := Vector2(x+174,362)
		for r in range(86,38,-8):
			draw_circle(center,r,Color(tint,0.052),true,-1,true)
		draw_arc(center,76,0,TAU,64,Color(tint,0.36),1.5,true)
		for edge in [-1,1]:
			var gem := center+Vector2(edge*115,0)
			draw_line(gem+Vector2(edge*9,0),gem+Vector2(edge*36,0),Color(tint,0.5),1.5,true)
			draw_colored_polygon(PackedVector2Array([gem+Vector2.UP*7,gem+Vector2.RIGHT*4,
				gem+Vector2.DOWN*7,gem+Vector2.LEFT*4]),tint)
		var size := Vector2(208,173) if hover else Vector2(198,165)
		draw_texture_rect_region(CASTLE_ART,Rect2(center-size*0.5,size),Rect2(i*480,0,480,400))
		label(motto[i],x+10,457,328,26,tint,true)
		label(traits[i],x+10,504,328,22,WHITE)
		label(lines[i],x+10,533,328,22,WHITE)
		button(Rect2(x+34,575,280,56),RACE_NAMES[i],"race",i)
		hits.append({"rect":rect,"command":"race","index":i})
	label("Выберите расу на весь матч. В магазине будут её карты и нейтральные карты.",250,692,1100,20,MUTED)
	var duel := Rect2(650,729,300,41)
	frame(duel,INK,GOLD if duel.has_point(pointer) else BRONZE,8)
	label("Классическая дуэль",650,749,300,19,GOLD,true)
	hits.append({"rect":duel,"command":"duel","index":-1})

func base_panel(side: int, x: int, y: int):
	var gate = game.gates[side]
	frame(Rect2(x,y,318,151),PANEL,BRONZE,12)
	var tint := Color(game.COLORS[side]).lightened(0.32)
	label("%s  •  %s  %s" % [game.names[side],RACE_NAMES[game.races[side]],TIERS[game.levels[side]]],x+10,y+25,298,22,tint,true)
	frame(Rect2(x+15,y+46,288,29),INK,BRONZE,4)
	draw_rect(Rect2(x+18,y+49,282.0*game.hp[side]/game.max_hp(side),23),Color("347761"))
	label("Замок    %d / %d" % [game.hp[side],game.max_hp(side)],x+15,y+60,288,19,WHITE,true)
	if gate.hp > 0:
		label("Ворота",x+14,y+98,108,19,GOLD,true)
		stats_row([["heart",gate.hp],["shield",gate.armor]],Vector2(x+212,y+98),20,75)
	else:
		label("Ворота разрушены",x+15,y+98,288,19,Color("ff9c71"),true)
	label("Дозорные башни ×2   •   Урон замка %d" % game.keep_damage(side),x+10,y+130,298,16,MUTED)

func gate_rect() -> Rect2:
	# Include the gate status panel above the doors.
	return Rect2(field.gate_point(0)-Vector2(76,156),Vector2(152,213))

func repair_button(rect: Rect2) -> Rect2:
	return Rect2(rect.position.x-16,rect.end.y+10,184,40)

func drop_target() -> int:
	var rect := gate_rect()
	if rect.has_point(pointer) or repair_button(rect).has_point(pointer):
		return game.GATE_SLOT
	return super()

func repair_target():
	var key: String = drag_key() if dragging else (game.hand[game.selected] if game.selected >= 0 else "")
	if key != "repair":
		return
	var rect := gate_rect()
	var valid: bool = game.can_repair(game.GATE_SLOT)
	var tint := (CYAN if rect.has_point(pointer) else GOLD) if valid else Color("ffad82")
	brackets(rect.grow(3),tint,24,4)
	var button_rect := repair_button(rect)
	frame(button_rect,PANEL,tint,8)
	label("Починить ворота" if valid else "Ворота уже целы",rect.position.x-12,rect.end.y+30,176,18,tint,true)
	if valid and not dragging:
		for area in [rect,button_rect]:
			hits.append({"rect":area,"command":"place","index":game.GATE_SLOT})

func side_status():
	base_panel(0,12,10)
	var next: int = game.circuit.following(0)
	var prev: int = game.circuit.previous(0)
	frame(Rect2(1270,10,318,151),PANEL,BRONZE,12)
	label("В строю  %d / 8" % game.alive.size(),1280,35,298,22,GOLD,true)
	label("Вас атакует   "+game.names[prev],1281,69,296,18,WHITE)
	label("Ваша цель   "+game.names[next],1281,96,296,18,WHITE)
	button(Rect2(1292,114,275,38),"Обзор круга","view",-1)
	frame(Rect2(433,204,734,44),PANEL,BRONZE,10,1)
	if game.reinforcement_count() > 0:
		var stats: Dictionary = game.reinforcement_stats(0)
		label("Ваше подкрепление   •   Чемпионы ×%d" % game.reinforcement_count(),440,225,471,19,GOLD,true)
		stats_row([["sword",stats.damage],["heart",stats.hp],["shield",stats.armor]],Vector2(1028,225),20,73)
	elif game.wave == game.REINFORCEMENT_WAVE-1:
		label("Со следующей волны каждый замок выпускает одного чемпиона",444,225,712,19,GOLD,true)
	elif game.wave > 1:
		label("Удар по замку +%d    •    Чем сильнее убитый враг, тем больше золота" % Rules.KEEP_REWARD,444,225,712,18,PAPER)
	else:
		label("Башни слева    •    Казармы справа    •    Улучшайте здания копиями карт",444,225,712,18,PAPER)
	gate_bar(0)
	repair_target()
	for x in [360,1000]:
		for j in 3:
			chevron(Vector2(x+j*113,450),Vector2.RIGHT,9,Color("fff0bdb9"))

func gate_bar(id: int):
	var g = game.gates[id]
	var pos: Vector2 = field.gate_point(id)+Vector2(0,-134)
	frame(Rect2(pos.x-76,pos.y-22,152,44),PANEL,BRONZE,7,1)
	if g.hp <= 0:
		label("Пролом",pos.x-70,pos.y,140,18,Color("ff9b63"),true)
		return
	label("Ворота",pos.x-70,pos.y-8,140,16,PAPER,true)
	draw_rect(Rect2(pos.x-63,pos.y+6,126,8),Color("0c1319"))
	var unit_width: float = 126.0/(game.GATE_HP+game.GATE_ARMOR)
	draw_rect(Rect2(pos.x-63,pos.y+6,unit_width*g.hp,8),Color("ec6752"))
	draw_rect(Rect2(pos.x-63+unit_width*game.GATE_HP,pos.y+6,unit_width*g.armor,8),CYAN)

func chevron(p: Vector2, dir: Vector2, size: float, color: Color):
	var wing := dir.orthogonal()*size*0.75
	var pts := PackedVector2Array([p-dir*size+wing,p+dir*size,p-dir*size-wing])
	draw_polyline(pts,Color("352029b6"),6,true)
	draw_polyline(pts,color,3,true)

func overview_labels():
	var layout = game.circuit
	for id in layout.order:
		var c: Vector2 = field.castle_point(id)
		var dir := (c-Vector2(800,450)).normalized()
		var p := c+dir*Vector2(132,79)
		p.y = clampf(p.y,103,799)
		var box := Rect2(p-Vector2(83,25),Vector2(166,50))
		var tint := Color(game.COLORS[id]).lightened(0.26)
		var gate = game.gates[id]
		frame(box,PANEL,GOLD if box.has_point(pointer) else tint,9,2)
		label(game.names[id]+" • "+RACE_NAMES[game.races[id]],p.x-78,p.y-11,156,16,tint,true)
		if game.hp[id] > 0:
			label("Замок %d   Ворота %d" % [game.hp[id],gate.hp+gate.armor],p.x-78,p.y+11,156,15,WHITE)
		else:
			label("Выбыл",p.x-75,p.y+11,150,15,Color("ff9471"))
		if game.phase != Phase.RESULT:
			hits.append({"rect":box.merge(Rect2(c-Vector2(39,32),Vector2(78,64))),"command":"view","index":id})
		var d: float = layout.length*0.5
		var a: Vector2 = field.camera.unproject_position(layout.lane(id,d))
		var b: Vector2 = field.camera.unproject_position(layout.lane(id,d+3))
		chevron(a,a.direction_to(b),9,GOLD)
	for i in field.units.size():
		var actor = field.units[i]
		if actor.visible:
			var p: Vector2 = field.camera.unproject_position(actor.position)
			draw_circle(p,5,Color("231e2f"))
			draw_circle(p,3.5,Color(game.COLORS[game.troops[i].side]))

func focus_labels():
	var id: int = field.focus
	base_panel(id,641,87)
	for slot in game.boards[id]:
		var item = game.boards[id][slot]
		var pos: Vector2 = field.slot_point(id,slot)
		frame(Rect2(pos.x-18,pos.y+3,36,23),PANEL,BRONZE,4,1)
		label(TIERS[item.level],pos.x-17,pos.y+14,34,16,GOLD,true)
	for i in field.units.size():
		var actor = field.units[i]
		var u = game.troops[i]
		if actor.visible and u.hp > 0:
			var pos: Vector2 = field.camera.unproject_position(actor.position)+Vector2(-16,-actor.bar_height)
			draw_rect(Rect2(pos,Vector2(32,11)),INK)
			draw_rect(Rect2(pos+Vector2(2,5),Vector2(28.0*u.hp/u.max_hp,4)),Color("ace35e"))
			if u.armor > 0:
				draw_rect(Rect2(pos+Vector2(2,2),Vector2(28.0*u.armor/u.max_armor,3)),CYAN)
			if u.revive:
				draw_circle(pos+Vector2(-5,5),4,TEAL)
	gate_bar(id)
	frame(Rect2(414,830,772,51),PANEL,BRONZE)
	label("Источник атаки   %s      •      Цель   %s" % [game.names[game.circuit.previous(id)],game.names[game.circuit.following(id)]],426,855,748,19,WHITE)

func wave_report():
	draw_rect(Rect2(0,0,1600,900),Color("08121a65"))
	frame(Rect2(468,274,664,352),PANEL,BRONZE,18,3)
	label(game.result,487,321,626,34,GOLD,true)
	var report: String = "Урон воротам  %d    •    Замку  %d    •    Получено  %d" % [game.gate_hits,game.keep_hits,game.received]
	if game.finished():
		report = "Ваше место  %d / 8    •    Волн сыграно  %d" % [1 if 0 in game.alive else game.eliminated.find(0)+2,game.wave]
	label(report,490,377,620,21,WHITE)
	var fallen := PackedStringArray()
	for side in game.falls:
		fallen.append(game.names[side])
	label("Выбыли   "+" · ".join(fallen) if not fallen.is_empty() else "Все замки устояли",492,418,616,19,MUTED)
	var extra := "В строю   %d / 8" % game.alive.size()
	if game.tie_break:
		extra = "Последний рубеж • победа по итогам матча"
	if 0 in game.alive and not game.finished():
		var attack := Rules.KEEP_REWARD if game.breaches.has(0) else 0
		var defense: int = game.kill_gold.get(0,0)
		var loot := "   •   Мародёры +1" if game.loot_pending else ""
		label("Удар по замку +%d   •   Убито %d   (+%d) %s" % [attack,game.kills.get(0,0),defense,loot],490,453,620,20,WHITE)
		extra += "    •    Золото к подготовке +%d" % game.pending_bonus()
	label(extra,490,485,620,21,TEAL,true)
	var caption := "К подготовке" if 0 in game.alive else "Продолжить просмотр"
	button(Rect2(635,525,330,64),"Выбрать расу" if game.finished() else caption,"play")

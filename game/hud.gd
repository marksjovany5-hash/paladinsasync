extends Control

signal action(command: String, index: int)
signal card_dropped(slot: int, index: int, from_shop: bool)

const Rules = preload("res://game/match.gd")
const Phase = Rules.Phase
const Kind = Rules.Kind
const ART = preload("res://art/town.png")
const STAT_LABELS = {"speed":"Скорость","hp":"Здоровье","rate":"Выстрелы/с","attack":"Урон замку","damage":"Урон выстрела"}
const TIERS = ["", "I", "II", "III", "IV", "V", "VI"]
const PAPER := Color("fff1d2")
const BROWN := Color("493528")
const CYAN := Color("6fe6ff")
const GOLD := Color("ffd586")
const CRIT_TEXT := Color("ffce75")
const CRIT_BG := Color("742b1c")
const UPGRADE := Color("9cf5ab")
const UPGRADE_BG := Color("194534")
const WHITE := Color("f7edd9")
const MUTED := Color("e4dac6")
const INK := Color("243034")
const BRONZE := Color("ba9260")
const BLUE := Color("367ccc")
const RED := Color("ba382b")
const CARD_SIZE := Vector2(110,154)
const HAND_VISIBLE := 9
const HAND_RECT := Rect2(-CARD_SIZE/2,CARD_SIZE)
const DRAG_DISTANCE := 7.0
var shown_wave := -1
var wave_labels := []
var pressed_index := -1
var from_shop := false
var press_point := Vector2.ZERO
var dragging := false
var hovered_hand := -1
var lifts := {}
var painting := Transform2D.IDENTITY
var game
var field
var hand_offset := 0
var inspected := -1
var hits := []
var effects := []
var pointer := Vector2(-1,-1)
var frames := {}
var title := FontVariation.new()
var font := FontVariation.new()

func _ready():
	get_window().focus_exited.connect(cancel_drag)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for face in [font,title]:
		face.base_font = ThemeDB.fallback_font
		face.variation_embolden = 0.90 if face == title else 0.42
		face.variation_transform = Transform2D.IDENTITY.scaled(Vector2(0.92,1))

func reset():
	cancel_drag()
	inspected = -1
	hits.clear()
	effects.clear()
	shown_wave = -1
	wave_labels.clear()
	lifts.clear()
	hovered_hand = -1
	if game.hand.is_empty():
		hand_offset = 0
	queue_redraw()

func advance(delta):
	if game.phase == Phase.PREPARE:
		for i in hand_count():
			var idx := hand_offset+i
			var amount: float = lifts.get(idx,0.0)
			var target := 1.0 if idx == hovered_hand else 0.0
			if amount != target:
				lifts[idx] = move_toward(amount,target,delta*8.0)
				queue_redraw()
	if effects.is_empty():
		return
	for fx in effects:
		fx.age += delta
	effects = effects.filter(func(f): return f.age < f.life)
	queue_redraw()

func effect(event):
	if event.has("hit"):
		effects.append({"pos": field.castle_point(event.side) + Vector2(0,-58),
			"damage": event.hit, "age": 0.0, "life": 0.65})
	else:
		field.shoot(event,game)
		if event.has("critical"):
			effects.append({"pos":field.camera.unproject_position(event.end),"critical":true,"age":-event.flight,"life":0.65})
		if event.has("bounty") and event.side == 0:
			effects.append({"pos":field.camera.unproject_position(event.end),"bounty":event.bounty,"age":-event.flight,"life":0.75})

func critical_label(pos: Vector2, age: float):
	var at := pos - Vector2(0,72 + age*60)
	frame(Rect2(at-Vector2(48,15),Vector2(96,30)),CRIT_BG,CRIT_TEXT,6,2)
	label("КРИТ ×2",at.x-45,at.y,90,21,CRIT_TEXT,true)

func cancel_drag():
	pressed_index = -1
	dragging = false
	queue_redraw()

func slot_rect(slot: int) -> Rect2:
	return Rect2(field.slot_point(0,slot)-Vector2(35,55),Vector2(70,79))

func offer_rect(index: int) -> Rect2:
	return Rect2(Vector2(531+index*120,10),CARD_SIZE)

func _input(event):
	if pressed_index >= 0 and event.is_action_pressed("ui_cancel"):
		cancel_drag()
		get_viewport().set_input_as_handled()

func finish_press():
	var index := pressed_index
	var moved := dragging or pointer.distance_to(press_point) >= DRAG_DISTANCE
	cancel_drag()
	if not moved:
		action.emit("buy" if from_shop else "select",index)
		return
	# Recheck at release, including fast motion between rendered frames.
	var slot := drop_target()
	if slot >= 0:
		card_dropped.emit(slot,index,from_shop)

func drop_target() -> int:
	for slot in Rules.SLOT_COUNT:
		if slot_rect(slot).has_point(pointer):
			return slot
	return -1

func _gui_input(event):
	if event is InputEventMouseMotion:
		pointer = event.position
		if pressed_index >= 0 and pointer.distance_to(press_point) >= DRAG_DISTANCE:
			dragging = true
			hovered_hand = -1
		queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	pointer = event.position
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if pressed_index >= 0:
			cancel_drag()
			return
		game.selected = -1
		inspected = -1
		queue_redraw()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if pressed_index >= 0:
			finish_press()
		return
	if game.phase == Phase.PREPARE and inspected < 0:
		press_point = pointer
		pressed_index = hand_at(pointer)
		from_shop = pressed_index < 0
		if from_shop:
			for i in game.shop.size():
				if offer_rect(i).has_point(pointer) and game.can_buy(i):
					pressed_index = i
					break
		if pressed_index >= 0:
			return
	for hit in hits:
		if hit.rect.has_point(pointer):
			if hit.command == "inspect":
				inspected = -1 if inspected == hit.index else hit.index
				game.selected = -1
			elif hit.command == "scroll":
				hand_offset = clampi(hand_offset+hit.index,0,maxi(0,game.hand.size()-HAND_VISIBLE))
				lifts.clear()
				hovered_hand = -1
			else:
				inspected = -1
				action.emit(hit.command, hit.index)
			hits.clear()
			queue_redraw()
			return
	inspected = -1
	queue_redraw()

func label(value: String, x: float, y: float, width: float, pixels := 18, color := WHITE, fancy := false, align := HORIZONTAL_ALIGNMENT_CENTER):
	var face: Font = title if fancy else font
	var text_width := face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	var fit := minf(1.0,width/maxf(text_width,1.0))
	var left := x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		left += (width - text_width*fit)*0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		left += width - text_width*fit
	var baseline := (face.get_ascent(pixels)-face.get_descent(pixels))*0.5
	draw_set_transform_matrix(painting * Transform2D(0,Vector2(roundf(left),roundf(y+baseline))).scaled_local(Vector2(fit,1)))
	draw_string(face,Vector2(0,1),value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,Color("fff9dd88") if color == BROWN else Color("160e0cb0"))
	draw_string(face,Vector2.ZERO,value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)
	draw_set_transform_matrix(painting)

func frame(rect: Rect2, fill := INK, edge := BRONZE, radius := 6, border := 2):
	var key := [fill,edge,radius,border]
	if not frames.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = edge
		style.set_corner_radius_all(radius)
		style.set_border_width_all(border)
		style.shadow_size = 2
		style.shadow_offset = Vector2(0,1)
		style.shadow_color = Color("18202c59")
		frames[key] = style
	draw_style_box(frames[key],rect)

func brackets(rect: Rect2, color: Color, length: float, thickness: float):
	for dx in [-1,1]:
		for dy in [-1,1]:
			var corner := rect.get_center() + rect.size*Vector2(dx,dy)*0.5
			var points := PackedVector2Array([corner - Vector2(dx*length,0),corner,corner-Vector2(0,dy*length)])
			draw_polyline(points,Color("213746"),thickness+2,true)
			draw_polyline(points,color,thickness,true)

func button(rect: Rect2, text: String, command: String, index := -1):
	var over := rect.has_point(pointer)
	hits.append({"rect":rect, "command":command, "index":index})
	frame(rect,Color("417d78"),Color("243436"),10)
	frame(Rect2(rect.position+Vector2(2,1),rect.size-Vector2(4,6)), Color("46ac90") if over else Color("308875"),Color("abf1cc"),9,2)
	label(text,rect.position.x+4,rect.get_center().y-2,rect.size.x-8,23,WHITE,true)

func _draw():
	if game == null:
		return
	hits.clear()
	if game.phase == Phase.MENU:
		modal("Paladins Async", "Люди и орки   •   Изумрудный брод", "Играть")
		return
	if game.phase == Phase.PREPARE:
		side_status()
		preparation()
	else:
		status()
		combat()
		if game.phase == Phase.RESULT:
			var summary := "Честь без изменений"
			if game.hp[0] != game.hp[1]:
				var loser: String = "Вы" if game.hp[0] == 0 else game.opponent.name
				summary = loser + "    -1 честь"
			if not game.finished():
				summary += "    •    " + bonus_line()
			var caption: String = game.result
			if game.finished():
				caption = "Честь исчерпана" if game.honor <= 0 else "Все соперники побеждены"
			modal(caption, "Волна %d    •    %s" % [game.wave, summary],
				"Играть заново" if game.finished() else "К подготовке")

func modal(caption: String, sub: String, call_to_action: String):
	draw_rect(Rect2(0,0,1600,900), Color("172c3677"))
	var rect := Rect2(512,312,576,266)
	frame(rect,Color("ab7d51"),BROWN,19,3)
	frame(rect.grow(-6),PAPER,Color("fff9e5"),15)
	frame(Rect2(526,327,548,78),Color("d8b886"),Color("c4935d"),10)
	label(caption,536,364,528,42,BROWN,true)
	label(sub,528,438,544,22,BROWN)
	button(Rect2(681,478,238,64),call_to_action,"play")

func status():
	frame(Rect2(8,5,1584,50),Color("192f35e6"),Color("ecddb54d"),11,1)
	var opponent = game.opponent
	for side in 2:
		var left := 24 if side == 0 else 1006
		var color := BLUE if side == 0 else RED
		var name_text: String = "Замок " + TIERS[game.castle] if side == 0 else opponent.name + " " + TIERS[opponent.get("castle",1)]
		label(name_text,left,28,145,23,WHITE,true)
		var bar := Rect2(left+156,16,224,25)
		frame(bar,Color("232d31"),Color("d8c59c"),4,1)
		bar = bar.grow(-3)
		var maximum: int = game.max_hp(side)
		bar.size.x *= float(game.hp[side]) / maximum
		draw_rect(bar,color)
		bar.size.y *= 0.4
		draw_rect(bar,Color("ffffff28"))
		label("%d / %d" % [game.hp[side],maximum],left+156,28,224,20)
		label("Честь  %d" % (game.honor if side == 0 else opponent.honor),left+405,28,150,21,GOLD)
	var state := "Волна %d" % game.wave
	if game.phase != Phase.PREPARE and game.reinforcement_count() > 0:
		state += "   •   Чемпионы +%d" % game.reinforcement_count()
	label("Раунд %d   •   %s" % [game.round_no,state],574,28,452,24,GOLD,true)

func art(index: int, rect: Rect2):
	if index == 7:
		var center := rect.get_center()
		var r := rect.size.x*0.46
		draw_circle(center+Vector2(0,1),r+1,Color("483526"))
		draw_circle(center,r,Color("ffda6a"))
		draw_circle(center,r*0.77,Color("c5792a"))
		draw_circle(center,r*0.65,Color("ffbf37"))
		draw_line(center+Vector2(-0.47,-0.42)*r,center+Vector2(0,-0.6)*r,PAPER,2,true)
		return
	draw_texture_rect_region(ART,rect,Rect2((index%4)*400,index/4*300,400,300))

# Small vector emblems keep the same silhouette on Web and desktop.
func emblem(key: String, center: Vector2, size: float):
	draw_set_transform_matrix(painting * Transform2D(0,center).scaled_local(Vector2.ONE*size/20.0))
	match key:
		"sword":
			draw_line(Vector2(-9,9),Vector2(7,-7),Color("483a32"),7,true)
			draw_line(Vector2(-9,0),Vector2(0,9),Color("483a32"),5,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-6,2),Vector2(4,-8),Vector2(10,-10),Vector2(8,-4),Vector2(-2,6)]),Color("eff8ff"))
			draw_colored_polygon(PackedVector2Array([Vector2(-4,4),Vector2(10,-10),Vector2(8,-4),Vector2(-2,6)]),Color("92aabd"))
			draw_line(Vector2(-9,9),Vector2(-4,4),Color("ac6035"),3)
			draw_line(Vector2(-9,0),Vector2(0,9),GOLD,3)
			draw_circle(Vector2(-8,8),2.2,GOLD)
		"shield":
			draw_colored_polygon(PackedVector2Array([Vector2(-10,-8),Vector2(0,-11),Vector2(10,-8),Vector2(9,4),Vector2(0,11),Vector2(-9,4)]),Color("344053"))
			draw_colored_polygon(PackedVector2Array([Vector2(-9,-7),Vector2(0,-10),Vector2(9,-7),Vector2(8,3),Vector2(0,10),Vector2(-8,3)]),Color("d6f6ff"))
			draw_colored_polygon(PackedVector2Array([Vector2(-6,-5),Vector2(0,-7),Vector2(6,-5),Vector2(5,2),Vector2(0,7),Vector2(-5,2)]),Color("4392e5"))
			draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-5),Vector2(5,2),Vector2(0,7)]),Color("235795"))
		"heart":
			var ruby := Color("ff6866")
			draw_circle(Vector2(-4.5,-3),5.2,ruby)
			draw_circle(Vector2(4.5,-3),5.2,ruby)
			draw_colored_polygon(PackedVector2Array([Vector2(-9,-1),Vector2(0,-4),Vector2(9,-1),Vector2(0,9)]),ruby)
			draw_circle(Vector2(-5,-5),1.8,Color("ffd9c8"))
	draw_set_transform_matrix(painting)

func stats_row(values: Array, center: Vector2, pixels: int, gap: int, tint := WHITE):
	var width := (values.size()-1)*gap
	for i in values.size():
		var pair = values[i]
		var x := center.x - width/2.0 + gap*i
		var digits := str(pair[1])
		if digits.contains("–"):
			var size := 15 if gap == 46 and values.size() == 2 else pixels
			var block := float(gap) if values.size() > 1 else gap*1.5
			emblem(pair[0],Vector2(x-(block-size)*0.5,center.y),size)
			label(digits,x-block*0.5+size+1,center.y,block-size-2,size,tint,true)
			continue
		var shift := 0 if digits.length() == 1 else 4
		if gap == 32 and str(values[1][1]).length() > 1 and i != 1:
			x += (i-1)*3
		emblem(pair[0],Vector2(x-pixels*0.38-shift,center.y),pixels)
		label(digits,x+pixels*0.2-shift,center.y,20 if gap == 32 else gap-3,pixels,tint,true,HORIZONTAL_ALIGNMENT_LEFT)

func damage_text(key: String, level: int, fire: int, number: int, armor := false) -> String:
	var spread := Rules.damage_range(key,level,fire,number,armor)
	return "%d–%d" % [spread.x,spread.y]

func card_stats(key: String, level := 1, armor := 0, fire := 0, number := 1) -> Array:
	var item = Rules.CARDS[key]
	match item.kind:
		Kind.BARRACKS:
			var stats = game.unit_stats(0,key,level,armor,number)
			return [["sword",stats.damage],["heart",stats.hp],["shield",stats.armor]]
		Kind.TOWER:
			var damage := damage_text(key,level,fire,number)
			if item.has("pierce") or Rules.has_upgrade(key,level,"rend"):
				return [["heart",damage],["shield",damage_text(key,level,fire,number,true)]]
			return [["sword",damage]]
		Kind.FORGE: return [["sword" if key == "forge" else "heart","+%d" % level]]
		Kind.ARROWS: return [["sword","+1"]]
		Kind.ARMOR: return [["shield","+2"]]
		Kind.REPAIR: return [["heart",game.GATE_HP],["shield",game.GATE_ARMOR]]
	return []

func number_text(value: float) -> String:
	return str(snappedf(value,0.01)).trim_suffix(".0").replace(".",",")

func progression(key: String, level: int, haste: int, fire: int, number: int) -> PackedStringArray:
	var card = Rules.CARDS[key]
	var change = card.change
	var values := PackedStringArray()
	var last := 1 + ceili(absf((float(card[change.stat])-change.limit)/change.step))
	for n in range(mini(last,number),last+1):
		if change.stat == "damage":
			values.append(damage_text(key,level,fire,n))
		else:
			values.append(number_text(game.changing_value(0,key,n,level,haste,fire)) + ("%" if change.stat == "speed" else ""))
	return values

# Draw arrows as geometry so they also work with the Web fallback font.
func value_track(values: PackedStringArray, x: float, y: float, width: float, pixels: int, color: Color):
	var gap := 14.0 if pixels < 18 else 22.0
	var widths := PackedFloat32Array()
	var total := gap*(values.size()-1)
	for value in values:
		var w := title.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		widths.append(w)
		total += w
	var fit := minf(1.0,width/total)
	x += (width-total*fit)*0.5
	for i in values.size():
		if i > 0:
			var tip := Vector2(x+gap*fit-2,y)
			var head := minf(5.0,gap*fit*0.36)
			draw_line(Vector2(x+2,y),tip-Vector2(head*0.5,0),color,2,true)
			draw_colored_polygon(PackedVector2Array([tip,tip-Vector2(head,head),tip-Vector2(head,-head)]),color)
			x += gap*fit
		label(values[i],x,y,widths[i]*fit,pixels,color,true)
		x += widths[i]*fit

func card_period(key: String) -> int:
	return game.preparation_wave() if Rules.CARDS[key].get("change",{}).get("period") == "wave" else 1

# Different copies on the board may be ready for different levels.
func upgrade_levels(key: String) -> Array:
	var levels := []
	for building in game.boards[0].values():
		if building.id == key and building.level < game.tower_limit() and not levels.has(building.level+1):
			levels.append(building.level+1)
	levels.sort()
	return levels

func perk_text(key: String, level: int, compact := false) -> String:
	match Rules.TOWER_UPGRADES[key][level-2]:
		"reach": return "Радиус +%d" % Rules.RANGE_GAIN if compact else "Радиус стрельбы +%d" % Rules.RANGE_GAIN
		"tempo": return "Темп +%d%%" % Rules.RATE_PERCENT if compact else "Скорострельность +%d%%" % Rules.RATE_PERCENT
		"rend": return "Пробитие" if compact else "По броне дополнительно +%d" % Rules.ARMOR_GAIN
		"finish": return "Добивание" if compact else "+2 урона при 50% ОЗ и ниже"
		"opening": return "Натиск" if compact else "+1 урона при полных ОЗ цели"
		"blast": return "Взрыв" if compact else "Взрыв • 50% урона соседу"
		"wide": return "Взрыв шире" if compact else "Радиус взрыва +%d" % Rules.BLAST_GAIN
		"link": return "Цепь +%d" % Rules.CHAIN_GAIN if compact else "Длина скачка молнии +%d" % Rules.CHAIN_GAIN
		"extra": return "+1 цель" if compact else "Целей за залп до %d (+1)" % Rules.target_count(key,level)
	return ""

func upgrade_badge(key: String, levels: Array, x: float, y: float):
	var names := PackedStringArray()
	for level in levels:
		names.append(TIERS[level])
	var caption := " / ".join(names)
	if levels.size() == 1:
		caption += "  " + perk_text(key,levels[0],true)
	frame(Rect2(x+2,y+59,100,26),UPGRADE_BG,UPGRADE,5,1)
	draw_polyline(PackedVector2Array([Vector2(x+7,y+75),Vector2(x+12,y+69),Vector2(x+17,y+75)]),UPGRADE,2.4,true)
	label(caption,x+20,y+72,79,16,UPGRADE,true)

func change_badge(key: String, x: float, y: float):
	var item = Rules.CARDS[key]
	var change = item.change
	var prefix := "Бой" if change.period == "battle" else "Волна"
	var color := Color("235037") if change.step > 0 else Color("582e22")
	var suffix: String = {"speed":"%","rate":"/с"}.get(change.stat,"")
	var values := PackedStringArray([prefix+" "+number_text(Rules.stat_value(key,change.stat,card_period(key))),number_text(change.limit)+suffix])
	frame(Rect2(x+4,y+60,96,24),color,BRONZE,5,1)
	if suffix.is_empty():
		emblem("heart" if change.stat == "hp" else "sword",Vector2(x+16,y+72),15)
		value_track(values,x+27,y+72,69,16,PAPER)
	else:
		value_track(values,x+7,y+72,90,16,PAPER)

func card(key: String, bounds: Rect2, in_shop: bool, index: int, floating := false, target := -1):
	var rect := bounds.grow(-3)
	var hovered := not dragging and (bounds.has_point(pointer) if in_shop else index == hovered_hand)
	var chosen: bool = floating or (not dragging and not in_shop and game.selected == index)
	if key == "":
		frame(bounds,Color("19303589"),Color("ffedc34a"),9,1)
		return
	var levels := []
	var preview = null
	if Rules.CARDS[key].kind == Kind.TOWER:
		if target >= 0:
			var placed = game.boards[0].get(target)
			if placed != null and game.can_play(target,index,in_shop):
				preview = placed
				levels = [placed.level+1]
		else:
			levels = upgrade_levels(key)
	var edge := CYAN if chosen else (GOLD if hovered else (UPGRADE if levels else Color("b9844c")))
	frame(bounds,Color("503329"),Color("2b2221"),13,2)
	frame(rect,PAPER,edge,11,3)
	if chosen or hovered:
		frame(bounds,Color.TRANSPARENT,edge,13,3)
	var item = Rules.CARDS[key]
	var x := rect.position.x
	var y := rect.position.y
	var affordable: bool = not in_shop or game.can_buy(index)
	var picture := Rect2(x+5,y+4,rect.size.x-10,83)
	var arch := PackedVector2Array()
	var uv := PackedVector2Array()
	var grid := ART.get_size()/Vector2(400,300)
	var origin := Vector2(item.art%4,item.art/4)
	var crop := Vector2(0.75 * picture.size.aspect(),1)
	for i in 21:
		var a := PI*i/20.0
		var p := Vector2(0.5-0.5*cos(a),0.45-0.45*sin(a))
		arch.append(picture.position + p*picture.size)
		uv.append((origin+Vector2.ONE*0.5+(p-Vector2.ONE*0.5)*crop)/grid)
	for p in [Vector2(1,1),Vector2(0,1)]:
		arch.append(picture.position + p*picture.size)
		uv.append((origin+Vector2.ONE*0.5+(p-Vector2.ONE*0.5)*crop)/grid)
	draw_polygon(arch,PackedColorArray([Color.WHITE if affordable else Color("9c9ca2")]),uv,ART)
	arch.append(arch[0])
	draw_polyline(arch,Color("805430"),2,true)
	frame(Rect2(x-1,y+86,rect.size.x+2,29),Color("72503a"),Color("d5ae72"),6,2)
	frame(Rect2(rect.end.x-30,y+3,27,24),INK,BRONZE,5,1)
	label(TIERS[item.tier],rect.end.x-30,y+15,27,17,GOLD,true)
	if game.affiliation(key) == "Нейтральная":
		frame(Rect2(rect.end.x-28,y+30,23,22),INK,Color("dfdfd3"),5,1)
		label("Н",rect.end.x-28,y+41,23,16,WHITE,true)
	if item.has("crit"):
		frame(Rect2(x+3,y+30,68,23),CRIT_BG,CRIT_TEXT,5,1)
		label("Крит %d%%" % item.crit,x+5,y+41,64,15,CRIT_TEXT,true)
	if levels:
		upgrade_badge(key,levels,x,y)
	if item.has("change") and levels.is_empty():
		change_badge(key,x,y)
	elif key == "looters":
		frame(Rect2(x+4,y+60,56,24),INK,BRONZE,5,1)
		art(7,Rect2(x+8,y+63,18,18))
		label("+1",x+28,y+72,27,18,GOLD,true)
	if item.get("count",1)>1:
		frame(Rect2(x+4,y+56,37,26),INK,BRONZE)
		label("×%d" % item.count,x+4,y+69,37,18)
	label(item.name,x+3,y+100,rect.size.x-6,19,PAPER,true)
	if preview != null:
		var number := Rules.period(preview,game.preparation_wave())
		var stats := card_stats(key,preview.level+1,0,preview.fire,number)
		frame(Rect2(x+3,y+117,98,27),UPGRADE_BG,UPGRADE,5,1)
		stats_row(stats,rect.get_center()+Vector2(0,55),18,46,UPGRADE)
	elif levels and item.has("change"):
		var color := Color("235037") if item.change.step > 0 else Color("582e22")
		frame(Rect2(x+3,y+118,98,24),color,BRONZE,5,1)
		stats_row(card_stats(key,1,0,0,card_period(key)),rect.get_center()+Vector2(0,55),18,46,PAPER)
	elif item.kind == Kind.HASTE:
		label("Темп +50%",x,y+129,rect.size.x,18,BROWN,true)
	else:
		stats_row(card_stats(key,1,0,0,card_period(key)),rect.get_center()+Vector2(0,55),18,32 if item.kind == Kind.BARRACKS else 46,BROWN)
	if in_shop:
		frame(Rect2(x+3,y+3,40,24),INK,BRONZE,5,1)
		art(7, Rect2(x+5,y+6,18,18))
		label(str(item.price),x+21,y+15,21,19,GOLD if affordable else Color("ff9387"))

func bonus_line() -> String:
	return "Золото +%d   •   Убийств %d" % [game.pending_bonus(),game.kills.get(0,0)]

func tower_detail(key: String, level: int) -> String:
	var count := Rules.target_count(key,level)
	var reach := Rules.effect_radius(key,level)
	if Rules.CARDS[key].get("mode") == "chain":
		return "Цепь до %d целей • скачок %d" % [count,reach]
	if reach > 0:
		return "Взрыв • радиус %d • до %d целей • соседям 50%%" % [reach,count]
	var priority := "Первый в колонне"
	match Rules.CARDS[key].get("mode","front"):
		"weak": priority = "Минимум ОЗ"
		"strong": priority = "Максимум ОЗ"
		"armor": priority = "Больше брони"
	if count > 1:
		return "%s • до %d целей • остальным 50%%" % [priority,count]
	return priority

func tower_progress(key: String, current: int, x: float, y: float, width: float):
	var levels := [current+1] if current else upgrade_levels(key)
	var heading := "Копия даёт +1 урона и бонус"
	if current == game.tower_limit():
		heading = "Максимальный уровень " + TIERS[current]
	elif not levels.is_empty():
		heading = "Улучшение • +1 урона и бонус"
	draw_line(Vector2(x+12,y),Vector2(x+width-12,y),BRONZE,1)
	label(heading,x+8,y+17,width-16,17,GOLD,true)
	for n in range(2,game.tower_limit()+1):
		var row := y+45+(n-2)*27
		var ready := levels.has(n)
		if ready:
			frame(Rect2(x+7,row-12,width-14,25),UPGRADE_BG,UPGRADE,5,1)
		var tint := UPGRADE if ready else (CYAN if n <= current else MUTED)
		label(TIERS[n],x+9,row,35,17,tint,true)
		label(perk_text(key,n),x+46,row,width-58,17,tint,ready,HORIZONTAL_ALIGNMENT_LEFT)

func upgrade_preview(item: Dictionary, pos: Vector2):
	var key: String = item.id
	var level: int = item.level
	var number := Rules.period(item,game.preparation_wave())
	var before := damage_text(key,level,item.fire,number)
	var x := clampf(pos.x+70,12,1240)
	var y := clampf(pos.y-52,176,595)
	frame(Rect2(x,y,346,103),INK,UPGRADE,10,2)
	label("%s    %s → %s" % [Rules.CARDS[key].name,TIERS[level],TIERS[level+1]],x+8,y+21,330,21,GOLD,true)
	var after := damage_text(key,level+1,item.fire,number)
	var damage := "Урон   %s → %s" % [before,after]
	var pierce := damage_text(key,level+1,item.fire,number,true)
	if pierce != after:
		damage += "    •    По броне   %s → %s" % [damage_text(key,level,item.fire,number,true),pierce]
	label(damage,x+10,y+50,326,19,WHITE)
	frame(Rect2(x+9,y+65,328,30),UPGRADE_BG,UPGRADE,6,1)
	label(perk_text(key,level+1),x+14,y+80,318,19,UPGRADE,true)

func tooltip(key: String, point: Vector2, armor := 0, level := 1, haste := 0, fire := 0, docked := false, number := 1, placed := false):
	var width := (310 if Rules.CARDS[key].kind == Kind.TOWER else 245) if docked else 396
	var x := 12.0 if docked else clampf(point.x - 198, 6, 1198)
	var item = Rules.CARDS[key]
	var trait_text: String = game.trait_description(key)
	var extra := 58 if item.has("change") or key == "looters" else 0
	var trait_h := 26 if not trait_text.is_empty() else 0
	if item.kind == Kind.BARRACKS:
		trait_h += 26
	if item.kind == Kind.TOWER:
		trait_h = 40 + (game.tower_limit()-1)*27 + (28 if item.has("crit") else 0)
	var y := 735.0-extra-trait_h if docked else clampf(point.y-162-(extra+trait_h if point.y>400 else 0),8,741-extra-trait_h)
	frame(Rect2(x,y,width,148+extra+trait_h),INK,GOLD)
	if item.kind == Kind.TOWER:
		var top := y+144+extra
		if item.has("crit"):
			frame(Rect2(x+8,top,width-16,24),CRIT_BG,CRIT_TEXT,5,1)
			label("Крит %d%% • двойной урон" % item.crit,x+12,top+12,width-24,17,CRIT_TEXT,true)
			top += 28
		tower_progress(key,level if placed else 0,x,top,width)
	elif item.kind == Kind.BARRACKS:
		var bounty: int = game.unit_stats(0,key,level,armor,number).bounty
		if trait_text:
			label(trait_text,x+8,y+154+extra,width-16,17,CYAN,true)
		label("Врагу за каждого бойца  +%d зол." % bounty,x+8,y+128+extra+trait_h,width-16,17,GOLD,true)
	if extra:
		draw_line(Vector2(x+12,y+145),Vector2(x+width-12,y+145),BRONZE,1)
		if key == "looters":
			label("Ещё +1 к награде за удар по замку",x+8,y+161,width-16,17,GOLD,true)
			label("Раз за бой • к новой подготовке",x+8,y+186,width-16,17,WHITE)
		else:
			var values := progression(key,level,haste,fire,number)
			var period := "по боям" if item.change.period == "battle" else "по волнам"
			var heading: String = STAT_LABELS[item.change.stat]+" "+period
			if number > 1:
				heading = "%s  •  %s %d" % [STAT_LABELS[item.change.stat],"бой" if item.change.period == "battle" else "волна",number]
			label(heading,x+8,y+161,width-16,17,GOLD,true)
			if values.size() == 1:
				label(values[0]+"  •  предел",x+8,y+186,width-16,20,WHITE,true)
			else:
				value_track(values,x+8,y+186,width-16,20,WHITE)
	label("%s   •   %s" % [item.name,game.affiliation(key)],x,y+24,width,24,GOLD,true)
	var line := ""
	var detail := ""
	match item.kind:
		Kind.BARRACKS:
			line = "%s  × %d за волну" % [item.unit,item.count]
		Kind.TOWER:
			line = "Радиус %d   •   %s выстр./с" % [Rules.tower_radius(key,level),number_text(Rules.rate(key,haste,number,level))]
			detail = tower_detail(key,level)
			if fire or haste:
				line += " • " + ("Поджог" if fire else "Беглый огонь")
		Kind.FORGE:
			line = "Всем вашим бойцам"
			detail = "Бонус растёт с уровнем здания"
		Kind.REPAIR:
			line = "Полностью восстановит ворота и броню"
			detail = "Примените к воротам или пролому"
		Kind.ARMOR:
			line = "Каждому бойцу одной казармы"
			detail = "Броня поглощает урон первой"
		Kind.ARROWS:
			line = "К урону одной башни"
			detail = "Одно усиление на башню"
		Kind.HASTE:
			label("+50% скорострельности",x,y+61,width,23,WHITE,true)
			line = "Для одной башни"
			detail = "Одно усиление на башню"
	stats_row(card_stats(key,level,armor,fire,number),Vector2(x+width*0.5,y+60),25,82)
	label(line,x+5,y+96,width-10,20)
	if item.kind == Kind.BARRACKS and level == Rules.MAX_BARRACKS:
		label("Уровень III   •   Максимум",x+5,y+125,width-10,18,GOLD)
	elif item.kind == Kind.BARRACKS:
		label("За уровень",x+width*0.5-116,y+125,105,18,MUTED)
		stats_row([["sword","+1"],["heart","+1"]],Vector2(x+width*0.5+53,y+125),19,59)
	else:
		label(detail,x+5,y+125,width-10,18,MUTED)

func range_ring(slot: int, radius: float):
	var center: Vector3 = field.slot_center(0,slot)
	var ring := PackedVector2Array()
	for i in 65:
		var angle := TAU * i / 64
		var edge := center + Vector3(cos(angle),0,sin(angle)) * radius
		ring.append(field.camera.unproject_position(edge))
	draw_colored_polygon(ring,Color("f5cc6322"))
	draw_polyline(ring,GOLD,2,true)

func castle_controls():
	var level: int = game.castle
	label("Замок   " + TIERS[level],1385,719,210,21,GOLD,true)
	label("Доход   %d / ход" % game.income(),1385,746,210,18,MUTED)
	var rect := Rect2(1401,765,179,37)
	if level == Rules.MAX_CASTLE:
		label("Высший уровень",1385,782,210,16,GOLD)
		return
	var price: int = game.upgrade_price()
	var enabled: bool = game.gold >= price
	var over := rect.has_point(pointer)
	frame(rect,Color("49331b") if enabled else INK,GOLD if over else BRONZE)
	label("Улучшить",1405,783,114,18,WHITE if enabled else MUTED,true)
	art(7,Rect2(1521,772,23,23))
	label(str(price),1544,783,32,18,GOLD if enabled else Color("fa8573"))
	if enabled:
		hits.append({"rect":rect,"command":"upgrade","index":-1})
	if over and not dragging:
		frame(Rect2(1182,562,394,119),INK,GOLD)
		label("Замок " + TIERS[level+1] + "   •   Карты " + TIERS[level+1],1182,586,394,20,GOLD,true)
		label("+%d ОЗ сейчас   •   %d золота со след. хода" % [level+1,game.income()+1],1182,620,394,17)
		label("Скидка за ход %d   •   Минимальная цена %d" % [Rules.UPGRADE_DISCOUNT,Rules.MIN_UPGRADE_PRICE],1182,650,394,16,MUTED)

func sale_panel():
	var item = game.boards[0][inspected]
	var value: int = game.sale_value(inspected)
	frame(Rect2(607,305,386,120),INK,GOLD)
	label("%s   •   Ур. %d" % [Rules.CARDS[item.id].name,item.level],607,333,386,21,WHITE,true)
	if value > 0:
		button(Rect2(632,360,267,46),"Продать за %d" % value,"sell",inspected)
	else:
		label("Казна заполнена",632,383,267,19,MUTED)
	button(Rect2(916,360,52,46),"×","inspect",inspected)

# All cards use centered local coordinates. The inverse pose is also the hit test.
func hand_pose(i: int, count: int, lift: float) -> Transform2D:
	var distance := i - (count-1)*0.5
	var step := minf(104.0,810.0/maxi(1,count-1))
	var spread := distance / maxf(2.5,(count-1)*0.5)
	var selected: bool = game.selected == i+hand_offset
	var angle := spread * 0.19 * (1.0 - lift)
	var center := Vector2(800 + step*distance,796 + spread*spread*8)
	center.y -= maxf(10 if selected else 0, lift*36)
	var size := 1.08 + lift*0.10
	return Transform2D(angle,center).scaled_local(Vector2.ONE*size)

func hand_count() -> int:
	return mini(HAND_VISIBLE,game.hand.size()-hand_offset)

func hand_at(point: Vector2) -> int:
	if game.phase != Phase.PREPARE or inspected >= 0 or dragging:
		return -1
	var count := hand_count()
	# The front card owns its visible overlap and its original resting area.
	var front: int = (hovered_hand if hovered_hand >= 0 else game.selected)-hand_offset
	if front >= 0 and front < count:
		var pose := hand_pose(front,count,lifts.get(hand_offset+front,0.0))
		if HAND_RECT.has_point(pose.affine_inverse()*point) or HAND_RECT.has_point(hand_pose(front,count,0).affine_inverse()*point):
			return hand_offset+front
	for i in range(count-1,-1,-1):
		var pose := hand_pose(i,count,lifts.get(hand_offset+i,0.0))
		if HAND_RECT.has_point(pose.affine_inverse()*point):
			return hand_offset+i
	return -1

func draw_hand(upgrade_slot := -1):
	var count := hand_count()
	if count == 0:
		frame(Rect2(562,808,476,54),Color("1c3438df"),Color("ffe6b264"),12,1)
		label("Купленные карты появятся здесь",572,835,456,20,MUTED)
		return
	hovered_hand = hand_at(pointer)
	var order := range(count)
	var front: int = (hovered_hand if hovered_hand >= 0 else game.selected)-hand_offset
	if front >= 0 and front < count:
		order.erase(front)
		order.append(front)
	for i in order:
		var idx: int = hand_offset+i
		if dragging and not from_shop and idx == pressed_index:
			continue
		painting = hand_pose(i,count,lifts.get(idx,0.0))
		draw_set_transform_matrix(painting)
		card(game.hand[idx],HAND_RECT,false,idx,false,upgrade_slot if idx == game.selected and not dragging else -1)
	painting = Transform2D.IDENTITY
	draw_set_transform_matrix(painting)
	if hand_offset > 0:
		button(Rect2(274,790,47,53),"‹","scroll",-1)
	if hand_offset+count < game.hand.size():
		button(Rect2(1279,790,47,53),"›","scroll",1)

func market() -> int:
	frame(Rect2(344,4,912,167),Color("1b3033f5"),BRONZE,14)
	draw_line(Vector2(516,18),Vector2(516,152),Color("e0c2947f"),2)
	label("Магазин",353,34,155,25,GOLD,true)
	art(7,Rect2(384,60,32,32))
	label(str(game.gold),419,76,56,26,WHITE,true)
	var rect := Rect2(356,106,148,44)
	var active: bool = game.gold >= Rules.REFRESH_PRICE
	frame(rect,Color("66432c") if rect.has_point(pointer) and active else INK,GOLD if active else BRONZE,8)
	label("Обновить",362,128,88,18,WHITE if active else MUTED,true)
	art(7,Rect2(455,116,23,23))
	label(str(Rules.REFRESH_PRICE),478,128,20,19,GOLD)
	if active:
		hits.append({"rect":rect,"command":"refresh","index":-1})
	var hovered := -1
	for i in game.shop.size():
		var pos := offer_rect(i)
		var lifted: bool = dragging and from_shop and i == pressed_index
		card("" if lifted else game.shop[i],pos,true,i)
		if not dragging and pos.has_point(pointer) and game.shop[i] != "":
			hovered = i
	return hovered

func side_status():
	for side in 2:
		var left := 12 if side == 0 else 1270
		var color := BLUE if side == 0 else RED
		frame(Rect2(left,8,318,106),Color("192f35ef"),Color("ecd3a478"),12,1)
		var name_text: String = "Ваш замок  " + TIERS[game.castle] if side == 0 else game.opponent.name + "  " + TIERS[game.opponent.get("castle",1)]
		label(name_text,left+13,37,166,23,WHITE,true,HORIZONTAL_ALIGNMENT_LEFT)
		label("Честь  %d" % (game.honor if side == 0 else game.opponent.honor),left+185,37,122,20,GOLD)
		var bar := Rect2(left+14,63,290,32)
		frame(bar,Color("232d31"),Color("d8c59c"),4,1)
		bar = bar.grow(-3)
		var maximum: int = game.max_hp(side)
		bar.size.x *= float(game.hp[side])/maximum
		draw_rect(bar,color)
		bar.size.y *= 0.4
		draw_rect(bar,Color("ffffff28"))
		label("%d / %d" % [game.hp[side],maximum],left+14,79,290,21,WHITE,true)

func drag_key() -> String:
	return game.shop[pressed_index] if from_shop else game.hand[pressed_index]

func draw_drag(target: int):
	var center := pointer + Vector2(0,-118)
	center.x = clampf(center.x,62,1538)
	center.y = maxf(87,center.y)
	var valid: bool = target >= 0 and game.can_play(target,pressed_index,from_shop)
	var color := CYAN if valid else (Color("ff9874") if target >= 0 else GOLD)
	var tip := pointer
	if target >= 0 and target < Rules.SLOT_COUNT:
		tip = field.slot_point(0,target)-Vector2(0,4)
		brackets(Rect2(tip-Vector2(32,24),Vector2(64,48)),color,15,4)
	if pointer.y > 175:
		draw_line(center+Vector2(0,70),tip,Color("23292f"),6,true)
		draw_line(center+Vector2(0,70),tip,color,3,true)
		draw_circle(tip,7,INK)
		draw_circle(tip,4,color)
	painting = Transform2D(0,center)
	draw_set_transform_matrix(painting)
	card(drag_key(),HAND_RECT,from_shop,pressed_index,true,target)
	painting = Transform2D.IDENTITY
	draw_set_transform_matrix(painting)

func preparation():
	var hover_key := ""
	var hover_at := Vector2.ZERO
	var hover_item = null
	var upgrade_slot := -1
	var tip := "Купите или перетащите карту"
	var target := drop_target() if dragging else -1
	var active_key: String = drag_key() if dragging else (game.hand[game.selected] if game.selected >= 0 else "")
	if active_key != "":
		var kind = Rules.CARDS[active_key].kind
		match kind:
			Kind.ARROWS, Kind.HASTE: tip = "Выберите башню без усиления"
			Kind.ARMOR: tip = "Выберите казарму справа"
			Kind.REPAIR: tip = "Укажите свои ворота" if game.can_repair(game.GATE_SLOT) else "Ворота уже целы"
			Kind.TOWER: tip = "Слева • Макс. уровень "+TIERS[game.tower_limit()]
			Kind.BARRACKS: tip = "Справа • До уровня III"
			_: tip = "Справа • Здание или улучшение"
	elif game.gold < 1:
		tip = "Выберите карту или бой"
	if inspected >= 0 and Rules.defense(inspected):
		var tower = game.boards[0][inspected]
		range_ring(inspected,Rules.tower_radius(tower.id,tower.level))
	for slot in Rules.SLOT_COUNT:
		var pos: Vector2 = field.slot_point(0,slot)
		var rect := slot_rect(slot)
		var valid: bool = game.can_play(slot,pressed_index,from_shop) if dragging else game.can_place(slot)
		var over := rect.has_point(pointer)
		if dragging and over:
			tip = "Отпустите для розыгрыша" if valid else "Выберите другую ячейку"
		var placed = game.boards[0].get(slot)
		if over and inspected < 0 and Rules.defense(slot):
			if placed != null:
				var upgrade: bool = valid and active_key == placed.id
				if upgrade:
					upgrade_slot = slot
				range_ring(slot,Rules.tower_radius(placed.id,placed.level+int(upgrade)))
			elif valid:
				range_ring(slot,Rules.CARDS[active_key].radius)
		if placed == null:
			var tile := Rect2(pos-Vector2(31,28),Vector2(62,48))
			if valid or over:
				draw_rect(tile,Color("ffe29c3e") if valid else Color("fff3b329"))
				brackets(tile,CYAN if over else GOLD,15,3)
			if valid or active_key == "":
				var post := pos + Vector2(0,-3)
				draw_line(post,post+Vector2(0,12),Color("4c4030"),5)
				frame(Rect2(post-Vector2(13,11),Vector2(26,21)),Color("4d4935c5"),Color("f4d79db8"),3,1)
				label("+",post.x-13,post.y-1,26,20,WHITE,true)
		else:
			var badge := Rect2(pos+Vector2(-15,2),Vector2(30,22))
			frame(badge,Color("3d3330ed"),Color("ffdf9b"),4,1)
			label(str(placed.level),badge.position.x,badge.get_center().y,30,18,GOLD)
			if over and not valid and active_key != "":
				var key = active_key
				if key == placed.id:
					tip = "Максимальный уровень "+TIERS[game.tower_limit()] if Rules.defense(slot) else "Максимальный уровень III"
				elif Rules.defense(slot) and Rules.CARDS[key].kind in [Kind.ARROWS,Kind.HASTE]:
					tip = "На башню уже наложено усиление"
			if not valid and active_key == "":
				hits.append({"rect":rect,"command":"inspect","index":slot})
			if inspected == slot:
				draw_rect(rect,GOLD,false,2)
			elif over and inspected < 0 and not dragging:
				hover_key = placed.id
				hover_item = placed
				hover_at = pos - Vector2(0,56)
		if valid:
			if placed != null:
				brackets(rect,CYAN if over else GOLD,13,3)
			hits.append({"rect":rect,"command":"place","index":slot})
	var offer := market()
	frame(Rect2(12,735,245,148),Color("1b3033ed"),BRONZE,13,1)
	label(game.turn_title(),20,762,229,22,GOLD,true)
	label("Награда за бой  +%d" % game.paid_bonus if game.paid_bonus else "Подготовка",20,792,229,18,WHITE)
	draw_line(Vector2(34,814),Vector2(235,814),BRONZE,1)
	label("В руке   %d" % game.hand.size(),20,834,229,19,GOLD,true)
	label(tip,23,862,223,17,WHITE)
	frame(Rect2(1379,699,210,184),Color("1b3033f2"),BRONZE,13,1)
	draw_hand(upgrade_slot)
	if offer >= 0:
		hover_key = game.shop[offer]
		hover_at = Vector2(586+offer*120,338)
	elif hovered_hand >= 0:
		tooltip(game.hand[hovered_hand],Vector2.ZERO,0,1,0,0,true,card_period(game.hand[hovered_hand]))
	castle_controls()
	button(Rect2(1401,810,179,62),game.battle_title(),"battle")
	if dragging:
		draw_drag(target)
	elif inspected >= 0:
		sale_panel()
	elif hover_key != "" and upgrade_slot < 0:
		if hover_item != null:
			tooltip(hover_key,hover_at,hover_item.armor,hover_item.level,hover_item.haste,hover_item.fire,false,Rules.period(hover_item,game.preparation_wave()),true)
		else:
			tooltip(hover_key,hover_at,0,1,0,0,false,card_period(hover_key))
	if upgrade_slot >= 0:
		upgrade_preview(game.boards[0][upgrade_slot],field.slot_point(0,upgrade_slot))

func wave_status():
	if shown_wave != game.wave:
		shown_wave = game.wave
		wave_labels.clear()
		for side in 2:
			for slot in game.boards[side]:
				var building = game.boards[side][slot]
				var card = Rules.CARDS[building.id]
				if not card.has("change"):
					continue
				var number := Rules.period(building,game.wave)
				var stat: String = card.change.stat
				var value: float = game.changing_value(side,building.id,number,building.level,building.haste,building.fire)
				var suffix: String = {"speed":"%","rate":"/с"}.get(stat,"")
				var pos: Vector2 = field.slot_point(side,slot)+Vector2(0,10)
				var color := Color("98edaa") if card.change.step > 0 else GOLD
				if card.change.step < 0 and Rules.stat_value(building.id,stat,number) == card.change.limit:
					color = Color("ff9674")
				var icon := "heart" if stat == "hp" else "sword"
				var display := damage_text(building.id,building.level,building.fire,number) if stat == "damage" else number_text(value)+suffix
				wave_labels.append({"pos":pos,"text":display,"icon":icon if suffix.is_empty() else "","color":color})
	for info in wave_labels:
		var pos: Vector2 = info.pos
		var color: Color = info.color
		frame(Rect2(pos-Vector2(31,11),Vector2(62,22)),INK,color,5,1)
		if not info.icon.is_empty():
			emblem(info.icon,pos-Vector2(18,0),16)
			label(info.text,pos.x-9,pos.y,37,16,color,true)
		else:
			label(info.text,pos.x-29,pos.y,58,16,color,true)

func combat():
	wave_status()
	if game.phase == Phase.BATTLE:
		frame(Rect2(12,66,252,35),INK,BRONZE)
		art(7,Rect2(21,72,23,23))
		label(bonus_line(),48,83,208,17,GOLD,true)
	for i in field.units.size():
		var actor = field.units[i]
		var unit = game.troops[i]
		if not actor.visible or unit.hp <= 0 or (unit.max_armor == 0 and unit.hp == unit.max_hp):
			continue
		var offset := Vector2(-15,-actor.bar_height)
		if absf(actor.position.x) > Rules.Valley.BEND_START + 24:
			offset = Vector2(44 if actor.position.x > 0 else -74,-24)
		var pos: Vector2 = field.camera.unproject_position(actor.position) + offset
		draw_rect(Rect2(pos,Vector2(30,10)),INK)
		draw_rect(Rect2(pos+Vector2(2,5),Vector2(26.0*unit.hp/unit.max_hp,3)),Color("93e072"))
		if unit.armor > 0:
			draw_rect(Rect2(pos+Vector2(2,1),Vector2(26.0*unit.armor/unit.max_armor,3)),Color("69c9ff"))
	for fx in effects:
		var t: float = fx.age / fx.life
		if fx.has("critical"):
			if fx.age >= 0:
				critical_label(fx.pos,fx.age)
		elif fx.has("bounty"):
			if fx.age >= 0:
				label("+%d зол." % fx.bounty,fx.pos.x-55,fx.pos.y-30-t*50,110,21,GOLD,true)
		else:
			label("-%d" % fx.damage,fx.pos.x-55,fx.pos.y-t*42,110,36,Color("ffb77c"))

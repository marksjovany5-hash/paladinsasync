extends "res://game/models.gd"

const STEEL := Color("adbdce")
const EDGE := Color("eff8ff")
const IRON := Color("465064")
const LEATHER := Color("784534")
const GOLD := Color("ffc453")
const CLOTH := [Color("2c65aa"),Color("b4442c")]
var library := {}

class Marcher extends Node3D:
	var body := MeshInstance3D.new()
	var arms := MeshInstance3D.new()
	var legs := []
	var mounted := false
	var bar_height := 52
	func march(age: float):
		var stride := sin(age * (19 if mounted else 16))
		var bob := absf(stride) * (2.7 if mounted else 1.9)
		body.position.y = bob
		body.rotation.y = stride * 0.075
		arms.rotation.x = stride * (0.08 if mounted else 0.17)
		for i in legs.size():
			var foot = legs[i]
			foot.position.y = (13 if mounted else 10) + bob * 0.5
			foot.rotation.x = (1 if i%2 else -1) * stride * (0.55 if mounted else 0.7)

func soldier(key: String, side: int, level := 1) -> Marcher:
	var actor := Marcher.new()
	actor.mounted = key == "knights"
	var pivot := Vector3(0,32 if actor.mounted else 19,0)
	var tag := [key,side,level]
	if not library.has(tag):
		var body := Node3D.new()
		var arms := Node3D.new()
		var leg := Node3D.new()
		var cloth: Color = CLOTH[side]
		var orc := key in ["axes","band","berserk","brute","breakers","looters","giants"]
		if orc:
			greenskin(body,arms,key,cloth)
		else:
			guard(body,arms,key,cloth)
		if level > 1:
			veteran(body,arms,level,cloth,orc)
		if actor.mounted:
			for piece in body.get_children() + arms.get_children():
				piece.position.y += 13
				piece.position.z -= 3
			horse(body,cloth)
			if level > 1:
				block(body,0,33,20,11,3,10,GOLD if level == 3 else STEEL).rotation.x = 0.3
			block(leg,0,-5,0,4,11,4,LEATHER)
			block(leg,0,-11,1,5,4,6,DARK)
		else:
			block(leg,0,-3,0,5.2,7,6,LEATHER if orc else IRON)
			block(leg,0,-7,1,6,6,8,DARK)
			block(leg,0,-5,1,6.4,2,8.3,BRASS if orc else STEEL)
		library[tag] = [combine(body),combine(arms,pivot),combine(leg)]
	var parts = library[tag]
	actor.body.mesh = parts[0]
	actor.arms.mesh = parts[1]
	actor.add_child(actor.body)
	actor.body.add_child(actor.arms)
	actor.arms.position = pivot
	for i in (4 if actor.mounted else 2):
		var foot := MeshInstance3D.new()
		foot.mesh = parts[2]
		actor.legs.append(foot)
		actor.add_child(foot)
		foot.position.x = -4 if i in [0,3] else 4
		if actor.mounted:
			foot.position.z = -10 if i < 2 else 9
	actor.scale *= {"giants":1.25,"looters":0.93,"recruits":0.9,"guards":1.05,"runners":0.92,"breakers":1.09,"band":0.88,"brute":1.22,"champion":1.1,"knights":0.96}.get(key,1.0)
	actor.bar_height = {"giants":70,"brute":67,"knights":65,"pikes":60,"champion":63,"band":44}.get(key,54)
	actor.scale *= 1.0 + (level-1)*0.045
	actor.bar_height += (level-1)*4
	return actor

func veteran(body: Node3D, arms: Node3D, level: int, cloth: Color, orc: bool):
	var elite := level == 3
	var trim := GOLD if elite else STEEL
	var bright := Color("ffe398") if elite else EDGE
	# Shoulder caps and mantle are visible from the overhead camera on every turn.
	for s in [-1,1]:
		var x: int = s * (12 if orc else 11)
		round_part(body,x,24,0,14,5,IRON,0.9,6)
		round_part(body,x,27,0,15,4,trim,0.68,6)
		round_part(body,x,29,0,9,2,bright,0.8,6)
		block(arms,x,15,5,8,3,9,trim)
		if elite:
			for i in 2:
				round_part(body,x+s*(3+i*2),31-i*2,-2,5,13-i*2,bright,0.1,5).rotation.z = -s*0.54
	var mantle := cloth if elite else Color("597696")
	block(body,0,17,-11,20,19,3,mantle).rotation.x = 0.46
	block(body,0,10,-15,21,4,4,trim).rotation.x = 0.46
	block(body,0,18,-13,7,7,3,bright).rotation_degrees = Vector3(25,0,45)
	if elite:
		block(body,-7,34,-10,2,34,2,TIMBER)
		round_part(body,-7,52,-10,5,8,GOLD,0)
		block(body,-7,44,-18,2,12,17,cloth)
		block(body,-7,49,-18,3,3,18,GOLD)
		block(body,-7,44,-26,3,12,3,GOLD)

func horse(n: Node3D, cloth: Color):
	block(n,0,16,0,14,12,30,LEATHER)
	block(n,0,20,12,11,19,11,LEATHER).rotation.x = 0.42
	block(n,0,28,18,10,10,14,LEATHER).rotation.x = 0.3
	block(n,0,26,24,10.5,4,4,DARK)
	block(n,0,27,10,5,14,6,DARK).rotation.x = 0.4
	block(n,0,11,-18,5,18,6,DARK).rotation.x = 0.4
	block(n,0,21,-3,16,5,19,cloth)
	for s in [-1,1]:
		block(n,s*7,16,-3,3,12,19,cloth)
		block(n,s*8,11,-3,2,2,19,GOLD)
		block(n,s*9,17,-1,4,10,6,STEEL)
		block(n,s*4,33,15,3,6,3,LEATHER)
		block(n,s*5,29,19,2,2,2,DARK)

func guard(n: Node3D, arms: Node3D, key: String, cloth: Color):
	var champion := key == "champion"
	var knight := key == "knights"
	var trim := GOLD if champion or knight else STEEL
	var plate := EDGE if champion else STEEL
	block(n,0,13,0,15,7,11,cloth)
	round_part(n,0,18,0,14,12,plate,1.24)
	block(n,0,13,0,16,3,13,LEATHER)
	block(n,0,13,7,4,3,2,BRASS)
	block(n,0,19,8,5,9,2,cloth)
	block(n,0,17,-8,17,16,3,cloth).rotation.x = 0.26
	block(n,0,10,-10,17,2,3,trim)
	for s in [-1,1]:
		block(arms,s*9,17,2,6,11,6,IRON).rotation.x = -0.4
		block(arms,s*10,15,6,5,5,6,LEATHER)
		round_part(n,s*9,21,0,11,5,cloth,0.8)
		round_part(n,s*9,24,0,10,4,trim,0.55)
	round_part(n,0,28,1,13,11,IRON,1)
	round_part(n,0,32,1,15,7,plate,0.55)
	block(n,0,27,7,10,3,2,DARK)
	block(n,0,26,8,2,6,2,trim)
	if key == "mercs":
		round_part(n,0,32,1,20,6,LEATHER,0.6)
		for s in [-1,1]:
			block(arms,s*12,17,7,11,3,5,GOLD)
			block(arms,s*14,26,9,5,19,3,EDGE).rotation.z = -s*0.28
		return
	if key == "guards":
		block(n,0,37,1,6,9,15,GOLD)
		block(arms,-10,18,11,19,28,5,GOLD)
		block(arms,-10,18,14,15,24,3,cloth)
		block(arms,-10,18,16,8,8,2,EDGE).rotation.z = PI/4
		block(arms,11,20,9,3,39,3,WOOD)
		round_part(arms,11,41,9,9,13,STEEL,0,4)
		return
	if key == "recruits":
		round_part(n,0,33,1,20,8,Color("8ba051"),0.33)
		round_part(arms,-11,16,11,17,4,WOOD).rotation.x = PI/2
		round_part(arms,-11,16,14,9,4,IVORY).rotation.x = PI/2
		block(arms,11,21,9,5,19,5,WOOD).rotation.x = 0.4
		return
	if key == "runners":
		round_part(n,0,33,1,15,7,Color("358679"),0.52)
		for s in [-1,1]:
			for j in 3:
				block(n,s*(7+j*1.6),34-j*2,-3,3,12,3,EDGE).rotation.z = -s*0.8
			block(arms,s*11,19,8,4,14,3,STEEL).rotation.x = 0.57
			block(n,s*3,22,-13,5,22,2,cloth).rotation.x = 0.95
		return
	if key == "pikes":
		round_part(n,0,30,1,19,5,STEEL,0.45)
		round_part(n,0,34,1,10,6,IRON,0.1)
		block(arms,11,28,11,2.8,53,2.8,WOOD).rotation.x = 0.47
		round_part(arms,11,56,25,7,15,EDGE,0,4).rotation.x = 0.47
		block(arms,6,47,20,12,6,2,cloth)
		block(arms,6,45,20,12,1.4,2,GOLD)
		return
	if champion:
		round_part(n,0,33,1,16,5,GOLD)
		for i in 6:
			var a := i * TAU/6
			round_part(n,6*cos(a),38,1+6*sin(a),4,9,GOLD,0,4)
		for s in [-1,1]:
			for j in 3:
				block(n,s*(12+j*2),27-j*2,-3,4,12,4,EDGE).rotation.z = -s*0.62
		block(arms,15,22,7,4,30,3,BRASS).rotation.z = -0.32
		block(arms,19,36,7,20,11,10,GOLD)
		for s in [-1,1]:
			block(arms,19+s*9,36,7,4,13,12,EDGE)
		block(arms,19,36,13,5,5,2,cloth).rotation.z = 0.78
	else:
		if knight:
			block(n,0,38,-3,6,12,14,cloth).rotation.x = -0.38
			block(n,0,41,-10,5,6,10,GOLD).rotation.x = -0.5
		block(arms,11,17,7,12,3,4,BRASS)
		block(arms,11,27,8,4,19,3,EDGE).rotation.x = 0.18
		round_part(arms,11,39,10,5,7,STEEL,0,4)
	block(arms,-11,17,10,15,17,4,trim)
	block(arms,-11,17,13,12,14,3,cloth)
	block(arms,-11,17,15,3,12,1,trim)
	block(arms,-11,19,15,11,3,1,trim)

func greenskin(n: Node3D, arms: Node3D, key: String, cloth: Color):
	var brute := key == "brute"
	var raider := key == "band"
	var berserk := key == "berserk"
	var skin := Color("688343") if not brute else Color("567442")
	round_part(n,0,16,0,15,14,skin,1.45)
	block(n,0,11,0,17,5,13,cloth)
	block(n,0,14,0,18,3,15,LEATHER)
	block(n,0,14,8,5,4,2,BRASS)
	block(n,0,19,9,4,18,2,LEATHER).rotation.z = -0.93
	block(n,0,26,4,14,12,12,skin)
	block(n,0,24,10,13,6,6,skin)
	for s in [-1,1]:
		block(n,s*3,28,10,4,2,2,LIGHT)
		round_part(n,s*5,26,13,3,7,IVORY,0).rotation.z = -s*0.28
		round_part(n,s*8,28,4,5,9,skin,0).rotation.z = -s*1.08
		block(arms,s*11,16,3,8,13,8,skin).rotation.x = -0.38
		block(arms,s*12,15,6,8.4,5,8.4,IRON)
		round_part(n,s*10,21,-1,13,7,cloth,0.74)
		round_part(n,s*10,19,-1,14,2,BRASS)
		if brute or berserk:
			for z in [-4,3]:
				round_part(n,s*12,26,z,5,11,IVORY,0).rotation.z = -s*0.52
	if key == "looters":
		round_part(n,0,32,3,18,8,Color("823847"),0.7)
		block(n,0,26,11,14,4,4,LEATHER)
		round_part(n,0,22,-11,22,20,Color("b4783b"),0.65)
		round_part(n,0,33,-11,13,6,GOLD)
		round_part(arms,-13,18,10,15,5,GOLD).rotation.x = PI/2
		block(arms,12,20,10,5,15,4,EDGE).rotation.x = 0.6
	elif key == "giants":
		round_part(n,0,33,3,20,12,IRON,0.7)
		for s in [-1,1]:
			block(arms,s*12,19,7,15,16,16,SLATE)
			block(arms,s*12,19,16,8,8,3,LIGHT).rotation.z = PI/4
			round_part(n,s*10,36,3,8,16,IVORY,0.1).rotation.z = -s*0.57
	elif key == "breakers":
		round_part(n,0,31,4,17,7,Color("b94123"))
		for s in [-1,1]:
			round_part(n,s*8,36,4,6,14,IVORY,0).rotation.z = -s*0.58
			block(arms,s*15,22,8,4,26,4,TIMBER).rotation.z = -s*0.21
			block(arms,s*18,34,8,14,11,11,IRON)
			block(arms,s*23,34,8,4,12,12,BRASS)
			block(arms,s*18,34,14,6,6,2,LIGHT).rotation.z = 0.78
	elif raider:
		round_part(n,0,31,2,18,10,cloth,0.45)
		block(n,0,25,11,13,5,4,LEATHER)
		round_part(arms,-12,15,10,17,4,WOOD).rotation.x = PI/2
		round_part(arms,-12,15,13,8,4,BRASS).rotation.x = PI/2
		block(arms,12,22,12,5,20,3,STEEL).rotation.x = 0.58
		round_part(arms,12,32,19,6,9,EDGE,0,4).rotation.x = 0.75
	elif brute:
		round_part(n,0,32,3,18,8,IRON,0.62)
		round_part(n,0,29,3,18.5,3,BRASS)
		for s in [-1,1]:
			round_part(n,s*9,35,4,6,16,IVORY,0).rotation.z = -s*0.68
		block(arms,15,22,7,4,29,4,LEATHER)
		round_part(arms,15,35,7,16,15,IRON)
		for y in [29,40]:
			round_part(arms,15,y,7,17,3,BRASS)
		for i in 6:
			var a := i*TAU/6
			var thorn = round_part(arms,15+9*cos(a),35,7+9*sin(a),6,9,STEEL,0)
			thorn.quaternion = Quaternion(Vector3.UP,Vector3(cos(a),0,sin(a)))
	else:
		for i in 4:
			round_part(n,0,33,8-i*4,7,17 if berserk else 10,Color("bc512e") if berserk else DARK,0.1).rotation.x = -0.35
		for s in ([-1,1] if berserk else [1]):
			block(arms,s*14,21,7,3,27,4,WOOD).rotation.z = -s*0.15
			block(arms,s*17,30,7,6,9,6,BRASS)
			block(arms,s*21,30,7,7,13,5,IRON).rotation.z = -s*0.2
			block(arms,s*25,30,7,3,16,5,EDGE).rotation.z = -s*0.2
		if not berserk:
			round_part(n,-11,25,0,8,10,IVORY,0).rotation.z = 0.42

extends "res://game/models.gd"

# Roof colours identify the faction, cloth identifies the owner.
const AZURE := Color("275291")
const GOLD := Color("ffc358")
const HIDE := Color("b73920")
const IRON := Color("493b3b")
const BONE := Color("ffe3af")
const BASALT := Color("332b48")
const AMETHYST := Color("7443a2")
const SPIRIT := Color("49ffc0")

func castle(race: int, side: int, level: int) -> MeshInstance3D:
	var design: Callable = [citadel,war_hall,necropolis_keep][race]
	return cached_model(["castle",race,side,level],design.bind(BANNERS[side],level))

func pennant(n: Node3D, x: float, y: float, z: float, cloth: Color):
	block(n,x,y-15,z,3,49,3,TIMBER)
	round_part(n,x,y+12,z,6,10,GOLD,0,5)
	block(n,x+11,y,z,22,16,3,cloth)
	block(n,x+25,y-3,z-2,10,13,3,cloth).rotation.y = 0.42
	block(n,x+8,y,z+1.9,6,6,1,IVORY).rotation.z = PI/4

func stairs(n: Node3D, tint: Color):
	for i in 4:
		block(n,0,6-i*1.55,52+i*6,46-i*2,5,8,tint.lightened(i*0.05))

func citadel(cloth: Color, level: int) -> Node3D:
	var n := Node3D.new()
	block(n,0,4,0,146,9,99,SLATE)
	block(n,0,22,0,135,34,92,STONE)
	block(n,0,38,0,138,6,96,IVORY)
	block(n,0,57,-7,77,45,66,PLASTER)
	for h in [43,72]:
		block(n,0,h,-7,82,5,70,GOLD if level >= 2 else TIMBER)
	for x in [-33,-22,22,33]:
		block(n,x,59,27,6,20,3,SLATE)
		block(n,x,59,29,3,14,2,LIGHT)
	roof(n,88,94,76,AZURE,0,-7)
	block(n,0,102,-7,6,5,83,GOLD)
	for s in [-1,1]:
		for z in [-33,33]:
			var x: int = 55*s
			var h := 64 if z < 0 else 43
			round_part(n,x,h*0.5,z,36,h,STONE,0.86)
			round_part(n,x,10,z,37,6,SLATE)
			round_part(n,x,h-4,z,36,5,BRASS)
			round_part(n,x,h+2,z,39,8,IVORY)
			block(n,x,h-18,z+16,5,13,3,SLATE)
			if z < 0 or level >= 3:
				spire(n,x,h+8,z,42,AZURE)
			else:
				for i in 8:
					var a := TAU*i/8
					block(n,x+15*cos(a),h+10,z+15*sin(a),8,10,8,STONE).rotation.y = -a
		block(n,30*s,29,48,14,28,4,cloth)
		block(n,30*s,30,51,7,7,2,GOLD).rotation.z = PI/4
		if level >= 4:
			block(n,30*s,46,50,19,6,6,GOLD)
		for j in 3:
			block(n,s*(28+j*10),44,42,7,9,10,IVORY)
	# An arched portcullis with a projecting gatehouse.
	block(n,0,27,47,44,43,17,PLASTER)
	block(n,0,20,57,28,28,3,DARK)
	round_part(n,0,32,57,28,3,DARK,1,12).rotation.x = PI/2
	for x in [-10,-5,0,5,10]:
		block(n,x,24,59,3,34-absf(x)*0.7,2,WOOD)
	block(n,0,26,60,28,3,2,BRASS)
	stairs(n,STONE)
	roof(n,52,55,28,AZURE,0,48)
	# Crown on the gable, with a stone matching the banners.
	block(n,0,83,36,34,9,6,GOLD)
	for i in [-1,0,1]:
		block(n,i*13,92,36,7,18 if i == 0 else 13,6,GOLD).rotation.z = -i*0.32
	block(n,0,84,41,8,8,3,cloth).rotation.z = PI/4
	pennant(n,-52,119,-30,cloth)
	if level >= 5:
		round_part(n,0,103,-18,31,46,STONE)
		spire(n,0,123,-18,41,AZURE)
	if level >= 6:
		pennant(n,53,119,-30,cloth)
	return n

# A segmented horn bends back towards the centre at the tip.
func tusk(n: Node3D, foot: Vector3, sign_x: int, size: float):
	var p := foot
	for v in [Vector3(16,21,0),Vector3(5,21,-3),Vector3(-8,22,-5)]:
		var delta: Vector3 = v*Vector3(sign_x,1,1)*size
		var mid := p+0.5*delta
		var diameter := 22 if v.x == 16 else (15 if v.x == 5 else 8)
		var tip := 0.04 if v.x < 0 else (diameter-7.0)/diameter
		var piece = round_part(n,mid.x,mid.y,mid.z,diameter*size,delta.length()+2.2,BONE,tip,7)
		piece.quaternion = Quaternion(Vector3.UP,delta.normalized())
		p += delta

func war_hall(cloth: Color, level: int) -> Node3D:
	var n := Node3D.new()
	round_part(n,0,6,0,149,13,IRON,1,10).scale.z = 121
	round_part(n,0,29,0,125,43,WOOD,0.88,10).scale.z = 107
	for j in 14:
		var a := TAU*j/14
		if sin(a) > 0.86:
			continue
		var x := 60*cos(a)
		var z := 49*sin(a)
		round_part(n,x,30,z,14,51,TIMBER,1,6)
		round_part(n,x,19,z,15,7,IRON if level < 2 else BRASS)
		round_part(n,x,61,z,14,18,BONE,0,6)
	# Stacked red hide canopies, bound with iron and radial seams.
	for h in [50,74]:
		var width := 146 if h == 50 else 104
		round_part(n,0,h,-7,width,9,IRON,0.98,10)
		round_part(n,0,h+14,-7,width-4,25,HIDE if h == 50 else Color("d75024"),0.55,10)
		for j in 10:
			var a := TAU*j/10
			var post = block(n,cos(a)*width*0.375,h+15,sin(a)*width*0.375-7,5,40 if h==50 else 34,5,IRON)
			post.quaternion = Quaternion(Vector3.UP,Vector3(-cos(a),0.85,-sin(a)).normalized())
	round_part(n,0,91,-7,58,10,IRON)
	round_part(n,0,99,-7,45,10,HIDE,0.5)
	for s in [-1,1]:
		tusk(n,Vector3(50*s,51,-25),s,1.18 if level >= 3 else 0.95)
		tusk(n,Vector3(43*s,10,45),s,0.96)
		round_part(n,43*s,18,45,23,12,IRON if level < 2 else BRASS)
		block(n,s*31,37,56,15,32,4,cloth)
		block(n,s*31,36,59,7,7,2,IVORY).rotation.z = 0.78
		if level >= 4:
			round_part(n,s*58,73,10,15,37,IRON,0,5).rotation.z = -s*0.42
		if level >= 5:
			block(n,s*17,106,-6,6,53,6,TIMBER).rotation.z = -s*0.7
			block(n,s*31,123,-6,26,17,11,SLATE).rotation.z = -s*0.7
	block(n,0,27,50,50,47,13,TIMBER)
	block(n,0,23,58,36,36,4,DARK)
	stairs(n,TIMBER)
	# Heavy metal jaw with two tusks guarding the entrance.
	block(n,0,52,57,56,12,12,IRON)
	for i in [-2,-1,0,1,2]:
		round_part(n,i*10,45,63,11,14 if abs(i)<2 else 24,BONE,0,5).rotation.z = PI
	block(n,0,64,58,20,20,9,IRON).rotation.z = PI/4
	block(n,0,64,64,11,11,5,BRASS).rotation.z = PI/4
	pennant(n,-9,123,-9,cloth)
	if level >= 6:
		for i in [-1,0,1]:
			round_part(n,i*14,111,6,13,39 if i==0 else 29,GOLD,0,5)
	return n

func needle(n: Node3D, x: float, z: float, h: float, width: float, gilded: bool):
	round_part(n,x,h*0.5,z,width,h,BASALT,0.67,6)
	round_part(n,x,h*0.71,z,width*0.91,6,SPIRIT,1,6)
	round_part(n,x,h,z,width,9,BRASS if gilded else SLATE,1,6)
	round_part(n,x,h+22,z,width*1.12,41,AMETHYST,0.02,6)
	block(n,x,h-10,z+width*0.34,5,13,3,SPIRIT)

func necropolis_keep(cloth: Color, level: int) -> Node3D:
	var n := Node3D.new()
	round_part(n,0,5,0,148,11,SLATE,1,8).scale.z = 124
	round_part(n,0,13,0,137,7,SPIRIT,1,8).scale.z = 117
	round_part(n,0,26,0,139,21,BASALT,0.86,8).scale.z = 119
	round_part(n,0,51,-8,95,47,AMETHYST,0.7,8)
	round_part(n,0,73,-8,81,10,BASALT,0.82,8)
	round_part(n,0,79,-8,61,5,SPIRIT,1,8)
	round_part(n,0,82,-8,44,5,BASALT,1,8)
	# Faceted soul stone above the open sanctum.
	var gem := 37 if level < 5 else 49
	round_part(n,0,105,-8,gem,29,Color("20cdaa"),0.04,5).rotation.z = PI
	round_part(n,0,133,-8,gem,28,SPIRIT,0.02,5)
	for s in [-1,1]:
		needle(n,51*s,-27,78 if level < 3 else 98,36,level>=4)
		needle(n,56*s,27,43,28,level>=4)
		block(n,s*40,43,42,15,34,4,cloth)
		block(n,s*40,47,45,7,7,2,SPIRIT).rotation.z = PI/4
		round_part(n,s*29,83,-8,12,56,STONE,0,5).rotation.z = -s*0.26
		if level >= 2:
			round_part(n,s*24,66,42,11,45,BONE,0,5).rotation.z = -s*0.52
		if level >= 6:
			needle(n,s*23,-47,108,22,true)
	# Skull-shaped portal with green eye sockets and a ribbed arch.
	block(n,0,26,49,47,43,14,BASALT)
	block(n,0,24,57,33,39,4,Color("153439"))
	block(n,0,21,60,22,30,2,SPIRIT)
	block(n,0,56,48,47,32,24,IVORY)
	block(n,0,73,46,36,7,19,STONE)
	for s in [-1,1]:
		block(n,s*12,57,61,17,14,5,BASALT).rotation.z = 0.23*s
		block(n,s*12,56,64,10,6,2,SPIRIT).rotation.z = 0.23*s
		block(n,s*20,28,58,7,25,6,STONE).rotation.z = s*0.16
		round_part(n,s*21,38,61,9,26,BONE,0.05,5).rotation.z = PI
	for i in [-1,0,1]:
		block(n,i*9,39,59,7,10,6,IVORY)
	block(n,0,49,62,6,7,4,BASALT).rotation.z = PI/4
	stairs(n,SLATE)
	return n

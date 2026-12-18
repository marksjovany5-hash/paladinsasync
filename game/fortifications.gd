extends "res://game/castles.gd"

const Circuit = preload("res://game/circuit.gd")
const HUMAN := 0
const ORC := 1
const UNDEAD := 2
const OBSIDIAN := Color("514663")

# All three silhouettes share collision-free openings. Only the doors disappear.
func walls(race: int) -> MeshInstance3D:
	return cached_model(["walls",race],curtain.bind(race))

func doors(race: int) -> MeshInstance3D:
	return cached_model(["doors",race],gate.bind(race))

func guards(race: int) -> MeshInstance3D:
	return cached_model(["sentries",race],guard_pair.bind(race))

func standards(side: int) -> MeshInstance3D:
	return cached_model(["standards",side],flags.bind(BANNERS[side]))

func flags(cloth: Color) -> Node3D:
	var n := Node3D.new()
	for s in [-1,1]:
		for t in [-1,1]:
			pennant(n,s*Circuit.WALL,107,t*Circuit.EDGE,cloth)
		for x in [-304,304]:
			block(n,x,26,s*Circuit.EDGE+16,21,32,3,cloth)
			block(n,x,42,s*Circuit.EDGE+16,27,4,5,GOLD)
			block(n,x,28,s*Circuit.EDGE+18,9,9,2,IVORY).rotation.z = PI/4
	return n

func curtain(race: int) -> Node3D:
	var n := Node3D.new()
	for s in [-1,1]:
		var z: float = s*Circuit.EDGE
		var x: float = s*Circuit.WALL
		match race:
			HUMAN:
				block(n,0,15,z,1120,30,18,STONE)
				block(n,0,6,z,1120,10,22,SLATE)
				block(n,0,31,z,1120,6,22,PLASTER)
				for j in range(-22,23):
					block(n,j*25,38,z,14,10,19,IVORY)
				for j in range(-3,4):
					var at := j*152
					block(n,at,22,z,26,44,27,PLASTER)
					block(n,at,45,z,32,6,31,BRASS)
					round_part(n,at,54,z,42,15,AZURE,0.45,4).rotation.y = PI/4
					if j%2:
						block(n,at,28,z+14,16,20,4,AZURE)
						block(n,at,27,z+17,10,3,2,GOLD)
						block(n,at,27,z+17,3,14,2,GOLD)
					else:
						block(n,at,26,z+14,7,18,3,SLATE)
						block(n,at,26,z+16,3,13,2,LIGHT)
			ORC:
				block(n,0,16,z,1120,32,13,TIMBER)
				for j in range(-33,34):
					var h := 32+5*cos(j*11)
					var log_color := WOOD if j%3 else Color("844329")
					round_part(n,j*16.5,h/2,z,19,h,log_color,0.89,6)
					round_part(n,j*16.5,h+7,z,17,15,WHEAT,0.02,6)
				for h in [9,26]:
					block(n,0,h,z,1120,6,21,IRON)
				for j in range(-3,4):
					var at := j*152
					block(n,at,25,z,28,50,27,HIDE)
					block(n,at,48,z,36,8,32,IRON)
					for k in [-1,1]:
						round_part(n,at+k*12,57,z,12,25,BONE,0.02,5).rotation.z = -k*0.34
					if abs(j)==2:
						round_part(n,at,56,z,18,11,IRON,1.65,6)
						round_part(n,at,69,z,18,30,LIGHT,0.02,5).rotation.z = 0.22
						round_part(n,at+5,65,z+6,11,16,Color("ff6c1a"),0.01,5)
					else:
						block(n,at,26,z+15,18,18,5,IRON).rotation.z = PI/4
						block(n,at,26,z+19,9,9,3,BRASS).rotation.z = PI/4
			UNDEAD:
				block(n,0,14,z,1120,29,19,BASALT)
				block(n,0,26,z,1120,4,21,SPIRIT)
				block(n,0,31,z,1120,6,23,OBSIDIAN)
				for j in range(-21,22):
					var h := 19 if j%2==0 else 10
					round_part(n,j*25,33+h*0.5,z,20,h,AMETHYST,0.04,4)
				for j in range(-3,4):
					var at := j*152
					block(n,at,21,z,27,43,26,OBSIDIAN)
					block(n,at,42,z,35,7,33,BASALT)
					for k in [-1,1]:
						round_part(n,at+k*15,40,z,12,41,BONE,0.08,5).rotation.z = -k*0.31
					crystal(n,at,53,z,14)
					if j%2 or j==0:
						skull_badge(n,at,z+16)
		# Short walls flank both the entrance and the outbound road.
		for k in [-1,1]:
			var main: Color = [STONE,TIMBER,BASALT][race]
			var cap: Color = [IVORY,IRON,OBSIDIAN][race]
			block(n,x,16,k*107,20,34,135,main)
			block(n,x,34,k*107,23,6,135,cap)
			for j in 6:
				var at: int = k*(46+j*21)
				if race == HUMAN:
					block(n,x,41,at,21,10,12,IVORY)
				elif race == ORC:
					round_part(n,x,24,at,22,49,WOOD,1,6)
					round_part(n,x,54,at,20,23,BONE,0.05,6)
				else:
					round_part(n,x,43,at,20,20,AMETHYST,0.03,4)
					block(n,x-11,21,at,4,18,5,SPIRIT)
			for edge in [42,170]:
				bastion(n,race,x,k*edge)
			# Clear sight line through the broken entrance and open exit.
			block(n,x-19,37,k*41,8,17,8,IRON)
			round_part(n,x-19,50,k*41,12,20,SPIRIT if race==UNDEAD else LIGHT,0.05,5)
		if s == 1:
			block(n,x,57,0,24,11,79,[STONE,WOOD,BASALT][race])
			block(n,x,64,0,28,5,80,[AZURE,HIDE,AMETHYST][race])
			block(n,x,65,0,19,19,14,SPIRIT if race==UNDEAD else BRASS).rotation.x = PI/4
	return n

func skull_badge(n: Node3D, x: float, z: float):
	block(n,x,30,z,23,17,8,BONE)
	block(n,x,39,z,16,5,7,IVORY)
	for k: int in [-1,1]:
		block(n,x+k*6,30,z+5,8,7,3,BASALT).rotation.z = k*0.32
		block(n,x+k*6,30,z+7,5,3,1,SPIRIT)
	for i in 3:
		block(n,x-6+i*6,20,z,4,10,7,IVORY)

func crystal(n: Node3D, x: float, y: float, z: float, w: float):
	round_part(n,x,y-w*0.35,z,w,w*0.74,Color("139b94"),0.02,5).rotation.z = PI
	round_part(n,x,y+w*0.49,z,w,w,SPIRIT,0.02,5)

func bastion(n: Node3D, race: int, x: float, z: float):
	match race:
		HUMAN:
			round_part(n,x,25,z,38,52,STONE,0.88,8)
			round_part(n,x,40,z,39,6,BRASS)
			round_part(n,x,49,z,43,11,PLASTER)
			spire(n,x,55,z,46,AZURE)
			block(n,x-17,28,z,5,17,6,SLATE)
		ORC:
			round_part(n,x,24,z,42,49,WOOD,0.83,7)
			for h in [13,43]:
				round_part(n,x,h,z,44,8,IRON,0.95,7)
			round_part(n,x,56,z,47,22,HIDE,0.47,7)
			round_part(n,x,68,z,20,7,BRASS,1,7)
			for d in [-1,1]:
				tusk(n,Vector3(x+d*13,48,z),d,0.53)
		UNDEAD:
			round_part(n,x,24,z,46,49,BASALT,0.68,6)
			round_part(n,x,41,z,39,6,SPIRIT,1,6)
			round_part(n,x,49,z,44,11,AMETHYST,0.66,6)
			crystal(n,x,70,z,22)
			for d in [-1,1]:
				round_part(n,x+d*18,52,z,13,48,IVORY,0.02,5).rotation.z = -d*0.20

func gate(race: int) -> Node3D:
	var n := Node3D.new()
	for i in range(-4,5):
		var tint: Color = [WOOD if i%2 else TIMBER,HIDE if i%2 else WOOD,OBSIDIAN if i%2 else BASALT][race]
		block(n,0,23,i*8,15,46,7.7,tint)
		if race == UNDEAD:
			block(n,0,48,i*8,17,5,3,SPIRIT)
		elif race == ORC:
			round_part(n,0,53,i*8,12,13+4*(i%2),BONE,0,5)
	for h in [7,38]:
		block(n,0,h,0,19,6,72,[BRASS,IRON,AMETHYST][race])
	for d in [-1,1]:
		block(n,0,22,d*16,21,5,38,[SLATE,IRON,IVORY][race]).rotation.x = d*0.83
		block(n,0,48,d*17,31,5,33,[AZURE,IRON,BASALT][race])
	block(n,0,26,0,24,18,18,[AZURE,IRON,AMETHYST][race]).rotation.x = PI/4
	block(n,0,26,0,27,9,9,SPIRIT if race==UNDEAD else GOLD).rotation.x = PI/4
	return n

func guard_pair(race: int) -> Node3D:
	var n := Node3D.new()
	for z in Circuit.SENTRY_OFFSETS:
		var x := -Circuit.WALL
		var base: Color = [STONE,WOOD,OBSIDIAN][race]
		var trim: Color = [BRASS,IRON,AMETHYST][race]
		round_part(n,x,29,z,44,58,base,0.83,8)
		round_part(n,x,47,z,42,6,trim,1,8)
		block(n,x,56,z,47,8,47,trim)
		for d in [-1,1]:
			block(n,x,67,z+d*19,33,18,6,base)
		# Forward facing arrow slit and projecting bow.
		block(n,x-14,66,z,16,12,25,DARK)
		block(n,x-22,67,z,31,4,4,BRASS)
		block(n,x-30,67,z,4,4,33,IVORY)
		if race == HUMAN:
			roof(n,81,57,53,AZURE,x,z)
			block(n,x,90,z,5,4,55,BRASS)
		elif race == ORC:
			round_part(n,x,82,z,66,22,HIDE,0.55,6)
			round_part(n,x,94,z,36,5,IRON,1,6)
			for d in [-1,1]:
				round_part(n,x,90,z+d*19,12,29,BONE,0.02,5).rotation.x = d*0.35
		else:
			round_part(n,x,79,z,61,12,BASALT,0.63,6)
			crystal(n,x,93,z,19)
			for d in [-1,1]:
				round_part(n,x,85,z+d*21,12,37,AMETHYST,0.02,5)
	return n

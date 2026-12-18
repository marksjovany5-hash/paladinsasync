extends "res://game/valley.gd"

var scenery := MeshInstance3D.new()
var terrain := MeshInstance3D.new()
var variation := FastNoiseLite.new()
var connections := MeshInstance3D.new()
var count := 0
var provinces := Node3D.new()
var landscapes := {}
const HUMAN := 0
const ORC := 1
const UNDEAD := 2
const SOIL = [Color("4a9659"),Color("b46037"),Color("544965")]
const ROCK = [Color("8c9691"),Color("8e4830"),Color("39354e")]
const TRAIL = [Color("d9bf99"),Color("de9857"),Color("827994")]
const MAGIC := Color("61efc4")

func _ready():
	paths.free()
	variation.seed = 176
	variation.frequency = 0.008
	variation.fractal_octaves = 3
	add_child(terrain)
	add_child(connections)
	add_child(scenery)
	add_child(provinces)

func build(layout,races: Array):
	if count != layout.order.size():
		landscapes.clear()
		common_ground(layout)
	# The race of a neighbour can change without moving a single castle.
	ground(layout,races)
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 9247
	for side in layout.order:
		route(layout,side,races[side],races[layout.following(side)])
	connections.mesh = bake()
	for old in provinces.get_children():
		old.queue_free()
	for id in layout.order:
		var race: int = races[id]
		if not landscapes.has(race):
			landscapes[race] = province(layout,race)
		var district := MeshInstance3D.new()
		district.mesh = landscapes[race]
		district.transform = layout.bases[id]
		provinces.add_child(district)

func common_ground(layout):
	count = layout.order.size()
	rng.seed = 9171
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = layout.radius
	var extent := maxf(2500,r*2.9)
	# The lake, shore and outer forests contract with the road.
	var lake := maxf(70,(r-240)*0.68)
	for i in 96:
		var a := TAU*i/96
		var b := TAU*(i+1)/96
		var p := shore(a,lake)
		var q := shore(b,lake)
		triangle(Vector3.ZERO,p*0.93,q*0.93,vary(Color("318999"),0.025))
		quad(p*0.93,p,q,q*0.93,Color("56bebb"))
		quad(p,p*1.03,q*1.03,q,Color("c9b88b"))
		if i%3 == 0:
			boulder(p,rng.randf_range(10,22),GRANITE)
		if lake > 200 and i%5 == 0:
			var spot := p*rng.randf_range(0.4,0.85)+Vector3.UP
			quad(spot,spot+Vector3(42,0,0),spot+Vector3(48,0,3),spot+Vector3(6,0,3),Color("93e1da"))
	if lake > 225:
		# Ruined island keep and a small ring of sparkling ripples.
		var scale_factor := lake/900.0
		var stone := Color("a9b9ab")
		taper(Vector3.DOWN*3,218*scale_factor,185*scale_factor,26*scale_factor,Color("d6c290"),14)
		taper(Vector3.UP*18*scale_factor,190*scale_factor,179*scale_factor,14*scale_factor,MOSS,14)
		for j in 19:
			var a := TAU*j/19
			var p := Vector3(cos(a)*141,23,sin(a)*114)*scale_factor
			if j%3 == 0:
				tree(p,scale_factor*(122+j*4))
			else:
				boulder(p,scale_factor*(27+j),GRANITE)
		for j in range(-2,3):
			var h := 250-absi(j)*64
			var p := Vector3(j*37,24,-12)*scale_factor
			taper(p,30*scale_factor,27*scale_factor,h*scale_factor,stone,7)
			taper(p+Vector3.UP*h*scale_factor,38*scale_factor,1,83*scale_factor,Color("3c5463"),7)
		for j in 32:
			var a := j*TAU/32
			var p := Vector3(cos(a),0,sin(a))*lake*(0.29+0.016*sin(a*4))
			var sideway := Vector3(-sin(a),0,cos(a))*scale_factor*30
			quad(p,p+sideway,(p+sideway)*1.02,p*1.02,Color("95e7df"))
	# Scatter distant rocky ridges behind the treeline.
	for i in 290:
		var a := rng.randf()*TAU
		var pos := Vector3(cos(a),0,sin(a))*rng.randf_range(maxf(1480,r+730),extent)
		var s := rng.randf_range(50,162)
		boulder(pos,s,GRANITE.lerp(MOSS,0.4))
		for j in 7:
			tree(pos+Vector3(s*sin(j),0,s*cos(j)),rng.randf_range(72,146))
	scenery.mesh = bake()

func bake() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	return surface.commit()

# Buildings and foliage can share a local mesh. The soil underneath spans the entire ring.
func province(layout,race: int) -> ArrayMesh:
	rng.seed = 4382+race
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius: float = layout.radius
	var inner := minf(620,radius-maxf(80,(radius-240)*0.76))
	var slope := 100.0 if count == 2 else tan(PI/count)
	courtyard(race)
	outskirts(race,radius,slope)
	for i in 190:
		var back := i%3 == 0
		var z := -rng.randf_range(237,inner-20) if back else rng.randf_range(275,704)
		var width := minf(700,(radius+z)*slope-49)
		if width<35 or (back and inner<265):
			continue
		var x := rng.randf_range(-width,width)
		if back and absf(x)>522:
			continue
		var p := Vector3(x,0,z)
		var h := rng.randf_range(60,156) * (0.78 if back else 1.0)
		# Low foliage close to the front wall keeps the construction rows clear.
		if not back:
			h = minf(h,(z-177)*0.82)
		if i%7 == 0:
			boulder(p,h*0.31,ROCK[race])
		elif race==HUMAN:
			if i%4 == 0:
				broadleaf(p,h,Color("76a83c"))
			else:
				tree(p,h)
		elif race==ORC:
			if rng.randf() < 0.25:
				broadleaf(p,h*0.75,Color("ba6a25"),true)
			elif rng.randf() < 0.41:
				mesa(p,h)
			else:
				scrub(p,h*0.15,Color("e4ac43"))
		else:
			if i%4 == 0:
				shards(p,h*0.46)
			elif rng.randf() < 0.32:
				dead_tree(p,h)
			else:
				grave(p,h*0.26)
	# Individual tufts, sparks of colour and small stones break up the ground.
	for i in 445:
		var z := rng.randf_range(-minf(inner-20,320),386)
		var p := Vector3(rng.randf_range(-521,521),0,z)
		if absf(z)<40 or absf(p.x)>(radius+z)*slope-28:
			continue
		var height := rng.randf_range(2.5,7.5)
		var tint: Color = [Color("a3ce55"),Color("ffc265"),Color("ab91cf")][race]
		scrub(p,height,tint)
		if i%4==0:
			taper(p+Vector3.UP*height,2.3,1.7,2,[Color("fff1dd"),Color("ff9329"),MAGIC][race],5)
	return bake()

func courtyard(race: int):
	var tile: Color = TRAIL[race]
	var rim: Color = ROCK[race]
	for d: int in [-1,1]:
		# Pull a broad avenue out of the keep. The road beyond the gates is shared.
		for j in 24:
			var x := d*(65+j*20.5)
			var p := Vector3(x,0.39,0)
			var b := p+Vector3.RIGHT*d*20.5
			var edge := Vector3.BACK*36*d
			quad(p-edge,b-edge,b+edge,p+edge,rim)
			for k in 3:
				var off := Vector3.BACK*d*(-29+k*20)
				var size := Vector3.BACK*d*(20.0 if race==ORC else 19.25)
				var start := p+off+Vector3.UP*0.29
				var stop := start+Vector3.RIGHT*d*(20.5 if race==ORC else 19.8)
				quad(start,stop,stop+size,start+size,vary(tile,0.1))
			if race==ORC:
				for k: int in [-1,1]:
					var track := p+Vector3.BACK*k*14+Vector3.UP*0.65
					var w := Vector3.BACK*d*3.5
					var length := Vector3.RIGHT*d*20.5
					quad(track,track+length,track+length+w,track+w,vary(Color("c47c42")))
			if j%3==0:
				for k: int in [-1,1]:
					boulder(p+Vector3.BACK*k*33,3.1,MAGIC if race==UNDEAD else tile)
		for col in 5:
			for row: int in [-1,1]:
				var p := Vector3(d*(127+83*col),0.28,row*92)
				var foundation: Color = [Color("91ab61"),Color("b57950"),Color("635b7c")][race]
				for i in 12:
					var a := TAU*i/12
					var b := TAU*(i+1)/12
					var u := Vector3(cos(a),0,sin(a))*33
					var v := Vector3(cos(b),0,sin(b))*33
					triangle(p,p+u,p+v,foundation)
					quad(p+u,p+u*1.10,p+v*1.10,p+v,rim)
				for i in 3:
					var o := p-Vector3.BACK*row*(34+i*10)+Vector3.UP*0.65
					var h := Vector3.RIGHT*11*row
					quad(o+h,o-h,o-h-Vector3.BACK*row*8,o+h-Vector3.BACK*row*8,vary(tile))
	# Concentric cut-stone plinth with a contrasting inlaid seal.
	var inlay: Color = [Color("f5d786"),Color("eb9b47"),MAGIC][race]
	for i in 32:
		var a := TAU*i/32
		var b := TAU*(i+1)/32
		var p := Vector3(0,1.15,0)
		var u := Vector3(90*cos(a),0,97*sin(a))
		var v := Vector3(90*cos(b),0,97*sin(b))
		triangle(p,p+u*0.86,p+v*0.86,rim)
		quad(p+u*0.86,p+u*0.91,p+v*0.91,p+v*0.86,inlay)
		quad(p+u*0.91,p+u,p+v,p+v*0.91,vary(tile,0.16))
		quad(p+u,p+u*1.04,p+v*1.04,p+v,rim)
	for d: int in [-1,1]:
		for k in [1,2,3]:
			var p := Vector3(d*(130*k+52)+rng.randf_range(-40,30),0,rng.randf_range(220,255))
			match race:
				HUMAN:
					for j in 8:
						var o := p+Vector3(j*9,0,rng.randf_range(-7,7))
						taper(o,12,9,rng.randf_range(9,17),vary(Color("478841")),6)
						taper(o+Vector3.UP*16,3,2,3,Color("ffecae"),5)
				ORC:
					mesa(p,rng.randf_range(39,66))
					for j in 3:
						scrub(p+Vector3(30+j*11,0,j*6),13,Color("e3a137"))
				UNDEAD:
					for j in 3:
						grave(p+Vector3(j*27,0,rng.randf_range(-8,10)),rng.randf_range(17,36))
					shards(p+Vector3(72,0,12),24)

func outskirts(race: int, radius: float, slope: float):
	# Silhouettes flank the approach. Leave the curved road and gate clear.
	for d: int in [-1,1]:
		for row: int in [-1,1]:
			for i in 6:
				var z := row*rng.randf_range(142 if row<0 else 98,227)
				var x := d*rng.randf_range(618,733)
				if absf(x)+32 > (radius+z)*slope:
					continue
				var p := Vector3(x,0,z)
				var h := rng.randf_range(37,81)
				if race == HUMAN:
					if i%2:
						fir(p,h)
					else:
						broadleaf(p,h*0.76,Color("7bb341"))
				elif race == ORC:
					if i%2:
						mesa(p,h)
					else:
						scrub(p,h*0.31,Color("ffba42"))
						boulder(p+Vector3(9,0,9),h*0.24,ROCK[race])
				else:
					if i%3 == 0:
						dead_tree(p,h*1.15)
					elif i%3 == 1:
						grave(p,h*0.63)
					else:
						shards(p,h*0.73)
	# Broken patches of moss, rusty gravel or spectral fissures.
	for i in 240:
		var p := Vector3(rng.randf_range(-720,720),-0.21,rng.randf_range(-253,357))
		if absf(p.x) > (radius+p.z)*slope-48 or absf(p.z)<42 or (absf(p.x)>540 and p.z<0 and p.z>-112):
			continue
		var shade: Color = [Color("8cb552"),Color("8b432b"),Color("363350")][race]
		var size := rng.randf_range(8,31)
		var dir := Vector3.RIGHT.rotated(Vector3.UP,rng.randf_range(-PI,PI))
		for j in 3:
			dir = dir.rotated(Vector3.UP,rng.randf_range(-0.72,0.72))
			var end := p+dir*size
			var delta := dir.cross(Vector3.UP)*rng.randf_range(2,8)
			quad(p,end,end+delta*0.55,p+delta,vary(SOIL[race].lerp(shade,0.55),0.035))
			p = end+dir
			size *= 0.51
		if i%3==0:
			for j in 3:
				boulder(p+Vector3(j*5,0,j*3),rng.randf_range(2,6),ROCK[race])

func scrub(p: Vector3, h: float, tint: Color):
	for j: int in [-1,0,1]:
		var a := p+Vector3(j*0.28*h,0,j*1.7)
		triangle(a,a+Vector3(j*h*0.5,h,0),a+Vector3(h*0.32,0,0),vary(tint))

func broadleaf(p: Vector3,h: float,tint: Color,flat := false):
	taper(p,h*0.072,h*0.04,h*0.83,BARK,6)
	for j in 4:
		var a := TAU*j/3
		var o := p+Vector3(cos(a)*0.19,0.58,sin(a)*0.19)*h if j<3 else p+Vector3.UP*h*0.79
		var r := h*(0.35 if flat else 0.245)
		var color := vary(tint,0.26)
		taper(o,r*0.75,r,h*0.09,color.darkened(0.24),7)
		taper(o+Vector3.UP*h*0.09,r,r*0.55,h*(0.08 if flat else 0.21),color,7)

func mesa(p: Vector3,h: float):
	var r := h*0.32
	taper(p,r,r*0.81,h*0.47,Color("813d32"),6)
	taper(p+Vector3.UP*h*0.44,r*0.91,r*0.76,h*0.12,Color("e78d4b"),6)
	taper(p+Vector3.UP*h*0.55,r*0.81,r*0.54,h*0.29,Color("ac5135"),6)
	taper(p+Vector3.UP*h*0.81,r*0.62,r*0.52,h*0.09,Color("efab60"),6)
	boulder(p+Vector3.RIGHT*r,r*0.84,Color("9c4e34"))

func shards(p: Vector3,h: float):
	for j: int in [-1,0,1]:
		var o := p+Vector3(j*h*0.18,0,absf(j)*h*0.13)
		var size := h*(1-absf(j)*0.48)
		taper(o,size*0.135,size*0.10,size*0.72,Color("288f90"),5)
		taper(o+Vector3.UP*size*0.72,size*0.12,0.1,size*0.31,MAGIC,5)

func grave(p: Vector3,h: float):
	taper(p,h*0.53,h*0.45,h*0.24,ROCK[UNDEAD],6)
	taper(p,h*0.33,h*0.28,h,Color("827c94"),4)
	taper(p+Vector3.UP*h,h*0.35,0.1,h*0.18,Color("a494ab"),4)
	var o := p+Vector3(0,h*0.62,h*0.3)
	var x := Vector3.RIGHT*h*0.105
	var y := Vector3.UP*h*0.23
	quad(o-y,o+x,o+y,o-x,MAGIC)

func dead_tree(p: Vector3,h: float):
	var bark := Color("382e46")
	taper(p,h*0.098,h*0.028,h*0.72,bark,6)
	for d: int in [-1,1]:
		var start := p+Vector3.UP*h*(0.31 if d<0 else 0.48)
		var end := start+Vector3(d*h*0.23,h*0.16,0)
		var off := Vector3.UP*h*0.045
		quad(start-off,end-off*0.43,end+off*0.43,start+off,bark)
		taper(end-off*0.49,h*0.032,0.15,h*0.27,bark,5)
		triangle(end,end+Vector3(d*h*0.13,h*0.12,0),end+off*1.4,bark)

# Across each arc, blend only the two neighbouring biomes. The width is
# measured in world units, including on the long bends of the last two bases.
func transition(p: Vector3, angle: float, turn: float) -> float:
	var radius := p.length()
	var half_width := clampf(radius*turn*0.36,0.01,215.0)
	var offset := variation.get_noise_2d(p.x*0.55,p.z*0.55)*0.55
	return smoothstep(-1.0,1.0,angle*radius/half_width+offset)

func ground_tint(p: Vector3, layout, races: Array) -> Color:
	var turn: float = layout.turn
	var arc := fposmod(atan2(p.x,p.z),TAU)/turn
	var sector := floori(arc)
	var n: int = layout.order.size()
	var a: int = races[layout.order[sector%n]]
	var b: int = races[layout.order[(sector+1)%n]]
	var weight := transition(p,(arc-sector-0.5)*turn,turn)
	var soil: Color = SOIL[a].lerp(SOIL[b],weight)
	var rock: Color = ROCK[a].lerp(ROCK[b],weight)
	var noise := variation.get_noise_2d(p.x,p.z)
	var tint := soil.lerp(rock,0.22+noise*0.17).lightened(noise*0.085)
	# Only the distant forest beyond the outermost bends fades to meadow.
	var outer := smoothstep(780,1240,p.length()-layout.radius)
	var forest := Color("538458").lightened(variation.get_noise_2d(p.x*0.29,p.z*0.29)*0.065)
	return tint.lerp(forest,outer)

func ground(layout,races: Array):
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const HALF := 100
	const STRIDE := HALF*2+1
	var step := maxf(2500,layout.radius*2.9)/HALF
	for row in range(-HALF,HALF+1):
		for col in range(-HALF,HALF+1):
			var p := Vector3(col*step,0,row*step)
			colors.append(ground_tint(p,layout,races))
			points.append(p+Vector3.DOWN*0.51)
			normals.append(Vector3.UP)
			if row > -HALF and col > -HALF:
				var i := points.size()-1
				indices.append_array(PackedInt32Array([i-STRIDE-1,i-STRIDE,i,i-STRIDE-1,i,i-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0,mat)
	terrain.mesh = mesh

func shore(a: float, r: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))*r*(1+0.045*sin(7*a)+0.026*cos(13*a))

func route(layout,side: int, from_race: int, to_race: int):
	var last := []
	var last_tints := []
	var start_angle: float = layout.turn*layout.order.find(side)
	for i in 101:
		var d: float = layout.length*i/100.0
		var p: Vector3 = layout.lane(side,d)
		var right := p.direction_to(layout.lane(side,d+0.2)).cross(Vector3.UP)
		var angle := wrapf(atan2(p.x,p.z)-start_angle-layout.turn*0.5,-PI,PI)
		var mix := transition(p,angle,layout.turn)
		var road: Color = vary(TRAIL[from_race].lerp(TRAIL[to_race],mix),0.04)
		var rim: Color = ROCK[from_race].lerp(ROCK[to_race],mix)
		var curb := rim.lerp(road,0.54)
		var tints := [rim,curb,road,curb,rim]
		var next := []
		for j in [-38,-32,-25,25,32,38]:
			next.append(p+right*(j+rng.randf_range(-1.7,1.7)))
		if i > 0:
			for j in 5:
				var prev: Color = last_tints[j]
				var tint: Color = tints[j]
				painted_face(last[j],next[j],next[j+1],prev,tint,tint)
				painted_face(last[j],next[j+1],last[j+1],prev,tint,prev)
		if i%3 == 0:
			boulder(p+right*rng.randf_range(-30,30),rng.randf_range(1.2,3.1),road.lightened(0.15))
		last = next
		last_tints = tints
	# Place small groups of both neighbours' props in the transition, staying
	# away from the lane and the two fortified courtyards.
	var arc_length: float = layout.gate_distance-layout.STRAIGHT
	for i in ceili(arc_length/17):
		var d: float = layout.STRAIGHT + rng.randf_range(0.12,0.88)*arc_length
		var p: Vector3 = layout.lane(side,d)
		var normal := p.direction_to(layout.lane(side,d+0.2)).cross(Vector3.UP)
		var outside := i%3 != 0
		p += normal*(rng.randf_range(100,394) if outside else -rng.randf_range(94,182))
		if not outside and (near_wall(layout,side,p) or near_wall(layout,layout.following(side),p)):
			continue
		var angle := wrapf(atan2(p.x,p.z)-start_angle-layout.turn*0.5,-PI,PI)
		var race := to_race if rng.randf() < transition(p,angle,layout.turn) else from_race
		var h := rng.randf_range(28,76)
		boulder(p,h*0.22,ROCK[race])
		var q := p+normal*19
		match race:
			HUMAN:
				broadleaf(q,h,Color("779c3d"))
			ORC:
				if i%2:
					mesa(q,h)
				else:
					scrub(q,h*0.29,Color("ffbe56"))
			UNDEAD:
				if i%2:
					grave(q,h*0.48)
				else:
					shards(q,h*0.6)

func near_wall(layout, side: int, p: Vector3) -> bool:
	var local: Vector3 = layout.bases[side].affine_inverse()*p
	return absf(local.x)<layout.WALL+55 and absf(local.z)<layout.EDGE+57

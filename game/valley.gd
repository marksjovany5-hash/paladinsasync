extends Node3D

# Dimensions shared by the navigation path, construction rows and terrain.
const ROAD_X := 575.0
const ROAD_Z := 270.0
const SPAN := 124.0
const TURN := 54.0
const BEND_START := ROAD_X - TURN
const BEND_END := BEND_START + PI * TURN / 2.0
const HALF_LENGTH := BEND_END + ROAD_Z - TURN
const WATER := -17.0
const GRANITE := Color("afa797")
const BARK := Color("704938")
const MOSS := Color("467864")
const PINE := Color("275f55")
const WOOD := Color("ab7651")
const SAND := Color("bda48b")
var rng := RandomNumberGenerator.new()
var surface := SurfaceTool.new()
var paths := MeshInstance3D.new()

func _ready():
	rng.seed = 3284
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	land()
	for side in [1,-1]:
		road(side,0,HALF_LENGTH - SPAN)
		road(side,HALF_LENGTH + SPAN,2 * HALF_LENGTH)
		bridge(side * ROAD_X)
	river()
	decorate()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic_specular = 0.05
	surface.set_material(material)
	var scenery := MeshInstance3D.new()
	scenery.mesh = surface.commit()
	add_child(scenery)
	paths.material_override = material
	add_child(paths)

# Short footpaths lead to the lane. They do not affect navigation.
func approaches(centers: Array):
	paths.mesh = null
	if centers.is_empty():
		return
	rng.seed = 891
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in centers:
		var dir := signf(signf(p.z)*ROAD_Z-p.z)
		var rim := []
		var border := []
		for i in 12:
			var angle := TAU*i/12
			var dir_out := Vector3(36*cos(angle),0,31*sin(angle))*rng.randf_range(0.94,1.07)
			rim.append(p+dir_out+Vector3.UP*0.5)
			border.append(p+dir_out*1.22+Vector3.UP*0.3)
		for i in 12:
			var soil := Color("aa967d")
			triangle(p+Vector3.UP*0.6,rim[i-1],rim[i],soil)
			var near := meadow(border[i-1].x,border[i-1].z)
			var far := meadow(border[i].x,border[i].z)
			painted_face(rim[i-1],border[i-1],border[i],soil,near,far)
			painted_face(rim[i-1],border[i],rim[i],soil,far,soil)
		var prev := []
		var shades := []
		var start := -9.0 if dir>0 else 5.0
		for i in 8:
			var t := i/7.0
			var x: float = p.x + lerpf(start,0,t)+sin(t*TAU)*2.4
			var z: float = lerpf(p.z+dir*24,signf(p.z)*ROAD_Z,t)
			var next := []
			var palette := []
			for j in 4:
				var edge := j in [0,3]
				var dx := (16.0 if edge else 6.0)*(1 if j>1 else -1) + rng.randf_range(-1,1)
				var point := Vector3(x+dx,0.64 if edge else 0.74,z)
				next.append(point)
				var color := meadow(point.x,z) if edge else SAND.darkened(0.065)
				palette.append(color)
				if i==0 or j==0:
					continue
				if dir > 0:
					painted_face(prev[j-1],prev[j],point,shades[j-1],shades[j],color)
					painted_face(prev[j-1],point,next[j-1],shades[j-1],color,palette[j-1])
				else:
					painted_face(prev[j],prev[j-1],point,shades[j],shades[j-1],color)
					painted_face(point,prev[j-1],next[j-1],color,shades[j-1],palette[j-1])
			prev = next
			shades = palette
	paths.mesh = surface.commit()

func vary(color: Color, spread := 0.12) -> Color:
	var amount := rng.randf_range(-spread, spread)
	return color.lightened(amount * 0.55) if amount > 0 else color.darkened(-amount)

# Bake static scenery as a single mesh with a solid normal per facet.
func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color):
	surface.set_color(tint)
	surface.set_normal((c-a).cross(b-a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color):
	triangle(a,b,c,tint)
	triangle(a,c,d,tint)

func center(x: float) -> float:
	return 22 * sin(x * 0.008) * cos(x * 0.0027)

func bank(x: float) -> float:
	return 65 + sin(x * 0.026) * 8 + cos(x * 0.041) * 4

func altitude(x: float, z: float) -> float:
	var edge := absf(z - center(x)) - bank(x)
	var rise := maxf(smoothstep(621,809,absf(x)), smoothstep(415,656,absf(z))) * smoothstep(0,96,edge)
	var hill := 63 + 24 * sin(0.023*x) + 18 * cos(z * 0.021) + 16 * sin(0.04*z+x*0.052)
	var knoll := smoothstep(98,151,absf(z)) * (1-smoothstep(151,173,absf(z))) * (1-smoothstep(435,525,absf(x)))
	return rise * hill + knoll * (8 + 7 * sin(x * 0.02)) - 37 * (1 - smoothstep(-24,21,edge))

func meadow(x: float,z: float) -> Color:
	var value := 0.48 + sin(x*0.016+z*0.023)*0.16 + sin(z*0.013-x*0.028)*0.14
	value += 0.07*cos(x*0.093+z*0.08) + 0.05*sin(z*0.14)
	return Color("32765b").lerp(Color("63995e"),value)

func painted_face(a: Vector3,b: Vector3,c: Vector3,first: Color,second: Color,third: Color):
	surface.set_normal((c-a).cross(b-a).normalized())
	surface.set_color(first)
	surface.add_vertex(a)
	surface.set_color(second)
	surface.add_vertex(b)
	surface.set_color(third)
	surface.add_vertex(c)

func land():
	var last := []
	var shades := []
	for row in range(-38,39):
		var colors := []
		var current := []
		for col in range(-40,41):
			var x := col * 22.0 + rng.randf_range(-6,6)
			var z := row * 22.0 + rng.randf_range(-6,6)
			var p := Vector3(x,altitude(x,z),z)
			current.append(p)
			var tint := meadow(x,z)
			if p.y < -3:
				tint = Color("baab89")
			elif p.y > 28:
				tint = GRANITE.lerp(MOSS,0.53 + 0.27 * sin(z*0.04 + x*0.06))
			colors.append(vary(tint,0.045))
			var i := current.size()-1
			if last.is_empty() or i < 1:
				continue
			painted_face(last[i-1],last[i],p,shades[i-1],shades[i],colors[i])
			painted_face(last[i-1],p,current[i-1],shades[i-1],colors[i],colors[i-1])
		last = current
		shades = colors

# Distance from the blue keep to the red keep, mirrored for the return route.
static func lane(distance: float) -> Vector3:
	var north := distance > HALF_LENGTH
	var d := minf(distance, HALF_LENGTH * 2 - distance)
	var point := Vector3(d,0,ROAD_Z)
	if d >= BEND_END:
		point = Vector3(ROAD_X,0,HALF_LENGTH-d)
	elif d > BEND_START:
		var angle := (d - BEND_START) / TURN
		point = Vector3(BEND_START+TURN*sin(angle),0,ROAD_Z-TURN+TURN*cos(angle))
	if north:
		point.z = -point.z
	return point

func road(side: int, start: float, end: float):
	var steps := ceili((end-start)/9)
	var last := []
	var shades := []
	for i in steps+1:
		var d := lerpf(start,end,float(i)/steps)
		var tangent := (lane(d+0.1)-lane(d-0.1)).normalized() * side
		var sideways := tangent.cross(Vector3.UP)
		var drift := 4*sin(d*0.029) + 3*sin(d*0.012)
		var p := lane(d) * side + Vector3.UP * 0.8 + sideways*drift
		var next := []
		var colors := []
		var width := 28 + sin(d*0.052)*1.7 + rng.randf_range(-2.5,2.5)
		var offsets := [-width-8,-width,-width+6,-8,9,width-6,width,width+8]
		for j in offsets.size():
			var v: Vector3 = p + sideways * offsets[j]
			var paint := SAND
			var border := mini(j,7-j)
			if border == 0:
				paint = meadow(v.x,v.z)
				v.y -= 0.92
			elif border == 1:
				paint = meadow(v.x,v.z).lerp(SAND,rng.randf_range(0.28,0.65))
			elif border == 2:
				paint = SAND.darkened(0.045)
			colors.append(vary(paint,0.049))
			next.append(v)
			if j == 0 or i == 0:
				continue
			painted_face(last[j-1],next[j-1],v,shades[j-1],colors[j-1],colors[j])
			painted_face(last[j-1],v,last[j],shades[j-1],colors[j],shades[j])
		last = next
		shades = colors
		if rng.randf() < 0.29:
			var stone := p + sideways * rng.randf_range(-33,33)
			boulder(stone,rng.randf_range(1.2,3.9),Color("cbb59c"))

func river():
	var last := []
	for i in range(-55,56):
		var x := i*16.0
		var current := []
		for j in range(-6,7):
			var z := center(x) + bank(x) * j / 5.0
			var p := Vector3(x, WATER + rng.randf_range(-0.22,0.22), z)
			current.append(p)
			if j == -6 or last.is_empty():
				continue
			var tint := Color("438fa1").lerp(Color("8ad9cb"),pow(absf(j-0.5)/6,1.5))
			quad(last[j+5],current[j+5],p,last[j+6],vary(tint,0.037))
		last = current
		for sign_z in [-1,1]:
			if absf(absf(x)-ROAD_X) < 44:
				continue
			var z: float = center(x) + (bank(x)+rng.randf_range(-12,13))*sign_z
			if rng.randf() < 0.38:
				boulder(Vector3(x, maxf(WATER-5,altitude(x,z)),z),rng.randf_range(5,20),GRANITE)
			var ripple := Vector3(x,WATER+1.4,center(x)+sign_z*rng.randf_range(3,bank(x)))
			triangle(ripple,ripple+Vector3(rng.randf_range(13,55),0,1),ripple+Vector3(4,0,2.5),Color("ade5df"))
	for i in 54:
		var offset := rng.randf_range(-48,48)
		var x := rng.randf_range(-890,800)
		var length := rng.randf_range(22,125)
		var edge := rng.randf_range(0.8,3.3)
		for j in 7:
			var a := x+length*j/7.0
			var b := x+length*(j+1)/7.0
			var pa := Vector3(a,WATER+0.6,center(a)+offset)
			var pb := Vector3(b,WATER+0.6,center(b)+offset)
			quad(pa,pb,pb+Vector3.BACK*edge*sin((j+1)*PI/7),pa+Vector3.BACK*edge*sin(j*PI/7),Color("86cbd1"))

static func deck_height(z: float) -> float:
	return 2 + 17 * maxf(0,1-pow(z/SPAN,2))

func bridge(x: float):
	for i in range(-9,10):
		var z := i * 13.0
		box(Vector3(x,deck_height(z)-4,z),Vector3(rng.randf_range(79,85),8,12.7),vary(WOOD))
	for side in [-1,1]:
		var rail_x: float = x + side * 37
		for i in range(-2,3):
			var z := i * 54.0
			var y := deck_height(z)
			box(Vector3(rail_x,y-20,z),Vector3(10,84,11),BARK)
			box(Vector3(rail_x,y+21,z),Vector3(13,5,14),Color("524637"))
			if absi(i) == 2:
				taper(Vector3(rail_x,y+23,z),7,1,13,Color("ffb936"),6)
			if i < 2:
				box(Vector3(rail_x,deck_height(z+27)+11,z+27),Vector3(6,9,55),WOOD)

func box(pos: Vector3, size: Vector3, color: Color):
	var a := pos - size / 2
	var x := Vector3.RIGHT * size.x
	var y := Vector3.UP * size.y
	var z := Vector3.BACK * size.z
	quad(a+y,a+y+x,a+y+x+z,a+y+z,color)
	quad(a+z,a+z+y,a+z+y+x,a+z+x,color)
	quad(a+x,a+x+y,a+y,a,color)
	quad(a,a+y,a+y+z,a+z,color)
	quad(a+x+z,a+x+z+y,a+x+y,a+x,color)

func taper(base: Vector3, radius: float, top: float, height: float, tint: Color, sides: int):
	var phase := rng.randf()*TAU
	var high := base+Vector3.UP*height
	for i in sides:
		var a := phase + TAU*i/sides
		var b := phase + TAU*(i+1)/sides
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		quad(base+u*radius,base+v*radius,high+v*top,high+u*top,vary(tint))
		triangle(high,high+u*top,high+v*top,tint)

func boulder(base: Vector3, radius: float, color: Color):
	var shade := vary(color,0.24)
	var peak := base + Vector3(0.21, rng.randf_range(0.55,1.05),-0.2) * radius
	var rim := []
	for i in 7:
		var angle := i * TAU / 7
		rim.append(Vector3(cos(angle),rng.randf_range(0.25,0.45),sin(angle)*0.85)*radius)
	for i in rim.size():
		var a: Vector3 = rim[i-1]
		var b: Vector3 = rim[i]
		triangle(base+a,base+b,peak,vary(shade))
		quad(base+a-Vector3.UP*radius,base+b-Vector3.UP*radius,base+b,base+a,shade.darkened(0.22))

func tree(p: Vector3, h: float):
	var tint := vary(PINE.lerp(Color("719649"),rng.randf()),0.16)
	taper(p-Vector3.UP*4,h*0.045,h*0.032,h*0.55,BARK,6)
	if rng.randf() < 0.76:
		var r := h*rng.randf_range(0.118,0.185)
		taper(p+Vector3.UP*h*0.21,r*0.68,r,h*0.23,tint.darkened(0.08),7)
		taper(p+Vector3.UP*h*0.43,r,0.6,h*0.63,tint,7)
	else:
		fir(p,h*0.84)

func fir(p: Vector3, h: float):
	taper(p-Vector3.UP*5,h*0.09,h*0.045,h*0.56,BARK,6)
	if rng.randf() < 0.66:
		var tint := vary(PINE,0.26)
		for i in 3:
			var start := p+Vector3.UP*h*(0.18+i*0.21)
			taper(start,h*(0.33-i*0.056),0.5,h*0.47,tint.lightened(i*0.075),8)
	else:
		var tint := vary(Color("578e57"),0.36)
		for i in 4:
			var cluster := Vector3(cos(i*2)*0.22,0.48+i*0.071,sin(i*2)*0.22)
			boulder(p+cluster*h,h*0.31,tint)

func decorate():
	for i in 530:
		var x := rng.randf_range(-870,870)
		var z := rng.randf_range(-755,765)
		if absf(x) < 660 and absf(z) < (545 if z > 0 else 412):
			continue
		if absf(z-center(x)) < bank(x)+30:
			continue
		var p := Vector3(x,altitude(x,z)-4,z)
		if rng.randf() < 0.28:
			boulder(p,rng.randf_range(21,54),GRANITE)
		else:
			tree(p,rng.randf_range(60,126))
	for i in 23:
		var x := rng.randf_range(-490,490)
		var z := (1 if i%2 else -1)*rng.randf_range(106,136)
		var p := Vector3(x,altitude(x,z),z)
		if i % 4 == 0:
			tree(p,rng.randf_range(36,53))
		else:
			boulder(p,rng.randf_range(9,26),GRANITE)
	for sign_z in [-1,1]:
		for x in [-421,-148,114,362]:
			var spot: float = x+sign_z*41
			var depth: float = sign_z*111
			for j in 3:
				var tx: float = spot + j*13
				var tz := depth + rng.randf_range(-11,12)
				tree(Vector3(tx,altitude(tx,tz)-1,tz),rng.randf_range(32,63))
		for x in [-480,-306,194,403]:
			var z: float = sign_z * rng.randf_range(431,462)
			for j in 4:
				var post := Vector3(x+j*22,altitude(x+j*22,z)+8,z)
				box(post,Vector3(5,22,5),BARK)
				if j < 3:
					box(post+Vector3(11,3,0),Vector3(22,5,4),WOOD)
			for j in 3:
				var tx: float = x + rng.randf_range(-34,16)
				var tz: float = z + (80 if sign_z > 0 else 0)
				tree(Vector3(tx,altitude(tx,tz),tz),rng.randf_range(50,104))
	for i in 940:
		var x := rng.randf_range(-700,700)
		var z := rng.randf_range(-490,490)
		if absf(z-center(x)) < bank(x)+15 or absf(absf(x)-ROAD_X)<36:
			continue
		if absf(absf(z)-ROAD_Z)<33 or absf(absf(z)-ROAD_Z)>48 and absf(absf(z)-ROAD_Z)<128 and absf(x)<500:
			continue
		var p := Vector3(x,altitude(x,z)-1,z)
		var tint := vary(Color("8dc16c"),0.18)
		for j in 3:
			var a := p + Vector3(j*3,0,j-1)
			triangle(a,a+Vector3(1+j*2,rng.randf_range(5,12),0),a+Vector3(3,0,0),tint)
		if i%5 == 0 and absf(z) > 100:
			for k in 4:
				var flower := p + Vector3(rng.randf_range(-6,8),rng.randf_range(4,8),rng.randf_range(-6,7))
				taper(flower,1.9,1.7,1.8,Color("ffdd69") if k%2 else Color("fffcda"),5)

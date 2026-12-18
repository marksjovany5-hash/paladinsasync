extends RefCounted

# Mesh dimensions use the same scale as the orthographic camera.
const STONE := Color("d9c6ac")
const SLATE := Color("576070")
const WOOD := Color("975e3c")
const DARK := Color("402f34")
const BRASS := Color("e7af58")
const LIGHT := Color("ffb441")
const IVORY := Color("e4d2ad")
const BANNERS := [Color("308ac1"), Color("c65438"),Color("a469e0"),Color("e6a031"),Color("30baa4"),Color("e05e94"),Color("95b440"),Color("7174dd")]
const WHEAT := Color("ebb452")
const TILE := Color("31576b")
const PLASTER := Color("f1deb5")
const TIMBER := Color("674335")
var meshes := {}
var paint := StandardMaterial3D.new()
var catalog := {}
var ink := StandardMaterial3D.new()

func _init():
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("34303b")
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic_specular = 0.14

# Combine rigid parts once per design, keeping the moving joints separate.
func combine(root: Node3D, pivot := Vector3.ZERO) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for piece in root.get_children():
		var data: Array = piece.mesh.get_mesh_arrays()
		var offset := points.size()
		var basis: Basis = piece.basis.inverse().transposed()
		for point in data[Mesh.ARRAY_VERTEX]:
			points.append(piece.transform * point - pivot)
			colors.append(piece.mesh.material.albedo_color)
		for normal in data[Mesh.ARRAY_NORMAL]:
			normals.append((basis * normal).normalized())
		for index in data[Mesh.ARRAY_INDEX]:
			indices.append(offset+index)
	root.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,paint)
	return mesh


func landmark(key: String, side: int, level := 1) -> MeshInstance3D:
	var build := keep.bind(side,level) if key == "keep" else structure.bind(key,side)
	return cached_model([key,side,level],build)

func cached_model(tag: Array, build: Callable) -> MeshInstance3D:
	if not catalog.has(tag):
		var solid := combine(build.call())
		var border := solid.create_outline(1.42)
		catalog[tag] = [solid,border]
	var node := MeshInstance3D.new()
	node.mesh = catalog[tag][0]
	var outline := MeshInstance3D.new()
	outline.mesh = catalog[tag][1]
	outline.material_override = ink
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(outline)
	return node

func part(root: Node3D, pos: Vector3, size: Vector3, color: Color, sides := 0, tip := 1.0) -> MeshInstance3D:
	var key := [color, sides, tip]
	if not meshes.has(key):
		var mesh: PrimitiveMesh
		if sides == 0:
			mesh = BoxMesh.new()
		else:
			mesh = CylinderMesh.new()
			mesh.radial_segments = sides
			mesh.rings = 0
			mesh.height = 1
			mesh.bottom_radius = 0.5
			mesh.top_radius = 0.5 * tip
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic_specular = 0.08
		if color == LIGHT:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = mat
		meshes[key] = mesh
	var node := MeshInstance3D.new()
	node.mesh = meshes[key]
	root.add_child(node)
	node.position = pos
	node.scale = size
	return node

func block(root, x, y, z, w, h, d, color):
	return part(root, Vector3(x, y, z), Vector3(w, h, d), color)

func round_part(root, x, y, z, w, h, color, tip := 1.0, sides := 8):
	return part(root, Vector3(x, y, z), Vector3(w, h, w), color, sides, tip)

func spire(root, x, y, z, w, color):
	round_part(root, x, y, z, w, 4, SLATE)
	for i in 3:
		var width: float = w * (1.0 - i * 0.27)
		round_part(root, x, y + w * i * 0.29, z, width, 2, BRASS if i == 0 else SLATE)
		round_part(root, x, y + w * (i * 0.29 + 0.155), z, width, w * 0.31, color, 0.63 if i < 2 else 0.03)
	round_part(root, x, y + w * 0.91, z, 4, 10, BRASS, 0.0)

# A pitched roof with uneven eaves, exposed rafters and a capped ridge.
func roof(n: Node3D, y: float, w: float, depth: float, color: Color, cx := 0.0, cz := 0.0):
	var length := w * 0.59
	var z_step := depth / 7
	for s in [-1,1]:
		var x: float = cx+s*w*0.25
		block(n,x,y-3,cz,length,4,depth,TIMBER).rotation.z = -s*0.5
		for j in 7:
			var z := cz+(j-3)*z_step
			var variation := sin(j*13.2+s*7.1)
			var tint := color.lightened(variation*0.055) if variation > 0 else color.darkened(-variation*0.067)
			block(n,x,y, z,length+variation*2.2,5,z_step-0.22,tint).rotation.z = -s*0.5
			if j % 3 == 1:
				block(n,x+s*length*0.44,y-length*0.19+2,z,5,1.5,1.5,WOOD).rotation.z = -s*0.5
		for face in [-1,1]:
			block(n,x,y-2,cz+face*depth*0.5,length+1,3.5,3,WOOD).rotation.z = -s*0.5
	block(n,cx,y+w*0.137,cz,6,4,depth+6,TIMBER)
	for z in [-0.35,0.35]:
		block(n,cx,y+w*0.14,cz+depth*z,7,5,3,BRASS)

func keep(side: int, level := 1) -> Node3D:
	var n := Node3D.new()
	var cloth: Color = BANNERS[side]
	var tiles := TILE if side == 0 else cloth.darkened(0.32)
	block(n,0,3,0,151,7,104,SLATE)
	block(n,0,19,0,141,28,94,STONE)
	block(n,0,32,0,143,6,96,IVORY)
	for s in [-1,1]:
		for i in 4:
			block(n,s*(28+i*12),39,42,8,11,11,STONE)
		for z in [-38,-14,10,34]:
			block(n,s*70,20,z,9,36,11,IVORY)
		block(n,s*31,21,49,12,26,3,cloth)
		block(n,s*31,22,51,6,6,2,BRASS).rotation.z = PI/4
		for z in [-30,30]:
			round_part(n,s*59,22,z,32,43,STONE,0.88)
			round_part(n,s*59,39,z,32,6,SLATE)
			round_part(n,s*59,46,z,35,10,IVORY)
			for i in 6:
				var a := i*TAU/6
				block(n,s*59+14*cos(a),53,z+14*sin(a),8,9,7,STONE).rotation.y = -a
			if level >= 3 or z < 0:
				spire(n,s*59,51,z,36,tiles)
			block(n,s*59,29,z+14,5,10,2,DARK)
		block(n,s*40,72,-6,2,80,2,TIMBER)
		block(n,s*40+13,104,-6,27,14,2,cloth)
		block(n,s*40+31,101,-6,11,10,2,cloth).rotation.z = -0.25
		round_part(n,s*40,114,-6,5,9,BRASS,0.05)
	block(n,0,52,-9,78,48,62,PLASTER)
	for x in [-37,-18,0,18,37]:
		block(n,x,55,23,4,45,5,TIMBER)
	for x in [-27,-9,9,27]:
		block(n,x,59,24,9,15,3,DARK)
		block(n,x,60,26,5,10,2,LIGHT)
	for y in [44,70]:
		block(n,0,y,-9,85,6,68,WOOD)
	roof(n,86,98,77,tiles,0,-9)
	block(n,0,22,45,40,42,13,TIMBER)
	block(n,0,19,53,31,38,4,DARK)
	for x in range(-12,14,6):
		block(n,x,17,56,4,32,3,WOOD)
	for y in [8,26]:
		block(n,0,y,58,32,3,2,BRASS)
	for i in 3:
		block(n,0,6-i*2,62+i*6,45,4,7,STONE)
	for s in [-1,1]:
		block(n,s*21,23,53,6,43,8,STONE)
		block(n,s*23,37,59,5,9,6,LIGHT)
	roof(n,46,53,22,tiles,0,45)
	# Gold crown on the front gable.
	block(n,0,89,33,28,9,5,BRASS)
	for i in [-1,0,1]:
		block(n,i*11,97,33,6,14 if i == 0 else 10,5,BRASS).rotation.z = -i*0.3
	block(n,0,91,36,6,6,2,cloth).rotation.z = PI/4
	for i in level-1:
		block(n,(i-(level-2)*0.5)*8,68,28,5,5,4,BRASS).rotation.z = PI/4
	if level >= 5:
		round_part(n,0,106,-24,23,31,STONE)
		spire(n,0,118,-24,31,tiles)
	return n

func tower(n: Node3D, key: String, cloth: Color):
	if key == "brazier":
		round_part(n,0,5,0,55,10,SLATE)
		round_part(n,0,27,0,42,38,TIMBER,0.72)
		for i in 6:
			var a := i*TAU/6
			round_part(n,18*cos(a),33,18*sin(a),8,60,IVORY,0.05)
		block(n,0,29,20,14,25,3,cloth)
		round_part(n,0,45,0,40,8,BRASS)
		round_part(n,0,54,0,34,13,DARK,1.65)
		round_part(n,0,61,0,58,5,BRASS)
		round_part(n,0,67,0,44,12,Color("e13e14"),0.67)
		for i in 5:
			var a := i*TAU/5
			round_part(n,12*cos(a),75,12*sin(a),19,26+i*2,Color("fa681c"),0.04,5).rotation.z = cos(a)*0.34
		round_part(n,0,84,0,22,43,LIGHT,0.05,5)
		return
	if key in ["watch","totem","ballista","repeater"]:
		for x in [-1,1]:
			for z in [-1,1]:
				block(n,x*18,25,z*16,7,53,7,WOOD).rotation = Vector3(-z*0.13,0,x*0.13)
				block(n,x*19,16,z*17,8,5,8,IVORY)
				block(n,x*15,43,z*14,9,6,9,IVORY)
			block(n,x*18,29,0,4,6,39,TIMBER).rotation.x = 0.57*x
			block(n,0,27,x*16,40,5,4,TIMBER).rotation.z = 0.55*x
		for i in 6:
			block(n,0,49,(i-2.5)*8,52,5,7.8,WOOD if i%2 else Color("b07950"))
		block(n,0,39,19,14,17,3,cloth)
		block(n,0,39,21,6,6,2,BRASS).rotation.z = PI/4
		if key == "repeater":
			round_part(n,0,56,0,39,10,SLATE)
			for s in [-1,1]:
				block(n,s*19,68,0,7,24,20,BRASS)
				block(n,0,72,s*6,49,5,6,WOOD)
			for i in [-1,0,1]:
				block(n,i*12,72,2,9,9,45,TILE)
				block(n,i*12,78,4,3,3,50,IVORY)
				round_part(n,i*12,78,30,8,12,BRASS,0,4).rotation.x = PI/2
		elif key == "ballista":
			block(n,0,57,0,17,12,17,SLATE)
			block(n,0,67,0,10,8,54,WOOD)
			block(n,0,73,0,3,3,64,IVORY)
			for s in [-1,1]:
				block(n,s*16,69,7,36,6,6,WOOD).rotation.y = s*0.47
				block(n,s*15,70,-11,38,1.7,1.7,IVORY).rotation.y = -s*0.63
				block(n,s*29,69,0,6,8,7,SLATE)
			round_part(n,0,73,32,9,13,SLATE,0,4).rotation.x = PI/2
		else:
			for s in [-1,1]:
				for j in [-1,1]:
					block(n,s*18,61,j*15,5,22,5,TIMBER)
				block(n,0,55,s*21,50,7,5,WOOD)
				if key == "totem":
					round_part(n,s*23,75,18,8,26,IVORY,0.02).rotation.z = -s*0.41
			roof(n,75,61,52,WHEAT if key == "watch" else Color("b26638"))
			if key == "totem":
				block(n,0,52,26,15,14,4,IVORY)
				for s in [-1,1]:
					block(n,s*4,53,29,5,4,2,DARK)
		return
	round_part(n,0,3,0,56,7,SLATE)
	round_part(n,0,27,0,48,48,STONE,0.72)
	for s in [-1,1]:
		block(n,s*16,25,13,7,45,7,WOOD).rotation.z = s*0.13
	for y in [10,40]:
		round_part(n,0,y,0,48,5,SLATE)
	block(n,0,25,21,13,24,3,cloth)
	round_part(n,0,48,0,54,12,IVORY)
	if key == "volcano":
		round_part(n,0,65,0,57,27,DARK,0.65)
		round_part(n,0,79,0,36,6,Color("ff5824"))
		for i in 6:
			var a := i*TAU/6
			block(n,19*cos(a),67,19*sin(a),6,24,6,Color("dd4820")).rotation = Vector3(0,-a,0.32)
			round_part(n,11*cos(a),88,11*sin(a),12,19+i*2,LIGHT,0,5)
	elif key == "crystal":
		round_part(n,0,56,0,53,6,BRASS)
		for j in [-1,0,1]:
			var h := 31 if j == 0 else 19
			round_part(n,j*15,57+h*0.5,0,16,h,Color("35d7b5"),1,5)
			round_part(n,j*15,64+h,0,16,14,Color("aefff1"),0,5)
	elif key == "scatter":
		round_part(n,0,58,0,46,9,WOOD)
		for j in [-1,0,1]:
			round_part(n,j*14,70,7,13,43,SLATE).rotation.x = 1.3
			round_part(n,j*14,76,27,14,6,BRASS).rotation.x = 1.3
			round_part(n,j*14,77,30,9,2,DARK).rotation.x = 1.3
	elif key == "kiln":
		round_part(n,0,63,0,43,22,TIMBER,0.9)
		for j in [-1,1]:
			round_part(n,j*12,80,0,19,33,SLATE)
			round_part(n,j*12,95,0,22,6,BRASS)
			round_part(n,j*12,98,0,15,3,Color("ff6824"))
		for j in [-1,0,1]:
			block(n,j*8,63,19,5,14,4,LIGHT)
	elif key == "cannon":
		for s in [-1,1]:
			block(n,s*13,62,0,6,18,28,WOOD)
		round_part(n,0,71,9,21,46,SLATE).rotation.x = 1.24
		round_part(n,0,78,30,25,6,BRASS).rotation.x = 1.24
		round_part(n,0,79,34,16,3,DARK).rotation.x = 1.24
	else:
		var gem := Color("65eeff") if key == "storm" else Color("d881ff")
		round_part(n,0,57,0,40,8,BRASS)
		for s in [-1,1]:
			round_part(n,s*17,73,0,10,33,WOOD if key == "storm" else TILE,0.2).rotation.z = -0.18*s
		round_part(n,0,72,0,5,22,gem,5,5)
		round_part(n,0,91,0,25,17,gem,0,5)

func upgrade_symbol(n: Node3D, key: String, cloth: Color):
	if key == "steel":
		for j in 6:
			var w := 25+j*7 if j < 4 else 53
			block(n,0,13+j*10,0,w+7,12,10,SLATE)
			block(n,0,13+j*10,4,w,11,6,cloth)
		block(n,0,40,9,7,56,5,BRASS)
		block(n,0,48,9,54,7,5,BRASS)
		round_part(n,0,46,13,17,7,IVORY,0.6,6).rotation.x = PI/2
		for s in [-1,1]:
			for y in [34,60]:
				round_part(n,s*18,y,10,5,4,BRASS).rotation.x = PI/2
	else:
		for i in (3 if key == "haste" else 1):
			var x := (i-1)*17 if key == "haste" else 0
			var h := 38.0 - absi(i-1)*9 if key == "haste" else 36.0
			var wood := WOOD if key == "haste" else TIMBER
			block(n,x,h,0,4,62,4,wood)
			round_part(n,x,h+34,0,15,24,IVORY,0,5)
			round_part(n,x,h+23,0,7,6,BRASS)
			for s in [-1,1]:
				block(n,x+s*4,h-20,0,7,17,3,cloth).rotation.z = -s*0.4
			if key == "fire":
				for j in range(-2,3):
					round_part(n,j*6,h+22,1,15,39-absi(j)*6,Color("e35525"),0.03,5).rotation.z = j*0.3
				round_part(n,0,58,9,20,34,LIGHT,0,5)
		for child in n.get_children():
			child.position = (child.position-Vector3.UP*38).rotated(Vector3.BACK,-0.61)+Vector3.UP*38
			child.rotate_z(-0.61)

func skull(n: Node3D, y: float, z: float):
	block(n,0,y,z,24,18,15,IVORY)
	block(n,0,y-10,z+1,15,6,11,STONE)
	for s in [-1,1]:
		block(n,s*6,y,z+8,8,8,3,DARK).rotation.z = s*0.24
		block(n,s*6,y,z+10,4,3,2,Color("70ffc5"))
		block(n,s*3,y-10,z+7,2,5,2,DARK)

func necropolis(n: Node3D, key: String, cloth: Color):
	var purple := Color("70418a")
	var soul := Color("6dffc7")
	round_part(n,0,4,0,62,9,SLATE,1,8)
	if key in ["grave","shroud","lich"]:
		round_part(n,0,30,0,47,45,Color("483958"),0.75,6)
		for i in 6:
			var a := i*TAU/6
			round_part(n,22*cos(a),36,22*sin(a),8,64,STONE,0.25,5)
		round_part(n,0,54,0,42,6,cloth)
		round_part(n,0,59,0,46,5,BRASS)
		if key == "shroud":
			round_part(n,0,77,0,27,42,purple,0.1,4)
			block(n,0,72,12,6,24,4,soul)
		else:
			skull(n,73,5)
			for s in [-1,1]:
				round_part(n,s*15,75,0,11,32,IVORY,0,5).rotation.z = -s*0.5
			if key == "lich":
				for j in [-1,0,1]:
					round_part(n,j*8,88,6,8,22,BRASS,0,5)
		return
	block(n,0,22,0,52,34,44,SLATE)
	roof(n,49,61,54,purple if key != "ghouls" else Color("486f60"))
	block(n,0,17,23,21,29,6,DARK)
	for j in range(-2,3):
		block(n,4*j,17,27,2,26,3,soul if j==0 else TIMBER)
	for s in [-1,1]:
		block(n,s*22,24,21,8,42,8,STONE)
		block(n,s*22,30,26,7,15,3,cloth)
		round_part(n,s*22,48,21,10,15,soul,0,5)
		if key in ["wights","reaper"]:
			round_part(n,s*21,61,-4,11,45,IVORY,0).rotation.z = -s*0.44
	if key == "ghouls":
		for i in [-1,0,1]:
			block(n,i*8,50,24,6,23,4,IVORY).rotation.z = 0.4
	else:
		skull(n,49,23)
	if key == "reaper":
		block(n,0,74,0,9,26,5,BRASS)
		block(n,0,78,0,34,6,6,BRASS)

func repair_symbol(n: Node3D):
	for i in range(-3,4):
		block(n,i*8,27,0,7.6,52,12,WOOD if i%2 else TIMBER)
	for h in [10,43]:
		block(n,0,h,7,59,6,4,BRASS)
	for s in [-1,1]:
		block(n,35*s,29,0,15,58,25,STONE)
		block(n,35*s,58,0,19,7,29,SLATE)
		for x in [-5,5]:
			block(n,35*s+x,65,0,7,9,20,IVORY)
	block(n,0,55,0,60,8,20,IVORY)
	# Gold-edged carpenter's hammer in front of the doors.
	block(n,-1,32,25,8,68,8,WOOD).rotation.z = -0.65
	block(n,14,52,25,44,17,17,SLATE).rotation.z = -0.65
	for s in [-1,1]:
		block(n,14+s*15,52-s*11,25,7,20,20,BRASS).rotation.z = -0.65
	block(n,-16,13,25,11,9,11,BRASS).rotation.z = -0.65

func structure(key: String, side: int) -> Node3D:
	var n := Node3D.new()
	var cloth: Color = BANNERS[side]
	if key == "repair":
		repair_symbol(n)
		return n
	if key in ["grave","shroud","lich","bones","ghouls","wights","reaper"]:
		necropolis(n,key,cloth)
		return n
	if key in ["fire","steel","haste"]:
		upgrade_symbol(n,key,cloth)
		return n
	if key in ["watch","totem","ballista","arcane","storm","cannon","repeater","brazier","volcano","scatter","kiln","crystal"]:
		tower(n,key,cloth)
		return n
	var orc := key in ["axes","band","foundry","berserk","brute","breakers","giants","looters"]
	var smith := key in ["forge","foundry"]
	var grand := key in ["champion","knights","brute","guards","giants"]
	var shingles := Color("ad6543") if orc else WHEAT
	if grand or smith:
		shingles = Color("855039") if orc else TILE
	if key == "looters":
		shingles = Color("723947")
		block(n,0,64,5,32,18,21,TIMBER)
		block(n,0,74,5,33,6,22,WOOD)
		for s in [-1,1]:
			block(n,s*10,66,5,4,22,23,BRASS)
		block(n,0,68,17,7,9,3,LIGHT)
	elif key == "mercs":
		shingles = Color("894229")
		for s in [-1,1]:
			block(n,0,66,12,6,43,5,IVORY).rotation.z = s*0.82
			block(n,s*10,56,12,17,5,7,BRASS).rotation.z = s*0.82
	elif key == "recruits":
		shingles = Color("8ba051")
		round_part(n,0,59,21,25,6,TIMBER).rotation.x = PI/2
		round_part(n,0,59,25,18,4,IVORY).rotation.x = PI/2
		round_part(n,0,59,28,9,3,Color("bf4836")).rotation.x = PI/2
	elif key == "guards":
		shingles = Color("3b6293")
		block(n,0,58,23,26,29,6,BRASS)
		block(n,0,59,27,20,22,4,cloth)
		block(n,0,59,30,9,9,2,IVORY).rotation.z = PI/4
	elif key == "giants":
		shingles = Color("534966")
		for s in [-1,1]:
			round_part(n,s*16,60,17,18,45,IVORY,0.05).rotation.z = -s*0.4
		block(n,0,60,22,23,18,12,SLATE)
		block(n,0,60,29,10,10,3,LIGHT).rotation.z = PI/4
	elif key == "runners":
		shingles = Color("358679")
		for s in [-1,1]:
			for j in 3:
				block(n,s*(13+4*j),56-j*3,0,6,18,5,IVORY).rotation.z = -s*0.9
	elif key == "breakers":
		shingles = Color("9c3824")
		for s in [-1,1]:
			round_part(n,s*17,56,-4,13,38,IVORY,0).rotation.z = -s*0.52
			block(n,0,66,15,6,27,5,WOOD).rotation.z = s*0.77
			block(n,s*10,75,15,13,10,9,SLATE).rotation.z = s*0.77
	elif key == "champion":
		shingles = Color("416c86")
		for j in [-1,0,1]:
			block(n,j*6,65,18,5,13 if j == 0 else 9,5,BRASS).rotation.z = -j*0.23
		block(n,0,60,18,18,6,5,BRASS)
	elif key == "pikes":
		for j in [0,1,2]:
			block(n,30,31,5+j*7,2,59,2,WOOD)
			round_part(n,30,63,5+j*7,6,13,IVORY,0)
	elif key == "berserk":
		shingles = Color("943d32")
	elif key == "band":
		shingles = Color("bb8455")
	block(n,0,3,0,62,7,54,STONE)
	block(n,0,19,0,49,31,42,WOOD if orc else PLASTER)
	for s in [-1,1]:
		for j in [-1,1]:
			block(n,s*23,20,j*20,6,36,6,TIMBER)
		block(n,s*13,22,22,4,31,3,TIMBER)
		block(n,s*25,20,0,4,14,13,DARK)
		block(n,s*27,21,0,2,9,8,LIGHT)
		block(n,s*28,21,0,2,10,2,TIMBER)
		if orc:
			round_part(n,s*27,23,25,7,37,IVORY,0.05).rotation.z = -s*0.4
	block(n,0,35,0,53,5,48,TIMBER)
	block(n,0,15,22,19,24,6,DARK)
	block(n,0,15,25,14,20,3,WOOD)
	block(n,0,11,27,15,3,2,BRASS)
	roof(n,46,66,56,shingles)
	block(n,0,29,29,27,4,15,cloth).rotation.x = 0.3
	if smith or key in ["swords","pikes","berserk"]:
		block(n,17,52,-11,13,35,13,SLATE)
		block(n,17,67,-11,17,6,17,WOOD)
		block(n,17,70,-11,10,2,10,DARK)
	if smith:
		block(n,0,16,28,12,11,3,LIGHT)
		block(n,-21,12,25,10,9,11,WOOD)
		block(n,-21,18,25,16,6,10,SLATE)
		if orc:
			round_part(n,-17,53,-10,13,32,SLATE)
	else:
		block(n,0,40,26,14,15,3,cloth)
		for s in [-1,1]:
			block(n,0,42,29,3,17,2,IVORY).rotation.z = s*0.76
		if key in ["band","pikes","berserk"] or grand:
			block(n,-18,54,-5,3,47,3,TIMBER)
			block(n,-8,71,-5,20,13,2,cloth)
		if grand:
			round_part(n,22,27,-16,24,53,STONE)
			spire(n,22,51,-16,30,shingles)
	if not smith:
		round_part(n,-21,9,26,12,15,WOOD)
		round_part(n,-21,12,26,13,3,SLATE)
	if key in ["pikes","swords","knights","band"]:
		for j in 2:
			block(n,30,7,13+j*10,12,11,10,WHEAT)
			block(n,30,8,13+j*10,13,12,2,TIMBER)
	elif key in ["axes","brute","berserk"]:
		for i in 3:
			var log_piece = round_part(n,31,6+i*5,3,6,27,WOOD)
			log_piece.rotation.x = PI*0.5
			round_part(n,31,6+i*5,17,5,1,IVORY).rotation.x = PI*0.5
	return n


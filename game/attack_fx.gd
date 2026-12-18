extends Node3D

# Shared, unlit low-poly meshes. Each shot owns its tween and all transient parts.
const COLORS := {
	"brazier":Color("ff5511"), "repeater":Color("8bfff5"), "watch":Color("ffe28a"), "totem":Color("ff792d"), "ballista":Color("bde6ff"),
	"cannon":Color("ffb12c"), "arcane":Color("dc85ff"), "storm":Color("62eaff")
}
const HOT := Color("fff9ce")
const EMBER := Color("ff5b21")
var meshes := {}

func part(parent: Node3D, shape: String, color: Color, size: Vector3, at := Vector3.ZERO) -> MeshInstance3D:
	var key := [shape,color]
	if not meshes.has(key):
		var mesh: PrimitiveMesh
		match shape:
			"ring":
				mesh = TorusMesh.new()
				mesh.rings = 18
				mesh.ring_segments = 4
				mesh.inner_radius = 0.39
				mesh.outer_radius = 0.5
			"orb":
				mesh = SphereMesh.new()
				mesh.radial_segments = 8
				mesh.rings = 4
			_:
				mesh = CylinderMesh.new()
				mesh.height = 1
				mesh.radial_segments = 5
				mesh.rings = 0
				if shape == "point":
					mesh.top_radius = 0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		mesh.material = mat
		meshes[key] = mesh
	var piece := MeshInstance3D.new()
	piece.mesh = meshes[key]
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	piece.position = at
	piece.scale = size
	return piece

func segment(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color):
	var rod := part(parent,"rod",color,Vector3(width,a.distance_to(b),width),(a+b)*0.5)
	rod.quaternion = Quaternion(Vector3.UP,a.direction_to(b))

func lightning(parent: Node3D, start: Vector3, finish: Vector3, tint: Color):
	var across := (finish-start).cross(Vector3.UP).normalized()
	var last := start
	for i in range(1,9):
		var point := start.lerp(finish,i/8.0)
		if i < 8:
			point += across * (-1 if i%2 else 1) * randf_range(4,13)
			point.y += randf_range(-7,7)
		if i in [3,6]:
			var fork := point + across * (22 if i==3 else -19) + Vector3.DOWN * 16
			segment(parent,point,fork,2.4,tint)
			segment(parent,fork,fork + Vector3(6,-16,0),1.5,HOT)
		var lift := Vector3(0,2,2)
		segment(parent,last,point,5,tint)
		segment(parent,last+lift,point+lift,2,Color.WHITE)
		last = point

func missile(parent: Node3D, id: String, tint: Color):
	match id:
		"watch","ballista","repeater":
			var heavy := id == "ballista"
			var w := 4.0 if heavy else 2.5
			var length := 36.0 if heavy else 23.0
			part(parent,"rod",tint,Vector3(w,length,w),Vector3.DOWN * length * 0.5)
			part(parent,"point",HOT,Vector3(w*3,w*3,w*3))
			for sign_x in [-1,1]:
				var fin := part(parent,"point",Color("82451f") if heavy else HOT,
					Vector3(w*1.7,11,w),Vector3(sign_x*w,-length,0))
				fin.rotation.z = sign_x * 0.4
		"cannon":
			part(parent,"orb",Color("241e29"),Vector3.ONE * 15)
			part(parent,"orb",Color("9f98a0"),Vector3.ONE * 6,Vector3(4,5,3))
			part(parent,"point",tint,Vector3(11,23,11),Vector3.DOWN * 14).rotation.z = PI
		"brazier":
			part(parent,"orb",tint,Vector3.ONE*20)
			part(parent,"orb",HOT,Vector3.ONE*13,Vector3.UP*6)
			for i in 3:
				part(parent,"point",Color("ffa82d"),Vector3(8,25,8),Vector3((i-1)*5,-14,0)).rotation.z = PI
		"totem":
			for i in 5:
				part(parent,"orb",tint if i < 2 else Color("dd3c14"),Vector3.ONE*(16-i*3),Vector3.DOWN*i*6)
			part(parent,"orb",HOT,Vector3.ONE*11,Vector3.UP*5)
		"arcane":
			part(parent,"orb",Color("8929d4"),Vector3.ONE*15)
			part(parent,"ring",tint,Vector3.ONE*24).rotation.x = 0.65
			part(parent,"orb",HOT,Vector3.ONE*9,Vector3.UP*5)
			for i in 4:
				part(parent,"orb",tint,Vector3.ONE*(6-i),Vector3(4*cos(i*PI),-11-i*6,0))

func impact(parent: Node3D, id: String, tint: Color):
	var blast := id in ["cannon","brazier"]
	var width := 64.0 if blast else 40.0
	if id in ["cannon","storm","arcane"]:
		part(parent,"ring",tint,Vector3.ONE*width)
	part(parent,"orb",HOT,Vector3.ONE*(29 if blast else 11))
	for i in (10 if blast else 6):
		var angle := TAU * i / (10 if blast else 6)
		var outward := Vector3(cos(angle),0.15 + (i%3)*0.32,sin(angle)).normalized()
		var distance := width * (0.55 if i%2 else 0.38)
		segment(parent,outward*6,outward*distance,4 if blast else 2.6,tint if i%2 else HOT)
		if blast:
			part(parent,"orb",Color("51434a") if i%2 else EMBER,Vector3.ONE*13,outward*distance*0.8)

func launch(id: String, start: Vector3, finish: Vector3, duration: float, fire: bool, blast_radius := 0):
	var shot := Node3D.new()
	add_child(shot)
	var bolt := Node3D.new()
	var burst := Node3D.new()
	shot.add_child(bolt)
	shot.add_child(burst)
	var tint: Color = EMBER if fire else COLORS[id]
	burst.position = finish
	burst.visible = false
	impact(burst,id,tint)
	if blast_radius > 0:
		part(burst,"ring",tint,Vector3(blast_radius*2,14,blast_radius*2),Vector3.DOWN*12)
	var tween := shot.create_tween()
	if id == "storm":
		lightning(bolt,start,finish,tint)
		var flash := shot.create_tween()
		flash.tween_callback(bolt.hide).set_delay(0.075)
		flash.tween_callback(bolt.show).set_delay(0.025)
		flash.tween_callback(bolt.hide).set_delay(0.045)
	else:
		missile(bolt,id,tint)
		var arc := 40.0 if id == "cannon" else (18.0 if id in ["brazier","totem"] else 0.0)
		var move := func(t: float):
			bolt.position = start.lerp(finish,t) + Vector3.UP * (4*arc*t*(1-t))
			var direction := finish - start + Vector3.UP * (4*arc*(1-2*t))
			bolt.quaternion = Quaternion(Vector3.UP,direction.normalized())
			if id == "arcane":
				bolt.rotate_object_local(Vector3.UP,t*TAU)
		move.call(0.0)
		tween.tween_method(move,0.0,1.0,duration)
		tween.tween_callback(bolt.hide)
	burst.scale = Vector3.ONE * 0.15
	tween.tween_callback(burst.show)
	tween.tween_property(burst,"scale",Vector3.ONE,0.085).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(burst,"scale",Vector3.ONE * 0.01,0.17 if id == "cannon" else 0.1)
	tween.tween_callback(shot.queue_free)

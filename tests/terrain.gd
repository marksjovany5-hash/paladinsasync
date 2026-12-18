extends SceneTree

const Ground = preload("res://game/ring_land.gd")
const Circuit = preload("res://game/circuit.gd")

func _initialize():
	var land := Ground.new()
	root.add_child(land)
	var layout := Circuit.new()
	var seats := [0,7,4,6,1,2,5,3]
	var undead := [2,2,2,2,2,2,2,2]
	var orcs := [1,1,1,1,1,1,1,1]
	for n in range(2,9):
		layout.rebuild(seats.slice(0,n))
		for side in layout.order:
			var next := layout.following(side)
			var mixed := undead.duplicate()
			mixed[next] = 1
			var middle := (layout.STRAIGHT+layout.gate_distance)*0.5
			var p := layout.lane(side,middle)
			var radial := p.normalized()
			for offset in [-145,0,265]:
				var point: Vector3 = p+radial*offset
				var a := land.ground_tint(point,layout,undead)
				var b := land.ground_tint(point,layout,orcs)
				var color := land.ground_tint(point,layout,mixed)
				assert(a.b>a.g and b.r>b.g)
				assert(color.r>a.r and color.r<b.r and color.b>b.b and color.b<a.b)
				assert(color.g<=maxf(a.g,b.g)+0.0001)
				var near := land.ground_tint(point+radial.cross(Vector3.UP)*0.01,layout,mixed)
				assert(absf(near.r-color.r)<0.001)
	print("OK: continuous neighbouring terrain across all turns from 2 to 8 bases")
	quit()

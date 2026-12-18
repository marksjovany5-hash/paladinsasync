extends RefCounted

# Each keep occupies a straight tangent of the road. Circular corners join its
# exit to the next surviving gate. Local +X points counterclockwise.
const WALL := 560.0
const SENTRY_OFFSETS := [-82,82]
const EDGE := 170.0
const KEEP := 66.0
const STRAIGHT := WALL - KEEP
var order := []
var bases := {}
var radius := 0.0
var turn := 0.0
var corner := 0.0
var gate_distance := 0.0
var length := 0.0

func rebuild(players: Array):
	order = players.duplicate()
	bases.clear()
	var count := maxi(2,order.size())
	turn = TAU/count
	corner = 420.0 if count == 2 else 230.0 + 118.0/tan(turn/2.0)
	radius = corner + WALL/tan(turn/2.0)
	gate_distance = STRAIGHT + corner*turn
	length = gate_distance + STRAIGHT
	for i in order.size():
		var rot := Basis(Vector3.UP,i*turn)
		bases[order[i]] = Transform3D(rot,rot*Vector3(0,0,radius))

func following(id: int) -> int:
	return order[(order.find(id)+1)%order.size()]

func previous(id: int) -> int:
	return order[order.find(id)-1]

func local(id: int, x: float, z: float, y := 0.0) -> Vector3:
	return bases[id] * Vector3(x,y,z)

func slot(id: int, index: int) -> Vector3:
	var x := -459 + index%5 * 83 if index%10 < 5 else 127 + index%5 * 83
	return local(id,x,-92 if index < 10 else 92)

func lane(id: int, d: float) -> Vector3:
	if d <= STRAIGHT:
		return local(id,KEEP+d,0)
	if d < gate_distance:
		var a := (d-STRAIGHT)/corner
		return local(id,WALL+corner*sin(a),corner*(cos(a)-1))
	return local(following(id),-WALL + d - gate_distance,0)

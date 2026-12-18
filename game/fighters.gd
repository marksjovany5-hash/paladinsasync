extends RefCounted

const Layout = preload("res://game/sprite_layout.gd")
const ATLAS = [preload("res://art/troops_1.png"),preload("res://art/troops_2.png"),preload("res://art/troops_3.png")]

class Fighter extends Sprite3D:
	var bar_height := 64.0
	var row := 0

	func pose(action: int, progress: float, left: bool):
		flip_h = left
		var index := clampi(floori(progress*Layout.FRAMES),0,Layout.FRAMES-1)
		frame_coords = Vector2i(action*Layout.FRAMES+index,row)

func soldier(key: String, side: int, level: int) -> Fighter:
	var actor := Fighter.new()
	actor.row = Layout.KEYS.find(key)
	actor.texture = ATLAS[clampi(level-1,0,2)]
	actor.hframes = Layout.FRAMES*3
	actor.vframes = Layout.KEYS.size()
	actor.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	actor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	actor.shaded = false
	actor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.offset.y = Layout.FEET-Layout.CELL.y/2.0
	actor.pixel_size = 0.67 * {"giants":1.25,"brute":1.18,"band":0.85,"champion":1.08}.get(key,1.0)
	actor.bar_height = 76*actor.pixel_size*1.32
	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.radial_segments = 16
	disc.top_radius = 16
	disc.bottom_radius = 16
	disc.height = 0.4
	var shadow := StandardMaterial3D.new()
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.albedo_color = Color("113162a8") if side==0 else Color("401327a8")
	disc.material = shadow
	base.mesh = disc
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(base)
	return actor

extends SceneTree
# Run with --rendering-method mobile for 2D MSAA.
# Bake transparent flipbooks once. Each row has run, strike and fall, in that order.
const Layout = preload("res://game/sprite_layout.gd")

func _initialize():
	bake.call_deferred()

func bake():
	var canvas := SubViewport.new()
	canvas.size = Layout.CELL * Vector2i(Layout.FRAMES*3,Layout.KEYS.size())
	canvas.disable_3d = true
	canvas.transparent_bg = true
	canvas.msaa_2d = Viewport.MSAA_4X
	root.add_child(canvas)
	var sheet := Sheet.new()
	canvas.add_child(sheet)
	for tier in range(1,4):
		sheet.tier = tier
		sheet.queue_redraw()
		canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var atlas := canvas.get_texture().get_image()
		if atlas.save_png("res://art/troops_%d.png"%tier) != OK:
			quit(1)
			return
	quit()

class Sheet extends Node2D:
	const INK := Color("20182e")
	const GOLD := Color("ffbf42")
	const BONE := Color("fff1cb")
	const MAIL := Color("a1bed5")
	const WOOD := Color("af633a")
	const FABRIC = ["267ed1","0fbbb1","9e3248","619531","2853a7","423aa5","1c8685","c52436",
		"d7391b","feb32c","bc6035","772638","a34617","ff5621","a13329","5741a3","8b284d","8249ce","441b63"]
	const WEAPON = ["sword","knife","axe","knife","sword","sword","pike","sword",
		"axe","knife","axe","hammer","hammer","axe","club","sword","claws","axe","scythe"]
	var tier := 1

	func poly(c: Color, values: Array, w := 2.0):
		var p := PackedVector2Array()
		for j in range(0,values.size(),2):
			p.append(Vector2(values[j],values[j+1]))
		draw_colored_polygon(p,c)
		if w > 0:
			p.append(p[0])
			draw_polyline(p,INK,w,true)

	func rod(a: Vector2,b: Vector2,r: float,c: Color):
		for edge in [1.6,0.0]:
			var tint := INK if edge else c
			draw_line(a,b,tint,2*(r+edge))
			draw_circle(a,r+edge,tint)
			draw_circle(b,r+edge,tint)

	func weapon(kind: String, metal: Color):
		rod(Vector2(0,6),Vector2(0,-17),2,WOOD)
		match kind:
			"hammer","club":
				poly(metal if kind=="hammer" else WOOD,[-10,-23,10,-23,12,-10,-10,-10])
				poly(GOLD,[-4,-23,0,-23,0,-10,-4,-10],1)
				poly(BONE,[5,-22,9,-22,10,-12,7,-12],0)
			"axe","scythe":
				poly(metal,[-4,-24,6,-22,12,-26,13,-14,9,-10,4,-15,-4,-15])
				poly(BONE,[11,-23,12,-15,9,-12,8,-15],0)
				if kind=="scythe":
					poly(metal,[-2,-23,13,-26,23,-20,25,-11,17,-18,-2,-16])
				elif tier>1:
					poly(metal,[-3,-21,-10,-24,-9,-11,-3,-15])
			"claws":
				for j in [-6,0,6]:
					poly(BONE,[j-2,-3,j,-16,5+j,-21,3+j,-4],1.6)
			_:
				var h := {"knife":17,"pike":33}.get(kind,25) as int
				poly(metal,[-4,-6,-4,-h+6,0,-h,4,-h+6,4,-6])
				poly(Color.WHITE,[0,-h+3,3,-h+7,2,-7,0,-8],0)
				rod(Vector2(-6,-5),Vector2(6,-5),1.5,GOLD)

	func figure(row: int, action: int, f: int):
		var human := row < 8
		var orc := row >= 8 and row < 15
		var undead := row >= 15
		var heavy := row in [4,5,7,11,12,14,17]
		var cloth := Color(FABRIC[row])
		var metal := GOLD if tier==3 or row==7 else MAIL if human else Color("9d8eb1")
		var skin := Color("ffaf74") if human else Color("8dc643") if orc else Color("9c8dc1") if row==16 else BONE
		var phase := TAU*f/8.0
		var run := action == Layout.RUN
		var hit := action == Layout.ATTACK
		var fall := f/7.0 if action==Layout.FALL else 0.0
		var swing: float = [-0.18,-0.8,-1.1,1.32,1.81,1.55,0.92,0.48][f] if hit else 0.52+sin(phase)*0.32 if run else 1.6*fall
		var lean: float = [-2,-4,-6,6,6,4,1,0][f] if hit else 0
		var gait := cos(phase) if run else 0.69
		var hip := Vector2(lean+fall*9,-16+fall*11+(2*cos(phase*2) if run else 0))
		var anchor := Vector2((action*8+f)*128+64,row*Layout.CELL.y+Layout.FEET)
		draw_set_transform(anchor)
		for i in [-1,1]:
			var foot := Vector2(i*14*gait+fall*17,-2.5-(maxf(0,i*sin(phase))*8 if run else 0)-fall*2)
			var knee := (foot+hip)*0.5+Vector2(4,-fall*7)
			rod(hip,knee,3.7,cloth.darkened(0.4))
			rod(knee,foot,2.7,skin if undead else metal if heavy else WOOD)
			rod(foot,foot+Vector2(5,0),2.6,INK.lightened(0.16))
		var body := Transform2D(-fall*1.54+lean*0.024,anchor+hip)
		draw_set_transform_matrix(body)
		if row in [1,5,7,18] or tier==3:
			poly(cloth,[-7,-21,-24,-14,-33,-5+gait*4,-16,-6,-7,-1])
		var hand := Vector2(15+lean*0.65, -12+(sin(phase)*5 if run else -4*cos(swing)))
		rod(Vector2(4,-19),hand,4.2,skin)
		draw_set_transform_matrix(body*Transform2D(swing,hand))
		weapon(WEAPON[row],metal)
		draw_circle(Vector2.ZERO,4.2,INK)
		draw_circle(Vector2.ZERO,3.1,WOOD)
		draw_set_transform_matrix(body)
		if hit and f in [3,4]:
			draw_arc(hand,23,-1.5,0.28+0.31*(f-3),14,Color("ffe99ac9"),3,true)
		poly(metal if heavy else cloth,[-10,-22,9,-22,11,-13,7,1,-10,1,-13,-12])
		poly(Color("2a193d74"),[-10,-20,3,-4,7,-2,-10,0],0)
		rod(Vector2(-9,-3),Vector2(7,-3),1.7,WOOD)
		draw_rect(Rect2(1,-6,5,5),GOLD)
		# Oversized profile heads stay legible at strategic zoom.
		draw_set_transform_matrix(body*Transform2D(-0.08 if hit and f==2 else 0,Vector2(3,-32)))
		if orc:
			poly(skin,[-10,-6,7,-8,11,-1,15,3,14,10,2,11,-9,6,-15,-3,-9,0])
			poly(INK,[2,5,14,4,12,7,5,8],0)
			poly(BONE,[6,8,4,1,10,7],1)
			poly(BONE,[12,7,14,1,15,7],1)
			if row in [8,10,13] or tier>1:
				poly(cloth,[-9,-4,-13,-13,-5,-11,-4,-17,4,-14,7,-7])
			else:
				poly(metal,[-12,0,-10,-9,0,-13,9,-9,12,-4,1,-5])
		elif undead:
			if row in [16,18]:
				poly(cloth,[-15,9,-12,-6,-2,-16,9,-11,14,-3,5,8,-5,12])
			poly(skin,[-9,-6,0,-11,9,-8,12,0,9,4,10,10,1,10,0,6,-8,3])
			draw_circle(Vector2(4,-1),4.4,INK)
			for j in [3,6,9]:
				draw_line(Vector2(j,7),Vector2(j,10),INK,1.4)
			if row==17:
				poly(metal,[-11,4,-11,-10,2,-15,11,-9,13,-5,-3,-4,-6,4])
		else:
			poly(skin,[-10,-6,7,-7,9,-1,13,2,9,4,9,9,-3,8,-10,3])
			var helm := cloth if row in [1,2,3] else metal
			poly(helm,[-11,5,-13,-5,-8,-11,2,-13,9,-9,12,-4,-1,-3,-3,6])
			poly(Color("ffffff93"),[-9,-7,-6,-10,2,-11,-1,-9],0)
			if heavy:
				poly(metal,[-2,1,10,3,9,9,2,11,-3,7],1.6)
				for j in [2,5]:
					draw_line(Vector2(j,4),Vector2(j,8),INK,1.2)
			if row in [4,5,7] or tier>1:
				poly(cloth,[-4,-11,-10,-15,-19,-12,-15,-19,-5,-20,1,-14,1,-11])
		if (orc and heavy) or (undead and tier==3):
			poly(BONE,[-6,-4,-14,-10,-15,-18,-9,-12,-4,-11])
		draw_line(Vector2(0,-3),Vector2(10,-1),INK,3.3)
		draw_circle(Vector2(5,0),2,Color("43ffbf") if undead else Color("ffed70") if orc else INK)
		draw_set_transform_matrix(body)
		var fist := Vector2(-13-6*gait,-6)
		rod(Vector2(-10,-18),fist,4.6,skin)
		if tier>=2 or heavy:
			poly(metal,[-19,-15,-16,-23,-8,-25,-2,-20,-3,-15,-10,-12])
			draw_line(Vector2(-15,-21),Vector2(-9,-23),BONE,2)
		if tier>=2:
			# Two silver or three gold studs, including on already armoured troops.
			for j in tier:
				var stud := Vector2(-15+j*4,-17)
				draw_circle(stud,2.1,INK)
				draw_circle(stud,1.55,GOLD if tier==3 else Color.WHITE)
		if row in [0,3,4,5,7,9,15,17]:
			draw_set_transform_matrix(body*Transform2D(gait*0.2,fist))
			poly(metal,[-10,-8,0,-12,10,-8,8,4,0,11,-9,4])
			poly(cloth,[-7,-6,0,-9,7,-6,5,3,0,7,-6,3],1)
			rod(Vector2(0,-4),Vector2(0,2),1.4,GOLD)
		elif row==13:
			draw_set_transform_matrix(body*Transform2D(-0.71,fist))
			weapon("axe",metal)

	func _draw():
		for row in Layout.KEYS.size():
			for action in 3:
				for f in Layout.FRAMES:
					figure(row,action,f)

extends RefCounted
## Only expose the 02 finish when the underground passage is in use.
## One pressed cap surrounds the sign fixed to the moving grille.
const Tool=preload("res://scripts/campaign/portable_mesh.gd")
const TEX="res://assets/turnback/enamel.png"
const GOLD=Color("e6ae58")
const COLD=Color("a5dacf")
const REV=Color("f38a70")
const STEEL=Color("75837d")

static func fit(gate: Node3D):
	var board=gate.get_node("CheckInLane02")
	if board.has_node("PressedTrim"): return
	# Lay three widths of enamel between the backing and the raised ink.
	var facing=MeshInstance3D.new(); facing.name="InkBed"
	var face=QuadMesh.new()
	face.size=Vector2(4.6,.49)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=load(TEX); mat.uv1_scale.x=3.
	mat.roughness=.53; mat.metallic=.12
	face.material=mat; facing.mesh=face
	facing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(facing); facing.position.z=.0235
	var tool=Tool.new()
	var front=Basis(Vector3.RIGHT,PI*.5)
	for side in [-1,1]:
		var top=float(side)*243.
		tool.soft(Vector3(0,top,21),Vector3(4610,19,13),6.,STEEL,tool.METAL,front,2.6)
		tool.box(Vector3(side*2300,0,17),Vector3(12,486,25),STEEL,tool.METAL)
		# The two fasteners at each end clamp the folded seam, not the ink.
		for x in [-2278.,-1608.,-418.,2278.]:
			var at=Vector3(x,side*183.,24.)
			tool.turn(at,[Vector2(13,-3),Vector2(13,1),Vector2(11,3),Vector2(7,3),Vector2(7,5),Vector2(5,7),Vector2(0,7)],Color("a1a69a"),tool.METAL,12,front)
			tool.box(at+Vector3(0,0,7.),Vector3(11,1.7,.6),Color("2b3636"),tool.PAINT,Basis(Vector3.BACK,x*.01))
	var frame=Tool.part(board,"PressedTrim",tool.bake())
	frame.visibility_range_end=27.

static func plate(canvas: CanvasItem,tex: Texture2D,bounds: Rect2):
	canvas.draw_rect(Rect2(bounds.position+Vector2(1,5),bounds.size),Color("0000005c"))
	canvas.draw_texture_rect(tex,bounds,false)
	canvas.draw_rect(bounds,Color("7b918c97"),false,1.)
	for x in [bounds.position.x+10,bounds.end.x-10]:
		for y in [bounds.position.y+10,bounds.end.y-12]:
			var pos=Vector2(x,y)
			canvas.draw_circle(pos,3.6,Color("0d1718"),true,-1,true)
			canvas.draw_circle(pos,2.4,Color("95a69c"),true,-1,true)
			canvas.draw_line(pos-Vector2(1,-1),pos+Vector2(1,-1),Color("263338"),1.,true)
	canvas.draw_rect(Rect2(bounds.position.x+3,bounds.end.y-5,bounds.size.x-6,2.5),GOLD)

extends Node3D
## A twin-channel recorder clipped to the trolley, the glass between B2's
## beds and the ticket press. Ink is rendered once on a static, curved leaf.
const Parts=preload("res://scripts/campaign/casting_surface.gd")
const Sheet=preload("res://scripts/campaign/backline_sheet.gd")
const BLUE=Color("244788")
const VELVET=Color("161326")
const COPPER=Color("e7a164")
const RED=Color("df452d")
const PAPER=Color("f4dbb5")
var print_head: Node3D
var needles=[]
var lamp: StandardMaterial3D
var viewport: SubViewport
var imprint: Control
var sheet=Sheet.new()
var issued=""
var tone=-1.

func bracket(parent: Node3D,at: Vector3,angle: float):
	parent.add_child(self)
	name="TwoChannelRecorder"
	transform=Transform3D(Basis(Vector3.UP,angle),at)
	var casting=Parts.new()
	casting.casting(Vector3(0,0,.004),Vector3(.548,.361,.044),.027,Parts.RUBBER)
	casting.casting(Vector3(0,0,.023),Vector3(.538,.35,.029),.024,Parts.IRON,BLUE)
	casting.casting(Vector3(0,-.006,.039),Vector3(.474,.297,.009),.012,Parts.COPPER)
	casting.casting(Vector3(0,-.006,.045),Vector3(.466,.291,.006),.009,Parts.ZINC,Color("4b5884"))
	for side in [-1,1]:
		for sign_y in [-1,1]:
			var screw=Vector3(side*.25,sign_y*.147,.038)
			casting.stud(screw,.56)
			# Behind each rubber foot the curled zinc tab catches the rail.
			casting.box(Vector3(side*.16,sign_y*.146,-.024),Vector3(.033,.036,.028),PAPER,Parts.ZINC)
		casting.rod(Vector3(-.245,side*.127,.067),Vector3(.245,side*.127,.067),.0041,Color.WHITE,Parts.ZINC,14)
		for pin in [-1,1]:
			var hub=Vector3(pin*.233,side*.127,.041)
			casting.rod(hub,hub+Vector3.BACK*.028,.009,Color.WHITE,Parts.COPPER,16)
	for i in 9:
		casting.casting(Vector3(-.251,.079-i*.018,.038),Vector3(.016,.006,.004),.002,Parts.RUBBER)
	for y in [-.061,-.025,.011]:
		var plug=Vector3(.251,y,.038)
		casting.rod(plug,plug+Vector3.BACK*.018,.012,Color.WHITE,Parts.COPPER,24)
		casting.rod(plug+Vector3.BACK*.018,plug+Vector3.BACK*.021,.008,VELVET,Parts.RUBBER,16)
	casting.tube([Vector3(.251,-.061,.059),Vector3(.262,-.073,.068),Vector3(.271,-.118,.063),Vector3(.25,-.139,.055),Vector3(.217,-.123,.053)],.0038,RED,Parts.PAINT)
	casting.attach(self,"BakedEnamel")
	var bulb=MeshInstance3D.new()
	add_child(bulb)
	bulb.mesh=SphereMesh.new()
	bulb.position=Vector3(.251,.071,.042)
	bulb.scale=Vector3(.022,.013,.021)
	lamp=StandardMaterial3D.new()
	lamp.albedo_color=Color("af361b")
	lamp.emission_enabled=true
	lamp.emission=Color("ff8719")
	bulb.material_override=lamp
	print_head=Node3D.new()
	print_head.name="TravellingCarriage"
	add_child(print_head)
	var head=Parts.new()
	head.rod(Vector3(0,-.127,.078),Vector3(0,.127,.078),.0022,COPPER,Parts.COPPER,10)
	for side in [-1,1]:
		var strap=Vector3(0,side*.127,.067)
		head.rod(strap+Vector3.LEFT*.013,strap+Vector3.RIGHT*.013,.009,VELVET,Parts.RUBBER,14)
		head.rod(strap+Vector3.LEFT*.008,strap+Vector3.RIGHT*.008,.0096,Color.WHITE,Parts.COPPER,14)
	head.attach(print_head,"LeadScrew")
	for i in 2:
		var pen=Parts.new()
		pen.casting(Vector3(.006,0,.078),Vector3(.047,.008,.01),.004,Parts.IRON,BLUE if i==0 else RED)
		pen.rod(Vector3(-.015,0,.078),Vector3(-.015,0,.054),.0023,COPPER,Parts.COPPER,12)
		pen.stud(Vector3(0,0,.085),.37)
		needles.append(pen.attach(print_head,"Stylus"+str(i)))
	page(.472,.049)

func receipt(parent: Node3D,width:=.44):
	parent.add_child(self)
	name="CompanionStub"
	page(width,.006)

func page(width: float,z: float):
	viewport=SubViewport.new()
	viewport.size=Vector2i(1052,708)
	viewport.disable_3d=true
	viewport.transparent_bg=true
	viewport.gui_disable_input=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	imprint=Control.new()
	imprint.size=viewport.size
	imprint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	imprint.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	viewport.add_child(imprint)
	imprint.draw.connect(draw_chart)
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		var v=j/12.
		var curl=maxf(0.,v-.74)
		for sign_x in [-1,1]:
			surface.set_uv(Vector2(.5+.5*sign_x,v))
			surface.set_normal(Vector3(0.,.85*curl,1.).normalized())
			surface.add_vertex(Vector3(sign_x*width*.5,(.5-v)*width*354./526.+.007,z+curl*curl*.083))
		if j>0:
			for vertex in [0,1,2,2,1,3]: surface.add_index((j-1)*2+vertex)
	var leaf=MeshInstance3D.new()
	leaf.mesh=surface.commit()
	leaf.name="ThermalRoll"
	leaf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var paper=StandardMaterial3D.new()
	paper.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paper.alpha_scissor_threshold=.56
	paper.albedo_texture=viewport.get_texture()
	paper.roughness=.87; paper.metallic_specular=.17
	paper.emission_enabled=true
	paper.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	paper.emission=Color.WHITE
	paper.emission_energy_multiplier=.34
	leaf.material_override=paper
	add_child(leaf)

func draw_chart():
	sheet.render(imprint)

func issue(g: Dictionary,clinic:=false):
	var id="06" if clinic else str(g.get("replacement",{}).get("serial",""))
	if id.is_empty(): return
	if issued==id and (clinic or sheet.peaks==g.get("metro",{}).get("reference",sheet.peaks)): return
	issued=id
	sheet.prepare("five_empty_bed" if clinic else "measure:pulse",{},g)
	imprint.queue_redraw()
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func scan(fraction: float):
	if tone==fraction or not print_head or sheet.peaks.is_empty(): return
	tone=fraction
	var t=clampf(fraction,0.,1.)
	var beat=0.
	for i in sheet.peaks.size():
		var x=(t*100.-sheet.peaks[i])
		beat+=(1.-smoothstep(0.,1.14,absf(x))-.52*(1.-smoothstep(0.,.81,absf(x-.91))))*(.75 if i==3 else 1.)
	print_head.position.x=-.128+.32*t
	for i in 2: needles[i].position.y=.021-.0555*i+.0165*(t-.45)+beat*.022
	lamp.emission_energy_multiplier=.25+maxf(0.,beat)*2.3

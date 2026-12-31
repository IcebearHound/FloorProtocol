extends Node3D
## A glazed corner, measured from the centre of the real washer lid. Local
## +X runs to the right when standing at the machines, +Z into the room.
const Hardware=preload("res://scripts/campaign/residential_mesh.gd")
const PORCELAIN=preload("res://assets/fieldwork/jade_porcelain.png")
const SWALLOWS=preload("res://assets/fieldwork/returning_swallow.png")
const PLASTER=preload("res://assets/fieldwork/rain_limewash.png")
const FACINGS=preload("res://assets/fieldwork/twin_fascia.png")
const WIDTH=2.09344
const DEPTH=2.89532
const PITCH=WIDTH/10.
const BACK=Vector3.BACK
const IVORY=Color("ddd3b9")
const COPPER=Color("b3764b")
const TIN=Color("aaa89b")
const INK=Color("202830")
const CLIP=Color("69756c")
const CORNERS=[Vector2(-1,1),Vector2(1,1),Vector2(1,-1),Vector2(-1,-1)]
const EDGES=[0,1,5,0,5,4,1,2,6,1,6,5,2,3,7,2,7,6,3,0,4,3,4,7]
const FACE=[0,1,2,0,2,3]
var tiles=SurfaceTool.new()
var lime=SurfaceTool.new()
var fascia=SurfaceTool.new()
var fixtures=Hardware.new()
var offsets={}
var motif: StandardMaterial3D
var hint: AudioStreamPlayer3D
var image=-1
var lead: MeshInstance3D
var jack: Vector3
var plug=Vector3.INF
var originals=[]

func fit(lid: Vector3,home: Node3D):
	name="ReturnFlight"
	position=lid+Vector3(-.65808,-1.196,1.4906)
	rotation.y=PI*.5
	for st in [tiles,lime,fascia]: st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall(Vector3.ZERO,Vector3.RIGHT,WIDTH,10,0)
	wall(Vector3(WIDTH,0,0),BACK,DEPTH,14,1)
	wall(Vector3(WIDTH,0,DEPTH),Vector3.LEFT,WIDTH,10,2)
	wall(Vector3(0,0,1.2018),Vector3.FORWARD,1.2018,6,3)
	wall(Vector3(0,0,DEPTH),Vector3.FORWARD,.573,3,4)
	# Compress all tiles and shallow bevels into a single draw.
	finish(tiles,"Celadon",PORCELAIN,.255)
	finish(lime,"Limewash",PLASTER,.92)
	controls(Vector3(.5236,1.0869,.8705),Vector3(0,.11635,-.11876),.803,0)
	controls(Vector3(1.4906,1.2468,.2929),Vector3(0,.15064,-.03829),.730,1)
	finish(fascia,"SpinCycles",FACINGS,.36,7.)
	plumbing()
	cable()
	fixtures.mount(self,"FeedAndReturn",1,10.)
	for key in ["Soap_powder","Soap_powder_01","Paper_rolls","Paper_rolls_02","Paper_rolls_03",
		"Softener","Softener_01","Softener_02","Toilet_paper","Toilet_paper_001",
		"Washing_machine_d","Washing_machine_02","Basket","Basket_Tapa","Dirty _clothes"]:
		var mesh=home.get_node_or_null(key)
		if is_instance_valid(mesh) and mesh.visible:
			originals.append(mesh)
			mesh.hide()
	preload("res://scripts/campaign/laundry_furniture.gd").new().build(self)
	preload("res://scripts/campaign/laundry_top_loader.gd").new().build(self)
	offsets.clear()
	tiles=null; lime=null; fascia=null; fixtures=null

func _exit_tree():
	for mesh in originals:
		if is_instance_valid(mesh): mesh.show()
	originals.clear()

func finish(st: SurfaceTool,key: String,texture: Texture2D,rough: float,distance=17.) -> StandardMaterial3D:
	var paint=StandardMaterial3D.new()
	paint.roughness=rough
	paint.metallic_specular=.34
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.albedo_texture=texture
	paint.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	st.set_material(paint)
	var part=MeshInstance3D.new()
	part.name=key
	part.mesh=st.commit()
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end=distance
	add_child(part)
	return paint

func sheet(st: SurfaceTool,at: Vector3,right: Vector3,up: Vector3,span: Vector2,uv: Rect2,shade: float,bevel=false):
	var n=right.cross(up)
	var start=offsets.get(st,0)
	offsets[st]=start+(8 if bevel else 4)
	if bevel:
		for v in CORNERS:
			var a=right*v.x
			var b=up*v.y
			st.set_uv(uv.get_center()+.504*uv.size*Vector2(v.x,-v.y))
			st.set_normal((n+.8*(a+b)).normalized())
			st.set_color(Color(.60,.61,.58))
			st.add_vertex(at+a*span.x*.5+b*span.y*.5-n*.0025)
		for i in EDGES: st.add_index(start+i)
		start+=4
	for v in CORNERS:
		var h=span*.5-Vector2.ONE*(.00245 if bevel else 0.)
		st.set_uv(uv.get_center()+uv.size*.5*Vector2(v.x,-v.y))
		st.set_normal(n)
		st.set_color(Color(shade,shade,shade))
		st.add_vertex(at+right*v.x*h.x+up*v.y*h.y)
	for i in FACE: st.add_index(start+i)

func wall(origin: Vector3,across: Vector3,length: float,cols: int,side: int):
	var n=across.cross(Vector3.UP)
	var wide=length/cols
	var strip=origin+across*length*.5
	var rotation_basis=Basis(across,Vector3.UP,n)
	sheet(lime,strip+n*.004+Vector3.UP*2.601,across,Vector3.UP,Vector2(length,1.042),Rect2(.14*side,0,length/2.4,1),.87)
	for j in 10:
		for i in cols:
			var at=origin+across*wide*(i+.5)+Vector3.UP*(j+.5)*PITCH+n*.014
			var span=Vector2(wide,PITCH)
			var seed_cell=absi(hash(Vector3i(i,j,side)))
			var slot=seed_cell%8
			if j<6: slot+=8
			elif slot==2 and seed_cell%7!=0: slot=4
			var light=.985-float(seed_cell%9)*.009
			if i==0 or i==cols-1 or j==0: light-=.07
			if side==0 and j==9 and i==6:
				memory(at,span)
			else:
				var region=Rect2((slot%4)*.25+.003,(slot/4)*.25+.003,.244,.244)
				sheet(tiles,at,across,Vector3.UP,span,region,light,true)
	# Jade pencil trim, flashed top and protected corners. Stop at the door.
	for height in [6*PITCH,10*PITCH]:
		fixtures.box(strip+Vector3.UP*height+n*.013,Vector3(length,.015,.012),Color("386258"),Hardware.GLAZE,rotation_basis)
		fixtures.box(strip+Vector3.UP*(height+.009)+n*.014,Vector3(length,.003,.009),IVORY,Hardware.GLAZE,rotation_basis)
	if side>=3:
		var jamb=origin if side==3 else origin+across*length
		fixtures.box(jamb+Vector3.UP*PITCH*5+n*.007,Vector3(.017,PITCH*10,.02),Color("466854"),Hardware.GLAZE,rotation_basis)

func memory(at: Vector3,span: Vector2):
	var mark=SurfaceTool.new()
	mark.begin(Mesh.PRIMITIVE_TRIANGLES)
	sheet(mark,at,Vector3.RIGHT,Vector3.UP,span,Rect2(.005,.005,.49,.49),.952,true)
	motif=finish(mark,"Reeds",SWALLOWS,.26)
	hint=AudioStreamPlayer3D.new()
	hint.position=at
	hint.stream=preload("res://assets/five-day/authored/laundry-knuckle.wav")
	hint.max_distance=3.3
	hint.unit_size=.98
	hint.volume_db=-14.
	hint.pitch_scale=1.22
	add_child(hint)

func sync(view: Dictionary,endpoint: Vector3):
	if plug!=endpoint:
		plug=endpoint
		connect_lead(to_local(get_parent().to_global(endpoint)))
	lead.visible=view.day>=5
	var f=view.five_day
	var next=0
	if view.evidence.has("line_brake"): next=1
	elif view.evidence.has("switchboard_leak"): next=3
	elif f.event=="D5-05" and f.done.has("wire") and not f.correction_published: next=2
	if next==image: return
	motif.uv1_offset=Vector3(next%2,next/2,0)*.5
	if image!=-1 and next!=0: hint.play()
	image=next

func controls(at: Vector3,slope: Vector3,wide: float,model: int):
	var up=slope.normalized()
	var n=Vector3.RIGHT.cross(up)
	var face=Basis(Vector3.RIGHT,up,n)
	var shaft=Basis(Vector3.RIGHT,n,-up)
	var origin=at+n*.004
	sheet(fascia,origin,Vector3.RIGHT,up,Vector2(wide,slope.length()-.006),Rect2(.003,.005+.5*model,.994,.49),.965)
	var radius=.038
	var knob=IVORY if model==0 else Color("313635")
	fixtures.turn(origin,[Vector2(.045,0),Vector2(.045,.004),Vector2(radius,.006)],TIN,Hardware.METAL,32,shaft)
	fixtures.turn(origin,[Vector2(radius,.005),Vector2(radius,.026),Vector2(.034,.03),Vector2(0,.03)],knob,Hardware.GLAZE,32,shaft)
	var index=face*Basis(BACK,1.0 if model==0 else -.55)
	fixtures.box(origin+n*.031+index.y*.021,Vector3(.003,.026,.001),INK if model==0 else IVORY,Hardware.PAINT,index)
	for i in 4:
		var button=origin+Vector3.RIGHT*wide*(.202+.052*i)-up*.02
		fixtures.box(button+n*.003,Vector3(.034,.022,.008),INK,Hardware.PAINT,face)
		fixtures.box(button+n*.008,Vector3(.029,.017,.006),IVORY if i<3 else Color("889995"),Hardware.GLAZE,face)

func plumbing():
	# Mains, two equal tees, wheel valves and the actual feed tubes.
	for i in 2:
		var x=.10+.116*i
		var y=1.70-.244*i
		var z=.071
		var base=Vector3(x,0,z)
		var bend=Vector3(x,y,z)
		fixtures.rod(base,base+Vector3.UP*3.122,.019,COPPER,Hardware.METAL,12)
		for h in [.083,1.212,2.38,2.932]:
			var clamp=base+Vector3.UP*h
			fixtures.box(Vector3(x,h,.029),Vector3(.034,.027,.048),CLIP,Hardware.METAL)
			fixtures.rod(clamp-Vector3.UP*.015,clamp+Vector3.UP*.015,.026,TIN)
		var offset=Vector3(.44+.316*i,y,z)
		fixtures.rod(bend,offset,.015,COPPER)
		for pt in [bend,offset]:
			fixtures.rod(pt-Vector3.UP*.032,pt+Vector3.UP*.032,.026,CLIP)
			for dy in [-.032,.032]:
				fixtures.rod(pt+Vector3.UP*dy,pt+Vector3.UP*(dy+.006),.028,Hardware.BRASS)
		valve(offset,Color("923929") if i==0 else Color("326275"))
		var start=offset+BACK*.048-Vector3.UP*.023
		var end=Vector3(.52+.756*i,1.026,.212)
		var hose=[start]
		for s in range(1,15):
			hose.append(start.bezier_interpolate(start+Vector3.DOWN*.36,end-Vector3(.32,.13,.25),end,s/14.))
		fixtures.tube(hose,.012,Color("9c9a82"),Hardware.PAINT)
		for s in range(3,hose.size(),4): fixtures.rod(hose[s],hose[s].lerp(hose[s-1],.18),.014,TIN)

func valve(origin: Vector3,enamel: Color):
	var shaft=Basis(Vector3.RIGHT,PI*.5)
	fixtures.turn(origin,[Vector2(.024,0),Vector2(.026,.031),Vector2(.034,.04),Vector2(.034,.056),Vector2(.021,.068),Vector2(.011,.076),Vector2(.011,.126)],Hardware.BRASS,Hardware.METAL,10,shaft)
	var hub=origin+BACK*.102
	fixtures.turn(hub,[Vector2(.059,-.007),Vector2(.065,-.003),Vector2(.065,.004),Vector2(.06,.008),Vector2(.052,.006),Vector2(.051,-.003),Vector2(.053,-.007),Vector2(.059,-.007)],enamel,Hardware.GLAZE,28,shaft)
	for j in 5:
		var angle=j*TAU/5
		fixtures.rod(hub,hub+Vector3(cos(angle),sin(angle),0)*.056,.006,enamel,Hardware.GLAZE)
	fixtures.rod(hub-BACK*.01,hub+BACK*.014,.015,TIN,Hardware.METAL,6)

func cable():
	var x=1.945
	var y=1.829
	var feed=Vector3(x,y,.027)
	fixtures.rod(feed,Vector3(x,3.122,.027),.009,IVORY,Hardware.PAINT)
	for height in [2.022,2.224,2.57,2.93]:
		fixtures.box(Vector3(x,height,.022),Vector3(.047,.014,.024),TIN,Hardware.METAL)
	fixtures.soft(feed,Vector3(.122,.064,.148),.009,CLIP,Hardware.PAINT,Basis(Vector3.RIGHT,PI*.5))
	fixtures.box(feed+BACK*.036,Vector3(.104,.13,.012),IVORY)
	for i in [-1,1]:
		var screw=feed+Vector3(0,i*.052,.04)
		fixtures.rod(screw,screw+BACK*.005,.004,INK)
	jack=feed+BACK*.054
	fixtures.rod(jack-BACK*.015,jack,.019,INK)
	fixtures.rod(jack,jack+BACK*.012,.011,COPPER)

func connect_lead(end: Vector3):
	var route=Hardware.new()
	if is_instance_valid(lead): lead.queue_free()
	if end.y>1.42:
		# The receivers move to a shelf above the first-aid surface.
		# Continue its two brackets back to real mounting points.
		for side in [-1,1]:
			var at=Vector3(1.491+.265*side,1.567,.022)
			route.box(at,Vector3(.038,.18,.017),CLIP,Hardware.METAL)
			route.box(at+Vector3(0,-.002,.18),Vector3(.02,.027,.36),CLIP,Hardware.METAL)
			route.rod(at+Vector3.DOWN*.074,at+BACK*.237,.008,CLIP)
	var back=end-BACK*.037
	var points=[jack]
	for i in range(1,19):
		points.append(jack.bezier_interpolate(jack+Vector3(.032,-.14,.12),back+Vector3(.08,-.35,-.22),back,i/18.))
	route.tube(points,.0048,INK,Hardware.PAINT)
	route.rod(back-BACK*.018,end,.009,CLIP)
	lead=route.mount(self,"Landline",1,8.)

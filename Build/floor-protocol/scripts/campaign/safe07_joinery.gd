extends "res://scripts/campaign/route_objects.gd"
## One modular steel-and-glass system on both sides of the transfer lift.
## A bay is measured along its local X axis. +Z is the public face.
const Steel=preload("res://scripts/campaign/casting_surface.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const OXIDE=Color("214745")
const SAGE=Color("658578")
const MILK=Color("eadfbf")
const MOSS=Color("416d64")
const ALLOY=Color("a5b3ab")
const GOLD=Color("e7ad53")
const CLARET=Color("893c2b")
const SCREEN=5
const GLAZED=6
const BRUSH=7
const STRIP=8
const SHEET=9
var room: Node3D
var bodies: StaticBody3D
var panes: Dictionary

func begin(parent: Node3D,key: String,materials: Dictionary):
	room=Node3D.new(); room.name=key; parent.add_child(room)
	bodies=StaticBody3D.new(); bodies.name="Structure"; bodies.collision_mask=2
	room.add_child(bodies)
	panes=materials

func finish():
	mount(room,"Millwork",1,32.)
	if bodies.get_child_count()==0: bodies.free()

func surface(kind: int) -> StandardMaterial3D:
	if panes.has(kind): return panes[kind]
	var m=super.surface(PAINT if kind>=SCREEN else kind)
	match kind:
		SCREEN:
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color=Color(.7,.93,.91,.24)
			m.roughness=.18; m.metallic_specular=.72
			m.cull_mode=BaseMaterial3D.CULL_BACK
		GLAZED: Steel.coat(m,Steel.IRON)
		BRUSH: Steel.coat(m,Steel.ZINC)
		SHEET: Steel.coat(m,Steel.JADE)
		STRIP:
			m.emission_enabled=true; m.emission=Color("fff1cc"); m.emission_energy_multiplier=.58
	panes[kind]=m
	return m

func solid(at: Vector3,extent: Vector3,plan: String="wall") -> CollisionShape3D:
	var shape=BoxShape3D.new(); shape.size=extent
	var col=CollisionShape3D.new(); col.shape=shape
	col.transform=pose*Transform3D(Basis.IDENTITY,at)
	if not plan.is_empty(): col.set_meta("safe07_plan",plan)
	bodies.add_child(col)
	return col

func words(at: Vector3,title: String,h: float,tint=IVORY,yaw=0.) -> Label3D:
	var label=Label3D.new()
	label.font=FONT; label.font_size=56; label.pixel_size=h/56.
	label.text=title; label.modulate=tint; label.double_sided=false
	label.outline_size=0; label.visibility_range_end=19.
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.transform=pose*Transform3D(Basis(Vector3.UP,yaw),at)
	room.add_child(label)
	return label

func plaque(at: Vector3,w: float,id: String,title: String,accent=CLARET,h=.3):
	var unit=h*1.55
	box(at,Vector3(w+.064,h+.063,.073),OXIDE,GLAZED)
	box(at+Vector3.BACK*.04,Vector3(w,h,.022),MILK,STRIP)
	box(at+Vector3((unit-w)*.5,0,.053),Vector3(unit,h,.013),accent,GLAZED)
	words(at+Vector3((unit-w)*.5,0,.062),id,h*.61)
	var line=words(at+Vector3(unit*.5,0,.056),title,minf(h*.51,(w-unit-.12)/maxi(title.length(),1)),Color("0a1e1d"))
	line.outline_size=2; line.outline_modulate=line.modulate

# Infill the entire storey. A glazed return has a solid reveal all the
# way to the ceiling, including the often-missed space beside the desk.
func screen(at: Vector3,yaw: float,w: float,opaque=false,privacy=false):
	locate(at,yaw)
	solid(Vector3(0,1.6,0),Vector3(w,3.2,.13))
	var count_panels=maxi(1,roundi(w/1.16))
	var step=w/count_panels
	box(Vector3(0,.5,0),Vector3(w,1.,.118),MOSS,SHEET)
	box(Vector3(0,.082,0),Vector3(w,.164,.144),RUBBER)
	box(Vector3(0,2.877,0),Vector3(w,.646,.133),MILK,GLAZED)
	for i in count_panels:
		var x=step*(i+.5)-w*.5
		for side in [-1,1]:
			box(Vector3(x,.579,side*.061),Vector3(step-.113,.709,.014),SAGE,GLAZED)
			box(Vector3(x,.579,side*.072),Vector3(step-.158,.658,.013),MOSS,SHEET)
		if opaque:
			box(Vector3(x,1.78,0),Vector3(step,1.56,.111),MILK,GLAZED)
		else:
			box(Vector3(x,1.78,0),Vector3(step-.031,1.56,.013),Color("b7e2dc"),SCREEN)
			# Etched sight line and an integral upper light.
			for level in [1.155,1.197]:
				box(Vector3(x,level,0),Vector3(step-.048,.012,.016),MILK)
			if privacy:
				for n in 18:
					box(Vector3(x,1.245+n*.052,0),Vector3(step-.056,.061,.009),SAGE,GLAZED,Basis(Vector3.RIGHT,.48))
		for k in 4: box(Vector3(x,2.774+k*.044,0),Vector3(step-.208,.015,.14),OXIDE)
	for i in count_panels+1:
		box(Vector3(step*i-w*.5,1.6,0),Vector3(.052,3.2,.157),OXIDE,GLAZED)
	for y in [.992,2.233,2.547,3.095]:
		box(Vector3(0,y,0),Vector3(w,.066,.163),OXIDE,GLAZED)
	box(Vector3(0,1.041,0),Vector3(w,.035,.195),ALLOY,BRUSH)
	box(Vector3(0,2.595,0),Vector3(w,.023,.162),GOLD,METAL)

func staff_door(at: Vector3,yaw: float,w: float,title: String):
	locate(at,yaw)
	solid(Vector3(0,1.6,0),Vector3(w,3.2,.152))
	box(Vector3(0,1.6,0),Vector3(w,3.2,.12),OXIDE,GLAZED)
	box(Vector3(0,1.122,0),Vector3(w-.108,2.21,.147),MOSS,SHEET)
	box(Vector3(0,2.794,0),Vector3(w-.069,.733,.141),MILK,GLAZED)
	for side in [-1,1]:
		box(Vector3(side*(w*.5-.025),1.6,0),Vector3(.051,3.2,.181),OXIDE,GLAZED)
		box(Vector3(0,.21,side*.077),Vector3(w-.158,.321,.017),ALLOY,BRUSH)
		box(Vector3(0,1.62,side*.078),Vector3(w*.518,.524,.023),ALLOY,BRUSH)
		box(Vector3(0,1.62,side*.094),Vector3(w*.453,.459,.014),RUBBER)
		for i in 10: box(Vector3(0,1.417+i*.046,side*.109),Vector3(w*.43,.025,.028),SAGE,GLAZED)
		var a=Vector3((.173-w*.5)*side,.885,.12*side)
		rod(a,a+Vector3.UP*.322,.019,ALLOY,BRUSH)
		for y in [.013,.309]: rod(a+Vector3.UP*y,a+Vector3.UP*y-Vector3.BACK*.046*side,.017,ALLOY,BRUSH)
	box(Vector3(.16-w*.5,1.32,.104),Vector3(.128,.222,.064),RUBBER)
	box(Vector3(.16-w*.5,1.384,.139),Vector3(.071,.017,.008),CLAY,STRIP)
	words(Vector3(0,2.323,.064),title,.109)
	for y in [.36,1.06,1.91]:
		rod(Vector3(w*.5-.062,y,.087),Vector3(w*.5-.062,y+.11,.087),.019,ALLOY,BRUSH)

func counter(at: Vector3,w: float,height: float,depth: float,tint=MOSS):
	var n=maxi(1,roundi(w/.61))
	var span=w/n
	box(at+Vector3.UP*(height*.5),Vector3(w-.02,height,depth-.06),OXIDE,GLAZED)
	box(at+Vector3.UP*(height-.034),Vector3(w,.065,depth),MILK,GLAZED)
	box(at+Vector3.UP*(height-.071),Vector3(w,.012,depth-.011),ALLOY,BRUSH)
	for i in n:
		var p=at+Vector3((i+.5)*span-w*.5,.116,depth*.5-.025)
		box(p+Vector3.UP*(height-.221)*.5,Vector3(span-.02,height-.221,.032),tint,SHEET)
		box(p+Vector3(0,height-.301,.021),Vector3(span*.305,.021,.025),ALLOY,BRUSH)

func seats(at: Vector3,yaw: float,count_seats: int):
	locate(at,yaw)
	var w=count_seats*.589
	solid(Vector3(0,.421,0),Vector3(w,.842,.606),"seat")
	box(Vector3(0,.29,0),Vector3(w-.09,.089,.131),OXIDE,BRUSH)
	for side in [-1,1]:
		var leg_x=side*(w*.5-.266)
		rod(Vector3(leg_x,.017,0),Vector3(leg_x,.29,0),.051,ALLOY,BRUSH)
		soft(Vector3(leg_x,.028,0),Vector3(.095,.056,.533),.043,ALLOY,BRUSH)
	for i in count_seats:
		var x=(i-(count_seats-1)*.5)*.589
		soft(Vector3(x,.391,.021),Vector3(.542,.094,.541),.072,ALLOY,BRUSH)
		soft(Vector3(x,.443,.021),Vector3(.508,.059,.503),.06,SAGE,CLOTH)
		var tilt=Basis(Vector3.RIGHT,-.145)
		soft(Vector3(x,.69,-.251),Vector3(.542,.065,.502),.059,ALLOY,BRUSH,tilt*FACE)
		soft(Vector3(x,.702,-.204),Vector3(.509,.053,.425),.046,MOSS,CLOTH,tilt*FACE)
		for dx in [-.21,.21]:
			rod(Vector3(x+dx,.309,0),Vector3(x+dx,.705,-.259),.018,OXIDE,BRUSH)
		for dx in [-.293,.293] if not i else [.293]:
			tube([Vector3(x+dx,.33,.02),Vector3(x+dx,.606,.194),Vector3(x+dx,.615,-.133),Vector3(x+dx,.366,-.075)],.014,ALLOY,BRUSH)

func box_light(at: Vector3,width: float):
	box(at,Vector3(width+.06,.081,.239),OXIDE,GLAZED)
	box(at+Vector3.DOWN*.048,Vector3(width,.028,.196),MILK,STRIP)
	for x in [-.43,.43]:
		rod(at+Vector3(x*width,0,0),at+Vector3(x*width,3.197-(pose*at).y,0),.014,OXIDE,BRUSH)

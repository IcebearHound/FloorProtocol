extends "res://scripts/campaign/safe07_stairs.gd"
## Build a reusable length of the actual public cross-section. Each copy
## includes support, walls and the same safety clearance as its neighbours.
const W=preload("res://scripts/campaign/safe07_walk.gd")
const Carbon=preload("res://scripts/campaign/safe07_carbon.gd")
const Staff=preload("res://scripts/campaign/safe07_sounding.gd")
const Refund=preload("res://scripts/campaign/safe07_refund.gd")
const Layers=preload("res://scripts/render_layers.gd")
const Current=preload("res://shaders/safe07_current.gdshader")
const AXES=[Vector3.DOWN*2.48,Vector3.RIGHT,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK]
const INKS=["54d9ff","54d9ff","ff7539","ffaa46","66eada"]
const RADII=[2,7,5,7,9]

static func stride(id: int) -> Vector3:
	match id:
		W.MAIN: return Vector3.DOWN*L.RISE
		W.WEST: return Vector3(L.SHAFT_SPAN,-RISE,0)
		W.RETURN: return Vector3.RIGHT*W.WINDOW*3.
		W.STAFF: return L.INTERVAL
		_: return Vector3.BACK*W.GLASS

static func index(id: int,at: Vector3) -> int:
	var u=W.phase(id,at)
	if id==W.MAIN: return floori(u*.5)
	if id==W.RETURN: return floori(u/3.)
	return floori(u)

static func origin(id: int) -> Vector3:
	match id:
		W.MAIN: return Vector3(0,-RISE,0)
		W.WEST:
			var r=L.STRAIGHTS[0]
			return L.corner(r,r.first+L.RUN+r.mid*.5,-RISE,0.)
		W.RETURN: return Refund.place(3)
		W.STAFF: return L.LIP+L.INTERVAL
		_: return W.INLET+Vector3.BACK*W.GLASS*2.5

static func driver(id: int) -> ShaderMaterial:
	var ink=ShaderMaterial.new()
	ink.shader=Current
	ink.set_shader_parameter("axis",AXES[id])
	ink.set_shader_parameter("upstream",id in [W.MAIN,W.WEST])
	ink.set_shader_parameter("start",AXES[id].dot(origin(id)))
	ink.set_shader_parameter("tint",Color(INKS[id]))
	return ink

static func mark(node: Node,layer: int,add:=true):
	if node is VisualInstance3D:
		Layers.set_mask(node,(node.layers|layer) if add else layer)
	for child in node.get_children(): mark(child,layer,add)

static func make(parent: Node3D,cast,id: int,ink: ShaderMaterial,central: bool) -> Node3D:
	var part=new()
	part.stock=cast
	part.begin(parent,"Span",{})
	var wire=preload("res://scripts/campaign/residential_mesh.gd").new()
	match id:
		W.MAIN: part.switchback(wire)
		W.WEST: part.west(wire)
		W.RETURN: part.windows(wire)
		W.STAFF: part.staff(wire)
		W.PRINT: part.gallery(wire,central)
	if not part.sections.is_empty():
		var mill=part.mount(part.room,"Millwork",1,0.)
		mill.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var strip=wire.mount(part.room,"Pulse",W.view(id),0.)
	strip.material_override=ink
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.bodies.collision_layer=W.mask(id)
	part.bodies.collision_mask=0
	mark(part.room,W.view(id),false)
	for light in part.room.find_children("*","Light3D",true,false):
		light.light_cull_mask=W.view(id)
	return part.room

func switchback(wire):
	var r=L.RETURNS[0]
	var off=r.span*.5
	var width=r.span-.174
	var span=L.RUN+L.APRON*2.
	var mid=L.corner(r,L.RUN*.5,-RISE,0.)
	# The west end now turns as well. The next pair is one full storey
	# lower at the very same XZ; no rotation is imposed on the visitor.
	ramp(L.corner(r,0.,0.,off),1.,width)
	ramp(L.corner(r,L.RUN,-RISE,-off),-1.,width)
	for side in [-1,1]:
		var end=L.corner(r,L.RUN+L.APRON*.5 if side>0 else -L.APRON*.5,-RISE if side>0 else -L.RISE,0.)
		slab(end,L.APRON,r.span*2.)
		var wall=end+Vector3(side*L.APRON*.5,RISE,0)
		partition(wall,Vector3(.17,L.RISE,r.span*2.),PLASTER,"")
		box(wall+Vector3(-side*.098,-1.975,0),Vector3(.028,.25,r.span*2.),OXIDE)
		sconce(wall+Vector3(-side*.091,.844,0),-PI*.5*side)
		partition(mid+Vector3(0,0,side*r.span),Vector3(span,L.RISE,.17),PLASTER,"")
		var slope=Basis(Vector3.BACK,-side*atan(RISE/L.RUN))
		var foot=mid+Vector3(0,side*RISE*.5,side*(r.span-.095))
		box(foot+Vector3.UP*.41,Vector3(4.05,.74,.012),SAGE,SHEET,slope)
		box(foot+Vector3.UP*.921,Vector3(4.05,.094,.015),TONES[0],SHEET,slope)
		wire.box(foot+Vector3(0,1.034,-side*.017),Vector3(4.064,.033,.018),MILK,PAINT,slope)
		wire.box(end+Vector3(0,.009,side*(r.span-.18)),Vector3(L.APRON,.013,.042),MILK)
		for j in L.TREADS:
			var at=foot+Vector3((j-5.5)*.29,side*(5.5-j)*.175+.091,-side*.043)
			wire.box(at,Vector3(.164,.032,.03),MILK)
	# A continuous fire-glass spine leaves both turning aprons open.
	solid(mid,Vector3(L.RUN,L.RISE,.136),"")
	box(mid,Vector3(L.RUN,L.RISE,.048),MILK,SCREEN)
	for j in 4:
		box(mid+Vector3((j-1.5)*.87,0,0),Vector3(.041,L.RISE,.171),ALLOY,BRUSH)
	box(mid+Vector3.UP*1.65,Vector3(L.RUN,.097,.167),TONES[0],GLAZED)
	# Each landing looks into the next through a graduated glass spine.
	# The two mirrored scales share the wave even across a storey joint.
	for side in [-1,1]:
		var scale=mid+Vector3(0,0,.097*side)
		wire.box(scale,Vector3(.017,L.RISE,.009),MILK)
		for j in L.TREADS*2:
			var tick=scale+Vector3(0,(j-11.5)*.175,0)
			wire.box(tick,Vector3(.754 if j%6==0 else .239,.012,.011),MILK)

func west(wire):
	var r=L.STRAIGHTS[0]
	var span=r.span
	var top=L.corner(r,r.first,0.,0.)
	var rest=origin(W.WEST)
	var mid=top+Vector3(L.RUN*.5,-RISE*.5,0)
	var slope=Basis(Vector3.BACK,-atan(RISE/L.RUN))
	ramp(top,1.,2.*span-.18)
	slab(rest,r.mid,span*2.)
	partition(rest+Vector3.UP*3.01,Vector3(r.mid,.314,span*2.),CONCRETE,"")
	var roof=mid+Vector3.UP*3.014
	box(roof,Vector3(4.08,.31,span*2.),CONCRETE,SHEET,slope)
	solid(roof,Vector3(4.08,.31,span*2.),"").basis=slope
	for side in [-1,1]:
		partition(mid+Vector3(r.mid*.5,.73,side*span),Vector3(L.SHAFT_SPAN,5.64,.17),PLASTER,"")
		var edge=mid+Vector3(0,0,side*(span-.095))
		box(edge+Vector3.UP*.41,Vector3(4.062,.84,.013),SAGE,SHEET,slope)
		box(edge+Vector3.UP*.97,Vector3(4.062,.083,.013),OXIDE,SHEET,slope)
		wire.box(edge+Vector3(0,1.068,-side*.01),Vector3(4.065,.032,.016),GOLD,PAINT,slope)
		wire.box(rest+Vector3(0,1.068,side*(span-.106)),Vector3(r.mid,.032,.016),GOLD)
		for j in L.TREADS:
			var toe=top+Vector3((j+.424)*.29,-(j+.5)*.175+.011,side*(span-.364))
			wire.box(toe,Vector3(.04,.006,.241),MILK)
	for z in [-.24,.14,.26]:
		rod(top+Vector3(0,2.701,z),top+Vector3(L.RUN,2.701-RISE,z),.031,ALLOY,BRUSH)
	sconce(rest+Vector3(0,2.47,span-.13),PI)

func windows(wire):
	var width=W.WINDOW*3.
	var mid=Refund.place(1)
	solid(mid-Vector3.UP*.091,Vector3(width,.182,3.04),"")
	solid(mid+Vector3.UP*3.183,Vector3(width,.18,3.04),"")
	for side in [-1,1]:
		solid(mid+Vector3(0,1.55,side*1.513),Vector3(width,3.12,.348),"")
		wire.box(mid+Vector3(0,2.95,side*.497),Vector3(width,.022,.066),MILK)
		wire.box(mid+Vector3(0,.009,side*1.177),Vector3(width,.009,.025),MILK)
	solid(mid+Vector3(0,.511,-1.313),Vector3(width,1.022,.202),"")
	var bays=[]
	for i in 3:
		var at=Refund.place(i)
		bays.append(Transform3D(Basis.IDENTITY,at))
		Carbon.sign_face(room,at+Vector3(.093,2.454,-1.328),.0,i,1.814)
		wire.box(at+Vector3(1.521,1.73,1.388),Vector3(.024,2.33,.018),MILK)
	series("check_wicket",bays)

func staff(wire):
	var span=Staff.new()
	span.bodies=bodies
	var at=span.landing(L.LIP)
	stock.piece("check_sounding",room,L.LIP)
	var pitch=stock.piece("check_flight",room,L.LIP)
	pitch.rotation.y=PI
	pitch.scale.z=2.92/2.16
	var light=Refund.bulb(room,at+Vector3(0,2.145,-.871),4.77,"ffe7cc")
	light.light_energy=1.93
	for side in [-1,1]:
		var edge=L.LIP+Vector3(-L.RUN*.5,-.06,side*1.34)
		wire.box(edge,Vector3(4.066,.028,.027),MILK,PAINT,Basis(Vector3.BACK,atan(RISE/L.RUN)))
		wire.box(at+Vector3(0,.013,side*1.157),Vector3(1.74,.012,.033),MILK)
		# Outside the manual contacts: a travelling amber edge, leaving
		# the inner twelve lamps to show only the visitor's actual steps.
		for j in L.TREADS:
			var toe=L.LIP+Vector3(-(j+.424)*.29,-(j+.5)*.175+.011,side*1.228)
			wire.box(toe,Vector3(.043,.006,.113),MILK)

func gallery(wire,central: bool):
	var at=W.INLET+Vector3.BACK*W.GLASS*.5
	var post=W.INLET
	partition(at-Vector3.UP*.122,Vector3(3.42,.244,W.GLASS),Color("b3a99e"),"")
	partition(at+Vector3.UP*2.931,Vector3(3.42,.162,W.GLASS),PLASTER,"")
	partition(at+Vector3(-1.71,1.426,0),Vector3(.163,2.879,W.GLASS),PLASTER,"")
	box(at+Vector3(-1.614,.495,0),Vector3(.03,.99,W.GLASS),Color("bfaa92"),SHEET)
	box(at+Vector3(-1.612,1.059,0),Vector3(.04,.1,W.GLASS),CLARET,GLAZED)
	var sash=at+Vector3.RIGHT*1.71
	stock.piece("check_sash",room,sash).rotation.y=-PI*.5
	solid(sash+Vector3.UP*1.425,Vector3(.257,2.85,W.GLASS),"")
	if not central: stock.piece("check_turn",room,post)
	for side in [-1,1]:
		solid(post+Vector3(side*1.599,1.253,0),Vector3(.254,2.507,.281),"")
		box(at+Vector3(side*1.223,.004,0),Vector3(.052,.009,W.GLASS),CLARET,GLAZED)
		wire.box(at+Vector3(side*1.128,.009,0),Vector3(.022,.01,W.GLASS),MILK)
		wire.box(post+Vector3(side*1.441,1.201,.0),Vector3(.018,2.402,.068),MILK)
	wire.box(post+Vector3(0,2.397,0),Vector3(2.882,.022,.068),MILK)
	if central:
		solid(at+Vector3(1.419,.628,0),Vector3(.286,1.256,.771),"")
		return
	# Outside the five developed negatives, an indexed office travels
	# behind the safety pane. The fixed pane owns the collision.
	var cassette=Node3D.new()
	cassette.name="Cassette"; room.add_child(cassette)
	var space=Carbon.new()
	space.stock=stock
	space.panes=panes
	space.module(cassette,sash+Vector3.RIGHT*.506,-PI*.5,9)
	space.module(cassette,sash+Vector3.RIGHT*.506,-PI*.5,10,true)
	var lamp=Refund.bulb(room,post+Vector3.UP*2.37,4.1,"c0e5ea")
	lamp.light_energy=1.34

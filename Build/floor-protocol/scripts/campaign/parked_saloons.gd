extends "res://scripts/campaign/residential_mesh.gd"
## Six abandoned cars share the installed saloon and contact shadows.
## Without the optional game data, share a locally pressed body instead.
## Keep the shell, four static bodies and contact shadows on one parking root.
const Stock=preload("res://scripts/campaign/street_coachwork.gd")
const Wear=preload("res://scripts/campaign/curbside_wear.gd")
const SIDE=Basis(Vector3.BACK,-PI*.5)
const Street=preload("res://scripts/campaign/street_visibility.gd")
const END=Basis(Vector3.RIGHT,PI*.5)
const BLACK=Color("1e2222")
const TYRE=Color("323639")
const CHROME=Color("cecac0")
const NAVY=Color("22507c")
const RUBY=Color("a62019")
const AMBER=Color("e79029")
const LACQUER=Color.WHITE
const ARCH=.313
const FRONT=1.193
const REAR=-1.246
const PANE=5
const OCCLUSION=6
# Install runs before physics. Use the *finished* lots, not imported lawn
# heights. The two middle stripes of B03/Lines_01 run 1.420 m west over
# 4.787 m south. Centre the car between them, 60 cm down the bay so its
# rear clears the raised diner terrace. All four tyres land on the
# measured B03/Asphalt/AssetCollision plane (-5.6595 mm).
const DINER_PARK=Vector3(-7.9443,-.0056595,9.7593)
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
# The south plaza (Outer.south) is level at 0 from z=64.76 to 91.76.
const CONTACT_Y=[-.16,-.16,.155,0.,-.16,-.16]
const FLEET=["槐A·37K01","槐B·69411","槐A·08J74","槐A·10762","槐C·63418","槐B·5N282"]
const CURB=["bwcdiligence","bwckoerier","bwc360","bwckoerier","bwcdiligence","bwc360"]
const FINISHES=["869ba5","6a4543","dad4bb","435358","4f746c","9b8f76"]

static func install(map: Node3D):
	var pool={}
	var trims={}
	var wear=Wear.new() if map.get_meta("layout_revision","")=="huaiyin-v6" else null
	var casting: ArrayMesh
	for key in CURB:
		if pool.has(key): continue
		var stock=Stock.new(key)
		pool[key]=stock
		var detail=new()
		if stock.scene:
			detail.contact_patch(false,stock.footprint())
			trims[key]=detail.bake()
		elif not casting:
			var body=new()
			body.shell()
			body.cabin()
			body.wheels(detail)
			detail.fittings()
			detail.contact_patch()
			casting=body.bake()
			trims["local"]=detail.bake()
	for i in 6:
		var slot=map.get_node_or_null("Decoration/FEATURE-"+str(i+1))
		if not slot or not slot.has_node("NormalCar1") or slot.has_node("Saloon"): continue
		var source=slot.get_node("NormalCar1")
		# Move the original static bodies with their replacement shell.
		if i==0 and map.has_node("Buildings/B03"):
			var lot=Frame.relative(map,map.get_node("Buildings/B03"))
			var bay=Transform3D(Basis(Vector3.UP,atan2(-1.42,4.787)),DINER_PARK)
			slot.transform=Frame.relative(map,slot.get_parent()).affine_inverse()*lot*bay
		else:
			slot.position.y=CONTACT_Y[i]
		for n in slot.get_children():
			if n is MeshInstance3D and str(n.name).begins_with("NormalCar1"): n.hide()
		var stock=pool[CURB[i]]
		if stock.scene:
			var saloon=stock.mount(slot,Color(FINISHES[i]),source.layers)
			if i==3 and stock.model=="bwckoerier": pressed_covers(saloon)
		Stock.registration(slot,FLEET[i],stock.scene!=null,source.layers)
		# B03 already has painted bays and scuffs in its own parking sheet.
		if wear and i>0:
			var feet=stock.footprint() if stock.scene else Vector3(.69,REAR,FRONT)
			wear.fit(slot,i+1,Frame.relative(map,slot).origin,feet,source.layers)
		var brightwork=trims[stock.model if stock.scene else "local"]
		for part in [null if stock.scene else casting,brightwork]:
			if not part: continue
			var shape=MeshInstance3D.new()
			shape.name="Saloon" if part==casting else "Hardware"
			shape.layers=source.layers
			shape.mesh=part
			if part==casting:
				var enamel=casting.surface_get_material(0).duplicate()
				enamel.set_shader_parameter("finish",Color(FINISHES[i]))
				shape.set_surface_override_material(0,enamel)
				Street.landmark(shape)
			else:
				Street.detail(shape,24.)
				shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			slot.add_child(shape)

# The fourth parked wagon has closed, perforated steel covers. Keep the
# factory badge, vents, axle pivots and all LODs. Only these four wheels
# use the darker stamp, not the shared material or the customer's paint.
static func pressed_covers(saloon: Node3D):
	var stock=saloon.get_node("FL").get_active_material(0) as ShaderMaterial
	var cover=ShaderMaterial.new()
	cover.shader=preload("res://shaders/kerb_wheel.gdshader")
	cover.set_shader_parameter("atlas",stock.get_shader_parameter("atlas"))
	for wheel in Stock.WHEELS:
		saloon.get_node(wheel).material_override=cover
	var satin=Stock.Paint.pigment({"rim":"7b838c","rim_finish":"satin"},true)
	saloon.get_node("Distant").set_instance_shader_parameter("rim_coat",satin)

func bake() -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for finish in sections:
		var st=sections[finish]
		st.set_material(coating(finish)); st.commit(mesh)
	return mesh

func coating(finish: int):
	if finish==PAINT:
		var body=ShaderMaterial.new()
		body.shader=preload("res://shaders/carriage_paint.gdshader")
		body.set_shader_parameter("marks",preload("res://assets/fieldwork/old_zinc.png"))
		body.set_shader_parameter("dust",preload("res://assets/fieldwork/rain_limewash.png"))
		return body
	if finish==PANE:
		var seal=ShaderMaterial.new()
		seal.shader=preload("res://shaders/saloon_glass.gdshader")
		seal.set_shader_parameter("mist",preload("res://assets/fieldwork/carriage_condensation.png"))
		return seal
	if finish==OCCLUSION:
		var contact=StandardMaterial3D.new()
		contact.vertex_color_use_as_albedo=true
		contact.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		contact.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		contact.cull_mode=BaseMaterial3D.CULL_DISABLED
		return contact
	var m=surface(METAL if finish==CLOTH else finish)
	if finish==CLOTH:
		m.albedo_texture=preload("res://assets/fieldwork/vulcanite.png")
		m.metallic=0.
		m.uv1_triplanar=true
		m.albedo_color=Color(2.8,2.78,2.76)
		m.uv1_scale=Vector3.ONE*2.12
		m.roughness=.75
	return m

# Panels are drawn from either side of the centreline with an explicit
# outside. The ridges on the bonnet have a common normal, doors get a crease.
func panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,out: Vector3,tint=LACQUER,finish=PAINT):
	use(finish)
	var n=(b-a).cross(d-a).normalized()
	if n.dot(out)<0.: n=-n
	var k=count
	for v in [a,b,c,d]: point(v,n,tint)
	if (b-a).cross(d-a).dot(n)<0.:
		tri(k,k+1,k+2); tri(k,k+2,k+3)
	else:
		tri(k,k+2,k+1); tri(k,k+3,k+2)

func side_line(z: float) -> float:
	return .805-.046*smoothstep(1.76,2.12,absf(z))-.033*smoothstep(1.62,2.12,z)

func arch_y(z: float) -> float:
	var space=minf(absf(z-REAR),absf(z-FRONT))
	return .256+sqrt(maxf(0.,ARCH*ARCH-space*space)) if space<=ARCH+.0001 else .166

func sill(z: float,x: int) -> Array:
	var h=arch_y(z)
	var w=side_line(z)
	var belt=.767-.1*smoothstep(.86,2.105,z)-.025*smoothstep(1.25,2.105,-z)
	return [Vector3(x*(w-.047),h,z),Vector3(x*w,h+.056,z),
		Vector3(x*(w+.004),belt-.104,z),Vector3(x*w,belt-.05,z),
		Vector3(x*(w-.038),belt,z),Vector3(x*(w-.105),belt+.005,z),
		Vector3(0,belt+.016,z)]

func shell(saloon_front:=true):
	use(PAINT)
	var stations=[-2.104,-2.048,-1.853,-1.58,-.9,-.42,0.,.41,.852,1.55,1.8,1.996,2.105]
	for z in [FRONT,REAR]:
		stations.append(z-ARCH-.014)
		for j in 17: stations.append(z-ARCH*cos(j*PI/16.))
		stations.append(z+ARCH+.014)
		# The short-nose cab supplies two separate front tubs around its
		# footwells. Do not carry the saloon's full-width well through them.
		if saloon_front or z==REAR:
			box(Vector3(0,.365,z),Vector3(1.345,.4,.63),BLACK,CLOTH)
	stations.sort()
	for x in [-1,1]:
		var prev=[]
		for z in stations:
			var edge=sill(z,x)
			if not prev.is_empty():
				for j in edge.size()-1:
					# Keep the painted shoulder up to the inner door seal.
					# Only the saloon has a solid deck to the centreline.
					if not saloon_front and j==5 and prev[0].z>=0. and z<=1.55: continue
					var out=Vector3(x if j<=3 else 0,1. if j>=3 else 0.,0)
					panel(prev[j],prev[j+1],edge[j+1],edge[j],out)
			prev=edge
		for z in [2.105,-2.104]:
			var edge=sill(z,x)
			var mid=Vector3(0,edge[0].y,z)
			var n=Vector3.BACK*signf(z)
			for j in 4:
				var other=Vector3(0,edge[j+1].y,z)
				if j==3: other=edge[6]
				panel(edge[j],edge[j+1],other,mid,n)
				mid=other
	for side in [-1,1]:
		var tread=Vector3(0,.285,side*2.041)
		soft(tread,Vector3(1.552,.182,.161),.061,BLACK,CLOTH,Basis.IDENTITY,.027)
		soft(tread+Vector3.UP*.039,Vector3(1.558,.042,.176),.072,CHROME,METAL)
		soft(tread+Vector3(0,0,.101*side),Vector3(.431,.028,.129),.012,NAVY,GLAZE,END)
	# Undertray excludes the four wheel arches.
	box(Vector3(0,.211,0),Vector3(1.49,.09,1.856),BLACK,CLOTH)
	if saloon_front: box(Vector3(0,.396,0),Vector3(1.245,.20,4.124),BLACK,CLOTH)
	for x in [-1,1]:
		soft(Vector3(x*.788,.21,-.028),Vector3(.066,.072,1.817),.022,BLACK,CLOTH)
		soft(Vector3(x*.808,.47,-.036),Vector3(.019,.048,1.771),.006,BLACK,CLOTH)
		if saloon_front:
			var head=Vector3(.496*x,.536,2.092)
			soft(head,Vector3(.432,.043,.162),.027,BLACK,CLOTH,END)
			soft(head+Vector3.BACK*.014,Vector3(.407,.042,.138),.023,IVORY,GLAZE,END)
			soft(head+Vector3(.163*x,0,.02),Vector3(.083,.042,.137),.017,AMBER,GLAZE,END)
		var tail=Vector3(x*.494,.59,-2.106)
		soft(tail,Vector3(.459,.025,.19),.033,BLACK,CLOTH,END)
		soft(tail+Vector3.FORWARD*.012,Vector3(.426,.031,.164),.033,RUBY,GLAZE,END)
		soft(tail+Vector3(.146*x,.036,-.02),Vector3(.141,.031,.065),.014,AMBER,GLAZE,END)
		soft(tail+Vector3(-.156*x,.036,-.02),Vector3(.094,.031,.065),.014,IVORY,GLAZE,END)
	if saloon_front:
		soft(Vector3(0,.536,2.106),Vector3(.532,.03,.185),.042,CHROME,METAL,END)
		soft(Vector3(0,.536,2.118),Vector3(.506,.033,.153),.033,BLACK,CLOTH,END)

func cabin():
	# Folded C pillars, swept windscreen, shouldered roof and raised trim.
	soft(Vector3(0,1.169,-.239),Vector3(1.252,.076,1.308),.111,LACQUER,PAINT,Basis.IDENTITY,.025)
	for x in [-1,1]:
		var out=Vector3.RIGHT*x
		var foot=Vector3(.758*x,.765,-1.335)
		var ridge=Vector3(.602*x,1.172,-.833)
		var post=Vector3(.602*x,1.172,.355)
		var tip=Vector3(.758*x,.765,.954)
		panel(foot,ridge,post,tip,out,BLACK,PANE)
		panel(foot,ridge,Vector3(0,1.178,-.865),Vector3(0,.772,-1.4),Vector3.FORWARD,BLACK,PANE)
		panel(tip,post,Vector3(0,1.178,.389),Vector3(0,.765,1.01),Vector3.BACK,BLACK,PANE)
		rod(post,tip,.031,LACQUER,PAINT,12)
		rod(ridge,post,.036,LACQUER,PAINT,12)
		rod(foot,tip,.018,BLACK,CLOTH,10)
		panel(foot+out*.003,ridge+out*.012,ridge+Vector3(.011*x,0,.161),foot+Vector3(.002*x,0,.239),out)
		rod(foot,ridge,.037,LACQUER,PAINT,12)
		rod(foot+Vector3.BACK*.24,ridge+Vector3.BACK*.16,.019,BLACK,CLOTH)
		panel(Vector3(x*.769,.765,-.189),Vector3(x*.613,1.15,-.22),
			Vector3(x*.613,1.15,-.128),Vector3(x*.769,.765,-.113),out,BLACK,CLOTH)
		rod(Vector3(x*.758,.766,-1.34),Vector3(0,.779,-1.395),.017,BLACK,CLOTH)
		rod(Vector3(x*.758,.766,.954),Vector3(0,.767,1.01),.017,BLACK,CLOTH)
		rod(Vector3(.757*x,.785,.67),Vector3(.841*x,.85,.682),.023,BLACK,CLOTH)
		soft(Vector3(.853*x,.854,.678),Vector3(.145,.107,.081),.039,BLACK,CLOTH,Basis.IDENTITY,.026)
		soft(Vector3(.853*x,.854,.639),Vector3(.118,.01,.078),.028,CHROME,METAL,END)

func wheels(detail,front_left_removed:=false):
	for x in [-1,1]:
		var face=SIDE if x==1 else Basis(Vector3.BACK,PI*.5)
		for z in [REAR,FRONT]:
			if front_left_removed and x>0 and z==FRONT: continue
			var hub=Vector3(.69*x,.264,z)
			turn(hub,[Vector2(.154,-.094),Vector2(.236,-.086),Vector2(.264,-.064),
				Vector2(.264,.061),Vector2(.252,.08),Vector2(.215,.098),Vector2(.171,.099),Vector2(.157,.078)],TYRE,CLOTH,28,face)
			turn(hub,[Vector2(.169,.08),Vector2(.175,.099),Vector2(.167,.105),
				Vector2(.161,.104),Vector2(.146,.073),Vector2(.074,.091),Vector2(.041,.107),
				Vector2(0,.106)],Color("9a978c"),METAL,24,face)
			detail.spokes(hub,face)

func spokes(hub: Vector3,face: Basis):
	pose=Transform3D(face,hub)
	for i in 10:
		var angle=Basis(Vector3.UP,i*TAU/10.)
		var spoke=angle*Basis(Vector3.RIGHT,.09)
		soft(angle*Vector3(0,.094,.105),Vector3(.024,.018,.112),.01,CHROME,METAL,spoke)
		if i%2==0:
			rod(angle*Vector3(0,.099,.044),angle*Vector3(0,.119,.044),.009,BLACK,CLOTH,6)
	turn(Vector3.ZERO,[Vector2(.205,.095),Vector2(.206,.099),Vector2(.202,.1)],BLACK,CLOTH,28)
	pose=Transform3D.IDENTITY

func contact_patch(front_left_removed:=false,feet:=Vector3(.69,REAR,FRONT)):
	use(OCCLUSION)
	# One transparent surface, feathered at the outer edge. Keep the
	# pavement texture and any shadow from a nearby light visible through it.
	for x in [-1,0,1]:
		for z in ([feet.y,feet.z] if x else [0.]):
			if front_left_removed and x>0 and z==feet.z: continue
			var center=Vector3(x*feet.x,.005 if x else .003,z)
			var span=Vector3(.186,0,.274) if x else Vector3(1.035,0,2.46)
			var base=count
			point(center,Vector3.UP,Color(.006,.004,.002,.91 if x else .76))
			for j in 25:
				var angle=j*TAU/24.
				var u=Vector3(cos(angle),0,sin(angle))
				if not x:
					u.x=signf(u.x)*sqrt(absf(u.x))
					u.z=signf(u.z)*sqrt(absf(u.z))
				point(center+u*span*.53,Vector3.UP,Color(.006,.004,.002,.64 if x else .56))
				point(center+u*span,Vector3.UP,Color(.006,.004,.002,0.))
				if j:
					tri(base,count-4,count-2)
					tri(count-4,count-3,count-2); tri(count-2,count-3,count-1)

func fittings():
	for x in [-1,1]:
		var face=SIDE if x==1 else Basis(Vector3.BACK,PI*.5)
		for z in [REAR,FRONT]:
			var arc=[]
			for j in 17:
				var a=PI*j/16.
				arc.append(Vector3(x*.772,.27+.319*sin(a),z+.319*cos(a)))
			tube(arc,.014,BLACK,CLOTH)
		for pair in [[-.896,-.986],[-.198,-.18],[.733,.835]]:
			tube([Vector3(.805*x,.216,pair[0]),Vector3(.812*x,.651,pair[1]),Vector3(.805*x,.719,pair[1]+.012),Vector3(.768*x,.766,pair[1]+.015)],.0033,BLACK,CLOTH)
		for z in [-.802,-.015]:
			soft(Vector3(x*.81,.628,z),Vector3(.063,.015,.183),.023,BLACK,CLOTH,face)
			soft(Vector3(x*.831,.641,z),Vector3(.022,.025,.153),.01,CHROME,METAL,face)
		tube([Vector3(.767*x,.775,-1.316),Vector3(.767*x,.775,.925)],.0067,CHROME,METAL)
		for y in [.481,.517,.566,.592]:
			rod(Vector3(x*.306,y,2.127),Vector3(x*.614,y,2.127),.0023,Color("d6cebe"),GLAZE,6)
			rod(Vector3(x*.627,y,2.135),Vector3(x*.691,y,2.135),.0026,Color("bd6520"),GLAZE,6)
		for i in 16:
			var at=Vector3(x*(.307+.02*i),.535,2.13)
			rod(at-Vector3.UP*.061,at+Vector3.UP*.061,.003,CHROME,METAL,6)
		for i in 4:
			var y=.536+(.5-i/3.)*.118
			rod(Vector3(.234*x,y,2.139),Vector3(0,y,2.139),.0065,CHROME,METAL,8)
		for j in 2:
			var y=.54+j*.057
			rod(Vector3(.307*x,y,-2.135),Vector3(.7*x,y,-2.135),.004,Color("68231d"),GLAZE)
		# A pair of parked wipers rest against the bevel of the windscreen.
		var toe=Vector3(.249*x,.782,1.003)
		var tip=Vector3(.249*x-.024,.829,.919)
		rod(toe+Vector3(.231,0,-.01),tip,.008,BLACK,CLOTH)
		rod(tip+Vector3(.223,0,-.014*x),tip+Vector3(-.223,0,.014*x),.012,BLACK,CLOTH)
	for i in [-1,1]:
		# Raised rim and the fasteners catch a passing torch.
		pose=Transform3D(Basis(Vector3.UP,0 if i==1 else PI),Vector3(0,.286,2.159*i))
		for y in [-.056,.056]: rod(Vector3(-.197,y,0),Vector3(.197,y,0),.002,CHROME,METAL,6)
		for x in [-.201,.201]:
			rod(Vector3(x,-.052,0),Vector3(x,.052,0),.002,CHROME,METAL,6)
			rod(Vector3(x*.94,0,0),Vector3(x*.94,0,.004),.006,CHROME,METAL,8)
		badge(i)
	pose=Transform3D.IDENTITY

func badge(side: int):
	pose.origin=Vector3(0,.536 if side==1 else .615,2.151 if side==1 else -2.127)
	rod(Vector3.FORWARD*.007,Vector3.ZERO,.047,CHROME,METAL,18)
	rod(Vector3.ZERO,Vector3.BACK*.004,.04,BLACK,CLOTH,18)
	tube([Vector3(-.026,.018,.008),Vector3(0,-.016,.008),Vector3(.026,.018,.008)],.005,CHROME,METAL)

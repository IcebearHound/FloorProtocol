extends Node3D
## The house tells time from the same public snapshot as the phone. No extra
## quest flags, recorded inputs or save migration for a visual discovery.
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const PRINT=preload("res://shaders/home_ferry.gdshader")
const LINEN=preload("res://shaders/home_linen.gdshader")
const SUNPRINT=preload("res://shaders/home_sunprint.gdshader")
const TYPE=preload("res://assets/fonts/汇文明朝体.otf")
const DIGITS=preload("res://assets/fonts/Oswald-Variable.ttf")
const NOTES=["出门记得收衣服","衣服收进来了","谁的白衬衫？","拿灯照照那幅画","船还在等我。","别回头。"]
const INK=Color("282823")
const OXIDE=Color("ae3423")
const CREAM=Color("ffefd0")

var layer: int
var wood=paint(Color("543729"))
var brass=paint(Color("c59051"),.45)
var paper=paint(CREAM)
var red=paint(OXIDE)
var ink=paint(INK)
var ferry=ShaderMaterial.new()
var cloth=ShaderMaterial.new()
var pools=[]
var reflection: SpotLight3D
var picture: MeshInstance3D
var page: Label3D
var note: Label3D
var hour_hand: Node3D
var minute_hand: Node3D
var clocks=[]
var previous_time=-1
var previous_day=0
var donated=false
var answered=false
var beam=0.0

static func paint(color: Color,rough=.83) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=color; m.roughness=rough
	return m

func pivot(parent: Node3D,key: String,at: Vector3,yaw=0.0) -> Node3D:
	var n=Node3D.new()
	n.name=key; n.position=at; n.rotation.y=yaw
	parent.add_child(n)
	return n

func part(parent: Node3D,shape: Mesh,at: Vector3,material: Material) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.mesh=shape; n.position=at; n.material_override=material
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers=layer; n.visibility_range_end=18
	parent.add_child(n)
	return n

func box(parent: Node3D,at: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var mesh=BoxMesh.new(); mesh.size=size
	return part(parent,mesh,at,material)

func disc(parent: Node3D,z: float,radius: float,depth: float,material: Material) -> MeshInstance3D:
	var mesh=CylinderMesh.new()
	mesh.top_radius=radius; mesh.bottom_radius=radius; mesh.height=depth
	mesh.radial_segments=56; mesh.rings=0
	var n=part(parent,mesh,Vector3(0,0,z),material)
	n.rotation.x=PI*.5
	return n

func letters(parent: Node3D,at: Vector3,text: String,height: float,color: Color,font: Font=TYPE) -> Label3D:
	var n=Label3D.new()
	n.position=at; n.text=text; n.font=font; n.font_size=72
	n.pixel_size=height/72.; n.modulate=color; n.outline_size=0
	n.shaded=true; n.double_sided=false; n.layers=layer
	n.visibility_range_end=11; n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

func install(mask: int,visual: Node3D):
	layer=mask
	ferry.shader=PRINT; cloth.shader=LINEN
	hang_print()
	hang_page()
	hang_clock()
	stair_edges()
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		var key=str(mesh.get_meta("source_node",mesh.name))
		if key.begins_with("Alarm_clock"): clock_display(mesh,key=="Alarm_clock_01_001")
	# Each rod clears the original lintel. Leave the bathroom sash, the two
	# emergency-board jambs, and the sightline to the yard unobstructed.
	curtains(Vector3(-7.353,6.435,-1.132),PI/2,1.186,1.718,.285)
	curtains(Vector3(-5.309,6.50,4.821),PI,1.887,2.535,.405)
	curtains(Vector3(1.726,6.34,-6.61),0,1.702,1.763,.397)
	curtains(Vector3(1.737,6.50,7.137),PI,2.033,2.30,.385)
	curtains(Vector3(2.615,3.246,7.109),PI,4.728,2.610,.54)
	curtains(Vector3(5.64,3.246,.772),-PI/2,4.737,2.610,.508)
	morning_light()

func hang_print():
	# The original west wall slopes inward by 35 mm per metre of height.
	var frame=pivot(self,"Ferry",Vector3(-7.405,5.835,.905),PI/2)
	frame.rotation.x=.035
	box(frame,Vector3(0,0,.021),Vector3(1.789,.848,.065),wood)
	box(frame,Vector3(0,0,.054),Vector3(1.733,.792,.005),brass)
	box(frame,Vector3(0,0,.058),Vector3(1.713,.772,.004),paper)
	var sheet=QuadMesh.new(); sheet.size=Vector2(1.521,.69)
	picture=part(frame,sheet,Vector3(.064,0,.063),ferry)
	letters(frame,Vector3(-.776,.093,.066),"槐\n荫\n渡",.062,INK)
	box(frame,Vector3(-.776,-.113,.064),Vector3(.057,.057,.006),red)
	letters(frame,Vector3(-.776,-.112,.07),"渡",.043,CREAM)

func hang_page():
	var leaf=pivot(self,"DryingList",Vector3(-5.398,5.548,-1.828))
	leaf.rotation.z=-.024
	box(leaf,Vector3(0,0,.011),Vector3(.404,.567,.022),wood)
	box(leaf,Vector3(0,-.027,.026),Vector3(.375,.48,.021),paper)
	box(leaf,Vector3(0,.197,.033),Vector3(.389,.104,.027),red)
	box(leaf,Vector3(0,-.136,.039),Vector3(.332,.004,.003),red)
	letters(leaf,Vector3(0,.198,.049),"槐 荫  ·  值 日",.043,CREAM)
	page=letters(leaf,Vector3(0,.011,.041),"01",.266,OXIDE,DIGITS)
	note=letters(leaf,Vector3(0,-.198,.042),NOTES[0],.037,INK)
	for side in [-1,1]:
		box(leaf,Vector3(.08*side,.328,.015),Vector3(.004,.246,.006),ink).rotation.z=side*.705
		disc(leaf,.048,.014,.009,brass).position=Vector3(side*.16,.234,.048)
	disc(leaf,.024,.016,.032,ink).position.y=.422

func hang_clock():
	var rim=pivot(self,"TelephoneClock",Vector3(1.101,2.381,1.537),PI/2)
	disc(rim,.047,.265,.093,wood)
	disc(rim,.095,.24,.013,brass)
	disc(rim,.103,.228,.009,paper)
	var ticks=MultiMesh.new()
	ticks.transform_format=MultiMesh.TRANSFORM_3D
	var mark=BoxMesh.new(); mark.size=Vector3(.004,.016,.003)
	ticks.mesh=mark; ticks.instance_count=60
	for i in 60:
		var rot=Basis(Vector3.BACK,i*TAU/60.)
		var scale_mark=Vector3(2.4,1.9,1) if i%5==0 else Vector3.ONE
		ticks.set_instance_transform(i,Transform3D(rot.scaled_local(scale_mark),rot*Vector3(0,.204,.11)))
	var marks=MultiMeshInstance3D.new()
	marks.multimesh=ticks; marks.layers=layer; marks.material_override=ink
	marks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; marks.visibility_range_end=18
	rim.add_child(marks)
	for i in 4:
		letters(rim,Vector3(0,.153,.115).rotated(Vector3.FORWARD,i*PI/2),str([12,3,6,9][i]),.052,INK,DIGITS)
	hour_hand=pivot(rim,"Hour",Vector3(0,0,.122))
	minute_hand=pivot(rim,"Minute",Vector3(0,0,.134))
	box(hour_hand,Vector3(0,.04,0),Vector3(.017,.144,.008),ink)
	box(minute_hand,Vector3(0,.072,0),Vector3(.011,.21,.008),ink)
	disc(rim,.145,.019,.016,red)

func clock_display(mesh: MeshInstance3D,flat: bool):
	# Cover just the baked display. Preserve the authored case and its buttons.
	var tr=global_transform.affine_inverse()*mesh.global_transform
	var face=pivot(self,"Alarm",tr.origin)
	face.basis=tr.basis.orthonormalized()*Basis(Vector3.RIGHT,PI/2-(0.0 if flat else .156))
	face.position+=face.basis.z*(.074 if flat else .070)+Vector3.UP*(0.0 if flat else .002)
	box(face,Vector3.ZERO,Vector3(.232,.102,.005),ink)
	var led=letters(face,Vector3(0,0,.006),"08:00",.074,Color("f16243"),DIGITS)
	led.shaded=false; clocks.append(led)

func stair_edges():
	# Both runs in Huaiyin v6 have a 284.5 mm going. The final landing is
	# shallower. Two instanced meshes, no extra collision on the climb.
	var bronze=paint(Color("856543"),.58)
	var luminous=paint(Color("b6b090"))
	luminous.emission_enabled=true; luminous.emission=Color("86b9a5")
	luminous.emission_energy_multiplier=.075
	for inlay in [false,true]:
		var strips=MultiMesh.new()
		strips.transform_format=MultiMesh.TRANSFORM_3D
		var profile=BoxMesh.new()
		profile.size=Vector3(.025,.009,.104) if inlay else Vector3(.046,.014,1.124)
		strips.mesh=profile; strips.instance_count=32 if inlay else 16
		for i in 16:
			var lower=i<8
			var x=.891-.28445*i if lower else -1.1+.2845*(i-8)
			var y=.474+.2094*(i+1) if i<15 else 3.797
			var center=Vector3(x+(-.018 if lower else .018),y+.002,.172 if lower else 1.454)
			if inlay:
				for j in 2:
					strips.set_instance_transform(2*i+j,Transform3D(Basis.IDENTITY,center+Vector3(0,.007,.468 if j else -.468)))
			else: strips.set_instance_transform(i,Transform3D(Basis.IDENTITY,center))
		var run=MultiMeshInstance3D.new()
		run.multimesh=strips; run.layers=layer; run.material_override=luminous if inlay else bronze
		run.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; run.visibility_range_end=15
		add_child(run)

func curtains(at: Vector3,yaw: float,width: float,height: float,panel: float):
	var rod=pivot(self,"Linen",at,yaw)
	var length=width+.071
	var pole=CylinderMesh.new()
	pole.top_radius=.021; pole.bottom_radius=.021; pole.height=length; pole.radial_segments=12; pole.rings=0
	part(rod,pole,Vector3.ZERO,wood).rotation.z=PI/2
	for direction in [-1,1]:
		var edge=direction*length*.5
		var finial=SphereMesh.new(); finial.radius=.033; finial.height=.066; finial.radial_segments=12; finial.rings=6
		part(rod,finial,Vector3(edge,0,0),brass)
		box(rod,Vector3(edge-direction*.028,.003,-.092),Vector3(.021,.024,.189),brass)
		var surface=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		const NX=40
		const NY=22
		for row in NY+1:
			var t=float(row)/NY
			var gather=smoothstep(0.0,.62,t)*(1.-smoothstep(.62,1.,t))
			var spread=panel*(1.-.69*gather)
			for col in NX+1:
				var u=float(col)/NX
				var phase=u*TAU*4.+.96*sin(t*6.+2.*u)
				var fold=cos(phase)
				var x=direction*(width*.5-(u-.19)*spread+.021*sin(t*4.))
				var y=-height*t-.013+.012*cos(phase*.53)*t
				var z=.018+.028*fold*(1.-.41*gather)+.042*sin(t*PI)+t*.026*u
				surface.set_uv(Vector2(u,t))
				surface.set_color(Color(.57+.43*fold,1,1))
				surface.set_normal(Vector3(-direction*.76*sin(phase),.08,1).normalized())
				surface.add_vertex(Vector3(x,y,z))
				if col==0 or row==0: continue
				var k=row*(NX+1)+col
				for index in [k-NX-2,k-NX-1,k,k-NX-2,k,k-1]:
					surface.add_index(index)
		var panel_mesh=part(rod,surface.commit(),Vector3.ZERO,cloth)
		panel_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

func pool(at: Vector3,size: Vector2,rotation_radians: Vector3,slope: float,amount: float):
	var sheet=QuadMesh.new(); sheet.size=size
	var shader=ShaderMaterial.new(); shader.shader=SUNPRINT
	shader.set_shader_parameter("slope",slope)
	var sun=part(self,sheet,at,shader); sun.rotation=rotation_radians
	pools.append([sun,shader,amount])

func morning_light():
	# Window-leak bounce falls back onto the print. Exterior sunlight is
	# deliberately masked out of this shell, including on Compatibility.
	reflection=SpotLight3D.new(); reflection.name="WestBounce"
	add_child(reflection)
	reflection.spot_angle=78.; reflection.spot_attenuation=1.23; reflection.spot_angle_attenuation=.5
	reflection.light_bake_mode=Light3D.BAKE_DISABLED
	reflection.light_cull_mask=layer; reflection.light_specular=.05; reflection.light_energy=0.
	pool(Vector3(-4.488,5.25,-1.824),Vector2(3.06,2.8),Vector3.ZERO,.52,.31)
	pool(Vector3(-4.06,3.81,-.364),Vector2(3.37,2.46),Vector3(-PI/2,0,0),-.336,.15)
	pool(Vector3(3.55,.486,.49),Vector2(4.79,4.10),Vector3(-PI/2,0,0),.43,.16)

func daylight(night: bool,hour: int,windows: Array):
	var morning=1.-smoothstep(8.,13.,hour)
	var late=smoothstep(14.,18.,hour)
	var clear=(1.-late*.7) if not night else 0.
	var warmth=morning+.84*late
	var tint=Color("dbe8ff").lerp(Color("ffca91"),warmth)
	for light in windows:
		light.visible=not night
		light.light_energy=clear*(1.31 if light.position.y>4 else 1.13)
		light.light_color=tint
	# The west window catches the street light. Keep a short, grazing
	# reflection on the exit, never a room-wide fill or a switched bulb.
	reflection.position=Vector3(-6.97,5.76,-.81) if night else Vector3(-5.81,5.98,-1.064)
	reflection.look_at(to_global(Vector3(-6.32,5.18,-1.79) if night else Vector3(-7.23,5.05,.674)))
	reflection.spot_range=2.35 if night else 4.07
	reflection.light_energy=.104 if night else clear*(.75+.45*morning)
	reflection.light_color=Color("6f96c3") if night else tint
	cloth.set_shader_parameter("night",night)
	cloth.set_shader_parameter("daylight",clear*(.41+.24*morning))
	for item in pools:
		item[1].set_shader_parameter("night",night)
		item[1].set_shader_parameter("strength",item[2]*(.105 if night else clear*(.33+.67*morning)))
		item[1].set_shader_parameter("hour",1.-morning)

func sync(view: Dictionary,night: bool,powered: bool,windows: Array,player):
	var day=clampi(int(view.get("day",1)),1,NOTES.size())
	var saved=view.get("evidence",{}).has("line_brake")
	var gave=view.get("five_day",{}).get("branches",{}).get("donation","")=="donate"
	if day!=previous_day or gave!=donated or saved!=answered:
		previous_day=day; donated=gave; answered=saved
		ferry.set_shader_parameter("day",day)
		ferry.set_shader_parameter("canvas",donated)
		ferry.set_shader_parameter("answered",answered)
		page.text="%02d"%day
		note.text="两个人，都到了。" if saved else NOTES[day-1]
	var minute=Clock.minutes(view)
	var signature=minute*4+int(night)*2+int(powered)
	if signature!=previous_time:
		previous_time=signature
		var hours=minute/60; var minutes=minute%60
		var time="%02d:%02d"%[hours,minutes]
		hour_hand.rotation.z=-TAU*(hours+minutes/60.)/12.
		minute_hand.rotation.z=-TAU*minutes/60.
		for led in clocks:
			led.text=time; led.visible=powered
		daylight(night,hours,windows)
	var strength=0.0
	if day>=4 and not answered and is_instance_valid(player) and is_instance_valid(player.lamp) and player.lamp.is_visible_in_tree():
		var to_picture=picture.global_position-player.lamp.global_position
		if to_picture.length_squared()<19. and to_picture.dot(picture.global_basis.z)<0.:
			# Attenuate with the real cone, not a crosshair ray from the eye.
			var alignment=-player.lamp.global_basis.z.dot(to_picture.normalized())
			strength=smoothstep(cos(deg_to_rad(player.lamp.spot_angle)),.94,alignment)
	if absf(beam-strength)>.002:
		beam=strength; ferry.set_shader_parameter("beam",beam)

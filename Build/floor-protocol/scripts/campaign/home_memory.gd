extends Node3D
## The house tells time from the same public snapshot as the phone. No extra
## quest flags, recorded inputs or save migration for a visual discovery.
const PRINT=preload("res://shaders/home_ferry.gdshader")
const LINEN=preload("res://shaders/home_linen.gdshader")
const SPRIGS=preload("res://assets/night_round/swallow_linen.png")
const Ties=preload("res://scripts/campaign/curtain_ties.gd")
const SUNPRINT=preload("res://shaders/home_sunprint.gdshader")
const MOTES=preload("res://shaders/window_dust.gdshader")
const TYPE=preload("res://assets/fonts/汇文明朝体.otf")
const DIGITS=preload("res://assets/fonts/Oswald-Variable.ttf")
const NOTES=["出门记得收衣服","衣服收进来了","谁的白衬衫？","拿灯照照槐荫渡","船还在等我。","别回头。"]
const INK=Color("282823")
const OXIDE=Color("ae3423")
const CREAM=Color("ffefd0")
const CLOCK_RADIUS=.265

var street: Node3D
var lodgings: Node3D
var layer: int
var wood=paint(Color("543729"))
var brass=paint(Color("c59051"),.45)
var paper=paint(CREAM)
var red=paint(OXIDE)
var ink=paint(INK)
var ferry=ShaderMaterial.new()
var landing=preload("res://scripts/campaign/clothesline.gd").new()
var photograph: MeshInstance3D
var linen={}
var mirrors={}
var sky_in_glass=Vector3.ZERO
var sky_revision=0
var pools=[]
var dust={}
var apertures=preload("res://scripts/campaign/home_apertures.gd").new()
var west: SpotLight3D
var dining: SpotLight3D
var patio: SpotLight3D
var garage: SpotLight3D
var shutter: Node3D
var opened=-1.
var spill=0.
var screens={}
var patio_patched=false
var picture: MeshInstance3D
var page: Label3D
var note: Label3D
var hour_hand: Node3D
var minute_hand: Node3D
var second_hand: Node3D
var bezel: Array[MeshInstance3D]=[]
var enamel=ShaderMaterial.new()
var dial_marks=Vector2i(-1,-1)
var clocks=[]
var kitchen: Label3D
var previous_time=-1
var previous_weather=""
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

func install(mask: int,visual: Node3D,roller: Node3D,slab: AABB):
	layer=mask
	lodgings=visual.get_node_or_null("../A03/Shuttered")
	ferry.shader=PRINT
	hang_print()
	hang_page()
	hang_clock()
	kitchen=preload("res://scripts/campaign/home_range.gd").minute_dial(self)
	stair_edges()
	photograph=landing.mount(self,layer)
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		var key=str(mesh.get_meta("source_node",mesh.name))
		if key.begins_with("Alarm_clock"): clock_display(mesh,key=="Alarm_clock_01_001")
	# Each rod clears the original lintel. Leave the bathroom sash, the two
	# emergency-board jambs, and the sightline to the yard unobstructed.
	curtains("west",Vector3(-7.353,6.435,-1.132),PI/2,1.186,1.718,.285)
	curtains("west_front",Vector3(-5.309,6.50,4.821),PI,1.887,2.535,.405)
	curtains("south",Vector3(1.726,6.34,-6.61),0,1.702,1.763,.397)
	curtains("north_room",Vector3(1.737,6.50,7.137),PI,2.033,2.30,.385)
	curtains("north",Vector3(2.615,3.246,7.109),PI,4.728,2.610,.54)
	curtains("east",Vector3(5.64,3.246,.772),-PI/2,4.737,2.610,.508)
	shutter=roller
	garage_finish(slab)
	morning_light()
	apertures.install(self)
	# The dial has its own cast shadows under the glass. Give the
	# fallback contact pass only the fine relief of the clock case.
	var contacts=apertures.contact
	var hub=contacts.to_local(bezel[0].global_position)
	contacts.material_override.set_shader_parameter("fine_detail",Vector4(hub.x,hub.y,hub.z,CLOCK_RADIUS+.03))
	preload("res://scripts/campaign/home_footprints.gd").new().install(self,visual)

func garage_finish(bounds: AABB):
	# The continuous outdoor paving also runs under this room. A 2 mm
	# concrete finish between the shutters takes indoor light even with
	# shadow maps disabled. Leave the original walking slab untouched.
	var plane=PlaneMesh.new()
	plane.size=Vector2(bounds.size.x-.15,bounds.size.z-.08)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg")
	mat.roughness_texture=preload("res://assets/library/residential_surfaces/Concrete033_2K_Roughness.jpg")
	mat.metallic_specular=.23
	mat.uv1_scale=Vector3(plane.size.x/2.6,plane.size.y/2.6,1.)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var finish=preload("res://scripts/campaign/surface_finish.gd")
	finish.relief(mat,finish.PLASTER,.36)
	var at=bounds.get_center()
	at.y=preload("res://scripts/campaign/garden_plan.gd").LEVEL+.002
	var floor_surface=part(self,plane,at,mat)
	floor_surface.name="GarageFinish"; floor_surface.visibility_range_end=0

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
	bezel=[disc(rim,.047,CLOCK_RADIUS,.093,wood),disc(rim,.095,.24,.013,brass)]
	enamel.shader=preload("res://shaders/hall_dial.gdshader")
	enamel.set_shader_parameter("paper",CREAM)
	disc(rim,.103,.228,.009,enamel)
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
	second_hand=pivot(rim,"Second",Vector3(0,0,.142))
	var lacquer=paint(Color("de3825"),.41)
	lacquer.emission_enabled=true; lacquer.emission=Color("c72d12")
	lacquer.emission_energy_multiplier=.082
	box(second_hand,Vector3(0,.075,0),Vector3(.006,.248,.003),lacquer)
	var counterweight=TorusMesh.new()
	counterweight.inner_radius=.008; counterweight.outer_radius=.014
	counterweight.rings=24; counterweight.ring_segments=8
	part(second_hand,counterweight,Vector3(0,-.059,0),lacquer).rotation.x=PI*.5
	disc(rim,.145,.019,.016,red)
	disc(rim,.154,.008,.003,brass)

func points_at_clock(eye: Vector3,limit: Vector3) -> bool:
	# End the ray at the first real obstacle. A turn of the second hand
	# changes neither the local face plane nor its circular outline.
	if not is_instance_valid(second_hand): return false
	var a=second_hand.to_local(eye)
	if a.z<=0.: return false
	var b=second_hand.to_local(limit)
	if b.z>0.: return false
	return a.lerp(b,a.z/(a.z-b.z)).length_squared()<=CLOCK_RADIUS*CLOCK_RADIUS

func set_seconds(needle: int,shade: int):
	# Keep long saves in one revolution. Normally the two marks advance
	# together; a held needle need not dirty its transform every frame.
	var marks=Vector2i(posmod(needle,60),posmod(shade,60))
	if marks.x!=dial_marks.x: second_hand.rotation.z=-TAU*marks.x/60.
	if marks.y!=dial_marks.y: enamel.set_shader_parameter("shadow_angle",-TAU*marks.y/60.)
	dial_marks=marks

func clock_display(mesh: MeshInstance3D,flat: bool):
	var tr=global_transform.affine_inverse()*mesh.global_transform
	var face=pivot(self,"Alarm",tr.origin)
	face.basis=tr.basis.orthonormalized()*Basis(Vector3.RIGHT,PI/2-(0.0 if flat else .156))
	preload("res://scripts/campaign/bedside_radio.gd").set_on_table(face,mesh,layer,flat)
	var led=letters(face,Vector3(0,.074,.084),"08:00",.071,Color("f16243"),DIGITS)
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

func curtains(screen: String,at: Vector3,yaw: float,width: float,height: float,panel: float):
	var cloth=ShaderMaterial.new(); cloth.shader=LINEN
	cloth.set_shader_parameter("sprigs",SPRIGS)
	cloth.set_shader_parameter("lengths",height/.81)
	linen[screen]=cloth
	# Shared with offline glass. A moved curtain also moves its reflection.
	mirrors[screen]={"centre":Vector4(at.x,at.y-height*.5,at.z,width*.5),
		"weave":Vector4(height*.5,panel,cos(yaw),-sin(yaw))}
	var rod=pivot(self,"Linen",at,yaw)
	var length=width+.071
	var pole=CylinderMesh.new()
	pole.top_radius=.021; pole.bottom_radius=.021; pole.height=length; pole.radial_segments=12; pole.rings=0
	part(rod,pole,Vector3.ZERO,wood).rotation.z=PI/2
	Ties.install(rod,width,height,panel,layer)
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
				surface.set_color(Color(.57+.43*fold,1. if direction>0 else 0.,1.))
				surface.set_normal(Vector3(-direction*.76*sin(phase),.08,1).normalized())
				surface.add_vertex(Vector3(x,y,z))
				if col==0 or row==0: continue
				var k=row*(NX+1)+col
				for index in [k-NX-2,k-NX-1,k,k-NX-2,k,k-1]:
					surface.add_index(index)
		var panel_mesh=part(rod,surface.commit(),Vector3.ZERO,cloth)
		panel_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

func pool(screen: String,at: Vector3,size: Vector2,rotation_radians: Vector3,slope: float,amount: float):
	var sheet=QuadMesh.new(); sheet.size=size
	var shader=ShaderMaterial.new(); shader.shader=SUNPRINT
	shader.set_shader_parameter("slope",slope)
	if screen=="east":
		# The fixed tabletop is 2.07 by 1.21 m, centred at (3.79, .02).
		# Compare the footprint in metres; a wider light patch need not
		# move or resize the furniture shadow.
		shader.set_shader_parameter("dining_floor",Vector4(at.x-3.79,at.z-.02,size.x,size.y))
	var sun=part(self,sheet,at,shader); sun.rotation=rotation_radians
	sun.set_meta("optical_only",true)
	pools.append({"screen":screen,"mesh":sun,"amount":amount})

func motes(screen: String,at: Vector3,span: Vector3):
	# Real room coordinates, so dust stays put as the eye moves. No particle
	# simulation, physics tick or per-frame updates on the CPU.
	var cloud=MultiMeshInstance3D.new(); cloud.name="Dust_"+screen
	var mesh=QuadMesh.new(); mesh.size=Vector2.ONE
	var batch=MultiMesh.new(); batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh; batch.instance_count=68
	var rng=RandomNumberGenerator.new(); rng.seed=1457
	for i in batch.instance_count:
		var pos=(Vector3(rng.randf(),rng.randf(),rng.randf())-Vector3.ONE*.5)*span
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
	cloud.multimesh=batch; cloud.position=at; cloud.layers=layer
	cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.visibility_range_end=10.
	cloud.material_override=ShaderMaterial.new(); cloud.material_override.shader=MOTES
	cloud.set_meta("optical_only",true)
	add_child(cloud); dust[screen]=cloud

func bounce(key: String,distance: float) -> SpotLight3D:
	var light=SpotLight3D.new(); light.name=key
	light.spot_range=distance; light.spot_angle=78.; light.spot_attenuation=1.23; light.spot_angle_attenuation=.85
	light.light_bake_mode=Light3D.BAKE_DISABLED
	light.light_cull_mask=layer|4; light.light_specular=.05; light.light_energy=0.
	add_child(light)
	return light

func morning_light():
	west=bounce("WestBounce",4.07)
	dining=bounce("DiningBounce",4.85)
	patio=bounce("PatioBounce",5.1)
	patio.position=Vector3(3.06,2.59,-6.59)
	patio.look_at(to_global(Vector3(3.95,1.54,-3.38)))
	# A sliver of outside light along the shutter runner. Its raking angle
	# separates the shelves and anyone standing at the door in a power cut.
	garage=bounce("RollerSpill",4.35)
	garage.light_cull_mask|=1
	garage.spot_angle=62.; garage.spot_attenuation=.86
	pool("west",Vector3(-4.488,5.25,-1.824),Vector2(3.06,2.8),Vector3.ZERO,.52,.31)
	pool("west",Vector3(-4.06,3.81,-.364),Vector2(3.37,2.46),Vector3(-PI/2,0,0),-.336,.15)
	pool("east",Vector3(3.55,.486,.49),Vector2(4.79,4.10),Vector3(-PI/2,0,0),.43,.16)
	pool("patio",Vector3(3.13,.486,-5.39),Vector2(2.74,2.59),Vector3(-PI/2,0,0),-.29,.085)
	motes("west",Vector3(-5.93,5.37,-.854),Vector3(2.34,1.35,1.13))
	motes("east",Vector3(4.25,1.99,.96),Vector3(2.49,1.72,3.35))

func transmission(screen: String) -> float:
	# The repair covers one leaf of the rear sliding door, not the full bay.
	if screen=="patio": return .54 if patio_patched else 1.
	return .09 if screens.get(screen,false) else 1.

func daylight(night: bool,hour: float,windows: Array,quality: int,rain: float):
	var morning=1.-smoothstep(8.,13.,hour)
	var late=smoothstep(14.,18.,hour)
	var clear=0. if night else lerpf(.32,1.,smoothstep(6.,8.,hour))*(1.-.6*late)
	var tint=Color("e2edff").lerp(Color("ffcf9e"),morning).lerp(Color("ffa367"),late)
	var twilight=1.-smoothstep(18.,20.5,hour) if hour>=18. else 0.
	var moon=Color("84afed").lerp(Color("e7bcc9"),twilight)
	apertures.sync(self,quality,hour,night,clear,tint if not night else moon,rain)
	# The interior cone is diffuse skylight, not the solar disc. Reserve
	# the warm key for surfaces actually facing the bright part of the sky.
	var diffuse=tint.lerp(Color("c8e2ff"),.56+rain*.36)
	var sky=moon if night else diffuse
	sky_in_glass=Vector3(sky.r,sky.g,sky.b)*(.074 if night else (.17+.245*clear)*(1.-.28*rain))
	sky_revision+=1
	for light in windows:
		light.visible=not night
		light.light_energy=clear*transmission(light.get_meta("screen"))*(1.08 if light.position.y>4 else .85)
		light.light_color=diffuse
	# After dark the exit, dining chairs and counter catch grazing light.
	# Keep it local: deep rooms and the garage still need their switches.
	west.position=Vector3(-6.97,5.76,-.81) if night else Vector3(-5.81,5.98,-1.064)
	west.look_at(to_global(Vector3(-6.32,5.18,-1.79) if night else Vector3(-7.23,5.05,.674)))
	west.spot_range=2.75 if night else 4.07
	west.light_energy=transmission("west")*(.135 if night else clear*(.75+.45*morning))
	west.light_color=moon if night else diffuse
	dining.position=Vector3(5.45,2.57,.86) if night else Vector3(4.08,1.39,1.08)
	dining.look_at(to_global(Vector3(3.23,1.32,2.8) if night else Vector3(1.03,1.89,2.35)))
	dining.light_energy=transmission("east")*(.36 if night else clear*.52)
	dining.light_color=moon if night else tint
	patio.light_energy=transmission("patio")*(.28 if night else clear*1.52)
	patio.light_color=moon if night else diffuse
	garage.light_color=moon if night else tint
	spill=.44 if night else .59*clear
	opened=-1.
	for screen in linen:
		linen[screen].set_shader_parameter("night",night)
		linen[screen].set_shader_parameter("daylight",transmission(screen)*(1. if night else clear*(.41+.24*morning)))
	var direct=clear*(.34+.66*maxf(morning,late))*(1.-rain*.8)
	for screen in dust:
		dust[screen].visible=not night and not screens.get(screen,false)
		dust[screen].material_override.set_shader_parameter("strength",direct)
		dust[screen].material_override.set_shader_parameter("light_tint",tint)
	for item in pools:
		item.mesh.visible=not screens.get(item.screen,false)
		var material=item.mesh.material_override
		material.set_shader_parameter("light_tint",moon if night else tint)
		var key=apertures.get(item.screen)
		var leaf_light=.20 if key.visible else 1.
		material.set_shader_parameter("strength",item.amount*transmission(item.screen)*leaf_light*(.102 if night else direct))
		material.set_shader_parameter("hour",.72 if night else 1.-morning+.5*late)

func sync(view: Dictionary,minute: int,night: bool,powered: bool,windows: Array,player,quality: int):
	var day=clampi(int(view.get("day",1)),1,NOTES.size())
	var saved=view.get("evidence",{}).has("line_brake")
	var gave=view.get("five_day",{}).get("branches",{}).get("donation","")=="donate"
	if day!=previous_day or gave!=donated or saved!=answered:
		if day!=previous_day or saved!=answered: landing.expose(day,saved)
		previous_day=day; donated=gave; answered=saved
		ferry.set_shader_parameter("day",day)
		ferry.set_shader_parameter("canvas",donated)
		ferry.set_shader_parameter("answered",answered)
		page.text="%02d"%day
		note.text="两个人，都到了。" if saved else NOTES[day-1]
	var signature=minute*16+int(night)*8+int(powered)*4+quality
	var event=str(view.get("five_day",{}).get("event",""))
	if not is_instance_valid(street): street=get_node_or_null("../../FerryLane")
	if street:
		street.sync(day,event,night,powered and view.get("flags",{}).get("home_lights",{}).get("home_light_living",false))
	if is_instance_valid(lodgings): lodgings.set_evening(event,powered)
	if event.is_empty():
		# Older households have no five-day perception director.
		var elapsed=floori(view.get("total_time",0.))
		set_seconds(elapsed,elapsed)
	var world=view.get("five_day",{}).get("world",{})
	var fitted=world.get("preparation",{}).get("boarding",{})
	var patched=world.get("night",{}).get("glass_fixed",false)
	if signature!=previous_time or fitted!=screens or patched!=patio_patched or event!=previous_weather:
		previous_weather=event
		screens=fitted.duplicate(); patio_patched=patched
		previous_time=signature
		var hours=minute/60; var minutes=minute%60
		var time="%02d:%02d"%[hours,minutes]
		hour_hand.rotation.z=-TAU*(hours+minutes/60.)/12.
		minute_hand.rotation.z=-TAU*minutes/60.
		enamel.set_shader_parameter("hands",Vector2(hour_hand.rotation.z,minute_hand.rotation.z))
		kitchen.text=time
		kitchen.visible=powered
		for led in clocks:
			led.text=time; led.visible=powered
		var weather=preload("res://scripts/campaign/street_weather.gd").FRONT.get(event,Vector2.ZERO)
		daylight(night,minute/60.,windows,quality,weather.x)
	var gap=float(shutter.get_meta("opening",0.))
	if not is_equal_approx(gap,opened):
		opened=gap
		var entry=smoothstep(0.,.93,gap)
		garage.position=Vector3(-6.90,1.57,3.28).lerp(Vector3(-5.36,1.85,5.13),entry)
		garage.look_at(to_global(Vector3(-4.50,1.43,4.68).lerp(Vector3(-5.22,.64,1.74),entry)))
		garage.light_energy=spill+(.15 if night else .87)*entry
	var strength=0.0
	if day>=4 and not answered and is_instance_valid(player) and is_instance_valid(player.lamp) and player.lamp.is_visible_in_tree():
		var to_picture=picture.global_position-player.lamp.global_position
		if to_picture.length_squared()<19. and to_picture.dot(picture.global_basis.z)<0.:
			# Attenuate with the real cone, not a crosshair ray from the eye.
			var alignment=-player.lamp.global_basis.z.dot(to_picture.normalized())
			strength=smoothstep(cos(deg_to_rad(player.lamp.spot_angle)),.94,alignment)
	if absf(beam-strength)>.002:
		beam=strength; ferry.set_shader_parameter("beam",beam)

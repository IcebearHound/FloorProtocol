extends "res://scripts/campaign/casting_surface.gd"
## By the back door. The standing plate and the cups at 101 came out of
## the same kiln. On the fourth night even the last drop goes back inside.
const Kiln=preload("res://scripts/campaign/porcelain_kitchen.gd")
const LIP=Vector3(4.662,1.481,-6.408)
const SHOWER=Vector3(0,.302,.043)
const WELL=Color("899798")
const SILVER=Color("e2e8e6")
const BLUE=Color("1c4483")

static func fit(c,visual,layer):
	if DisplayServer.get_name()=="headless": return
	var scene=visual.get_node_or_null("WashingUp")
	if not scene:
		# Leave the granite cutout, the moving fronts and the tagged
		# collision support untouched. Surface 0 is one complete insert
		# (bowl + mixer); the second house can own the original mesh.
		var counter=visual.get_node("Kitchen")
		var slab=counter.mesh.duplicate()
		var fronts=counter.get_active_material(1)
		var granite=counter.get_active_material(2)
		slab.surface_remove(0)
		counter.mesh=slab
		counter.set_surface_override_material(0,fronts)
		counter.set_surface_override_material(1,granite)
		counter.set_meta("home_receiver_mesh",slab)
		for s in ["Plate","Plate_01","Plate_rack"]: visual.get_node(s).hide()
		scene=Drip.new()
		scene.name="WashingUp"
		visual.add_child(scene)
		scene.position=LIP
		var b=new()
		b.basin()
		b.spout()
		b.drainer()
		b.mount(scene,"GlazedSteel",layer)
		b.china(scene,layer)
		scene.prepare(layer)
	scene.c=c

# Draw the rim, the return into the bowl and the bottom as one pressed
# sheet. Round the horizontal corners as well as the lip.
func basin():
	use(ZINC)
	var profile=[
		[.364,.315,.011,-.004,-.008,WELL],[.364,.315,.011,.004,.08,SILVER],
		[.361,.312,.012,.008,1.,Color.WHITE],[.345,.296,.022,.008,1.,SILVER],
		[.329,.280,.024,.006,1.,Color.WHITE],[.321,.270,.026,.008,1.,SILVER],
		[.307,.214,.034,.008,1.,SILVER],[.301,.208,.039,.005,.76,Color.WHITE],
		[.297,.204,.042,-.003,.12,SILVER],[.289,.196,.047,-.181,.02,WELL],
		[.286,.193,.051,-.196,.37,SILVER],[.278,.185,.057,-.207,.79,SILVER],
		[.26,.167,.051,-.212,1.,SILVER]]
	for i in profile.size():
		var row=profile[i]
		var start=count
		for j in 4:
			var center=Vector3((1 if j in [0,3] else -1)*(row[0]-row[2]),row[3],(1 if j<2 else -1)*(row[1]-row[2]))
			center.z+=.045*smoothstep(4.,6.,i)
			for k in 9:
				var a=(j+k/8.)*PI*.5
				var dir=Vector3(cos(a),0,sin(a))
				var normal=dir*sqrt(maxf(0.,1.-row[4]*row[4]))*(1 if i<4 else -1)+Vector3.UP*row[4]
				point(center+dir*row[2],normal,row[5])
		if i>0: join(start-36,36)
	cap(count-36,36,true)
	var strainer=Vector3(-.195,-.212,-.04)
	rod(strainer,strainer+Vector3.UP*.002,.053,INK,GLAZE,32)
	turn(strainer,[Vector2(.058,0),Vector2(.056,.004),Vector2(.052,.004),Vector2(.048,.002)],SILVER,METAL,40)
	rod(strainer,strainer+Vector3.UP*.004,.018,SILVER,METAL)
	for i in 16:
		var arm=Vector3.RIGHT.rotated(Vector3.UP,i*PI/8.)
		rod(strainer+Vector3.UP*.003+arm*.015,strainer+Vector3.UP*.003+arm*.052,.0024,SILVER,METAL,6)

func spout():
	var base=Vector3(0,.008,-.232)
	soft(base+Vector3.UP*.007,Vector3(.355,.014,.088),.039,SILVER,METAL)
	turn(base,[Vector2(.04,.012),Vector2(.038,.026),Vector2(.031,.034),Vector2(.026,.041),Vector2(.025,.09),Vector2(.023,.094),Vector2(.015,.096)],SILVER,ZINC)
	for y in [.035,.078,.087]:
		rod(base+Vector3.UP*y,base+Vector3.UP*(y+.003),.028,SILVER,METAL,20)
	# Continuous swept neck: no faceted elbows at eye height.
	use(METAL)
	var radius=(SHOWER.z-base.z)*.5
	for i in range(-1,26):
		var angle=PI*clampf(i/24.,0.,1.)
		var n=Vector3(0,sin(angle),-cos(angle))
		var origin=Vector3(0,.333,base.z+radius)+n*radius
		if i<0: origin.y=.099
		if i==25: origin.y=SHOWER.y+.022
		var start=count
		for j in 20:
			var a=j*PI*.1
			var d=Vector3.RIGHT*cos(a)-n*sin(a)
			var glint=pow(absf(cos(a+.75)),12.)
			point(origin+d*.015,d,WELL.lerp(Color.WHITE,glint))
		if i>=0: join(start-20,20)
	turn(SHOWER,[Vector2(.012,0),Vector2(.019,.002),Vector2(.021,.007),Vector2(.021,.027),Vector2(.019,.034),Vector2(.014,.036)],SILVER,ZINC)
	rod(SHOWER,SHOWER+Vector3.UP*.002,.012,INK,GLAZE)
	for i in 3:
		var at=SHOWER+Vector3.UP*(.007+i*.004)
		rod(at,at+Vector3.UP*.0017,.022,SILVER,METAL,24)
	for side in [-1.,1.]:
		var stem=base+Vector3.RIGHT*.123*side
		turn(stem,[Vector2(.034,.012),Vector2(.031,.026),Vector2(.026,.034),Vector2(.022,.044),Vector2(.017,.05),Vector2(.013,.052),Vector2(.013,.074)],SILVER,ZINC)
		var at=stem+Vector3.UP*.073
		for i in 2:
			var axis=Vector3.RIGHT.rotated(Vector3.UP,.37*side+i*PI*.5)
			rod(at-axis*.047,at+axis*.047,.01,SILVER,METAL,14)
			for tip in [-1,1]:
				rod(at+axis*.026*tip,at+axis*.051*tip,.012,IVORY,GLAZE,12)
		rod(at-Vector3.UP*.017,at+Vector3.UP*.014,.018,SILVER,METAL,24)
		rod(at+Vector3.UP*.013,at+Vector3.UP*.016,.012,Color("ba4935") if side<0 else BLUE,GLAZE,24)

func drainer():
	var center=Vector3(.655,0,.069)
	soft(center+Vector3.UP*.011,Vector3(.48,.022,.658),.024,Color("3d5a52"),GLAZE)
	soft(center+Vector3.UP*.019,Vector3(.462,.012,.639),.022,Color("819d8d"),GLAZE)
	for i in 10:
		var at=center+Vector3((i-4.5)*.046,.025,0)
		rod(at-Vector3.BACK*.301,at+Vector3.BACK*.301,.003,Color("a9b8a7"),GLAZE,8)
	for x in [.466,.708]:
		for y in [.034,.124]: rod(Vector3(x,y,-.222),Vector3(x,y,.329),.005,SILVER,ZINC)
	for i in 8:
		var here=Vector3(0,.034,i*.077-.217)
		var row=[Vector3(.466,0,0),Vector3(.49,.123,.021),Vector3(.512,.134,.022),Vector3(.665,.134,.022),Vector3(.685,.123,.021),Vector3(.708,0,0)]
		for j in 5: rod(here+row[j],here+row[j+1],.0038,SILVER,ZINC,8)
	var pad=Vector3(.821,.046,.23)
	var rot=Basis(Vector3.UP,.155)
	soft(pad,Vector3(.096,.036,.143),.018,Color("efbc54"),CLOTH,rot)
	soft(pad+Vector3.UP*.021,Vector3(.094,.009,.142),.016,Color("2a4a3f"),CLOTH,rot)

func place_plate(ink,at: Vector3,rot: Basis,band: int,scale_by: float):
	var rim=BLUE if band==0 else Color("2a705d")
	var glaze=Color("f3ead9") if band==0 else Color("ccdfcf")
	var start=[ink.accent.mesh.size(),ink.clay.mesh.size()]
	ink.turn([[0,5,glaze],[68,5,glaze],[70,0,rim],[74,0,glaze],[78,5,glaze],[93,8,glaze],[123,23,glaze],[136,25,rim],[138,29,rim],[135,31,glaze]],-1,40)
	ink.turn([[135,31,0.],[121,29,.38],[98,17,1.]],band,40)
	ink.turn([[98,17,rim],[95,16,rim],[90,14,glaze],[79,12,glaze],[0,12,glaze]],-1,40)
	for data in [[ink.accent,start[0]],[ink.clay,start[1]]]:
		var batch=data[0]
		for i in range(data[1],batch.mesh.size()):
			batch.mesh[i]=at+rot*batch.mesh[i]*scale_by
			batch.normal[i]=rot*batch.normal[i]

func china(parent,layer):
	var ink=Kiln.new()
	place_plate(ink,Vector3(0,-.212,.045),Basis(Vector3.UP,.62),0,1.18)
	place_plate(ink,Vector3(.242,-.077,.051),Basis(Vector3.BACK,1.27),1,1.04)
	for i in 7:
		var at=Vector3(.586,.154,-.186+.077*i)
		place_plate(ink,at,Basis(Vector3.RIGHT,1.73),1 if i in [1,4,5] else 0,.845 if i==2 else .921)
	var rack=MeshInstance3D.new()
	rack.name="RiverAndBamboo"
	rack.mesh=ArrayMesh.new()
	for part in [ink.clay,ink.accent]: part.bake(rack.mesh)
	rack.mesh.surface_get_material(1).roughness=.27
	rack.layers=layer
	rack.visibility_range_end=18.
	parent.add_child(rack)

# Local and quiet. The ordinary drop teaches gravity once. The night
# version takes it away. A listener across the street hears neither.
class Drip extends Node3D:
	var c
	var bead: MeshInstance3D
	var wave: MeshInstance3D
	var clock=0.
	var landed=0
	var backwards=false
	var drop=0.
	var seen=false

	func prepare(layer: int):
		var film=StandardMaterial3D.new()
		film.albedo_color=Color("87b6c7")
		film.rim_enabled=true
		film.rim=.95
		film.metallic=.51
		film.roughness=.12
		film.emission_enabled=true
		film.emission=Color("6bb7d3")
		film.emission_energy_multiplier=.23
		bead=MeshInstance3D.new()
		bead.mesh=SphereMesh.new()
		bead.mesh.radius=.009
		bead.mesh.height=.021
		bead.mesh.radial_segments=16
		bead.mesh.rings=9
		wave=MeshInstance3D.new()
		wave.mesh=TorusMesh.new()
		wave.mesh.inner_radius=.044
		wave.mesh.outer_radius=.047
		wave.mesh.rings=36
		wave.mesh.ring_segments=6
		for part in [bead,wave]:
			add_child(part)
			part.layers=layer
			part.material_override=film
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.hide()
		var glass=ShaderMaterial.new()
		glass.shader=preload("res://shaders/falling_bead.gdshader")
		bead.material_override=glass
		wave.position=Vector3(0,-.196,SHOWER.z)

	func _process(dt):
		if not is_instance_valid(c) or not c.active or c.paused or c.failure: return
		var p=c.game.local_player
		if not is_instance_valid(p) or not is_instance_valid(p.camera): return
		var under_spout=to_global(SHOWER-Vector3.UP*.18)
		var to_tap=under_spout-p.camera.global_position
		if to_tap.length_squared()>12.25:
			if clock>0. or seen:
				bead.hide(); wave.hide()
				seen=false; landed=0; clock=0.
			return
		var night=c.public.get("five_day",{}).get("event","")=="D4-04"
		if night!=backwards:
			backwards=night
			seen=false; landed=0; clock=0.
		if seen: return
		if clock==0.:
			if p.velocity.length_squared()>.04 or to_tap.normalized().dot(-p.camera.global_basis.z)<.944: return
			if not c.game.clear_line(p.camera.global_position,under_spout): return
		var prior=clock
		clock+=dt
		var arrival=1.47 if backwards else .93
		var ripple=clock-.26 if backwards else clock-arrival
		wave.visible=ripple>0. and ripple<.54
		if wave.visible:
			var u=ripple/.54 if not backwards else 1.-ripple/.54
			wave.scale=Vector3(.08+u*1.66,1.,.08+u*1.66)
		if prior<arrival and clock>=arrival:
			c.game.sound.spatial("bed_drip",to_global(SHOWER if backwards else wave.position),-14.)
			landed+=1
		var t=clampf((clock-.6)/(arrival-.6),0.,1.)
		drop=1.-t*t if not backwards else t*(2.-t)
		bead.visible=clock>(.61 if backwards else .11) and clock<arrival
		if bead.visible:
			bead.position=wave.position.lerp(SHOWER,drop)
			var stretch=smoothstep(.1,.62,clock) if not backwards else 1.-smoothstep(1.28,1.49,clock)
			bead.scale=Vector3(.54+.46*stretch,.24+stretch*1.31,.54+.46*stretch)
		if clock>=1.97:
			seen=not backwards or landed>=2
			clock=0.

extends "res://scripts/campaign/guest_stage.gd"
## The real clearance checks still run on their four marks. Follow the returning
## drops: the beds have acquired an occupied bunk on the wrong side of gravity.
const Weave=preload("res://shaders/upper_quilt.gdshader")
const Cotton=preload("res://assets/after_hours/eider.png")
const Flower=preload("res://assets/fieldwork/forget_me_not.png")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const NAMES=["西卧","南卧","北卧"]
const COLORS=[Color("649d98"),Color("be7242"),Color("446888")]
const HEIGHT=6.93
var beds=[]
var check_in=0.
var dark=[0.,0.,0.]
var rooms={}

static func active(f) -> bool:
	return f.done.has("sweep_lower") and not f.done.has("repair")

func locate(w):
	if not beds.is_empty(): return
	var map=w.c.map
	var base=w.c.ORIGIN+Space.point(w.c,"A02",Vector3.UP*HEIGHT)
	for i in 3:
		var frame=map.get_node("Buildings/A02/bed_0%d"%(i+1))
		var box=frame.global_transform*frame.mesh.get_aabb()
		var at=box.get_center()
		at.y=base.y
		beds.append({"source":frame,"at":at,"low":box.position.y})

func tick(w,dt: float):
	check_in-=dt
	if check_in>0.: return
	check_in=.083
	locate(w)
	var c=w.c
	var f=c.model.data.five_day
	var now=float(f.event_seconds)
	for i in 3:
		if not f.done.has("sweep_"+str(i)): continue
		var entry=shared.get("rooms",[{},{},{}])[i]
		var at=beds[i].at-Vector3.UP*1.01
		var here=false
		var looked=false
		var light=false
		for p in c.game.players.values():
			if not present_body(p) or eye(p).distance_squared_to(at)>4.7*4.7 or absf(eye(p).y-at.y)>1.79: continue
			here=true
			if not sees(c,p,at,4.7,.85): continue
			looked=true
			if p.effective_flashlight(): light=true
		if entry.is_empty():
			if not here: continue
			if shared.is_empty(): shared={"rooms":[{},{},{}]}
			entry={"at":now,"lit":false,"heard":-1.}
			shared.rooms[i]=entry
		entry.lit=light
		if entry.heard>=0. or now-entry.at<1.97: continue
		dark[i]=minf(2.,dark[i]+.083) if looked and not light else 0.
		if dark[i]>1.19:
			entry.heard=now
			if not c.model.has_fact("five_upstairs"):
				remember(w,"upstairs","夜间清查 · "+NAMES[i],"灯亮着时空无一人。关掉手电，床单里有膝盖、有脚，天花板上的听筒慢慢垂下来。")

func guide(c,s: Dictionary) -> Array:
	var p=c.game.local_player
	if beds.is_empty() or not present_body(p): return []
	for i in 3:
		var r=s.rooms[i]
		if r.is_empty() or r.heard>=0.: continue
		var age=c.public.five_day.event_seconds-r.at
		if age>1.63 and age<7.19 and eye(p).distance_to(beds[i].at)<3.36:
			if r.lit: return [NAMES[i]+" · 上铺","你照到的地方，床单不动了。","关掉手电，再看一会儿"]
			return [NAMES[i]+" · 上铺","水滴在往上落。","抬头，别开手电"]
	return []

static func echo(parent: Node3D,source: MeshInstance3D) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.mesh=source.mesh
	node.visibility_range_end=13.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.set_meta("optical_only",true)
	parent.add_child(node)
	return node

func rain(frame):
	var water=MultiMeshInstance3D.new()
	water.multimesh=MultiMesh.new()
	var batch=water.multimesh
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=SphereMesh.new()
	batch.mesh.radius=.006
	batch.mesh.height=.018
	batch.mesh.radial_segments=7
	batch.mesh.rings=3
	var shine=StandardMaterial3D.new()
	shine.albedo_color=Color("95c6cd")
	shine.roughness=.06
	shine.emission_enabled=true
	shine.emission=Color("82d9f9")
	shine.emission_energy_multiplier=.45
	batch.mesh.material=shine
	batch.instance_count=57
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.set_meta("optical_only",true)
	frame.add_child(water)
	return batch

func telephone(w,model):
	var tether=branch(model,Vector3(.81,.63,.65))
	var receiver=w.c.map.get_node("Buildings/HouseA/BedsideTelephone/Receiver")
	var handset=echo(tether,receiver)
	handset.basis=receiver.global_basis
	var offset=handset.basis*receiver.get_aabb().get_center()
	var rubber=Meshwork.new()
	var path=PackedVector3Array()
	for i in 217:
		var t=i/216.
		path.append(Vector3(.0115*cos(t*TAU*29.)+.071*sin(t*PI),t,.0115*sin(t*TAU*29.)-.106*t))
	rubber.sweep(path,.0038,Color("2b1d17"),rubber.GLAZE,5)
	return {"root":tether,"cable":prop(rubber,tether,"Coil",12.),"handset":handset,"offset":offset}

func mount(w): locate(w)

func room(w,index: int) -> Dictionary:
	var bed=beds[index]
	var frame=branch(self,Vector3.ZERO)
	frame.global_position=bed.at
	var model=branch(frame,Vector3.ZERO)
	var mirror=Basis.IDENTITY.scaled(Vector3(1.,-1.,1.))
	var assembly=branch(model,Vector3.ZERO)
	assembly.basis=mirror
	var copy=echo(assembly,bed.source)
	copy.transform=Transform3D(bed.source.global_basis,bed.source.global_position-Vector3(bed.at.x,bed.low,bed.at.z))
	if index==0:
		var linen=w.c.map.get_node("Buildings/HouseA/PrintedCotton")
		var drape=echo(assembly,linen)
		drape.transform=Transform3D(linen.global_basis,linen.global_position-Vector3(bed.at.x,bed.low,bed.at.z))
	var print_material=ShaderMaterial.new()
	print_material.shader=Weave
	print_material.set_shader_parameter("cotton",Flower if index==0 else Cotton)
	print_material.set_shader_parameter("fabric",COLORS[index])
	var blanket=MeshInstance3D.new()
	blanket.mesh=QuadMesh.new()
	blanket.mesh.size=Vector2(2.194,1.438)
	blanket.mesh.subdivide_width=107
	blanket.mesh.subdivide_depth=69
	blanket.material_override=print_material
	blanket.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blanket.extra_cull_margin=.71
	blanket.set_meta("optical_only",true)
	assembly.add_child(blanket)
	blanket.position=Vector3(0,.732 if index==0 else .696,0)
	blanket.rotation=Vector3(-PI*.5,PI if index==1 else 0.,0.)
	var receiver=telephone(w,assembly)
	var kit=Fit.new()
	var lamp=kit.light(assembly,Vector3(.37,1.55,.62),Color("94d3d1"),.74,2.74)
	kit.free()
	return {"base":frame,"model":model,"print":print_material,"water":rain(frame),"phone":receiver,"lamp":lamp,"took":false,"beat":-1,"value":0.,"woke":false}

func animate(w,i,r,entry,dt):
	var age=time-entry.at
	var answer=time-entry.heard if entry.heard>=0. else -1.
	var sleepiness=1.-smoothstep(5.83,8.83,answer)
	var up=smoothstep(.45,2.17,age)*sleepiness
	r.value=move_toward(r.value,.0 if entry.lit else 1.,dt*(4.9 if entry.lit else 1.71))
	var amp=r.value
	var tau=time*1.72+float(i)*2.62
	var deep=sin(tau+.17*cos(tau*3.))
	r.model.position.y=1.64*(1.-up)+.019*deep
	r.model.rotation.z=.035*deep+.17*(1.-up)
	r.model.visible=up>.019
	r.lamp.light_energy=up*(.84+deep*.14)
	r.print.set_shader_parameter("slumber",Vector3(time+float(i),amp,float(i+1)))
	var phone=r.phone
	var length=.12+.87*smoothstep(.17,1.82,answer)
	var fall=Vector3(0,length,0)
	phone.root.rotation=Vector3(.17*sin(tau),.39*sin(tau*2.39),.22*sin(tau*1.18))
	phone.cable.scale.y=length
	phone.handset.position=fall-phone.offset
	for j in r.water.instance_count:
		var a=sin(j*41.39)*6.3
		var dist=.35+.87*absf(sin(j*14.))
		var phase=fposmod(age*(.31+.28*absf(cos(j*67.1)))+.1751*j,1.)
		var at=Vector3(cos(a+.6*phase)*dist,-2.55+1.91*phase,sin(a+.6*phase)*dist*.71)
		var width=(.024+(1.01+.39*sin(j*17.1))*sin(PI*phase))*sleepiness+.001
		r.water.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(Vector3(1.,1.7,1.)*width),at))
	if age>.58 and not r.took:
		r.took=true
		if age<1.48: w.c.game.sound.spatial("other_bed",beds[i].at,-15)
	if answer>=0. and not r.woke:
		r.woke=true
		if answer<.8: w.c.game.sound.spatial("other_wake",phone.root.global_position,-15)
	var beat=floori(age/8.34)
	if beat!=r.beat and age>2.48 and amp>.72 and answer<0.:
		r.beat=beat
		w.c.game.sound.spatial("other_sheet",beds[i].at,-18)

func sample(w,s: Dictionary,dt: float):
	var viewer=eye(w.c.game.local_player)
	for i in 3:
		var item=s.rooms[i]
		if item.is_empty(): continue
		var here=viewer.distance_squared_to(beds[i].at)<6.*6. and viewer.y>beds[i].at.y-3.31
		if item.heard>=0. and time-item.heard>8.96: here=false
		if not here:
			if rooms.has(i): rooms[i].base.hide()
			continue
		if not rooms.has(i): rooms[i]=room(w,i)
		rooms[i].base.show()
		animate(w,i,rooms[i],item,dt)

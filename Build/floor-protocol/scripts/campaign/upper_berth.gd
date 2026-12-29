extends "res://scripts/campaign/guest_stage.gd"
## The real clearance checks still run on their four marks. Follow the returning
## drops: the beds have acquired an occupied bunk on the wrong side of gravity.
const Weave=preload("res://shaders/upper_quilt.gdshader")
const Cotton=preload("res://assets/after_hours/eider.png")
const Flower=preload("res://assets/fieldwork/forget_me_not.png")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Beads=preload("res://scripts/campaign/reverse_beads.gd")
const Cast=preload("res://scripts/campaign/exchange_cast.gd")
# Cover height above the feet of the three actual frames, not world Y.
const TOP=[.794,.806,.755]
const NAMES=["西卧","南卧","北卧"]
const COLORS=[Color("649d98"),Color("be7242"),Color("446888")]
const HEIGHT=6.93
var beds=[]
var check_in=0.
var dark=[0.,0.,0.]
var rooms={}
var sheet=QuadMesh.new()
var socket: ArrayMesh
var coil: ArrayMesh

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
		var span=Vector2(box.size.x*.5-.13,box.size.z*.5-.06).clamp(Vector2(.96,.718),Vector2(1.18,.956))
		beds.append({"source":frame,"at":at,"low":box.position.y,"span":span})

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

static func apparition(parent: Node3D,mesh: Mesh) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.visibility_range_end=13.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.set_meta("optical_only",true)
	parent.add_child(node)
	return node

# A turned cord bush clamped through the edge of the cover. Both the
# strain relief and the handset jack meet the centreline, even at full swing.
func fittings():
	var ring=Meshwork.new()
	ring.turn(Vector3.ZERO,[Vector2(.041,-.165),Vector2(.044,-.047),Vector2(.053,-.045),
		Vector2(.053,-.038),Vector2(.046,-.034),Vector2(.026,-.034),Vector2(.022,-.03),
		Vector2(.017,-.03)],Color("bf9354"),ring.METAL,24)
	for side in [-1,1]:
		var screw=Vector3(.036*side,-.034,0)
		ring.rod(screw,screw+Vector3.UP*.002,.005,Color("816648"),ring.METAL,10)
		ring.box(screw+Vector3.UP*.002,Vector3(.007,.0008,.0015),Color("372b25"),ring.METAL,Basis(Vector3.UP,.7*side))
	ring.turn(Vector3.ZERO,[Vector2(.019,-.039),Vector2(.019,-.023),Vector2(.012,-.019),
		Vector2(.012,-.016),Vector2(.008,-.01),Vector2(.006,0),Vector2.ZERO],Cast.BLACK,ring.GLAZE,16)
	socket=ring.bake()
	var rubber=Meshwork.new()
	var path=PackedVector3Array()
	for i in 241:
		var t=i/240.
		var r=.0112*smoothstep(.025,.09,minf(t,1.-t))
		var turn=t*TAU*20.
		path.append(Vector3(r*cos(turn)+.043*sin(t*PI),t,r*sin(turn)))
	rubber.sweep(path,.0034,Color("362922"),rubber.GLAZE,6)
	coil=rubber.bake()

func telephone(w,model,span: Vector2,index: int):
	if not coil: fittings()
	var at=Vector3(.67*span.x,TOP[index]+.095,span.y*.956)
	apparition(model,socket).position=at
	var tether=branch(model,at)
	var receiver=w.c.map.get_node("Buildings/HouseA/BedsideTelephone/Receiver")
	var handset=apparition(tether,receiver.mesh)
	return {"root":tether,"cable":apparition(tether,coil),"handset":handset,"rest":receiver.global_basis}

func mount(w):
	locate(w)
	sheet.size=Vector2(2.,2.)
	sheet.subdivide_width=95
	sheet.subdivide_depth=63

func room(w,index: int) -> Dictionary:
	var bed=beds[index]
	var frame=branch(self,Vector3.ZERO)
	frame.global_position=bed.at
	var model=branch(frame,Vector3.ZERO)
	var mirror=Basis.IDENTITY.scaled(Vector3(1.,-1.,1.))
	var assembly=branch(model,Vector3.ZERO)
	assembly.basis=mirror
	var copy=apparition(assembly,bed.source.mesh)
	copy.transform=Transform3D(bed.source.global_basis,bed.source.global_position-Vector3(bed.at.x,bed.low,bed.at.z))
	if index==0:
		var linen=w.c.map.get_node("Buildings/HouseA/PrintedCotton")
		var drape=apparition(assembly,linen.mesh)
		drape.transform=Transform3D(linen.global_basis,linen.global_position-Vector3(bed.at.x,bed.low,bed.at.z))
	var print_material=ShaderMaterial.new()
	print_material.shader=Weave
	print_material.set_shader_parameter("cotton",Flower if index==0 else Cotton)
	print_material.set_shader_parameter("fabric",COLORS[index])
	print_material.set_shader_parameter("weft",Meshwork.Surfaces.WEAVE)
	print_material.set_shader_parameter("span",bed.span)
	var blanket=apparition(assembly,sheet)
	blanket.material_override=print_material
	blanket.extra_cull_margin=.54
	blanket.position=Vector3(0,TOP[index],0)
	blanket.rotation=Vector3(-PI*.5,PI if index==1 else 0.,0.)
	var water=Beads.new()
	frame.add_child(water)
	water.linen(index,bed.span,bed.low+TOP[index]-bed.at.y,-TOP[index]-.04,print_material)
	var receiver=telephone(w,assembly,bed.span,index)
	var kit=Fit.new()
	var lamp=kit.light(assembly,Vector3(.61,1.46,.74),Color("b2d6d4"),.62,2.64)
	lamp.shadow_enabled=false
	lamp.light_cull_mask=1
	kit.free()
	return {"base":frame,"model":model,"print":print_material,"water":water,"phone":receiver,"lamp":lamp,"took":false,"beat":-1,"value":0.,"woke":false}

func animate(w,i,r,entry,dt):
	var age=time-entry.at
	var answer=time-entry.heard if entry.heard>=0. else -1.
	var sleepiness=1.-smoothstep(5.83,8.83,answer)
	var up=smoothstep(.45,2.17,age)*sleepiness
	r.value=move_toward(r.value,.0 if entry.lit else 1.,dt*(4.9 if entry.lit else 1.71))
	var amp=r.value
	var tau=time*1.72+float(i)*2.62
	var deep=sin(tau+.17*cos(tau*3.))
	r.model.position.y=1.64*(1.-up)+.009*deep
	r.model.rotation.z=.009*deep+.11*(1.-up)
	r.model.visible=up>.019
	r.lamp.light_energy=up*(.68+deep*.082)
	r.print.set_shader_parameter("slumber",Vector4(time+float(i),amp,float(i+1),age))
	var phone=r.phone
	var drop=smoothstep(.17,1.82,answer)
	var sway=sin(tau*1.13)
	var length=.17+.69*drop+.018*drop*sin(tau*2.2)
	phone.root.rotation=Vector3(.12*sway,.32*sin(tau*.83),.147*sin(tau*1.18))
	phone.cable.scale.y=length
	phone.handset.basis=phone.rest*Basis(Vector3.BACK,.13+.96*drop+.09*sway)
	phone.handset.position=Vector3.UP*length-phone.handset.basis*Cast.JACK
	r.water.ascend(age,sleepiness,minf(.96,r.model.position.y))
	if age>.58 and not r.took:
		r.took=true
		if age<1.48: w.c.game.sound.spatial("other_bed",beds[i].at,-15)
	if answer>=0. and not r.woke:
		r.woke=true
		if answer<.8: w.c.game.sound.spatial("other_wake",phone.handset.global_position,-15)
	var beat=floori(age/8.34)
	if beat!=r.beat and age>2.48 and amp>.72 and answer<0.:
		r.beat=beat
		w.c.game.sound.spatial("other_sheet",beds[i].at,-18)

func sample(w,s: Dictionary,dt: float):
	var viewer=eye(w.c.game.local_player)
	for i in 3:
		var item=s.rooms[i]
		if item.is_empty(): continue
		# A temporary distance cull can be undone. Once the call is over,
		# retire that room's light, emitter and props even during a long sweep.
		if item.heard>=0. and time-item.heard>8.96:
			if rooms.has(i):
				rooms[i].base.hide()
				rooms[i].base.queue_free()
				rooms.erase(i)
			continue
		var here=viewer.distance_squared_to(beds[i].at)<6.*6. and viewer.y>beds[i].at.y-3.31
		if not here:
			if rooms.has(i): rooms[i].base.hide()
			continue
		if not rooms.has(i): rooms[i]=room(w,i)
		rooms[i].base.show()
		animate(w,i,rooms[i],item,dt)

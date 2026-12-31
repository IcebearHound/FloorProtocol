extends "res://scripts/campaign/guest_stage.gd"
## While the caller is on the other end, the doors are arranged in series.
## The next door is closer each time the last witness looks away. A real
## turn of the handle breaks the connection rather than teleporting anyone.
const Paint=preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg")
const Hall=preload("res://shaders/unlisted_extension.gdshader")
const Caller=preload("res://shaders/extension_caller.gdshader")
const Cast=preload("res://scripts/campaign/visitor_cast.gd")
const DEPTH=[10.87,5.3,1.83,.19]
var panel: MeshInstance3D
var lining: MeshInstance3D
var ink=ShaderMaterial.new()
var coat=ShaderMaterial.new()
var light: OmniLight3D
var arms=[]
var away=0.
var rung=-1
var exposed=0.
var witnesses=0

static func active(f) -> bool:
	if f.event=="D1-04": return f.done.has("incoming")
	return not f.done.has("flashlight")

static func doorway(w) -> Transform3D:
	var door=w.c.door_pivot("home_door")
	var leaf=door.get_node("Door")
	var bounds: AABB=leaf.transform*leaf.get_aabb()
	var frame=door.global_basis.orthonormalized()*Basis(Vector3.UP,PI)
	return Transform3D(frame,door.to_global(bounds.get_center())+frame.z*(bounds.size.z*.5+.063))

func tick(w,delta: float):
	var c=w.c
	var f=c.model.data.five_day
	var pivot=c.door_pivot("home_door")
	if not is_instance_valid(pivot) or not pivot.has_node("Door"): return
	if c.model.flag("home_door_open") or absf(pivot.rotation.y)>.025:
		shared={}
		away=0.
		return
	if shared.is_empty() and c.model.has_fact("five_extension"): return
	var at=doorway(w)
	var target=at.origin+Vector3.UP*.31+at.basis.z*.14
	witnesses=0
	var turned=false
	var covered=false
	for p in c.game.players.values():
		if not in_room(p): continue
		var facing=(eye(p)-target).dot(at.basis.z)>.4 and in_view(c,p,target,5.95,.785)
		if field_focus(c,p):
			if facing: witnesses+=1
			else: turned=true
		elif facing: covered=true
	var now=float(f.event_seconds)
	if shared.is_empty():
		if witnesses: shared={"at":now,"depth":0,"next":now}
		return
	if witnesses==0:
		# Opening a screen while a teammate is facing away is not a turn.
		away=away+delta if turned and not covered else 0.
		return
	if away>.34 and shared.depth<3 and now-shared.next>.51:
		shared.depth+=1
		shared.next=now
	away=0.
	if shared.depth==3 and now-shared.next>.39:
		remember(w,"extension","社区回拨 · 分机 101","每次移开视线，我们之间就少隔几扇门。最后那个人用两只手抵住了门框，手指在屋里。")

# A thin return on the inside of the real leaf. The latch and peephole
# belong to the house; the apparition never creates a replacement target.
func fit_reveal(half: Vector2):
	var b=Meshwork.new()
	var walnut=Color("845138")
	var copper=Color("b89761")
	for side in [-1.,1.]:
		var x=side*(half.x-.005)
		b.box(Vector3(x,0.,-.016),Vector3(.037,half.y*2.+.039,.052),walnut,b.WOOD)
		b.box(Vector3(x-side*.015,0.,.008),Vector3(.007,half.y*2.,.012),Color("372a23"),b.METAL)
		b.rod(Vector3(x,-half.y,.011),Vector3(x,half.y,.011),.0042,copper,b.METAL,8)
		for y in [-.69,-.184,.44,.793]:
			var pin=Vector3(x+side*.011,y*half.y,.009)
			b.rod(pin,pin+Vector3.BACK*.005,.006,copper,b.METAL,7)
	b.box(Vector3(0.,half.y,-.016),Vector3(half.x*2.,.032,.052),walnut,b.WOOD)
	b.rod(Vector3(-half.x,half.y-.011,.01),Vector3(half.x,half.y-.011,.01),.005,copper,b.METAL,8)
	b.box(Vector3(0.,-half.y,.003),Vector3(half.x*2.,.021,.046),Color("7a6046"),b.METAL)
	lining=prop(b,self,"InsideReturn",12.)

func mount(w):
	var pivot=w.c.door_pivot("home_door")
	var leaf=pivot.get_node("Door")
	var bounds: AABB=leaf.transform*leaf.get_aabb()
	var size=Vector2(bounds.size.x-.095,bounds.size.y-.093)
	ink.shader=Hall
	ink.set_shader_parameter("plaster",Paint)
	ink.set_shader_parameter("timber",Meshwork.OAK)
	ink.set_shader_parameter("extent",size*.5)
	fit_reveal(size*.5)
	panel=MeshInstance3D.new()
	panel.mesh=QuadMesh.new()
	panel.mesh.size=size
	panel.material_override=ink
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	panel.set_meta("optical_only",true)
	add_child(panel)
	var resident=Cast.part(self,"Caller",Vector3.ZERO,Cast.reflections())
	coat.shader=Caller
	coat.set_shader_parameter("extent",size*.5)
	resident.material_override=coat
	resident.custom_aabb=AABB(Vector3(-size.x*.5,-size.y*.5,-.01),Vector3(size.x,size.y,.07))
	var kit=Fit.new()
	light=kit.light(self,Vector3(0,-.46,.33),Color("ffad69"),.38,2.37)
	light.shadow_enabled=false
	light.light_cull_mask=1
	kit.free()
	for s in [-1,1]:
		var wrist=Hand.new()
		add_child(wrist)
		wrist.scale=Vector3(-s,1.,1.)*1.43
		wrist.rotation=Vector3(.12,s*.79,s*1.53)
		wrist.position=Vector3(size.x*.435*s,.03+s*.21,-.029)
		wrist.flesh.set_shader_parameter("cuff",-.049)
		wrist.flesh.set_shader_parameter("ambient",.31)
		arms.append(wrist)

func sample(w,s: Dictionary,_dt: float):
	var c=w.c
	var door=c.door_pivot("home_door")
	if not is_instance_valid(door) or absf(door.rotation.y)>.025:
		hide()
		return
	global_transform=doorway(w)
	var i=int(s.depth)
	var since=time-s.next
	exposed=smoothstep(0.,.67,time-s.at)
	if i==3: exposed*=1.-smoothstep(2.04,2.38,since)
	if exposed<.002:
		hide()
		return
	var drop=1.-smoothstep(0.,.29,since)
	lining.visible=exposed>.88
	lining.position.z=-.062*(1.-smoothstep(.88,1.,exposed))
	var cue=Vector4(time,exposed,DEPTH[i]+.165*drop,drop)
	ink.set_shader_parameter("call",cue)
	coat.set_shader_parameter("call",cue)
	light.light_energy=exposed*(.26+.27*drop+.12*i)
	light.light_color=Color("ffba85").lerp(Color("df4836"),i/3.)
	for j in 2:
		var lift=smoothstep(.02+j*.125,.345+j*.125,since)*(1.-smoothstep(1.63,2.06,since))
		arms[j].visible=i==3 and lift>.013
		if arms[j].visible:
			arms[j].scale.y=1.42*lift
			arms[j].position.z=-.031+.009*sin(time*6.+j)
			arms[j].reach(time+j,.13+.38*smoothstep(.21,.81,since),.91)
	if rung!=i:
		if since<.51:
			c.game.sound.spatial("other_extension" if i==0 else "other_jamb",global_position,-16 if i==0 else -19+i)
		rung=i

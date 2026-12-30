extends "res://scripts/campaign/field_hardware.gd"
## A personal afterimage on the unoccupied side of the table. There is
## never another serving in the host's inventory, rack, or interaction ray.
const Food=preload("res://scripts/campaign/safe07_counter_service.gd")
const RIM=Color("15459c")
const RED=Color("d34936")
const LACQUER=Color("ad5a31")
const OTHER=Vector3(.025,.036,-.674)
# Handles are 16 mm across at the first ring and tips are only 7.
# Pitch from one contact to the next: the mat and hob are flat;
# a pair across the rim is supported on two chords of the porcelain.
const HotPlate=preload("res://scripts/campaign/pass_rail.gd")
const FLAT_SLOPE=.0045/.2325
const RIM_SLOPE=.0045/.260
const RIM_LIFT=.038+.0035-.039*RIM_SLOPE
const REST=Vector3(.245,.00755,-.172)
const STROKES=[.095,.39,.69]
const ANSWER=.171
var guest=preload("res://scripts/campaign/supper_guest.gd").new()
static var china: ArrayMesh
var sticks: Node3D
var dining=false
var bite: MeshInstance3D
var pair=[]
var opposite: Node3D
var empty: MeshInstance3D
var steam: MeshInstance3D
var rice: MeshInstance3D
var near_lamp: OmniLight3D
var last_bite=-1.
var transfer=1.
var seen=false
var mark_was_there=false
var mode=""
var knocks=0

# The morning pencil mark still uses the unbroken underside at -35 mm.
# The grey-blue rim is visible in both bowls. Only the LAST bite uncovers
# the whole printed rule on the inside face.
const ENAMEL=preload("res://assets/fieldwork/one_portion.png")
const WELL=[Vector2(0,-.022),Vector2(.045,-.022),Vector2(.077,-.018),Vector2(.101,-.006),Vector2(.120,.012),Vector2(.126,.032),Vector2(.131,.038)]
const OUTSIDE=[Vector2(0,-.035),Vector2(.055,-.035),Vector2(.057,-.03),
	Vector2(.074,-.028),Vector2(.102,-.014),Vector2(.121,.004),
	Vector2(.131,.018),Vector2(.133,.024),Vector2(.135,.031),Vector2(.135,.036)]

static func porcelain() -> MeshInstance3D:
	if china==null:
		var profile=OUTSIDE.duplicate()
		for i in range(WELL.size()-1,-1,-1):profile.append(WELL[i])
		var tool=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Separate the UV islands while retaining the same normal at each
		# join. Top-down print uses the guest's real viewing direction.
		var cursor=0
		for j in profile.size()-1:
			for side in 2:
				var ring=j+side
				var slope=profile[mini(profile.size()-1,ring+1)]-profile[maxi(0,ring-1)]
				var p=profile[ring]
				for i in 65:
					var v=Vector2.RIGHT.rotated(i*TAU/64.)
					var uv=Vector2(.75,.617)+v*p.x*Vector2(1.7,2.55)
					if j>=10:
						uv=Vector2(.25,.62)+v*p.x*Vector2(1.813,2.72)
					elif j>=3 and j<=6:
						var u=absf(i-32.)/32.
						uv=Vector2(.008+.984*u,.024+.199*(7.-ring)/4.)
					tool.set_uv(uv)
					tool.set_normal(Vector3(v.x*slope.y,-slope.x,v.y*slope.y).normalized())
					tool.set_color(RIM.srgb_to_linear() if j in [7,8,9] else Color.WHITE)
					tool.add_vertex(Vector3(v.x*p.x,p.y,v.y*p.x))
			for i in 64:
				var a=cursor+i
				if profile[j].x>0.:
					for k in [a,a+1,a+65]:tool.add_index(k)
				if profile[j+1].x>0.:
					for k in [a+1,a+66,a+65]:tool.add_index(k)
			cursor+=130
		var glaze=StandardMaterial3D.new()
		glaze.vertex_color_use_as_albedo=true; glaze.roughness=.29
		glaze.albedo_texture=ENAMEL
		glaze.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		tool.set_material(glaze)
		china=tool.commit()
	var shape=MeshInstance3D.new(); shape.mesh=china
	return shape

static func set_portion(food: MeshInstance3D,amount: float):
	food.visible=amount>.003
	var radius=sqrt(clampf(amount,.002,1.))
	food.scale=Vector3(radius,.45+.55*radius,radius)
	# Slide the meniscus down the inner wall instead of leaving a floating
	# disc as the portion shrinks (and on the opposite side, grows).
	var edge=radius*Food.FILL_RADIUS
	for j in range(1,WELL.size()):
		if edge>WELL[j].x:continue
		var h=remap(edge,WELL[j-1].x,WELL[j].x,WELL[j-1].y,WELL[j].y)
		food.position.y=h-food.scale.y*Food.FILL_Y
		break

# Short pairs of pitched ceramic modes with a dry wooden onset.
static func clink(hz: float) -> AudioStreamWAV:
	var data=PackedByteArray(); var rate=22050
	data.resize(int(.46*rate)*2)
	var phase=TAU*hz
	for i in data.size()/2:
		var t=float(i)/rate
		var knock=.21*exp(-100*t)*sin(phase*t*.41+sin(t*9081))
		var ring=.35*sin(phase*t)*exp(-14.*t)+.19*sin(phase*t*2.592)*exp(-22.*t)+.13*sin(phase*t*4.37)*exp(-35.*t)
		data.encode_s16(i*2,int((ring+knock)*minf(1.,t*1800.)*32767))
	var stream=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS; stream.mix_rate=rate; stream.data=data
	return stream

func install(c):
	name="UnclaimedPlace"
	add_child(guest); guest.install()
	# Leave the emptied vessel in front of the diner. Never create a
	# second serving, interaction target, ticket or inventory entitlement.
	empty=porcelain()
	add_child(empty)
	empty.name="OnePerPerson"
	empty.position.y=.041
	empty.hide()
	opposite=mount(self,OTHER)
	opposite.name="Reflection"
	opposite.add_child(porcelain())
	Food.fill_bowl(opposite)
	rice=opposite.get_node("RiceAndStew")
	steam=HotPlate.plume()
	opposite.add_child(steam); steam.position.y=.173
	near_lamp=light(opposite,Vector3(0,.225,-.055),Color("ffd998"),.12,.63)
	sticks=mount(self,REST)
	bite=MeshInstance3D.new()
	var spoonful=SphereMesh.new(); spoonful.radius=.018; spoonful.height=.027
	var stew=StandardMaterial3D.new(); stew.albedo_color=Color("f0bb65")
	spoonful.material=stew
	bite.mesh=spoonful; sticks.add_child(bite)
	bite.position=Vector3(0,.002,.005); bite.hide()
	for side in [-1,1]:
		var rod=mount(sticks,Vector3(side*.014,0,0))
		pair.append(rod)
		plate(rod,Vector3(0,0,.112),Vector3(.007,.007,.225),Color("dfad67"))
		plate(rod,Vector3(0,0,.28),Vector3(.015,.015,.115),LACQUER)
		for at in [.235,.247,.318]:
			plate(rod,Vector3(0,0,at),Vector3(.016,.016,.006),PAPER)
		plate(rod,Vector3(0,0,.281),Vector3(.016,.016,.059),RED)
		plate(rod,Vector3(0,0,.337),Vector3(.016,.016,.012),RIM)
	opposite.hide()
	if not c.game.sound.samples.has("supper_ping"):
		c.game.sound.samples.supper_ping=clink(1210.)
		c.game.sound.samples.supper_answer=clink(863.)

func lay(at: Vector3,yaw: float,tilt: float,gap: float):
	sticks.transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-tilt),at)
	for i in 2:
		pair[i].position.x=(2*i-1)*gap

func sounds(c,t: float):
	for stroke in STROKES:
		if last_bite<stroke and t>=stroke:
			c.game.sound.spatial("supper_ping",global_position,-14)
		if last_bite<stroke+ANSWER and t>=stroke+ANSWER:
			if stroke==STROKES.back():
				c.game.sound.spatial("step_scrape",guest.chair.global_position,-16)
			c.game.sound.spatial("supper_answer",opposite.global_position,-11)
			knocks+=1
	last_bite=t

func eat(c,t: float):
	if last_bite<0.: knocks=0
	sounds(c,t)
	guest.pose(t,STROKES,ANSWER,0.)
	var amount=0.; var age=0.
	for start in STROKES:
		amount+=smoothstep(start+.085,start+.184,t)/3.
		if t>=start: age=smoothstep(start,start+.261,t)
	set_portion(rice,amount)
	steam.visible=amount>.08
	# The other bowl slides up from the far edge as the first bite leaves.
	opposite.position=OTHER+Vector3(0,-.23*(1.-smoothstep(.0,.082,t)),-.596*(1.-smoothstep(.085,.285,t)))
	var raised=smoothstep(.015,.106,t)
	var lift=smoothstep(.025,.53,age)*(1.-smoothstep(.61,.986,age))
	# Take each bite out through the lower edge rather than stopping
	# in mid-air in the middle of the lens.
	var camera=c.game.local_player.camera
	var mouth=to_local(camera.to_global(Vector3(.057,-.168,-.148)))
	var tip=Vector3(.02,.093-.052*amount,.023).lerp(mouth,lift)
	tip.y+=.064*sin(PI*lift)
	var k=raised*(1.-smoothstep(.917,.997,t))
	lay(REST.lerp(tip,k)+Vector3.UP*(.12*sin(PI*k)),k*(.74+.52*lift),lerpf(FLAT_SLOPE,.5-.67*lift,k),.014-.004*k)
	bite.visible=age>.055 and age<.565
	dining=true

func sync(c,task: Dictionary,row: Dictionary,delta: float):
	var stage=c.public.stage
	var marked=row.get("rested_sticks",false)
	var first=not seen
	seen=true
	if marked and not mark_was_there and not first and stage=="intake":
		transfer=0.
	mark_was_there=marked
	mode="idle"
	dining=false
	bite.hide()
	empty.hide()
	if stage=="morning":
		mode="breakfast"
		guest.pose(0.,STROKES,ANSWER,1.)
		opposite.hide()
		var bowl=c.safe07.serving_bowls[0]
		sticks.visible=marked and bowl.visible
		if sticks.visible: on_counter(c.safe07.hot,0.)
		return
	var eating=task.get("action","")=="eat"
	var other_guest=c.public.safe07.activities.values().any(func(a): return a.action=="eat") and not eating
	var done=row.get("meal",false) and not other_guest
	if not eating: last_bite=-1.
	sticks.show()
	opposite.visible=done or eating
	if not done and not eating:
		guest.pose(0.,STROKES,ANSWER,0.)
		lay(REST,0.,FLAT_SLOPE,.014)
		return
	if eating:
		mode="eating"
		eat(c,clampf((float(c.public.total_time)-float(task.started))/c.safe07.DURATIONS.eat,0.,1.))
		return
	empty.visible=stage=="intake"
	mode="marked" if marked else "open"
	opposite.position=OTHER
	set_portion(rice,1.); steam.show()
	var prev=transfer
	transfer=minf(1.,transfer+delta/.61)
	if prev<.85 and transfer>=.85: c.game.sound.spatial("supper_ping",opposite.global_position,-11)
	guest.pose(1.,STROKES,ANSWER,transfer if marked else 0.)
	var k=smoothstep(.0,1.,transfer) if marked else 0.
	var across=OTHER+Vector3(-.169,RIM_LIFT,0)
	lay(REST.lerp(across,k)+Vector3.UP*(.253*sin(PI*k)),PI*.5*k,lerpf(FLAT_SLOPE,RIM_SLOPE,k)+.2*sin(PI*k),.014)

# The close-up sets the pair down behind the scale before the bowl
# leaves it. A hand taking just the ticket never touches the pair.
func on_counter(rail: Node3D,k: float):
	var across=HotPlate.EXTRA+Vector3(-.169,RIM_LIFT,.014)
	var rest=Vector3(across.x,HotPlate.TOP+.00355,-5.026)
	var at=across.lerp(rest,k)+Vector3.UP*(.071*sin(k*PI))
	var pose=Basis(Vector3.UP,PI*.5+.085)*Basis(Vector3.RIGHT,-lerpf(RIM_SLOPE,FLAT_SLOPE,k))
	sticks.global_transform=rail.global_transform*Transform3D(pose,at)

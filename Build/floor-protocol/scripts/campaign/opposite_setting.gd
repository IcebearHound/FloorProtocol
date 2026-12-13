extends "res://scripts/campaign/field_hardware.gd"
## A personal afterimage on the unoccupied side of the table. There is
## never another serving in the host's inventory, rack, or interaction ray.
const Food=preload("res://scripts/campaign/safe07_counter_service.gd")
const RIM=Color("173e41")
const RED=Color("d34936")
const LACQUER=Color("ad5a31")
const OTHER=Vector3(.025,.036,-.674)
const REST=Vector3(.245,.013,-.172)
const STROKES=[.095,.39,.69]
static var china: ArrayMesh
var sticks: Node3D
var pair=[]
var opposite: Node3D
var steam: MeshInstance3D
var rice: MeshInstance3D
var near_lamp: OmniLight3D
var last_bite=-1.
var transfer=1.
var seen=false
var mark_was_there=false
var mode=""
var knocks=0

# The enamel lip, foot and well share a single indexed mesh. Keep the
# original radius and underside plane: the morning pencil line goes there.
static func porcelain() -> MeshInstance3D:
	if china==null:
		var profile=[Vector2(0,-.035),Vector2(.055,-.035),Vector2(.057,-.03),
			Vector2(.074,-.028),Vector2(.102,-.014),Vector2(.121,.004),
			Vector2(.131,.018),Vector2(.133,.024),Vector2(.135,.031),Vector2(.135,.036),
			Vector2(.131,.038),Vector2(.126,.032),Vector2(.120,.012),Vector2(.101,-.006),
			Vector2(.077,-.018),Vector2(.045,-.022),Vector2(0,-.022)]
		var tool=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var white=Color("e5ddc6").srgb_to_linear()
		for j in profile.size():
			var slope=profile[mini(profile.size()-1,j+1)]-profile[maxi(0,j-1)]
			for i in 48:
				var v=Vector2.RIGHT.rotated(i*TAU/48.)
				var p=profile[j]
				tool.set_normal(Vector3(v.x*slope.y,-slope.x,v.y*slope.y).normalized())
				tool.set_color(RIM.srgb_to_linear() if j in [7,9,10] else white)
				tool.add_vertex(Vector3(v.x*p.x,p.y,v.y*p.x))
				if j==0: continue
				var a=(j-1)*48+i; var b=(j-1)*48+(i+1)%48
				for k in [a,b,a+48,b,b+48,a+48]: tool.add_index(k)
		var glaze=StandardMaterial3D.new()
		glaze.vertex_color_use_as_albedo=true; glaze.roughness=.29
		glaze.cull_mode=BaseMaterial3D.CULL_DISABLED
		tool.set_material(glaze)
		china=tool.commit()
	var shape=MeshInstance3D.new(); shape.mesh=china
	return shape

static func set_portion(food: MeshInstance3D,amount: float):
	food.visible=amount>.003
	var radius=sqrt(clampf(amount,.002,1.))
	food.scale=Vector3(radius,1.,radius)
	food.position.y=-.053*(1.-radius)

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
	opposite=mount(self,OTHER)
	opposite.name="Reflection"
	opposite.add_child(porcelain())
	Food.fill_bowl(opposite)
	rice=opposite.get_node("RiceAndStew")
	steam=MeshInstance3D.new()
	var sheet=QuadMesh.new(); sheet.size=Vector2(.285,.27)
	var mist=ShaderMaterial.new()
	mist.shader=Shader.new()
	mist.shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	float a=1.-UV.y;
	float w=UV.x-.5;
	float s=0.;
	for(int i=0;i<3;i++){
		float k=float(i)-1.;
		float x=w-.185*k-.082*sin(10.*a+4.*k-TIME*2.6)-a*.08*cos(19.*a+3.*k-TIME*3.);
		float pulse=.55+.45*cos(11.*a+5.*k-TIME*4.);
		s+=pulse*exp(-x*x/(.0018+.012*a));
	}
	ALBEDO=vec3(.92,.87,.74);
	ALPHA=.31*s*smoothstep(.0,.15,a)*(1.-smoothstep(.32,1.,a));
}"""
	steam.mesh=sheet; steam.material_override=mist
	steam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	opposite.add_child(steam); steam.position.y=.173
	near_lamp=light(opposite,Vector3(0,.225,-.055),Color("ffd998"),.12,.63)
	sticks=mount(self,REST)
	for side in [-1,1]:
		var rod=mount(sticks,Vector3(side*.014,0,0))
		pair.append(rod)
		plate(rod,Vector3(0,0,.112),Vector3(.010,.010,.225),Color("dfad67"))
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
		if last_bite<stroke+.171 and t>=stroke+.171:
			c.game.sound.spatial("supper_answer",opposite.global_position,-11)
			knocks+=1
	last_bite=t

func eat(c,t: float):
	if last_bite<0.: knocks=0
	sounds(c,t)
	var amount=0.; var age=0.
	for start in STROKES:
		amount+=smoothstep(start+.085,start+.184,t)/3.
		if t>=start: age=smoothstep(start,start+.261,t)
	set_portion(rice,amount)
	steam.visible=amount>.08
	# The other bowl slides up from the far edge as the first bite leaves.
	opposite.position=OTHER+Vector3(0,-.23*(1.-smoothstep(.0,.082,t)),-.596*(1.-smoothstep(.085,.285,t)))
	var raised=smoothstep(.0,.093,t)
	var lift=sin(PI*age)*(1.-smoothstep(.865,.94,t))
	var tip=Vector3(.02+.09*lift,.086+lift*.25,.04+lift*.37)
	var k=raised*(1.-smoothstep(.924,1.,t))
	lay(REST.lerp(tip,k)+Vector3.UP*(.12*sin(PI*k)),k*.48,k*(.44-.34*lift),.014-.006*k)

func sync(c,task: Dictionary,row: Dictionary,delta: float):
	var stage=c.public.stage
	var marked=row.get("rested_sticks",false)
	var first=not seen
	seen=true
	if marked and not mark_was_there and not first and stage=="intake":
		transfer=0.
	mark_was_there=marked
	mode="idle"
	if stage=="morning":
		mode="breakfast"
		opposite.hide()
		var bowl=c.safe07.serving_bowls[0]
		sticks.visible=marked and bowl.visible
		if sticks.visible:
			var away=c.safe07.service_view.inspecting
			var pose=Basis(Vector3.UP,PI*.5+.085)
			var at=bowl.position+Vector3(-.169,.043,.014)
			if away: at=Vector3(-.412,.978,-5.026)
			sticks.global_transform=c.map.global_transform*Transform3D(pose,at)
		return
	var eating=task.get("action","")=="eat"
	var other_guest=c.public.safe07.activities.values().any(func(a): return a.action=="eat") and not eating
	var done=row.get("meal",false) and not other_guest
	if not eating: last_bite=-1.
	sticks.show()
	opposite.visible=done or eating
	if not done and not eating:
		lay(REST,0.,0.,.014)
		return
	if eating:
		mode="eating"
		eat(c,clampf((float(c.public.total_time)-float(task.started))/c.safe07.DURATIONS.eat,0.,1.))
		return
	mode="marked" if marked else "open"
	opposite.position=OTHER
	set_portion(rice,1.); steam.show()
	var prev=transfer
	transfer=minf(1.,transfer+delta/.61)
	if prev<.85 and transfer>=.85: c.game.sound.spatial("supper_ping",opposite.global_position,-11)
	var k=smoothstep(.0,1.,transfer) if marked else 0.
	var across=OTHER+Vector3(-.168,.043,0)
	lay(REST.lerp(across,k)+Vector3.UP*(.253*sin(PI*k)),PI*.5*k,.2*sin(PI*k),.014)

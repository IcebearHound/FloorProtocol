extends "res://scripts/campaign/field_hardware.gd"
## Instruments mirror the host's actual notch and relay state. No local
## puzzle clock or extra input mode while the night shift is running.
const MINT=Color("a9d8ff")
const RUST=Color("b44928")
const COAL=Color("212829")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const FLAGS={
	"流量":Rect2i(4,3,878,212),"压力":Rect2i(891,3,878,212),
	"已关":Rect2i(4,226,878,212),"已排":Rect2i(891,226,878,212),
	"锁止":Rect2i(4,447,878,212),"待检修":Rect2i(891,447,878,212),
	"↑ 合闸":Rect2i(4,669,878,212),"已接通":Rect2i(891,669,878,212)
}
# The end ticks lie 235 px either side and 49 px below the spindle.
const SWEEP=1.777
var instruments={}
var lever: Node3D
var circuits=[]
var legend: MeshInstance3D
var relay_flag="待检修"

func disk(root: Node3D,at: Vector3,radius: float,depth: float,tint: Color) -> MeshInstance3D:
	var button=MeshInstance3D.new(); var cy=CylinderMesh.new()
	cy.top_radius=radius; cy.bottom_radius=radius; cy.height=depth; cy.radial_segments=32
	var enamel=StandardMaterial3D.new(); enamel.albedo_color=tint; enamel.roughness=.51
	cy.material=enamel; button.mesh=cy; button.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(button); button.position=at; button.rotation.x=PI*.5
	return button

func install_valve(root: Node3D,key: String):
	var closing=key=="facility_inlet"
	for old in ["Label","ProgressFront","ProgressBack","Lamp"]: root.get_node(old).hide()
	var body=mount(root,Vector3(0,0,.08))
	plate(body,Vector3.ZERO,Vector3(.96,.704,.098),Color("404552"))
	plate(body,Vector3(0,.018,.055),Vector3(.904,.61,.024),COAL)
	plate(body,Vector3(0,.31,.077),Vector3(.911,.026,.061),TRIM)
	lit(plate(body,Vector3(0,.291,.094),Vector3(.742,.01,.023),PAPER),Color("ffe1af"))
	var tag=mount(body,Vector3(0,.432,.015))
	plate(tag,Vector3.ZERO,Vector3(.96,.166,.061),INK)
	var header=Rect2i(4,365,1078,173) if closing else Rect2i(1090,365,1078,173)
	Press.face(tag,Vector3(0,0,.034),Vector2(.951,.158),"lift/plant",header,Basis.IDENTITY,.26)
	var wheel=root.get_node("Wheel")
	wheel.position=Vector3(-.179,.035,.287); wheel.scale=Vector3.ONE*1.85
	plate(wheel,Vector3.ZERO,Vector3(.017,.16,.012),TRIM)
	disk(body,Vector3(-.179,.035,.103),.115,.066,TRIM)
	disk(wheel,Vector3(0,0,.012),.024,.026,TRIM)
	disk(wheel,Vector3(0,.083,.022),.015,.061,INK)
	disk(wheel,Vector3(0,.083,.056),.016,.009,GOLD)
	var paint=StandardMaterial3D.new()
	paint.albedo_color=RUST; paint.metallic=.33; paint.roughness=.46
	wheel.get_node("Ring").material_override=paint
	var dial=mount(body,Vector3(.221,.052,.108))
	plate(dial,Vector3(0,0,.006),Vector3(.352,.352,.096),Color("404552"))
	var scale_face=Rect2i(3,3,620,619) if closing else Rect2i(630,3,621,619)
	Press.face(dial,Vector3(0,0,.056),Vector2(.345,.345),"lift/meter",scale_face,Basis.IDENTITY,.26)
	var needle=mount(dial,Vector3(0,.002,.064))
	plate(needle,Vector3(0,.046,0),Vector3(.012,.153,.007),WIRE)
	disk(dial,Vector3(0,.002,.078),.019,.019,INK)
	var caption=Press.face(dial,Vector3(0,-.073,.059),Vector2(.158,.05),"lift/flags",FLAGS["锁止"],Basis.IDENTITY,.35)
	var row=[]
	for i in 4:
		var at=Vector3(-.306+i*.204,-.22,.071)
		plate(body,at,Vector3(.187,.061,.024),TRIM)
		plate(body,at+Vector3(0,0,.014),Vector3(.174,.046,.008),INK)
		var bar=plate(body,at+Vector3(0,0,.019),Vector3(.159,.029,.006),MINT)
		lit(bar,MINT); row.append(bar)
	var key_light=light(body,Vector3(-.162,.237,.418),Color("ffe0b9"),.37,1.17)
	key_light.light_specular=.28
	instruments[key]={"ring":paint,"wheel":wheel,"needle":needle,"ticks":row,"label":caption,"flag":"锁止"}

func gauge_pose(key: String,t: float,stop: int,done: bool,reason: String):
	var part=instruments[key]
	var closing=key=="facility_inlet"
	part.needle.rotation.z=lerpf(-SWEEP,SWEEP,t)
	part.wheel.rotation.z=(-1. if closing else 1.)*TAU*t
	part.ring.albedo_color=TEAL if done else RUST
	var flag=("已关" if closing else "已排") if done else "锁止" if not reason.is_empty() else "流量" if closing else "压力"
	if part.flag!=flag:
		part.flag=flag
		Press.change(part.label,"lift/flags",FLAGS[flag],.35)
	for i in 4: part.ticks[i].visible=i<stop

func install_breaker(world):
	# Follow the installed lamp in both the editable floor and rebuilt floor.
	var led=world.wing.relays.relay_pump
	var body=mount(self,to_local(led.global_position)-Vector3(.36,.32,0))
	# The cover stops behind the live relay lamp; its face is 12.5 mm proud of the datum.
	plate(body,Vector3(0,0,-.004),Vector3(1.02,.872,.024),Color("404552"))
	plate(body,Vector3(-.132,0,.031),Vector3(.611,.755,.048),INK)
	plate(body,Vector3(.201,.305,.033),Vector3(.19,.101,.052),INK)
	Press.face(body,Vector3(.201,.305,.061),Vector2(.183,.093),"lift/meter",Rect2i(631,943,620,308),Basis.IDENTITY,.38)
	for i in 2:
		var x=-.311+i*.361
		plate(body,Vector3(x,.031,.059),Vector3(.096,.621,.049),TRIM)
		plate(body,Vector3(x,.031,.087),Vector3(.061,.58,.014),INK)
		var y=.12-i*.19
		var link=plate(body,Vector3(.256,y,.032),Vector3(.31,.145,.05),Color("325485"))
		Press.number(body,Vector3(.256,y,.06),Vector2(.246,.121),29+i)
		circuits.append(lit(link,MINT))
	plate(body,Vector3(.254,-.284,.035),Vector3(.361,.111,.056),INK)
	legend=Press.face(body,Vector3(.254,-.284,.066),Vector2(.349,.102),"lift/flags",FLAGS[relay_flag],Basis.IDENTITY,.46)
	lever=mount(body,Vector3(-.132,.031,.109))
	for x in [-.18,.18]:
		plate(lever,Vector3(x,0,.053),Vector3(.043,.054,.188),TRIM)
	plate(lever,Vector3(0,0,.164),Vector3(.472,.116,.121),PAINT)
	for x in [-.145,0,.145]: plate(lever,Vector3(x,0,.227),Vector3(.043,.015,.008),INK)
	light(body,Vector3(-.199,.049,.684),Color("d4e2ff"),.78,1.83).light_specular=.21

func breaker_pose(game,tasks):
	var s=game.state
	var done=s.get("wing_relays",{}).get("relay_pump",false)
	var t=1. if done else 0.
	for player in game.players.values():
		if not player.captured and player.hold_key=="relay_pump":
			t=maxf(t,player.hold_progress/game.world.wing.throw_duration("relay_pump"))
	lever.position.y=lerpf(-.214,.282,smoothstep(.03,.93,t))
	var ready=true
	for i in 2:
		var armed=s.get("facility_done",{}).get(tasks.VALVES[i],false)
		circuits[i].emission_energy_multiplier=.23 if armed else 0.
		ready=ready and armed
	var flag="已接通" if done else "↑ 合闸" if ready else "待检修"
	if flag!=relay_flag:
		relay_flag=flag
		Press.change(legend,"lift/flags",FLAGS[flag],.46)

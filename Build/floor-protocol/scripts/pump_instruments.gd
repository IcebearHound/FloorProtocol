extends "res://scripts/campaign/field_hardware.gd"
## Instruments mirror the host's actual notch and relay state. No local
## puzzle clock or extra input mode while the night shift is running.
const MINT=Color("9bfbd4")
const RUST=Color("b44928")
const COAL=Color("212829")
var instruments={}
var lever: Node3D
var circuits=[]
var legend: Label3D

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
	plate(body,Vector3.ZERO,Vector3(.96,.704,.098),CAST)
	plate(body,Vector3(0,.018,.055),Vector3(.904,.61,.024),COAL)
	plate(body,Vector3(0,.31,.077),Vector3(.911,.026,.061),TRIM)
	lit(plate(body,Vector3(0,.291,.094),Vector3(.742,.01,.023),PAPER),Color("ffe1af"))
	var tag=mount(body,Vector3(0,.432,.015))
	plate(tag,Vector3.ZERO,Vector3(.96,.166,.061),INK)
	plate(tag,Vector3(-.36,0,.034),Vector3(.208,.16,.011),WIRE if closing else TEAL)
	print_on(tag,Vector3(-.36,0,.044),"01" if closing else "02",.102)
	print_on(tag,Vector3(.084,0,.037),"进 水 隔 离" if closing else "管 路 泄 压",.086)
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
	disk(dial,Vector3.ZERO,.17,.076,TRIM)
	disk(dial,Vector3(0,0,.037),.157,.027,INK)
	var face=disk(dial,Vector3(0,0,.053),.141,.006,Color("dcc89c"))
	face.material_override=face.mesh.material; lit(face,PAPER).emission_energy_multiplier=.28
	for i in 17:
		var tick=mount(dial,Vector3(0,0,.059))
		tick.rotation.z=lerpf(-2.05,2.05,i/16.)
		plate(tick,Vector3(0,.111,0),Vector3(.011 if i%4==0 else .004,.034 if i%4==0 else .017,.003),WIRE if i<=3 else INK)
	var needle=mount(dial,Vector3(0,0,.064))
	plate(needle,Vector3(0,.046,0),Vector3(.012,.153,.007),WIRE)
	disk(dial,Vector3(0,0,.078),.019,.019,INK)
	var caption=print_on(dial,Vector3(0,-.08,.063),"",.039,INK)
	var row=[]
	for i in 4:
		var at=Vector3(-.306+i*.204,-.22,.071)
		plate(body,at,Vector3(.187,.061,.024),TRIM)
		plate(body,at+Vector3(0,0,.014),Vector3(.174,.046,.008),INK)
		var bar=plate(body,at+Vector3(0,0,.019),Vector3(.159,.029,.006),MINT)
		lit(bar,MINT); row.append(bar)
	var key_light=light(body,Vector3(-.162,.237,.418),Color("ffe0b9"),.37,1.17)
	key_light.light_specular=.28
	instruments[key]={"ring":paint,"wheel":wheel,"needle":needle,"ticks":row,"label":caption}

func gauge_pose(key: String,t: float,stop: int,done: bool,reason: String):
	var part=instruments[key]
	var closing=key=="facility_inlet"
	part.needle.rotation.z=lerpf(-2.05,2.05,t)
	part.wheel.rotation.z=(-1. if closing else 1.)*TAU*t
	part.ring.albedo_color=TEAL if done else RUST
	part.label.text=("已关" if closing else "已排") if done else "锁止" if not reason.is_empty() else "流量" if closing else "压力"
	for i in 4: part.ticks[i].visible=i<stop

func install_breaker(world):
	# Follow the installed lamp in both the editable floor and rebuilt floor.
	var led=world.wing.relays.relay_pump
	var body=mount(self,to_local(led.global_position)-Vector3(.36,.32,0))
	plate(body,Vector3(0,0,.014),Vector3(1.02,.872,.024),CAST)
	plate(body,Vector3(-.132,0,.036),Vector3(.611,.755,.038),INK)
	for i in 2:
		var x=-.311+i*.361
		plate(body,Vector3(x,.031,.059),Vector3(.096,.621,.049),TRIM)
		plate(body,Vector3(x,.031,.087),Vector3(.061,.58,.014),INK)
		var y=.12-i*.19
		var link=plate(body,Vector3(.256,y,.043),Vector3(.31,.145,.028),TEAL)
		print_on(body,Vector3(.256,y,.059),"进水" if i==0 else "泄压",.062)
		circuits.append(lit(link,MINT))
	plate(body,Vector3(.254,-.284,.056),Vector3(.361,.111,.014),INK)
	legend=print_on(body,Vector3(.254,-.284,.066),"",.058,GOLD)
	lever=mount(body,Vector3(-.132,.031,.109))
	for x in [-.18,.18]:
		plate(lever,Vector3(x,0,.053),Vector3(.043,.054,.188),TRIM)
	plate(lever,Vector3(0,0,.164),Vector3(.472,.116,.121),PAINT)
	for x in [-.145,0,.145]: plate(lever,Vector3(x,0,.227),Vector3(.043,.015,.008),INK)
	light(body,Vector3(-.199,.049,.684),Color("cce6cf"),.78,1.83).light_specular=.21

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
	legend.text="已接通" if done else "↑ 合闸" if ready else "待检修"

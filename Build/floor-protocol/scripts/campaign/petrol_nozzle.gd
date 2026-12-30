extends Node3D
## A single physical dispenser at island 02. All peers see the same gun,
## hinged cap and meter. Only the operating resident projects a hand over it.
const Power=preload("res://scripts/campaign/ride_power.gd")
const Lead=preload("res://scripts/campaign/charge_lead.gd")
const Kit=preload("res://scripts/campaign/casting_surface.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const WHITE=Color("fff5d5")
const DARK=Color("213133")
const GREEN=Color("65f4c2")
const PARKED=Vector3(0,-.29,.132)
const REEL=Vector3(.243,-.47,.034)
var gun: MeshInstance3D
var handle: Marker3D
var trigger: MeshInstance3D
var hose=ImmediateMesh.new()
var rubber=StandardMaterial3D.new()
var cap: Node3D
var hinge: Node3D
var readout: Label3D
var click: AudioStreamPlayer3D
var motor: AudioStreamPlayer3D
var step=""
var reach=0.
var progress=0.
var previous=Transform3D.IDENTITY

func label(parent: Node3D,at: Vector3,words: String,scale_by: float,tint: Color) -> Label3D:
	var line=Label3D.new()
	parent.add_child(line)
	line.position=at; line.font=FONT; line.text=words
	line.font_size=40; line.pixel_size=scale_by; line.modulate=tint
	line.outline_size=4; line.visibility_range_end=23.
	return line

func emitter(parent: Node3D,stream: AudioStream,volume: float) -> AudioStreamPlayer3D:
	var node=AudioStreamPlayer3D.new()
	parent.add_child(node)
	node.bus="SFX"; node.stream=stream; node.volume_db=volume
	node.unit_size=2.; node.max_distance=13.
	return node

func install(chapter):
	name="CommunityPump92"
	chapter.map.add_child(self)
	global_transform=Transform3D(Basis(Vector3.UP,PI*.5),chapter.ORIGIN+Power.PUMP)
	set_meta("gameplay_dynamic",true)
	# The cabinet wraps the native pump, facing the empty east lane.
	var steel=Kit.new()
	steel.casting(Vector3(0,.035,-.145),Vector3(.752,1.06,.31),.066,Kit.IRON)
	steel.casting(Vector3(0,.381,.018),Vector3(.68,.29,.046),.027,Kit.JADE)
	steel.casting(Vector3(0,.32,.043),Vector3(.594,.108,.011),.009,Kit.RUBBER)
	steel.casting(Vector3(0,-.103,.02),Vector3(.34,.575,.046),.048,Kit.RUBBER)
	steel.casting(Vector3(0,-.322,.084),Vector3(.181,.08,.128),.022,Kit.ORANGE)
	for s in [-1.,1.]:
		steel.stud(Vector3(.319*s,.193,.017))
		steel.box(Vector3(0,.125+.04*s,.046),Vector3(.121,.026,.043),Color.WHITE,Kit.IRON)
	steel.rod(REEL+Vector3.BACK*.031,REEL-Vector3.BACK*.047,.045,Color.WHITE,Kit.ZINC,16)
	steel.attach(self,"Dispenser")
	label(self,Vector3(0,.45,.05),"92  /  自助加油",.00165,WHITE)
	readout=label(self,Vector3(0,.32,.056),"请先熄火",.0015,GREEN)
	# A low stencil leaves the trolley aisle and the story's blue P untouched.
	var paint=Kit.new()
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var corner=Power.LANE+Vector3(.91*x,.012,1.45*z)
			paint.box(corner-Vector3.RIGHT*x*.23,Vector3(.51,.004,.057),Kit.BELT)
			paint.box(corner-Vector3.BACK*z*.295,Vector3(.057,.004,.64),Kit.BELT)
	paint.attach(self,"MotorcycleLane").global_transform=Transform3D(Basis.IDENTITY,chapter.ORIGIN)
	var stencil=label(self,Vector3.ZERO,"92    自 助",.0047,Kit.BELT)
	stencil.global_transform=Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-PI*.5),chapter.ORIGIN+Power.LANE+Vector3(0,.015,-1.19))
	build_gun()
	build_cap()
	click=emitter(gun,preload("res://assets/five-day/authored/forecourt-contact.wav"),-17.)
	motor=emitter(self,preload("res://assets/five-day/authored/forecourt-mesh.wav"),-28.)
	motor.pitch_scale=.76
	stow()

func build_gun():
	var casting=Kit.new()
	# The tip is the origin. Keep it in the neck when the lever is pulled.
	casting.tube([Vector3.DOWN*.019,Vector3.UP*.077,Vector3(0,.149,.065),Vector3(0,.16,.151)],.014,Color.WHITE,Kit.ZINC)
	casting.rod(Vector3.UP*.022,Vector3.UP*.04,.032,Color.WHITE,Kit.RUBBER,20)
	casting.casting(Vector3(0,.16,.165),Vector3(.091,.107,.146),.032,Kit.ORANGE)
	casting.rod(Vector3(0,.16,.207),Vector3(0,.16,.367),.029,Color.WHITE,Kit.RUBBER,16)
	casting.rod(Vector3(0,.16,.355),Vector3(0,.16,.401),.032,Color.WHITE,Kit.ZINC,12)
	casting.tube([Vector3(0,.15,.142),Vector3(0,.061,.163),Vector3(0,.043,.287),Vector3(0,.064,.329),Vector3(0,.155,.348)],.012,DARK,Kit.IRON)
	for i in 6:
		casting.rod(Vector3(0,.16,.398+i*.009),Vector3(0,.16,.405+i*.009),.026-i*.0015,Color.WHITE,Kit.RUBBER)
	gun=casting.attach(self,"Nozzle")
	label(gun,Vector3(0,.163,.241),"92",.00069,WHITE)
	handle=Marker3D.new()
	gun.add_child(handle); handle.name="Grip"; handle.position=Vector3(0,.154,.28)
	var metal=Kit.new()
	metal.tube([Vector3.ZERO,Vector3(0,-.032,.049),Vector3(0,-.035,.111)],.008,Color.WHITE,Kit.ZINC)
	trigger=metal.attach(gun,"Lever"); trigger.position=Vector3(0,.119,.196)
	var tube=MeshInstance3D.new()
	add_child(tube); tube.name="Hose"; tube.mesh=hose
	rubber.vertex_color_use_as_albedo=true; rubber.vertex_color_is_srgb=true
	rubber.cull_mode=BaseMaterial3D.CULL_DISABLED; rubber.roughness=.68

func build_cap():
	cap=Node3D.new(); cap.name="FuelNeck"; add_child(cap)
	var neck=Kit.new()
	neck.rod(Vector3.DOWN*.005,Vector3.UP*.005,.048,Color.WHITE,Kit.ZINC,24)
	neck.rod(Vector3.UP*.005,Vector3.UP*.006,.035,DARK,Kit.RUBBER,24)
	neck.turn(Vector3.UP*.006,[Vector2(.034,0),Vector2(.029,.002)],WHITE,Kit.COPPER,24)
	neck.attach(cap,"Seal")
	hinge=Node3D.new(); cap.add_child(hinge); hinge.position=Vector3(0,.008,-.046)
	var lid=Kit.new()
	lid.rod(Vector3.BACK*.046,Vector3(0,.011,.046),.046,Color.WHITE,Kit.ZINC,24)
	lid.rod(Vector3(.029,0,0),Vector3(-.029,0,0),.006,DARK,Kit.IRON)
	lid.box(Vector3(0,.012,.046),Vector3(.048,.007,.011),WHITE,Kit.COPPER)
	lid.attach(hinge,"Bung")

func sound(next: String):
	if step!=next:
		if step!="":
			click.pitch_scale={"take":.88,"pour":1.11,"lift":1.38,"rest":.78}[next]
			click.play()
		step=next
	if step=="pour":
		if not motor.playing: motor.play()
	elif motor.playing: motor.stop()

func stow():
	reach=0.; progress=0.; cap.hide()
	readout.text="请先熄火"; readout.modulate=GREEN
	sound("rest")
	pose(PARKED,0.,0.,0.)

func present(v,state: Dictionary,litres: float,dt: float,replica: bool):
	if state.is_empty() or v==null:
		if step!="rest": stow()
		return
	cap.show()
	cap.global_transform=v.frame.translated_local(v.cap())
	var at=to_local(cap.global_position)
	# A remote hand animates between ordinary snapshot ticks. Its visual
	# clock cannot get ahead of a confirmed insertion or open the valve.
	var target=float(state.progress)
	var duration=Power.STOW if state.returning else Power.CONNECT
	progress=move_toward(progress,target,dt*1.2/duration) if replica else target
	var t=progress
	var pouring=t>=1. and not state.returning
	sound("lift" if state.returning else "pour" if pouring else "take")
	var capacity=Power.tank(v.code)
	var words="%.2f / %d L"%[litres,capacity]
	if readout.text!=words: readout.text=words
	readout.modulate=GREEN if litres>=capacity else Kit.BELT
	hinge.rotation.x=-1.97*smoothstep(.16,.57,t)
	var travel=smoothstep(.06,.79,t)
	var tip=PARKED.lerp(at+Vector3.UP*.145,travel)
	# The usual stance is between tank and pump. Pass the nozzle around
	# the right shoulder and let the reel pay out on the same side.
	var toward=to_local(state.grip)-at
	var side=Vector3.UP.cross(toward).normalized()
	tip+=(Vector3.UP*.312+side*.45)*sin(travel*PI)
	tip.y-=.138*smoothstep(.78,.99,t)
	var yaw=atan2(toward.x,toward.z)*travel
	reach=smoothstep(.12,.65,t)
	pose(tip,yaw,.19*sin(travel*PI),smoothstep(.93,1.,t) if not state.returning else 0.,side*.56*travel)

func pose(tip: Vector3,yaw: float,tilt: float,pressure: float,around=Vector3.ZERO):
	gun.transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt),tip)
	trigger.rotation.x=-pressure*.29
	if previous==gun.transform: return
	previous=gun.transform
	var end=gun.transform*Vector3(0,.16,.45)
	var sag=around+Vector3.DOWN*clampf(.83-.12*end.length(),.39,.83)
	Lead.cable(hose,rubber,REEL,REEL+Vector3.BACK*.35+sag,end+gun.basis.z*.23+sag,end,Vector3.INF,.016,Color("96bc9d"))

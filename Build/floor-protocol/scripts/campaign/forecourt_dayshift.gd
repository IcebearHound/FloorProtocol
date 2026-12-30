extends "res://scripts/campaign/field_hardware.gd"
## A customer at each occupied pump, a waiting passenger and a cab driver.
## These stay on the public side; only the figure in the yellow light is a
## moving story actor. The ticket, shutter and NPC poses use the same shift.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Waiting=preload("res://scripts/campaign/forecourt_waiting.gd")
const Supplies=preload("res://scripts/campaign/forecourt_supply.gd")
const Print=preload("res://scripts/campaign/forecourt_print.gd")
const MotorPool=preload("res://scripts/campaign/forecourt_fleet.gd")
const CabInk=Color("452e26")
const Stamp=Color("a12d20")
var fleet=MotorPool.new()
var regulars: Node3D
var driver: Node3D
var ticket: Node3D
var cup: Node3D
var splash: Node3D
var staff
var patron
var porter
var passenger
var last_pose=-1
var seen_receipt=false
var reading
var watching
var waiting
var glance
var wall_clock: Label3D
var statement

# Only turn the neck. The map, milk crate and handbag stay in the
# customers' hands even when the sound interrupts their attention.
class Glance extends SkeletonModifier3D:
	var head=-1
	var subject: Node3D
	var tilt=0.
	var turn=0.
	func _process_modification_with_delta(_delta: float):
		if head<0 or not subject.is_visible_in_tree(): return
		var rig=get_skeleton()
		var pose=rig.get_bone_global_pose(head)
		var axes=rig.global_basis.inverse()*subject.global_basis
		pose.basis=Basis(axes.y.normalized(),turn)*Basis(axes.x.normalized(),tilt)*pose.basis
		rig.set_bone_global_pose(head,pose)

# Bring the driver to the physical contact on each side of the board.
# His left hand catches the rim just as he turns towards the second voice.
class ShowSlip extends "res://scripts/campaign/linen_grip.gd":
	var board: Node3D
	var cup: Node3D
	var point=0.
	var tip=0.
	func _process_modification_with_delta(_delta: float):
		if not actor.is_visible_in_tree() or point<=.001: return
		var right=world_pose(chains.right.hand).origin
		var handle=board.to_global(Vector3(-.059,.187,-.091))
		solve("right",right.lerp(handle,point))
		var left=world_pose(chains.left.hand).origin
		var rim=cup.to_global(Vector3(0,.079,-.104))
		solve("left",left.lerp(rim+Vector3.UP*(.06*(1.-tip)),point))

func look(body):
	var motion=Glance.new()
	motion.subject=body
	body.skeleton.add_child(motion)
	for i in body.skeleton.get_bone_count():
		if body.Motion.tag(body.skeleton.get_bone_name(i))=="head":
			motion.head=i
			break
	return motion

func lettering(parent: Node3D,at: Vector3,words: String,size: float,ink: Color,reach: float):
	var inked=print_on(parent,at,words,size,ink)
	inked.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Street.detail(inked,reach)
	return inked

func fit(yard):
	name="StationLife"
	add_child(fleet)
	fleet.fit()
	var counter=Vector3(Sheet.TICKET.x,.125,Sheet.TICKET.z)
	var rest=Waiting.new()
	rest.rest_stop()
	var seats=rest.mount(self,"WaitForTyres",1,0.)
	seats.position=counter
	Print.mount(seats,Vector3(-1.39,2.446,.659),Vector2(2.378,.339),Print.LED,Print.REST,0.,.08,37.)
	Print.mount(seats,Vector3(0,.751,.134),Vector2(.949,.141),Print.LED,Print.CUP,0.,.08,21.)
	# Read the current time and the time on the slip without a map or a
	# HUD. Use the very same story clock as the punch machine on island 01.
	var clock=mount(self,Vector3(-115.658,1.798,15.735))
	plate(clock,Vector3.ZERO,Vector3(.565,.245,.089),CabInk)
	plate(clock,Vector3(0,0,.045),Vector3(.529,.207,.014),TRIM)
	plate(clock,Vector3(0,0,.053),Vector3(.512,.19,.008),INK)
	wall_clock=lettering(clock,Vector3(0,0,.059),"",.184,Color("ffb471"),16.)
	wall_clock.font=preload("res://assets/fonts/Oswald-Variable.ttf")
	yard.solid(Vector3(-117,.402,16.16),Vector3(3.71,.56,.726))
	yard.solid(counter+Vector3(0,.442,-.401),Vector3(1.132,.886,1.01))
	yard.solid(counter+Vector3(.817,.236,-.422),Vector3(.465,.479,.921))
	driver=mount(self,Vector3.ZERO)
	driver.name="WaitingForHisCab"
	var china=Waiting.new()
	china.drink_cup()
	cup=china.mount(driver,"KnockedTea",1,12.)
	cup.position=counter+Vector3(.386,.905,-.097)
	var spill=Waiting.new()
	spill.spilled()
	splash=spill.mount(driver,"TeaOnTheWood",1,12.)
	splash.position=counter+Vector3(.357,.905,.039)
	splash.hide()
	ticket=mount(driver,Sheet.TICKET)
	var note=Waiting.new()
	note.stub()
	note.attach(ticket,"DriversCopy")
	lettering(ticket,Vector3(-.052,.119,.021),"03   补胎取车联",.048,Stamp,9.)
	lettering(ticket,Vector3(-.052,.001,.021),Sheet.PLATE,.068,CabInk,9.)
	lettering(ticket,Vector3(-.052,-.116,.021),"13:40  前胎外送",.044,CabInk,9.)
	lettering(ticket,Vector3(.204,.001,.022),"取",.048,Stamp,9.)
	ticket.rotation.x=-.39
	# A mobile air unit against the outside rail. No solid across the
	# northern walk or in front of the orange manual override.
	var rack=Supplies.new()
	rack.air_cart()
	var air=rack.mount(self,"AirAndSpareTyres",1,0.)
	air.position=Sheet.AIR
	Print.mount(air,Vector3(0,1.45,1.02),Vector2(.819,.323),Print.LANE,Print.INFLATE,0.,.09,24.)
	yard.solid(Sheet.AIR+Vector3(0,.772,.05),Vector3(.862,1.547,2.13))
	var cones=Supplies.new()
	for p in [Vector3(-100.06,0,22.22),Vector3(-104.127,0,21.73),Vector3(-99.202,0,22.07)]:
		cones.bollard(p)
		yard.solid(p+Vector3.UP*.271,Vector3(.236,.548,.236))
	cones.mount(self,"ServiceCones",1,38.)
	var apron=Supplies.new(); apron.protect()
	var fixture=apron.bake()
	for x in [Sheet.ISLAND_01,Sheet.ISLAND_02]:
		var island=MeshInstance3D.new(); island.mesh=fixture
		add_child(island); island.position=Vector3(x,.12,33.74)
		Street.detail(island,49.)
		yard.solid(Vector3(x,.692,33.74),Vector3(.627,1.132,1.925))
		for z in [31.444,36.036]: yard.solid(Vector3(x,.527,z),Vector3(1.611,.839,.154))
	regulars=mount(self,Vector3.ZERO)
	regulars.name="MilkAndFuel"
	var cycle=preload("res://scripts/campaign/forecourt_bicycle.gd").new()
	cycle.assemble()
	var bicycle=cycle.mount(regulars,"AfterTheMarket",1,34.)
	bicycle.position=Sheet.BIKE
	bicycle.rotation.y=-.141
	var crates=Supplies.new()
	crates.trolley()
	crates.mount(regulars,"BottleReturns",1,42.).position=Sheet.BOTTLES
	var low=Supplies.new()
	low.crate(Vector3.ZERO,false)
	low.crate(Vector3.UP*.29,false)
	low.crate(Vector3.UP*.58,true)
	low.mount(regulars,"MorningMilk",1,42.).position=Vector3(-118.69,.126,16.35)
	var notice=mount(regulars,Vector3(-118.61,1.672,15.75))
	plate(notice,Vector3.ZERO,Vector3(1.043,.715,.013),Color("36567c"))
	plate(notice,Vector3(0,-.122,.01),Vector3(1.004,.427,.011),PAPER)
	lettering(notice,Vector3(0,.211,.014),"槐 荫 鲜 奶",.143,PAPER,24.)
	lettering(notice,Vector3(0,-.023,.019),"午班 14:00 到站",.109,Stamp,19.)
	lettering(notice,Vector3(0,-.221,.019),"↓ 空瓶请放筐里",.092,Color("37476b"),16.)
	var barrow=StaticBody3D.new()
	fleet.customers.add_child(barrow)
	fleet.collision(barrow,Sheet.BIKE+Vector3.UP*.512,Vector3(1.948,1.024,.59))
	fleet.collision(barrow,Sheet.BOTTLES+Vector3(0,.445,0),Vector3(.727,.891,1.082))
	fleet.collision(barrow,Sheet.BOTTLES+Vector3(.082,.79,.918),Vector3(.538,1.58,.545))
	fleet.collision(barrow,Sheet.FILL+Vector3(-1.39,.755,.747),Vector3(.54,1.51,.58))
	fleet.collision(barrow,Sheet.FILL+Vector3(-1.73,.41,1.39),Vector3(1.861,.772,.34))

func person(group: Node3D,skin: String,at: Vector3,angle: float,pose: String):
	var body=preload("res://scripts/staff_avatar.gd").new()
	group.add_child(body)
	body.position=at; body.rotation.y=angle
	body.build(false,3,skin if skin.begins_with("cast/") else "cast/psx/Character_"+skin)
	body.remove_from_group("dialogue_actors")
	body.locomotion=pose
	return body

# Locate the load between the live palms, rather than fixing the hands
# to an unchanging world point when a customer turns to look at the bay.
func carried(body,parcel: Node3D,offset: Vector3):
	var rig: Skeleton3D=body.skeleton
	var palms=[]
	for i in rig.get_bone_count():
		if body.Motion.tag(rig.get_bone_name(i)) in ["left_hand","right_hand"]: palms.append(i)
	if palms.size()!=2: return
	var locate=func():
		if not body.is_visible_in_tree(): return
		var middle=(rig.get_bone_global_pose(palms[0]).origin+rig.get_bone_global_pose(palms[1]).origin)*.5
		parcel.position=body.to_local(rig.to_global(middle))+offset
	rig.skeleton_updated.connect(locate)
	locate.call()

func cast():
	staff=person(regulars,"07",Sheet.FILL+Vector3(-1.39,0,.747),1.19,"interact")
	porter=person(regulars,"08",Sheet.BOTTLES+Vector3(.082,0,.918),-3.05,"carry_idle")
	passenger=person(regulars,"29_Female",Vector3(-116.915,.242,16.188),.085,"seated")
	patron=person(driver,preload("res://scripts/campaign/residential_cast.gd").SKINS[Sheet.DRIVER],Sheet.OWNER,.26,"idle")
	reading=look(staff)
	watching=look(porter)
	waiting=look(passenger)
	glance=look(patron)
	statement=ShowSlip.new()
	statement.board=ticket
	statement.cup=cup
	statement.bind(patron)
	var batch=Supplies.new()
	batch.crate(Vector3.ZERO,true)
	var bottles=batch.mount(porter,"FreshMilk",1,38.)
	bottles.scale=Vector3(.513,.805,.65)
	carried(porter,bottles,Vector3(0,-.137,.069))
	var atlas=Supplies.new()
	atlas.road_atlas()
	var guide=atlas.mount(staff,"RoadAtlas",1,31.)
	guide.rotation.x=-.24
	guide.scale.x=.81
	var caption=lettering(guide,Vector3(.132,.03,.006),"公路\n地图",.044,PAPER,9.)
	caption.rotation.y=-.195
	carried(staff,guide,Vector3(0,.044,.04))
	var purse=Waiting.new()
	purse.handbag()
	var bag=purse.mount(passenger,"ClaspBag",1,22.)
	bag.position=Vector3(0,.612,.246)

func present(fuel,near: bool,now: float):
	var f=fuel.c.public.five_day
	var active=f.event=="D2-03"
	var open=active or f.event in ["D1-01","D1-02","D1-03","D1-04","D2-01","D2-02"]
	var has_taxi=active or f.world.has("fuel")
	var alerted=active and f.done.has("cart") and not f.done.has("rollcall") and not f.done.has("isolate")
	fleet.present(open,has_taxi,alerted,now)
	regulars.visible=open and near
	driver.visible=active and near
	if near:
		var minutes=fuel.w.Rules.minute(fuel.c.public)
		wall_clock.text="%02d:%02d"%[minutes/60,minutes%60]
	if not near or not open: return
	if not is_instance_valid(patron): cast()
	# Both regulars stop what they are doing at the sound. Keep a slight
	# difference in timing; they are not a pair of synchronized extras.
	var turn=1. if alerted else .0
	staff.rotation.y=lerp_angle(staff.rotation.y,lerpf(1.19,3.,turn),.087)
	porter.rotation.y=lerp_angle(porter.rotation.y,-3.05 if not alerted else 2.19,.061)
	staff.locomotion="carry_idle" if alerted else "interact"
	reading.tilt=lerpf(reading.tilt,.03 if alerted else .45+.05*cos(now*.94),.135)
	reading.turn=.083*sin(now*1.19)
	watching.tilt=lerpf(watching.tilt,-.015 if alerted else .194+.072*sin(now),.113)
	waiting.turn=lerpf(waiting.turn,.808 if alerted else .276*sin(now*.47),.081)
	waiting.tilt=.088+.061*sin(now*.91)
	passenger.rotation.y=.07+.064*sin(now*.48)+turn*.17
	if not active: return
	var signed=Sheet.attendant(f)
	var giving=Sheet.calling(f)
	var pose=2 if giving else 1 if alerted else 0
	if pose!=last_pose:
		patron.locomotion="offer" if giving else "idle"
		last_pose=pose
	patron.rotation.y=lerp_angle(patron.rotation.y,[.193,1.125,.046][pose],.114)
	glance.turn=lerpf(glance.turn,.064*sin(now*.55) if not signed else .66,.108)
	glance.tilt=.166 if giving else .057
	ticket.rotation.x=lerpf(ticket.rotation.x,-.36 if giving else -1.244 if signed else -.665,.16)
	ticket.position.y=1.05+.205*cos(ticket.rotation.x)
	ticket.position.z=16.805+.205*sin(ticket.rotation.x)
	var elapsed=now-float(f.world.fuel.claim_at) if signed else 0.
	var tilt=smoothstep(.04,.32,elapsed)*1.45
	statement.point=lerpf(statement.point,1. if giving else 1.-smoothstep(.17,.57,elapsed) if signed else 0.,.16)
	statement.tip=smoothstep(.0,.12,elapsed)
	cup.rotation.x=tilt
	cup.position.y=1.03+.032*sin(tilt)
	splash.visible=elapsed>.23
	if splash.visible: splash.scale.x=maxf(.01,smoothstep(.23,.66,elapsed))
	if signed and not seen_receipt:
		if elapsed<.38: fuel.c.game.sound.spatial("desk_paper",ticket.global_position,-14.)
		seen_receipt=true
	elif not signed: seen_receipt=false

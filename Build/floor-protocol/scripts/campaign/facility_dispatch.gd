extends "res://scripts/campaign/field_hardware.gd"
## A live landing, not a cutscene. The visitor occupies only the shallow
## recess behind the leaves. The actual call station and exit checks stay put.
const Car=preload("res://scripts/campaign/dispatch_car.gd")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
var cabin=Car.new()
var intake=preload("res://scripts/campaign/dispatch_intake.gd").new()
var stop=StaticBody3D.new()
var backing: MeshInstance3D
var slot=[]
var shutter: MeshInstance3D
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Signals=preload("res://scripts/facility_signals.gd")
const STOP=Color("ff734c")
const BRASS=Color("ad8962")
const JAM=2.25
var chapter
var leaves=[]
var lamps=[]
var sign: Label3D
var car: Label3D
var lift_mark: Sprite3D
var status=""
var beam: OmniLight3D
var inside: OmniLight3D
var visitor={}
var elapsed=-1.
var tag: Label3D
var pocket
var seams=[]
var path_legs=[]
var icons={}
var placard: Node3D
var working=false
var gate_sign: Label3D

func build(c):
	chapter=c
	name="LiftDispatch"
	position=Vector3(0,0,19.32); rotation.y=PI
	var world=c.game.world
	# Stop at the new threshold rather than clipping through the recess.
	# The existing call panel is on the wall to the left, outside this body.
	add_child(cabin)
	add_child(stop)
	stop.collision_layer=1; stop.collision_mask=2
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(3.65,2.72,.67)
	stop.add_child(shape); shape.position=Vector3(0,1.36,-.165)
	# Sill, reveal, light box, alternating strips and two scuffed steel leaves.
	backing=plate(self,Vector3(0,1.37,-.39),Vector3(3.05,2.74,.11),INK)
	plate(self,Vector3(0,.025,.014),Vector3(3.14,.05,.41),TRIM)
	for i in 4: plate(self,Vector3(0,.052,-.083+i*.071),Vector3(2.99,.007,.019),INK)
	var steel=world.mat("788586",.36,.52)
	steel.albedo_texture=preload("res://assets/textures/plaster.jpg")
	var jamb=world.mat("465353",.52,.55)
	for side in [-1,1]:
		var leaf=mount(self,Vector3(.69*side,1.37,.012))
		leaves.append(leaf)
		var panel=plate(leaf,Vector3.ZERO,Vector3(1.37,2.68,.074),CAST); panel.material_override=steel
		plate(leaf,Vector3(-side*.66,0,.044),Vector3(.034,2.68,.027),INK)
		plate(leaf,Vector3(-side*.619,0,.043),Vector3(.016,2.68,.015),TRIM)
		for y in [-1.066,.83]:
			plate(leaf,Vector3(0,y,.044),Vector3(1.21,.017,.015),INK)
		Wayfinding.enamel(leaf,Vector3(0,-.185,.046),Vector3(1.217,.224,.019),Color("a32f23"))
		plate(leaf,Vector3(0,-.308,.046),Vector3(1.217,.016,.017),BRASS)
		print_on(leaf,Vector3(-side*.274,-.191,.059),"隔 离 区" if side<0 else "严 禁 进 入",.109,Color("e1d9b8"))
		Wayfinding.emblem(leaf,Vector3(side*.095,-.185,.06),"lock" if side<0 else "no_entry",.161,Color("e1d9b8"))
		for i in 4:
			plate(leaf,Vector3(side*(.258+i*.083),-.186,.059),Vector3(.036,.146,.007),BRASS).rotation.z=side*.41
		for line in 7:
			plate(leaf,Vector3(0,-.87+.052*line,.045),Vector3(.54,.018,.008),INK)
		# The sleeves occlude the sliding leaves when the cab is visible.
		var post=plate(self,Vector3(side*1.608,1.38,.014),Vector3(.46,2.76,.34),CAST)
		post.material_override=jamb
		plate(self,Vector3(side*1.415,1.38,.199),Vector3(.063,2.73,.055),INK)
		plate(self,Vector3(side*1.81,1.38,.193),Vector3(.048,2.73,.033),TRIM)
		for y in [.29,1.535,2.52]:
			var lamp=plate(self,Vector3(side*1.417,y,.223),Vector3(.022,.318,.014),PAPER)
			lamps.append(lit(lamp,STOP))
		plate(self,Vector3(side*2.372,1.38,.119),Vector3(1.088,2.76,.069),CAST).material_override=jamb
		for j in 4:
			plate(self,Vector3(side*2.37,.19+j*.043,.158),Vector3(.878,.018,.016),INK)
	plate(self,Vector3(0,2.76,.009),Vector3(3.7,.302,.362),INK)
	plate(self,Vector3(0,2.62,.154),Vector3(3.42,.031,.092),TRIM)
	car=print_on(self,Vector3(.14,2.768,.203),"07",.189,STOP)
	lift_mark=Wayfinding.emblem(self,Vector3(0,2.768,.203),"lift",.218,STOP)
	# Flush face over the existing interactive call box, never a second ray.
	var panel=mount(self,Vector3(-2.35,1.29,.193))
	plate(panel,Vector3.ZERO,Vector3(1.026,1.356,.068),INK)
	plate(panel,Vector3(0,.023,.036),Vector3(.917,1.16,.016),CAST)
	plate(panel,Vector3(0,.256,.054),Vector3(.84,.52,.026),Color("0c1717"))
	sign=print_on(panel,Vector3(0,.336,.074),"",.137,STOP)
	tag=print_on(panel,Vector3(0,.127,.074),"",.072,PAPER)
	# A brass intake instead of a second "confirm" button. The six cells
	# fill with the actual hold and empty again if the carrier looks away.
	plate(panel,Vector3(-.18,-.26,.087),Vector3(.428,.156,.09),BRASS)
	plate(panel,Vector3(-.18,-.26,.138),Vector3(.386,.11,.032),INK)
	shutter=plate(panel,Vector3(-.18,-.303,.16),Vector3(.366,.081,.029),TRIM)
	for i in 6:
		var cell=plate(panel,Vector3(-.345+i*.066,-.124,.067),Vector3(.051,.03,.025),INK)
		slot.append(lit(cell,INK))
	world.tube(Vector3(.192,-.298,.048),Vector3(.192,-.298,.107),.131,world.mats.brass,panel)
	world.tube(Vector3(.192,-.298,.107),Vector3(.192,-.298,.121),.102,world.mats.black,panel)
	for side in [-1,1]:
		plate(panel,Vector3(.192+side*.03,-.302,.133),Vector3(.014,.085,.012),PAPER).rotation.z=side*.72
	# A stripe leads back to the real double doors. No fake interaction area.
	for i in 6:
		var pair=[]
		for side in [-1,1]:
			var leg=plate(self,Vector3(side*.105,.012,.86+i*1.17),Vector3(.254,.005,.057),GOLD)
			leg.rotation.y=side*.55; path_legs.append(leg); pair.append(lit(leg,GOLD))
		seams.append(pair)
	beam=light(self,Vector3(-.72,2.13,1.22),STOP,.62,3.43)
	inside=light(self,Vector3(.23,1.78,.22),Color("a0fff0"),0.,1.8)
	cabin.install(world,leaves,c)
	intake.install(panel,self)
	for key in Signals.PATHS: icons[key]=Signals.icon(key)
	# Start shut. A saved or reconnecting party never gets a flash of
	# the impostor before the authoritative facility clock arrives.
	pocket=mount(self,Vector3(0,0,-.27))
	pocket.hide()
	update_sign({})
	inside.hide()
	set_process(true)

func detach():
	intake.standby()
	cabin.detach()
	if is_instance_valid(gate_sign): gate_sign.show(); gate_sign=null
	stop.collision_layer=0

func _exit_tree():
	if is_instance_valid(gate_sign): gate_sign.show()

func post_rules(rules: Array):
	if "crouch" not in rules:
		for label in chapter.game.world.find_children("*","Label3D",true,false):
			if label.text=="低 姿 通 行" and label.visible:
				gate_sign=label; label.hide(); break
	placard=mount(self,Vector3(2.661,1.535,.202))
	plate(placard,Vector3.ZERO,Vector3(1.37,1.18,.045),INK)
	plate(placard,Vector3(0,.556,.026),Vector3(1.342,.041,.012),BRASS)
	print_on(placard,Vector3(0,.426,.031),"07    /    当 班 守 则",.096,PAPER)
	for i in rules.size():
		var key=rules[i]
		var board=mount(placard,Vector3(0,.088-i*.423,.035))
		plate(board,Vector3.ZERO,Vector3(1.29,.398,.024),CAST)
		var symbol=Sprite3D.new(); board.add_child(symbol)
		symbol.texture=icons[key]; symbol.pixel_size=.003
		symbol.position=Vector3(-.42,0,.022); symbol.modulate=Color("ffd3a1")
		print_on(board,Vector3(.139,.086,.021),Signals.LABELS[key][0],.081,Color("ffd3a1"))
		print_on(board,Vector3(.139,-.065,.021),Signals.LABELS[key][1],.112,PAPER)
	light(placard,Vector3(0,.416,.423),Color("ffe5c2"),.32,1.91)

func update_sign(s: Dictionary):
	var called=Car.called(s)
	var ready=chapter.game.objectives_done() if s.get("power_done",false) else false
	var next=("可呼叫" if s.get("case_delivered",false) else "请交档") if ready else "待交接" if s.get("power_done",false) else "门禁失效" if not visitor.is_empty() else "电梯断电"
	var doors=called and s.elapsed>=s.elevator_ready_at
	if called: next="已到站" if doors else "上行  %02d"%Car.floor_number(s)
	if status==next: return
	status=next; working=ready or called
	var color=GOLD if called and not doors else GREEN if working else GOLD if s.get("power_done",false) else STOP
	for lamp in lamps: lamp.emission=color; lamp.albedo_color=color
	sign.text=next; sign.modulate=color
	car.text="07    /    下行站台" if doors else "上 行     %02d"%Car.floor_number(s) if called else "07    /    交档" if working else "07    /    隔离区"
	car.modulate=color
	lift_mark.modulate=color
	lift_mark.position.x=-.5*car.font.get_string_size(car.text,HORIZONTAL_ALIGNMENT_CENTER,-1,car.font_size).x*car.pixel_size-.073
	tag.text="S-"+str(chapter.public.code) if not visitor.is_empty() else "走入轿厢" if doors else "前往  07" if called else "出楼档案" if working else "交接工单" if s.get("power_done",false) else "备用配电   /   B"
	beam.light_color=color

func clear_threshold(p):
	# Older checkpoints could stand flush with the old back wall. Keep the
	# player's exact side of the lobby and only clear the new 17 cm sill.
	var s=chapter.game.state
	if Car.called(s) and s.elapsed>=s.elevator_ready_at and not s.has("lift_full_at"): return
	var at=to_local(p.global_position)
	if absf(at.x)<2.1 and at.z>-.71 and at.z<.44 and absf(at.y)<1.:
		at.z=.47
		p.global_position=to_global(at)

func reveal(t: float):
	if visitor.is_empty():
		var face=preload("res://scripts/campaign/safe07_fittings.gd").new()
		pocket.add_child(face)
		visitor=Tape.impostor(chapter,face,pocket,chapter.public.evidence.has("morning_bowl"))
		visitor.body.scale=Vector3.ONE*.96
		pocket.show(); inside.show()
	var lift=smoothstep(.22,1.04,t)
	var turn=smoothstep(.85,1.55,t)
	var gap=.418*(1.-smoothstep(1.57,JAM,t))
	leaves[0].position.x=-.69-gap; leaves[1].position.x=.69+gap
	visitor.body.rotation.y=lerpf(.39,.055,turn)
	visitor.body.animation.seek(3.4,true)
	Tape.present_item(visitor.body,visitor.hands,visitor.item,chapter.public.evidence.has("morning_bowl"),lift,turn)
	inside.light_energy=(.35+.11*turn)*(1.-smoothstep(1.67,2.12,t))

func sync_car(s):
	var owner=chapter.game.players.get(s.get("case_carrier",0))
	var feed=0.
	if is_instance_valid(owner) and owner.hold_key=="exit": feed=clampf(owner.hold_progress/Car.FILE_TIME,0.,1.)
	if s.get("case_delivered",false): feed=1.
	intake.update(self,s,owner,feed)
	for i in slot.size():
		var color=GREEN if (i+1)<=feed*6. else GOLD if working else INK
		slot[i].emission=color; slot[i].albedo_color=color
	cabin.motor(chapter.game,stop,backing,leaves)

func _process(_delta):
	var game=chapter.game; var s=game.state
	if game.phase!="playing" or game.subway.active() or not s.get("campaign_mode",false) or not is_instance_valid(game.local_player):
		intake.standby()
		return
	if not is_instance_valid(placard): post_rules(s.rules)
	var t=float(s.elapsed)
	if t==elapsed:
		if intake.live and not game.field_devices.available():
			intake.standby()
			sign.show(); tag.show()
		return
	if elapsed>t and visitor.is_empty(): elapsed=t
	var fresh=chapter.public.get("evidence",{}).has("morning_return") and t<JAM and is_instance_valid(pocket)
	if fresh and elapsed<0 and t<.4: game.sound.spatial("switch",global_position,-11)
	if fresh:
		reveal(t)
	elif not visitor.is_empty():
		leaves[0].position.x=-.69; leaves[1].position.x=.69
		visitor.clear(); pocket.hide(); pocket.queue_free(); inside.hide()
		if t<JAM+.28: game.sound.spatial("locker_rattle",global_position,-9)
	update_sign(s)
	sync_car(s)
	beam.light_energy=.37 if working else .46+1.68*maxf(0.,1.-absf(t-JAM)*3.)+.11*sin(t*4.2)
	var lit_path=t>=JAM and not s.get("power_done",false)
	var inward=s.get("elevator_called",false) and s.elapsed>=s.elevator_ready_at-Car.OPEN
	for i in seams.size():
		for leg in 2: path_legs[2*i+leg].visible=lit_path or inward
		var energy=1.65 if lit_path and posmod(int(t*5.),9)==i else .19
		if inward:
			energy=2.2 if posmod(int(t*7.)+i,6)<2 else .36
			for leg in 2:
				path_legs[2*i+leg].rotation.y=.55 if leg==0 else -.55
				var material=seams[i][leg]
				material.emission=GREEN; material.albedo_color=GREEN
		for material in seams[i]: material.emission_energy_multiplier=energy
	elapsed=t

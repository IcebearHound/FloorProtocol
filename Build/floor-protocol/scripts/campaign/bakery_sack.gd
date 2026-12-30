extends Node3D
## Stock is only transferred by last_supply_run. A receipt moves the
## displayed parcel from the seller's hand to that buyer, not all peers.
const Staff=preload("res://scripts/staff_avatar.gd")
const Meals=preload("res://scripts/campaign/counter_meals.gd")
const Cook=preload("res://scripts/campaign/diner_shift.gd")
const PASS_TIME=.54
var available=false
var spare: Node3D
var baker
var cook
var wrist=-1
var rest_yaw=0.
var customer: Node3D
var turning=false
var handoff=-1.
var buyer: Node3D
var hold: Transform3D
var handle: Marker3D
var shown_serial=0
var fold: AudioStreamPlayer3D

static func pack(parent: Node3D,marked=false) -> Node3D:
	var cut=Cook.Tailor.new()
	cut.sack()
	if marked:
		# Tear-off from the same H03-17 lot, pinned under the right cord.
		var label=Vector3(.007,-.14,.104)
		var angle=Basis(Vector3.BACK,-.065)
		cut.box(label,Vector3(.207,.073,.002),Color("ffe9bf"),cut.PAINT,angle)
		cut.box(label+angle*Vector3(-.086,0,.0015),Vector3(.017,.073,.001),Color("18675e"),cut.PAINT,angle)
		cut.box(label+angle*Vector3(.012,-.028,.0015),Vector3(.16,.004,.001),Color("a43723"),cut.PAINT,angle)
		cut.rod(Vector3(.076,-.15,.085),Vector3(.076,-.15,.109),.003,cut.BRONZE,cut.PAINT,10)
		cut.rod(Vector3(.076,-.15,.105),Vector3(.076,-.15,.109),.005,cut.BRONZE,cut.PAINT,10)
		var kit=preload("res://scripts/campaign/field_hardware.gd").new()
		var tag=kit.print_on(parent,label+angle*Vector3(.001,.002,.0027),"H03-17",.046,Color("25362f"))
		tag.basis=angle
		kit.free()
	cut.mount(parent,"PaperAndTwine",1,33.)
	var second: Node3D
	for side in [-1,1]:
		var loaf=Meals.serve("bread")
		parent.add_child(loaf)
		if side==1: second=loaf
		loaf.position=Vector3(.057*side,-.164+side*.021,0)
		loaf.rotation=Vector3(.43,0,side*1.35)
		loaf.scale=Vector3(1.26,1.,.96)
	return second

func setup(c):
	hide()
	process_priority=120
	customer=c.game.local_player
	var shop=c.map.get_node(c.civic_view.SPEAKERS.diner_service)
	for actor in shop.get_children():
		if actor.get_script()!=Staff or not actor.skeleton: continue
		baker=actor
		cook=Cook.uniform(actor)
		rest_yaw=baker.global_rotation.y
		wrist=cook.chains.right.hand
		baker.skeleton.skeleton_updated.connect(on_hook)
		break
	spare=pack(self)
	handle=Marker3D.new()
	add_child(handle)
	handle.position.x=-.037
	fold=AudioStreamPlayer3D.new()
	add_child(fold)
	fold.stream=preload("res://assets/five-day/authored/linen-fold.wav")
	fold.bus="SFX"; fold.volume_db=-14.; fold.pitch_scale=.95
	fold.unit_size=1.; fold.max_distance=5.

func sync(c):
	var f=c.public.five_day
	var sale=f.get("counter_sale",{})
	if sale.get("dispatch",false): sale={}
	var serial=int(sale.get("serial",0))
	if available and f.done.has("food") and serial>shown_serial and sale.get("task","")=="food" and is_visible_in_tree():
		var person=c.game.players.get(int(sale.get("buyer",0)))
		if is_instance_valid(person) and person.global_position.distance_squared_to(baker.global_position)<10.:
			hold=global_transform
			buyer=person; handoff=0.
			fold.play()
	shown_serial=serial
	available=not f.done.has("food")
	if available:
		var missing=c.State.FiveDay.Run.quote(c.public,"food",c.game.players.size(),0).goods
		spare.visible=int(missing.get("bread",0))>1

func on_hook():
	if visible and handoff<0. and cook.palm_contact_ready:
		global_transform=cook.grip

func _process(delta: float):
	if not is_instance_valid(baker) or not is_instance_valid(cook) or wrist<0 or not is_instance_valid(customer): return
	var passing=handoff>=0. and is_instance_valid(buyer)
	var receiver=buyer if passing else customer
	var offset=receiver.global_position-baker.global_position
	var facing=(available or passing)
	var near=offset.length_squared()<14. and absf(offset.y)<1.
	if not baker.dialogue_active and ((near and facing) or turning):
		var yaw=atan2(offset.x,offset.z) if facing and near else rest_yaw
		baker.global_rotation.y=rotate_toward(baker.global_rotation.y,yaw,delta*4.)
		turning=(facing and near) or absf(angle_difference(baker.global_rotation.y,rest_yaw))>.001
	var close=1.-smoothstep(1.74,3.68,offset.length()) if near and (available or (passing and handoff<.12)) else 0.
	var raised=available and offset.length_squared()<900. and baker.is_visible_in_tree()
	cook.hand_over(raised or (passing and handoff<.12),close,delta)
	if handoff<0.:
		visible=raised and cook.palm_contact_ready
		on_hook()
		return
	handoff+=delta
	if handoff>PASS_TIME or not is_instance_valid(buyer):
		handoff=-1.; buyer=null; hide(); return
	# A brief, unblocked exchange. No camera/reticle snap, pause or
	# equipment mutation. Let go early if the buyer turns or runs away.
	var target=buyer.to_global(Vector3(.2,1.04,-.37))
	if buyer==customer:
		var local=customer.camera.to_local(hold.origin)
		if local.z>-.04 or local.length()>3.4:
			handoff=-1.; buyer=null; hide(); return
		target=customer.camera.to_global(Vector3(.178,-.185-.372*smoothstep(.315,PASS_TIME,handoff),-.556))
	var take=smoothstep(.12,.36,handoff)
	global_position=hold.origin.lerp(target,take)+Vector3.UP*.042*sin(take*PI)
	global_basis=Basis(Vector3.RIGHT,take*.06)*hold.basis

func _exit_tree():
	if is_instance_valid(cook):
		cook.hand_over(false,0.,1.)
	if turning and is_instance_valid(baker) and baker.is_inside_tree() and not baker.dialogue_active:
		baker.global_rotation.y=rest_yaw

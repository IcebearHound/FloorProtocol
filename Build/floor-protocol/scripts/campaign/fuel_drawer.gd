extends RefCounted
## The D2-03 kit is kept on a shelf inside, below the window. Distances are
## in the +Z customer frame of the actual sash, in both street layouts.
const WindowFrame=preload("res://scripts/campaign/fuel_service_window.gd")
const SILL=WindowFrame.SILL
const Assets=preload("res://scripts/campaign/five_day_assets.gd")
const LOWER=preload("res://scripts/held_item_state.gd").LOWER_TIME
const DETAIL="res://assets/cast_detail/09.res"
const HOME=-.344
const STOW=-.438
const DECK=WindowFrame.MAT_TOP+.020
const OFFER=.158
const LIFT_TIME=.72
const SLIDE_TIME=LIFT_TIME+.82
const RETURN_START=.27
const LOWER_AT=RETURN_START+.82
const RETURN_TIME=LOWER_AT+LIFT_TIME
const PUSH_CUE=SLIDE_TIME-.37
const REST_CUE=RETURN_TIME-.06
const BAR=Vector3(0,.231,-.35)
const HAND_X={"right":-.124,"left":.093}
const Shift=preload("res://scripts/campaign/forecourt_shift.gd")
const REMOTE=Vector3(-.575,.244,-.311)
var base: Node3D
var pan: MeshInstance3D
var remote: Node3D
var loadout: Node3D
var wedges=[]
var duty
var sent=-INF
var taken=-INF
var position_at_pickup=Vector3(0,STOW,HOME)
var previous=-1.

class Press extends "res://scripts/campaign/casting_surface.gd":
	const IRONWORK=Color("c9c8b5")
	const GRIP=Color("473e31")

	func shelf():
		# The rear edge of the sill is at -.129; the tray is lifted
		# behind it. No runners, catch or switch on the customer's side.
		var top=STOW-.020
		soft(Vector3(-.22,top-.016,HOME),Vector3(.968,.032,.423),.015,IRONWORK,ZINC)
		for x in [-.659,.206]:
			box(Vector3(x,(top-1.196)*.5,HOME),Vector3(.026,top+1.196,.374),IRONWORK,IRON)
		box(Vector3(-.617,(top+.052)*.5,-.311),Vector3(.144,.052-top,.125),IRONWORK,IRON)
		box(REMOTE-Vector3(.028,.103,.005),Vector3(.182,.182,.118),IRONWORK,IRON)
		box(REMOTE-Vector3(.028,.103,-.057),Vector3(.167,.166,.012),INK)
		box(REMOTE-Vector3(0,.088,-.066),Vector3(.034,.112,.011),IRONWORK)

	func tray():
		var middle=-.1195
		soft(Vector3(middle,-.012,0),Vector3(.709,.016,.382),.018,IRONWORK,ZINC)
		soft(Vector3(middle,-.002,0),Vector3(.697,.004,.371),.013,Color("68604a"),RUBBER)
		for edge in [-.471,.232]:
			soft(Vector3(edge,.007,0),Vector3(.006,.036,.356),.003,IRONWORK,ZINC)
		for z in [-.188,.188]:
			soft(Vector3(middle,0,z),Vector3(.682,.024,.006),.003,Color.WHITE,IRON)
		# Tip seats for the actual red and black leads; the strap lies
		# across a low rubber rib beside its loose end.
		for at in [Vector3(-.066,.005,.163),Vector3(.094,.005,.153)]:
			soft(at,Vector3(.018,.010,.013),.004,Color.WHITE,RUBBER)
		soft(Vector3(-.338,.0075,.133),Vector3(.034,.015,.042),.006,Color.WHITE,RUBBER)
		for side in [-.199,.193]:
			var foot=Vector3(side,0,-.188)
			tube([foot,foot+Vector3(0,.034,-.003),Vector3(side,.197,-.35),BAR+Vector3.RIGHT*side],.009,IRONWORK,ZINC)
		rod(BAR+Vector3.LEFT*.209,BAR+Vector3.RIGHT*.199,.012,IRONWORK,ZINC,16)
		for x in HAND_X.values():
			var at=BAR+Vector3.RIGHT*x
			rod(at-Vector3.RIGHT*.077,at+Vector3.RIGHT*.077,.018,GRIP,RUBBER,20)
			for end in [-1.,1.]:
				rod(at+Vector3.RIGHT*.072*end,at+Vector3.RIGHT*.078*end,.019,BELT,PAINT,16)

func mount(parent: Node3D,at: Vector3):
	var rack=Press.new(); rack.shelf()
	base=rack.attach(parent,"CounterShelf")
	base.position=at
	var key=Press.new()
	key.rod(Vector3(-.085,0,0),Vector3(.084,0,0),.027,Color("ed812d"),Press.PAINT,14)
	key.rod(Vector3(0,0,0),Vector3(0,-.026,-.066),.013,Color.WHITE,Press.ZINC)
	remote=key.attach(base,"ShopControl03")
	remote.position=REMOTE+Vector3.BACK*.088
	var slide=Press.new(); slide.tray()
	pan=slide.attach(base,"TransferPan")
	pan.position=Vector3(0,STOW,HOME)
	loadout=Node3D.new(); loadout.name="CounterKit"; pan.add_child(loadout)
	# Original metre-scale bodies. Both probes point along the pan, and
	# the folded strap sits in front, clear of the pack's rubber feet.
	for pair in [["portable_power",Vector3(-.264,0,-.052)],
			["power_tester",Vector3(.014,.004,-.057)],
			["fixed_strap",Vector3(-.277,.05,.133)],
			["lighting_module",Vector3(.164,0,.072)]]:
		var part=Assets.instantiate(pair[0])
		part.name=pair[0]
		if pair[0]=="portable_power": part.rotation.y=PI
		if pair[0]=="lighting_module":
			preload("res://scripts/campaign/alley_switchgear.gd").new().cartridge(part,false)
		part.position=pair[1]; loadout.add_child(part)
	# Both stops lie on the deck behind the spare, clear of the tester's
	# leads. Keep the pull loops inside the back lip of the sliding tray.
	for x in [.137,.198]:
		var stop=Assets.instantiate("door_wedge")
		stop.name="DoorStop"+str(wedges.size()+1)
		stop.scale.z=.92; stop.position=Vector3(x,0.,-.116)
		loadout.add_child(stop)
		wedges.append(stop)
	base.hide()

func dismiss():
	if is_instance_valid(duty): duty.active=false; duty.queue_free()
	duty=null; sent=-INF; taken=-INF; previous=-1.
	if is_instance_valid(base): base.hide()

func approaching(players: Dictionary) -> bool:
	for p in players.values():
		if not is_instance_valid(p): continue
		var local=base.to_local(p.global_position)
		if local.z>.32 and local.z<3.94 and absf(local.x)<2.5 and absf(local.y)<2.: return true
	return false

# One host timestamp drives the actor, the tray and the actual E prompt.
# A client seeing it half open should neither collect early nor restart
# the motion when the host is on the other side of the district.
func offer(body,view: Dictionary,players: Dictionary):
	var f=view.five_day
	if not f.done.has("isolate") or f.done.has("power") or f.world.fuel.has("offer_at"): return
	if is_instance_valid(body) and absf(body.rotation.y)<.08 and approaching(players):
		f.world.fuel["offer_at"]=float(view.total_time)

func ready(view: Dictionary) -> bool:
	var state=view.five_day.world.fuel
	return not state.collected and float(view.total_time)-float(state.get("offer_at",INF))>=SLIDE_TIME

func sync(body,view: Dictionary,players: Dictionary,nearby: bool,audio=null,sound=null):
	var f=view.five_day
	if not nearby or f.event!="D2-03" or not is_instance_valid(body) or not body.visible:
		if previous>=0.: dismiss()
		return
	var now=float(view.total_time)
	if now<previous or is_instance_valid(duty) and duty.rig!=body.avatar.skeleton: dismiss()
	var picked=f.world.fuel.collected
	var reached=float(f.world.fuel.get("claim_at",-INF))+Shift.SWITCH_TIME
	var key_time=now-reached
	remote.position.y=REMOTE.y-.06*smoothstep(-.22,0.,key_time)*(1.-smoothstep(.21,.37,key_time))
	sent=float(f.world.fuel.get("offer_at",-INF)) if f.done.has("isolate") else -INF
	if not picked: taken=-INF
	elif taken==-INF:
		position_at_pickup=pan.position
		taken=now-2. if previous<0. else now
	var time=now-taken
	if picked:
		# The recipient's original equipment driver owns the hand. Keep
		# the load supported while their preceding prop lowers, never
		# replaying it on a late join, or after they put the pack away.
		if loadout.visible:
			loadout.visible=time<LOWER and not players.values().any(func(p): return is_instance_valid(p) and p.held_item.current=="portable_power")
		var release=smoothstep(.0,LOWER,time)
		var start=position_at_pickup.z+.019*release
		pan.position.z=lerpf(start,HOME,smoothstep(RETURN_START,LOWER_AT,time))
		pan.position.y=lerpf(position_at_pickup.y,STOW,smoothstep(LOWER_AT,RETURN_TIME,time))
	else:
		loadout.show()
		var include_pair=not f.get("items",{}).get("wedge",false)
		for stop in wedges: stop.visible=include_pair
		var elapsed=now-sent if sent!=-INF else 0.
		pan.position.y=lerpf(STOW,DECK,smoothstep(0.,LIFT_TIME,elapsed))
		pan.position.z=lerpf(HOME,OFFER,smoothstep(LIFT_TIME,SLIDE_TIME,elapsed))
	# The slide belongs to the push; the catch to the return to the shelf.
	if sound and previous>=0. and now-previous<.25:
		if previous<reached and now>=reached: sound.spatial("drawer_catch",remote.global_position,-17.)
		if not picked and previous<sent+PUSH_CUE and now>=sent+PUSH_CUE:
			sound.spatial("drawer_slide",pan.global_position,-12.)
		elif picked and previous<taken+REST_CUE and now>=taken+REST_CUE:
			sound.spatial("drawer_catch",pan.global_position,-13.)
	previous=now
	base.show()
	if not is_instance_valid(body.avatar.skeleton): return
	if not is_instance_valid(duty):
		duty=Attendant.new()
		duty.attach(body.avatar,pan)
	duty.remote=remote
	duty.throw_switch=smoothstep(-.67,-.24,key_time)*(1.-smoothstep(.24,.66,key_time))
	duty.read(audio)

class Attendant extends "res://scripts/campaign/linen_grip.gd":
	var drawer: Node3D
	var remote: Node3D
	var throw_switch=0.
	var head=-1
	var hips=-1
	var spine=-1
	var chest=-1
	var reply=0.
	var jolt=0.
	var fitted=false
	var lift=0.

	func attach(avatar,station):
		bind(avatar); name="WindowDuty03"
		drawer=station
		for i in rig.get_bone_count():
			match actor.Motion.tag(rig.get_bone_name(i)):
				"head": head=i
				"hips": hips=i
				"spine": spine=i
				"chest": chest=i
		# Character_09 uses the same Index chain on both skins. The fitted
		# palm is thicker and its finger pads curl back over the old target.
		for skin in avatar.model.find_children("*","MeshInstance3D",true,false):
			if skin.skin and skin.mesh and skin.get_node_or_null(skin.skeleton)==rig and skin.mesh.resource_path==DETAIL:
				fitted=true
				break
		for side in chains:
			var normal=Vector3.FORWARD if side=="right" else Vector3.BACK
			var arm=chains[side]
			arm.frame=Basis(normal,Vector3.UP,normal.cross(Vector3.UP))
			# Fit the sleeve to the wrist axis and across the knuckles in
			# bind space. The palm normal points down the arm on the lift.
			var rest_hand=rig.get_bone_rest(arm.hand)
			arm.sleeve=Basis.looking_at(rest_hand.origin,rest_hand.basis*arm.frame.z).inverse()
			# Measured across each posed palm, before rolling the hand into
			# the grip. Keep the outside fingers clear of the brass ferrules.
			if side=="right":
				arm.pad=Vector3(.0546,.061,-.010) if fitted else Vector3(.0395,.0615,-.006)
				arm.roll=Basis(Vector3.RIGHT,.09 if fitted else .06)*Basis(Vector3.DOWN,-.135)
			else:
				arm.pad=Vector3(.059,.063,.014) if fitted else Vector3(.0433,.065,.012)
				arm.roll=Basis(Vector3.RIGHT,-.09)*Basis(Vector3.DOWN,.06) if fitted else Basis(Vector3.DOWN,.1)
			arm.fingers=[]
			for i in rig.get_bone_children(arm.hand):
				if not "Index1" in rig.get_bone_name(i): continue
				for j in 3:
					arm.fingers.append(i)
					var rest=rig.get_bone_children(i)
					if rest.is_empty(): break
					i=rest[0]

	func read(audio):
		reply=0.; jolt=0.
		if not audio or not is_instance_valid(audio.current_voice): return
		var voice=audio.current_voice
		if not voice.active or not voice.player.playing: return
		var t=voice.player.get_playback_position()
		match audio.current.get("source_key",""):
			"fuel_staff": reply=smoothstep(.05,.27,t)*(1.-smoothstep(.31,.65,t))
			"fuel_inspection":
				jolt=smoothstep(.04,.20,t)*(1.-smoothstep(.29,.75,t))

	# Sit back over the heels to lift, then transfer the weight to the
	# counter. Keep both shoes planted and the actor's real mark unchanged.
	func brace(axes: Basis,weight: float):
		if weight<=0.: return
		var ankles={}
		for side in chains: ankles[side]=world_pose(chains[side].foot)
		var parent=rig.get_bone_parent(hips)
		var root=world_pose(parent) if parent>=0 else rig.global_transform
		var seat=world_pose(hips).origin+axes*Vector3(0,-.048,-.142)*weight
		rig.set_bone_pose_position(hips,root.affine_inverse()*seat)
		for side in chains:
			var leg=chains[side]
			var outward=.24 if side=="left" else -.24
			bend(leg.thigh,leg.shin,leg.foot,ankles[side].origin,actor.global_basis*Vector3(outward,0,1))
			orient(leg.foot,ankles[side].basis.orthonormalized())

	func wrist(side: String,pose: Transform3D,curl: float):
		var arm=chains[side]
		var goal=pose.origin-pose.basis*arm.pad
		pose.basis*=arm.roll
		var outward=1. if side=="left" else -1.
		reach_with_clavicle(arm,goal)
		# Bring the elbows out when working below the waist. A straight
		# downward pole becomes parallel to the forearm on the low shelf.
		var pole=Vector3(.38*outward,-.78,-.47).lerp(Vector3(.09*outward,-1.,-.19),lift)
		bend(arm.arm,arm.forearm,arm.hand,goal,drawer.global_basis*pole)
		var elbow=world_pose(arm.forearm)
		var palm=world_pose(arm.hand)
		hand_error=maxf(hand_error,palm.origin.distance_to(goal))
		var axis=(palm.origin-elbow.origin).normalized()
		# The crossbar stays transverse even when the wrist rises past
		# the elbow. Let the free hand lead the roll on the shout.
		var across=(-drawer.global_basis.x).lerp(pose.basis.z,.26)
		orient(arm.forearm,Basis.looking_at(axis,across)*arm.sleeve)
		orient(arm.hand,pose.basis*arm.frame.inverse())
		for i in arm.fingers.size():
			var bone=arm.fingers[i]
			rig.reset_bone_pose(bone)
			orient(bone,Basis(-pose.basis.z,[.17,.66,.38][i]*curl)*world_pose(bone).basis.orthonormalized())
		hand_error=maxf(hand_error,world_pose(arm.hand).origin.distance_to(goal))

	func _process_modification_with_delta(_delta: float):
		if not is_instance_valid(drawer): return
		var axes=drawer.global_basis.orthonormalized()
		var yaw=(axes.inverse()*actor.global_basis.orthonormalized()).get_euler().y
		var turn=smoothstep(0.,1.23,absf(yaw))
		var out=clampf(inverse_lerp(HOME,OFFER,drawer.position.z),0.,1.)
		lift=clampf(inverse_lerp(STOW,DECK,drawer.position.y),0.,1.)
		var face=world_pose(head).basis.orthonormalized()
		brace(axes,(1.-out)*(1.-.4*turn)*(1.-throw_switch))
		# Lean into the horizontal push, not over the still rising grip.
		var lean=lerpf(.042,.533,out)-.056*turn-.035*jolt+.012*sin(actor.clock*2.2)
		orient(spine,Basis(axes.x,lean)*world_pose(spine).basis.orthonormalized())
		orient(chest,Basis(axes.x,lean*.14)*world_pose(chest).basis.orthonormalized())
		# The authoritative body still turns towards bay three. The eyes
		# break first on the actual shout and settle back on the customer.
		var pitch=.07+.066*reply-.14*jolt-.13*out+.25*throw_switch
		var glance=Basis.from_euler(Vector3(pitch,.17*jolt+.08*turn,-.082*turn))
		orient(head,axes*glance*axes.inverse()*face)
		hand_error=0.
		for side in chains:
			var right=side=="right"
			var across=Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT)
			var contact=drawer.global_transform*Transform3D(Basis(Vector3.RIGHT,-.12)*across,BAR+Vector3.RIGHT*HAND_X[side])
			if not right:
				wrist(side,contact,1.)
				continue
			var grip=axes*Basis(Vector3.UP,.74+yaw*.41)*Basis(Vector3.RIGHT,-.53)*across
			# Keep the rising fingers on this side of the planted left hand.
			var stop=actor.global_position+axes*Vector3(-.143,lerpf(1.235,1.455,lift),.431)
			var reach=contact.interpolate_with(Transform3D(grip,stop),turn)
			reach.origin+=axes.y*(.095*sin(PI*turn)+.033*turn*jolt)
			if throw_switch>0.:
				reach=reach.interpolate_with(Transform3D(contact.basis,remote.global_position),throw_switch)
				reach.origin+=axes.y*.095*sin(PI*throw_switch)
			wrist(side,reach,1.-.56*turn)

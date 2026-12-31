extends RefCounted
## The scale, the parcel and its holder already have one owner each. Keep
## the same parcel in sight between the receipt and the first actual equip.
const Actor=preload("res://scripts/dialogue/dialogue_actor.gd")
const Shift=preload("res://scripts/campaign/dispatch_shift.gd")
const Carton=preload("res://scripts/campaign/post_carton.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Balance=preload("res://scripts/campaign/dispatch_balance.gd")
const Run=preload("res://scripts/campaign/last_supply_run.gd")
const Sack=preload("res://scripts/campaign/bakery_sack.gd")
const Lamp=preload("res://scripts/campaign/night_post_lamp.gd")
var lamp: Lamp
var gift: Node3D
var second: Node3D
var balance=Balance.new()
var clerk
var counter: Node3D
var pending=0
var receiver=0
var was_on_scale=false
var offered=0.
var release=-1.
var last_slide=0.
const Audio=preload("res://scripts/world_interaction_audio.gd")
const SET_DOWN=.235
var carrier=-1
var drawn=false
var placing=0
var travel=-1.
var previous=Transform3D.IDENTITY
var origin=Transform3D.IDENTITY
var drop_anchor=Vector3.INF
var drop_yaw=0.
var landing=Transform3D.IDENTITY
var approach=Vector3.ZERO
var retry_floor=-1

func reset():
	clear_lamp()
	if is_instance_valid(gift): gift.queue_free()
	gift=null; second=null
	if is_instance_valid(clerk): clerk.close_shift()
	clerk=null
	counter=null
	balance=Balance.new()
	pending=0
	receiver=0
	was_on_scale=false
	offered=0.
	release=-1.
	last_slide=0.
	carrier=-1; placing=0; travel=-1.; drawn=false
	drop_anchor=Vector3.INF

func clear_lamp():
	if is_instance_valid(lamp):
		lamp.hide()
		lamp.queue_free()
	lamp=null

func post_light(c,boxed: bool):
	if c.public.five_day.event!="D1-02" or not is_instance_valid(counter):
		if lamp!=null: clear_lamp()
		return
	if not is_instance_valid(lamp) or lamp.get_parent()!=counter:
		clear_lamp()
		lamp=Lamp.new()
		counter.add_child(lamp)
		lamp.position=Vector3(-.263,.002,.258)
		lamp.counter_sign()
	# Confirming the digits doesn't take the carton off the scale. The
	# handle drops only with the pan's rebound, never on a later G / E.
	if boxed:
		if lamp.raised!=1.: lamp.pose(1.,1.)
		return
	if lamp.raised<=0.: return
	var age=release if release>=0. else 1.
	lamp.pose(1.-smoothstep(.07,.43,age),1.-smoothstep(.03,.19,age),1.)
	if lamp.raised<=0.: lamp.snuff(c.game.sound)

func shift(c):
	var courier=c.household_view.courier
	if not is_instance_valid(courier): return
	if is_instance_valid(clerk) and clerk.courier==courier and is_instance_valid(clerk.actor) and clerk.rig==clerk.actor.skeleton: return
	var avatar=Actor.find_avatar(courier)
	if not is_instance_valid(avatar) or not is_instance_valid(avatar.skeleton): return
	counter=c.map.get_node_or_null("Dispatch/Counter")
	if not is_instance_valid(counter): return
	balance.bind(counter)
	clerk=Shift.new()
	clerk.attach(courier,avatar,counter)

func timing(holder: int,ready: bool,nearby: bool,equipped: bool,delta: float):
	# Only a live handover may start the slide. Rejoining, setting the box
	# down, receiving it from a peer or putting it away never replays it.
	if was_on_scale and holder>0 and nearby:
		pending=holder
		offered=0.
		release=-1.
	was_on_scale=ready
	if ready:
		offered=0.
		pending=0
		receiver=0
		release=-1.
		last_slide=0.
	elif pending!=0:
		if pending!=holder or not nearby or equipped:
			receiver=holder if pending==holder and nearby and equipped else 0
			pending=0
			release=0.
		else:
			offered+=delta
			last_slide=smoothstep(.19,.74,offered)
	elif release>=0.:
		if holder!=receiver or not nearby or not equipped: receiver=0
		release+=delta
		if release>1.53: release=-1.

func hold_for_pickup(c,extra) -> bool:
	# Only a placed order reaches the counter. Read the live receipt again
	# on rejoin, and after any purchase at the restaurant.
	var f=c.public.five_day
	var count=Run.at_desk(c.public,c.game.players.size()) if Run.waiting(f) else 0
	if count<=0:
		if is_instance_valid(gift): gift.hide()
		return false
	if not is_instance_valid(gift) or gift.get_parent()!=counter:
		if is_instance_valid(gift): gift.queue_free()
		gift=Node3D.new()
		gift.name="LinenReturn"
		counter.add_child(gift)
		second=Sack.pack(gift,true)
	gift.show()
	second.visible=count>1
	# An additional parcel might arrive at the same time. Sit the sack on
	# its lid without stealing that parcel's pickup or contact patch.
	var base=Balance.CENTER+Vector3.UP*.24
	if is_instance_valid(extra) and extra.visible:
		base=counter.to_local(extra.global_position)+Vector3.UP*(extra.get_meta("contact_size").y+.003)
	gift.position=base+Vector3.UP*.344
	return true

func sync(c,ready: bool,cargo: Dictionary,delta: float):
	shift(c)
	var holder=int(cargo.get("holder",0))
	if ready or holder!=0 or cargo.get("stored",false): drop_anchor=Vector3.INF
	var owner=c.game.players.get(holder)
	var here=is_instance_valid(owner) and is_instance_valid(counter) and c.public.five_day.event=="D1-02"
	if here:
		var at=counter.to_local(owner.global_position)
		here=at.z>-.12 and at.length_squared()<6.76
	timing(holder,ready,here,is_instance_valid(owner) and owner.inventory.equipped=="parcel",delta)
	post_light(c,ready or pending!=0)
	if not is_instance_valid(clerk): return
	var extra=c.five_day.delivery.station_parcel
	var loaded=hold_for_pickup(c,extra)
	if ready or pending!=0:
		balance.weigh(Balance.AUNT,last_slide,delta)
	elif is_instance_valid(extra) and extra.visible:
		balance.weigh(Balance.SUPPLEMENT,0.,delta)
	elif loaded:
		balance.weigh(Balance.BREAD,0.,delta)
	else:
		balance.weigh(Balance.EMPTY,0.,delta)
	var eye=customer(c.game.players.values(),owner) if clerk.courier.visible else Vector3.INF
	clerk.serve(eye,ready or pending!=0,offered,last_slide,release,delta)

func customer(queue: Array,holder) -> Vector3:
	var eye=Vector3.INF
	var nearest=49.
	for person in queue:
		if not is_instance_valid(person) or person.downed or person.hidden or person.captured: continue
		var at=counter.to_local(person.global_position)
		if at.z<-.08 or at.length_squared()>=49.: continue
		var mark=at+Vector3.UP*(1.19 if person.crouching else 1.58)
		if person==holder: return mark
		if at.length_squared()<nearest:
			nearest=at.length_squared()
			eye=mark
	return eye

func handoff(parcel: Node3D,owner,c):
	if pending!=owner.peer_id and receiver!=owner.peer_id: return
	var desk=c.targets.parcel_desk
	var at=desk.global_position-c.ORIGIN+Carton.SCALE_CENTER+Vector3.UP*Carton.HEIGHT
	var pan=Transform3D(Basis(Vector3.UP,PI),at)*Shift.slide(last_slide)
	if pending==owner.peer_id:
		parcel.visible=true
		parcel.transform=pan
		return
	# As the phone lowers there are .18 seconds before the two real
	# hands take over. Pull the box clear of the pan before it descends.
	# Leave the shared carrying pose untouched once those hands appear.
	var gear=owner.held_item
	var draw=counter.to_local(parcel.global_position)
	if gear.current=="cargo" or release>.22 or draw.z<.64 or draw.z>1.54 or absf(draw.x)>.62:
		receiver=0
		return
	var t=gear.lowered if gear.target=="cargo" else 0.
	var target=parcel.transform
	parcel.transform=pan.interpolate_with(target,smoothstep(.0,.94,t))
	parcel.position.y=lerpf(pan.origin.y,target.origin.y,smoothstep(.38,1.,t))+.062*sin(PI*t)

func drop_floor(c,foot: Vector3) -> Dictionary:
	# The upper bound includes a foot-height checkpoint but not a nearby
	# counter. The lower bound covers a jump, never another storey. Accept
	# the same steep stair supports as residential_space.supported().
	var ray=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.20,foot-Vector3.UP*1.32,9)
	var hit=c.game.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and (hit.normal.y<=.65 or not hit.collider is StaticBody3D): return {}
	if not hit.is_empty() and hit.position.y>=foot.y-.22: return hit
	# Bridge a narrow paving joint only with a matched pair. A single
	# kerb or shelf must not take precedence over the floor underfoot.
	for span in [Vector3.RIGHT*.09,Vector3.BACK*.09]:
		var a=Ground.floor_at(c,foot+span,.20,.22)
		var b=Ground.floor_at(c,foot-span,.20,.22)
		if a.is_finite() and b.is_finite() and absf(a.y-b.y)<.04:
			return {"position":(a+b)*.5,"normal":Vector3.UP}
	return hit

func supported_basis(c,foot: Vector3,normal: Vector3,half: Vector3) -> Basis:
	# A continuous slope supplies its own tangent. At a shallow riser,
	# share the load between the opposite edges instead of balancing the
	# whole carton on one corner. Don't tip down over a missing edge.
	var slope=Vector3(-normal.x,0.,-normal.z)/normal.y
	for edge in [landing.basis.x*half.x,landing.basis.z*half.z]:
		var span=edge+Vector3.UP*slope.dot(edge)
		var a=Ground.floor_at(c,foot+span,.18,.20)
		var b=Ground.floor_at(c,foot-span,.18,.20)
		if not a.is_finite() or not b.is_finite(): continue
		var rise=maxf(0.,a.y-foot.y-span.y)-maxf(0.,b.y-foot.y+span.y)
		if absf(rise)>.002: slope+=edge*(.5*rise/edge.length_squared())
	var up=(Vector3.UP-slope.limit_length(1.)).normalized()
	return Basis(Quaternion(Vector3.UP,up))*landing.basis

# Work only from the replicated anchor, never the local player's capsule
# or the interpolated carton. A map can receive its first snapshot before
# its static bodies join the physics space; allow one deferred retry.
func floor_pose(c,parcel: Node3D,at: Vector3,cargo: Dictionary) -> Transform3D:
	var yaw=float(cargo.get("yaw",0.))
	var same=at==drop_anchor and yaw==drop_yaw
	if same and (retry_floor<0 or Engine.get_physics_frames()<retry_floor): return landing
	drop_anchor=at; drop_yaw=yaw; retry_floor=-1
	landing=Transform3D(Basis(Vector3.UP,yaw),at)
	approach=at-Vector3.UP*Carton.HEIGHT
	var hit=drop_floor(c,approach+c.ORIGIN)
	# An orphaned first collection can predate the first carried tick.
	# resume_story_cargo lowered a feet (not hand) anchor by .55 m. Only
	# check that narrow band at the counter; G always records a yaw.
	if hit.is_empty() and not cargo.has("yaw") and c.targets.has("parcel_desk"):
		var checkpoint=c.ORIGIN+at+Vector3.UP*.55
		if checkpoint.distance_squared_to(c.targets.parcel_desk.global_position)<4.6*4.6:
			hit=Ground.floor_hit(c,checkpoint,.06,.06)
	if hit.is_empty():
		if not same: retry_floor=Engine.get_physics_frames()+2
		return landing
	var foot: Vector3=hit.position
	approach.y=foot.y-c.ORIGIN.y
	var shell=parcel.get_node("SealedCarton") as MeshInstance3D
	var bounds=shell.transform*shell.get_aabb()
	var half=bounds.size*.5
	landing.basis=supported_basis(c,foot,hit.normal,half)
	# Keep XZ fixed. The bottom tape extends below the nominal paper
	# height; its perpendicular distance to the plane is h * normal.y.
	var height=-bounds.position.y/landing.basis.y.y
	var lift=0.
	for x in [-half.x,0.,half.x]:
		for z in [-half.z,0.,half.z]:
			if x==0. and z==0.: continue
			var sole=foot+Vector3.UP*height+landing.basis*Vector3(x,bounds.position.y,z)
			var surface=Ground.floor_at(c,sole,.18,.20)
			if surface.is_finite(): lift=maxf(lift,surface.y-sole.y)
	landing.origin.y=approach.y+height+lift
	return landing

# The pickup area and navigation goal are already at the accepted landing.
# Move only the original carton. Keep the pan's existing hand-off distinct
# from a floor pickup, and never restart either on a fresh snapshot.
func floor_transfer(c,parcel: Node3D,cargo: Dictionary,delta: float):
	var id=int(cargo.holder)
	var owner=c.game.players.get(id)
	var stored=cargo.get("stored",false)
	if id!=carrier:
		travel=-1.; placing=0
		if id==0 and carrier>0 and drawn and previous.origin.distance_squared_to(parcel.position)<5.:
			placing=carrier; travel=0.; origin=previous
		elif carrier==0 and id>0 and is_instance_valid(owner):
			travel=0.; origin=previous
			Audio.play(c,parcel,"cargo_pickup",0.,.92)
		carrier=id
	if travel>=0.:
		travel+=delta
		var target=parcel.transform
		if placing!=0:
			var t=smoothstep(0.,SET_DOWN,travel)
			parcel.transform=origin.interpolate_with(target,t)
			parcel.position.y+=sin(PI*t)*(.048 if stored else .084)
			if travel>=SET_DOWN:
				parcel.transform=target
				Audio.play(c,parcel,"cargo_store" if stored else "cargo_place",0.,.91)
				placing=0; travel=-1.
		elif not is_instance_valid(owner) or owner.held_item.current=="cargo" or travel>=.18:
			travel=-1.
		else:
			# During the previous slot's lowering stroke the wrists don't
			# own it yet. Meet them exactly at the start of their lift.
			var t=smoothstep(.0,.18,travel)
			parcel.transform=origin.interpolate_with(target,t)
			parcel.position.y+=.047*sin(PI*t)
	if not drawn and id>0 and parcel.visible and pending==0 and release>=0. and receiver==id:
		Audio.play(c,parcel,"cargo_pickup",0.,.92)
	drawn=parcel.visible and pending==0
	previous=parcel.transform

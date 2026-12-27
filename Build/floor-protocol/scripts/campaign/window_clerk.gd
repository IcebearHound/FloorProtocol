extends RefCounted
## Xu is the resident at the shop, not Buildings/SixTwelve/Shopkeeper (a
## marker for home and speech). Leave his root, mixer and approach untouched.
const Cast=preload("res://scripts/campaign/residential_cast.gd")
var shift: Shift

func attendant(c):
	var f=c.public.five_day
	if f.event!="D1-05" or f.failed or c.failure or c.public.stage!="home": return
	var area=c.targets.get("neighbor_3")
	if not is_instance_valid(area) or not area.is_inside_tree(): return
	var actor=area.get_parent()
	if not is_instance_valid(actor) or actor.get_meta("resident_index",-1)!=3 or not actor.has_meta("day4_shop_shift"): return
	if actor.appearance!=Cast.SKINS[3] or not actor.is_visible_in_tree() or not is_instance_valid(actor.skeleton): return
	var counter=c.targets.get("shop")
	if not is_instance_valid(counter) or not counter.is_inside_tree(): return
	if actor.global_position.distance_squared_to(counter.global_position)<2.25: return actor

# view_arms projects the lens into world space. Only the owning peer has
# that SpotLight; other peers replicate yaw/pitch and the lowered eye.
func glare(game,p,actor) -> float:
	if not p.effective_flashlight(): return 0.
	var origin: Vector3
	var axis: Vector3
	var reach=19.
	var spread=38.
	if is_instance_valid(p.lamp):
		var lamp: SpotLight3D=p.lamp
		if not lamp.is_visible_in_tree() or lamp.light_energy<=0.: return 0.
		origin=lamp.global_position
		axis=-lamp.global_basis.z.normalized()
		reach=lamp.spot_range
		spread=lamp.spot_angle
	else:
		if p.local: return 0.
		origin=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
		axis=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var cutoff=cos(deg_to_rad(spread))
	var inner=cos(deg_to_rad(spread*.56))
	var strength=0.
	for height in [1.67,1.46]:
		var at=actor.to_global(Vector3(0,height,.095))
		var ray=at-origin
		if ray.length_squared()>reach*reach: continue
		var power=smoothstep(cutoff,inner,axis.dot(ray.normalized()))
		if power>strength and game.clear_line(origin,at): strength=power
		if strength>=1.: break
	return strength

func update(v,customer: Dictionary):
	var actor=attendant(v.c)
	if is_instance_valid(shift) and (not actor or shift.actor!=actor or shift.rig!=actor.skeleton or shift.desk!=v.props or shift.is_queued_for_deletion()):
		shift.retire()
		shift=null
	if not actor or v.c.paused: return
	var best=INF
	var nearest=INF
	var peer=0
	# Only probe an in-cone face/chest during the original torch reaction.
	# The beam can come from either patron without changing who Xu answers.
	var cover=0.
	var lit=0.
	if customer.get("phase","")=="trading" and customer.get("shop_line",0)==0:
		cover=smoothstep(2.55,3.38,float(customer.get("shop_next_at",0.))-v.c.public.total_time)
	var voice=v.c.dialogue_audio.current
	var addressed=int(voice.get("actor",0)) if voice.get("source_key","")=="shop_staff" else 0
	for id in v.c.game.players:
		var p=v.c.game.players[id]
		if not is_instance_valid(p) or not p.is_inside_tree() or p.is_queued_for_deletion(): continue
		if p.downed or p.hidden or p.traversing or p.captured or not v.shop_sequence.inside(p): continue
		var score=actor.global_position.distance_squared_to(p.global_position)
		if score>100.: continue
		nearest=minf(nearest,score)
		if cover>0. and lit<1.: lit=maxf(lit,glare(v.c.game,p,actor))
		if id==addressed: score=0.
		if is_instance_valid(shift) and id==shift.peer: score*=.78
		if score<best or (score==best and id<peer):
			best=score; peer=id
	if not peer:
		if is_instance_valid(shift): shift.retire()
		shift=null
		return
	if not is_instance_valid(shift):
		shift=Shift.new()
		shift.bind(actor,v.props)
	shift.influence=1.-smoothstep(6.5,9.5,sqrt(nearest))
	shift.peer=peer
	shift.watch(v,customer,cover*lit)

class Shift extends SkeletonModifier3D:
	var actor
	var desk: Node3D
	var rig: Skeleton3D
	var bones={}
	var rest={}
	var peer=0
	var focus=""
	var last=-1.
	var rendered=-1
	var look=Vector2.ZERO
	var turn=0.
	var shade=0.
	var alert=0.
	var nod=0.
	var accent=0.

	func bind(body,parent):
		name="WindowClerk"
		actor=body; desk=parent; rig=body.skeleton
		var frame=actor.global_basis.inverse()*rig.global_basis
		for i in rig.get_bone_count():
			var key=body.Motion.tag(rig.get_bone_name(i))
			if key=="": continue
			bones[key]=i
			rest[key]=(frame*rig.get_bone_global_rest(i).basis).orthonormalized()
		rig.add_child(self)
		desk.tree_exiting.connect(retire,CONNECT_ONE_SHOT)

	func retire():
		active=false
		queue_free()

	func watch(v,row: Dictionary,cover: float):
		var c=v.c
		var now=float(c.public.total_time)
		var dt=now-last
		var cut=last<0. or dt<0. or dt>.6
		last=now
		# Remote snapshots arrive at 10 Hz. Follow the rendered actor between
		# snapshots without letting the animation run through a pause.
		if not c.game.authority:
			var frame=Engine.get_process_frames()
			dt=minf(.08,desk.get_process_delta_time()) if rendered!=frame else 0.
			rendered=frame
		var p=c.game.players[peer]
		var point=p.global_position+Vector3.UP*(1.02 if p.crouching else 1.57)
		focus="player"
		var guest=v.w.actors.get("shop_customer")
		var line=int(row.get("shop_line",0))
		var phase=row.get("phase","")
		var outside=phase in ["window_shift","leaving"] or (phase=="trading" and line in [1,2,3])
		var present=is_instance_valid(guest) and guest.is_visible_in_tree() and not guest.is_queued_for_deletion()
		if outside and present and guest.global_position.distance_squared_to(actor.global_position)<121.:
			point=guest.global_position+Vector3.UP*1.6
			focus="window"
		elif phase=="trading" and line>=4 and v.receipt.visible and not c.public.five_day.done.has("receipt"):
			var age=now-v.receipt.print_time
			if age>=.12 and age<1.35:
				point=v.receipt.to_global(Vector3(0,.083,.013))
				focus="receipt"
		var d=actor.global_basis.orthonormalized().inverse()*(point-actor.global_position)-Vector3(0,1.67,.06)
		var yaw=atan2(d.x,d.z)+cover*.33
		var pitch=-atan2(d.y,Vector2(d.x,d.z).length())+.22*cover
		var desired=Vector2(clampf(yaw,-1.31,1.31),clampf(pitch,-.3,.62))
		if not cut:
			desired=look.move_toward(look.lerp(desired,1.-exp(-dt*11.)),dt*3.7)
		look=desired
		var following=1. if focus=="window" else 0.
		var body_yaw=clampf(look.x*.40-.07,-.43,.35)
		var answer=1. if focus=="receipt" or (focus=="window" and line==2) else 0.
		var voice=c.dialogue_audio.current_voice
		var beat=0.
		if c.dialogue_audio.current.get("source_key","")=="shop_staff" and is_instance_valid(voice) and voice.active and voice.player.playing:
			var t=voice.player.get_playback_position()
			beat=smoothstep(.06,.23,t)*(1.-smoothstep(.25,.54,t))
		accent=lerpf(accent,beat,1. if cut else 1.-exp(-dt*17.))
		var k=1. if cut else 1.-exp(-dt*5.8)
		turn=lerpf(turn,body_yaw,k)
		shade=move_toward(shade,cover,1. if cut else dt*2.72)
		alert=lerpf(alert,following,k)
		nod=lerpf(nod,answer,k)

	func pose(i: int) -> Transform3D:
		return rig.global_transform*rig.get_bone_global_pose(i)

	func aim(i: int,axes: Basis):
		var parent=pose(rig.get_bone_parent(i)).basis
		rig.set_bone_pose_rotation(i,(parent.inverse()*axes).orthonormalized().get_rotation_quaternion())

	func arm(side: String,frame: Transform3D):
		# The real leading edge of the counter is 75 cm away. Rest the arms
		# across the shirt; never stretch these 53 cm chains to the printer.
		var upper=bones[side+"_arm"]
		var lower=bones[side+"_forearm"]
		var hand=bones[side+"_hand"]
		var right=side=="right"
		var reach=shade if right else 0.
		var local=Vector3(-.016,-.120,.224) if right else Vector3(.026,-.224,.206)
		var wrist=frame*local.lerp(Vector3(-.122,.132,.292),reach)
		var shoulder=pose(upper).origin
		var elbow=pose(lower).origin
		var a=shoulder.distance_to(elbow)
		var b=elbow.distance_to(pose(hand).origin)
		var link=wrist-shoulder
		var dir=link.normalized()
		var along=(a*a-b*b+link.length_squared())/(2.*link.length())
		var pole=frame.basis*Vector3(-.95 if right else .95,-1.,.53-.24*reach)
		elbow=shoulder+dir*along+pole.slide(dir).normalized()*sqrt(maxf(0.,a*a-along*along))
		var up=(elbow-shoulder).normalized()
		var fore=(wrist-elbow).normalized()
		var hinge=fore.cross(up).normalized()
		var fingers=Vector3(.98,.09,-.12) if right else Vector3(-.97,-.11,-.13)
		fingers=frame.basis*fingers.lerp(Vector3(.68,.72,-.08),reach).normalized()
		var thumb=frame.basis.y.slide(fingers).normalized()
		var twist=up.cross(hinge)
		aim(upper,Basis(twist,up,hinge))
		var roll=fore.cross(hinge).lerp(thumb.slide(fore).normalized(),.70).normalized()
		aim(lower,Basis(roll,fore,roll.cross(fore)))
		aim(hand,Basis(thumb,fingers,thumb.cross(fingers)))

	func _process_modification_with_delta(_delta: float):
		if actor.moving or actor.locomotion!="idle" or actor.dialogue_active or actor.action!="" or not actor.has_meta("day4_shop_shift"): return
		var base=actor.global_basis.orthonormalized()
		var lean=.216-.082*alert-.132*shade+.059*nod+.008*sin(last*2.62)
		var cant=-.045+.079*alert
		var body=base*Basis.from_euler(Vector3(lean,turn,cant))
		aim(bones.spine,base*Basis.from_euler(Vector3(lean*.62,turn*.52,cant*.6))*rest.spine)
		aim(bones.chest,body*rest.chest)
		aim(bones.neck,body.slerp(base*Basis.from_euler(Vector3(look.y,look.x,cant)),.43)*rest.neck)
		aim(bones.head,base*Basis.from_euler(Vector3(look.y+.024*nod+.067*accent,look.x,cant+.084*shade))*rest.head)
		var frame=Transform3D(base*Basis.from_euler(Vector3(0.,turn,cant)),pose(bones.chest).origin)
		arm("left",frame)
		arm("right",frame)

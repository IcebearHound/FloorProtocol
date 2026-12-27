extends SceneTree
## The actual story actor, clothing, paper and wedge models, without a map,
## sound, story advancement or save. Set FLOOR_PROTOCOL_QA_DIR for stills.
const Actor=preload("res://scripts/campaign/five_day_actor.gd")
const Laundry=preload("res://scripts/campaign/five_day_laundry.gd")
const Items=preload("res://scripts/campaign/physical_items.gd")
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var body
var actor
var m
var camera: Camera3D
var checks=0
var failed=0
var last={}
var max_delta=0.
var passes=0
var max_error=0.
var max_support=0.
var max_tip=0.
var max_receipt=0.
var max_wedge=0.
var max_angle=0.
var lowest=1.
var separation=INF
var fitted=false
var wedge_error=Vector2.ZERO
var lid_gap=INF
var lip_gap=INF
var surface_gap=INF
var admin={"phase":"counter"}
var wash={"called_at":-1.,"echo_at":-1.}
var f={"event":"D2-02","done":{},"world":{"actors":{"laundry_admin":admin},"laundry":wash}}
var view={"total_time":0.,"five_day":f}

class Cue extends Node:
	var player=self
	var active=true
	var playing=true
	func get_playback_position(): return .24

func _initialize(): call_deferred("run")

func check(ok: bool,message: String):
	checks+=1
	if not ok:
		failed+=1; printerr("FAIL ",message)

func stage():
	var key=DirectionalLight3D.new()
	root.add_child(key); key.rotation_degrees=Vector3(-32,27,0); key.light_energy=1.25
	var fill=DirectionalLight3D.new()
	root.add_child(fill); fill.rotation_degrees=Vector3(-29,-100,0); fill.light_energy=.59
	camera=Camera3D.new(); root.add_child(camera); camera.current=true
	var environment=Environment.new(); camera.environment=environment
	environment.background_mode=Environment.BG_COLOR; environment.background_color=Color("444d51")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("f3f5ec"); environment.ambient_light_energy=.44

func photo(id: String,eye=Vector3(.62,1.64,.94),at=Vector3(0,1.347,.085),fov=56.):
	if not is_instance_valid(camera) or output.is_empty(): return
	camera.fov=fov
	camera.global_position=actor.to_global(eye)
	camera.look_at(actor.to_global(at))
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join("pocket-"+id+".webp"),false,.98)==OK,"photo "+id)

func watch():
	if not is_instance_valid(m) or not m.solved or not m.active: return
	passes+=1
	max_error=maxf(max_error,m.hand_error)
	var high=-INF
	var near=INF
	var contact=-INF
	var gap=1.
	var angle=0.
	var wedge=Vector2(-INF,-INF)
	var to_lid=m.lid.transform.affine_inverse()
	for side in m.chains:
		var chain=m.chains[side]
		var hand=m.world_pose(chain.hand)
		var fore=m.world_pose(chain.forearm)
		# A wrist can hit every mark yet snap half a turn between samples.
		for bone in [chain.arm,chain.forearm,chain.hand]:
			var rot=(actor.global_basis.inverse()*m.world_pose(bone).basis).orthonormalized().get_rotation_quaternion()
			if last.has(bone): max_delta=maxf(max_delta,rad_to_deg(rot.angle_to(last[bone])))
			last[bone]=rot
		var fingers=hand.basis.orthonormalized()*m.PALM
		angle=maxf(angle,rad_to_deg(fingers.y.angle_to(hand.origin-fore.origin)))
		var offset=m.wallet.to_local(hand.origin)
		for v in m.palm_points(side,m.wallet.global_basis):
			var p=v+offset
			if fitted and side=="right":
				# A good distance to the moving coin alone says nothing about
				# the thumb on the far side of the case. Test the whole skin
				# in the lid's moving frame, including its clasp and lining.
				var b=to_lid*p
				var edge=maxf(absf(b.x)-.075,absf(b.z-.046)-.05)
				lid_gap=minf(lid_gap,maxf(edge,maxf(-.0035-b.y,b.y-.006)))
				var clasp=maxf(absf(b.x)-.011,absf(b.z-.101)-.011)
				lid_gap=minf(lid_gap,maxf(clasp,maxf(-.004-b.y,b.y-.008)))
				if absf(p.x)<.0755 and absf(p.z)<.051 and (absf(p.x)>.0665 or absf(p.z)>.0415):
					lip_gap=minf(lip_gap,p.y-.029)
			if absf(p.x)<.074 and absf(p.z)<.049:
				if side=="left": high=maxf(high,p.y)
				else: gap=minf(gap,p.y)
			if side=="right": near=minf(near,p.distance_to(m.token.position))
		if side=="right" and (m.ticket.visible or m.stops.visible):
			var prop=m.ticket if m.ticket.visible else m.stops
			var frame=prop.global_basis.orthonormalized()
			var shift=frame.inverse()*(hand.origin-prop.global_position)
			for v in m.palm_points(side,frame):
				var p=v+shift
				if absf(p.x)<.053 and absf(p.z)<.066:
					contact=maxf(contact,p.y)
					if m.stops.visible and absf(p.x)>.003:
						var which=0 if p.x<0. else 1
						wedge[which]=maxf(wedge[which],p.y)
	if m.ticket.visible: max_receipt=maxf(max_receipt,absf(contact))
	if m.stops.visible:
		max_wedge=maxf(max_wedge,absf(contact))
		wedge_error=wedge_error.max(wedge.abs())
	surface_gap=minf(surface_gap,-maxf(high,contact))
	max_support=maxf(max_support,absf(high))
	if m.phase=="count" and m.issued==1. and not m.startled:
		max_tip=maxf(max_tip,near)
	if m.phase=="exit": separation=minf(separation,gap)
	if m.phase=="count": lowest=minf(lowest,gap)
	if m.phase!="released": max_angle=maxf(max_angle,angle)

func touch(now: float,audio=null):
	view.total_time=now
	var before=view.duplicate(true)
	var origin=body.transform
	var previous=m
	m=Laundry.Pocket.follow(m,body,view,true,audio)
	if m!=previous:
		m.cache_palms()
		m.rig.skeleton_updated.connect(watch)
	actor.clock=now
	var clip="motion/walk" if admin.phase=="exit" else "motion/idle"
	if actor.animation.current_animation!=clip: actor.animation.play(clip)
	actor.animation.seek(fposmod(now,.81),true)
	var serial=passes
	m.rig.advance(.016)
	await process_frame
	check(passes>serial and m.props.is_visible_in_tree(),"final skin update "+str(now))
	check(body.transform==origin and actor.animation.current_animation==clip and before==view,"pose alone "+str(now))

func run():
	if DisplayServer.get_name()=="headless":
		output=""
		await exercise(false)
		# Start a new encounter with its own clocks and extrema.
		admin.phase="counter"; wash.called_at=-1.; wash.echo_at=-1.
		f.event="D2-02"; f.done={}; last.clear(); m=null
		max_delta=0.; max_error=0.; max_support=0.; max_tip=0.
		max_receipt=0.; max_wedge=0.; max_angle=0.; lowest=1.; separation=INF
		wedge_error=Vector2.ZERO; surface_gap=INF
	await exercise(true)
	print("LAUNDRY_POCKET ",checks," checks ",failed," failures")
	quit(1 if failed else 0)

func exercise(detailed: bool):
	fitted=detailed
	body=Actor.new(); root.add_child(body)
	body.build("cast/psx/Character_35_Female")
	body.position=Vector3(3037,.17,-2611); body.rotation.y=-PI*.5
	actor=body.avatar; actor.set_process(false); actor.animation.process_mode=Node.PROCESS_MODE_DISABLED
	if DisplayServer.get_name()!="headless": stage()
	var skin=actor.model.find_children("*","MeshInstance3D",true,false)[0]
	if fitted and DisplayServer.get_name()=="headless":
		# Mirror staff_avatar.install_detail: same fitted skeleton, same binds.
		skin.mesh=load(Laundry.Pocket.DETAIL)
	check((skin.mesh.resource_path==Laundry.Pocket.DETAIL)==fitted,"requested skin is actually installed")
	print("POCKET_SKIN ",skin.mesh.resource_path)
	var w={"c":{"public":view},"root":body,"physical_sources":{}}
	Items.sources(w)
	check(w.physical_sources.is_empty() and Items.grants(view,"D2-02/wedge").wedge==2,"no hovering copies, two stops still granted")
	await touch(.0)
	check(m.coat.visible and m.ticket.visible and m.ticket.name=="Washer04" and not m.stops.visible,"offer actual coat and slip")
	await photo("ticket")
	f.done.ticket=true
	for i in 33: await touch(.1+i*.04)
	var coin=m.token.position
	await photo("far",Vector3(.27,1.68,.75),Vector3(.025,1.25,.25),37.)
	await touch(2.48)
	check(not m.coat.visible and not m.ticket.visible and coin.distance_to(m.token.position)>.02,"separate the change after collection")
	await photo("change",Vector3(.27,1.68,.75),Vector3(.025,1.25,.25),37.)
	wash.called_at=2.5
	for i in 20: await touch(2.5+i*.05)
	var stopped=m.token.position
	check(m.fold==1. and is_zero_approx(m.lid.rotation.x),"clasp shuts on first voice")
	body.rotation.y=-2.25
	var cue=Cue.new()
	var audio={"current":{"source_key":"laundry_admin"},"current_voice":cue}
	await touch(4.58,audio)
	check(m.answering==1.,"nod follows the playing voice")
	await photo("reply")
	audio.current.source_key="five_laundry_back"
	await touch(4.65,audio)
	check(m.answering==0.,"no speech on the fake call")
	cue.free()
	wash.echo_at=6.
	for i in 10: await touch(6.+i*.05)
	check(m.token.position==stopped and m.echo>.95,"repeated voice tightens grip without resuming count")
	var released=m
	m.rig.skeleton_updated.disconnect(watch)
	m=Laundry.Pocket.follow(m,body,view,false)
	check(m==null and not released.active and not released.props.visible,"leave earshot")
	await process_frame
	await touch(6.5)
	check(m.fold==1. and m.token.position==stopped and not m.ticket.visible,"join on the real call without replaying sale")
	await photo("echo")
	admin.phase="exit"; body.moving=true
	for i in 47:
		body.position.z+=.055; body.rotation.y=lerp_angle(-2.25,-.49,smoothstep(.0,5.,float(i)))
		await touch(7.5+i*.022)
	check(m.stops.visible and m.stops.get_child_count()==2 and actor.moving,"two stops travel with the attendant")
	await photo("exit")
	admin.phase="outside"; body.moving=false
	for i in 12: await touch(10.+i*.063)
	check(m.offer==1. and m.stops.visible and not actor.moving,"offer outside")
	await photo("offer")
	await photo("stops",Vector3(.092,1.605,.841),Vector3(-.133,1.28,.38),33.)
	f.event="D2-03"; f.done={}
	for i in 15: await touch(11.+i*.079)
	check(not m.stops.visible and m.release==1. and not m.ticket.visible,"release on grant")
	if fitted:
		# In the regular sequence the coin is on the near side at the call.
		# Interrupt the far stroke as well, when the thumb is next to the lid.
		m.rig.skeleton_updated.disconnect(watch)
		m=Laundry.Pocket.follow(m,body,view,false)
		await process_frame
		last.clear(); admin.phase="counter"; f.event="D2-02"; f.done={"ticket":true}
		wash.called_at=14.8; wash.echo_at=-1.
		for i in 22: await touch(14.8+i*.04)
		print("POCKET_DETAIL mm wedge=",wedge_error*1000," lid=",lid_gap*1000," lip=",lip_gap*1000," support_min=",surface_gap*1000)
		check(wedge_error.x<.004 and wedge_error.y<.004,"each rubber stop meets the hand")
		check(surface_gap>=0.,"hand stays below supported objects")
		check(lid_gap>0. and lip_gap>0.,"thumb avoids moving clasp, lid and rim")
	print("POCKET_FIT mm arm=",max_error*1000," support=",max_support*1000," coin=",max_tip*1000," stub=",max_receipt*1000," wedge=",max_wedge*1000," min=",lowest*1000," exit=",separation*1000," angle=",max_angle," step=",max_delta)
	check(max_error<.002 and max_support<.003,"unchanged-length arms and case support")
	check(max_tip<.008 and max_receipt<.004 and max_wedge<.004,"contact on original deformed palms")
	check(lowest>.014 and separation>.028 and max_angle<80.,"fingers clear case and come away before walking")
	check(max_delta<58.,"continuous pronation through the two palm reversals")
	m.rig.skeleton_updated.disconnect(watch)
	var adapter=Laundry.new(); adapter.pocket=m; adapter.restore()
	await process_frame
	check(not is_instance_valid(m) and not actor.has_node("AttendantProps") and actor.skeleton!=null,"restore original rig")
	body.free()

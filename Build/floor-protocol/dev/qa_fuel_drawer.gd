extends SceneTree
## Real Character_09 skin, service sash and six authored tools; no street,
## save, network, or sound playback. FLOOR_PROTOCOL_QA_DIR enables stills.
const Actor=preload("res://scripts/campaign/five_day_actor.gd")
const Fuel=preload("res://scripts/campaign/five_day_fuel.gd")
const Drawer=preload("res://scripts/campaign/fuel_drawer.gd")
const Items=preload("res://scripts/campaign/physical_items.gd")
const WindowFrame=preload("res://scripts/campaign/fuel_service_window.gd")
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var frame: Node3D
var body
var rack
var player
var state: Dictionary
var f: Dictionary
var view: Dictionary
var players: Dictionary
var channel: Dictionary
var prev={}
var edges={}
var closest_edge=INF
var hand_gap=INF
var middle_error=0.
var worst=0.
var peak=""
var wrist_error=0.
var bar_error=0.
var right_release=0.
var sample=-1.
var checks=0
var failures=0
var on_shift=false
var service_wrist=Vector3.ZERO
var service_heading=Vector3.ZERO
var switch_gap=INF
var planted_feet={}
var foot_error=0.

var tray_cues=[]
func spatial(key: String,at: Vector3,db: float):
	tray_cues.append(key)
	check(at.is_equal_approx(rack.pan.global_position) and db<0.,"sound follows the moving pan")
	var outward=key=="drawer_slide"
	var when=rack.sent+Drawer.PUSH_CUE if outward else rack.taken+Drawer.REST_CUE
	check(view.total_time>=when and view.total_time-when<.0201 and db==(-12. if outward else -13.),"original sound cue and level "+key)

class Cue:
	var active=true
	var player=Playback.new()
	class Playback:
		var playing=true
		var at=0.
		func get_playback_position(): return at

class User extends Node3D:
	var held_item=Equipment.new()
	var item="flashlight"
	class Equipment extends "res://scripts/held_item_state.gd":
		func desired(p) -> String: return p.item

func _initialize(): run.call_deferred()

func check(ok: bool,note: String):
	checks+=1
	if ok: return
	failures+=1; printerr("FAIL ",note)

func setup(detail: bool):
	frame=Node3D.new(); body=Actor.new(); rack=Drawer.new(); player=User.new()
	state={"collected":false}
	f={"event":"D2-03","done":{},"world":{"fuel":state}}
	view={"stage":"home","day":2,"total_time":0.,"supplies":{"flashlight":1},"five_day":f}
	players={4:player}
	channel={"current":{"source_key":"fuel_staff"},"current_voice":Cue.new()}
	sample=-1.; worst=0.; peak=""; wrist_error=0.; bar_error=0.; right_release=0.
	closest_edge=INF; hand_gap=INF; middle_error=0.; edges.clear(); prev.clear(); tray_cues.clear()
	root.add_child(frame)
	frame.position=Vector3(3000,0,0)+WindowFrame.SILL
	var shell=WindowFrame.new()
	shell.joinery(); shell.mount(frame,"CashWindow",1,0.)
	frame.add_child(body); body.build("cast/psx/Character_09")
	# install_detail is skipped without a display. Use the same original
	# detail mesh, skeleton, bind weights and animation as the render path.
	var skin=body.avatar.model.find_children("*","MeshInstance3D",true,false)[0]
	if detail and DisplayServer.get_name()=="headless": skin.mesh=load(Drawer.DETAIL)
	check(skin.skin and skin.get_node_or_null(skin.skeleton)==body.avatar.skeleton and (skin.mesh.resource_path==Drawer.DETAIL)==detail,"requested skin with original binds")
	print("FUEL_SKIN ",skin.mesh.resource_path)
	body.position=Vector3(0.,-1.16,-.89)
	frame.add_child(player); player.position=Vector3(0.,-1.16,1.41)
	body.avatar.set_process(false)
	body.avatar.animation.process_mode=Node.PROCESS_MODE_DISABLED
	body.avatar.animation.play("motion/idle")
	rack.mount(frame,Vector3.ZERO)
	if DisplayServer.get_name()=="headless": output=""
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output)
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-32.,-23.,0.); fill.light_energy=.72
	frame.add_child(fill)
	shell.task_light(frame,Vector3(-.29,1.136,-.108),2.36,1.62)
	var camera=Camera3D.new()
	frame.add_child(camera)
	camera.position=Vector3(.16,.44,1.41); camera.fov=46.
	camera.look_at(frame.to_global(Vector3(0,.24,-.16)))
	camera.make_current()

func snap(key: String):
	if output.is_empty(): return
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_webp(output.path_join("fuel-drawer-"+key+".webp"),false,.95)==OK,key)

func outline(part: Node3D) -> AABB:
	var bounds=AABB()
	for node in part.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree(): continue
		var box=rack.pan.global_transform.affine_inverse()*node.global_transform*node.get_aabb()
		bounds=box if not bounds.has_surface() else bounds.merge(box)
	return bounds

func fit():
	var boxes=[]
	check(rack.loadout.get_child_count()==6 and rack.wedges.size()==2,"four original tools plus both rubber stops")
	for part in rack.loadout.get_children():
		var box=outline(part)
		print(part.name," ",box)
		check(box.has_volume() and absf(box.position.y)<.0007,str(part.name)+" touches the rubber deck")
		check(box.position.x>-.468 and box.end.x<.229 and box.position.z>-.185 and box.end.z<.185,str(part.name)+" inside the raised edges")
		for other in boxes: check(not other.grow(.004).intersects(box),"four millimetres between bodies")
		boxes.append(box)
		check(box.end.y+rack.pan.position.y<0.,str(part.name)+" below the sill until requested")
	var shelf=rack.base.get_aabb()
	var pan=rack.pan.get_aabb()
	var top=-INF
	for s in rack.base.mesh.get_surface_count():
		for v in rack.base.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if v.x>pan.position.x: top=maxf(top,v.y)
	check(absf(top-rack.pan.position.y-pan.position.y)<.0002,"tray rests on its shelf")
	check(shelf.end.z<-.129 and rack.pan.position.z+pan.end.z<-.129,"shelf and tray on the shop side")
	check(pan.position.x>-.49 and pan.end.x<.243,"fits the rubber mat")
	check(not rack.base.find_children("*","CollisionObject3D",true,false),"no aiming or collision change")
	# Candy_003 uses mesh Candy_002, 341 x 168 x 588 mm, not its namesake.
	var display=AABB(Vector3(.614,-.064,-.829),Vector3(.342,.168,.588))
	for node in [rack.base,rack.pan]:
		for s in node.mesh.get_surface_count():
			var clear=true
			for v in node.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if display.grow(.005).has_point(frame.to_local(node.to_global(v))): clear=false; break
			check(clear,"behind the opening: Candy_003")

# SkeletonModifier3D restores the base poses immediately after this signal.
func observe():
	measure(absf(body.rotation.y)<.001)

func measure(right_on_bar: bool):
	if sample==view.total_time: return
	sample=view.total_time
	var duty=rack.duty
	var limits={}
	wrist_error=maxf(wrist_error,duty.hand_error)
	for side in duty.chains:
		var arm=duty.chains[side]
		for i in [arm.arm,arm.forearm,arm.hand]:
			var q=duty.world_pose(i).basis.orthonormalized().get_rotation_quaternion()
			if prev.has(i):
				var degrees=rad_to_deg(q.angle_to(prev[i]))
				if degrees>worst:
					worst=degrees
					peak="%s t=%.2f yaw=%.3f pan=%s"%[duty.rig.get_bone_name(i),sample,body.rotation.y,rack.pan.position]
			prev[i]=q
		var offset=rack.pan.to_local(duty.world_pose(arm.hand).origin)-Drawer.BAR
		var nearest=1.
		var middle=1.
		var points=duty.palm_points(side,rack.pan.global_basis)
		var hull=Vector3(-INF,-INF,-INF)
		# A long triangle can cross the bar between two clear vertices.
		for pair in edges[side]:
			var a=points[pair.x]+offset; var b=points[pair.y]+offset
			var q=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,Vector2(a.y,a.z),Vector2(b.y,b.z))
			closest_edge=minf(closest_edge,q.length()-.018)
		for v in points:
			var point=v+offset
			# Separate along the bar, the retreat, or the upward diagonal.
			# A positive projected gap separates the entire two hand meshes.
			var span=Vector3(point.x,(point.x+point.z)/sqrt(2.),point.dot(Vector3(1,-1,.4).normalized()))
			hull=hull.max(-span if side=="left" else span)
			if absf(point.x-Drawer.HAND_X[side])<.03:
				middle=minf(middle,Vector2(point.y,point.z).length()-.018)
			if absf(point.x-Drawer.HAND_X[side])<.078:
				nearest=minf(nearest,Vector2(point.y,point.z).length()-.018)
		limits[side]=hull
		if side=="left" or right_on_bar:
			bar_error=maxf(bar_error,absf(nearest))
			middle_error=maxf(middle_error,absf(middle))
		elif body.rotation.y>1.2:
			right_release=maxf(right_release,nearest)
	var gaps=-limits.left-limits.right
	hand_gap=minf(hand_gap,gaps[gaps.max_axis_index()])

func observe_shift():
	var duty=rack.duty
	measure(is_zero_approx(duty.working) and is_zero_approx(duty.throw_switch) and absf(body.rotation.y)<.001)
	for leg in duty.chains.values():
		planted_feet[leg.foot]=duty.world_pose(leg.foot).origin
	var hand=duty.world_pose(duty.chains.right.hand).origin
	service_wrist=frame.to_local(hand)
	var mouth=duty.world_pose(duty.head)*duty.socket
	service_heading=frame.global_basis.inverse()*mouth.basis.z.normalized()
	if duty.throw_switch>.999:
		var offset=rack.remote.to_local(hand)
		var nearest=INF
		for v in duty.palm_points("right",rack.remote.global_basis):
			var point=v+offset
			if absf(point.x)<.075: nearest=minf(nearest,Vector2(point.y,point.z).length())
		switch_gap=nearest-.027

func step(t: float,yaw: float,at: float):
	view.total_time=t; body.rotation.y=yaw
	channel.current_voice.player.at=at
	rack.offer(body,view,players)
	rack.sync(body,view,players,true,channel,null if on_shift else self)
	var hand=rack.duty
	if sample<0.:
		hand.cache_palms()
		for side in ["left","right"]:
			edges[side]=hand.push.edges(hand.palms[side])
			check(not edges[side].is_empty(),"real skin edges "+side)
		hand.rig.skeleton_updated.connect(observe_shift if on_shift else observe)
	body.avatar.clock=t
	body.avatar.animation.seek(fposmod(t,.81),true)
	hand.rig.advance(.02)
	await process_frame
	if on_shift:
		# The modifier has just restored the underlying idle sample. Compare
		# the actual posed ankles with that same sample, not a world mark.
		for joint in planted_feet:
			foot_error=maxf(foot_error,planted_feet[joint].distance_to(hand.world_pose(joint).origin))

func run():
	if DisplayServer.get_name()=="headless": await exercise(false)
	await exercise(true)
	await window_shift()
	print("FUEL_DRAWER %d checks %d failures"%[checks,failures])
	quit(1 if failures else 0)

func exercise(detail: bool):
	setup(detail)
	var store=Fuel.new()
	store.c={"public":view,"member_tokens":{4:"owner",1:"witness"},"model":{"data":view},"game":{"authority":true,"players":players}}
	var w={"c":store.c,"root":frame}
	await step(0.,0.,0.)
	check(rack.duty.fitted==detail,"pose follows actual installed skin")
	fit()
	for i in range(1,16): await step(i*.02,0.,i*.02)
	check(rack.duty.reply>.95 and rack.duty.jolt==0.,"answer follows the clerk's voice")
	await snap("register")
	channel.current.source_key="fuel_inspection"
	for i in 26: await step(.32+i*.02,minf(1.23,.072*i),i*.02)
	check(rack.duty.jolt>.2 and rack.duty.reply==0.,"call from the inspection bay")
	await snap("call")
	channel.current.source_key="fuel_staff"
	for i in 13: await step(.84+i*.02,maxf(.67,1.23-i*.072),i*.02)
	check(rack.duty.reply>.9 and rack.duty.jolt==0. and is_equal_approx(rack.pan.position.z,Drawer.HOME),"clerk calls us back without offering the power kit early")
	channel.current_voice.player.playing=false
	f.done.isolate=true
	player.position.z=7.
	for i in 15: await step(1.10+i*.02,maxf(0.,.67-i*.072),.25)
	check(rack.duty.jolt==0. and rack.sent<0.,"silence, waiting for a member to come back")
	player.position.z=1.41
	var last=rack.pan.position
	var smooth=true
	var steps=ceili(Drawer.SLIDE_TIME/.02)+4
	for i in steps:
		var elapsed=i*.02
		await step(1.4+elapsed,0.,0.)
		var at=rack.pan.position
		if elapsed<Drawer.SLIDE_TIME-.001: check(not rack.ready(view),"no grant in mid-travel")
		if elapsed<Drawer.LIFT_TIME: check(is_equal_approx(at.z,Drawer.HOME),"lift behind the ledge")
		else: check(absf(at.y+rack.pan.get_aabb().position.y-WindowFrame.MAT_TOP)<.0002,"tray on the mat")
		smooth=smooth and at.y>=last.y and at.z>=last.z and last.distance_to(at)<.022
		last=at
	check(smooth and is_equal_approx(last.z,Drawer.OFFER),"loaded pan rises then slides out")
	check(rack.ready(view) and is_equal_approx(float(state.offer_at),1.4),"actual end stop authorizes collection once")
	check(tray_cues==["drawer_slide"],"one outward slide as the load approaches")
	await snap("offer")
	Items.effect(w,"D2-03","power",4)
	check(view.physical_items.get("migrated",false) and view.supplies.flashlight==2
			and Items.owned(view,1).get("flashlight")==1 and Items.owned(view,4).get("flashlight")==1,
			"day two inventory reconciled for both members")
	store.effect("D2-03","power",{})
	f.done.power=true
	for item in ["portable_power","tester","strap","alley_module"]:
		check(Items.owned(view,4).get(item)==1 and not Items.owned(view,1).has(item),item+" granted to the recipient alone")
	check(Items.owned(view,4).get("wedge")==2 and not Items.owned(view,1).has("wedge"),"the two wedges arrive with Zhou's tools")
	check(not Items.grants(view,"D2-03/power").has("wedge"),"no duplicate pair in an old save with wedges already in custody")
	player.item="portable_power"
	var front=0.
	var copies=0
	for i in ceili(Drawer.RETURN_TIME/.02)+4:
		if i>0: player.held_item.update(player,.02)
		await step(1.4+(steps+i)*.02,0.,0.)
		if rack.pan.position.y<Drawer.DECK-.001: check(is_equal_approx(rack.pan.position.z,Drawer.HOME),"clear ledge before lowering")
		if i==3:
			check(rack.loadout.is_visible_in_tree(),"supported while the previous equipment lowers")
			await snap("receive")
		front=maxf(front,rack.pan.position.z+rack.pan.get_aabb().end.z)
		if player.held_item.current==player.item and rack.loadout.visible: copies+=1
	check(copies==0 and player.held_item.shows("portable_power"),"one visible battery at pickup")
	check(front<.376 and front>.36,"stops inside the sill lip")
	check(not rack.loadout.visible and rack.pan.position.is_equal_approx(Vector3(0,Drawer.STOW,Drawer.HOME)),"empty pan returns")
	await snap("return")
	check(sample>3. and wrist_error<.002 and bar_error<.002,"both real palms track the bar")
	print("FUEL_SEAT min edge mm %.3f, centre error mm %.3f, separation mm %.3f"%[closest_edge*1000.,middle_error*1000.,hand_gap*1000.])
	check(closest_edge>=0. and closest_edge<.002 and middle_error<.002,"no cut across grip; hold the middle of each rubber sleeve")
	check(hand_gap>.003,"right fingers clear planted left throughout the turn")
	check(right_release>.038 and worst<13.,"right hand lifts; no elbow flip")
	print("FUEL_PEAK ",peak," release mm %.3f"%(right_release*1000.))
	print("FUEL_GRIP skin mm %.3f, wrist mm %.3f, max step %.2f deg/20ms, lip mm %.1f"%[bar_error*1000.,wrist_error*1000.,worst,1000.*(.4155-front)])
	body.avatar.skeleton.skeleton_updated.disconnect(observe)
	if detail:
		channel.current_voice.player.playing=true
		channel.current.text=Drawer.Attendant.POWER
		body.avatar.skeleton.skeleton_updated.connect(observe_shift)
		for i in 53: await step(sample+.02,0.,sample+.02-rack.taken)
		check(rack.duty.warning>.92 and service_wrist.y>.14 and is_equal_approx(rack.pan.position.y,Drawer.STOW),"warns the recipient only after seating the empty pan")
		check(wrist_error<.002 and bar_error<.002 and closest_edge>=0. and hand_gap>.003 and worst<13.,"warning clears the original planted hand and grip")
		await snap("warning")
		body.avatar.skeleton.skeleton_updated.disconnect(observe_shift)
		channel.current_voice.player.playing=false
	rack.sync(body,view,players,false)
	check(not rack.base.visible and rack.duty==null,"leave range")
	player.held_item.current="none"
	rack.sync(body,view,players,true,channel,self)
	check(not rack.loadout.visible and is_equal_approx(rack.pan.position.z,Drawer.HOME),"late join after collection")
	view.total_time=.01; state.collected=false; f.done.clear()
	rack.sync(body,view,players,true,channel,self)
	check(rack.loadout.visible and is_equal_approx(rack.pan.position.z,Drawer.HOME),"rewound")
	f.done.isolate=true; rack.dismiss()
	view.total_time=float(state.offer_at)+Drawer.SLIDE_TIME+.2
	rack.sync(body,view,players,true,channel,self)
	rack.sync(body,view,players,true,channel,self)
	check(is_equal_approx(rack.pan.position.z,Drawer.OFFER),"paused or loaded at counter; do not replay the offer")
	check(tray_cues==["drawer_slide","drawer_catch"],"one spring catch, silence at pause, late joins and rewind")
	f.event="D2-04"; rack.sync(body,view,players,true)
	check(not rack.base.visible and rack.duty==null,"episode has changed")
	await process_frame
	check(body.avatar.skeleton.find_children("*","SkeletonModifier3D",false,false).all(func(n):return not n.name.begins_with("WindowDuty03")),"modifier retired")
	frame.free()

# Repeat just the service work with two visitors and the real transcript.
# The original rail exercise above keeps its independent grip checks.
func window_shift():
	on_shift=true
	planted_feet.clear()
	setup(true)
	var second=User.new()
	frame.add_child(second); players[8]=second
	second.position=Vector3(.54,-1.16,1.2)
	player.position.x=-.42
	var mark=body.global_transform
	channel.current_voice.player.playing=false
	for i in 62: await step(.02*i,0.,0.)
	var duty=rack.duty
	check(duty.visitor==8 and service_wrist.y>.06 and service_heading.y<-.12,"checks the stock above the sill for the nearer customer")
	await snap("stock")
	f.done.register=true
	channel.current_voice.player.playing=true
	channel.current.actor=4
	channel.current.text=Drawer.Attendant.REGISTER
	for i in 44: await step(sample+.02,0.,1.49+.02*i)
	check(duty.visitor==4 and duty.indicate>.88 and service_wrist.y>.09,"registrant, not the nearest bystander, gets directions")
	await snap("directions")
	f.done.cart=true; f.done.empty=true; f.done.manager=true
	channel.current.text=Drawer.Attendant.MANAGER[2][1]
	for i in 63: await step(sample+.02,0.,1.01+.02*i)
	var pointing=service_wrist
	check(service_heading.x<-.22 and pointing.x<-.225 and pointing.y>.085,"eyes and hand lead to the driver under the awning")
	await snap("driver")
	var glance=duty.sight
	await step(sample,0.,2.65)
	check(duty.sight==glance and service_wrist.distance_to(pointing)<.0005,"paused exchange does not advance")
	channel.current.text=Drawer.Attendant.MANAGER[4][1]
	for i in 57: await step(sample+.02,0.,.98+.02*i)
	check(duty.alert>.9 and service_heading.x>-.28 and service_wrist.distance_to(pointing)>.1,"returns to the speaker on recognition")
	await snap("recognition")
	channel.current_voice.player.playing=false
	f.done.rollcall=true
	for i in 35: await step(sample+.02,0.,0.)
	state.claim_at=sample
	for i in 44: await step(sample+.02,-minf(.32,.072*i),0.)
	check(duty.throw_switch>.999 and absf(switch_gap)<.002,"palm on the depressed orange switch")
	await snap("switch")
	for i in 44:
		var turn=lerpf(-.32,.59,smoothstep(1.24,1.72,sample+.02-state.claim_at))
		await step(sample+.02,turn,0.)
	for i in 11: await step(sample+.02,maxf(0.,.59-(i+1)*.072),0.)
	check(duty.throw_switch==0. and duty.working==0. and body.global_position.is_equal_approx(mark.origin),"both hands ready, actor still at the real window")
	print("FUEL_SHIFT wrist %.3f bar %.3f edge %.3f middle %.3f gap %.3f switch %.3f feet %.3f mm; peak "%[wrist_error*1000.,bar_error*1000.,closest_edge*1000.,middle_error*1000.,hand_gap*1000.,switch_gap*1000.,foot_error*1000.],peak)
	check(planted_feet.size()==2 and foot_error<.003,"both feet retain the original idle sample during weight transfer")
	check(wrist_error<.002 and bar_error<.002 and middle_error<.002 and closest_edge>=0. and hand_gap>.003,"shift keeps planted hand and clears both grips")
	check(worst<13.,"continuous arm turns through the service poses")
	duty.rig.skeleton_updated.disconnect(observe_shift)
	rack.sync(body,view,players,false)
	check(not duty.tracking and duty.portrait.get_instance_shader_parameter(&"offer")==Vector4.ZERO,"departing releases the clerk's eyes")
	await process_frame
	frame.free()

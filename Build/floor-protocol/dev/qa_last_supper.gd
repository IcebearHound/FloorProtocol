extends "res://dev/qa_five_day_continuous.gd"
## Start on a real post-hospital save. Never move the player or set a task bit.
var job=""
var shots={}
var heard={}
var bites={}
var contact=0.
var lip=0.
var meal
var occupied_door=false
var seen_runner=false
var lineup={}
var peak_extras=[0,0,0]
var full_cast=false
var first_stride={}
var sprints={}
var position_at_counter=Vector3.ZERO
var public_address=false
var street_mix=false
var score_run=false
var score_sky=false
var stock=0
var original_look=Vector2.ZERO
var original_body=Vector3.ZERO
var start_hunger=0.
var decline=OS.get_environment("FLOOR_PROTOCOL_SKIP_TOAST")=="1"
var grip=0.
var echo=false
var taps={}
var phone_taken=false
var wrist_at_cradle=false
var dusk_pass

# The running takes contain real flight phases. Compare their moving
# support plane, not the ankles, to the collision under the same shot.
var grade_hits=[0,0,0]
var grade_samples=[0,0,0]
var grade_peak=0.
var grade_worst=""
var kerb_steps=0

func survey_runners(film,shot: int):
	if film.arrivals.compact or grade_samples[shot]>=3: return
	if film.time<[5.47,8.41,10.5][shot]+grade_samples[shot]*.68: return
	grade_samples[shot]+=1
	var lateral=Vector3.RIGHT if shot==2 else Vector3.BACK
	var ray=PhysicsRayQueryParameters3D.new()
	ray.collision_mask=1
	var world=c.map.get_world_3d().direct_space_state
	for row in film.arrivals.people:
		var body=row.body
		if not body.is_visible_in_tree() or not film.camera.is_position_in_frustum(body.global_position+Vector3.UP): continue
		var point=body.global_position
		ray.from=point+Vector3.UP*.26
		ray.to=point-Vector3.UP*.43
		var hit=world.intersect_ray(ray)
		if hit.is_empty():
			check(false,"missing running surface at "+str(body.position))
			continue
		grade_hits[shot]+=1
		var error=absf(point.y-hit.position.y)
		if error>.006:
			# At a true kerb the support travels between two different
			# surfaces. Both have to be within a single shoe's footprint.
			var low=hit.position.y
			var high=low
			for side in [-.125,.125]:
				ray.from=point+lateral*side+Vector3.UP*.26
				ray.to=point+lateral*side-Vector3.UP*.43
				var edge=world.intersect_ray(ray)
				if not edge.is_empty():
					low=minf(low,edge.position.y)
					high=maxf(high,edge.position.y)
			if high-low>.06 and point.y>=low-.006 and point.y<=high+.006 and error<.081:
				kerb_steps+=1
				continue
		if error>grade_peak:
			grade_peak=error
			grade_worst=str(body.name)+" at "+str(body.position)+" hit "+str(hit.position-c.ORIGIN)

# Sample the final Skin on exactly the arm copies visible to the diner.
# Skeleton3D restores the unmodified bones before frame_post_draw.
var seated_contacts={}
var side_shots={}
var cuff_ring=AABB()
var hems={"left":PackedVector3Array(),"right":PackedVector3Array()}

func inspect_cuffs(hand,tag: String,arm: MeshInstance3D):
	var jacket=hand.jacket
	if not check(jacket!=null and jacket.coats.has_all(["left","right"]),"two walking sleeves at "+tag): return
	if cuff_ring.size==Vector3.ZERO:
		var panel=jacket.cloth.surface_get_arrays(0)
		var xyz=panel[Mesh.ARRAY_VERTEX]
		var uv=panel[Mesh.ARRAY_TEX_UV2]
		var first=true
		for i in xyz.size():
			if uv[i].y<.6 or xyz[i].y<-.015: continue
			cuff_ring=AABB(xyz[i],Vector3.ZERO) if first else cuff_ring.expand(xyz[i])
			first=false
		# Recover the real cut edge from the view mesh. The source UVs name
		# the seam; its positions and bind slots come from the rendered copy.
		var skin=arm.mesh.surface_get_arrays(0)
		var tags=p.avatar.detailed_face.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var stride=int(skin[Mesh.ARRAY_BONES].size()/tags.size())
		for i in tags.size():
			if tags[i].y!=-1.: continue
			for j in stride:
				if skin[Mesh.ARRAY_WEIGHTS][i*stride+j]<.999: continue
				var slot=skin[Mesh.ARRAY_BONES][i*stride+j]
				var side="left" if slot==hand.grips.left.slot else "right"
				hems[side].append(arm.skin.get_bind_pose(slot)*skin[Mesh.ARRAY_VERTEX][i])
	var eye=p.camera.get_camera_transform().affine_inverse()
	var bottom=Vector3(0,1.,-1./p.camera.get_camera_projection().y.y).normalized()
	var visible=arm.material_override==jacket.finish and cuff_ring.size.x>.058
	for key in [&"skin",&"jacket",&"glove"]:
		visible=visible and jacket.finish.get_shader_parameter(key)==p.arm_motion.hand.finish.get_shader_parameter(key)
	for side in ["left","right"]:
		var coat=jacket.coats[side]
		var joint=arm.global_transform*hand.rig.get_bone_global_pose(hand.equipment.chains[side].hand)
		var wrist=joint*hand.grips[side].cuff
		var overlap=INF
		var radius=0.
		var inside=coat.mesh.global_transform.affine_inverse()*joint
		for point in hems[side]:
			var hem=inside*point-cuff_ring.get_center()
			overlap=minf(overlap,-hem.y)
			radius=maxf(radius,Vector2(hem.x,hem.z).length())
		var lip=coat.mesh.to_global(cuff_ring.get_center())
		var elbow=coat.bone_pose(coat.forearm).origin
		var end=coat.bone_pose(coat.sleeve)*(Vector3.DOWN*.345)
		var margin=-(eye*end).dot(bottom)
		var flex=wrist.basis.y.angle_to(lip-elbow)
		var gap=lip.distance_to(wrist.orthonormalized()*Vector3(0,.016,.003))
		print("SUPPER_CUFF ",tag," ",side," bend_deg=",rad_to_deg(flex)," seat_mm=",gap*1000.," overlap_mm=",overlap*1000.," hem_radius_mm=",radius*1000.," shoulder_clear=",margin)
		visible=visible and not hems[side].is_empty() and overlap>.001 and radius<.034
		visible=visible and coat.visible() and coat.mesh.material_override==jacket.finish and gap<.004 and flex<.56 and margin>.06
	check(visible,"both ribbed cuffs meet the wrists with the shoulder ends below frame: "+tag)

func inspect_meal(hand,tag: String,prop: Node3D):
	if DisplayServer.get_name()=="headless" or seated_contacts.has(tag): return
	var drink=tag in ["toast","answer"]
	var side="left" if drink else "right"
	var model=p.avatar.detailed_face
	if not is_instance_valid(model): return
	await hand.rig.skeleton_updated
	if not is_instance_valid(prop) or not prop.is_visible_in_tree(): return
	var visible_arm: MeshInstance3D
	for row in hand.copies:
		if row.mesh==model.mesh and row.copy.is_visible_in_tree(): visible_arm=row.copy
	if not is_instance_valid(visible_arm): return
	inspect_cuffs(hand,tag,visible_arm)
	var palm=hand.equipment.palms[side]
	var marks=model.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var rim=PackedVector3Array()
	if not drink:
		var piece=prop.get_node("IndexedPizza") as MeshInstance3D
		for point in piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var local=piece.transform*point
			if local.y>.017 and local.x>.16: rim.append(local)
	var into=prop.global_transform.affine_inverse()*visible_arm.global_transform
	var posed={}
	var pads=[INF,INF,INF,INF]
	var thumb=INF
	var underside=INF
	var tight=INF
	for row in palm.panels:
		if row[0]!=model.mesh or row[1]!=0: continue
		for i in row[2]:
			var width=marks[i].x; var reach=-1.-marks[i].y
			if reach<32.: continue
			var at=Vector3.ZERO
			for part in palm.skin[row[2][i]]:
				if not posed.has(part[0]): posed[part[0]]=hand.rig.get_bone_global_pose(part[0])
				at+=(posed[part[0]]*part[1])*part[2]
			at=into*at
			var radius=Vector2(at.x,at.z).length()
			var cap=width>63. and reach<119.
			var digit=0 if width< -17. else 1 if width<5. else 2 if width<26. else 3
			var tip=reach>[154.,177.,186.,170.][digit] and width<46.
			if drink:
				if at.y<.003 or at.y>.139: continue
				var gap=radius-lerpf(.0388,.0456,(at.y-.032)/.079)
				tight=minf(tight,gap)
				if cap and at.z<-.024: thumb=minf(thumb,absf(gap))
				if tip and at.z>.012: pads[digit]=minf(pads[digit],absf(gap))
			else:
				if at.x<.15 or absf(at.z)>at.x*.414214: continue
				if cap and radius>.18 and radius<.208 and at.y>.017:
					for point in rim: thumb=minf(thumb,at.distance_to(point))
				if radius>.201 or cap: continue
				if tip and at.z<-.013: pads[digit]=minf(pads[digit],absf(at.y))
				if reach>88. and reach<132. and absf(width)<21.:
					underside=minf(underside,at.distance_to(hand.GRIP))
				if at.y<.014: tight=minf(tight,-at.y)
	var touching=pads.filter(func(gap): return gap<.009).size()
	print("SUPPER_GRIP ",tag," thumb=",thumb," pads=",pads," least_clearance=",tight," crease=",underside if not drink else null)
	if drink:
		check(thumb<.006 and touching==4 and tight>-.004,"near thumb opposes four far-side pads on the tapered cup: "+tag)
	else:
		check(underside<.004 and thumb<.008 and touching>=2 and tight>-.005,"crease and fingertips under the slice, thumb on the raised rim: "+tag)
	seated_contacts[tag]=true

# A second view of the same World3D, never a change to the player's lens.
func side_view(tag: String,prop: Node3D,center: Vector3,offset: Vector3):
	if DisplayServer.get_name()=="headless" or side_shots.has(tag): return
	var side=SubViewport.new()
	side.size=Vector2i(768,512)
	side.world_3d=p.camera.get_world_3d()
	side.render_target_update_mode=SubViewport.UPDATE_ONCE
	root.add_child(side)
	var detail=Camera3D.new()
	detail.cull_mask=p.camera.cull_mask
	detail.fov=39.; detail.near=.01
	side.add_child(detail)
	detail.global_position=prop.to_global(center+offset)
	detail.look_at(prop.to_global(center),prop.global_basis.y)
	await process_frame
	await RenderingServer.frame_post_draw
	side_shots[tag]=side.get_texture().get_image()
	side.queue_free()

func snap(tag: String):
	if shots.has(tag): return
	shots[tag]=true; capture_endpoint(tag)

func watch():
	var f=c.public.five_day
	if f.event!="D3-03" or not is_instance_valid(meal.fittings): return
	var rig=meal.fittings
	for sound in ["bell","rustle","ring"]:
		if rig.get(sound).playing: heard[sound]=true
	var s=f.world.pizza
	if s.active:
		if not c.prompt.text.is_empty():
			if not occupied_door: print("SUPPER_PROMPT at=",s.elapsed," prompt=",c.prompt.text)
			occupied_door=true
		if s.elapsed<.52 or s.elapsed>=6.06 or not meal.modifiers.has(p.peer_id): return
		var t=meal.drinks.age(s,0)
		for i in meal.drinks.taps.size():
			if meal.drinks.taps[i].playing: taps[i]=true
		if t>.66 and t<.98:
			if not shots.has("toast"):
				inspect_meal(meal.modifiers[p.peer_id],"toast",meal.drinks.cups[0])
				side_view("toast-side",meal.drinks.cups[0],Vector3.UP*.077,Vector3(-.255,.045,.176))
			snap("toast")
			grip=maxf(grip,meal.modifiers[p.peer_id].cup_error)
		if t>1.14 and t<1.3:
			echo=meal.drinks.cups[2].position.y>1. and not meal.food_segments[0][2].visible and rig.lamps[0][0].light_energy<rig.lamps[0][1]*.47 and is_equal_approx(rig.lamps[1][0].light_energy,rig.lamps[1][1])
			if not shots.has("answer"): inspect_meal(meal.modifiers[p.peer_id],"answer",meal.drinks.cups[0])
			snap("answer")
		if t>2. and t<2.3: snap("after")
		var hand=meal.modifiers[p.peer_id]
		if hand.captured_frame<Engine.get_process_frames()-1: return
		var actual=meal.slices[p.peer_id].filter(func(node): return node.is_visible_in_tree())
		if actual.size()!=1: return
		contact=maxf(contact,hand.support_error)
		if meal.mouth_amount()>.998:
			var cut=meal.slices[p.peer_id].find(actual[0])
			if not bites.has(cut) and hand.lip_error<.025:
				lip=maxf(lip,hand.lip_error); bites[cut]=true
				inspect_meal(hand,"bite-"+str(cut),actual[0])
				snap("bite-"+str(cut))
		if s.elapsed>.54 and s.elapsed<1.: snap("supper")
		if s.elapsed>5.02 and s.elapsed<5.3:
			if not shots.has("crust"): side_view("crust-side",actual[0],Vector3(.168,0,0),Vector3(.222,-.042,-.208))
			snap("crust")
	if s.packed and rig.receiver.reach>.99 and rig.receiver.lift<.02 and rig.receiver.wrist_error<.012:
		wrist_at_cradle=true
	if s.packed and rig.receiver.lift>.999 and not phone_taken:
		var phone=rig.receiver
		if phone.wrist_error<.012 and phone.ear_error<.005 and not rig.ring.playing:
			phone_taken=true
			print("RECEIVER palm=",phone.wrist_error," ear=",phone.ear_error)
	# Preserve the phone pause at 3 s. Capture the voiced question on this
	# already drawn frame, not one more render after the speech peak.
	if s.packed and phone_taken and rig.receiver.call_time>=3.748 and not side_shots.has("question") and DisplayServer.get_name()!="headless":
		var call=rig.receiver
		print("SUPPER_QUESTION t=",call.call_time," palm=",call.wrist_error," ear=",call.ear_error)
		side_shots.question=root.get_texture().get_image()
		check(call.call_time<3.86 and call.wrist_error<.012 and call.ear_error<.005 and not rig.ring.playing,"voiced question at 3.76 s keeps the handset seated")
	var film=meal.cinema
	if not film.active or not film.camera.current: return
	var age=film.time
	if age>5.4 and age<12.4 and film.arrivals.visible:
		var shot=0 if age<film.Edit.TRACK else 1 if age<film.Edit.GATE else 2
		survey_runners(film,shot)
		var visible_people=0
		if not full_cast and film.arrivals.people.size()>=42 and film.arrivals.people.size()==film.arrivals.GROUPS.size():
			full_cast=film.arrivals.people.all(func(r):
				return not r.body.is_processing() and not r.body.animation.has_animation("motion/idle") and r.body.animation.has_animation("motion/run") and r.body.animation.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			)
		for rider in film.arrivals.people:
			var extra=rider.body
			if not extra.is_visible_in_tree() or extra.animation.current_animation!="motion/run": continue
			if film.camera.is_position_in_frustum(extra.global_position+Vector3.UP): visible_people+=1
		peak_extras[shot]=maxi(peak_extras[shot],visible_people)
	if age>5.4 and age<9.95:
		for key in f.world.actors:
			if not key.begins_with(meal.Retreat.PREFIX): continue
			var actor=c.five_day.actors.get(key)
			if not is_instance_valid(actor) or not actor.moving: continue
			if not film.camera.is_position_in_frustum(actor.global_position+Vector3.UP): continue
			if actor.avatar.animation.current_animation!="motion/run": continue
			lineup[key]=actor.avatar.run_phase
			if not first_stride.has(key): first_stride[key]=Vector2(age,actor.position.x)
			var interval=age-first_stride[key].x
			if interval>.22 and (first_stride[key].y-actor.position.x)/interval>5.35: sprints[key]=true
			if age<film.Edit.TRACK: seen_runner=true; snap("street")
			else: snap("pavement")
	if age>10.45 and age<12.4 and film.arrivals.visible and film.arrivals.people.size()==film.arrivals.GROUPS.size(): snap("gate")
	if age>17.45 and age<18.39 and is_instance_valid(film.other):
		for block in film.other.heights.get_children():
			if not block.is_visible_in_tree() or block.global_basis.y.dot(Vector3.UP)>-.99: continue
			var centre=block.to_global(block.mesh.get_aabb().get_center())
			if film.camera.is_position_in_frustum(centre) and block.material_override.get_shader_parameter("lit_fraction")>.5:
				snap("sky")
				break
	if age>19.04 and age<19.8 and is_instance_valid(film.other):
		var answer=film.other
		if is_instance_valid(answer.receiver) and answer.receiver.handset.is_visible_in_tree() and not answer.heights.visible and film.camera.is_position_in_frustum(answer.receiver.handset.global_position):
			snap("windows")
	for cue in film.cues:
		if not cue.player.playing: continue
		if cue.file=="east_score.wav" and cue.player.bus==&"Music" and absf(cue.player.get_playback_position()-age)<.4:
			if age>film.Edit.TRACK and age<film.Edit.GATE: score_run=true
			if age>film.Edit.SKY and age<film.Edit.SKY+2.: score_sky=true
		if cue.file=="east_order.wav" and cue.player.bus==&"Voice" and film.caption.visible and "所有人" in film.caption.text: public_address=true
		if cue.file=="east_street.wav" and cue.player.bus==&"SFX" and age>film.Edit.SKY: street_mix=true

func aim(target: Node3D):
	await super.aim(target)
	if target==c.targets.five_pizza_table and job=="gather":
		original_look=Vector2(p.yaw,p.pitch); original_body=p.global_position
		snap("booth")
	if target==c.targets.five_pizza_counter: await capture_endpoint("last-order")

func hunger() -> float:
	return float(meal.Nutrition.state(c.model.data,p.peer_id).hunger)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	job=task_id
	var before=game.render_quality_ticket
	if task_id=="pack":
		if not check(meal.fittings.box.is_visible_in_tree(),"real box on serving counter before pickup"): return false
		stock=int(c.model.data.supplies.get("pizza",0))
	if task_id=="window" and "--skip-screening" in OS.get_cmdline_user_args():
		if not check(meal.cinema.active and c.solo_screening(),"offline counter screening is active"): return false
		await hold_skip()
		await step(12)
		if not check(c.public.five_day.event=="D3-04" and c.public.five_day.gate_remaining<0 and not c.failure,"hold completes only the broadcast, before the gate countdown"): return false
		if not check(not meal.cinema.active and p.camera.current and c.ui.visible and not game.pointer.screening,"hold restores the counter viewpoint and controls"): return false
		var calls=c.public.dialogue_log.filter(func(row): return row.get("cinema","")=="east" and row.speaker=="社区广播")
		return check(calls.size()==1 and int(c.model.data.supplies.pizza)==stock+1,"cut records one call and one pizza")
	if not await super.physical(task_id,move_to_station): return false
	match task_id:
		"gather":
			await step(41)
			check(not c.objective_hud.visible and not c.crosshair.visible and "举杯" in c.handbook.quickbar.text and not "背包" in c.handbook.quickbar.text,"only the cup and stand-up controls at the table; no reticle on the meal")
			if not check(meal.seated(p.peer_id) and p.avatar.locomotion=="seated" and not c.panel.visible,"one E begins the actual seat pose without choices"): return false
			var pin=c.handbook.quickbar.get_node_or_null("RaiseCup")
			check(pin and pin.is_visible_in_tree() and c.handbook.quickbar.get_meta("action_footer_cues",[]).size()==1,"one cue on the cup, not two prompts")
			check(meal.drinks.cups[0].has_node("Sun") and meal.drinks.cups[2].has_node("Moon"),"matching sun and moon cups")
			check(meal.drinks.cups.filter(func(cup): return cup.visible).size()==2 and not meal.drinks.unclaimed.visible and meal.food.filter(func(tray): return tray.visible).size()==1,"one diner, one empty setting, one shared pie")
			var extra_height=meal.drinks.unclaimed.global_position.y-meal.drinks.cups[0].global_position.y
			check(absf(extra_height)<.001,"the spare cup for even parties rests on the same table as the diner")
			if DisplayServer.get_name()!="headless":
				var contacts=meal.drinks.contacts
				check(contacts.multimesh.visible_instance_count==contacts.fixed+3,"one tray and two resting cups catch the light")
			start_hunger=hunger()
			var door=c.model.flag("pizza_entry_0_open")
			key(KEY_E); key(KEY_E,false); await step(5)
			check(c.model.flag("pizza_entry_0_open")==door and meal.seated(p.peer_id) and c.prompt.text.is_empty(),"seated E does not operate furniture or doors")
			if DisplayServer.get_name()!="headless": check(meal.cinema.next_file>0,"standing early interrupts a real read-ahead")
			key(KEY_SPACE); key(KEY_SPACE,false); await step(8)
			check(not meal.seated(p.peer_id) and not c.public.five_day.done.has("share") and hunger()<=start_hunger and not meal.fittings.box.visible,"standing early grants neither food nor leftovers")
			check(meal.cinema.upcoming.is_empty() and meal.cinema.ready.is_empty() and meal.cinema.pending.is_empty(),"early exit retains neither the crowd nor a pending read")
			check(not pin.visible and not c.model.data.five_day.world.pizza.has("souvenir"),"leaving early removes the cup action without a keepsake")
			check(p.global_position.distance_to(original_body)<.08 and Vector2(p.yaw,p.pitch).distance_to(original_look)<.02,"standing restores the aisle and original view")
			await aim(c.targets.five_pizza_table)
			key(KEY_E); key(KEY_E,false); await step(8)
			if not check(meal.seated(p.peer_id),"one E resumes interrupted meal"): return false
			if not decline:
				for i in 180:
					if float(c.public.five_day.world.pizza.elapsed)>2.: break
					await step(1)
				var torch=p.flashlight
				var in_hand=p.inventory.equipped
				key(KEY_F); key(KEY_F,false); await step(8)
				check(not meal.can_raise(p.peer_id) and p.flashlight==torch and not p.lamp.visible and p.inventory.equipped==in_hand and not "举杯" in c.handbook.quickbar.text,"F lifts a single drink and retires the cue")
		"share":
			var patrol=meal.w.camp.patrol
			check(patrol.get_child_count()==0,"no early traffic, sounds or collision at the kerb during the meal")
			if DisplayServer.get_name()!="headless":
				var roll=meal.cinema
				check(roll.next_file>0 and roll.next_file<=roll.TRACKS.size()+16 and not roll.active and not is_instance_valid(roll.arrivals),"only the first wave is read before pickup, without mounting actors")
				for index in 2:
					var path=patrol.Cars.path_for(patrol.Cars.DUTY[index])
					if path.is_empty(): path="res://assets/rides/patrol/"+["street","aid"][index]+".glb"
					check(path in roll.upcoming and ResourceLoader.has_cached(path),"response vehicle is available before dispatch: "+path)
			if c.map.get_meta("layout_revision","")==c.Layout.REVISION:
				dusk_pass=game.render_quality_ticket
				check(dusk_pass!=null and dusk_pass!=before,"the dusk change schedules a fresh sampler pass on the live street")
				var world=c.map.get_node("Atmosphere/WorldEnvironment")
				check(world.environment==c.environment and p.camera.environment==c.environment and c.neighborhood_environment.last_night==c.home_lighting.dial.night_now(c.public),"the street and the player see the story clock immediately")
			await step(12)
			check(c.Household.evening(c.public) and c.State.FiveDay.minute(c.public)==1138,"the cut to evening occurs when standing up, not during the crossing")
			snap("stood")
			print("TOAST palm=",grip," echo=",echo," ice=",taps)
			check(c.objective_hud.visible and c.crosshair.visible and "背包" in c.handbook.quickbar.text,"standing returns the normal HUD and aim point")
			var album=meal.fittings.Album
			var photo=album.NEXT_DOOR if decline else album.EMPTY
			check(meal.fittings.booth_print.get_meta("photo")==photo and meal.fittings.counter_print.get_meta("photo")==photo and c.public.five_day.world.pizza.get("souvenir")==photo,"the same photograph travels from the table to the till")
			if decline: check(not echo and taps.is_empty() and not shots.has("toast"),"no unprompted reply")
			else: check(grip<.012 and echo and taps.size()==2 and taps.has(0) and taps.has(2),"cup follows left grip; only the vacant opposite place answers")
			print("SUPPER_SKIN palm=",contact," lip=",lip," bites=",bites.keys())
			check(bites.size()==3 and contact<.004 and not occupied_door,"three progressively smaller slices meet the mouth on skinned hand without door prompt")
			check(absf(hunger()-minf(start_hunger+45.,100.))<1.4 and p.stamina>=p.stamina_limit()-1.,"exactly one hunger and stamina refill")
		"pack":
			position_at_counter=p.global_position
			var convoy=meal.w.camp.patrol
			check(convoy.get_child_count()==2 and is_instance_valid(convoy.street) and is_instance_valid(convoy.aid) and not is_instance_valid(convoy.watch),"just the two responding units enter on pickup")
			await step(62); snap("ring")
			await step(52); snap("answering")
			await step(67); snap("phone")
			await step(56)
			var s=c.model.data.five_day.world.pizza
			check(c.State.FiveDay.minute(c.public)==1139 and meal.fittings.rim.light_energy>0,"street already lit before turning around")
			check(int(c.model.data.supplies.pizza)==stock+1 and not meal.fittings.box.visible,"one box becomes one real inventory portion")
			var film=meal.cinema
			check(film.active and film.camera.current and game.ui_block and not c.ui.visible and not s.passed,"the film has the lens and controls at the counter")
			key(KEY_SPACE); key(KEY_SPACE,false)
			check(not film.skipped,"a tap cannot cut the call")
			key(KEY_E); key(KEY_E,false); await step(4)
			check(not c.panel.visible and not c.public.five_day.done.has("window") and c.public.five_day.gate_remaining<0,"another press cannot skip or start the timer")
			check(wrist_at_cradle and phone_taken,"shopkeeper lifts the receiver to his ear and ringing stops: "+str(meal.fittings.receiver.wrist_error))
			check(heard.size()==3,"service bell, cardboard and ringing phone play from the counter: "+str(heard.keys()))
		"window":
			if dusk_pass:
				var report=dusk_pass.report
				var batches=report.get("slices",[]).size()
				print("SUPPER_DUSK batches=",batches," peak_us=",report.get("callback_max_usec")," visited=",report.get("visited")," materials=",report.get("materials"))
				check(dusk_pass.done and report.get("status")=="completed" and batches>1 and report.materials>0 and report.retained_nodes==0 and report.retained_materials==0,"the whole street was sampled across frames and released before control returned")
			check(seen_runner and lineup.size()>=4 and shots.has("pavement") and shots.has("gate"),"distinct moving residents at the glass, tracking shot and the converging crowd")
			check(full_cast and not is_instance_valid(meal.cinema.arrivals),"run-only manual doubles mounted for the cut and released on handoff")
			check(meal.cinema.upcoming.is_empty() and meal.cinema.ready.is_empty() and meal.cinema.pending.is_empty(),"the handoff releases all temporary cast and audio references")
			if not meal.Space.active(c) and DisplayServer.get_name()!="headless":
				print("RUNNER_GRADE hits=",grade_hits," steps=",kerb_steps," peak_mm=",grade_peak*1000.," ",grade_worst)
				check(grade_hits.min()>=10 and grade_peak<=.006,"all three running shots follow the real street, ramps and gate")
			check(peak_extras.min()>=10 and sprints.size()>=2,"crowds fill all three angles; residents visibly sprint across the shop: "+str(peak_extras)+" / "+str(sprints.keys()))
			check(shots.has("sky") and shots.has("windows") and public_address and street_mix,"inverted housing with lit windows, live handset through the window, subtitled call and separate effects")
			check(score_run and score_sky,"non-looping Music score follows the street chase into the skyline cut")
			var archive=c.public.dialogue_log.filter(func(row): return row.get("cinema","")=="east" and row.speaker=="社区广播")
			check(archive.size()==1 and int(c.model.data.supplies.pizza)==stock+1,"one call in the log, no duplicate food")
			check(not meal.cinema.active and not is_instance_valid(meal.cinema.other) and p.camera.current and c.ui.visible and not game.pointer.screening and p.global_position.distance_to(position_at_counter)<.09,"give the lens back without moving to the window")
	return true

func route():
	meal=c.five_day.pizza
	RenderingServer.frame_post_draw.connect(watch)
	await super.route()
	RenderingServer.frame_post_draw.disconnect(watch)
	if DisplayServer.get_name()=="headless": return
	check(seated_contacts.has_all(["bite-0","bite-1","bite-2"]),"sampled all three skinned slice grips")
	if not decline: check(seated_contacts.has_all(["toast","answer"]),"sampled both sides of the toast")
	var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()
	var labels=["crust-side","question"]
	if not decline: labels.append("toast-side")
	for tag in labels:
		var shot=side_shots.get(tag)
		if check(shot!=null and not shot.is_empty(),"captured "+tag) and not output.is_empty():
			check(shot.save_webp(output+"-"+tag+"-detail.webp",true,.92)==OK,"write "+tag)
	side_shots.clear()

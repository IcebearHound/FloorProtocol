extends "res://dev/qa_inbreath_street.gd"
const Places=preload("res://dev/guest_cases.gd")

# Observe the existing rendered tour, with no added frames, second play or
# changes to game quality. Numbers include the entire frame (including the
# 60 Hz player cap), not GPU time or an isolated cost for the apparition.
const SCENERY=["Extension","Convoy","Exposure","Glass","Berth","Listener","Well","Bridge"]
var intervals=[]
var prior_us=0
var prior_draw=-1
var peak_draws=0
var peak_primitives=0
var first_palm=false
var peek: Image

func observe_draw():
	var drawn=Engine.get_frames_drawn()
	if prior_draw==drawn: return
	prior_draw=drawn
	var now=Time.get_ticks_usec()
	var stage=w.air.other.stage
	if prior_us>0 and is_instance_valid(stage) and stage.mounted and stage.is_visible_in_tree():
		intervals.append(now-prior_us)
		peak_draws=maxi(peak_draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		peak_primitives=maxi(peak_primitives,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	prior_us=now

func take(label: String):
	await super.take(label)
	# Readback and PNG encoding are synchronous QA work. Do not attribute
	# the resulting delay to the next visible frame.
	if visual and not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): prior_us=0

func report_draws():
	process_frame.disconnect(observe_draw)
	intervals.sort()
	var n=intervals.size()
	if n>0:
		print("PLUS_SCENERY ",episode," rendered=",n," median_ms=",intervals[n>>1]*.001,
			" p95_ms=",intervals[ceili(n*.95)-1]*.001," max_ms=",intervals[-1]*.001,
			" peak_draws=",peak_draws," peak_primitives=",peak_primitives," viewport=",root.size)
	else: print("PLUS_SCENERY ",episode," rendered=0")
	intervals.clear()
	prior_us=0
	prior_draw=-1
	peak_draws=0
	peak_primitives=0

func foley():
	const Heard=preload("res://scripts/nearby_sounds.gd")
	const Cues=preload("res://scripts/campaign/guest_foley.gd")
	var sound=game.sound
	var samples=Cues.paths()
	if not check(samples.size()==35,"the extra passenger has all 35 cues"): return
	for id in samples:
		var clip=sound.samples.get(id)
		check(clip is AudioStreamWAV and clip.mix_rate==32000 and clip.get_length()>.18 and not clip.stereo,"mono recording loaded: "+id)
	var old=game.noise_cues
	game.noise_cues=true
	var eye=p.camera.global_transform
	var right=eye.basis.x.slide(Vector3.UP).normalized()*3.6
	var front=Vector3.UP.cross(right)
	sound.effect("other_stub",-25)
	check(not is_instance_valid(sound.bearings) or sound.bearings.marks.is_empty(),"the personal ticket makes no spatial marker")
	for pair in [["other_patter",right],["other_inside",-right],["other_sheet",front],["other_extension",-front]]:
		sound.spatial(pair[0],eye.origin+pair[1],-24.)
	var ring=sound.bearings
	if check(is_instance_valid(ring),"the optional bearings hear a real set of footsteps"):
		check(ring.marks.map(func(it): return it.icon)==[Heard.TREAD,Heard.IMPACT,Heard.VOICE,Heard.BELL],"feet, impacts, whispers and calls use distinct bearings")
		check(ring.marks.map(func(it): return ring.sector(it.dir))==[0,4,6,2],"bearings follow the camera at playback")
	game.noise_cues=old

# Measure the actual printed sheet and the drawn key, independently of
# the HUD's projected obstacle. The invisible pickup collider is larger.
func carton_prompt(stage,tag: String) -> Rect2:
	const PickupChip=preload("res://scripts/field_prompt.gd")
	var strip=c.icon_hints
	var screen=strip.get_parent()
	var page=stage.chit.get_node("CarbonCopy")
	if not check(page.is_visible_in_tree() and strip.is_visible_in_tree() and strip.get_child_count()==1,"visible carbon copy and pickup control: "+tag): return Rect2()
	var chip=strip.get_child(0)
	var local=screen.get_global_transform_with_canvas().affine_inverse()
	var ink=local*chip.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,chip.size)
	var paper=Rect2()
	var mesh=page.get_aabb()
	for i in 8:
		var at=local*p.camera.unproject_position(page.to_global(mesh.get_endpoint(i)))
		paper=Rect2(at,Vector2.ZERO) if i==0 else paper.expand(at)
	var view=Rect2(Vector2.ZERO,screen.size)
	print("PLUS_BOX_READ ",tag," view=",screen.size," paper=",paper," key=",ink)
	var pickup=c.aim_key=="five_cargo" and chip is PickupChip and chip.binding=="E" and chip.text=="捡起包裹"
	check(pickup and ink.has_area() and view.encloses(ink),"the complete E pickup stays on screen: "+tag)
	check(paper.has_area() and view.encloses(paper) and not ink.intersects(paper.grow(6.)),"the whole second copy clears the pickup key: "+tag)
	var lanes=c.field_calm.lanes
	check(lanes.pickup.encloses(paper) and not lanes.occupied(screen,false,true).any(func(area): return ink.intersects(area)),"pickup clears the carton and other occupied lanes: "+tag)
	return ink

# The 80 mm palm section is below the moving finger bindings. Read it
# from the two displayed hands without changing the stage clock or pose.
func carton_lead():
	if first_palm: return
	var stage=w.air.other.stage
	if not is_instance_valid(stage) or not stage.mounted or stage.opened<.3 or stage.fingers.size()!=2: return
	var left=stage.fingers[0]
	var right=stage.fingers[1]
	if not left.is_visible_in_tree() or not right.is_visible_in_tree(): return
	var a=w.parcel.to_local(left.to_global(Vector3.UP*.08)).y
	var b=w.parcel.to_local(right.to_global(Vector3.UP*.08)).y
	if a<.155 or b>.142: return
	first_palm=true
	print("PLUS_BOX_LEAD opening=",stage.opened," palms_m=",Vector2(a,b))
	if not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): peek=root.get_texture().get_image()

func carton_edges(stage):
	var paper=w.parcel.get_node_or_null("AuntWaybill/Adhesive")
	if not check(is_instance_valid(paper) and stage.fingers.size()==2 and stage.tears.size()==2,"the two openings share the original labelled lid"): return
	var half=paper.mesh.size*.5
	for i in 2:
		var hole=stage.tears[i]
		var palm=stage.fingers[i]
		var space=paper.global_transform.affine_inverse()*hole.global_transform
		var gap=INF
		var data=hole.mesh.surface_get_arrays(0)
		for v in data[Mesh.ARRAY_VERTEX]:
			var q=space*v
			gap=minf(gap,maxf(absf(q.x)-half.x,absf(q.y)-half.y))
		var cuff=palm.flesh.get_shader_parameter("cuff")
		var low=w.parcel.to_local(palm.to_global(Vector3.UP*cuff)).y
		var high=w.parcel.to_local(palm.to_global(Vector3.UP*.08)).y
		print("PLUS_BOX_EDGE side=",i," adhesive_gap_mm=",gap*1000.," wrist_m=",low," palm_m=",high," triangles=",data[Mesh.ARRAY_INDEX].size()/3)
		check(hole.is_visible_in_tree() and hole.mesh.get_surface_count()==1 and gap>.0005,"one torn panel clear of the complete original adhesive: "+str(i))
		check(palm.is_visible_in_tree() and low<.13 and high>.16,"the wrist stays inside while the knuckles break the lid: "+str(i))

func carton():
	var box=w.parcel
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and w.carrying(c.public,p.peer_id) and p.inventory.equipped=="parcel","101 handoff"): return
	await step(49)
	await take("hand")
	p.pitch=-.78
	if visual: RenderingServer.frame_post_draw.connect(carton_lead)
	await step(139)
	if visual: RenderingServer.frame_post_draw.disconnect(carton_lead)
	await take("open")
	if visual: check(stage.fingers.size()==2 and stage.opened>.65 and not stage.chit.visible,"fingertips but no second waybill")
	check(not c.model.has_fact("five_box_guest") and box.visible and box.has_node("AuntWaybill"),"original label stays on the same parcel")
	if visual:
		check(first_palm,"one palm is through the lid while the second is still inside")
		carton_edges(stage)
		first_palm=false
	p.pitch=0.
	key(KEY_G)
	await step(14)
	if not check(not w.carrying(c.public,1) and stage.shared.carrier==0,"ordinary G releases the prop"): return
	await step(129)
	check(not c.model.has_fact("five_box_guest"),"looking level does not reveal an unseen page")
	p.pitch=-1.44
	await step(4)
	await step(49)
	print("PLUS_BOX held=",p.inventory.equipped," pitch=",p.pitch," aim=",c.aim()," seen=",stage.reading)
	await take("receipt")
	check(c.model.has_fact("five_box_guest") and c.aim()=="five_cargo","look down to read it, unobstructed host ray")
	if visual:
		check(stage.chit.visible and stage.chit.global_position.distance_to(box.global_position)<.28,"paper rises from the dropped prop")
		var before=carton_prompt(stage,"receipt")
		await step(43)
		await take("finger")
		var after=carton_prompt(stage,"finger")
		check(before.has_area() and before.position.distance_to(after.position)<=1.,"moving fingers do not move the pickup key")
	key(KEY_E)
	await step(54)
	check(box==w.parcel and w.carrying(c.public,1) and p.inventory.equipped=="parcel" and stage.shared.carrier==1,"E takes the one original back")
	if visual:
		p.pitch=-.74
		await step(6)
		await take("copy")
		check(stage.chit.visible,"the returned parcel carries the second copy")
		check(not c.field_calm.lanes.pickup.has_area(),"E releases the ground reading space with the original carton")
		await step(91)
		check(not stage.chit.visible,"withdraw extra paper")
	var f=c.model.data.five_day
	f.world.cargo.holder=0
	f.world.cargo.stored=true
	c.public=c.model.public_view()
	await step(7)
	check(not is_instance_valid(w.air.other.stage) and not w.air.snapshot().has("guest") and w.parcel==box and box.visible,"stored parcel is quiet, even before changing event")
	if peek!=null:
		check(peek.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("Carton-peek.png"))==OK,"save the leading hand on the normal camera")
		peek=null

func extension():
	var pivot=c.door_pivot("home_door")
	var stage=w.air.other.stage
	var at=stage.doorway(w)
	var aim_at=at.origin+Vector3.UP*.26
	await face(aim_at)
	await step(78)
	print("PLUS_ROOM ",p.global_position-c.ORIGIN," door=",at.origin-c.ORIGIN," rel=",at.affine_inverse()*p.global_position," assigned=",stage.shared," open=",c.model.flag("home_door_open")," yaw=",pivot.rotation.y," aim=",c.aim()," live=",stage.present_body(p)," look=",stage.look(p)," sight=",stage.sees(c,p,aim_at+at.basis.z*.14,5.95,.785))
	if not check(stage.shared.get("depth",-1)==0 and c.aim()=="home_door","straight sight through the lobby, handle still usable"): return
	await take("hall")
	for i in range(1,4):
		await face(p.camera.global_position+at.basis.x*3.)
		await step(30)
		check(stage.shared.depth==i-1,"nothing advances while unobserved")
		await face(aim_at)
		await step(41)
		await take("return"+str(i))
		check(stage.shared.depth==i,"returns one landing closer")
		if visual:
			var caller=stage.get_node_or_null("Caller")
			check(caller is MeshInstance3D and caller.mesh!=null and caller.material_override.get_shader_parameter("call")==stage.ink.get_shader_parameter("call"),"caller and hallway share the same landing")
	check(c.model.has_fact("five_extension"),"final approach leaves a record")
	key(KEY_E)
	await step(57)
	check(c.model.flag("home_door_open") and stage.shared.is_empty() and not stage.visible,"a real open cuts the line")
	await take("outside")
	if c.model.flag("home_door_open"): w.set_door("home_door",false)

func convoy():
	var stage=w.air.other.stage
	var passage=w.fuel.passage
	var f=c.model.data.five_day
	if not check(is_instance_valid(stage) and not f.world.fuel.has("road"),"back to the bay, no involuntary crossing"): return
	await face(w.fuel.inspection_point())
	await step(93)
	if not check(passage.inside(p.global_position) and f.world.fuel.road.wave<0.,"turn outside the counter, far enough to wait"): return
	await face(passage.centre+Vector3.UP*2.72)
	await take("alone")
	if visual:
		check(stage.visible_car and stage.traffic.size()==3 and not stage.traffic[1].roof.visible and stage.traffic[0].tires.size()==4,"one articulated taxi before the wave")
		var drops=stage.drizzle.multimesh
		check(drops.mesh is QuadMesh and drops.instance_count<=512 and stage.drizzle.is_visible_in_tree(),"one bounded field of upward rain")
	Input.action_press("forward")
	for i in 310:
		if f.world.fuel.road.wave>=0.: break
		await step()
	Input.action_release("forward")
	if not check(f.world.fuel.road.wave>=0.,"approach starts the wave"): return
	await step(73)
	await face(passage.centre+Vector3.UP*2.68)
	await step(9)
	check(c.model.has_fact("five_highway"),"look across the inverted road from its own surface")
	var offset=p.global_position-passage.centre
	if visual:
		check(stage.procession.revealed>0 and stage.procession.revealed<24 and stage.chorus.fields.size()==8,"first rings and directional chorus")
		for i in stage.traffic.size():
			var front=stage.eclipse.get_shader_parameter(stage.LIGHTS[i])
			var body=stage.traffic[i].roof
			check(front is Vector4 and Vector2(front.x,front.y).distance_to(Vector2(body.position.x,body.position.z))<.003,"puddle follows car "+str(i))
	await take("ring")
	for i in 720:
		if not f.world.fuel.has("road") or f.event_seconds-f.world.fuel.road.wave>=8.45: break
		await step()
	if not check(f.world.fuel.has("road") and f.event_seconds-f.world.fuel.road.wave>=8.45,"shared clock reaches the horizon before the wake cue"): return
	if visual: check(stage.procession.revealed==24,"the last ring reaches the horizon")
	await take("vast")
	await step(235)
	check(f.done.has("empty") and not is_instance_valid(stage) and not passage.inside(p.position),"the road vanishes when the manager calls")
	check((p.position-passage.bay-offset).length()<.32 and w.fuel.gate.collision_layer!=0,"same relative position, real gate still physical")

func exposure():
	await step(27)
	# Other independent street events (notably the garden advertising
	# shutter) can own the camera for a few seconds. Walk after release.
	for i in 235:
		if not p.advert.active: break
		await physics_frame
	var source=p.global_position
	var stage=w.air.other.stage
	await take("start")
	for i in 154:
		Input.action_press("forward")
		await physics_frame
	Input.action_release("forward")
	await step(9)
	print("PLUS_EXPOSURE ",source-c.ORIGIN," walked=",p.global_position-source," state=",stage.shared," ui=",game.ui_block," panel=",c.modal_key," hold=",p.restrained()," info=",[game.phase,p.is_physics_processing(),game.pointer.gameplay(),p.captured,p.grounded,p.stamina])
	if not check(not stage.shared.is_empty(),"real steps start the copy"): return
	check(stage.shared.walker==p.peer_id and not stage.shared.paired and stage.shared.pos.distance_to(p.global_position)>1.1,"a lone walker has a physical interval")
	var look_at=stage.shared.pos+Vector3.UP*1.16
	await face(look_at)
	await step(19)
	await take("behind")
	if visual:
		check(stage.frame.visible and stage.plate.appearance==p.avatar.appearance and not stage.dyes.is_empty(),"same wardrobe but not an extra player")
		check(not stage.plate.is_in_group("dialogue_actors"),"no phantom dialogue target")
		var prints=stage.marks.multimesh
		var grounded=0
		for i in prints.visible_instance_count:
			if prints.get_instance_custom_data(i).a>.5: grounded+=1
		check(grounded>0 and prints.instance_count==9 and prints.mesh is PlaneMesh,"the trail has floor contact and one nine-print batch")
	await step(39)
	await take("turn")
	await step(29)
	await take("fail")
	check(c.model.has_fact("five_exposure") and game.players.size()==1,"one human, one fact")
	await step(87)
	check(w.air.other.snapshot().is_empty(),"exposure retires")

func collar():
	var stage=w.air.other.stage
	await step(129)
	if not check(is_instance_valid(stage) and not stage.shared.is_empty(),"courier asks about linen at the door"): return
	await take("hands")
	check(stage.shared.id==1 and not w.air.guide(c).is_empty(),"personal cue")
	game.tap_to_crouch=false
	Input.action_press("crouch")
	await step(38)
	check(p.crouching and stage.tension==0.,"not a forced stun or a crouch toggle")
	p.pitch=-.78
	await step(54)
	check(stage.tension>.19 and stage.tension<.9,"bowing loosens fingers")
	await step(46)
	Input.action_release("crouch")
	if not check(stage.shared.fall>=0. and c.model.has_fact("five_hitcher"),"one resident can also part with the passenger"): return
	await step(36)
	await face(stage.shared.floor+Vector3.UP*.151)
	await step(26)
	await take("floor")
	check(not p.restrained() and p.health==p.max_health(),"no hidden hit")
	await step(164)
	check(w.air.other.snapshot().is_empty() and w.air.guide(c).is_empty(),"passenger withdrawn")

func witness():
	var peer=game.players.get(2)
	var stage=w.air.other.stage
	await step(137)
	if not check(is_instance_valid(peer) and is_instance_valid(stage) and stage.shared.get("id")==2,"stand-in was closer to the threshold"): return
	await face(stage.shoulder(peer))
	await step(8)
	await take("shoulder")
	if visual:
		check(stage.creature.is_visible_in_tree() and not stage.pads[0].is_visible_in_tree(),"a witness sees the parasite, not sleeves")
	p.toggle_flashlight()
	await step(36)
	await take("beam")
	print("PLUS_LIGHT owner=",stage.shared," from=",p.position-c.ORIGIN," to=",peer.position-c.ORIGIN," lamp=",[p.flashlight,p.effective_flashlight(),p.inventory.equipped,p.held_item.current,p.inventory.amount("flashlight",p),p.focus_blocked]," sees=",stage.sees(c,p,stage.shoulder(peer),8.6,.938))
	check(stage.shared.struggle>.29 and stage.shared.fall<0. and stage.shared.torch==1,"lamp is helping the other player")
	await step(40)
	if check(stage.shared.fall>=0.,"another person can pry it off"):
		await face(stage.shared.floor+Vector3.UP*.139)
		await step(65)
		await take("dropped")
	p.flashlight=false
	p.inventory.equipped="none"
	Places.release(c)
	await step(5)

func supper():
	var goal=w.station_target("pizza_table")
	await face(goal.global_position)
	if not check(c.aim()=="five_pizza_table","seated dinner still reachable"): return
	key(KEY_E)
	await step(30)
	var s=c.model.data.five_day.world.pizza
	if not check(s.active,"sitting together starts the meal"): return
	key(KEY_SPACE)
	await step(34)
	check(not s.active and not is_instance_valid(w.air.other.stage) and not c.model.has_fact("five_hungry_table"),"standing early leaves neither receipt nor occupant")
	await face(goal.global_position)
	key(KEY_E)
	await step(72)
	if not check(s.active,"can sit a second time"): return
	key(KEY_F)
	await step(64)
	check(not s.get("toasts",{}).is_empty(),"the ordinary F prompt raises the real glass")
	await take("reply")
	await step(119)
	await take("fissure")
	if visual:
		var stage=w.air.other.stage
		check(stage.rift.is_visible_in_tree() and stage.sight==0 and stage.rift.global_position.distance_to(w.pizza.food[0].global_position)<.025,"one split flush with the occupied tray")
	await step(246)
	print("PLUS_MEAL share=",c.model.data.five_day.done," cups=",s.get("souvenir")," covers=",s.get("covers"))
	check(s.eaten and not s.active and s.covers==1 and c.model.has_fact("five_hungry_table"),"one meal, one responding guest")
	await face(goal.global_position)
	await take("bill")
	check(c.aim()=="five_pizza_table","the extra till roll is not a target")

func render_sample():
	if not visual: w.air.other.present(w,1./60.)

func glass():
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage),"the glass belongs to the four-door job"): return
	var pane=w.night.pane
	var center=stage.pane(w).get_center()
	var latch=w.action_target("back_door")
	await face(center+Vector3.UP*.26)
	await step(110)
	render_sample()
	if not check(stage.mounted and stage.visible and c.model.has_fact("five_pane_guest"),"a warm handprint on the leaves being secured"): return
	await take("face")
	var first=stage.shared.mark
	game.tap_to_crouch=false
	Input.action_press("crouch")
	await step(51)
	await face(center)
	check(c.model.data.five_day.world.reinforcement.doors.back.locked and stage.shared.mark.y<first.y-.1,"the pressed face drops to head height")
	await step(91)
	await take("shut")
	Input.action_release("crouch")
	await step(33)
	await face(latch.global_position)
	print("PLUS_PANE ",p.position-c.ORIGIN," aimed=",c.aim()," info=",stage.shared," pose=",stage.face," image=",stage.pane(w).size)
	check(c.aim()=="garden_door_left","the original door still offers the photo over the skin")
	key(MOUSE_BUTTON_LEFT)
	await step(102)
	var state=c.model.data.five_day.world.reinforcement
	check(state.get("rear_photo_pending",false) and c.model.has_fact("five_rear_detail"),"ordinary 左键 is still usable, before the other two leaves")
	check(pane==w.night.pane and w.night.glass_body.collision_layer==1 and w.air.other.snapshot().is_empty(),"only the condensation evaporates")
	await take("clear")

func berth():
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage),"recovery reached the upstairs sweep"): return
	var f=c.model.data.five_day
	for i in 3:
		if i>0:
			c.rehouse_player(1,w.approach("five_clear_room_"+str(i)))
			f.done["sweep_"+str(i)]=true
			c.public=c.model.public_view()
		await step(18)
		if not check(stage.beds.size()==3 and not stage.shared.is_empty() and not stage.shared.rooms[i].is_empty(),"three real mattresses; one wet mark can call the next"): return
		var face_at=stage.beds[i].at-Vector3.UP*.99
		await face(face_at)
		await step(128)
		render_sample()
		await take("sleeper"+str(i))
		check(stage.rooms.has(i),"the local upper bed")
		print("PLUS_UP ",i," at=",p.global_position-c.ORIGIN," state=",stage.shared.rooms[i]," gaze=",stage.sees(c,p,face_at,4.7,.85))
		await step(176)
		render_sample()
		await take("phone"+str(i))
		if visual and stage.rooms.has(i):
			var room=stage.rooms[i]
			var drops=room.water.multimesh
			check(drops.mesh is QuadMesh and drops.instance_count<=72 and drops.instance_count>=3,"bounded counterflow at bed "+str(i))
			var jack=room.phone.handset.to_global(stage.Cast.JACK)
			check(jack.distance_to(room.phone.cable.to_global(Vector3.UP))<.002,"cord still attached after the receiver pivots "+str(i))
		check(stage.shared.rooms[i].heard>=0. and c.model.has_fact("five_upstairs"),"an unlit sighting wakes the receiver")
	f.done.repair=true
	c.public=c.model.public_view()
	await step(9)
	check(not is_instance_valid(w.air.other.stage) and is_instance_valid(w.station_target("bed")),"real bed retained")

func listener():
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and not stage.shared.is_empty(),"started the announcement in the laundry"): return
	var room=w.refuge_radio.washroom
	var radio=c.model.data.five_day.world.refuge_radio
	var initial=radio.started
	await face(room.to_global(Vector3(1.021,1.98,.14)))
	await step(114)
	check(stage.shared.strike<0. and not c.model.has_fact("five_earshot"),"simply looking or listening never simulates a step")
	Input.action_press("back")
	await step(11)
	Input.action_release("back")
	await step(14)
	check(stage.shared.strike>stage.shared.at and stage.shared.look==1,"a real footfall twists the horns around")
	await step(243)
	render_sample()
	await take("wall")
	print("PLUS_WIRE initial=",stage.shared," stopped=",stage.still)
	check(stage.horns.size()==18 and stage.horns[0].jaw.visible,"brass across all four tiled surfaces")
	if visual:
		var bells=stage.horns.filter(func(h): return h.jaw.visible).size()
		check(stage.cups.visible_instance_count==bells and stage.drums.visible_instance_count==bells and stage.springs.visible_instance_count==bells,"every live bell has its flex and diaphragm")
	await face(room.to_global(Vector3(2.071,1.968,.53)))
	await step(142)
	render_sample()
	await take("turn")
	print("PLUS_WALL local=",room.to_local(p.global_position)," step=",stage.shared," stopped=",stage.still)
	check(stage.shared.answer>=0. and c.model.has_fact("five_earshot"),"the array answers a motionless household")
	c.rehouse_player(1,w.approach("wired_speaker"))
	await step(8)
	await face(c.targets.five_wired_speaker.global_position)
	await take("device")
	check(initial==radio.started and c.aim()=="five_wired_speaker","programme and device remain the same")
	c.model.data.five_day.done.radio=true
	await step(97)
	check(w.air.other.snapshot().is_empty() and is_instance_valid(w.refuge_radio.speaker),"independent station silences only the phantom horns")

func slip(with_peer: bool):
	var stage=w.air.other.stage
	var target=c.targets.five_side_window
	await face(target.global_position)
	await step(122)
	if not check(is_instance_valid(stage) and not stage.shared.is_empty(),"the roller blind receives the wrong registration"): return
	render_sample()
	var s=stage.shared
	print("PLUS_FORM ",p.global_position-c.ORIGIN," eye=",target.global_position-c.ORIGIN," state=",s," aim=",c.aim())
	await take("eye")
	check(s.answer<0. and s.lower==1 and s.upper.size()==int(with_peer),"one first witness and only a live second reader")
	if with_peer:
		check(stage.role(2,s)=="upper" and stage.role(1,s)=="lower","two different parts of the form")
	game.tap_to_crouch=false
	Input.action_press("crouch")
	await step(34)
	await face(target.global_position)
	await step(72)
	await take("signature")
	check(c.model.has_fact("five_carbon") and s.answer>=0.,"kneel for the counterfoil")
	Input.action_release("crouch")
	await step(24)
	await face(target.global_position)
	await step(86)
	await take("one")
	check(stage.role(1,s)=="same" and c.aim()=="five_side_window","one ink mark, the original slit target")
	var f=c.model.data.five_day
	for i in range(1,47):
		f.world.group_visit.slit_progress=i/46.
		await step(1)
	f.world.group_visit.slit=true
	f.done.slit=true
	await step(9)
	check(not is_instance_valid(w.air.other.stage),"closing the real blind ends the registration")
	Places.release(c)

func oilskin(with_peer: bool):
	var stage=w.air.other.stage
	await step(119)
	if not check(is_instance_valid(stage) and not stage.shared.is_empty(),"the rescue line finds a clear floor"): return
	var s=stage.shared
	print("PLUS_COAT p=",p.global_position-c.ORIGIN," midpoint=",s.point-c.ORIGIN," id=",s.b," members=",game.players.size())
	await face(s.point+Vector3.UP*1.21)
	await step(24)
	render_sample()
	await take("coat")
	if not check((s.b!=0)==with_peer and s.tied<0.,"one endpoint per real person"): return
	var dest=game.players[2].global_position if with_peer else s.point
	await face(dest+Vector3.UP*1.17)
	Input.action_press("forward")
	for i in 108:
		await physics_frame
		if p.global_position.distance_to(dest)<(1.47 if with_peer else 1.14): break
	Input.action_release("forward")
	await step(51)
	print("PLUS_COAT return=",p.global_position-c.ORIGIN," gap=",p.global_position.distance_to(dest)," position=",stage.shared)
	check(c.model.has_fact("five_coat") and s.tied>=0.,"walk together rather than looking away")
	await step(55)
	await face(s.point+Vector3.UP*.24)
	await take("boots")
	await step(161)
	check(stage.shared.is_empty() and not p.restrained() and not p.downed,"an empty rescue line cannot prevent gathering")
	Places.release(c)

func spider():
	var stage=w.air.other.stage
	var unit=w.preparation.robot
	var bot=c.spiderbot.actor
	var pack=unit.item
	var amount=c.model.data.supplies.battery
	var at=c.ORIGIN+unit.FETCH+Vector3.UP*.18
	if not check(is_instance_valid(stage) and stage.shared.mode==0 and pack.visible,"reserve pack still on floor"): return
	game.tap_to_crouch=false
	Input.action_press("crouch")
	await step(58)
	await face(at)
	await step(51)
	render_sample()
	await take("legs")
	print("PLUS_CELL lamp=",p.effective_flashlight()," body=",p.global_position-c.ORIGIN," battery=",unit.FETCH," bot=",bot.position," guide=",w.air.guide(c))
	check(stage.ribs.size()==8 and not stage.shared.lit and stage.answer>.94 and stage.shared.shed<0.,"the casing twitches, matching receipt absent")
	p.toggle_flashlight()
	await step(56)
	await take("torch")
	check(stage.shared.lit and stage.lit_for>=.54 and pack.visible,"beam hits the physical casing")
	p.toggle_flashlight()
	await step(27)
	await take("dark")
	check(stage.shared.shed>=0. and c.model.has_fact("five_hatch"),"the light goes out before contact")
	Input.action_release("crouch")
	await step(27)
	c.handbook.phone.lock.load_profile()
	c.handbook.phone.lock.configured=true
	c.handbook.phone.lock.unlocked=true
	c.spiderbot.transact(1,"connect","")
	await step(20)
	await take("drone")
	if not check(c.spiderbot.controls(1) and unit.can_lift(c.model.data.five_day.world.preparation,bot),"live camera is close enough for collection"): return
	c.spiderbot.transact(1,"inspect","")
	await step(16)
	check(pack.get_parent()==bot and stage.shared.mode==1,"only the physical battery leaves with the robot")
	c.spiderbot.transact(1,"inspect","")
	for i in 620:
		await physics_frame
		if stage.shared.mode==2: break
	c.close_panel()
	await step(13)
	await face(c.ORIGIN+unit.DOCK)
	await step(32)
	await take("second")
	print("PLUS_MOULT ",stage.shared," bot=",bot.position," real=",c.model.data.supplies.battery," before=",amount)
	check(stage.shared.mode==2 and not pack.visible and c.model.data.supplies.battery==amount+1,"the second arrival cannot add a battery")
	await step(542)
	check(stage.shared.is_empty() and c.model.data.supplies.battery==amount+1,"the moult cannot take the charge back")

func well():
	var stage=w.air.other.stage
	var r=w.underground.repair
	var f=c.model.data.five_day
	var wheel=c.targets.five_well_crank.global_position
	var at=c.ORIGIN+r.BENCH
	if not check(is_instance_valid(stage) and r.operator(1) and not stage.shared.is_empty(),"the real cage has one operator at the workbench"): return
	await step(119)
	render_sample()
	await take("quiet")
	check(stage.folds.size()==12 and not r.paper.visible and stage.shared.catch<0.,"the first person alone below")
	await face(wheel)
	print("PLUS_WELL p=",p.global_position-at," dial=",stage.INDEX," aim=",c.aim()," gate=",w.underground.state().gates.metro)
	var partial=0.
	for i in 87:
		w.transact(1,"five_hold","D5-03/crank","well_crank")
		await physics_frame
		partial=maxf(partial,r.state().turn)
	await take("turn")
	w.transact(1,"five_hold_stop","D5-03/crank","")
	await step(61)
	render_sample()
	print("PLUS_CRANK released=",partial," -> ",r.state().turn," hold=",f.holds.get("crank"))
	check(partial>.33 and absf(r.state().turn-partial)<.057 and not r.state().latched,"releasing the handwheel keeps the partial wind without latching")
	for i in 217:
		w.transact(1,"five_hold","D5-03/crank","well_crank")
		await physics_frame
		if f.done.has("crank"): break
	await step(29)
	render_sample()
	if not check(f.done.has("crank") and stage.shared.catch>=0. and w.underground.state().metro_latched and r.paper.visible,"three-second physical hold and real impression"): return
	await face(at+stage.INDEX)
	await step(65)
	await take("two")
	if visual: check(stage.ribs.visible_instance_count==12 and stage.pillars.visible_instance_count==12,"full travel raises all six socketed pairs")
	check(stage.shared.read>=0. and c.model.has_fact("five_load"),"the dial contradicts the cabin")
	await step(119)
	await take("single")
	await face(c.targets.five_well_rubbing.global_position)
	w.transact(1,"five_act","D5-03/rubbing","well_rubbing")
	await step(20)
	check(f.done.has("rubbing") and f.items.get("plate_rubbing",false) and c.model.has_fact("five_plate") and w.air.other.snapshot().is_empty(),"only a single authentic print can be taken")

func bridge():
	var stage=w.air.other.stage
	var e=w.evacuation
	var at=c.ORIGIN+e.bridge
	var route=e.route.state()
	var shell=e.route.case
	var rails=e.route.rail_surfaces.size()
	Input.action_press("forward")
	await step(73)
	await take("ride")
	print("PLUS_TRAM p=",p.global_position-at," live=",stage.shared," pose=",p.velocity," grip=",p.inventory.equipped)
	Input.action_release("forward")
	if not check(stage.shared.get("stop",-1.)<0. and stage.on_boards(p,at),"footfalls keep both trains moving"): return
	await step(69)
	if not check(stage.shared.stop>=0. and stage.shared.side==0,"the center comes to rest at the stopped person"): return
	var hit=at+Vector3(stage.shared.center,1.34,1.134)
	await face(hit)
	await step(47)
	await take("halt")
	await step(118)
	render_sample()
	await take("train")
	check(c.model.has_fact("five_tram") and stage.shared.side==1 and stage.wrists.filter(func(x): return x.visible).size()==4,"only the door being watched opens")
	if visual:
		var rows=stage.find_children("Passengers*","MultiMeshInstance3D",true,false)
		check(rows.size()==6 and rows.all(func(batch): return batch.multimesh.mesh!=null and batch.multimesh.instance_count==7),"three faces in each car, one front rank each side")
		for pair in stage.faces:
			check(pair[0].get_shader_parameter("carriage")==pair[1].get_shader_parameter("carriage"),"passengers remain behind the moving leaves")
		var gleam=e.route.water_surface.get_shader_parameter("passing")
		check(gleam is Vector4 and gleam.w>.9 and stage.leaves[2].position.distance_to(stage.leaves[3].position)>.9,"open leaves agree with the reflection on the chosen side")
	await face(hit-Vector3.BACK*2.268)
	await take("parallel")
	check(stage.shared.side==1 and not route.cargo.crossed and not e.route.guard().is_empty(),"a false platform never assists a crossing")
	await step(381)
	check(stage.shared.is_empty() and e.route.case==shell and e.route.rail_surfaces.size()==rails,"original support, toolbox and step sensors remain")
	if visual: check(e.route.water_surface.get_shader_parameter("passing")==Vector4.ZERO,"the moving reflection leaves the real canal")

func freight():
	var stage=w.air.other.stage
	var e=w.evacuation
	var s=e.state()
	var item=e.route.case
	var carrier=c.member_tokens[1]
	var refuse=not "--carry-through" in OS.get_cmdline_user_args()
	if not check(is_instance_valid(stage) and not stage.shared.is_empty() and not e.aboard(p),"an unclaimed parcel at the actual threshold before auto-boarding"): return
	var address=c.ORIGIN+stage.address(e)
	await face(address+Vector3.UP*1.07)
	await step(49)
	await take("carton")
	await step(107)
	render_sample()
	await take("waybill")
	print("PLUS_FREIGHT ",p.global_position-c.ORIGIN," threshold=",address-c.ORIGIN," active=",stage.shared," cargo=",s.route.cargo.mode," gear=",p.inventory.equipped)
	check(stage.shared.seen>=0. and stage.shared.tag<0. and s.route.cargo.mode=="held","the living label is not a second physical case")
	var center=p.yaw
	p.yaw=center-.33
	await step(17)
	p.yaw=center
	await step(12)
	check(stage.shared.tag<0. and s.route.cargo.holder==carrier,"looking aside does not accept or refuse")
	if refuse:
		p.yaw=center+.33
		await step(18)
		p.yaw=center
		await step(42)
		await take("eye")
		check(stage.shared.tag>=0. and c.model.has_fact("five_returned") and s.route.cargo.mode=="held","a shake of the head refuses without relinquishing the real case")
		await step(117)
		await take("return")
	await face(c.ORIGIN+Vector3(e.entry.x,e.entry.y+1.47,e.interior.position.z))
	Input.action_press("forward")
	for i in 156:
		if e.aboard(p): break
		await step()
	Input.action_release("forward")
	for i in 80:
		if s.boarded: break
		await step()
	await step(28)
	print("PLUS_DEPARTURE ",s.boarded," secs=",s.ride_seconds," ground=",s.route.cargo.mode," aim=",c.aim()," note=",c.notice.text)
	if not check(s.boarded and s.manifest.size()==1 and s.manifest.has(carrier) and s.route.cargo.mode=="packed" and e.route.case==item,"the real manifest stays at one and the real case travels"): return
	if not check(not is_instance_valid(w.air.other.stage),"no parcel suit at medical handover"): return
	# Seek between the scripted medical scene and the end of the
	# in-aisle observation. Restore the actual moving seat, not a proxy.
	s.ride_seconds=28.8
	e.restore_passenger(1)
	await step(39)
	check(not is_instance_valid(w.air.other.stage),"no overlap with the person in the aisle")
	await step(171)
	render_sample()
	print("PLUS_TICKET ",s.ride_seconds," view=",w.air.other.snapshot())
	await take("stamp")
	if not check(is_instance_valid(w.air.other.stage) and w.air.other.stage.shared.get("refused")==refuse,"paper comes back alone at the end of the ride"): return
	var receipt=w.air.other.stage
	check(receipt.stamp.visible==refuse and s.seats.size()==1 and s.manifest.size()==1 and s.route.cargo.stowed and c.model.has_fact("five_returned")==refuse,"the carbon copy carries the real choice; no synthetic seat")
	check(receipt.passenger.text==("随行壹人" if refuse else "共  2  人"),"only the unrefused tag increments the printed head count")

func plan(outside: bool):
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and p.inventory.amount("blueprint",p)>0,"original drawing on file"): return
	var person=2 if outside else 1
	var actor=c.game.players[person]
	var u=w.underground
	if not outside:
		if not check(p.inventory.equipped=="blueprint" and stage.shared.is_empty(),"the folded survey is quiet until read"): return
		c.campaign_inventory.use("blueprint")
		await step(32)
		if not check(c.modal_key=="five_archive" and stage.shared.is_empty(),"no house on a glance"): return
		await step(95)
		if not check(stage.shared.get("open",0.)<0. and u.read_seconds()>=1.25,"the actual drawing owns the reading time"): return
		c.close_panel()
	await step(105)
	var target=stage.page(actor)+Vector3.UP*.107
	await face(target)
	await step(19)
	render_sample()
	print("PLUS_FOLD ",actor.global_position-c.ORIGIN," at=",target-c.ORIGIN," gate=",stage.shared," angle=",p.pitch," active=",u.focus_sessions.keys())
	if not check(stage.shared.get("holder")==person and stage.shared.open>=0. and stage.visible,"a paper room where the diagram was folded"): return
	await take("room")
	check(not c.model.has_fact("five_scale_room") and not u.knows_route(),"seeing a miniature cannot mark the route")
	var at=p.global_position
	Input.action_press("back")
	for i in 72:
		await step()
		if stage.shared.get("escape",-1.)>=0.: break
	Input.action_release("back")
	print("PLUS_KNOCK walked=",p.global_position-at," view=",stage.shared)
	if not check(stage.shared.get("passer")==1 and stage.shared.escape>=0. and c.model.has_fact("five_scale_room"),"take a backward step while looking at the model"): return
	await step(57)
	render_sample()
	await take("crossing")
	var figure=stage.miniature
	check(figure.lives[1].body.visible and figure.latch.rotation.y<-1.2,"someone comes out of the back of the room")
	await step(38)
	render_sample()
	await take("tenant")
	var gap=figure.lives[1 if outside else 0].head.global_position.distance_to(p.camera.global_position)
	check(gap>.23 and gap<.31 and not p.restrained() and p.health==100,"the model breaks scale and stops short of the observer's face")
	await step(144)
	await take("shut")
	check(stage.shared.is_empty() and not c.model.data.five_day.done.has("route") and p.inventory.amount("blueprint",p)==1,"close the paper theatre, keep one original plan")

func run():
	root.unfocusable=true
	visual=DisplayServer.get_name()!="headless"
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	root.add_child(game)
	await step(2)
	game.pointer=Pointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	game.campaign_loading.select_save_path("user://extra-street.json")
	await game.campaign_loading.begin(false)
	while game.campaign_loading.busy: await process_frame
	c=game.campaign
	p=game.local_player
	w=c.five_day
	if check(c.active and is_instance_valid(p) and game.phase=="playing","campaign boot"):
		if visual and "--extra-tour" in OS.get_cmdline_user_args():
			await step(15)
			foley()
			await step(234)
		var route=Places.STOPS.keys() if episode=="Laundry" else episode.split(",")
		for at in route:
			episode=at
			Places.place(c,episode)
			var observe=visual and episode in SCENERY
			if observe: process_frame.connect(observe_draw)
			await step(14)
			match episode:
				"Carton": await carton()
				"Extension": await extension()
				"Convoy": await convoy()
				"Exposure": await exposure()
				"Collar": await collar()
				"Witness": await witness()
				"Supper": await supper()
				"Glass": await glass()
				"Berth": await berth()
				"Listener": await listener()
				"Slip","Sign": await slip(episode=="Sign")
				"Oilskin","Team": await oilskin(episode=="Team")
				"Spider": await spider()
				"Well": await well()
				"Bridge": await bridge()
				"Freight": await freight()
				"Plan","Visitor": await plan(episode=="Visitor")
				_: check(false,"unknown episode")
			if observe: report_draws()
			print("PLUS_STREET ",episode," checks=",checks," failures=",failed)
	Places.release(c)
	game.return_menu()
	game.queue_free()
	await process_frame
	await process_frame
	print("PLUS_OK" if failed.is_empty() else "PLUS_FAILED")
	quit(0 if failed.is_empty() else 1)

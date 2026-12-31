extends "res://dev/qa_hallway_hud.gd"
## Rendered, isolated D1. No seed save, grants, charges or live player profile.
## --script res://dev/qa_clinic_windows.gd -- --development --five-day-dev
## Optional --clinic-windows-only keeps all five counters and both closing shifts.
const Desk=preload("res://scripts/campaign/clinic_windows.gd")
const Life=preload("res://scripts/campaign/neighborhood_life.gd")
const WINDOWS=[Desk.FRONT,Desk.FEE,Desk.RX,Desk.DRAW,Desk.LAB]
var shots=[]
var staff=[]
var samples={}
var windows_only="--clinic-windows-only" in OS.get_cmdline_user_args()

# Decode the real hand skin only in this rendered drill. Never add a
# modifier to the actor or substitute the equipment solver's fallback box.
func hand_reader(work,sides: Array,root_joint: String="_hand"):
	var reader=preload("res://scripts/actor_equipment.gd").new()
	reader.actor=work.actor
	reader.rig=work.rig
	for side in sides: reader.chains[side]={"hand":work.bones[side+root_joint]}
	reader.cache_palms()
	for side in sides:
		check(not reader.palms[side].skin.is_empty(),"skinned palm "+str(work.station.name)+" "+side)
	return reader

func contact_points(work,reader,side: String) -> Dictionary:
	var wrist: Vector3=work.desk.affine_inverse()*work.pose(work.bones[side+"_hand"]).origin
	var pad=Vector3.INF
	var heel=Vector3.INF
	for point in reader.palm_points(side,work.desk.basis):
		var v: Vector3=wrist+point
		if point.z>.13 and v.y<pad.y: pad=v
		if point.z<.055 and v.y<heel.y: heel=v
	return {"pad":pad,"heel":heel}

# The tailor marks each real hand in UV2 even on rigs with no thumb
# joint (dev/cast/hand.py). Check both paper faces and the skin edges
# between points, not just wrist spacing or the outside silhouette.
func check_pinch(work,row: Dictionary,label: String):
	var reader=hand_reader(work,["left","right"])
	var half: Vector2=work.slip.mesh.size*.5
	for side in ["left","right"]:
		var wrist=work.slip.to_local(work.pose(work.bones[side+"_hand"]).origin)
		var points=reader.palm_points(side,work.slip.global_basis)
		var palm=reader.palms[side]
		var thumb=INF
		var fingers=INF
		var bands=0
		var inset=0.
		for part in palm.panels:
			var mesh=part[0]
			if not mesh is ArrayMesh or mesh.surface_get_name(part[1])!="garment": continue
			var uv=mesh.surface_get_arrays(part[1])[Mesh.ARRAY_TEX_UV2]
			for v in part[2]:
				var mark: Vector2=uv[v]
				var pt: Vector3=wrist+points[part[2][v]]
				if absf(pt.x)>=half.x or absf(pt.y)>=half.y: continue
				if mark.x>49. and mark.y> -143. and mark.y<0.:
					thumb=minf(thumb,-pt.z)
					inset=maxf(inset,half.x-absf(pt.x))
				elif mark.y< -155.:
					bands|=1 if mark.x< -16. else 2 if mark.x<5. else 4 if mark.x<22. else 8
					fingers=minf(fingers,pt.z)
		var cut=0.
		for link in preload("res://scripts/campaign/ward_push.gd").edges(palm):
			var a: Vector3=wrist+points[link.x]
			var b: Vector3=wrist+points[link.y]
			if (a.z<0.)==(b.z<0.): continue
			var hit=a.lerp(b,a.z/(a.z-b.z))
			cut=maxf(cut,minf(half.x-absf(hit.x),half.y-absf(hit.y)))
		row[side+"_grip"]={"thumb":thumb,"fingers":fingers,"inset":inset,"cut":cut,"bands":bands}
		check(inset>.003 and thumb>=-.001 and thumb<.006,"thumb on reader side "+side+" "+label)
		check(bands==15 and fingers>=-.001 and fingers<.004 and cut<.001,"four fingers outside copy "+side+" "+label)
	reader.free()

func check_cuffs(work,row: Dictionary,label: String):
	# Include cloth weighted to the forearm, not just the hand patch.
	# The counter begins 332 mm forward of both 205 seats.
	var reader=hand_reader(work,["left","right"],"_forearm")
	for side in ["left","right"]:
		var elbow=work.desk.affine_inverse()*work.pose(work.bones[side+"_forearm"]).origin
		var margin=INF
		for v in reader.palm_points(side,work.desk.basis):
			var pt: Vector3=elbow+v
			margin=minf(margin,maxf(.332-pt.z,pt.y+.0005))
		row[side+"_desk_clearance"]=margin
		check(is_finite(margin) and margin>-.002,"205 sleeve and hand clear desk "+side+" "+label)
	reader.free()

# Measure each dressed thigh where it bears on the imported cushion.
# Comparing the actor origin to the chair misses a pad through the coat.
func check_seat(work,row: Dictionary,key: String):
	var lab=key in [Desk.DRAW,Desk.LAB]
	var part=c.map.get_node(Life.LABS+"/Samples" if lab else Life.LOBBY+"/Reception")
	var faces: PackedVector3Array=part.mesh.get_faces()
	var seat=part.to_local(work.actor.global_position)
	var reader=hand_reader(work,["left","right"],"_thigh")
	for side in ["left","right"]:
		var thigh=part.to_local(reader.world_pose(work.bones[side+"_thigh"]).origin)
		var low=Vector3.INF
		for v in reader.palm_points(side,part.global_basis):
			var pt: Vector3=thigh+v
			if absf(pt.x-seat.x)>.2 or pt.z<seat.z-.095 or pt.z>seat.z+(.14 if lab else .18): continue
			if pt.y<low.y: low=pt
		if not check(low.is_finite(),"seated garment "+key+" "+side): continue
		var top=-INF
		var at=Vector3(low.x,.95,low.z)
		for k in range(0,faces.size(),3):
			var hit=Geometry3D.ray_intersects_triangle(at,Vector3.DOWN,faces[k],faces[k+1],faces[k+2])
			if hit!=null: top=maxf(top,hit.y)
		var gap=low.y-top
		row[side+"_seat"]={"garment":low,"surface":top,"gap":gap}
		check(gap>=-.002 and gap<.012,"supported above chair "+key+" "+side)
	reader.free()

# A point inside the keyboard footprint can still fall between keys.
# Ray against the printed triangles from the imported batch, not a box
# at the intended target. Tile 4 is the key legends, 5 the draw register.
func printed_gap(work,pad: Vector3,path: String,tile: int) -> float:
	if not pad.is_finite(): return INF
	var part=c.map.get_node(path)
	var local: Transform3D=work.desk.affine_inverse()*part.global_transform
	var streams=part.mesh.surface_get_arrays(0)
	var points=streams[Mesh.ARRAY_VERTEX]
	var uv=streams[Mesh.ARRAY_TEX_UV]
	var index=streams[Mesh.ARRAY_INDEX]
	var indexed=index!=null and not index.is_empty()
	for i in range(0,index.size() if indexed else points.size(),3):
		var a=index[i] if indexed else i
		if floori(uv[a].x)!=tile: continue
		var b=index[i+1] if indexed else i+1
		var d=index[i+2] if indexed else i+2
		var hit=Geometry3D.ray_intersects_triangle(pad+Vector3.UP*.2,Vector3.DOWN,local*points[a],local*points[b],local*points[d])
		if hit!=null: return pad.y-hit.y
	return INF

func key_contacts(lens: Camera3D,room: Node3D):
	var avatar=c.actions.DialogueActor.for_station(c,Desk.FEE,false)
	var work=avatar.get_node_or_null("ClinicDeskWork") if is_instance_valid(avatar) else null
	if not check(is_instance_valid(work),"02 keyboard actor"): return
	lens.fov=24.
	lens.look_at(room.to_global(Vector3(-6.404,1.14,5.373)))
	var pending=["left","right"]
	var reader=hand_reader(work,pending)
	var deadline=Time.get_ticks_msec()+9000
	var start=work.work_time
	# Sample the plateau of each stroke even if the hand misses. Save
	# that drawn frame; waiting another can show the release instead.
	while not pending.is_empty() and work.work_time-start<6.5 and Time.get_ticks_msec()<deadline:
		await RenderingServer.frame_post_draw
		var cycle=work.key_cycle()
		if cycle<=0. or cycle>=4.: continue
		for side in pending.duplicate():
			var phase=fposmod(cycle+(.25 if side=="left" else .75),1.)
			if phase<.128 or phase>.38: continue
			var contact=contact_points(work,reader,side)
			var row=observe(Desk.FEE,"key_"+side)
			row.merge(contact)
			row.gap=printed_gap(work,contact.pad,Life.LOBBY+"/Reception",4)
			var heel: Vector3=contact.heel
			check(absf(row.gap)<.0035,"02 pad on individual key "+side)
			check(absf(heel.x-.036)<.165 and absf(heel.z-.24)<.047 and absf(heel.y-.0575)<.005,"02 wrist supported "+side)
			save_shot("02-contact-"+side)
			pending.erase(side)
	reader.free()
	check(pending.is_empty(),"02 both keystrokes recorded; missing "+str(pending))

# Read the actual mixer result in desk metres, not the requested targets.
func observe(key: String,label: String) -> Dictionary:
	var avatar=c.actions.DialogueActor.for_station(c,key,false)
	var work=avatar.get_node_or_null("ClinicDeskWork") if is_instance_valid(avatar) else null
	if not check(is_instance_valid(work) and work.last_clock>=0.,"work pose present "+key+" "+label): return {}
	var local: Transform3D=work.desk.affine_inverse()
	var head: Transform3D=local*work.pose(work.bones.head)
	var row={"time":work.work_time,"attention":work.attention,"speaking":avatar.dialogue_active,
		"head":head.basis.orthonormalized().get_rotation_quaternion(),
		"left":local*work.pose(work.bones.left_hand).origin,"right":local*work.pose(work.bones.right_hand).origin}
	if label=="seat": check_seat(work,row,key)
	if key==Desk.FEE:
		# Keep the original distal-joint range in addition to pad contact.
		for index in work.rig.get_bone_count():
			if str(work.rig.get_bone_name(index)).to_lower().ends_with("lefthandindex3"):
				row.index=local*work.pose(index).origin
				break
	if key==Desk.DRAW and label in ["a","mid","b","register"]:
		var reader=hand_reader(work,["left","right"])
		row.merge(contact_points(work,reader,"right"))
		row.left_pad=contact_points(work,reader,"left").pad
		row.left_gap=row.left_pad.y+.0005
		reader.free()
		row.gap=printed_gap(work,row.pad,Life.LABS+"/Samples",5)
		check(absf(row.gap)<.004,"04 right fingertip on printed register "+label)
		check(row.left_pad.z>.332 and row.left_pad.z<.61 and absf(row.left_gap)<.004,"04 left hand on laminate "+label)
	if key in [Desk.DRAW,Desk.LAB] and label in ["register","result","talk","cuffs"]:
		check_cuffs(work,row,label)
	if key in [Desk.RX,Desk.LAB] and check(is_instance_valid(work.slip) and work.slip.is_visible_in_tree(),"working sheet "+key+" "+label):
		var half: Vector2=work.slip.mesh.size*.5
		var eye=c.actions.DialogueActor.eye(avatar)
		var top=-INF
		for sign_x in [-1.,1.]:
			var corner=work.slip.to_global(Vector3(half.x*sign_x,half.y,0.))
			top=maxf(top,corner.y)
		row.sheet_top=top-work.desk.origin.y
		row.eye_clearance=eye.y-top
		if label in ["form","result","inside","talk"]:
			check(work.slip.to_local(eye).z<0.,"ink towards reader "+key+" "+label)
			check_pinch(work,row,key+" "+label)
		if key==Desk.RX: check(row.eye_clearance>.065,"03 both corners below eyes "+label)
		if key==Desk.LAB:
			var page: Transform3D=local*work.slip.global_transform
			var left: Vector3=page.affine_inverse()*row.left
			var right: Vector3=page.affine_inverse()*row.right
			check(left.x>half.x and right.x< -half.x and maxf(absf(left.z),absf(right.z))<.06,"05 hands flank report "+label)
	if not samples.has(key): samples[key]={}
	samples[key][label]=row
	return row

func check_pair(keys: Array):
	var travel=0.
	for key in keys:
		var after=observe(key,"b")
		if after.is_empty() or not samples[key].has("a"): continue
		var before=samples[key].a
		check(after.time>before.time and not after.speaking,"working between exposures "+key)
		if key==Desk.FEE:
			var finger: Vector3=after.get("index",Vector3.INF)
			check(finger.x>-.104 and finger.x<.226 and finger.z>.32 and finger.z<.47 and finger.y>.03 and finger.y<.114,"02 left index clears the key bed")
		for side in ["left","right"]:
			var wrist: Vector3=after[side]
			check(wrist.y>-.025 and wrist.y<.32 and wrist.z>.09 and wrist.z<.55,"wrist above station "+key+" "+side)
			travel=maxf(travel,wrist.distance_to(before[side]))
			if samples[key].has("mid"): travel=maxf(travel,wrist.distance_to(samples[key].mid[side]))
	check(travel>.006,"hands move at work "+keys[0])

func capture(label: String):
	await RenderingServer.frame_post_draw
	save_shot(label)

func save_shot(label: String):
	var frame=root.get_texture().get_image()
	var saved=frame and not frame.is_empty() and frame.save_webp(dir.path_join(label+".webp"),false,.94)==OK
	if check(saved,"capture "+label): shots.append(label)

# Use a survey camera for the wide views only. Player approach, choices
# and the shop below are all captured through the actual gameplay cameras.
func vista(label: String,path: String,eye: Vector3,look: Vector3,fov: float=62.,pair: Array=[]):
	var room=c.map.get_node(path)
	var lens=Camera3D.new()
	lens.cull_mask=p.camera.cull_mask
	lens.environment=c.environment
	lens.fov=fov
	lens.near=.04
	var shown=[c.ui.visible,game.hud.visible,p.avatar.visible]
	c.ui.hide(); game.hud.hide(); p.avatar.hide()
	room.add_child(lens)
	lens.global_position=room.to_global(eye)
	lens.look_at(room.to_global(look))
	lens.current=true
	for i in 6: await process_frame
	await capture(label)
	if label.ends_with("-seat"): observe(WINDOWS[int(label.left(2))-1],"seat")
	if label=="02-keyboard": await key_contacts(lens,room)
	if label=="03-form": observe(Desk.RX,"form")
	if label=="04-register": observe(Desk.DRAW,"register")
	if label=="05-result": observe(Desk.LAB,"result")
	if label=="05-cuffs": observe(Desk.LAB,"cuffs")
	if label in ["03-form","05-result"]:
		var key=Desk.RX if label=="03-form" else Desk.LAB
		var actor=c.actions.DialogueActor.for_station(c,key,false)
		var work=actor.get_node_or_null("ClinicDeskWork") if is_instance_valid(actor) else null
		if check(is_instance_valid(work) and is_instance_valid(work.slip),"reader angle "+key):
			lens.global_position=work.desk*Vector3(.412,.56,-.035)
			lens.look_at(work.slip.global_position)
			lens.fov=36.
			for i in 3: await process_frame
			await capture(label.left(2)+"-inside")
			observe(key,"inside")
	if not pair.is_empty():
		for key in pair: observe(key,"a")
		await create_timer(.62).timeout
		for key in pair: observe(key,"mid")
		await create_timer(.67).timeout
		await capture(label.trim_suffix("-a")+"-b")
		check_pair(pair)
	p.camera.current=true
	lens.free()
	c.ui.visible=shown[0]; game.hud.visible=shown[1]; p.avatar.visible=shown[2]

func ask(key: String,value: String,expected: String,label: String):
	var action=c.actions
	for choice in action.options:
		if choice.station!=key or choice.action!=Desk.QUERY or choice.value!=value: continue
		action.submit_choice(action.choice_id(choice))
		action.textbox.complete()
		check(action.talking==key and expected in action.textbox.source_text,"heard "+expected+" at "+key)
		await capture(label)
		return
	check(false,key+" missing reply "+value)

func visit(key: String):
	var target=c.targets[key]
	var stand=target.get_parent().to_global(target.get_meta("approach"))
	p.velocity=Vector3.ZERO
	await aim_at(stand,key)
	await capture("near-"+key)
	var before=observe(key,"approach")
	if not check(c.aim()==key and c.Reach.accessible(p,target),"direct ray "+key): return
	var at=p.global_position
	var back=target.global_position-target.global_basis*target.get_meta("public_side")*.45
	back.y=at.y
	p.global_position=back
	check(not c.Reach.accessible(p,target),"refuse staff side "+key)
	p.global_position=at
	await tap(MOUSE_BUTTON_LEFT if key==Desk.RX else KEY_E)
	var action=c.actions
	if not check(action.talking==key,"speak at "+key):
		if c.panel.visible: c.close_panel()
		action.finish(); return
	var actor=action.dialogue_actor
	check(is_instance_valid(actor) and actor.is_visible_in_tree() and actor not in staff and actor==action.DialogueActor.for_station(c,key,false),"on-duty speaker "+key)
	staff.append(actor)
	await create_timer(.44).timeout
	var addressed=observe(key,"talk")
	if not addressed.is_empty() and not before.is_empty():
		check(addressed.speaking and addressed.attention>.93 and addressed.head.angle_to(before.head)>.06,"turn from work "+key)
		if key==Desk.RX:
			check(before.get("sheet_top",-INF)-addressed.get("sheet_top",INF)>.045,"03 lowers prescription to speak")
	if is_instance_valid(actor) and key!=Desk.RX:
		var seat: Vector3=target.get_parent().to_local(actor.global_position)
		var inset: float=target.position.z-seat.z
		var height=.26 if key in [Desk.DRAW,Desk.LAB] else .425
		check(actor.locomotion=="seated" and absf(seat.x-target.position.x)<.07 and absf(seat.y-height)<.06 and inset>.71 and inset<1.1,"seated at own counter "+key)
		if key==Desk.FEE: check(actor.appearance=="cast/psx/Character_37_Female","cashier in blue uniform")
	match key:
		Desk.FRONT:
			await ask(key,"route","101","01-triage")
			await ask(key,"cost","三号","01-wrong-window")
		Desk.FEE:
			await ask(key,"quote",Desk.Money.money(c.social.cents()),"02-balance")
			for item in Desk.Till.goods(c.public,Desk.RX):
				check(Desk.Till.Catalog.title(item) in action.textbox.source_text,"quoted "+item)
		Desk.RX:
			check(action.options[0].action=="civic_info","original pharmacy witness first")
			await ask(key,"cost","二号","03-wrong-window")
		Desk.DRAW: await ask(key,"sample","五号","04-sampling")
		Desk.LAB: await ask(key,"results","204","05-records")
	await tap(KEY_ESCAPE)
	action.finish()
	await create_timer(.72).timeout
	await capture("return-"+key)
	var resumed=observe(key,"return")
	if not resumed.is_empty() and not addressed.is_empty():
		check(not resumed.speaking and resumed.attention<.07 and resumed.time>addressed.time and resumed.head.angle_to(addressed.head)>.06,"resume work "+key)
	if key==Desk.RX:
		await tap(KEY_E)
		check(c.modal_key==c.Till.KEY and is_instance_valid(c.counter) and c.counter.station==key,"only 03 opens the real pharmacy")
		await create_timer(.25).timeout
		await capture("03-till")
		c.close_panel()

func drill():
	if not check(DisplayServer.get_name()!="headless","requires a rendered viewport"): return
	if not check(WINDOWS.all(func(key):return c.targets.has(key)) and Desk.outpatient(c.public),"five windows on first morning"): return
	var wallet=c.social.cents()
	var bag=c.campaign_inventory.contents().duplicate(true)
	if not windows_only:
		await vista("home-calendar",Life.HOME,Vector3(-4.28,5.43,.88),Vector3(-5.398,5.29,-1.82))
		await vista("home-breakfast",Life.HOME,Vector3(3.47,2.19,1.56),Vector3(3.57,1.47,.06))
		await vista("home-sofa",Life.HOME,Vector3(5.265,1.81,4.013),Vector3(4.285,1.11,2.773),66.)
		await vista("community-mail","Buildings/NPCResidence/PostBoxes",Vector3(.09,.38,1.49),Vector3(0,.14,0))
		await vista("diner-tea","BreakfastService",Vector3(-95.66,2.09,-77.38),Vector3(-96.31,1.434,-78.37))
		await vista("grocer-tea","TillFittings",Vector3(3.11,2.42,-75.48),Vector3(4.54,1.96,-75.98))
		await vista("laundry-cloth","WashHouse",Vector3(-44.88,2.21,-74.47),Vector3(-44.39,1.64,-73.03))
	await vista("01-03-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await vista("01-02-open",Life.LOBBY,Vector3(-6.92,1.59,8.22),Vector3(-6.94,1.47,5.87),55.)
	await vista("01-02-queue",Life.LOBBY,Vector3(-6.87,1.76,8.95),Vector3(-6.94,.81,6.23),72.)
	await vista("01-02-work-a",Life.LOBBY,Vector3(-6.834,1.897,7.055),Vector3(-6.94,1.331,5.277),44.,[Desk.FRONT,Desk.FEE])
	await vista("02-keyboard",Life.LOBBY,Vector3(-6.673,1.843,6.432),Vector3(-6.402,1.255,5.39),46.)
	await vista("02-wrist",Life.LOBBY,Vector3(-6.883,1.242,5.611),Vector3(-6.416,1.123,5.338),31.)
	await vista("03-open",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	await vista("03-form",Life.LOBBY,Vector3(8.618,1.54,7.154),Vector3(11.1,1.21,7.15),23.)
	if not windows_only:
		await vista("waiting",Life.LOBBY,Vector3(-9.44,1.51,7.09),Vector3(-11.49,.72,7.14),67.)
		await vista("101-doctor",Life.LOBBY,Vector3(-3.09,1.51,-1.92),Vector3(-3.41,1.04,-3.48))
		await vista("105-infusion",Life.LOBBY,Vector3(8.02,1.56,-6.33),Vector3(8.58,1.18,-8.85))
	await vista("04-05-open",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	await vista("04-05-queue",Life.LABS,Vector3(-5.9,1.76,-2.44),Vector3(-5.93,.79,-5.82),70.)
	await vista("04-05-work-a",Life.LABS,Vector3(-5.832,1.8,-4.596),Vector3(-5.93,1.16,-6.443),44.,[Desk.DRAW,Desk.LAB])
	await vista("04-register",Life.LABS,Vector3(-6.891,1.746,-5.589),Vector3(-6.896,1.042,-6.345),43.)
	await vista("05-result",Life.LABS,Vector3(-5.17,1.534,-5.367),Vector3(-5.236,1.192,-6.47),42.)
	await vista("05-cuffs",Life.LABS,Vector3(-5.863,1.122,-6.113),Vector3(-5.231,1.04,-6.546),35.)
	if not windows_only:
		await vista("203-children",Life.LABS,Vector3(7.04,1.55,3.95),Vector3(9.31,1.22,2.5))
		await vista("nurse-station",Life.WARD,Vector3(-.86,1.58,.54),Vector3(0,1.375,3.39))
		await vista("beds-13-15",Life.WARD,Vector3(8.56,1.61,5.74),Vector3(8.68,1.,2.49))
	for key in WINDOWS: await visit(key)
	# Keep the original 04-register angle. Mirror it at 05 and inspect
	# the four fitted chairs from the aisle, clear of the desk faces.
	await vista("05-register",Life.LABS,Vector3(-5.545,1.746,-5.589),Vector3(-5.55,1.042,-6.345),43.)
	await vista("04-seat",Life.LABS,Vector3(-5.933,.71,-6.592),Vector3(-6.596,.55,-6.62),76.)
	await vista("05-seat",Life.LABS,Vector3(-5.933,.71,-6.592),Vector3(-5.25,.55,-6.62),76.)
	await vista("01-seat",Life.LOBBY,Vector3(-6.94,.786,5.175),Vector3(-7.44,.64,5.17),84.)
	await vista("02-seat",Life.LOBBY,Vector3(-6.94,.775,5.175),Vector3(-6.44,.578,5.17),84.)
	check(wallet==c.social.cents() and bag==c.campaign_inventory.contents(),"inquiries never settle or issue stock")
	var saved=c.model.data.duplicate(true)
	c.State.FiveDay.enter(c.model,"D1-04")
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	await process_frame
	for key in Desk.INQUIRIES:
		check(not c.targets[key].collision_layer and not c.actions.DialogueActor.for_station(c,key,false).is_visible_in_tree(),"closed shift "+key)
	await vista("02-paused",Life.LOBBY,Vector3(-6.92,1.59,8.22),Vector3(-6.94,1.47,5.87),55.)
	await vista("04-05-paused",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	var fee=c.targets[Desk.FEE]
	await aim_at(fee.get_parent().to_global(fee.get_meta("approach")),Desk.FEE)
	check(c.aim()!=Desk.FEE and not c.Reach.accessible(p,fee),"no prompt or reach through shutter")
	await capture("02-no-service")
	await visit_on_duty()
	c.State.FiveDay.enter(c.model,"D5-01")
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	var rx=c.targets[Desk.RX]
	await aim_at(rx.get_parent().to_global(rx.get_meta("approach")),Desk.RX)
	check(not Desk.Till.available(c.public,Desk.RX) and c.aim()!=Desk.RX and not c.Reach.accessible(p,rx),"trading stopped at 03")
	await capture("03-paused")
	c.model.data=saved
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	check(WINDOWS.all(func(key):return c.targets[key].collision_layer&4) and staff.size()==5,"five attendants and counters reopen")
	var report={"shots":shots,"checks":floor_test.checks,"failed":floor_test.failed,
		"scope":"windows" if windows_only else "full","work":samples}
	FileAccess.open(dir.path_join("clinic-windows.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_WINDOWS_OK shots=",shots.size())
	else: print("CLINIC_WINDOWS_FAILED ",floor_test.failed)

func visit_on_duty():
	var front=c.targets[Desk.FRONT]
	await aim_at(front.get_parent().to_global(front.get_meta("approach")),Desk.FRONT)
	await tap(KEY_E)
	if check(c.actions.talking==Desk.FRONT,"duty nurse remains at 01"):
		await ask(Desk.FRONT,"cost","二号暂停","01-duty")
	check(Desk.Till.available(c.public,Desk.RX) and c.targets[Desk.RX].collision_layer&4,"evening dispensary keeps existing hours")
	c.actions.finish()

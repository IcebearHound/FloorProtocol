extends SceneTree
## Check real rigs during skeleton_updated, before Godot restores working poses.
class InventoryStub:
	extends RefCounted
	var equipped="none"
	func busy(_player): return false
	func progress(_player): return 0.0
class CampaignStub extends RefCounted:
	var enabled=false
	var active=false
	var social={"views":{}}
class PlayerStub:
	extends Node3D
	var avatar
	var traversing=false
	var game={"state":{},"campaign":CampaignStub.new()}
	var inventory=InventoryStub.new()
	var held_item=preload("res://scripts/held_item_state.gd").new()
	var perch=preload("res://scripts/campaign/shoulder_pose.gd").new()
	var local=false
	var crouching=false
	var peer_id=1
	func hold(key: String):
		inventory.equipped=key; held_item.current=key
var checks=[]
var failures=[]
var samples=[]
var observed={}
var serial=0
var output="res://qa/equipment-binding"
var camera: Camera3D
# Include both single-chain mitts and independent fingers, including
# an imported hand whose first hinge is beyond the fingertips.
const SKINS=["cast/psx/Character_23_Female_Doctor","cast/psx/Character_24_Female_Doctor","cast/psx/Character_17_Female_Police","characters/employee",
	"cast/psx/Character_20_Female_Police","cast/psx/Character_41_Female","cast/psx/Character_Male_34",
	"cast/psx/Character_19_Police","cast/psx/Character_43_Female","cast/psx/Character_Male_40"]
const ITEMS=["water","flashlight","detector","badge","aid","battery","lure","tool","terminal","powerbank","phone","camera","radio","repair_pliers","blueprint","paper_map","plate_rubbing","laundry_ticket","medical_card","medical_record",
	"fuse","parts","bread","cloth","portable_power","tapes","npc_302_key","dirty_laundry","clean_laundry","dirty_sheet"]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"name":label,"passed":ok})
	if not ok: failures.append(label); push_error("BINDING_FAIL "+label)
func observe(equipment):
	serial+=1; observed={}
	var key=equipment.current_item
	if not equipment.items.has(key) or not equipment.items[key].visible: return
	var item=equipment.items[key]; var hand=equipment.world_pose(equipment.chains.right.hand)
	var bounds=equipment.library.bounds(item,item.transform.affine_inverse())
	var distance=INF; var inverse=item.global_transform.affine_inverse()
	var sheet=preload("res://scripts/story_document_model.gd").supports(key)
	var extent=Vector2(.13,.095) if key in ["medical_card","medical_record"] else Vector2(.11,.14)
	var pad=INF
	for vertex in equipment.palms.right.skin:
		var world=Vector3.ZERO; var weight=0.
		for part in vertex:
			world+=(equipment.world_pose(part[0])*part[1])*part[2]
			weight+=part[2]
		var point=inverse*(world/weight)
		if sheet and absf(point.x)<=extent.x and absf(point.y)<=extent.y:
			pad=minf(pad,point.z)
		var closest=Vector3(clampf(point.x,bounds.position.x,bounds.end.x),clampf(point.y,bounds.position.y,bounds.end.y),clampf(point.z,bounds.position.z,bounds.end.z))
		distance=minf(distance,point.distance_to(closest))
	if distance==INF:
		for point in equipment.palms.right.points:
			var local=inverse*(hand*point)
			var closest=Vector3(clampf(local.x,bounds.position.x,bounds.end.x),clampf(local.y,bounds.position.y,bounds.end.y),clampf(local.z,bounds.position.z,bounds.end.z))
			distance=minf(distance,local.distance_to(closest))
	observed={"key":key,"sheet":sheet,"pad":pad,"distance":distance,"wrist":hand.origin,"item":item.global_position,"basis":item.global_basis,"error":equipment.hand_error}
	if preload("res://scripts/equipment_grip.gd").supports(key):
		var elbow=equipment.world_pose(equipment.chains.right.forearm).origin
		var knuckles=hand.basis.orthonormalized()*equipment.palms.right.frame.y
		observed.bend=rad_to_deg((hand.origin-elbow).angle_to(knuckles))
	if key=="flashlight":
		var pose=equipment.flashlight_pose
		observed.seated=pose.get("source","")=="skeleton_updated" and pose.grip_world.origin.distance_to(pose.vertex)<.0015
		if observed.seated:
			observed.seat=inverse*pose.skin_hand.origin
			# The CPU rig returns to its animation pose after this signal.
			var whole=equipment.flashlight_skin_contact()
			observed.seat_error=whole.vertex.distance_to(pose.vertex)

# Measure the actual skinned hand, including rigs that have just one shared
# digit joint. In lamp coordinates Z increases from reflector to tail cap.
func check_wrap(equipment,label: String):
	var grip=equipment.grip_pose.torch
	if not grip.active:
		check(false,label+" fitted hand"); return
	var lamp=equipment.items.flashlight
	var hand=grip.body
	check(observed.seat_error<.001,label+" cached seat matches full posed skin")
	var surface=equipment.flashlight_pose.record.surface
	var drawn=hand.bake_mesh_from_current_skeleton_pose().surface_get_arrays(surface)
	var points=lamp.global_transform.affine_inverse()*hand.global_transform*drawn[Mesh.ARRAY_VERTEX]
	var uv=drawn[Mesh.ARRAY_TEX_UV2]
	var slide=lamp.get_node("Slider")
	var button=lamp.to_local(slide.to_global(Vector3.UP*slide.get_aabb().end.y))
	var thumb=INF; var radius=INF
	var pads=0
	for i in points.size():
		if uv[i].y>=0.: continue
		var v=points[i]
		thumb=minf(thumb,v.distance_to(button))
		if v.z<-.023 or v.z>.055: continue
		var r=Vector2(v.x,v.y).length()
		radius=minf(radius,r)
		if v.x>-.016 or absf(v.y)>.013 or r>.0235: continue
		for j in 4:
			if absf(v.z-[-.014,.004,.021,.039][j])<.006: pads|=1<<j
	check(pads==15 and thumb<.005,label+" four pads on left wall and thumb over slide ("+str(pads)+", "+str(thumb)+")")
	check(radius>.0165,label+" clear of the barrel core ("+str(radius)+")")

func shot(label: String,player):
	if DisplayServer.get_name()=="headless": return
	camera.position=player.to_global(Vector3(-.85,1.42,1.05)); camera.look_at(player.to_global(Vector3(-.17,1.23,.28)))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))
func settle():
	await process_frame; await process_frame; await process_frame
func check_contact_weights():
	var equipment=preload("res://scripts/actor_equipment.gd")
	var members=PackedByteArray([0,1,1])
	var bones=PackedInt32Array([1,0,2,0, 0,1,0,2, 0,2,0,1])
	var weights=PackedFloat32Array([.25,.5,.25,0., .6,.2,0.,.2, 0.,.25,.25,.5])
	check(equipment.contact_vertices(bones,weights,4,members)==PackedInt32Array([0,2]),"hand accepts combined half weight in source order")
	check(equipment.contact_vertices(bones,weights,4,members,false)==PackedInt32Array([2]),"arm triangle extraction requires more than half weight")
	var wide=PackedInt32Array([0,0,0,0,0,0,1,2])
	check(equipment.contact_vertices(wide,PackedFloat32Array([.5,0.,0.,0.,0.,0.,.25,.25]),8,members)==PackedInt32Array([0]),"hand counts all eight influence slots")
func run():
	check_contact_weights()
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output)
	camera=Camera3D.new(); root.add_child(camera); camera.current=true
	var light=DirectionalLight3D.new(); root.add_child(light); light.rotation_degrees=Vector3(-40,-30,0); light.light_energy=1.4
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("333940"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=.5; root.add_child(env)
	var torch_cast="--torch-cast" in OS.get_cmdline_user_args()
	var skins=SKINS
	if torch_cast:
		skins=preload("res://scripts/cast.gd").employees().map(func(entry): return entry.key)
		skins.append_array(["characters/receptionist","characters/technician","characters/security","characters/employee"])
		check(skins.size()==85,"81 cast appearances and four work uniforms")
	for skin in skins:
		var player=PlayerStub.new(); root.add_child(player); player.position=Vector3(4,0,7)
		var avatar=preload("res://scripts/staff_avatar.gd").new(); player.add_child(avatar); player.avatar=avatar
		avatar.build(false,3,skin); avatar.set_process(false); avatar.animation.pause()
		var equipment=preload("res://scripts/actor_equipment.gd").new(); avatar.skeleton.add_child(equipment); equipment.build(player,avatar.skeleton)
		var phone=preload("res://scripts/held_prop_factory.gd").create("phone",equipment.library); avatar.add_child(phone); phone.hide(); equipment.items.phone=phone
		# Quantized blend weights must not amplify a map translation into
		# a different grip. Compare each vertex, not just the mean.
		for side in ["right","left"]:
			var near=equipment.palm_points(side,Basis.IDENTITY)
			player.position.x+=3000.
			var far=equipment.palm_points(side,Basis.IDENTITY)
			player.position.x-=3000.
			var drift=0.
			for i in near.size(): drift=maxf(drift,near[i].distance_to(far[i]))
			check(not near.is_empty() and drift<.001,skin+" "+side+" hand stays within 1 mm at apartment origin")
		avatar.skeleton.skeleton_updated.connect(observe.bind(equipment))
		for key in (["flashlight"] if torch_cast else ITEMS):
			player.hold(key)
			var seat=Vector3.INF
			for pose in [["idle",0.0,0.0],["walk",.3,.7],["run",.4,-1.1],["crouch",.2,PI],["idle",.5,.2]]:
				player.rotation.y=pose[2]; player.crouching=pose[0]=="crouch"; player.held_item.lowered=pose[1] if pose[0]=="idle" else 0.0
				avatar.animation.play("motion/"+pose[0]); avatar.animation.pause(); avatar.animation.seek(pose[1],true); avatar.animation.advance(0)
				var before=serial; await settle()
				var label=skin+"/"+key+"/"+pose[0]+"/"+str(player.held_item.lowered)
				check(serial>before and observed.get("key","")==key,label+" updated from rendered skeleton")
				if observed.is_empty(): continue
				if observed.has("bend"):
					check(observed.bend<30.,label+" palm extends from forearm ("+str(observed.bend)+" degrees)")
				if key=="flashlight":
					check(observed.seated,label+" barrel grip meets the final skinned palm")
					if observed.seated:
						if DisplayServer.get_name()!="headless": check_wrap(equipment,label)
						if not seat.is_finite(): seat=observed.seat
						check(seat.distance_to(observed.seat)<.003,label+" wrist stays on the same part of the barrel")
				if observed.sheet:
					check(observed.pad>=.001 and observed.pad<=.003,label+" actual pad touches printed side without piercing it")
				check(observed.distance<.025,label+" hand touches prop ("+str(observed.distance)+")")
				if player.held_item.lowered==0: check(observed.error<.055,label+" arm reaches without stretching")
				check(absf(observed.basis.get_scale().x-1)<.001,label+" item retains world size")
				if key=="water":
					check(absf((player.global_basis.inverse()*(observed.item-observed.wrist)).y)<.055,label+" bottle body stays at palm height")
				if skin==SKINS[0] and pose[0]=="idle" and player.held_item.lowered==0 and key in ["water","flashlight","phone"]: await shot(key+"-grip",player)
				samples.append({"label":label,"contact_distance":observed.distance,"hand_error":observed.error})
		# Simulate a later modifier rolling the wrist after the equipment pose.
		player.hold("water"); player.held_item.lowered=0; await settle()
		var torch=equipment.grip_pose.torch
		check(not torch.active and (not torch.original or torch.body.mesh==torch.original),skin+" release restores the original hand")
		if torch_cast:
			var fitted=torch.closed
			player.hold("flashlight"); await settle()
			check(torch.active and torch.body.mesh==fitted and observed.get("seated",false),skin+" re-equip seats the existing grip")
			avatar.set_meta("sleep_pose",true); await settle()
			check(not torch.active and (not torch.original or torch.body.mesh==torch.original) and not equipment.items.flashlight.visible,skin+" no closed fist while asleep")
			player.free(); await process_frame
			continue
		equipment.active=false; equipment._process_modification_with_delta(0.); equipment.sync_items()
		var old_basis=equipment.items.water.global_basis
		var old_hand=equipment.world_pose(equipment.chains.right.hand)
		var turn=Basis(Vector3.FORWARD,.3)
		equipment.orient(equipment.chains.right.hand,turn*old_hand.basis.orthonormalized()); equipment.sync_items()
		check(equipment.items.water.global_basis.is_equal_approx(turn*old_basis),skin+" prop follows final wrist roll")
		equipment.active=true; player.hold("none"); await settle()
		check(equipment.items.values().all(func(item): return not item.visible),skin+" stowing hides all items")
		player.hold("water"); await settle(); avatar.set_meta("sleep_pose",true); await settle()
		check(equipment.items.values().all(func(item): return not item.visible),skin+" sleep hides all items")
		player.free(); await process_frame
	var report={"checks":checks,"failures":failures,"samples":samples,"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print("BINDING_COMPLETE checks=",checks.size()," samples=",samples.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

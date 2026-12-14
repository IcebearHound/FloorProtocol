extends RefCounted
## One finite cabinet kit. The very same six planks travel in the hands and
## onto the original frame; inventory never grants a second copy.
const KEY="five_window_boards"
const CABINET="cabinet_housea_side"
const SECONDS=3.0
const COUNT=6
const Hands=preload("res://scripts/campaign/five_day_board_hands.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var _window: WeakRef
var window:
	get: return _window.get_ref() if _window else null
	set(value): _window=weakref(value) if value!=null else null
var bundle: Node3D
var target: Area3D
var source=Transform3D.IDENTITY
var installed=[]
var stock=[]
var modifiers={}
var last_contact={}
var length=1.0

func state() -> Dictionary: return w.c.model.data.five_day.world.get("emergency_boards",{}) if w!=null else {}
static func carrying(view: Dictionary,id: int) -> bool:
	var s=view.get("five_day",{}).get("world",{}).get("emergency_boards",{})
	return s.get("mode","")=="held" and int(s.get("holder",0))==id
static func recover(view: Dictionary):
	var f=view.get("five_day",{}); var s=f.get("world",{}).get("emergency_boards",{})
	if s.get("mode","")=="held":
		s.mode="ground"; s.holder=0; s.token=""; s.settle=true
		f.get("holds",{}).erase("board")

func setup(owner,visual_window):
	_world=weakref(owner); window=visual_window
	var c=w.c; var rig=c.wardrobe.cabinets.rig(CABINET)
	if not is_instance_valid(rig): return
	length=window.frame_bounds.size.z+.16
	bundle=Node3D.new(); bundle.name="OriginalEmergencyBoardKit"; w.root.add_child(bundle)
	# Lean the long boards in the existing cabinet cavity, beside the router.
	# Preserve their metre dimensions between cabinet, transport and frame.
	var tilt=0.0
	if length>rig.inner.size.y-.04:
		tilt=acos(clampf((rig.inner.size.y-.04)/length,0,1))
	var local_basis=Basis(Vector3.FORWARD,PI*.5-tilt)
	var center=Vector3(rig.inner.position.x+.155,rig.inner.position.y+minf(rig.inner.size.y*.5,length*.5)+.015,rig.inner.position.z+.13)
	source=Transform3D(rig.global_basis*local_basis,rig.to_global(center))
	w.anchor(KEY,"应急板",w.root.to_local(source.origin),rig.exit_position()-c.ORIGIN)
	target=c.targets[KEY]; target.get_child(0).shape.size=Vector3(length,.28,.26)
	target.set_meta("cabinet_proxy",CABINET)
	var library=preload("res://scripts/asset_library.gd").new()
	for row in COUNT:
		var holder=Node3D.new(); holder.name="OriginalBoard"+str(row+1); bundle.add_child(holder)
		var plank=w.Assets.instantiate("window_board"); holder.add_child(plank); var bounds=library.bounds(plank)
		var dimensions=Vector3(length,.28,.035)
		plank.scale=dimensions/bounds.size; plank.position=-bounds.get_center()*plank.scale
		var body=StaticBody3D.new(); holder.add_child(body); body.collision_layer=0; body.collision_mask=2
		body.set_meta("campaign_target",KEY)
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=dimensions; body.add_child(shape)
		var nails=Node3D.new(); nails.name="FrameFasteners"; holder.add_child(nails)
		var metal=StandardMaterial3D.new(); metal.albedo_color=Color("66615a"); metal.metallic=.6
		for side in [-1,1]:
			var nail=MeshInstance3D.new(); nails.add_child(nail); var mesh=CylinderMesh.new()
			mesh.top_radius=.011; mesh.bottom_radius=.011; mesh.height=.004; mesh.radial_segments=8
			nail.mesh=mesh; nail.material_override=metal; nail.rotation.x=PI*.5; nail.position=Vector3(side*(length*.5-.045),0,-.02)
		stock.append(Transform3D(Basis.IDENTITY,Vector3(0,0,(row-2.5)*.041)))
		var at=Vector3(window.frame_bounds.position.x-.10,window.frame_bounds.position.y+.18+row*.35,window.frame_bounds.get_center().z)
		installed.append(w.root.global_transform*Transform3D(Basis(Vector3.UP,PI*.5),at))
	initialize(); visuals()

func initialize():
	if w==null or not w.c.game.authority: return
	var world=w.c.model.data.five_day.world
	if world.has("emergency_boards"): return
	# Existing completed saves retain their physical repair; new rounds always
	# begin with the only kit behind the original cabinet door.
	var complete=bool(world.get("window",{}).get("boarded",false))
	var at=w.root.to_local(source.origin)
	world.emergency_boards={"mode":"installed" if complete else "cabinet","holder":0,"token":"","position":[at.x,at.y,at.z],"yaw":0.0,"settle":false}
	w.c.public=w.c.model.public_view()

func custody_live(id: int) -> bool:
	if w==null: return false
	var c=w.c; var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.captured or p.death_until>c.game.state.get("elapsed",0): return false
	if id!=c.game.multiplayer.get_unique_id() and c.game.authority and not c.ready_peers.has(id): return false
	return not str(c.member_tokens.get(id,"")).is_empty()

func live(id: int) -> bool:
	if not custody_live(id): return false
	var p=w.c.game.players[id]
	return not p.inventory.bag_open and not p.inventory.busy(p) and not p.monitor

func pickup(id: int):
	initialize(); var c=w.c; var s=state()
	if not live(id) or c.model.data.five_day.event!="D1-03" or not c.model.data.five_day.world.get("window",{}).get("broken",false) or s.get("mode","") not in ["cabinet","ground"]: return
	var p=c.game.players[id]
	if p.carrying_cargo() or preload("res://scripts/campaign/five_day_repair_tool.gd").carrying(c.model.data,id) or preload("res://scripts/campaign/five_day_well_repair.gd").carrying(c.model.data,id): return
	if s.mode=="cabinet":
		var rig=c.wardrobe.cabinets.rig(CABINET)
		if not is_instance_valid(rig) or rig.opening<.92: return
	# Derive the target from host custody, never from a submitted position.
	place_target(s)
	if not c.Reach.accessible(p,target,2.2): return
	if not preload("res://scripts/campaign/physical_items.gd").aimed(p,target,2.2): return
	s.mode="held"; s.holder=id; s.token=c.member_tokens[id]; s.settle=false
	last_contact={}; ensure_hands(); w.commit()

func release(id: int,view: Dictionary={}) -> bool:
	if view.is_empty():
		if w==null: return false
		view=w.c.model.data
	if not carrying(view,id): return false
	var s=view.five_day.world.emergency_boards
	if w!=null and is_instance_valid(bundle):
		var p=w.c.game.players.get(id) if s.token==w.c.member_tokens.get(id,"!") else null
		land(s,p)
	else: s.mode="ground"; s.holder=0; s.token=""; s.settle=true
	view.five_day.get("holds",{}).erase("board")
	if w!=null: w.inputs.erase(id)
	return true

func request(id: int,action: String):
	if w==null or not w.c.game.authority: return
	if action=="pickup": pickup(id)
	elif action=="drop" and carrying(w.c.model.data,id) and state().token==w.c.member_tokens.get(id,"!"):
		if release(id): w.commit()

func guard(id: int) -> String:
	if w==null: return "从储物柜里取出应急板，搬到侧窗。"
	var c=w.c; var s=state(); var pane=c.model.data.five_day.world.get("window",{})
	if not pane.get("broken",false) or c.model.data.five_day.branches.get("glass_repaired",false): return "侧窗尚未破损。"
	if s.get("mode","")=="installed": return "应急板已固定。"
	if not carrying(c.model.data,id) or s.get("token","")!=c.member_tokens.get(id,"!"): return "从储物柜里取出应急板，搬到侧窗。"
	if not live(id) or not c.Reach.accessible(c.game.players[id],c.targets.five_side_window,2.2): return "把应急板搬到破损窗框前。"
	if c.model.data.five_day.world.actors.get("aunt",{}).get("phase","") not in ["leaving","left"]: return "等窗外的人退开，再固定应急板。"
	return ""

func install(id: int) -> bool:
	# Rules has already verified the original three-second hold. Custody and
	# geometry are checked again before the only world kit becomes fixed.
	if not guard(id).is_empty(): return false
	var s=state(); s.mode="installed"; s.holder=0; s.token=""; s.settle=false
	w.c.model.data.five_day.world.window.boarded=true
	last_contact={}; return true

func input(event: InputEvent) -> bool:
	if w==null or not event is InputEventKey or not event.pressed or event.echo: return false
	var c=w.c; var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_E and c.aim()==KEY: c.request("five_window_boards","pickup",""); return true
	if code==KEY_J and carrying(c.public,c.game.multiplayer.get_unique_id()): c.request("five_window_boards","drop",""); return true
	return false

func hint(key: String) -> String:
	if w==null: return ""
	if key==KEY: return "[ E ] 拿起应急板"
	if key=="five_side_window" and carrying(w.c.public,w.c.game.multiplayer.get_unique_id()):
		return "[ 按住 E ] 固定应急板" if w.c.game.local_player.inventory.equipped=="window_boards" else "[ E ] 拿出应急板"
	return ""

func land(s: Dictionary,p=null):
	var c=w.c; var at=Vector3(s.position[0],s.position[1],s.position[2]); var basis=Basis(Vector3.UP,float(s.yaw))
	if is_instance_valid(p):
		basis=p.avatar.global_basis.orthonormalized(); at=w.root.to_local(p.global_position+basis*Vector3(0,.9,.34))
	if not last_contact.is_empty() and int(last_contact.get("holder",0))==int(s.holder):
		at=last_contact.position; basis=last_contact.basis
	var global_at=w.root.to_global(at)
	var query=PhysicsRayQueryParameters3D.create(global_at+Vector3.UP*.05,global_at-Vector3.UP*3.0,9)
	var excluded: Array[RID]=[]
	if is_instance_valid(p): excluded.append(p.get_rid())
	for row in bundle.get_children():
		for child in row.get_children():
			if child is StaticBody3D: excluded.append(child.get_rid())
	query.exclude=excluded
	var hit=c.game.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): at=w.root.to_local(hit.position+Vector3.UP*.145)
	s.position=[at.x,at.y,at.z]; s.yaw=basis.get_euler().y; s.mode="ground"; s.holder=0; s.token=""; s.settle=false; last_contact={}

func tick():
	if w==null or not w.c.game.authority: return
	initialize(); var s=state()
	if s.get("mode","")=="held":
		var id=int(s.holder)
		# Equipping and reading the backpack temporarily block work, but do not
		# drop the kit the player has just selected. Only loss of the actual
		# carrier or their physical capacity releases this unique world item.
		if not custody_live(id) or s.token!=w.c.member_tokens.get(id,"!"):
			if release(id): w.commit()
		elif is_instance_valid(w.c.game.players.get(id)):
			var p=w.c.game.players[id]; var at=w.root.to_local(p.global_position+p.avatar.global_basis*Vector3(0,1.1,.34))
			if p.inventory.equipped!="window_boards": last_contact={}
			if not last_contact.is_empty() and int(last_contact.get("holder",0))==id: at=last_contact.position
			s.position=[at.x,at.y,at.z]; s.yaw=p.avatar.global_rotation.y
	elif s.get("mode","")=="ground" and s.get("settle",false): land(s); w.commit()

func ensure_hands():
	if w==null: return
	for id in modifiers.keys():
		var modifier=modifiers[id]; var p=w.c.game.players.get(id)
		if not is_instance_valid(modifier) or not is_instance_valid(p) or modifier.equipment!=p.equipment:
			if is_instance_valid(modifier): modifier.queue_free()
			modifiers.erase(id)
	for id in w.c.game.players:
		var p=w.c.game.players[id]
		if modifiers.has(id) or not is_instance_valid(p.equipment) or not is_instance_valid(p.equipment.rig): continue
		var modifier=Hands.new(); p.equipment.rig.add_child(modifier); modifier.build(self,p); modifiers[id]=modifier

func bind_hands(p,equipment):
	if w==null or not is_instance_valid(bundle) or not carrying(w.c.public,p.peer_id): return
	if not equipment.chains.has("left") or not equipment.chains.has("right") or not equipment.palms.has("left") or not equipment.palms.has("right"): return
	var basis=p.avatar.global_basis.orthonormalized(); var middle=Vector3.ZERO
	var fastening=not fastening_target(p,equipment).is_empty()
	for side in ["left","right"]:
		if fastening and side=="right": continue
		var palm=equipment.world_pose(equipment.chains[side].hand).origin+basis*equipment.palm_contact(side,basis,1,1)
		middle+=palm if fastening else palm*.5
	if fastening: middle+=basis*Vector3(.22,0,0)
	bundle.global_transform=Transform3D(basis,middle+Vector3.UP*.14)
	last_contact={"holder":p.peer_id,"position":w.root.to_local(bundle.global_position),"basis":basis}
	position_planks(w.c.public.five_day.world.get("emergency_boards",{}))

func fastening_target(p,equipment) -> Dictionary:
	if w==null or not carrying(w.c.public,p.peer_id) or not equipment.chains.has("right"): return {}
	var f=w.c.public.five_day; var hold=f.holds.get("board",{})
	if f.event!="D1-03" or int(hold.get("actor",0))!=p.peer_id or float(hold.get("progress",0))<=0: return {}
	var row=mini(COUNT-1,floori(float(hold.get("progress",0))/SECONDS*COUNT))
	var pose: Transform3D=installed[row]
	var shoulder=equipment.world_pose(equipment.chains.right.arm).origin
	var x=clampf((pose.affine_inverse()*shoulder).x,-length*.5+.045,length*.5-.045)
	var point=pose*Vector3(x,0,-.026)
	# Keep work within the imported arm's actual reach; the original hold
	# station governs access, while this pose never stretches a source bone.
	var normal=-pose.basis.z.normalized(); var fingers=pose.basis.y.normalized()
	return {"point":point,"frame":Basis(normal,fingers,normal.cross(fingers))}

func place_target(s: Dictionary):
	if not is_instance_valid(target): return
	if s.get("mode","cabinet")=="cabinet": target.global_transform=source
	else: target.transform=Transform3D(Basis(Vector3.UP,float(s.get("yaw",0))),Vector3(s.position[0],s.position[1],s.position[2]))
	target.set_meta("approach",target.position-Vector3(0,.65,0))

func position_planks(s: Dictionary):
	if not is_instance_valid(bundle): return
	var f=w.c.public.five_day; var progress=0.0
	var hold=f.holds.get("board",{})
	if s.get("mode","")=="held" and int(hold.get("actor",0))==int(s.get("holder",0)) and f.event=="D1-03": progress=clampf(float(hold.get("progress",0))/SECONDS,0,1)
	var completed=s.get("mode","")=="installed"
	for row in COUNT:
		var holder=bundle.get_child(row); var amount=1.0 if completed else clampf(progress*COUNT-row,0,1)
		holder.global_transform=(bundle.global_transform*stock[row]).interpolate_with(installed[row],amount)
		holder.get_node("FrameFasteners").visible=amount>=.98
		for child in holder.get_children():
			if child is StaticBody3D: child.collision_layer=1 if not f.branches.get("glass_repaired",false) and (completed or s.get("mode","") in ["cabinet","ground"]) else 0

func visuals():
	if not is_instance_valid(bundle) or w==null: return
	var f=w.c.public.five_day; var s=f.world.get("emergency_boards",{}); var mode=s.get("mode","cabinet")
	bundle.visible=not f.branches.get("glass_repaired",false)
	if mode=="held":
		var owner=w.c.game.players.get(int(s.get("holder",0)))
		bundle.visible=bundle.visible and is_instance_valid(owner) and owner.inventory.equipped=="window_boards"
	if mode=="cabinet": bundle.global_transform=source
	elif mode=="ground" or mode=="held":
		bundle.transform=Transform3D(Basis(Vector3.UP,float(s.get("yaw",0))),Vector3(s.get("position",[0,0,0])[0],s.get("position",[0,0,0])[1],s.get("position",[0,0,0])[2]))
	ensure_hands(); position_planks(s); place_target(s)
	var rig=w.c.wardrobe.cabinets.rig(CABINET)
	target.collision_layer=4 if f.event=="D1-03" and f.world.get("window",{}).get("broken",false) and (mode=="ground" or mode=="cabinet" and is_instance_valid(rig) and rig.opening>=.92) else 0

func restore():
	for modifier in modifiers.values():
		if is_instance_valid(modifier): modifier.queue_free()
	modifiers={}; last_contact={}; installed=[]; stock=[]; bundle=null; target=null; window=null; _world=null

static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode","") not in ["cabinet","held","ground","installed"] or not s.get("token") is String or not s.get("settle",false) is bool: return false
	var holder=s.get("holder"); var yaw=s.get("yaw")
	if not (holder is int or holder is float) or not is_finite(float(holder)) or holder<0 or holder!=floor(holder): return false
	if not (yaw is int or yaw is float) or not is_finite(float(yaw)): return false
	var position=s.get("position")
	if not position is Array or position.size()!=3: return false
	for number in position:
		if not (number is int or number is float) or not is_finite(float(number)) or absf(float(number))>10000: return false
	return holder>0 and s.token.length()==64 if s.mode=="held" else holder==0 and s.token.is_empty()

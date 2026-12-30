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
var pickup_at=Vector3.ZERO
const Sound=preload("res://scripts/world_interaction_audio.gd")
var seated=-1
var reply_at=-1.
var vibration_at=-1.
var joiner
var parked=[]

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
	parked=[]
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
	pickup_at=w.root.to_local(rig.exit_position()+rig.global_basis*Vector3(.50,0,.15))
	w.anchor(KEY,"应急板",w.root.to_local(source.origin),pickup_at)
	target=c.targets[KEY]; target.get_child(0).shape.size=Vector3(length,.28,.26)
	target.set_meta("cabinet_proxy",CABINET)
	var library=preload("res://scripts/asset_library.gd").new()
	joiner=preload("res://scripts/campaign/window_timber.gd").new()
	for row in COUNT:
		var holder=Node3D.new(); holder.name="OriginalBoard"+str(row+1); bundle.add_child(holder)
		var plank=stock_plank(holder,library,length)
		var dimensions=Vector3(length,.28,.035)
		var body=StaticBody3D.new(); holder.add_child(body); body.collision_layer=0; body.collision_mask=2
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=dimensions; body.add_child(shape)
		joiner.prepare(holder,plank,length,row)
		# In the cabinet the six planks stand up. Tilt the same bundle
		# flat across the left palm when carried. The first one is on top.
		stock.append(Transform3D(Basis.IDENTITY,Vector3(0,0,(row-2.5)*.036)))
		# The pane is set back in the reveal. Mount on the plaster, not
		# inside the masonry, or only the screw heads survive the depth test.
		var at=Vector3(window.frame_bounds.position.x-.145,window.frame_bounds.position.y+.18+row*.35,window.frame_bounds.get_center().z)
		installed.append(w.root.global_transform*Transform3D(Basis(Vector3.UP,PI*.5),at))
	initialize(); visuals()

static func stock_plank(holder: Node3D,library,width: float) -> Node3D:
	var plank=preload("res://scripts/campaign/five_day_assets.gd").instantiate("window_board"); holder.add_child(plank); var bounds=library.bounds(plank)
	var dimensions=Vector3(width,.28,.035)
	plank.scale=dimensions/bounds.size; plank.position=-bounds.get_center()*plank.scale
	return plank

static func inspection(library,width: float) -> Node3D:
	var rack=Node3D.new(); rack.name="BoardStock"
	var mill=preload("res://scripts/campaign/window_timber.gd").new()
	for row in COUNT:
		var board=Node3D.new(); board.name="Cut"+str(row+1); rack.add_child(board)
		board.position=Vector3(-.024*row,.005*row,(row-2.5)*.036)
		mill.prepare(board,stock_plank(board,library,width),width,row)
	return rack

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

func pickup_ready(f: Dictionary,mode: String) -> bool:
	if f.event!="D1-03" or not f.world.get("window",{}).get("broken",false) or f.branches.get("glass_repaired",false): return false
	if mode!="cabinet": return mode=="ground"
	var rig=w.c.wardrobe.cabinets.rig(CABINET)
	return is_instance_valid(rig) and rig.opening>=.92

func offered() -> bool:
	if w==null: return false
	var f=w.c.public.five_day
	return pickup_ready(f,f.world.get("emergency_boards",{}).get("mode",""))

func pickup(id: int):
	initialize(); var c=w.c; var s=state()
	if not live(id) or not pickup_ready(c.model.data.five_day,s.get("mode","")): return
	var p=c.game.players[id]
	if p.carrying_cargo() or preload("res://scripts/campaign/five_day_well_repair.gd").carrying(c.model.data,id): return
	# Derive the target from host custody, never from a submitted position.
	place_target(s)
	if not c.Reach.accessible(p,target,2.2): return
	if not preload("res://scripts/campaign/physical_items.gd").aimed(p,target,2.2): return
	s.mode="held"; s.holder=id; s.token=c.member_tokens[id]; s.settle=false
	last_contact={}; ensure_hands(); w.commit()

func empty_grip(id: int,s: Dictionary):
	# Keep a different item the resident may have switched to. A new
	# connection can own the same numeric peer ID after a disconnect.
	if s.token!=w.c.member_tokens.get(id,"!"): return
	var owner=w.c.game.players.get(id)
	if is_instance_valid(owner) and owner.inventory.equipped=="window_boards":
		owner.inventory.equipped="none"

func release(id: int,view: Dictionary={}) -> bool:
	if view.is_empty():
		if w==null: return false
		view=w.c.model.data
	if not carrying(view,id): return false
	var s=view.five_day.world.emergency_boards
	if w!=null and is_same(view,w.c.model.data): empty_grip(id,s)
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
	var s=state(); empty_grip(id,s); s.mode="installed"; s.holder=0; s.token=""; s.settle=false
	w.c.model.data.five_day.world.window.boarded=true
	last_contact={}; return true

func input(event: InputEvent) -> bool:
	if w==null or not event is InputEventKey or not event.pressed or event.echo: return false
	var c=w.c; var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_E and c.aim()==KEY and offered(): c.request("five_window_boards","pickup",""); return true
	return false

func hint(key: String) -> String:
	if w==null: return ""
	if key==KEY and offered(): return "[ E ] 拿起应急板"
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

const FLAT=Basis(Vector3.RIGHT,PI*.5)
const TOP=.0175

func supported_pose(p,equipment) -> Transform3D:
	var basis=p.avatar.global_basis.orthonormalized()
	var contact=equipment.palm_contact("left",basis,1,1)
	var at=equipment.world_pose(equipment.chains.left.hand).origin+basis*contact
	var center=at+basis*Vector3(-.145,stock[-1].origin.z+TOP,0.)
	return Transform3D(basis*FLAT,center)

func bind_hands(p,equipment):
	if w==null or not is_instance_valid(bundle) or not carrying(w.c.public,p.peer_id): return
	if not equipment.chains.has("left") or not equipment.palms.has("left"): return
	bundle.global_transform=supported_pose(p,equipment)
	last_contact={"holder":p.peer_id,"position":w.root.to_local(bundle.global_position),"basis":p.avatar.global_basis.orthonormalized()}
	position_planks(w.c.public.five_day.world.get("emergency_boards",{}),false)

# Ease the leading edge out of the pile before turning it upright. Both
# wrists and the final skinned mesh use this curve at the same hold time.
func slat_pose(kit: Transform3D,row: int,amount: float) -> Transform3D:
	var base=kit*stock[row]
	if amount<=0.: return base
	if amount>=1.: return installed[row]
	var into=smoothstep(.37,.96,amount)
	var turn=smoothstep(.27,.855,amount)
	var lift=smoothstep(.0,.38,amount)
	var face: Transform3D=installed[row]
	var at=base.origin.lerp(face.origin,into)
	at+=(base.basis.y*.075+Vector3.UP*.203)*lift*(1.-into)
	# A short compression on the stop. Zero at both ends, including
	# on a loaded full row, and never beyond the measured reveal.
	at-=face.basis.z*.009*sin(PI*smoothstep(.93,1.,amount))
	return Transform3D(base.basis.slerp(face.basis,turn),at)

func rows_in_place(s: Dictionary) -> float:
	if s.get("mode","")=="installed": return float(COUNT)
	var f=w.c.public.five_day
	var hold=f.holds.get("board",{})
	if f.event!="D1-03" or s.get("mode","")!="held" or int(hold.get("actor",0))!=int(s.get("holder",-1)): return 0.
	return clampf(float(hold.get("progress",0))*COUNT/SECONDS,0.,COUNT)

func pushing_pose(p,equipment,rows: float) -> Transform3D:
	var row=mini(COUNT-1,floori(rows))
	var amount=rows-row
	var kit=supported_pose(p,equipment)
	var pose=slat_pose(kit,row,minf(amount,.55))
	# A short push, not a reach all the way to the window. Return to the
	# NEXT painted mark as the previous plank slides into the rail.
	var return_to=kit*stock[mini(COUNT-1,row+1)]
	var back=smoothstep(.515,.983,amount)
	var push=pose.interpolate_with(return_to,back)
	push.origin+=(Vector3.UP*.075-kit.basis.x*.041)*sin(PI*back)
	if row==COUNT-1: push.origin+=Vector3.DOWN*.164*back
	return push

# The action still belongs to the window, but the first leg ends in
# front of the hall cabinet (or at the actual dropped stack).
static func destination(view: Dictionary) -> String:
	var f=view.five_day
	if not f.done.has("window") or f.done.has("board"): return ""
	if f.world.get("emergency_boards",{}).get("mode","") in ["cabinet","ground"]: return KEY
	return ""

func place_target(s: Dictionary):
	if not is_instance_valid(target): return
	parked=[] # A host pickup may refresh the target before the public view changes.
	if s.get("mode","cabinet")=="cabinet":
		target.global_transform=source
		target.set_meta("approach",pickup_at)
		return
	else: target.transform=Transform3D(Basis(Vector3.UP,float(s.get("yaw",0))),Vector3(s.position[0],s.position[1],s.position[2]))
	target.set_meta("approach",target.position-Vector3(0,.65,0))

func position_planks(s: Dictionary,available: bool):
	if not is_instance_valid(bundle): return
	parked=[]
	var f=w.c.public.five_day
	var rows=rows_in_place(s)
	var mode=str(s.get("mode","cabinet"))
	var completed=mode=="installed"
	var layer=4 if available else 0
	if target.collision_layer!=layer: target.collision_layer=layer
	# The solid planks also catch the reticle. An idle stack belongs to
	# the cabinet; installed timber remains solid, not a second pickup.
	var focus=KEY if available else (CABINET if mode=="cabinet" else "")
	for row in COUNT:
		var holder=bundle.get_child(row)
		var amount=clampf(rows-row,0.,1.)
		holder.global_transform=slat_pose(bundle.global_transform,row,amount)
		var free=false
		if completed and window.press.progress>0.:
			free=window.press.removing(row)>0.
			if free: holder.global_transform=window.press.lower(installed[row],row)
		if row==2 and amount>=.98 and not f.branches.get("glass_repaired",false):
			window.press.hitch(holder.global_transform)
		holder.get_node("FrameFasteners").visible=amount>=.98 and not free
		var solid=not free and not f.branches.get("glass_repaired",false) and (completed or s.get("mode","") in ["cabinet","ground"])
		for child in holder.get_children():
			if child is StaticBody3D:
				var solid_layer=1 if solid else 0
				if child.collision_layer!=solid_layer: child.collision_layer=solid_layer
				if child.get_meta("campaign_target","")!=focus: child.set_meta("campaign_target",focus)

func visuals():
	if not is_instance_valid(bundle) or w==null: return
	var f=w.c.public.five_day; var s=f.world.get("emergency_boards",{})
	ensure_hands()
	arrange(f,s)
	sound_of_work(f,s)

func arrange(f: Dictionary,s: Dictionary):
	var mode=s.get("mode","cabinet")
	var available=pickup_ready(f,mode)
	var repaired=f.branches.get("glass_repaired",false)
	var at=s.get("position",[0,0,0])
	var pose=Vector3(at[0],at[1],at[2])
	# The hands and glass press animate independently of the public position.
	# A resting kit, by contrast, should not wake six static bodies every frame.
	var key=[]
	if mode!="held" and (mode!="installed" or window.press.progress<=0.):
		key=[s.get("mode",""),pose,s.get("yaw",0),available,repaired,w.root.global_transform]
		if parked==key:
			if mode=="installed" and not repaired: window.press.hitch(bundle.get_child(2).global_transform)
			return
	bundle.visible=not repaired
	if mode=="held":
		var owner=w.c.game.players.get(int(s.get("holder",0)))
		bundle.visible=bundle.visible and is_instance_valid(owner) and owner.inventory.equipped=="window_boards"
	if mode=="cabinet": bundle.global_transform=source
	elif mode=="ground" or mode=="held":
		bundle.transform=Transform3D(Basis(Vector3.UP,float(s.get("yaw",0))),pose)
		if mode=="held": bundle.basis*=FLAT
	position_planks(s,available); place_target(s)
	parked=key


# This observes host-accepted progress once per presentation, not the
# skeleton update (there can be several of those in one visible frame).
func sound_of_work(f: Dictionary,s: Dictionary):
	var now=float(w.c.public.total_time)
	var held=f.holds.get("board",{})
	var mode=str(s.get("mode",""))
	var working=mode=="held" and f.event=="D1-03" and int(held.get("actor",0))==int(s.get("holder",-1))
	var next=COUNT if mode=="installed" else 0
	if working: next=clampi(floori(float(held.get("progress",0))*COUNT/SECONDS),0,COUNT-1)
	if seated>=0 and next>seated and (working or seated>0):
		var pitch=[.94,1.04,.99,1.06,1.0,.92]
		Sound.play(w.c,bundle.get_child(next-1),"slat_catch",0.,pitch[next-1])
		if next==COUNT: reply_at=now+.58
	seated=next
	if reply_at>=0. and now>=reply_at:
		# Six boards, seven impacts. The last one comes from the
		# far side, when both hands are free. No cue on a restored seal.
		if mode=="installed" and now-reply_at<.35 and bundle.visible:
			Sound.play(w.c,bundle.get_child(2).get_node("OutsideTap"),"slat_reply",0.)
			vibration_at=now
		reply_at=-1.
	if vibration_at>=0.:
		var age=now-vibration_at
		if age<0. or age>.48 or mode!="installed":
			vibration_at=-1.
			joiner.flex(0.)
		else:
			# Ring down from the first push. The end clips don't move.
			joiner.flex(.013*exp(-age*10.)*cos(age*45.))

func restore():
	parked=[]
	seated=-1; reply_at=-1.; vibration_at=-1.; joiner=null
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

extends Node3D
const PadMotion=preload("res://scripts/pad_motion.gd")
## A temporary look at the physical face. The original player stays put:
## both the client and the authority check the same unmodified aim ray.
const Hardware=preload("res://scripts/campaign/field_hardware.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
var game
var panel
var lens: Camera3D
var prior: Camera3D
var active=false
var hover=-1
var exit_at=-1.

func build(g,cabinet):
	game=g; panel=cabinet
	lens=Camera3D.new(); add_child(lens)
	Hardware.include_station_layers(panel,g.world.targets.power.area,panel.global_transform*AABB(Vector3(-8.,-3.,-9.),Vector3(16.,6.,11.)))
	lens.cull_mask=Hardware.HARDWARE; lens.near=.76
	lens.position=Vector3(0,0,1.6)
	lens.fov=51.

func can_work(p) -> bool:
	return game.field_devices.available() and not p.downed and not p.inventory.bag_open and not p.traversing and p.revive_target==0 and game._near(p,"power") and p.aim_target()=="power"

func begin():
	var p=game.local_player
	if active or not is_instance_valid(p) or not p.camera.current or not can_work(p): return
	if game.state.power_done or preload("res://scripts/campaign/safe07_fault.gd").on_grid(game.state): return
	if not game.state.fuses_installed and p.inventory.amount("fuse",p)<1:
		if game.guidance.campaign_facility():
			var route=game.guidance.locate_fuse()
			game.hud.notify(route if not route.is_empty() else "请带着保险丝的同伴来装，或让同伴把保险丝递给你。",4.)
		return
	prior=p.camera
	active=true; hover=-1; exit_at=-1.
	lens.make_current()
	game.pointer.suspend()

func dismiss():
	if not active: return
	active=false; hover=-1
	if lens.current and is_instance_valid(prior) and prior.is_inside_tree(): prior.make_current()
	prior=null
	if game.phase=="playing": game.pointer.resume_from_ui()

func sync(age: float):
	if not active: return
	var p=game.local_player
	if not lens.current or not is_instance_valid(p) or not can_work(p) or not game.pointer.owns_focus():
		dismiss()
		return
	# No trap on finishing, taking the first part to an empty room,
	# being targeted, or switching back to movement.
	var s=game.state
	if s.fuses_installed or p.inventory.amount("fuse",p)>0: exit_at=-1.
	elif exit_at<0.: exit_at=s.elapsed+.58
	if age>1.6 or (exit_at>=0. and s.elapsed>=exit_at) or s.get("grip",{}).get(p.peer_id,0.)>0. or PadMotion.walk().length()>.15:
		dismiss()

func fit():
	var p=game.local_player
	var inv=p.inventory
	if game.state.fuses_installed or inv.amount("fuse",p)<1 or inv.busy(p): return
	if inv.equipped=="fuse": game.request_action("install_fuse")
	else: game.request_action("inventory_equip","fuse")

func pull(i: int):
	var s=game.state
	if not s.fuses_installed or s.power_done or s.elapsed<s.repair_next: return
	game.request_action("repair_digit",str(i+1))

func point(cursor: Vector2) -> int:
	var local=panel.to_local(lens.project_position(cursor,1.49))
	if not game.state.fuses_installed:
		var side=1 if local.x>0. else -1
		if absf(local.x-.393*side)<.096 and absf(local.y+.067)<.317:
			var slot=0 if side<0 else 1
			if slot==int(game.state.get("fuses_inserted",0)): return 3+slot
		return -1
	if local.y<-.367 or local.y>.042 or absf(local.x)>.282: return -1
	return clampi(roundi(local.x/.188)+1,0,2)

func input(event: InputEvent) -> bool:
	if not active: return false
	if not can_work(game.local_player): dismiss(); return false
	if event is InputEventMouseMotion:
		hover=point(event.position)
		return true
	if event is InputEventMouseButton:
		if event.pressed:
			if event.button_index==MOUSE_BUTTON_RIGHT: dismiss()
			elif event.button_index==MOUSE_BUTTON_LEFT:
				hover=point(event.position)
				if hover>=3: fit()
				elif hover>=0: pull(hover)
		return true
	if not event is InputEventKey or not event.pressed: return false
	if event.echo: return true
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_ESCAPE: dismiss(); return true
	if code==KEY_E: fit(); return true
	if code>=KEY_1 and code<=KEY_3:
		hover=-1
		pull(code-KEY_1)
		return true
	# The same key that backs away can open the map or move the player.
	dismiss()
	return false

func cue(h):
	var p=game.local_player
	Prompt.paint(h.canvas,Vector2(59,808),"Esc","后退",false)
	var s=game.state
	if s.fuses_installed and not s.power_done:
		var tip="从左往右看上排灯窗，拨下方同图案的开关　%d / 3"%s.repair_step
		if s.elapsed<s.repair_next:
			tip="跳闸了，等灯条走完再从头拨" if s.repair_step==0 else "等灯条走完再拨下一路"
		Prompt.Ribbon.paint(h.canvas,[["",tip]],824.)
	elif not s.fuses_installed and p.inventory.amount("fuse",p)>0 and not p.inventory.busy(p):
		var slot="A" if int(game.state.get("fuses_inserted",0))==0 else "B"
		Prompt.aim(h.canvas,"E","装入 "+slot+" 槽" if p.inventory.equipped=="fuse" else "拿出保险丝",824.)

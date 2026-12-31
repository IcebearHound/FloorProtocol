extends CharacterBody3D
const Reach=preload("res://scripts/interaction_reach.gd")
const Focus=preload("res://scripts/interaction_focus.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const PadMotion=preload("res://scripts/pad_motion.gd")
const Hearing=preload("res://scripts/player_hearing.gd")
var step_floor_normal=Vector3.UP
var step_supported=false
var campaign_pose_history=PackedVector3Array()
# Owned by this body, never by the room's most recent sender.
var trail_revision=0
var trail_accepted_at=-1.0
var trail_rejected_at=-1.0
var remote_walk=preload("res://scripts/remote_walk.gd").new()
var team_contact=preload("res://scripts/team_contact.gd").new()
var avatar_shadow_model=0
var avatar_shadow_enabled=true
var free_look_presented=false
var study=preload("res://scripts/campaign/eye_focus.gd").new()
var shoulder=preload("res://scripts/campaign/shoulder_check.gd").new()
var perch=preload("res://scripts/campaign/shoulder_pose.gd").new()
var advert=preload("res://scripts/campaign/advert_gaze.gd").new()
var sidestep=preload("res://scripts/campaign/rush_line.gd").new()
var station_latched=false
var turn_phase=1.
var turn_level=0.
const TURN_SECONDS=.21


var dev_flying=false
var dev_noclip=false
var dev_third_person=false
var dev_speed=1.0

var game: Node
var peer_id = 1
var local = false
var role = 0
var skin=""
var home_outfit=0
var lift_riding=false
var traversing=false
var lift_offset=Vector3.ZERO
var camera: Camera3D
var hearing: Hearing
var collider: CollisionShape3D
var lamp: SpotLight3D
var avatar: Node3D
var yaw = 0.0
var pitch = 0.0
const MAX_STAMINA=140.0
var stamina = MAX_STAMINA
var health=100.0
var impact=preload("res://scripts/campaign/impact_hold.gd").new()
var wind_lift={}
var submerged=false
var lost=false
var rail_phase=""

func restrained() -> bool:
	return lost or submerged or not wind_lift.is_empty() or impact.left>0. or (hidden and hide_cabinet.has("hunter"))
var hurt_until=0.0
const Progression=preload("res://scripts/campaign/progression.gd")
func stats() -> Dictionary:
	return game.campaign.public if is_instance_valid(game.campaign) and game.campaign.enabled else {}
func max_stamina() -> float: return Progression.stamina(stats())
func stamina_limit() -> float:
	if is_instance_valid(game.campaign) and game.campaign.active:
		return max_stamina()*game.campaign.Nutrition.stamina_factor(game.campaign.public,peer_id)
	return max_stamina()
func max_health() -> float: return Progression.health(stats())
func speed_multiplier() -> float: return Progression.speed(stats())
const SPRINT_REARM=0.32
var sprint_exhausted=false
var stance=preload("res://scripts/low_stance.gd").new()
var pace=preload("res://scripts/steady_run.gd").new()
var crouching = false
var badge = false
var storage_q=false
var badge_until=0.0
var captured = false
var position_revision=0
var death_until=0.0
var death_source=Vector3.ZERO
var death_started=0.0
var death_actor="characters/employee"
var death_style="grab"
var death_serial=0
var execution=preload("res://scripts/execution_view.gd").new()
var execution_prewarm=0.0
# A full meter spends one alarm, not one per tick. Re-arm on the actual
# reduction (e.g. coffee followed by a noise violation in the same tick).
var exposure_spent=false
var exposure_retry_at=0.
var exposure_resume_until=0.
var exposure=0.0:
	set(value):
		exposure=value
		if value<100.:
			exposure_spent=false
			exposure_retry_at=0.
var battery = 100.0
var flashlight = true
var stationary_monitor = false
var monitor = false:
	set(value):
		monitor=value
		# Knockdown, capture and forced UI changes all end the desk session.
		if not value: stationary_monitor=false
var channel = 0
var bob = 0.0
var foot_clock = 0.0
var soles=preload("res://scripts/shoe_contact.gd").new()
var lungs=preload("res://scripts/after_run.gd").new()
var target_pos = Vector3.ZERO
var target_yaw = 0.0
var last_safe = Vector3.ZERO
var task_target = ""
var task_hold = false
var last_packet = 0.0
var hold_progress = 0.0
var hold_key=""
var gate_inside = false
var rule_grace = 0.0
var name_tag = "员工"
var storage_key=""
var storage_serial=0
var inventory=preload("res://scripts/inventory.gd").new()
var presented_action=-1
var interaction_clock=0.0
var tool_charges: int:
	get: return int(inventory.counts.tool)
	set(value): inventory.counts.tool=maxi(0,value)
var current_violation = ""
var quiet_rule=preload("res://scripts/facility_quiet.gd").new()
var supplies: Dictionary:
	get: return inventory.counts
	set(value): inventory.counts.merge(value,true)
var hide_pressure=0.0
var hide_check_after=0.0
var hidden=false
var hide_key=""
var hide_return=Vector3.ZERO
var hide_yaw=0.0
var hide_witnessed=false
var hide_cabinet={}
var hide_look=Vector2.ZERO
var detector: bool:
	get: return inventory.counts.detector>0
	set(value): inventory.counts.detector=1 if value else 0
var emf_signal=0
var emf_until=0.0
var coffee_until=0.0
var gaze=0.0
var safe_until=0.0
var focus_blocked=false
var held_light: Node3D
var held_detector: Node3D
var held_arms: Node3D
var arm_motion=preload("res://scripts/view_arms.gd").new()
var downed=false
var rescue_left=120.
var release_progress=0.
var recall_dials=[]
func fully_dead() -> bool:
	return downed and rescue_left<=0.

var revive_target=0
var revive_progress=0.0
# -1: no offer; 0..3: last pulse answered during a voluntary life transfer.
var revive_echo=-1
var down_blend=0.0
var fall_angle=0.0
var fall_set=false
var held_item=preload("res://scripts/held_item_state.gd").new()
var view_running=false
const JUMP_SPEED=6.7
const GRAVITY=18.0
var grounded=true
var shoulder_turn=false
var rail_heading=INF
var jump_buffer=0.0
var jump_handled_frame=-1
var ground_grace=0.0
var equipment: SkeletonModifier3D
var motion_guard=preload("res://scripts/player_motion_guard.gd").new()

func build():
	name = "Employee_%s" % peer_id
	collision_layer = 2
	collision_mask = 9
	floor_snap_length = .3
	collider=CollisionShape3D.new()
	var capsule=CapsuleShape3D.new()
	capsule.radius=.27
	capsule.height=1.72
	collider.shape=capsule
	collider.position.y=.88
	add_child(collider)
	avatar=load("res://scripts/staff_avatar.gd").new()
	add_child(avatar)
	avatar.drives_view=local
	avatar.build(false,role,skin)
	# StaffAvatar is +Z forward; the player camera and movement use -Z.
	avatar.rotation.y=PI
	avatar.visible=not local
	build_equipment()
	if local:
		camera=Camera3D.new()
		camera.position.y=1.64
		camera.fov=game.walking_fov
		camera.near=.06
		camera.far=75
		add_child(camera)
		camera.current=true
		hearing=Hearing.new()
		add_child(hearing)
		lamp=SpotLight3D.new()
		lamp.position=Vector3(.15,-.14,-.10)
		lamp.spot_range=19
		lamp.spot_angle=38
		lamp.shadow_enabled=true
		preload("res://scripts/campaign/inspection_light.gd").focus(lamp)
		lamp.light_volumetric_fog_energy=.35
		lamp.light_cull_mask=1
		camera.add_child(lamp)
		arm_motion.build(self)
	last_safe=position
	target_pos=position

func prepare_viewmodel(node: Node):
	if node is GeometryInstance3D:
		preload("res://scripts/render_layers.gd").set_mask(node,2)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	for child in node.get_children(): prepare_viewmodel(child)

func free_remote_walk() -> bool:
	if lost or rail_phase!="" or not wind_lift.is_empty(): return false
	if perch.active() and perch.rider: return false
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.medical_care.rest.poses.has(peer_id): return false
	return not (hidden or captured or downed or traversing or lift_riding or death_until>game.state.get("elapsed",0)) and (collision_mask==9 or (collision_mask & Passage.BITS)!=0)

func _process(delta):
	# Compute the range from the final local camera for this render. The
	# train, lift, hiding and remote-view branches can skip walking physics.
	if local and is_instance_valid(camera):
		var view_far=preload("res://scripts/campaign/campaign_space.gd").view_distance(game.campaign,camera)
		if camera.far!=view_far: camera.far=view_far
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.air.pose(self,delta): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.furniture.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.fence_vault.sessions.has(peer_id): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.rides.riders.has(peer_id):
		game.campaign.rides.Rider.render(self,game.campaign.rides.riders[peer_id])
		return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.evacuation.ride.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.medical_care.rest.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.refuge.breach.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.hatch_struggle.escape.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.night.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.pizza.pose(self): return
	# The sleep shot temporarily parents the avatar to world space. The
	# downed-body offset below is local: zero would send a sleeper to (0,0,0)
	# between every physics update and the next rendered frame.
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.life_view.pose(self): return
	update_avatar_shadows()
	down_blend=move_toward(down_blend,1.0 if downed else 0.0,delta*2.5)
	var fallen=smoothstep(0,1,down_blend)
	var avatar_rotation=avatar.rotation
	if wind_lift.is_empty(): avatar_rotation.z=PI*.5*fallen
	if fall_set: avatar_rotation.y=PI+fall_angle*fallen
	if not downed and down_blend==0: fall_set=false; fall_angle=0.
	var route=game.campaign.five_day.evacuation.route if is_instance_valid(game.campaign) and game.campaign.active else null
	var partner=route.pair.partner(self) if route else null
	var on_rail=route!=null and route.solo_rail(self) and not downed
	if on_rail or is_finite(rail_heading):
		# Turn the chest into the grip, not the camera. The capsule and
		# mouse retain their normal look heading even on a full look back.
		if not is_finite(rail_heading): rail_heading=rotation.y+PI
		var goal=-PI*.5 if on_rail else rotation.y+PI
		rail_heading=rotate_toward(rail_heading,goal,delta*9.)
		if downed or partner or (not on_rail and absf(angle_difference(rail_heading,goal))<.001):
			rail_heading=INF
			if not downed: avatar_rotation.y=PI
		else: avatar_rotation.y=rail_heading-rotation.y
	if partner or shoulder_turn:
		avatar_rotation.y=route.pair.heading(self,partner)-rotation.y if partner else PI
		shoulder_turn=partner!=null
	if avatar.rotation!=avatar_rotation: avatar.rotation=avatar_rotation
	# The rig already faces +Z (half turn from the camera). Rolling it
	# sideways puts its head on local +X. Centre the curled body on the
	# rescue test point instead of pushing it through the closest wall.
	var avatar_position=Vector3(-.34,.254,.17).rotated(Vector3.UP,fall_angle*fallen)*fallen
	if not local and not remote_walk.samples.is_empty():
		if not free_remote_walk() or remote_walk.latest().distance_squared_to(target_pos)>2.25:
			remote_walk.reset()
		else:
			remote_walk.advance(delta)
			if not remote_walk.samples.is_empty():
				# Only the visible skeleton lags. The accepted capsule, eye ray
				# and interaction range stay at their simulation coordinates.
				avatar_position+=basis.inverse()*(remote_walk.shown-position)
	if avatar.position!=avatar_position: avatar.position=avatar_position
	if not local and route and is_instance_valid(route.passage.gallery):
		route.passage.gallery.present_mate(route,self)
	if perch.active() or perch.amount>0.:
		perch.render(self,delta)
		if perch.active(): return
	held_item.update(self,delta)
	update_action_presentation(delta)
	if local and is_instance_valid(held_arms):
		execution.player=self
		if death_until>game.state.get("elapsed",0):
			execution.update(delta)
		elif captured:
			execution.stop(); arm_motion.conceal()
		else:
			execution.stop()
			arm_motion.update(delta,view_running,Vector2(velocity.x,velocity.z).length())
			execution_prewarm-=delta
			if execution_prewarm<=0 and game.phase=="playing":
				execution_prewarm=.8
				var nearest=6.0; var key=""
				for m in game.state.get("monsters",[]):
					var distance=position.distance_to(m.pos)
					if distance<nearest: nearest=distance; key=m.key
				if game.state.get("mimic_active",false) and position.distance_to(game.state.mimic)<nearest: key=game.world.mimic.appearance
				if key!="": execution.prepare(self,key)

func update_avatar_shadows():
	if not local or not is_instance_valid(avatar.model): return
	var c=game.campaign
	var enabled=dev_third_person or not (is_instance_valid(c) and c.active and c.Layout.active(c)) or c.rides.riders.has(peer_id)
	if avatar_shadow_model==avatar.model.get_instance_id() and avatar_shadow_enabled==enabled: return
	avatar_shadow_model=avatar.model.get_instance_id(); avatar_shadow_enabled=enabled
	# The first-person body is camera-masked, but its animated shadow invalidates
	# the entire district sun atlas each frame. Other players keep full shadows;
	# the local body stays animated and visible to optical/third-person views.
	for mesh in avatar.find_children("*","MeshInstance3D",true,false):
		if not mesh.has_meta("original_avatar_shadow"): mesh.set_meta("original_avatar_shadow",mesh.cast_shadow)
		mesh.cast_shadow=mesh.get_meta("original_avatar_shadow") if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update_action_presentation(delta: float):
	if game.phase!="playing": return
	if not is_instance_valid(equipment): build_equipment()
	if is_instance_valid(equipment) and held_item.current=="flashlight":
		preload("res://scripts/campaign/inspection_light.gd").indicate(equipment.items.flashlight,effective_flashlight())
	var elapsed=game.state.get("elapsed",0)
	if death_until>elapsed or captured: return
	if inventory.serial!=presented_action:
		presented_action=inventory.serial
		if inventory.busy(self):
			avatar.play_action(inventory.action,maxf(.05,inventory.action_until-elapsed))
			var key={"bag":"cloth","equip":"switch","battery":"battery_insert","aid":"bandage","lure":"recorder_arm","scan":"scanner","tool":"switch","interact":"cloth"}.get(inventory.action,"")
			if key!="":
				if local: game.sound.effect(key,-22)
				else: game.sound.spatial(key,position+Vector3.UP,-24)
	if inventory.bag_open and not inventory.busy(self): avatar.locomotion="bag_hold"
	interaction_clock-=delta
	if hold_progress>0 and interaction_clock<=0:
		interaction_clock=.65
		if local: game.sound.effect("work",-28)
		else: game.sound.spatial("work",position+Vector3.UP,-25)
	elif hold_progress<=0: interaction_clock=0

func build_equipment():
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("player equipment")
	var rigs=[]; avatar.Motion.find_rigs(avatar.model,rigs)
	if rigs.is_empty(): return
	equipment=load("res://scripts/actor_equipment.gd").new(); rigs[0].add_child(equipment); equipment.build(self,rigs[0])
	if local and is_instance_valid(game.campaign) and game.campaign.active:
		game.campaign.mesh_layers(avatar,4)
	avatar_shadow_model=0; update_avatar_shadows()
	trace.mark("build")

func carrying_cargo() -> bool:
	if is_instance_valid(game.campaign) and game.campaign.active and inventory.equipped not in ["parcel","water_cargo","window_boards","contaminated_parcel","evac_toolbox"]: return false
	if is_instance_valid(game.campaign) and game.campaign.active and preload("res://scripts/campaign/five_day_emergency_boards.gd").carrying(game.campaign.public,peer_id): return true
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.enabled() and game.campaign.five_day.evacuation.route.carrying(game.campaign.public,peer_id): return true
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.night.carrying(peer_id): return true
	if game.state.get("case_carrier",0)==peer_id: return true
	return is_instance_valid(game.campaign) and game.campaign.active and game.campaign.Household.carrying(game.campaign.public,peer_id)

func update_locomotion():
	var speed=Vector2(velocity.x,velocity.z).length()
	if not local and not remote_walk.samples.is_empty() and free_remote_walk(): speed=remote_walk.speed
	avatar.moving=speed>.2
	avatar.locomotion="hide_crouch" if hidden and hide_cabinet.get("crouched",false) else "hide" if hidden else "jump" if not grounded else "bag_hold" if inventory.bag_open else "interact" if hold_progress>0 else "crouch" if crouching else "carry" if carrying_cargo() else "run" if speed>3.2 else "walk" if avatar.moving else "idle"
	if is_instance_valid(game.campaign) and game.campaign.active:
		avatar.locomotion=game.campaign.five_day.wound_visuals.locomotion(self,avatar.locomotion)
	if hidden and not hide_cabinet.is_empty():
		var phase=str(hide_cabinet.get("phase","inside"))
		avatar.locomotion="hurt" if phase in ["drag","blow"] else "interact" if phase in ["enter_open","exit_open"] else "crouch" if phase in ["enter","exit"] else "hide_crouch" if hide_cabinet.get("crouched",false) else "hide"

func _exit_tree():
	if local and advert.active: advert.release()
	if local and is_instance_valid(held_arms): arm_motion.dispose()

func effective_flashlight() -> bool:
	return flashlight and held_item.beam_allowed() and held_item.desired(self)=="flashlight"

func free_for_torch() -> bool:
	if not local or inventory.equipped!="none" or inventory.bag_open: return false
	if hidden or captured or monitor or traversing or downed or revive_target!=0: return false
	if inventory.busy(self) and inventory.action!="equip": return false
	return held_item.desired(self)=="none" and not carrying_cargo()

# The closed phone remains in hand after leaving a facility route or call.
# F can pocket that phone only; other equipment still needs a deliberate swap.
func pocket_for_torch() -> bool:
	if not local or inventory.equipped!="phone" or not can_pivot(): return false
	if traversing or revive_target!=0 or not hold_key.is_empty() or carrying_cargo(): return false
	if inventory.busy(self) and inventory.action!="equip": return false
	return held_item.desired(self)=="phone" and inventory.available("flashlight",self)

func toggle_flashlight(from_bag=false):
	if downed or revive_target!=0: return
	var c=game.campaign
	if carrying_cargo() or (is_instance_valid(c) and c.active and c.nutrition_view.effects.has(peer_id)):
		if local and is_instance_valid(c): c.message("双手正被占用，请先放下物品或完成当前动作。")
		return
	if inventory.amount("flashlight",self)<=0:
		if local: game.hud.notify("背包里没有手电筒。可到便利店购买。",3)
		return
	# Always use the real equip request; the lens stays dark until the
	# physical raise completes and the host has accepted ownership.
	if pocket_for_torch():
		c.campaign_inventory.equip("flashlight")
		flashlight=true
		return
	if free_for_torch():
		if is_instance_valid(c) and c.active: c.campaign_inventory.equip("flashlight")
		else: game.request_action("inventory_equip","flashlight")
		flashlight=true
		return
	# A guest may still see the previous open-bag snapshot on this frame.
	var closing=from_bag and inventory.bag_open and inventory.equipped=="flashlight" and not game.hud.backpack.visible
	if not closing and held_item.desired(self)!="flashlight":
		if local: game.hud.notify("手上有东西。用快捷栏切换到手电，或先收起物品再按 F。",3)
		return
	flashlight=not flashlight

func _unhandled_input(event):
	if restrained(): return
	if captured or not local or not game.pointer.owns_focus() or game.phase != "playing" or death_until>game.state.get("elapsed",0): return
	if not recall_dials.is_empty(): return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		screen_look(event.screen_relative)
	if downed: return
	if is_instance_valid(game.campaign) and game.campaign.active:
		if event.is_action_pressed("flashlight") and not game.ui_block: toggle_flashlight()
		return
	if event.is_action_pressed("left") or event.is_action_pressed("right"):
		try_sidestep(-1 if event.is_action_pressed("left") else 1)
	var pivot=event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_C
	if pivot and can_pivot():
		if turn_phase==1.:
			turn_phase=0.
			turn_level=-pitch
		get_viewport().set_input_as_handled()
		return
	if not game.ui_block and event.is_action_pressed("flashlight"):
		toggle_flashlight()
		game.sound.effect("switch",-25)
	if event.is_action_pressed("terminal") and not game.ui_block and not captured:
		game.toggle_monitor()
	if event.is_action_pressed("rules") and not monitor and not game.ui_block:
		game.hud.toggle_rules()
	if game.hud.rules_visible and not game.ui_block:
		if event.is_action_pressed("camera_1"): game.hud.journal_page=0
		if event.is_action_pressed("camera_2"): game.hud.journal_page=1
	if monitor and not game.ui_block:
		var radar=game.hud.monitor_panel.radar_mode
		if event is InputEventKey and event.pressed and not event.echo:
			var monitor_action={KEY_C:"monitor_reveal" if radar else "monitor_purge",KEY_Q:"monitor_alert",KEY_T:"monitor_task",KEY_SPACE:"monitor_lure"}.get(event.physical_keycode if event.physical_keycode!=0 else event.keycode,"")
			if monitor_action!="": game.request_action(monitor_action,str(channel)+(":radar" if monitor_action=="monitor_alert" and radar else ""))
		for i in range(8):
			if event.is_action_pressed("camera_%s" % (i+1)):
				channel=i
				game.sound.ui("tab")
		if event.is_action_pressed("verify"):
			game.request_action("monitor_scan" if radar else "verify",str(channel))

func try_sidestep(direction: int):
	if not local or not can_pivot() or death_until>game.state.get("elapsed",0): return
	var warning=preload("res://scripts/pursuit_cue.gd").mark(game,self)
	if direction in warning.get("options",[]): sidestep.start(self,direction)

func can_pivot() -> bool:
	if restrained(): return false
	return not monitor and not hidden and not downed and not captured and not game.ui_block and not game.hud.rules_visible and game.hud.modal.is_empty() and (not inventory.bag_open or game.hud.grabbed()) and game.pointer.gameplay() and game.guidance.campaign_facility()

func step_pivot(delta: float):
	if not can_pivot():
		turn_phase=1.
		return
	# Apply increments, not an aim lock: mouse corrections survive the turn.
	var t=smoothstep(0.,1.,turn_phase)
	turn_phase=minf(1.,turn_phase+delta/TURN_SECONDS)
	var part=smoothstep(0.,1.,turn_phase)-t
	yaw+=PI*part
	pitch=clampf(pitch+turn_level*part,-1.4,1.4)

# One physical-pixel conversion shared by free look, the phone and the
# cabinet slot. Scripted camera moves and UI dragging are not mouse input.
func screen_look(motion: Vector2):
	if game.invert_y: motion.y=-motion.y
	if rail_phase!="":
		if not downed and not revive_target: game.campaign.five_day.evacuation.journey.turn(motion*game.sensitivity)
		return
	if lost:
		game.campaign.five_day.air.lost.turn(motion*game.sensitivity)
		return
	if restrained(): return
	if not hidden: apply_mouse_look(motion)
	elif not hide_cabinet.is_empty():
		hide_look=(hide_look-motion*game.sensitivity).clamp(Vector2(-.44,-.26),Vector2(.44,.26))

func slap_stunned() -> bool:
	return local and is_instance_valid(game.campaign) and game.campaign.active and game.campaign.slap.stunned(game.campaign,peer_id)

func alley_locked() -> bool:
	var c=game.campaign
	return local and is_instance_valid(c) and c.active and c.five_day.alley.locked(c.public,peer_id)

func apply_mouse_look(motion: Vector2):
	if advert.active or slap_stunned() or alley_locked(): return
	if restrained(): return
	# The seated view temporarily faces the locked door. Never accumulate
	# mouse travel to be applied all at once on standing up.
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.medical_care.rest.holding(): return
	if shoulder.applied and not game.ui_block:
		shoulder.aim(self,motion); return
	# Unscaled screen pixels preserve sensitivity when canvas stretch changes.
	var gain=game.sensitivity*study.scale
	yaw-=motion.x*gain
	pitch=clampf(pitch-motion.y*gain,-1.40,1.40)
	# Present ordinary free look immediately, between fixed physics ticks.
	# Capsule heading/movement and scripted traversal poses retain their owner.
	if free_look_presented and not downed and not traversing and not dev_third_person and not dev_flying and not monitor and not lift_riding and camera.current and not game.ui_block:
		camera.rotation.x=pitch
		camera.rotation.y=wrapf(yaw-rotation.y,-PI,PI)

func face_yaw(angle: float):
	# CharacterBody movement materializes its transform through the physics
	# server. Repeated Euler edits preserve accumulated scale roundoff over
	# a long session; the player's capsule is always upright and unit sized.
	var next=Basis(Vector3.UP,angle)
	if basis!=next: basis=next

# Sample at the temple, backpack and folded boots only on impact. Turn
# the visual pose, not the downed player's camera or the aid contact.
func choose_fall_angle() -> float:
	var origin=global_position+Vector3.UP*.31
	var best=0.
	var penalty=INF
	for turn in [0,1,-1,2,-2,3,-3,4]:
		var angle=turn*PI*.25
		var frame=global_basis*Basis(Vector3.UP,angle)
		var blocked=0
		for probe in [Vector3(1.15,0,.14),Vector3(.74,0,.54),Vector3(.4,0,-.37),Vector3(-.72,0,-.68),Vector3(-.85,0,.12)]:
			if not game.clear_line(origin,origin+frame*probe): blocked+=4 if probe.x>1 else 1
		if blocked==0: return angle
		if blocked<penalty: penalty=blocked; best=angle
	return best

func _physics_process(delta):
	if local and advert.active: advert.unwind(self)
	if not local and not remote_walk.samples.is_empty() and not free_remote_walk(): remote_walk.reset()
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.rides.riders.has(peer_id): return
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if get_meta("profile_player_physics",false) else null
	if local and (study.held or study.phase>0.): study.unwind(self)
	free_look_presented=false
	if local:
		shoulder.unwind(self)
		if pace.latched or pace.seconds>0.:
			if game.ui_block or not game.pointer.gameplay() or downed or hidden or captured or traversing or lift_riding: pace.reset()
	if game.solo_clock_held() or game.facility_paused(): return
	# The shared pressure front owns both the sweep and the camera until contact.
	if not wind_lift.is_empty(): return
	# The body stays at its doorway/seat. Only the branch accepts steps.
	if rail_phase!="":
		velocity=Vector3.ZERO
		if local: consume_jump()
		return
	if local and turn_phase<1. and not restrained(): step_pivot(delta)
	if (perch.active() or perch.amount>0.) and perch.physics(self,delta): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.furniture.pose(self,delta): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.medical_care.rest.pose(self,delta): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.refuge.breach.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.hatch_struggle.escape.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.night.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.pizza.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.life_view.pose(self): return
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.fence_vault.pose(self): return
	if game.phase=="playing" and is_instance_valid(game.world) and game.world.depth and not game.campaign.active and preload("res://scripts/campaign/safe07_freight.gd").ride(self): return
	if trace: trace.mark("player/pose_guards")
	if restrained() and not downed and not captured and not hidden and not traversing and not lift_riding and (local or game.authority):
		# Keep gravity and an existing crouch. No steering, buffered jump,
		# raw stick, side-step or camera updates during a physical hit.
		velocity.x=0.; velocity.z=0.
		if not has_floor_support():
			step_vertical(delta,false,false)
			move_and_slide()
			grounded=is_on_floor()
		target_pos=position
		avatar.moving=false
		if local: consume_jump()
		return
	# Clamp before mode-specific early returns (monitor, hiding, ladders, lifts).
	if local: update_stamina(0.0,false)
	if downed:
		velocity=Vector3.ZERO; avatar.moving=false; avatar.locomotion="seated"
		if not local: position=target_pos; avatar.visible=true
		else:
			camera.position.y=lerpf(1.64,.40,down_blend); camera.rotation=Vector3(pitch,yaw-rotation.y,0); lamp.visible=false; arm_motion.conceal()
		if not fall_set:
			fall_angle=choose_fall_angle(); fall_set=true
		return
	if local and dev_flying and is_instance_valid(game.campaign) and game.campaign.enabled and not (hidden or captured or traversing or lift_riding or death_until>game.state.elapsed):
		debug_flight(delta); return
	if not local:
		var next_position=position.lerp(target_pos,minf(1.0,delta*16.0))
		var held_speed=INF
		if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.enabled():
			held_speed=game.campaign.five_day.invitation.speed(peer_id)*speed_multiplier()
		if is_finite(held_speed):
			# Drive the original receiving capsule through the same swept steps
			# as local movement, rather than replaying an accepted packet jump.
			var before=position; var motion=next_position-position
			var bounded=Vector2(motion.x,motion.z).limit_length(maxf(0.0,held_speed)*delta)
			velocity=Vector3(bounded.x,motion.y,bounded.y)/maxf(delta,.001)
			move_with_steps(delta)
			var actual=(position-before)/maxf(delta,.001)
			velocity.x=actual.x; velocity.z=actual.z; grounded=has_floor_support()
		else: position=next_position
		face_yaw(lerp_angle(rotation.y,target_yaw,minf(1.0,delta*16.0)))
		update_locomotion()
		if traversing and is_instance_valid(game.campaign) and game.campaign.active:
			var drain=game.campaign.access.drain(self)
			if drain: drain.pose(self)
		avatar.visible=not captured and (not is_instance_valid(game.spectator) or not game.spectator.active or game.spectator.target_id!=peer_id)
		if death_until>game.state.get("elapsed",0): avatar.play_action("death",death_until-game.state.elapsed)
		elif is_instance_valid(game.campaign) and game.campaign.active: soles.peer(self,game.campaign)
		return
	if captured:
		velocity=Vector3.ZERO; lamp.visible=false; arm_motion.conceal(); return
	if traversing:
		if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.evacuation.ride.pose(self):
			if local: study.apply(self,delta,false)
			return
		velocity=Vector3.ZERO
		if local:
			game.campaign.access.local_input(self,delta)
			if not game.authority: position=position.lerp(target_pos,minf(1.0,delta*20.0))
			lamp.visible=false
			var drain=game.campaign.access.drain(self)
			if drain:
				drain.pose(self)
				return
			face_yaw(yaw)
			camera.rotation=Vector3(pitch,0,0); camera.position=Vector3(0,1.64,0)
			arm_motion.conceal()
		return
	if hidden:
		velocity=Vector3.ZERO
		if hide_cabinet.is_empty(): yaw=hide_yaw
		face_yaw(yaw); update_locomotion()
		camera.rotation=Vector3(hide_look.y,hide_look.x,0)
		camera.position=Vector3(lerpf(camera.position.x,float(hide_cabinet.get("lean",0)),minf(1,delta*6)),lerpf(camera.position.y,float(hide_cabinet.get("eye",1.35)),minf(1,delta*6)),0)
		camera.near=.015; camera.fov=lerpf(camera.fov,65.0,minf(1,delta*6))
		if hide_cabinet.has("hunter") and hide_cabinet.phase not in ["enter_open","enter","close"]:
			preload("res://scripts/campaign/cabinet_pull.gd").view(self)
		camera.cull_mask=1048571
		arm_motion.conceal(); lamp.visible=false
		return
	if lift_riding:
		var lift=game.campaign.elevator
		var can_walk=game.pointer.gameplay() and not game.ui_block
		var walk_input=PadMotion.walk() if can_walk else Vector2.ZERO
		if can_walk and game.players.size()>1 and not game.campaign.paused and not game.campaign.failure:
			var walk=walk_input.rotated(-yaw)*lift.WALK_SPEED
			walk_input=team_contact.resolve(self,walk,walk,delta).rotated(yaw)/lift.WALK_SPEED
		lift.move_passenger(self,walk_input,delta)
		face_yaw(yaw); camera.rotation=Vector3(pitch,0,0); camera.position=Vector3(0,1.64,0); camera.cull_mask=1048571
		lamp.visible=effective_flashlight(); arm_motion.update(delta,false,walk_input.length()); update_locomotion(); return
	if not is_equal_approx(camera.near,.06): camera.near=.06
	if camera.position.x!=0: camera.position.x=0
	var view_mask=1048571 if is_instance_valid(game.campaign) and game.campaign.enabled else 1048575
	if collision_mask & Passage.BITS:
		view_mask=(collision_mask>>6)|2
		lamp.light_cull_mask=view_mask & ~2
	elif lamp.light_cull_mask & Passage.VIEW: lamp.light_cull_mask=1
	if camera.cull_mask!=view_mask: camera.cull_mask=view_mask
	if death_until>game.state.get("elapsed",0):
		velocity=Vector3.ZERO; lamp.visible=false
		return
	var stunned=slap_stunned()
	var locked_on=alley_locked()
	if locked_on: game.campaign.five_day.alley.face_runner(self,delta)
	free_look_presented=not (stunned or locked_on)
	face_yaw(yaw)
	if stunned or locked_on:
		shoulder.reset()
		study.reset()
		pace.reset()
	var view_rotation=Vector3(pitch,0,0)+game.campaign.slap.palm.kick() if stunned else shoulder.step(self,delta)
	if camera.rotation!=view_rotation: camera.rotation=view_rotation
	if trace: trace.mark("player/mode_camera")
	var can_move = (game.pointer.gameplay() or (game.pointer.owns_focus() and monitor)) and game.phase=="playing" and not game.ui_block and not captured and death_until<=game.state.get("elapsed",0) and not hidden
	if stunned or locked_on or not recall_dials.is_empty() or advert.active or (monitor and stationary_monitor) or game.hud.rules_visible: can_move=false
	if is_instance_valid(game.campaign) and game.campaign.active and (game.campaign.paused or game.campaign.failure): can_move=false
	var route=game.campaign.five_day.evacuation.route if can_move and not monitor and is_instance_valid(game.campaign) and game.campaign.active else null
	var guided=route!=null and route.solo_rail(self)
	var partner=route.pair.partner(self) if route else null
	crouching=stance.wants(self,can_move,guided,partner!=null or perch.active())
	var asking_badge=Input.is_action_pressed("badge")
	if not asking_badge: storage_q=false
	badge = can_move and not monitor and inventory.available("badge",self) and ((asking_badge and not storage_q) or game.state.get("elapsed",0)<badge_until)
	var input = PadMotion.walk() if can_move else Vector2.ZERO
	var request_run=pace.wants(game.tap_to_run,can_move and not crouching and not monitor and not badge,input,delta)
	var run=request_run and not sprint_exhausted and stamina>0
	var speed = 5.0 if run else 2.85
	if crouching: speed=1.45
	if monitor or badge: speed=minf(speed,1.75)
	var working=inventory.busy(self)
	if working: speed=minf(speed,1.65); run=false
	if game.state.get("case_carrier",0)==peer_id:
		speed=minf(speed,2.3)
		run=false
	var loaded=carrying_cargo()
	if loaded:
		speed=minf(speed,2.85); run=false
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.enabled(): speed=minf(speed,game.campaign.five_day.evacuation.route.speed(peer_id))
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.enabled(): speed=minf(speed,game.campaign.five_day.invitation.speed(peer_id))
	# Carrying or escorting someone below walking speed is not a sprint.
	if pace.latched and (loaded or working or (request_run and speed<=2.85 and (not sprint_exhausted or speed<2.85))): pace.reset()
	run=run and speed>2.85
	if study.phase>0. and not (run or guided or partner or loaded or working or badge or monitor):
		speed*=study.footing()
	speed*=speed_multiplier()*dev_speed
	var dir=transform.basis*Vector3(input.x,0,input.y)
	var planar=Vector2(velocity.x,velocity.z)
	var desired=Vector2(dir.x,dir.z)*speed
	var free_stride=can_move and not guided and partner==null
	if guided: desired=route.along_rail(self,input)*speed
	elif partner: desired=route.pair.steer(self,partner,input.y)*speed
	if can_move and not monitor and is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.hold_event in ["D2-03","D3-02","D3-04"]:
		var shift=game.campaign.five_day
		var follow=Vector2.INF
		match shift.hold_event:
			"D2-03": follow=shift.fuel.follow_grip(self,input)
			"D3-02": follow=shift.clinic.follow_grip(self,input,delta)
			"D3-04": follow=shift.camp.follow_grip(self,input,delta)
		if follow.is_finite():
			desired=follow; run=false; pace.reset(); free_stride=false
	var horizontal_velocity=steer(planar,desired,delta)
	if sidestep.active(self):
		horizontal_velocity=sidestep.motion
		desired=horizontal_velocity
		run=true
		if game.head_bob: camera.rotation.z=sidestep.lean(self)
	# Only steer our own feet. The occupied lip, stair sweep and world
	# collisions still have the last word, including on passive pushes.
	if free_stride and game.players.size()>1:
		horizontal_velocity=team_contact.resolve(self,horizontal_velocity,desired,delta)
	if is_instance_valid(game.campaign) and game.campaign.active and not game.campaign.access.riders.is_empty():
		horizontal_velocity=game.campaign.access.guard_lip(self,horizontal_velocity,delta)
	if stunned or locked_on: horizontal_velocity=Vector2.ZERO
	velocity.x=horizontal_velocity.x; velocity.z=horizontal_velocity.y
	var skill_block=perch.active() or guided or partner!=null or (is_instance_valid(game.campaign) and game.campaign.active and game.campaign.five_day.skill_checks.jump_blocked())
	if trace: trace.mark("player/input_velocity")
	step_vertical(delta,can_move and not monitor and not inventory.bag_open and not inventory.busy(self) and not skill_block,can_move and not skill_block and jump_pressed())
	if trace: trace.mark("player/vertical")
	var foot_start=global_position
	var supported_before=grounded
	var fall_velocity=velocity.y
	if game.phase=="playing":
		if dev_noclip:
			velocity.y=0
			position+=velocity*delta
		else: move_with_steps(delta)
	if trace: trace.mark("player/collision")
	grounded=has_floor_support(); update_locomotion()
	if is_instance_valid(game.campaign) and game.campaign.active and not game.authority:
		if not campaign_pose_history.is_empty() and campaign_pose_history[-1].distance_to(position)>1: campaign_pose_history.clear()
		campaign_pose_history.append(position)
		if campaign_pose_history.size()>32: campaign_pose_history.remove_at(0)
	# A closed door should not drain the burst or pump the lens.
	run=run and Vector2(velocity.x,velocity.z).length_squared()>.25
	var travel=Vector2(global_position.x-foot_start.x,global_position.z-foot_start.z).length()
	pace.advance(self,delta,run,travel,input.y<-.55)
	update_stamina(delta,run)
	if trace: trace.mark("player/post_motion")
	var horizontal=Vector2(velocity.x,velocity.z).length()
	if is_instance_valid(game.campaign) and game.campaign.active:
		if grounded and horizontal>.2: bob+=travel*2.7
		soles.local(self,game.campaign,travel,fall_velocity,run)
		lungs.contact(self,game.campaign,delta,run,travel)
	elif horizontal>.2 and has_floor_support():
		bob+=delta*horizontal*2.7
		foot_clock+=delta
		if foot_clock > (.34 if run else .53 if not crouching else .85):
			foot_clock=0
			var sample="step_metal" if game.world.layout.at(position).id in ["pump","power","dense"] else "step"
			game.sound.effect(sample,-23 if not crouching else -33,randf_range(.94,1.07))
	else: foot_clock=.2
	var target_height=1.04 if crouching else 1.64
	if is_instance_valid(game.campaign) and game.campaign.active:
		var gate=game.campaign.five_day.camp
		if gate.operating(peer_id)=="survivor": target_height=lerpf(1.218,1.64,gate.rise)
	var lean=Vector3.ZERO
	if game.head_bob and not (crouching or dev_third_person or monitor) and is_instance_valid(game.campaign) and game.campaign.map_kind=="intake":
		lean=game.campaign.safe07.table_lean(self)
		target_height+=lean.y
	var shake=avatar.stride_lift()*.022*minf(horizontal/3,1)*study.scale if game.head_bob and grounded else 0.
	var camera_position=camera.position
	if supported_before and grounded and fall_velocity<=0. and travel>.0005 and can_move and not (dev_third_person or monitor or guided or partner):
		camera_position.y=tread_eye(camera_position.y,target_height,global_position.y-foot_start.y)
	camera_position.y=lerpf(camera_position.y,target_height+shake,minf(delta*12,1))
	if camera.position!=camera_position: camera.position=camera_position
	camera.fov=lerpf(camera.fov,game.walking_fov+(3.0 if run and game.head_bob else 0.),1.0-exp(-delta*7.0))
	study.apply(self,delta,run)
	lamp.visible=effective_flashlight() and not captured and death_until<=game.state.get("elapsed",0) and not hidden
	view_running=run
	debug_view()
	if lean!=Vector3.ZERO: camera.position=Vector3(lean.x,camera.position.y,lean.z)
	var impact_age=(Time.get_ticks_msec()-int(get_meta("community_impact",-10000)))/1000.0
	if game.head_bob and impact_age<.48:
		var strength=pow(1-impact_age/.48,2)*study.scale
		camera.rotation.x+=sin(impact_age*63)*.045*strength; camera.rotation.z+=sin(impact_age*47)*.035*strength
	advert.step(self,delta)
	if trace: trace.mark("player/view_feedback")

# Body sweeps own a step immediately. Let the existing eye spring catch
# up instead of moving the camera by the entire riser in a single frame.
# The downward allowance is smaller to keep the lens inside headroom.
static func tread_eye(height: float,target: float,rise: float) -> float:
	if absf(rise)<.009 or absf(rise)>.39: return height
	if rise>0.: return height-minf(rise,maxf(0.,height-target+.32))
	return height+minf(-rise,maxf(0.,minf(target+.12,1.735)-height))

# Accepting a viewport event doesn't consume Input's next physics edge.
# Bind the exclusion to the same tick as Godot, including a tap delivered
# inside physics_frame. The following press is not on a cooldown.
func consume_jump():
	jump_handled_frame=Engine.get_physics_frames()+1
	jump_buffer=0.

func jump_pressed() -> bool:
	return Input.is_action_just_pressed("jump") and Engine.get_physics_frames()!=jump_handled_frame

func step_vertical(delta: float,allowed: bool,pressed: bool):
	ground_grace=.09 if has_floor_support() else maxf(0,ground_grace-delta)
	jump_buffer=.10 if pressed and allowed else maxf(0,jump_buffer-delta)
	if not allowed or crouching: jump_buffer=0
	if not has_floor_support(): velocity.y-=GRAVITY*delta
	else: velocity.y=-.5
	if jump_buffer>0 and ground_grace>0:
		velocity.y=JUMP_SPEED; jump_buffer=0; ground_grace=0; grounded=false

# Get a precise stop at a handle without snapping to top speed on a turn.
static func steer(current: Vector2,target: Vector2,delta: float) -> Vector2:
	var braking=target.is_zero_approx() or current.dot(target)<0.0
	var rate=36.0 if braking else 23.0
	return current.move_toward(target,delta*rate)

func update_stamina(delta: float,running: bool):
	# The host debits both players together. Hold the empty bar through
	# the landing instead of recovering on the very same physics tick.
	if perch.active() or (perch.amount>0. and sprint_exhausted): return
	if is_instance_valid(game.campaign) and game.campaign.active and (game.campaign.paused or game.campaign.failure): return
	var recovery=28.0 if game.state.get("elapsed",0)<coffee_until else 19.0
	if is_instance_valid(game.campaign) and game.campaign.active: recovery*=game.campaign.Nutrition.recovery_factor(game.campaign.public,peer_id)
	var limit=stamina_limit()
	stamina=clampf(stamina+delta*(-pace.cost() if running else recovery),0,limit)
	if stamina<=0: sprint_exhausted=true
	elif stamina>=limit*SPRINT_REARM: sprint_exhausted=false

func has_floor_support() -> bool:
	return step_supported or is_on_floor()

func move_with_steps(delta: float):
	var start=global_position
	var budget=Vector2(velocity.x,velocity.z).length()*delta
	step_supported=try_step(delta)
	# A swept stair landing already resolves this frame's movement. Running
	# another physics move also repeats contact recovery at railing corners.
	if step_supported: velocity.y=0
	else:
		var stop_on_slope=floor_stop_on_slope
		if budget>.0001: floor_stop_on_slope=false
		move_and_slide()
		floor_stop_on_slope=stop_on_slope
	# Contact recovery at adjacent floor/wall triangles can add tangential
	# displacement even to move_and_slide. Retain a shorter, nonpenetrating
	# endpoint when that recovery exceeds this frame's horizontal budget.
	var lateral=Vector3(global_position.x-start.x,0,global_position.z-start.z)
	if lateral.length()>budget+.001:
		var limited=start+lateral.limit_length(budget); limited.y=global_position.y
		# The full body includes harmless floor skin, which can make a zero
		# motion recovery query reject this otherwise clear bounded endpoint.
		if get_world_3d().direct_space_state.intersect_shape(motion_guard.motion_query(limited,self),1).is_empty(): global_position=limited

func try_step(delta: float) -> bool:
	if not has_floor_support() or velocity.y>0: return false
	var motion=Vector3(velocity.x,0,velocity.z)*delta
	if motion.length()<.001:
		return motion_guard.supported(self,global_position) and get_world_3d().direct_space_state.intersect_shape(motion_guard.motion_query(global_position,self),1).is_empty()
	# Shared with server motion validation; v6 has 32 cm pavement transitions.
	var step_height=motion_guard.STEP_HEIGHT
	var lift=step_height
	var descent=step_height+.04
	var raised=global_transform
	if test_move(raised,Vector3.UP*lift,null,.0001): return false
	raised.origin.y+=lift
	motion=motion_guard.step_motion(self,raised,motion)
	if not motion.is_finite(): return false
	var landing=raised; landing.origin+=motion
	var support=KinematicCollision3D.new()
	if not test_move(landing,Vector3.DOWN*descent,support): return false
	var rise=lift+support.get_travel().y
	if absf(rise)>step_height: return false
	# Verify the exact tread contact, including rounded nosings and triangle
	# curbs. A floor beside a railing cannot make that railing walkable.
	if not motion_guard.walkable_contact(self,landing.origin+support.get_travel(),support): return false
	var endpoint=landing
	endpoint.origin+=support.get_travel()+Vector3.UP*.002
	if not get_world_3d().direct_space_state.intersect_shape(motion_guard.motion_query(endpoint.origin,self),1).is_empty():
		return retry_step_from_above(motion,step_height)
	# Both ascent and descent spend the same horizontal budget as level ground.
	global_position=endpoint.origin
	step_floor_normal=support.get_normal()
	return true

func retry_step_from_above(motion: Vector3,height: float) -> bool:
	var start=global_transform; var raised=start
	if test_move(raised,Vector3.UP*height,null,.0001): return false
	raised.origin.y+=height
	motion=motion_guard.step_motion(self,raised,motion)
	if not motion.is_finite(): return false
	raised.origin+=motion
	var hit=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*(height*2),hit): return false
	var endpoint=raised.origin+hit.get_travel()+Vector3.UP*.002
	if absf(endpoint.y-start.origin.y)>height: return false
	if not motion_guard.walkable_contact(self,endpoint,hit): return false
	if not get_world_3d().direct_space_state.intersect_shape(motion_guard.motion_query(endpoint,self),1).is_empty(): return false
	global_position=endpoint; step_floor_normal=hit.get_normal()
	return true

func aim_target() -> String:
	if restrained(): return ""
	if not local or not camera or captured or death_until>game.state.get("elapsed",0): return ""
	if not game.ground.target(self).is_empty(): return ""
	if preload("res://scripts/campaign/physical_items.gd").facility_give_target(self,inventory.equipped)>0: return ""
	var from=camera.global_position
	# Distant train markings can be read, but a door in the same sightline
	# still needs to be within arm's reach.
	var read_train: bool=game.state.get("metro",{}).get("stage","")=="docked"
	var to=from-camera.global_basis.z*(Reach.LOOK_RANGE if read_train else Reach.RANGE)
	var query=PhysicsRayQueryParameters3D.create(from,to,Passage.aim_mask(self))
	query.collide_with_areas=true
	query.exclude=[get_rid()]
	var result=get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty() and result.collider.has_meta("interaction"):
		var key=result.collider.get_meta("interaction")
		if not Passage.allows(self,key) or not game.world.targets.has(key): return ""
		# A deep sensor can extend into the aisle. Use the host's station
		# distance too; closer front-panel instructions still own their hints.
		var limit:=Reach.LOOK_RANGE if read_train and key in Focus.Train.FIELDS else Reach.RANGE
		if from.distance_to(result.position)<=limit and game.station_distance(position,key)<=limit: return key
	if collision_mask & Passage.BITS: return ""
	return Focus.facility(self,from,to if result.is_empty() else result.position,Reach.RANGE,read_train)

func accept_debug_motion(origin: Vector3,at: Vector3,dt: float) -> bool:
	# Flags come from the host, not the input packet. Keep the travel budget
	# even for noclip, and require clear space for ordinary flight.
	var speed=maxf(5.0,5.6*speed_multiplier())*dev_speed
	if not at.is_finite() or at.distance_to(origin)>speed*dt+.35: return false
	if not dev_flying and absf(at.y-origin.y)>.01: return false
	if dev_noclip: return true
	var query=motion_guard.motion_query(origin,self)
	query.motion=at-origin
	var sweep=get_world_3d().direct_space_state.cast_motion(query)
	return sweep.size()==2 and sweep[0]>=.995

func debug_flight(delta: float):
	face_yaw(yaw); camera.rotation=Vector3(pitch,0,0)
	var allowed=not game.ui_block and game.pointer.gameplay() and not game.campaign.paused and not game.campaign.failure
	var input=PadMotion.walk() if allowed else Vector2.ZERO
	var direction=camera.global_basis*Vector3(input.x,0,input.y)
	if allowed: direction.y+=float(Input.is_action_pressed("jump"))-float(Input.is_action_pressed("crouch"))
	velocity=direction.limit_length()*5.0*dev_speed
	if dev_noclip: position+=velocity*delta
	else: move_and_slide()
	camera.position=Vector3(0,1.64,0); camera.cull_mask=1048571; debug_view()

func debug_view():
	if not dev_third_person:
		if camera.position.x!=0: camera.position.x=0
		if camera.position.z!=0: camera.position.z=0
		return
	camera.cull_mask=1048573
	avatar.show()
	var eye=global_position+Vector3(0,1.64,0)
	var wanted=eye+global_basis*Vector3(.45,.25,2.7)
	var q=PhysicsRayQueryParameters3D.create(eye,wanted,9); q.exclude=[get_rid()]
	var hit=get_world_3d().direct_space_state.intersect_ray(q)
	camera.global_position=hit.position+(eye-wanted).normalized()*.15 if not hit.is_empty() else wanted

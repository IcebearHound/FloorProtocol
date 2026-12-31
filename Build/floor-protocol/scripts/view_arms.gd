extends RefCounted

# Equipment retains its own depth buffer, action motion and lighting.
# The local hand has its own skinned grip clips. World actors keep their own rigs.
const Grip=preload("res://scripts/equipment_grip.gd")
const Reader=preload("res://scripts/campaign/induction_meter.gd")
const Signing=preload("res://scripts/campaign/form_signature.gd")
var signature
const Props=preload("res://scripts/held_prop_factory.gd")
# Keep the tail indicator above the action rail, including at a jog.
const LIGHT_POSITION=Vector3(.224,-.168,-.475)
var player: Node3D
var viewport: SubViewport
var stage: Node3D
var view_camera: Camera3D
var overlay: CanvasLayer
var surface: TextureRect
var fill: DirectionalLight3D
var optics=preload("res://scripts/campaign/beam_optics.gd").new()
var lighting=preload("res://scripts/held_lighting.gd").new()
var receiver_lift=0.
var chase_lower=0.
var forecourt_lower=0.
var pushed_cart=false
var knock_at=-1.
var sway=Vector2.ZERO
var last_look=Vector2.ZERO
var light_obstructed=false
var item_models={}
var lock_slip
var shown_item="flashlight"
var hand=preload("res://scripts/field_hand.gd").new()
var driver_hand=preload("res://scripts/field_hand.gd").new()
const Contact=preload("res://scripts/walk_contact.gd")
const CartGrip=preload("res://scripts/campaign/battery_cart_grip.gd")
var station_grip=preload("res://scripts/campaign/power_station_grip.gd").new()
var counter_lift=preload("res://scripts/campaign/counter_lift.gd").new()
var contact=Contact.new()
var presented_contact=false
var glass_part: Node3D
var glass_axis=Vector3.RIGHT
var glass_uv=Vector2.ZERO
var glass_pressure=0.
var glass_extension=0.
var glass_roll=0.
var glass_release=-1.
var exchange
var pinch
var offer_start=Transform3D.IDENTITY
var offer_ticks=0
var driver_age=0.
var driver_error=0.
var grip_error=0.0
var work_reach=0.
var wheel_reach=0.

# Only the close-up rig uses the equipment light's shadow map. Let the
# housing cast on the palm without adding casters to the level or cutscenes.
func prepare_held(model: Node3D):
	player.prepare_viewmodel(model)
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func build(p):
	player=p
	viewport=SubViewport.new()
	viewport.name="HandsViewport"
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.handle_input_locally=false
	preload("res://scripts/render_quality.gd").closeup(viewport,Viewport.MSAA_2X,true)
	viewport.mesh_lod_threshold=0.0
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	player.add_child(viewport)
	stage=Node3D.new(); viewport.add_child(stage)
	view_camera=Camera3D.new(); stage.add_child(view_camera)
	# Equipment uses a separate depth buffer and a stable close-up lens.
	view_camera.fov=58; view_camera.near=.02; view_camera.far=3
	view_camera.position.y=-.028
	view_camera.cull_mask=3; view_camera.current=true
	var environment=WorldEnvironment.new()
	var settings=Environment.new()
	settings.background_mode=Environment.BG_CLEAR_COLOR
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color=Color("8b969c")
	settings.ambient_light_energy=.24
	environment.environment=settings; stage.add_child(environment)
	fill=DirectionalLight3D.new(); stage.add_child(fill)
	fill.rotation_degrees=Vector3(-32,-28,0)
	fill.light_color=Color("d3ccbb"); fill.light_energy=1.1; fill.light_cull_mask=2
	fill.shadow_enabled=true; fill.shadow_opacity=.8
	fill.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	fill.directional_shadow_max_distance=2.0
	fill.shadow_bias=.015
	var rim=DirectionalLight3D.new(); stage.add_child(rim)
	rim.rotation_degrees=Vector3(12,155,0); rim.light_color=Color("738b9b")
	rim.light_energy=.3; rim.light_cull_mask=2
	# Avoid a blown-out specular seam across the thumb web at grazing angles.
	rim.light_specular=.04
	lighting.setup(fill,rim,settings)
	overlay=CanvasLayer.new(); overlay.layer=0; player.add_child(overlay)
	surface=TextureRect.new(); overlay.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.texture=viewport.get_texture()
	resize()
	player.get_viewport().size_changed.connect(resize)
	var library=player.game.world.library
	# The actor rig can arrive later or change on reconnect. Bind on first use.
	player.held_arms=Node3D.new(); player.held_arms.name="EquipmentAnchor"; stage.add_child(player.held_arms); player.held_arms.hide()
	player.held_light=Props.create("flashlight",library); stage.add_child(player.held_light)
	player.held_detector=Props.create("detector",library); stage.add_child(player.held_detector)
	for model in [player.held_light,player.held_detector]: prepare_held(model)
	var bank=preload("res://scripts/powerbank_model.gd").create(); stage.add_child(bank); prepare_held(bank); bank.hide(); item_models.powerbank=bank
	last_look=Vector2(player.yaw,player.pitch)
	update(0)

func resize(): viewport.size=Vector2i(player.get_viewport().get_visible_rect().size)
func dispose():
	contact.finish()
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; surface.texture=null
	if player.get_viewport().size_changed.is_connected(resize): player.get_viewport().size_changed.disconnect(resize)

# Keep the camera and its projection alive for interaction and grip solvers.
# A parked viewport retains its last image, so also hide the composite.
func set_drawing(enabled: bool):
	var mode=SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	if viewport.render_target_update_mode!=mode: viewport.render_target_update_mode=mode
	if surface.visible!=enabled: surface.visible=enabled

func has_subject() -> bool:
	if player.held_arms.visible or player.held_light.visible or player.held_detector.visible: return true
	for key in item_models:
		if item_models[key].visible: return true
	return false

func conceal():
	counter_lift.finish(self)
	end_offer()
	if contact.age>=0.: contact.finish()
	glass_part=null; glass_release=-1.; work_reach=0.; driver_age=0.
	for model in item_models.values(): model.hide()
	overlay.hide(); set_drawing(false)
	player.held_arms.hide(); player.held_light.hide(); player.held_detector.hide()
	last_look=Vector2(player.yaw,player.pitch); sway=Vector2.ZERO
func execution_pose(t: float,dropped: Transform3D):
	end_offer()
	if contact.age>=0.: contact.finish()
	for model in item_models.values(): model.hide()
	overlay.show(); set_drawing(true) # The attacker also uses this stage.
	player.held_arms.hide(); player.held_detector.hide()
	var falling=maxf(0,t-.3)
	player.held_light.transform=dropped
	player.held_light.position+=Vector3(.35*falling,-.8*falling-3.5*falling*falling,.08*falling)
	player.held_light.basis=dropped.basis*Basis.from_euler(Vector3(falling*4,falling*2,-falling*3))
	player.held_light.visible=t<.85
func prepare_item(item: String):
	var prop=Props.carried(item,player.game.world.library,player); stage.add_child(prop)
	if item=="phone":
		lock_slip=preload("res://scripts/campaign/lock_slip.gd").new()
		lock_slip.mount(prop.get_node("PhoneShell"))
	if hand.supports(item): prepare_held(prop)
	else: player.prepare_viewmodel(prop)
	prop.hide(); item_models[item]=prop

const ENTRY_PAPERS=["blueprint","medical_record"]
func prepare_world_papers():
	for key in ENTRY_PAPERS:
		player.equipment.prepare_carried(key)

# The close-up models live in a separate viewport. Only the loading
# curtain sees them; priming a folded sheet never changes the inventory.
func prepare_papers():
	var pending=[]
	for key in ENTRY_PAPERS:
		if item_models.has(key): continue
		prepare_item(key)
		var model=item_models[key]
		Props.Docs.update(model,player.game.campaign.public)
		model.transform=Props.Docs.first_person_pose()
		if key=="medical_record": model.position.x=-.19
		model.show()
		pending.append(model)
	if not pending.is_empty() and viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED:
		viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	return pending

func update(delta: float,running: bool=false,_speed: float=0):
	counter_lift.finish(self)
	presented_contact=false
	update_pose(delta,running)
	if contact.age>=0. and not presented_contact: contact.finish()
	# Resolve after the pose: an empty slot can still operate a wheel, pull a
	# cord or throw. Preserve the loader's warmup and a continuous item swap.
	if overlay.visible:
		set_drawing(player.game.campaign_loading.busy or player.held_item.phase!="ready" or has_subject())

func answering(chapter) -> bool:
	if not is_instance_valid(chapter) or not chapter.active: return false
	var line=chapter.dialogue_audio.current
	return line.get("station","")=="phone" and int(line.get("actor",0))==player.peer_id and (line.get("voice_source","")=="phone" or line.has("community_call"))

# Test the face of the actual stand, not the current objective. The island's
# interaction areas retire as soon as clearance is granted, before the signed
# slip emerges. Keep the view clear until the reader looks or walks away.
func reading_stand(chapter,key: String,front: float,drop: float) -> bool:
	var stand=chapter.targets.get(key)
	if not is_instance_valid(stand): return false
	var to=stand.global_position-player.camera.global_position-Vector3.UP*drop
	if to.z*front<.18 or to.length_squared()>6.25: return false
	return -player.camera.global_basis.z.dot(to.normalized())>(.78 if forecourt_lower>.5 else .86)

func forecourt_focus(chapter,f: Dictionary) -> bool:
	var fuel=chapter.five_day.fuel
	var state=f.world.get("fuel",{})
	if state.is_empty(): return false
	# A distant peer can start the crossing. Only the actual witnesses
	# anticipate it; everyone else lowers on arrival in the road space.
	if state.has("road"):
		var road=state.road
		if fuel.passage.inside(player.global_position): return true
		if player.peer_id in road.get("witnesses",[]) and f.event_seconds-road.opened<fuel.Shift.CROSS: return true
	if f.done.has("register") and not f.done.has("empty") and is_instance_valid(fuel.cart) and fuel.cart.is_visible_in_tree():
		# The operator stands on the +Z side of the cart, opposite the
		# islands. Keep looking at the grip after its hotspot retires.
		if fuel.grip_hint("five_fuel_cart",player).is_empty() and reading_stand(chapter,"five_fuel_cart",-1.,0.):
			# Letting go mid-route returns the phone, even at a standstill.
			# On docking, keep it down until we turn from the handle.
			if f.done.has("cart"): return pushed_cart
			return not pushed_cart and int(state.get("cart_owner",0)) in [0,player.peer_id]
	pushed_cart=false
	if not f.done.has("manager") or not is_instance_valid(fuel.stage) or not fuel.stage.is_visible_in_tree(): return false
	var sheet=fuel.Shift
	return reading_stand(chapter,sheet.DESK,1.,.34) or reading_stand(chapter,sheet.CLOCK_FACE,1.,.25) or reading_stand(chapter,sheet.CLAIM,-1.,0.)

func update_pose(delta: float,running: bool):
	if is_instance_valid(driver_hand.model): driver_hand.model.hide()
	if is_instance_valid(signature) and signature.sheet.visible:
		signature.sheet.hide()
		if is_instance_valid(hand.model): hand.model.hide()
	if player.held_item.current!="repair_stock": driver_age=0.
	# Equipment belongs to the player's eyes. A fixed observation or narrative
	# camera has no first-person hands layered over its image.
	var station=player.game.field_devices
	var loading=is_instance_valid(station) and station.inspecting() and player.held_item.shows("fuse") and player.inventory.equipped=="fuse" and not player.game.state.fuses_installed
	if not loading and player.get_viewport().get_camera_3d()!=player.camera: conceal(); return
	var chapter=player.game.campaign
	if player.game.state.get("metro",{}).has("escort") and player.game.hud.rules_visible: conceal(); return
	var form=Signing.current(player)
	overlay.layer=90 if not form.is_empty() and form[0]=="sale" else 0
	if is_instance_valid(chapter) and chapter.enabled and is_instance_valid(chapter.panel) and chapter.panel.visible:
		if form.is_empty() or form[0]!="sale" or chapter.modal_key!=chapter.Arc.COUNTER: conceal(); return
	if is_instance_valid(chapter) and chapter.active and is_instance_valid(chapter.safe07.service_view) and chapter.safe07.service_view.comparing>0.:
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and not chapter.five_day.camp.operating(player.peer_id).is_empty():
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D3-02" and Input.is_physical_key_pressed(KEY_E):
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and player.inventory.equipped=="window_boards" and preload("res://scripts/campaign/five_day_emergency_boards.gd").carrying(chapter.public,player.peer_id): conceal(); return
	if is_instance_valid(chapter) and is_instance_valid(chapter.handbook.phone.camera_app) and chapter.handbook.phone.camera_app.live: conceal(); return
	if is_instance_valid(player.game.reception) and player.game.reception.talking: conceal(); return
	if player.dev_third_person or (is_instance_valid(player.game.campaign) and player.game.campaign.active and not player.game.campaign.actions.talking.is_empty()): conceal(); return
	if player.hidden or player.captured or player.death_until>player.game.state.get("elapsed",0): conceal(); return
	overlay.show(); player.held_arms.hide()
	var lifting=form.is_empty() and is_instance_valid(signature) and signature.rise>0. and signature.progress<.85
	if (lifting or not form.is_empty()) and is_instance_valid(player.equipment):
		for model in item_models.values(): model.hide()
		player.held_light.hide(); player.held_detector.hide()
		if not is_instance_valid(signature):
			signature=Signing.new(); signature.mount(stage,2)
		if lifting:
			signature.sheet.visible=signature.pose_pen(signature.progress,false,delta,true)
		else: signature.present(player,form,delta,true)
		if signature.sheet.visible:
			signature.closeup(self)
			return
	if is_instance_valid(signature): signature.lower()
	if player.traversing and is_instance_valid(chapter) and chapter.active:
		var drain=chapter.access.drain(player)
		if drain:
			drain.first_person(self,delta)
			return
	if is_instance_valid(chapter) and chapter.active and chapter.rides.service.first_person(self,delta): return
	if is_instance_valid(exchange):
		if exchange.working and exchange.giver and exchange.t<exchange.LET_GO and Time.get_ticks_msec()-offer_ticks<710 and player.inventory.equipped in ["none","repair_pliers"] and contact.available(player):
			stow_for_contact(delta)
			# The worker's final skeleton callback places our emptying
			# palm later in this same frame. Keep its viewport awake.
			player.held_arms.show()
			return
	if pinch!=null: end_offer()
	if is_instance_valid(chapter) and chapter.active and chapter.public.get("five_day",{}).get("event","")=="D1-02":
		if bridge_carton(chapter.five_day,delta): return
	if is_instance_valid(chapter) and chapter.active and chapter.public.get("five_day",{}).get("event","")=="D4-02":
		var parcel=chapter.five_day.preparation.sack
		if is_instance_valid(parcel) and parcel.handoff>=0. and parcel.buyer==player and parcel.visible:
			operate(parcel.handle,parcel.handoff*(.38/parcel.PASS_TIME),delta)
			return
	if is_instance_valid(chapter) and chapter.active and chapter.public.get("five_day",{}).get("event","")=="D2-04":
		var relay=chapter.public.five_day.world.get("alley",{})
		var throw_age=float(chapter.public.total_time)-float(relay.get("light_at",-3.))
		if int(relay.get("switched_by",0))==player.peer_id and throw_age>=0. and throw_age<.37:
			operate(chapter.five_day.alley.fittings.lever,throw_age,delta)
			return
	if is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event in ["D2-01","D2-02","D2-03","D2-04","D3-06"] and chapter.five_day.holding_task():
		var fitting=work_grip(chapter)
		if is_instance_valid(fitting):
			if chapter.five_day.hold_event=="D2-01":
				glaze(fitting,chapter.five_day.window.press,delta)
				return
			if chapter.five_day.hold_event=="D2-03":
				forecourt_lower=1.
				pushed_cart=chapter.five_day.local_hold=="cart"
			work_reach=minf(.14,work_reach+delta)
			if chapter.five_day.hold_event=="D2-02":
				operate_latch(fitting,work_reach,delta,Contact.Fitting.BOLT)
			elif chapter.five_day.hold_event=="D2-03" and not pushed_cart:
				operate_latch(fitting,work_reach,delta,Contact.Fitting.GATE)
			else:
				operate(fitting,work_reach,delta,chapter.five_day.hold_event=="D2-03" and pushed_cart)
			return
	work_reach=0.
	if is_instance_valid(glass_part):
		glass_part=null
		glass_release=0.
	if glass_release>=0.:
		glass_release+=delta
		if glass_release<.135 and player.inventory.equipped=="replacement_glass" and is_instance_valid(chapter) and chapter.active and not player.downed and is_instance_valid(chapter.five_day.window.press) and chapter.five_day.window.press.progress>0.:
			stow_for_contact(delta)
			var back=smoothstep(.016,.135,glass_release)
			fit_clutch(glass_uv,glass_axis,glass_extension*(1.-back),glass_pressure*(1.-smoothstep(0.,.071,glass_release)),lerpf(glass_roll,.13,back),false)
			return
		glass_release=-1.
	# Once the sheet is in the opening, don't also show a loose miniature
	# while switching grips or when E is released half way through.
	if is_instance_valid(chapter) and chapter.active and "replacement_glass" in [player.inventory.equipped,player.held_item.current] and is_instance_valid(chapter.five_day.window.press):
		if chapter.five_day.window.press.progress>0. or chapter.public.five_day.branches.get("glass_repaired",false):
			conceal(); return
	if is_instance_valid(chapter) and chapter.active and chapter.public.get("five_day",{}).get("event","")=="D5-03":
		var handle=chapter.five_day.underground.repair.local_grip(player)
		if is_instance_valid(handle):
			wheel_reach=minf(wheel_reach+delta,.14)
			operate(handle,wheel_reach,delta)
			return
	wheel_reach=0.
	if is_instance_valid(chapter) and chapter.active and chapter.public.get("five_day",{}).get("event","") in ["D5-04","D5-06"]:
		var day=chapter.five_day
		var latch=day.refuge.grip(player) if chapter.public.five_day.event=="D5-04" else day.hatch_struggle.grip(player)
		if not latch.is_empty():
			if latch.get("stop",false):
				operate_latch(latch.part,latch.age,delta,Contact.Fitting.STOP)
			elif chapter.public.five_day.event=="D5-06" and is_instance_valid(day.hatch_struggle.fittings) and latch.part==day.hatch_struggle.fittings.catch_handle:
				operate_latch(latch.part,latch.age,delta,Contact.Fitting.CATCH)
			else:
				# The brace, pin, patient and helper all have their own contacts.
				operate(latch.part,latch.age,delta)
			return
	if player.has_meta(&"cast_release_ms"):
		var flight=(Time.get_ticks_msec()-player.get_meta(&"cast_release_ms"))*.001
		if flight<.32 and not player.downed and player.inventory.equipped=="none" and is_instance_valid(player.equipment) and player.equipment.palms.has("right"):
			follow_through(flight,delta)
			return
		player.remove_meta(&"cast_release_ms")
	var bag=player.inventory; var acting=bag.busy(player); var progress=bag.progress(player)
	var action=bag.action if acting else ""
	var item=player.held_item.current; shown_item=item
	var meal={}
	if item=="nutrition" and is_instance_valid(chapter) and chapter.active:
		var fx=chapter.nutrition_view.effects.get(player.peer_id,{})
		if not fx.is_empty() and fx.station.is_empty() and fx.item!="pizza" and fx.item in chapter.Nutrition.FOODS:
			meal=fx; item=meal.item
	if item not in ["none","flashlight","detector","nutrition","cargo","well_bypass","window_boards"] and not item_models.has(item):
		prepare_item(item)
	var filing=item=="cargo" and player.game.state.get("case_carrier",0)==player.peer_id
	if filing and not item_models.has("cargo"):
		var folder=Props.create("case",player.game.world.library)
		stage.add_child(folder); prepare_held(folder)
		item_models.cargo=folder
	var scanning=item=="detector"
	var blend=1-exp(-delta*12); var look=Vector2(player.yaw,player.pitch)
	# Compare angular velocity, not pixels per frame. At 60 Hz this is the
	# original response; a quick turn at 144 Hz no longer loses its weight.
	var motion=Vector2(angle_difference(last_look.x,look.x),look.y-last_look.y)
	sway=sway.lerp((motion/maxf(.001,delta*60.)).limit_length(.08)*.3,blend); last_look=look
	var shift=Vector3(-sway.x,sway.y,0)
	if player.game.head_bob: shift+=player.avatar.view_sway()
	if contact.age>=0. and contact.left:
		shift+=Vector3(.023,-.041,.026)*sin(PI*contact.age/Contact.LIFE)
	var reach=sin(progress*PI) if acting else 0.0
	var lower=Vector3(0,-.16,.06)*reach if action in ["equip","bag"] else Vector3(0,.02,-.02)*reach
	# Blend only the local view rig. The held slot, shared actor, device
	# panel, real calls and live tools keep their own pose and timing.
	var at_station=is_instance_valid(chapter) and chapter.active and chapter.public.get("five_day",{}).get("event","")=="D2-03"
	if at_station and not chapter.rides.riders.has(player.peer_id) and item not in ["none","cargo","nutrition","terminal","detector","revival","defibrillator"]:
		var busy=item=="phone" and (answering(chapter) or receiver_lift>0. or chapter.handbook.phone.juxin.world_show)
		if item=="flashlight" and player.effective_flashlight(): busy=true
		var rest=not busy and not player.downed and not player.traversing and forecourt_focus(chapter,chapter.public.five_day)
		forecourt_lower=move_toward(forecourt_lower,1. if rest else 0.,delta*(6.25 if rest else 4.6))
	else:
		forecourt_lower=0.; pushed_cart=false
	if forecourt_lower>=1.:
		stow_for_contact(delta)
		return
	var lowering=maxf(player.held_item.lowered,forecourt_lower)
	var stow=smoothstep(0.,1.,lowering)
	var swing=Basis.IDENTITY
	if stow>0. and meal.is_empty() and Grip.supports(item):
		# The old straight drop spent most of the switch below the screen.
		# Draw in an arc from the right hip, leaving the last part of the
		# travel for clearing large objects. Reversal retraces the same arc.
		lower+=Vector3(.052,-.19,.05)*stow+Vector3(0,-.46,.13)*pow(stow,4)
		swing=Basis.from_euler(Vector3(-.18,.04,-.22)*smoothstep(.15,1.,lowering))
	else: lower+=Vector3(0,-.65,.18)*stow
	# Keep the road clear while sprinting from the alley. A glance
	# lowers the arm without cycling equipment or changing custody.
	var retreat=false
	if is_instance_valid(chapter) and chapter.active:
		var day=chapter.public.get("five_day",{})
		retreat=day.get("event","")=="D2-04" and day.done.has("light") and not day.done.has("escape")
	chase_lower=move_toward(chase_lower,1. if retreat else 0.,delta*5.)
	if item not in ["flashlight","nutrition"]:
		lower.y-=maxf(.49*smoothstep(0.,.72,player.shoulder.amount),.21*chase_lower)
	var counter=clampf((float(player.get_meta("counterstrike_until",0))-Time.get_ticks_msec())/380.0,0,1)
	lower+=Vector3(-.14,.04,-.20)*sin(counter*PI)
	var light_at=LIGHT_POSITION+shift+lower+Vector3(0,-.025,.01)*(1.0 if running else 0.0)
	player.held_light.transform=Props.at_grip(player.held_light,swing*Basis.looking_at(Vector3(0,0,-7)-light_at),light_at)
	player.held_light.visible=player.held_item.shows("flashlight") and not bag.bag_open
	player.held_detector.visible=player.held_item.shows("detector") and not player.monitor and not bag.bag_open
	if player.held_detector.visible:
		player.held_detector.transform=Transform3D(swing*Reader.display_basis(player),Vector3(.204,-.165,-.507)+shift+lower)
		Reader.sense(player.held_detector,player)
	for key in item_models:
		var model=item_models[key]
		model.visible=player.held_item.shows(key) and not player.monitor and not bag.bag_open and not (key=="powerbank" and player.game.ui_block)
		# Retire persistent attachments even on a hidden model. A meal can use
		# a different slot name and gets its final visibility below.
		if key=="water": Props.Meals.open_bottle(model,not meal.is_empty() and item=="water")
		if key=="powerbank" and (model.visible or model.has_node("Tether")):
			var paired=preload("res://scripts/powerbank_link.gd").sync(model,player)
			if paired: prepare_held(paired)
		if not model.visible and key!=item:
			if key=="phone": receiver_lift=0.
			continue
		model.transform=Transform3D(Basis.from_euler(Vector3(.12,PI,-.08)),Vector3(-.21,-.20,-.48)+shift+lower+Vector3(.02,.015,-.035)*reach)
		if key=="cargo":
			model.visible=model.visible and filing
			if model.visible: model.pose(player,shift+lower)
			continue
		if preload("res://scripts/story_document_model.gd").supports(key):
			if not model.visible: continue
			model.transform=preload("res://scripts/story_document_model.gd").first_person_pose()
			model.position+=shift+lower+Vector3(.02,.015,-.035)*reach
			if is_instance_valid(chapter) and chapter.active: preload("res://scripts/story_document_model.gd").update(model,chapter.public)
			if key=="medical_card" and is_instance_valid(chapter) and chapter.active:
				var writing=model.get_node("BedsideWriting")
				if writing.sync(chapter,player.peer_id,delta,true):
					var ready=Transform3D(Basis.from_euler(Vector3(-.2,-.08,.037)),Vector3(.020,.005,-.285))
					model.transform=model.transform.interpolate_with(ready,smoothstep(0.,1.,writing.rise))
		if model.visible and Props.Gear.supports(key):
			var center=Vector3(.176,-.14,-.395) if key!="terminal" else Vector3(.209,-.133,-.505)
			model.transform=Transform3D(Basis.from_euler(Vector3(-.24,-.25,.09)),center+shift+lower)
		if key in Props.Catalog.Food.CANS:
			var can=model.get_node("Can")
			var shell=Props.Can.body(key,not meal.is_empty() and key==item)
			if can.mesh!=shell: can.mesh=shell
		if model.visible and key in Props.Meals.MENU:
			Props.Meals.tasted(model,key,false)
			model.transform=ration_pose(key,0.,shift+lower)
		elif model.visible and (key in Props.ON_PALM or key in Props.BOTTLE_GRIP) and key not in Props.SUPPLIES:
			var pitch=.12 if key in Props.BOTTLE_GRIP else .25
			var turn=-.9 if key in ["tester","wedge"] else .18
			var angles=Vector3(.42,-.69,.025) if key=="repair_pliers" else Vector3(pitch,turn,-.05)
			model.transform=Transform3D(Basis.from_euler(angles),Vector3(.245,-.213,-.51)+shift+lower)
		if key in Props.SUPPLIES and model.visible:
			var small=key=="battery"
			var rest=Vector3(.232,-.166,-.485) if small else Vector3(.223,-.213,-.55)
			var turn=Vector3(.20,.30,-.325) if small else Vector3(.43,.12,-.08)
			if key=="fuse" and not loading:
				rest=Vector3(.232,-.187,-.526); turn=Vector3(.30,.29,.085)
			if loading: rest=Vector3(.384,-.206,-.573)
			model.transform=Transform3D(Basis.from_euler(turn),rest+shift+lower+Vector3(-.022,.022,-.049)*reach)
		if key=="strap" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.36,.21,-.12)),Vector3(.231,-.17,-.505)+shift+lower)
		if key=="sealed_file" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.21,-.195,-.035)),Vector3(.245,-.142,-.718)+shift+lower)
		if key=="clinic_crate" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.19,.25,-.058)),Vector3(.312,-.168,-.722)+shift+lower)
		if key=="radio" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.29,-.32,-.11)),Vector3(.227,-.154,-.512)+shift+lower)
		if key=="spiderbot" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.20,1.95,-.078)),Vector3(.26,-.151,-.613)+shift+lower)
		if key=="camera" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.20,-1.10,-.085)),Vector3(.264,-.16,-.60)+shift+lower)
		if key=="fixed_alarm" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.28,-.86,-.07)),Vector3(.279,-.15,-.665)+shift+lower)
		if key=="revival" and model.visible:
			preload("res://scripts/campaign/echo_charm.gd").update(model,player.revive_progress)
			var beat=sin(PI*fmod(player.revive_progress*3.,1.))
			model.transform=Transform3D(Basis.from_euler(Vector3(.59,-.17,-.08)),Vector3(.182,-.164+.012*beat,-.392)+shift+lower)
		if key=="defibrillator" and model.visible:
			preload("res://scripts/campaign/relay_monitor.gd").update(model,player.revive_progress)
			model.transform=Transform3D(Basis.from_euler(Vector3(.61,-.12,-.09)),Vector3(.248,-.187,-.505)+shift+lower)
		if not meal.is_empty() and key==item:
			model.visible=player.held_item.shows("nutrition") and not player.monitor and not bag.bag_open
			model.transform=ration_pose(key,float(meal.time),shift+lower)
			if key=="water": Props.Meals.Spring.level(model,Props.Meals.Spring.after_sip(float(meal.time)))
			elif key in Props.Meals.MENU: Props.Meals.tasted(model,key,float(meal.time)>=.92)
		if key=="pizza": model.rotation=Vector3(-.55,PI,.08)
		if key in ["hatch_bar","hatch_brace"] and model.visible:
			var work="pin" if key=="hatch_bar" else "bar"
			if is_instance_valid(chapter) and chapter.active and chapter.five_day.enabled():
				# The world model takes over as the bar descends to its seat.
				var held=chapter.public.five_day.holds.get(work,{})
				model.visible=not held.get("engaged",true) or float(held.get("progress",0))<=0.
			var bar=Basis.from_euler(Vector3(-.25,-.59,1.51))*Basis(Vector3.UP,.67)
			model.transform=Transform3D(bar,Vector3(.185,-.21,-.705)+shift+lower)
			if model.visible and is_instance_valid(player.equipment) and player.equipment.palms.has("right"):
				carry_hand(player.equipment,key,model)
		if key=="portable_power" and model.visible:
			var face=model.get_child(0)
			if is_instance_valid(chapter) and chapter.active:
				preload("res://scripts/campaign/five_day_charge_panel.gd").readout(face,chapter.public)
			model.transform=station_grip.pose(self,chapter,model,shift,lower,stow)
			continue
		if model.visible and Props.BUNDLES.has(key):
			var pile=key=="dirty_laundry"
			var pose=Vector3(.20 if pile else .31,-.20,-.055)
			var rest=Vector3(.335,-.194,-.91) if pile else Vector3(.303,-.199,-.81)
			if key in ["dirty_sheet","returned_coat"]: rest=Vector3(.253,-.178,-.69)+Vector3(-.035,.023,-.093)*reach
			model.transform=Transform3D(Basis.from_euler(pose),rest+shift+lower)
		if key=="repair_stock" and model.visible:
			drive_fastener(chapter,delta)
			var turn=0.0
			if is_instance_valid(chapter) and chapter.active and chapter.five_day.enabled():
				var f=chapter.public.five_day
				var job=str(chapter.five_day.local_hold)
				if f.event=="D3-05" and job.ends_with("_fit"):
					var frame=job.get_slice("_",0)
					var work=f.world.reinforcement.doors[frame].get("work",{})
					if int(work.get("actor",0))==player.peer_id:
						turn=sin(PI*float(work.get("elapsed",0))/float(chapter.five_day.reinforcement.WORK_SECONDS[frame]))
			model.transform=Transform3D(Basis.from_euler(Vector3(.16,-.17,-.12+.22*turn)),Vector3(.26,-.183,-.52)+shift+lower+Vector3(-.026,.026,-.082)*turn)
		if key=="powerbank":
			model.transform=Transform3D(Basis.from_euler(Vector3(.30,-.24,-.14)),Vector3(.218,-.147,-.487)+shift+lower)
		if key=="phone":
			var code=chapter.social.payload(player.peer_id) if is_instance_valid(chapter) and chapter.social.views.get(player.peer_id,{}).get("kind","")!="" else ""
			var screen=model.get_node("PhoneItemScreen") as MeshInstance3D
			if model.visible and is_instance_valid(chapter) and chapter.enabled:
				preload("res://scripts/campaign/phone_device.gd").sync_portable(screen,chapter,player.peer_id,code)
				lock_slip.offer(chapter)
			var sharing=is_instance_valid(chapter) and chapter.handbook.phone.juxin.world_show and not code.is_empty()
			var at_ear=not sharing and answering(chapter)
			receiver_lift=move_toward(receiver_lift,1. if at_ear else 0.,delta*5.) if model.visible and not sharing else 0.
			var lift=smoothstep(0.,1.,receiver_lift)
			var angle=Vector3(-.05,PI-.19 if sharing else -.19,.04)+Vector3(.14,-1.1,-.18)*lift
			var pos=Vector3(.222,-.14 if sharing else -.197,-.58 if sharing else -.525)+Vector3(.25,.24,.30)*lift
			# Clear the lower-right sightline without interrupting the call
			# pose, the QR display, the actual grip or the equipped slot.
			if not sharing and lift==0.:
				var inspect=smoothstep(0.,1.,player.study.phase)
				pos+=Vector3(.045,-.112,.006)*inspect
				angle+=Vector3(-.17,0.,-.12)*inspect
				if model.visible and is_instance_valid(chapter) and chapter.enabled:
					var buzz=chapter.services.notifications.vibration()
					pos.x+=.0025*buzz
					angle.z+=.018*buzz
			# The close-up fits the hand. Keep the physical scanner and QR
			# corners in the full-size world rig unchanged.
			model.transform=Transform3D(Basis.from_euler(angle).scaled(Vector3.ONE*.75),pos+shift+lower)
			# The panel closes before the 3D phone finishes lowering.
			# Never draw the first-person phone underneath that same device.
			if is_instance_valid(chapter):
				var device=chapter.handbook.phone.device
				if (chapter.panel.visible and chapter.modal_key=="handbook") or (is_instance_valid(device) and device.visible):
					model.hide()
		if key=="lure" and action=="lure":
			model.position.z-=.16*reach
			if progress>.68: model.hide()
		if model.visible and key==item and stow>0.: model.basis=swing*model.basis
	player.lamp.visible=player.effective_flashlight()
	light_obstructed=false
	if player.held_light.visible or player.lamp.visible:
		var lens=player.held_light.global_transform*Props.marker_transform(player.held_light,"Lens")
		var origin=overlay_to_world(lens.origin)
		var forward=overlay_to_world(lens*Vector3(0,0,-.05))-origin
		var up=overlay_to_world(lens*Vector3(0,.05,0))-origin
		player.lamp.global_transform=Transform3D(Basis.looking_at(forward.normalized(),up.normalized()),origin)
		var query=PhysicsRayQueryParameters3D.create(player.camera.global_position,player.lamp.global_position,9)
		var hit=player.get_world_3d().direct_space_state.intersect_ray(query); light_obstructed=not hit.is_empty()
		if light_obstructed: player.lamp.global_position=hit.position+hit.normal*.025
	optics.follow(player,delta,light_obstructed)
	if player.held_light.visible: hand.update_torch(player.held_light,player.lamp.visible,delta)
	var pulling=item=="none" and is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D4-02" and not chapter.five_day.preparation.boarding.local_work(player).is_empty()
	if not lighting.update(player,chapter,delta,item!="none" or pulling or retreat or knock_at>=0. or contact.age>=0.):
		var energy=1.1 if player.flashlight else .45
		if pulling: energy=.62 if chapter.five_day.local_hold=="board_release" else .21
		fill.light_energy=lerpf(fill.light_energy,energy,blend)
	if knock_at>=0.:
		var age=float(chapter.public.total_time)-knock_at if is_instance_valid(chapter) and chapter.active else -1.
		if age<0. or age>.38 or item!="none": knock_at=-1.
		elif is_instance_valid(player.equipment) and player.equipment.palms.has("right"):
			reach_hand(player.equipment,age)
	if retreat: pull_line(chapter,item)
	if pulling:
		chapter.five_day.preparation.boarding.draw_hand(player,self)
	elif is_instance_valid(chapter) and chapter.active and is_instance_valid(chapter.slap.palm) and chapter.slap.palm.visible:
		chapter.slap.palm.sleeve(self)
	elif contact.age>=0. and not retreat and knock_at<0. and not driver_hand.visible():
		presented_contact=true
		if not contact.left and item!="none" and not contact.loose_id.is_empty() and not contact.taking and player.inventory.equipped in [contact.slot,"none"]:
			# The world projection already owns a dropped item. Do not
			# draw a second one through the old slot's lowering phase.
			player.held_light.hide(); player.held_detector.hide()
			if item_models.has(item): item_models[item].hide()
		contact.draw(self,delta)

func stow_for_contact(delta: float):
	for model in item_models.values(): model.hide()
	player.held_detector.hide(); player.held_light.hide(); player.lamp.hide()
	shown_item="none"
	if not lighting.update(player,player.game.campaign,delta,true): fill.light_energy=.53

# Fill only the interval between the moving box and the original paired
# skins. Once cargo is drawn, ParcelHold owns both wrists again.
func bridge_carton(day,delta: float) -> bool:
	var slide=day.dispatch
	var giving=slide.placing==player.peer_id
	var pan=slide.receiver==player.peer_id
	var lifting=slide.travel>=0. and slide.carrier==player.peer_id
	if not (giving or pan or lifting) or player.downed or player.traversing or player.game.ui_block: return false
	if giving:
		if player.inventory.equipped not in ["none","parcel"]: return false
	elif player.inventory.equipped!="parcel" or (player.held_item.current=="cargo" and not slide.receiving): return false
	var box=day.parcel
	if not is_instance_valid(box) or not box.visible or not is_instance_valid(player.equipment) or not player.equipment.palms.has("right"): return false
	var cam=player.camera
	if cam.is_position_behind(box.global_position) or cam.global_position.distance_squared_to(box.global_position)>6.25: return false
	var size=cam.get_viewport().get_visible_rect().size
	if not slide.receiving and cam.unproject_position(box.global_position).y>size.y*1.32: return false
	var t=slide.travel if not pan else slide.release
	var extend=1.-smoothstep(.086,slide.SET_DOWN,t) if giving else smoothstep(.0,.097,t)
	var grasp=1.-smoothstep(.059,.143,t) if giving else smoothstep(.026,.108,t)
	stow_for_contact(delta)
	prepare_hand(player.equipment)
	if not is_instance_valid(driver_hand.model): driver_hand.build(player)
	driver_hand.match_sleeve(hand)
	driver_hand.model.show()
	if pan and slide.receiving:
		player.held_arms.show()
		counter_lift.draw(self,box,slide)
		return true
	var axis=cam.get_camera_transform().basis.inverse()*box.global_basis
	var grip=Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN)
	var focal=view_camera.get_camera_projection().y.y/cam.get_camera_projection().y.y
	var eye=view_camera.global_position
	var bottom=Vector3(0,1,-1./view_camera.get_camera_projection().y.y).normalized()
	for side in [-1.,1.]:
		var palm=hand if side>0. else driver_hand
		# Carry's middle fingertip is 89 mm forward of its wrist rest.
		# The thumb rests 85 mm higher, just on the lid seam.
		var rim=box.to_global(Vector3(side*day.Grip.RIM,day.Grip.RISE,.007))
		if cam.is_position_behind(rim):
			palm.model.hide()
			continue
		var uv=cam.unproject_position(rim)/size
		var depth=clampf(-cam.to_local(rim).z*focal,.54,.86)
		var seat=view_camera.project_position(uv*Vector2(viewport.size),depth)
		var face=axis
		if side<0.:
			seat=Basis.FLIP_X*seat
			face=Basis.FLIP_X*face*Basis.FLIP_X
		seat=Vector3(.36,-.48,-.34).lerp(seat-face*grip*Vector3(-.089,0.,-.013),extend)
		seat.x+=.034*(1.-grasp)
		var error=palm.place(Transform3D(face*grip,seat),"Carry",grasp)
		var pad=carton_pad(palm)
		if grasp>0. and pad.z<-.02:
			var touch=view_camera.project_position(uv*Vector2(viewport.size),-pad.z)
			if side<0.: touch=Basis.FLIP_X*touch
			var correction=(touch-pad)*grasp
			palm.model.global_position+=correction
			pad+=correction
		tuck_sleeve(eye,bottom,palm,pad)
		if side<0.:
			driver_error=error
			palm.model.global_transform=Transform3D(Basis.FLIP_X,Vector3.ZERO)*palm.model.global_transform
		else: grip_error=error
	player.held_arms.show()
	return true

func carton_pad(palm) -> Vector3:
	# Point on the inside skin of the baked middle distal phalanx.
	return palm.bone_pose(palm.rig.find_bone("MiddleTip"))*Vector3(-.001,.017,-.010)

# The pocket snips point along -Z; the forged working pair points along
# +X. Turn the symmetric casting over at its rivet to offer the handles
# first. Open the fingers only after Zhou has closed his hand.
func pass_pliers(worker):
	var prop=item_models.get("repair_pliers")
	if not is_instance_valid(prop) or not prop.is_visible_in_tree() or not hand.visible() or not contact.available(player): return
	if not overlay.visible or not player.held_item.shows("repair_pliers") or worker.final_pose.is_empty(): return
	exchange=worker; offer_ticks=Time.get_ticks_msec()
	offer_start=prop.global_transform
	hand.place(offer_start,"Pliers",1.)
	pinch=preload("res://scripts/campaign/pliers_pinch.gd").new(hand)
	var basis=player.camera.get_camera_transform().basis*offer_start.basis
	var frame=Basis(-basis.z,-basis.x,basis.y)
	var pin=offer_start*Vector3(0,0,-.023)
	worker.offered=Transform3D(frame,overlay_to_world(pin))
	worker.giver=weakref(self)
	prop.hide()

func end_offer():
	exchange=null
	# Resample the original clip even if a quick cancellation returns
	# immediately to the same item at exactly the same squeeze.
	if pinch!=null and hand.clip=="Pliers": hand.curl=-1.
	pinch=null

func follow_pliers(worker,tool: Transform3D):
	var cam=player.camera
	var t=worker.t
	var land=smoothstep(0.,worker.CATCH_AT,t)
	# Slide the presenting fingers up the closed tool before its handles
	# arrive in Zhou's palm. Do not superimpose two fists on one grip.
	var pad=tool*Vector3(-.055,0.,0.).lerp(worker.OFFER_PAD,smoothstep(.0,.155,t))
	if not cam.is_position_in_frustum(pad) or not is_instance_valid(player.equipment):
		end_offer()
		player.held_arms.hide()
		return
	var uv=cam.unproject_position(pad)/cam.get_viewport().get_visible_rect().size
	var relax=smoothstep(worker.CLOSED_AT,.308,t)
	var back=smoothstep(.273,worker.LET_GO,t)
	var axis=cam.get_camera_transform().basis.inverse()*tool.basis
	var frame=Basis(-axis.y,axis.z,-axis.x)
	var across=Contact.project_axis(cam,pad,tool.basis.x,false,Vector3.RIGHT)
	var present=smoothstep(0.,.095,t)
	frame=frame.slerp(pinch.frame(across),present)
	var depth=lerpf(-offer_start.origin.z,.78,land)
	var seat=view_camera.project_position(uv*Vector2(viewport.size),depth)
	var socket=Vector3(0,0,.032)
	var turn=frame.slerp(offer_start.basis,back)
	var retreat=seat.lerp(Vector3(.265,-.51,-.39),back)+Vector3(.045,-.024,.026)*sin(PI*back)
	var pose=Transform3D(turn,retreat-turn*socket)
	prepare_hand(player.equipment)
	grip_error=hand.place(pose,"Pliers",1.-relax)
	var close=present*(1.-relax)
	pinch.close(hand,close)
	var pads=pinch.index_pad(hand).lerp(pinch.thumb_pad(hand),.5)
	hand.model.global_position+=(retreat-pads)*close
	var bottom=Vector3(0,1,-1./view_camera.get_camera_projection().y.y).normalized()
	tuck_sleeve(view_camera.global_position,bottom,hand,retreat)
	player.held_arms.show()

func fit_clutch(uv: Vector2,axis: Vector3,extension: float,pressure: float,roll: float,left: bool):
	var equipment=player.equipment
	if not is_instance_valid(equipment) or not equipment.palms.has("right"): return
	fit_hand(equipment)
	var palm=driver_hand if left else hand
	if left:
		if not is_instance_valid(palm.model): palm.build(player)
		palm.match_sleeve(hand)
		# bind_sleeve will restore the right hand if it still has an item.
		hand.model.hide()
	palm.model.show()
	var eye=view_camera.global_position
	var at=view_camera.project_position(uv*Vector2(viewport.size),.62)
	if left: at=Basis.FLIP_X*at
	var seat=eye+(at-eye).limit_length(.82)
	var error=palm.clutch(seat,axis,extension,pressure,roll)
	var lens=view_camera.get_camera_projection().y.y
	tuck_sleeve(eye,Vector3(0,1,-1./lens).normalized(),palm)
	if left:
		palm.model.global_transform=Transform3D(Basis.FLIP_X,Vector3.ZERO)*palm.model.global_transform
		driver_error=error
	else: grip_error=error
	player.held_arms.show()

# Both grips are real, differently sized cylinders. Follow the animated
# tangent of the bail and suction bar. Release the first before reaching
# for the next; a peer's progress alone never pulls a local hand forward.
func glaze(handle: Node3D,press,delta: float):
	stow_for_contact(delta)
	if not player.camera.is_position_in_frustum(handle.global_position):
		glass_part=null; work_reach=0.; glass_release=-1.
		return
	if glass_part!=handle:
		work_reach=0.; glass_axis=Vector3.RIGHT
	glass_part=handle; glass_release=-1.
	work_reach=minf(.14,work_reach+delta)
	var cam=player.camera
	glass_uv=cam.unproject_position(handle.global_position)/cam.get_viewport().get_visible_rect().size
	glass_axis=Contact.project_axis(cam,handle.global_position,handle.global_basis.x,false,glass_axis)
	var tab=handle==press.latch
	var pressure=.99 if tab else (.86+.12*smoothstep(.646,.84,press.progress))*(1.-smoothstep(.968,.996,press.progress))
	glass_pressure=pressure*smoothstep(.037,.108,work_reach)
	glass_roll=press.toggle.rotation.x*.55 if tab else press.suction.rotation.x*.59
	glass_extension=smoothstep(0.,.086,work_reach)
	if not tab: glass_extension*=1.-smoothstep(.979,1.,press.progress)
	fit_clutch(glass_uv,glass_axis,glass_extension,glass_pressure,glass_roll,false)

# The stock stays in the right hand. Reuse its dressed, skinned rig
# reflected about the centre of the equipment lens for the free hand.
func drive_fastener(chapter,delta: float):
	var handle=null
	if is_instance_valid(chapter) and chapter.active and chapter.five_day.enabled() and chapter.five_day.holding_task():
		handle=chapter.five_day.reinforcement.hand_contact(player)
	if not is_instance_valid(handle) or not player.camera.is_position_in_frustum(handle.global_position):
		driver_age=0.
		return
	var uv=player.camera.unproject_position(handle.global_position)/player.camera.get_viewport().get_visible_rect().size
	var outfit=player.equipment
	if not is_instance_valid(outfit) or not outfit.palms.has("right"):
		driver_age=0.
		return
	if not is_instance_valid(driver_hand.model): driver_hand.build(player)
	fit_hand(outfit)
	driver_hand.match_sleeve(hand)
	driver_hand.model.show()
	driver_age=minf(driver_age+delta,.14)
	if handle is Marker3D:
		driver_error=ratchet_clutch(handle,uv)
	else:
		# The last inner-door action slides a pin, not a ratchet.
		var at=view_camera.project_position(uv*Vector2(viewport.size),.615)
		driver_error=driver_hand.reach(driver_age,Basis.FLIP_X*at,true)
	driver_hand.model.global_transform=Transform3D(Basis.FLIP_X,Vector3.ZERO)*driver_hand.model.global_transform

func ratchet_clutch(handle: Marker3D,uv: Vector2) -> float:
	# Match both the centre and the axis of the Clutch bore to the moving
	# grip. The equipment lens is fixed at 58 degrees; the world lens isn't.
	var camera=player.camera as Camera3D
	var local=camera.get_camera_transform().affine_inverse()*handle.global_transform
	var lens=view_camera.get_camera_projection().y.y
	var ratio=camera.get_camera_projection().y.y/lens
	# Keep the grip on its sightline, but take up only half the travel from
	# the ready position. The low garage rails can be two metres from the
	# eyes. Their world socket stays seated; the arm never grows to meet it.
	var eye=view_camera.global_position
	var matched=-local.origin.z/(ratio*1.42) # 27 mm finger bore / 38 mm grip
	var depth=lerpf(.54,maxf(.54,matched),.5)
	var at=Basis.FLIP_X*view_camera.project_position(uv*Vector2(viewport.size),depth)
	var seat=eye+(at-eye).limit_length(1.)
	# Project the lever tangent, not its foreshortened 3D rotation. In the
	# closer lens this keeps the knuckles clear of the moving socket head.
	var axis=local.basis.x-local.origin*(local.basis.x.z/local.origin.z)
	var across=Vector3(axis.x,-axis.y,0).normalized()
	if across.is_zero_approx(): across=Vector3.RIGHT
	var push=Vector3(-.32,.76+.07*across.y,-.58+.15*across.y).slide(across)
	var reach=push.normalized()
	var basis=Basis(across,reach,across.cross(reach))
	var pos=Vector3(.27,-.46,-.36).lerp(seat,smoothstep(0.,.08,driver_age))
	var error=driver_hand.place(Transform3D(basis,pos),"Clutch",smoothstep(.04,.105,driver_age),true)
	tuck_sleeve(eye,Vector3(0,1,-1./lens).normalized())
	return error

func tuck_sleeve(eye: Vector3,normal: Vector3,palm=null,anchor: Vector3=Vector3.INF):
	# The sleeve is 345 mm long and open at the shoulder. Keep its last
	# 10 mm and the whole 60 mm radius below the bottom frustum plane.
	const LENGTH=.335
	const RADIUS=.067
	if palm==null: palm=driver_hand
	var upper=palm.bone_pose(palm.sleeve)
	var back=-upper.basis.y
	var height=normal.dot(upper.origin-eye)+RADIUS
	if height+normal.dot(back)*LENGTH<=0.: return
	# Turn the upper arm about the elbow, keeping a component towards
	# the body. For a high aim, shorten the reach along the same ray.
	var drop=clampf(height/LENGTH,-.94,.94)
	var shoulder=back.slide(normal).normalized()*sqrt(1.-drop*drop)-normal*drop
	var elbow=palm.bone_pose(palm.forearm)
	palm.rig.set_bone_pose_rotation(palm.sleeve,Quaternion(Vector3.DOWN,elbow.basis.inverse()*shoulder))
	var excess=height-LENGTH*drop
	if excess>0.:
		var ray=(anchor if anchor.is_finite() else palm.model.global_position)-eye
		palm.model.global_position-=ray*minf(.55,excess/maxf(.001,normal.dot(ray)))

# Anchor the palm to the granted moving part. A paused latch keeps
# its throw, not the operator's hand; watching a teammate never stows gear.
func work_grip(chapter) -> Node3D:
	var day=chapter.five_day
	var f=chapter.public.five_day
	if day.hold_event!=f.event or not day.hold_attempt.get("live",false): return null
	if int(f.holds.get(day.local_hold,{}).get("actor",0))!=player.peer_id: return null
	if day.hold_event=="D3-06": return day.night.work_grip(day.local_hold)
	if day.hold_event=="D2-04" and is_instance_valid(day.alley.fittings):
		if not f.holds[day.local_hold].get("released",false):
			return day.alley.fittings.handle(day.local_hold)
	if day.hold_event=="D2-01" and day.local_hold=="glass":
		if player.downed or player.traversing or player.inventory.equipped!="replacement_glass": return null
		if not f.holds.glass.get("released",false) and is_instance_valid(day.window.press):
			return day.window.press.local_grip()
	if day.hold_event=="D2-02" and day.local_hold=="latch":
		var lock=day.laundry.fittings
		if is_instance_valid(lock) and lock.progress>0. and not lock.locked: return lock.grip
	elif day.hold_event=="D2-03":
		var bay=day.fuel.stage
		if not is_instance_valid(bay) or not bay.is_visible_in_tree(): return null
		if day.local_hold=="cart" and int(f.world.fuel.cart_owner)==player.peer_id: return bay.cart_grip
		if day.local_hold=="isolate" and f.world.fuel.gate<1.: return bay.slide_grip
	return null

func follow_through(age: float,delta: float):
	for model in item_models.values(): model.hide()
	player.held_light.hide(); player.held_detector.hide()
	shown_item="none"
	prepare_hand(player.equipment)
	var open=smoothstep(0.,.087,age)
	var fall=smoothstep(.102,.32,age)
	var pos=Vector3(.245,-.213,-.51).lerp(Vector3(.122,-.093,-.655),open)
	pos=pos.lerp(Vector3(.287,-.615,-.33),fall)
	var wrist=Vector3(.12,.18,-.05)+Vector3(-.5,-.35,.30)*open*(1.-fall)
	grip_error=hand.place(Transform3D(Basis.from_euler(wrist),pos),"Bottle",.64*(1.-open))
	if not lighting.update(player,player.game.campaign,delta,true): fill.light_energy=.53
	player.held_arms.show()

# Stow the model, not the inventory slot. Match the rotating pin even
# when the player changes their gaze, aspect ratio or field of view.
func operate_latch(handle: Node3D,age: float,delta: float,grip: String):
	stow_for_contact(delta)
	if not player.camera.is_position_in_frustum(handle.global_position): return
	if not is_instance_valid(player.equipment) or not player.equipment.palms.has("right"): return
	contact.hold(self,handle,age,grip)

func operate(handle: Node3D,age: float,delta: float,cart: bool=false):
	for model in item_models.values(): model.hide()
	player.held_detector.hide(); player.held_light.hide(); player.lamp.hide()
	shown_item="none"
	var at=handle.to_global(CartGrip.AXLE) if cart else handle.global_position
	if not player.camera.is_position_in_frustum(at): return
	if not is_instance_valid(player.equipment) or not player.equipment.palms.has("right"): return
	var uv=player.camera.unproject_position(at)/player.camera.get_viewport().get_visible_rect().size
	if not lighting.update(player,player.game.campaign,delta,true): fill.light_energy=.53
	if cart:
		CartGrip.push(self,handle,at,uv,age)
		return
	var seat=view_camera.project_position(uv*Vector2(viewport.size),.60)
	reach_hand(player.equipment,age,seat,true)

# Project the moving handle into the equipment lens. The wrist follows the
# actual cord even if we are still running or turning to look back.
func pull_line(c,item: String):
	var state=c.public.five_day.world.alley
	if int(state.get("pulled_by",0))!=player.peer_id: return
	var age=float(c.public.total_time)-float(state.pulled_at)
	if age<0. or age>.37 or not is_instance_valid(player.equipment) or not player.equipment.palms.has("right"): return
	var chain=c.five_day.alley.fittings.chain
	var catch_at=chain.global_position
	if not player.camera.is_position_in_frustum(catch_at): return
	var uv=player.camera.unproject_position(catch_at)/player.camera.get_viewport().get_visible_rect().size
	var grip=view_camera.project_position(uv*Vector2(viewport.size),.55)
	if item_models.has(item): item_models[item].hide()
	player.held_light.hide()
	reach_hand(player.equipment,age,grip)

# The final actor pose decides whether there is an item to hold. Attach to
# its visible counterpart, not the proportions or orientation of the world rig.
func bind_sleeve(equipment,serving: String="",portion: Node3D=null):
	if not is_instance_valid(stage) or not overlay.visible or not player.local or player.captured or player.death_until>player.game.state.get("elapsed",0): return
	if is_instance_valid(signature) and signature.sheet.visible: return
	# Called after push.present. Slot raising can overlap the pull-in;
	# only draw the original eye sleeves once they inherit the load.
	if counter_lift.active and equipment.push.active:
		if is_instance_valid(equipment.push.sleeves): equipment.push.sleeves.hide()
		return
	var key=equipment.current_item if serving.is_empty() else serving
	if key=="cargo":
		var folder=item_models.get(key)
		if is_instance_valid(folder) and folder.visible:
			# The binder opens towards the right. Grip the spine from the
			# left without reflecting its cover or any of the serial text.
			prepare_hand(equipment)
			var reflect=Transform3D(Basis.FLIP_X,Vector3.ZERO)
			var pose=(reflect*folder.global_transform*reflect).translated_local(Vector3(.105,-.05,-.002))
			pose.basis*=Basis.from_euler(Vector3(.12,-.51,0))
			grip_error=hand.place(pose,"Paper",.70)
			hand.model.global_transform=reflect*hand.model.global_transform
			player.held_arms.show()
		return
	if key not in Props.SLEEVED and not Props.Docs.supports(key) and not Props.Gear.supports(key): return
	var item=equipment.items.get(key) if serving.is_empty() else portion
	if not is_instance_valid(item): return
	var shown=player.held_light if key=="flashlight" else player.held_detector if key=="detector" else item_models.get(key)
	# The local actor deliberately hides its world handset outside sharing
	# and camera mode. Its view model still needs a hand on the rail.
	if not is_instance_valid(shown) or not shown.visible or (not item.visible and key!="phone"): return
	if key=="flashlight" and equipment.flashlight_pose.is_empty(): return
	carry_hand(equipment,key,shown)

func carry_hand(equipment,key: String,shown: Node3D):
	prepare_hand(equipment)
	if key=="medical_card":
		var writing=shown.get_node("BedsideWriting")
		if writing.visible and writing.pen.visible:
			writing.view_hands(self)
			return
	if key=="portable_power": station_grip.hold(self,shown)
	else: grip_error=hand.carry(key,shown,player.held_item.lowered)
	player.held_arms.show()

# Sampling the outfit reads mesh and texture data back from the GPU.
# Fit the local sleeve behind the loading curtain, without showing a prop
# or changing the equipped item. The costume guard also handles reconnects.
func fit_hand(equipment):
	if not is_instance_valid(hand.model):
		hand.build(player)
		hand.model.hide()
	hand.dress(equipment)

func prepare_hand(equipment):
	fit_hand(equipment)
	hand.model.show()

func reach_hand(equipment,age: float,handle: Vector3=Vector3.INF,overhand: bool=false):
	prepare_hand(equipment)
	grip_error=hand.reach(age,handle,overhand)
	player.held_arms.show()

func ration_pose(item: String,t: float,offset: Vector3) -> Transform3D:
	var raise=smoothstep(.13,.83,t)*(1.0-smoothstep(1.05,1.47,t))
	var start=Vector3(.174,-.194,-.513)
	var end=Vector3(.048,-.171,-.244)
	var tilt=.12+raise*(1.40+.09*smoothstep(.85,1.04,t))
	var turn=-.52
	var lower=1.16
	if item in Props.Catalog.Food.CANS:
		turn=.18
		end.z+=.1-Props.Can.HEIGHT[item]*.001
	elif item!="water":
		# Ease back from the lips before the hand drops. The cut edge
		# faces the lens; keep the bowl steady enough to see inside.
		var pastry=item in ["bread","muffin","sandwich"] or item in Props.Meals.SNACKS
		raise=smoothstep(.13,.83,t)*(1.-smoothstep(.98,1.34,t))
		turn=.43+raise*.42 if pastry else .05
		end=Vector3(.051,-.146,-.235) if pastry else Vector3(.039,-.14,-.282)
		tilt=.12+raise*.16 if pastry else .18+raise*.20
		lower=1.31
	var pose=Basis(Vector3.BACK,-.05+raise*.08)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.UP,turn)
	return Transform3D(pose,start.lerp(end,raise)+offset*(1.0-.85*raise)+Vector3.DOWN*.44*smoothstep(lower,1.5,t))

func overlay_to_world(point: Vector3) -> Vector3:
	# Match normalized screen coordinates at the same camera-space depth.
	# Camera APIs include each viewport's aspect/keep mode and the overlay's
	# -0.028 m camera offset; the main 79->83 degree FOV is read every call.
	var rect=player.camera.get_viewport().get_visible_rect()
	var uv=view_camera.unproject_position(point)/Vector2(viewport.size)
	var depth=-(view_camera.get_camera_transform().affine_inverse()*point).z
	return player.camera.project_position(rect.position+uv*rect.size,depth)

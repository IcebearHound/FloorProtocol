extends RefCounted

# Equipment retains its own depth buffer, action motion and lighting.
# Reuse the local avatar's actual right arm where we have a stable grasp.
const Grip=preload("res://scripts/equipment_grip.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
# Keep the tail indicator above the action rail, including at a jog.
const LIGHT_POSITION=Vector3(.265,-.194,-.494)
var player: Node3D
var viewport: SubViewport
var stage: Node3D
var view_camera: Camera3D
var overlay: CanvasLayer
var surface: TextureRect
var fill: DirectionalLight3D
var lighting=preload("res://scripts/held_lighting.gd").new()
var clock=0.0
var receiver_lift=0.
var chase_lower=0.
var knock_at=-1.
var sway=Vector2.ZERO
var last_look=Vector2.ZERO
var light_obstructed=false
var item_models={}
var shown_item="flashlight"
var sleeve_source: WeakRef
var sleeve_parts=[]
var sleeve_solver
var sleeve_bones=PackedInt32Array()
var grip_error=0.0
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
	viewport.msaa_3d=Viewport.MSAA_2X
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
	for pair in [["badge","scifi/Prop_KeyCard",.12],["terminal","exploration/Thermal_Camera",.23]]:
		var holder=Node3D.new(); stage.add_child(holder)
		var mesh=library.place(holder,pair[1],Vector3.ZERO,pair[2],-1)
		mesh.position-=library.bounds(mesh).get_center()
		player.prepare_viewmodel(holder); holder.hide(); item_models[pair[0]]=holder
	var bank=preload("res://scripts/powerbank_model.gd").create(); stage.add_child(bank); player.prepare_viewmodel(bank); bank.hide(); item_models.powerbank=bank
	last_look=Vector2(player.yaw,player.pitch)
	update(0)

func resize(): viewport.size=Vector2i(player.get_viewport().get_visible_rect().size)
func dispose():
	sleeve_parts.clear()
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; surface.texture=null
	if player.get_viewport().size_changed.is_connected(resize): player.get_viewport().size_changed.disconnect(resize)
func conceal():
	for model in item_models.values(): model.hide()
	overlay.hide(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	player.held_arms.hide(); player.held_light.hide(); player.held_detector.hide()
	last_look=Vector2(player.yaw,player.pitch); sway=Vector2.ZERO
func execution_pose(t: float,dropped: Transform3D):
	for model in item_models.values(): model.hide()
	overlay.show(); viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	player.held_arms.hide(); player.held_detector.hide()
	var falling=maxf(0,t-.3)
	player.held_light.transform=dropped
	player.held_light.position+=Vector3(.35*falling,-.8*falling-3.5*falling*falling,.08*falling)
	player.held_light.basis=dropped.basis*Basis.from_euler(Vector3(falling*4,falling*2,-falling*3))
	player.held_light.visible=t<.85
func update(delta: float,running: bool=false,speed: float=0):
	# Equipment belongs to the player's eyes. A fixed observation or narrative
	# camera has no first-person hands layered over its image.
	var station=player.game.field_devices
	var loading=is_instance_valid(station) and station.inspecting() and player.held_item.shows("fuse") and player.inventory.equipped=="fuse" and not player.game.state.fuses_installed
	if not loading and player.get_viewport().get_camera_3d()!=player.camera: conceal(); return
	var chapter=player.game.campaign
	if player.game.state.get("metro",{}).has("escort") and player.game.hud.rules_visible: conceal(); return
	if is_instance_valid(chapter) and chapter.enabled and is_instance_valid(chapter.panel) and chapter.panel.visible: conceal(); return
	if is_instance_valid(chapter) and chapter.active and is_instance_valid(chapter.safe07.service_view) and chapter.safe07.service_view.comparing>0.:
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and not chapter.five_day.camp.operating(player.peer_id).is_empty():
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D2-04" and chapter.five_day.local_hold in ["isolate","module","cover"] and Input.is_physical_key_pressed(KEY_E):
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D3-02" and Input.is_physical_key_pressed(KEY_E):
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D2-03" and chapter.five_day.local_hold in ["cart","isolate"] and Input.is_physical_key_pressed(KEY_E) and chapter.five_day.hold_attempt.get("live",false):
		conceal(); return
	if is_instance_valid(chapter) and chapter.active and player.inventory.equipped=="window_boards" and preload("res://scripts/campaign/five_day_emergency_boards.gd").carrying(chapter.public,player.peer_id): conceal(); return
	if is_instance_valid(chapter) and chapter.active and player.inventory.equipped=="well_bypass" and preload("res://scripts/campaign/five_day_well_repair.gd").carrying(chapter.public,player.peer_id): conceal(); return
	if is_instance_valid(chapter) and is_instance_valid(chapter.handbook.phone.camera_app) and chapter.handbook.phone.camera_app.live: conceal(); return
	if is_instance_valid(player.game.reception) and player.game.reception.talking: conceal(); return
	if player.dev_third_person or (is_instance_valid(player.game.campaign) and player.game.campaign.active and not player.game.campaign.actions.talking.is_empty()): conceal(); return
	if player.hidden or player.captured or player.death_until>player.game.state.get("elapsed",0): conceal(); return
	overlay.show(); viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS; player.held_arms.hide()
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
			operate(latch.part,latch.age,delta)
			return
	var bag=player.inventory; var acting=bag.busy(player); var progress=bag.progress(player)
	var action=bag.action if acting else ""
	var item=player.held_item.current; shown_item=item
	var meal={}
	if item=="nutrition" and is_instance_valid(chapter) and chapter.active:
		var fx=chapter.nutrition_view.effects.get(player.peer_id,{})
		if not fx.is_empty() and fx.station.is_empty() and fx.item!="pizza" and fx.item in chapter.Nutrition.FOODS:
			meal=fx; item=meal.item
	if item not in ["none","flashlight","detector","nutrition","cargo","well_bypass","window_boards"] and not item_models.has(item):
		var prop=Props.create(item,player.game.world.library); stage.add_child(prop)
		if Grip.supports(item): prepare_held(prop)
		else: player.prepare_viewmodel(prop)
		prop.hide(); item_models[item]=prop
	var filing=item=="cargo" and player.game.state.get("case_carrier",0)==player.peer_id
	if filing and not item_models.has("cargo"):
		var folder=preload("res://scripts/facility_dossier.gd").new()
		stage.add_child(folder); folder.build(); player.prepare_viewmodel(folder)
		item_models.cargo=folder
	var scanning=item=="detector"
	clock+=delta
	var blend=1-exp(-delta*12); var look=Vector2(player.yaw,player.pitch)
	sway=sway.lerp(Vector2(angle_difference(last_look.x,look.x),look.y-last_look.y).limit_length(.08)*.3,blend); last_look=look
	var amount=minf(speed/3,1) if player.game.head_bob else 0.0
	var shift=Vector3(-sway.x,sway.y+sin(clock*1.7)*.002,0)+Vector3(sin(player.bob*.5)*.004,sin(player.bob)*.004,0)*amount
	var reach=sin(progress*PI) if acting else 0.0
	var lower=Vector3(0,-.16,.06)*reach if action in ["equip","bag"] else Vector3(0,.02,-.02)*reach
	var stow=smoothstep(0.,1.,player.held_item.lowered)
	var swing=Basis.IDENTITY
	if stow>0. and meal.is_empty() and Grip.supports(item):
		# The old straight drop spent most of the switch below the screen.
		# Draw in an arc from the right hip, leaving the last part of the
		# travel for clearing large objects. Reversal retraces the same arc.
		lower+=Vector3(.052,-.19,.05)*stow+Vector3(0,-.46,.13)*pow(stow,4)
		swing=Basis.from_euler(Vector3(-.18,.04,-.22)*smoothstep(.15,1.,player.held_item.lowered))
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
	player.held_detector.transform=Transform3D(swing*Basis.from_euler(Vector3(.65,.17,-.06)),Vector3(.211,-.18,-.52)+shift+lower)
	player.held_detector.visible=player.held_item.shows("detector") and not player.monitor and not bag.bag_open
	for key in item_models:
		var model=item_models[key]
		model.visible=player.held_item.shows(key) and not player.monitor and not bag.bag_open and not (key=="powerbank" and player.game.ui_block)
		model.transform=Transform3D(Basis.from_euler(Vector3(.12,PI,-.08)),Vector3(-.21,-.20,-.48)+shift+lower+Vector3(.02,.015,-.035)*reach)
		if key=="cargo":
			model.visible=model.visible and filing
			if model.visible: model.pose(player,shift+lower)
			continue
		if preload("res://scripts/story_document_model.gd").supports(key):
			model.transform=preload("res://scripts/story_document_model.gd").first_person_pose()
			model.position+=shift+lower+Vector3(.02,.015,-.035)*reach
			if is_instance_valid(chapter) and chapter.active: preload("res://scripts/story_document_model.gd").update(model,chapter.public)
		if key=="water": Props.Meals.open_bottle(model,not meal.is_empty() and item=="water")
		if model.visible and (key in Props.ON_PALM or key=="water") and key not in Props.SUPPLIES:
			var pitch=.12 if key=="water" else .25
			var turn=-.9 if key in ["tester","wedge"] else .18
			var angles=Vector3(.42,-.69,.025) if key=="repair_pliers" else Vector3(pitch,turn,-.05)
			model.transform=Transform3D(Basis.from_euler(angles),Vector3(.245,-.213,-.51)+shift+lower)
		if key in Props.SUPPLIES and model.visible:
			var small=key=="battery"
			var rest=Vector3(.209,-.191,-.493) if small else Vector3(.223,-.213,-.55)
			if loading: rest=Vector3(.384,-.206,-.573)
			var turn=Vector3(.32,.16,-.14) if small else Vector3(.43,.12,-.08)
			model.transform=Transform3D(Basis.from_euler(turn),rest+shift+lower+Vector3(-.022,.022,-.049)*reach)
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
		if key=="pizza": model.rotation=Vector3(-.55,PI,.08)
		if key in ["hatch_bar","hatch_brace"] and model.visible:
			var work="pin" if key=="hatch_bar" else "bar"
			if is_instance_valid(chapter) and chapter.active and chapter.five_day.enabled():
				# The world model takes over as the bar descends to its seat.
				var held=chapter.public.five_day.holds.get(work,{})
				model.visible=not held.get("engaged",true) or float(held.get("progress",0))<=0.
			model.transform=Transform3D(Basis.from_euler(Vector3(-.25,-.59,1.51)),Vector3(.15,-.256,-.705)+shift+lower)
			if model.visible and is_instance_valid(player.equipment) and player.equipment.palms.has("right"):
				place_sleeve(player.equipment,Transform3D.IDENTITY,.14,model.global_position+Vector3(.002,.029,.108),true)
		if key=="portable_power" and model.visible:
			var face=model.get_child(0)
			if is_instance_valid(chapter) and chapter.active:
				preload("res://scripts/campaign/five_day_charge_panel.gd").readout(face,chapter.public)
			var basis=Basis.from_euler(Vector3(.14,-.03,-.075))*Basis(Vector3.UP,PI)
			model.transform=Transform3D(basis,Vector3(.303,-.198,-.71)+shift+lower)
		if key=="cloth" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.38,-.21,-.075)),Vector3(.25,-.182,-.67)+shift+lower)
		if key=="dirty_sheet" and model.visible:
			model.transform=Transform3D(Basis.from_euler(Vector3(.26,-.18,-.09)),Vector3(.205,-.164,-.51)+shift+lower+Vector3(-.035,.023,-.093)*reach)
		if key=="repair_stock" and model.visible:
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
		if key=="powerbank": model.position.x=.24+shift.x+lower.x
		if key=="phone":
			var code=chapter.social.payload(player.peer_id) if is_instance_valid(chapter) and chapter.social.views.get(player.peer_id,{}).get("kind","")!="" else ""
			var screen=model.get_node("PhoneItemScreen") as MeshInstance3D
			if model.visible and is_instance_valid(chapter) and chapter.enabled:
				preload("res://scripts/campaign/phone_device.gd").sync_portable(screen,chapter,player.peer_id,code)
			var sharing=is_instance_valid(chapter) and chapter.handbook.phone.juxin.world_show and not code.is_empty()
			var line=chapter.dialogue_audio.current if is_instance_valid(chapter) and chapter.active else {}
			var at_ear=not sharing and line.get("station","")=="phone" and int(line.get("actor",0))==player.peer_id and (line.get("voice_source","")=="phone" or line.has("community_call"))
			receiver_lift=move_toward(receiver_lift,1. if at_ear else 0.,delta*5.) if model.visible and not sharing else 0.
			var lift=smoothstep(0.,1.,receiver_lift)
			var angle=Vector3(-.10,PI-.12 if sharing else -.12,.06)+Vector3(.14,-1.1,-.18)*lift
			var pos=Vector3(.23,-.14 if sharing else -.20,-.58 if sharing else -.53)+Vector3(.25,.24,.30)*lift
			# At rest the standby clock belongs at the edge of the frame.
			# Showing a code and lifting a call retain their full poses.
			if not sharing:
				pos+=Vector3(.002,-.076,0)*(1.-lift)
				angle.x-=.21*(1.-lift)
			model.transform=Transform3D(Basis.from_euler(angle),pos+shift+lower)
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
	var lens=player.held_light.global_transform*Props.marker_transform(player.held_light,"Lens")
	var origin=overlay_to_world(lens.origin)
	var forward=overlay_to_world(lens*Vector3(0,0,-.05))-origin
	var up=overlay_to_world(lens*Vector3(0,.05,0))-origin
	player.lamp.global_transform=Transform3D(Basis.looking_at(forward.normalized(),up.normalized()),origin)
	var query=PhysicsRayQueryParameters3D.create(player.camera.global_position,player.lamp.global_position,9)
	var hit=player.get_world_3d().direct_space_state.intersect_ray(query); light_obstructed=not hit.is_empty()
	if light_obstructed: player.lamp.global_position=hit.position+hit.normal*.025
	player.lamp.visible=player.effective_flashlight()
	if player.held_light.visible: preload("res://scripts/campaign/inspection_light.gd").indicate(player.held_light,player.lamp.visible)
	var pulling=item=="none" and is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D4-02" and not chapter.five_day.preparation.boarding.local_work(player).is_empty()
	if not lighting.update(player,chapter,delta,item!="none" or pulling or retreat or knock_at>=0.):
		var energy=1.1 if player.flashlight else .45
		if pulling: energy=.62 if chapter.five_day.local_hold=="board_release" else .21
		fill.light_energy=lerpf(fill.light_energy,energy,blend)
	if knock_at>=0.:
		var age=float(chapter.public.total_time)-knock_at if is_instance_valid(chapter) and chapter.active else -1.
		if age<0. or age>.38 or item!="none": knock_at=-1.
		elif is_instance_valid(player.equipment) and player.equipment.palms.has("right"):
			place_sleeve(player.equipment,Transform3D.IDENTITY,age)
	if retreat: pull_line(chapter,item)
	if pulling:
		chapter.five_day.preparation.boarding.draw_hand(player,self)

# Stow the model, not the inventory slot. Match the rotating pin even
# when the player changes their gaze, aspect ratio or field of view.
func operate(handle: Node3D,age: float,delta: float):
	for model in item_models.values(): model.hide()
	player.held_detector.hide(); player.held_light.hide(); player.lamp.hide()
	shown_item="none"
	var at=handle.global_position
	if not player.camera.is_position_in_frustum(at): return
	if not is_instance_valid(player.equipment) or not player.equipment.palms.has("right"): return
	var uv=player.camera.unproject_position(at)/player.camera.get_viewport().get_visible_rect().size
	var contact=view_camera.project_position(uv*Vector2(viewport.size),.60)+Vector3(.005,-.036,.008)
	if not lighting.update(player,player.game.campaign,delta,true): fill.light_energy=.53
	place_sleeve(player.equipment,Transform3D.IDENTITY,age,contact,true)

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
	place_sleeve(player.equipment,Transform3D.IDENTITY,age,grip)

# Called only after the final skeleton modifier publishes the held prop.
# The same skin is rendered in the equipment viewport. Match the final
# wrist and fingers to the prop. Solve the elbow from just off camera:
# reusing the standing shoulder here would put a sleeve over the lens.
func bind_sleeve(equipment,serving: String="",portion: Node3D=null):
	if not is_instance_valid(stage) or not overlay.visible or not player.local or player.captured or player.death_until>player.game.state.get("elapsed",0): return
	var key=equipment.current_item if serving.is_empty() else serving
	if key not in Props.SLEEVED and not preload("res://scripts/story_document_model.gd").supports(key): return
	var item=equipment.items.get(key) if serving.is_empty() else portion
	if not is_instance_valid(item): return
	var shown=player.held_light if key=="flashlight" else player.held_detector if key=="detector" else item_models.get(key)
	if not is_instance_valid(shown) or not shown.visible or not item.visible: return
	if key=="flashlight" and equipment.flashlight_pose.is_empty(): return
	var world=item.global_transform
	var view=shown.global_transform
	if key=="flashlight":
		var grip=Props.marker_transform(item,"Grip")
		world*=grip; view*=grip
	var change=view.orthonormalized()*world.orthonormalized().affine_inverse()
	place_sleeve(equipment,change)

func place_sleeve(equipment,change: Transform3D,impact: float=-1.,handle: Vector3=Vector3.INF,overhand: bool=false):
	var anchor=player.held_arms
	if not sleeve_source or sleeve_source.get_ref()!=equipment:
		for node in anchor.get_children(): node.queue_free()
		sleeve_source=weakref(equipment); sleeve_parts.clear()
		var skeleton=Skeleton3D.new(); anchor.add_child(skeleton)
		var real=equipment.rig
		var ancestor=int(equipment.chains.right.arm)
		sleeve_bones.clear()
		while ancestor>=0:
			sleeve_bones.append(ancestor)
			ancestor=real.get_bone_parent(ancestor)
		for i in real.get_bone_count():
			if i!=int(equipment.chains.right.arm) and equipment.arm_bone(i): sleeve_bones.append(i)
			skeleton.add_bone(real.get_bone_name(i))
			skeleton.set_bone_parent(i,real.get_bone_parent(i))
			skeleton.set_bone_rest(i,real.get_bone_rest(i))
		skeleton.reset_bone_poses()
		sleeve_solver=equipment.get_script().new(); skeleton.add_child(sleeve_solver)
		sleeve_solver.active=false; sleeve_solver.process_mode=Node.PROCESS_MODE_DISABLED
		sleeve_solver.rig=skeleton; sleeve_solver.actor=stage; sleeve_solver.chains=equipment.chains
		var meshes=[]
		equipment.actor.Motion.collect_meshes(equipment.actor.model,meshes)
		for source in meshes:
			if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=equipment.rig: continue
			var extracted=equipment.build_well_arm_mesh(source)
			if extracted.surfaces.is_empty(): continue
			var part=MeshInstance3D.new(); anchor.add_child(part)
			part.mesh=extracted.mesh; part.skin=source.skin; part.skeleton=part.get_path_to(skeleton)
			player.prepare_viewmodel(part)
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			sleeve_parts.append({"part":part,"source":weakref(source),"slots":extracted.surfaces})
	if sleeve_parts.is_empty(): return
	var primary=sleeve_parts[0].source.get_ref()
	if not is_instance_valid(primary): return
	var proxy=sleeve_solver.rig; var chain=equipment.chains.right; var src=equipment.rig
	# A bare knuckle strike uses the same jacket and Skin as the carried
	# coat. The raised wrist lands at the sound cue and recoils on the glass.
	var frame=Basis.IDENTITY
	if impact>=0.:
		var raised=smoothstep(0.,.095,impact)*(1.-smoothstep(.18,.38,impact))
		var bounce=sin((impact-.1)*31.)*exp(-maxf(impact-.1,0.)*12.) if impact>.1 else 0.
		var pos=Vector3(.25,-.43,-.39).lerp(Vector3(.073,-.016,-.61),raised)+Vector3(.01,-.014,.078)*bounce
		var direction=Vector3(-.32,.46-bounce*.12,-.89).normalized()
		var normal=Vector3(-1,.16,-.91).slide(direction).normalized()
		if handle.is_finite():
			var reach=smoothstep(0.,.08,impact)*(1.-smoothstep(.2,.37,impact))
			var grasp=Vector3(.018,.015,.003) if overhand else Vector3(.04,-.03,.06)
			pos=Vector3(.27,-.46,-.36).lerp(handle+grasp,reach)
			direction=Vector3(-.3,.72,-.59).normalized()
			normal=Vector3(-.14,-.45,-.81).slide(direction).normalized()
		frame=Basis(normal,direction,normal.cross(direction))
		var pose=Transform3D(frame*equipment.palms.right.frame.inverse(),pos)
		var hand=primary.global_transform*src.get_bone_global_pose(chain.hand)
		change=pose*hand.orthonormalized().affine_inverse()
	var base=change*primary.global_transform
	var wrist=base*src.get_bone_global_pose(chain.hand)
	var joint=(base*src.get_bone_global_pose(chain.arm)).origin
	var elbow=(base*src.get_bone_global_pose(chain.forearm)).origin
	var length=joint.distance_to(elbow)+elbow.distance_to(wrist.origin)
	var anchor_delta=wrist.origin+Vector3(.52,-.55,.66).normalized()*length*.82-joint
	var holding=impact<0. and Grip.supports(equipment.current_item)
	if holding:
		# Follow the real hand's approach instead of pinning the elbow
		# below every item irrespective of which way its handle points.
		var direction=wrist.basis.orthonormalized()*equipment.palms.right.frame.y
		var fore=direction.slerp(Vector3(-.5,.80,-.34).normalized(),.35)
		var upper=joint.distance_to(elbow)
		elbow=wrist.origin-fore*elbow.distance_to(wrist.origin)
		anchor_delta=elbow+Vector3(.26,-.15,.95).normalized()*upper-joint
	proxy.global_transform=base.translated(anchor_delta)
	for i in sleeve_bones:
		proxy.set_bone_pose_position(i,src.get_bone_pose_position(i))
		proxy.set_bone_pose_rotation(i,src.get_bone_pose_rotation(i))
		proxy.set_bone_pose_scale(i,src.get_bone_pose_scale(i))
	if holding:
		sleeve_solver.swing(chain.arm,chain.forearm,elbow)
		sleeve_solver.swing(chain.forearm,chain.hand,wrist.origin)
		Grip.align_wrist(sleeve_solver,chain,wrist.basis.orthonormalized())
	else:
		sleeve_solver.solve("right",wrist.origin)
	if impact<0. and preload("res://scripts/story_document_model.gd").supports(equipment.current_item):
		var fore=sleeve_solver.world_pose(chain.forearm)
		var axis=(wrist.origin-fore.origin).normalized()
		var pad=equipment.palms.right.frame.x
		var before=sleeve_solver.world_pose(chain.hand).basis.orthonormalized()*pad
		var after=wrist.basis.orthonormalized()*pad
		var roll=before.slide(axis).signed_angle_to(after.slide(axis),axis)
		sleeve_solver.orient(chain.forearm,Basis(axis,roll*.7)*fore.basis.orthonormalized())
	if not holding: sleeve_solver.orient(chain.hand,wrist.basis.orthonormalized())
	if impact>=0.:
		for child in proxy.get_bone_children(chain.hand):
			if "thumb" in proxy.get_bone_name(child).to_lower():
				proxy.set_bone_pose_rotation(child,proxy.get_bone_pose_rotation(child)*Quaternion(Vector3.RIGHT,.56))
		var curl=smoothstep(.04,.105,impact)*(1.-smoothstep(.20,.29,impact)) if handle.is_finite() else 1.
		for digit in equipment.palms.right.fingers:
			var bend=Basis(-frame.z,[0.,1.27,1.52,1.07][digit[1]]*curl)
			sleeve_solver.orient(digit[0],bend*sleeve_solver.world_pose(digit[0]).basis.orthonormalized())
	grip_error=wrist.origin.distance_to(sleeve_solver.world_pose(chain.hand).origin)
	anchor.show()
	for info in sleeve_parts:
		var mesh=info.source.get_ref()
		var part=info.part
		# The facility hides the local avatar, not the sleeve in this viewport.
		# Keep outfit choices below the avatar root (e.g. hidden jackets).
		part.visible=is_instance_valid(mesh)
		var layer=mesh
		while part.visible and layer!=equipment.actor:
			if layer is Node3D: part.visible=layer.visible
			layer=layer.get_parent()
		if not part.visible: continue
		part.global_transform=(change*mesh.global_transform).translated(anchor_delta)
		for i in info.slots.size():
			if part.mesh.surface_get_material(i)!=mesh.get_active_material(info.slots[i]): part.mesh.surface_set_material(i,mesh.get_active_material(info.slots[i]))

func ration_pose(item: String,t: float,offset: Vector3) -> Transform3D:
	var raise=smoothstep(.13,.83,t)*(1.0-smoothstep(1.05,1.47,t))
	var start=Vector3(.174,-.194,-.513)
	var end=Vector3(.048,-.171,-.244) if item=="water" else Vector3(.035,-.181,-.264)
	var tilt=.12+raise*(1.40+.09*smoothstep(.85,1.04,t)) if item=="water" else .25+raise*.16
	var pose=Basis(Vector3.BACK,-.05+raise*.08)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.UP,-.52 if item=="water" else -1.13)
	return Transform3D(pose,start.lerp(end,raise)+offset*(1.0-.85*raise)+Vector3.DOWN*.44*smoothstep(1.16,1.5,t))

func overlay_to_world(point: Vector3) -> Vector3:
	# Match normalized screen coordinates at the same camera-space depth.
	# Camera APIs include each viewport's aspect/keep mode and the overlay's
	# -0.028 m camera offset; the main 79->83 degree FOV is read every call.
	var rect=player.camera.get_viewport().get_visible_rect()
	var uv=view_camera.unproject_position(point)/Vector2(viewport.size)
	var depth=-(view_camera.get_camera_transform().affine_inverse()*point).z
	return player.camera.project_position(rect.position+uv*rect.size,depth)

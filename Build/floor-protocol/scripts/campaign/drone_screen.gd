extends RefCounted
## The handset remains the modal owner. Only the selected local lens takes
## over the main viewport, using the same world and resolution as gameplay.
const Power=preload("res://scripts/campaign/drone_power.gd")
const Dock=preload("res://scripts/campaign/drone_dock.gd")
const Deck=preload("res://scripts/campaign/fleet_deck.gd")
const Status=Deck.Status
const ZOOM_FOV={1:74.,2:41.3,4:21.35}

# The lens uses the same two ticks as the visible airframe, but remains
# level when it banks. Only the selected feed owns a render callback.
class FlightLens extends Camera3D:
	var tick=-1
	var before: Transform3D
	var target: Transform3D
	var before_fov=0.
	var target_fov=0.

	func follow(pose: Transform3D,zoom_fov: float,dt: float):
		var now=Engine.get_physics_frames()
		var snap=tick!=now-1 or target.origin.distance_squared_to(pose.origin)>1.
		before=pose if snap else target
		target=pose; tick=now
		before_fov=zoom_fov if snap else target_fov
		target_fov=lerpf(before_fov,zoom_fov,1.-exp(-dt*16.)) if absf(before_fov-zoom_fov)>.01 else zoom_fov
		if snap:
			global_transform=target; fov=target_fov

	func _process(_dt: float):
		if tick!=Engine.get_physics_frames(): return
		var fraction=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
		if before!=target: global_transform=before.interpolate_with(target,fraction)
		elif global_transform!=target: global_transform=target
		if fov!=target_fov: fov=lerpf(before_fov,target_fov,fraction)

var hud: Control
var c
var camera: FlightLens
var previous: Camera3D
var airframe: Node3D
var watch=""
var device="drone"
var selections={}
var store_search="无人机"
var stream=false
var waiting_for_seat=0.
var mine=""
var sample_in=0.
var refresh_in=0.
var drag=Vector2.ZERO
var gimbal=NAN
var descent=0.
var send_in=0.
var last_motion=Vector3.ZERO
var last_pan=Vector2.ZERO
var last_boost=false
var moving=false
var stop_packets=0
var last_notice=""
var was_live=false
var estimate_speed=0.
var coach=preload("res://scripts/campaign/flight_coach.gd").new()

func reset():
	leave()
	watch=""; selections.clear()

func local_token(chapter) -> String:
	return chapter.public.get("physical_items",{}).get("members",{}).get(str(chapter.game.multiplayer.get_unique_id()),"")

# External links still go through the normal phone, power and lock gates.
func open_device(chapter,model: String,manifest=false):
	chapter.handbook.open("drone")
	if not is_instance_valid(hud) or not chapter.aircraft.viewing(): return
	switch_to(model)
	if manifest and hud.buttons.has("FleetCargo"): hud.menu("manifest")

func show(link):
	c=link.c
	mine=local_token(c)
	device="drone"; stream=false; store_search="无人机"; waiting_for_seat=0.
	var rows=link.fleet(c.public)
	if not rows.has(watch): watch=mine
	var root=c.panel.get_parent()
	c.panel.modulate.a=0.
	hud=Deck.new()
	hud.coach=coach
	root.add_child(hud)
	hud.action.connect(handle)
	hud.dragged.connect(aim)
	root.resized.connect(fit)
	fit()
	last_notice=c.notice.text
	sample_in=0.; refresh_in=0.
	refresh(link,rows,true)

func fit():
	if is_instance_valid(hud): hud.fit(hud.get_parent().size.max(Vector2(1,1)))

func release_lens():
	if is_instance_valid(airframe): airframe.show()
	airframe=null
	if is_instance_valid(camera):
		if camera.is_current() and is_instance_valid(previous) and previous.is_inside_tree():
			previous.make_current()
		camera.queue_free()
	camera=null; previous=null

func leave():
	if not is_instance_valid(hud): return
	stop()
	release_lens()
	var root=hud.get_parent()
	if root and root.resized.is_connected(fit): root.resized.disconnect(fit)
	if is_instance_valid(c) and is_instance_valid(c.panel): c.panel.modulate.a=1.
	hud.hide(); hud.queue_free(); hud=null
	c=null; mine=""; was_live=false; stream=false; waiting_for_seat=0.

func lower(active: bool):
	descent=10. if active else 0.
	if is_instance_valid(hud) and hud.buttons.has("DroneLow"):
		hud.buttons.DroneLow.text="停止下降" if active else "降至 6 m"

func quiet():
	if coach.hint!="" and is_instance_valid(hud): hud.queue_redraw()
	coach.pause()

func teaching() -> bool:
	return device=="drone" and hud.live and hud.own and hud.phase=="manual" and hud.page=="" and not hud.clear_view and not hud.precision and descent<=0. and hud.energy>Power.WARNING and c.game.pointer.focused

func stop():
	quiet()
	if descent>0.: lower(false)
	if is_instance_valid(hud):
		hud.release_stick()
		if hud.boosted:
			hud.boosted=false
			hud.queue_redraw()
	if moving and is_instance_valid(c) and c.active and is_instance_valid(c.game) and c.game.phase=="playing":
		send(Vector3.ZERO,Vector2.ZERO,false)
	drag=Vector2.ZERO; gimbal=NAN
	last_pan=Vector2.ZERO; last_motion=Vector3.ZERO; last_boost=false
	moving=false; send_in=0.; stop_packets=0

func select_feed(token: String):
	stop(); release_lens()
	watch=token
	refresh(c.aircraft,c.aircraft.fleet(c.public),true)

func handle(action: String,value: String):
	if not is_instance_valid(hud): return
	match action:
		"home": c.handbook.open("home")
		"device": switch_to(value)
		"switch":
			var keys=hud.info.units
			if keys.size()<2: return
			selections[device]=keys[posmod(keys.find(hud.info.key)+(1 if value=="next" else -1),keys.size())]
			refresh_in=0.; update_plate()
		"equipment": equipment(value)
		"plate": stream=false; update_plate()
		"center":
			hud.cab_angle=Vector2(0,-.105 if device in ["motorcycle","car"] else .028)
			hud.release_stick()
		"manifest": hud.manifest(c)
		"freight":
			c.request("fleet",hud.info.key,value)
			refresh_in=0.
		"close": c.close_panel()
		"watch": select_feed(value)
		"shop":
			# Switching pages releases this screen. Keep only the destination
			# panel while its grid is laid out, then reveal the entire price row.
			var chapter=c
			chapter.handbook.phone.apps.store_section="商城"
			chapter.five_day.delivery.aisle="补给"
			store_search="无人机" if device=="drone" else "机器狗" if device=="spiderbot" else ""
			chapter.rides.open_desk=store_search==""
			chapter.handbook.open("shop")
			if store_search!="无人机": return
			var spare=chapter.panel_body.find_child("Product_drone_cell",true,false)
			if spare:
				await chapter.get_tree().process_frame
				if is_instance_valid(spare) and spare.is_visible_in_tree():
					var shelf=spare.get_parent()
					while shelf and not shelf is ScrollContainer: shelf=shelf.get_parent()
					if shelf: shelf.ensure_control_visible(spare.get_parent())
		"lower":
			if watch==mine and hud.height>6.: lower(descent<=0.)
			elif hud.height<0.: hud.toast("未测到地面，请手动下降")
		"mode":
			hud.precision=not hud.precision
			hud.update_tools()
		"gimbal":
			gimbal=0. if hud.pitch< -1.2 else -PI*.5
			drag=Vector2.ZERO
		"cycle":
			var units=Power.packed(c.public.physical_items,mine)
			if watch==mine and units.size()>1:
				handle("select",str(units[1 if value=="next" else -1].id))
		"launch","load","unload","exchange","pack","return","resume","place","site","swap","select":
			if watch!=mine: return
			if action in ["pack","return","resume","swap"]: stop()
			if action=="unload" and not hud.drop_ready:
				hud.toast("请降到空地上方 6 米以内"); return
			c.request("drone",action,str(hud.serial) if action in Power.UNIT_COMMANDS else value)
			refresh_in=0.

func switch_to(model: String):
	if model not in Status.NAMES: return
	hud.menu("")
	if model==device: return
	stop(); release_lens()
	waiting_for_seat=0.; stream=false
	hud.note_time=0.; was_live=false; hud.clear_view=false; hud.zoom=1
	device=model; refresh_in=0.
	if model=="drone": select_feed(mine)
	else: update_plate()

func equipment(verb: String):
	var data=hud.info
	var id=c.game.multiplayer.get_unique_id()
	if verb=="store": handle("shop",""); return
	if verb=="bag": c.handbook.open("inventory"); return
	if verb=="monitor": c.handbook.open("spiderbot"); return
	if verb=="view":
		if not data.link:
			hud.toast("平衡车电量耗尽，请先召回充电" if data.energy<=0. else "请先关闭飞行模式"); return
		stream=true; update_plate()
		hud.toast("拖动环视  ·  滚轮变焦  ·  G 回正镜头")
		return
	if c.rides.riders.has(id) and verb!="park": hud.toast("请先靠停下车"); return
	match verb:
		"connect": c.request("spider","connect","")
		"robot_recall": c.request("spider","recall","")
		"cell": c.request("spider","battery","spiderbot")
		"paint":
			if not data.coatable: return
			c.rides.paint_target=data.key
			if data.model=="car":
				c.rides.catalogue_choice=data.key if c.public.watch_round[data.key].get("private",false) else "shared:"+Status.Round.kind(data.key)
			handle("shop",""); return
		"garage": c.request("ride_order",data.key,"store")
		"recall","tow": c.request("ride_order",data.key,verb)
		"locate","mount","park":
			var ride=c.rides.vehicles.get(data.key)
			if not ride: return
			var action={"locate":"ride_find","mount":"ride_mount","park":"ride_park"}[verb]
			if verb=="mount": waiting_for_seat=1.6
			c.request(action,data.key,str(ride.generation))
			if verb=="park" and is_instance_valid(c): c.close_panel()
	refresh_in=0.

func update_plate():
	var data=Status.inspect(c,device,selections,stream)
	if stream and (not data.link or not data.drive):
		stream=false
		data=Status.inspect(c,device,selections,false)
	if not stream: release_lens()
	c.handbook.phone.backdrop.visible=not stream
	hud.update_device(data,stream,c.phone_power.shown_percent())
	hud.read_levels(Status.levels(c,mine,selections))
	hud.manifest(c)
	if is_instance_valid(camera): camera.environment=c.device_optical_environment()

func key_event(event: InputEventKey,code: Key) -> bool:
	if not is_instance_valid(hud): return false
	if device!="drone":
		if code==KEY_ESCAPE and hud.page=="" and not stream: return false
		if code not in [KEY_ESCAPE,KEY_X,KEY_V,KEY_G,KEY_Q,KEY_E,KEY_F,KEY_R,KEY_SPACE,KEY_H]: return false
		if event.echo or not event.pressed or not c.game.pointer.focused: return true
		if code==KEY_ESCAPE:
			if hud.page!="": hud.menu("")
			elif stream: handle("plate","")
		elif stream and hud.page=="":
			if code==KEY_V: hud.toggle_clear()
			elif code==KEY_X: hud.toggle_grid()
			elif code==KEY_G: handle("center","")
		elif code==KEY_F and not stream and hud.buttons.has("FleetCargo"): hud.menu("manifest")
		return true
	if code==KEY_S and event.pressed and not event.echo and teaching():
		coach.reverse()
	if code==KEY_ESCAPE and hud.page=="":
		return false
	if code not in [KEY_ESCAPE,KEY_H,KEY_X,KEY_G,KEY_C,KEY_F,KEY_V,KEY_Q,KEY_E,KEY_SPACE,KEY_R]: return false
	if event.echo or not event.pressed or not c.game.pointer.focused: return true
	if code==KEY_H: hud.menu("help")
	elif code==KEY_ESCAPE: hud.menu("")
	elif code==KEY_SPACE and not hud.live and hud.serial>0 and hud.page=="": handle("launch","")
	elif hud.live and hud.page=="":
		if code==KEY_V: hud.toggle_clear()
		elif code==KEY_X: hud.toggle_grid()
		elif hud.own and code==KEY_R:
			if hud.phase=="manual": handle("return","")
			elif hud.phase=="return": handle("resume","")
		elif hud.own and hud.phase=="manual":
			if code==KEY_C: handle("mode","")
			if code==KEY_G: handle("gimbal","")
			if code==KEY_F:
				if hud.at_station() or hud.load_key in hud.Freight.STORY: hud.exchange()
				elif hud.load_key=="": hud.menu("cargo")
				else: handle("unload","")
	return true

func refresh(link,rows: Dictionary,force=false):
	hud.read_levels(Status.levels(c,mine,selections))
	var channels={mine:"我的无人机"}
	for id in c.game.players:
		var token=c.public.physical_items.members.get(str(id),"")
		if token!=mine and rows.get(token,{}).get("phase") in Power.FLIGHT: channels[token]=c.social.player_name(id)
	if not channels.has(watch):
		stop(); release_lens(); watch=mine; force=true
	var ledger=c.public.physical_items
	var row=rows.get(watch,{})
	var unit=row.get("unit",{}) if not row.is_empty() else Power.selected(ledger,watch)
	var phase=str(row.get("phase","packed"))
	var live=phase in Power.FLIGHT
	var serial=int(unit.get("id",0))
	var site=str(unit.get("site","door"))
	var cells=int(ledger.bags.get(mine,{}).get("drone_cell",0))
	var energy=float(unit.get("charge",0.))
	var charge_rate=Power.rate(c.phone_power,c.public)
	var payload=str(row.get("load",""))
	var bag=ledger.bags.get(mine,{})
	if phase!=hud.phase:
		hud.note_time=0.
		if phase=="manual" and watch==mine: coach.takeoff()
	if phase!=hud.phase or serial!=hud.serial or cells!=hud.cells or site!=hud.site or (hud.energy>Power.RETURN)!=(energy>Power.RETURN) or (hud.rate>0.)!=(charge_rate>0.):
		force=true
		if phase!="manual": stop()
	if not live: estimate_speed=link.SPEED
	elif force or not was_live: estimate_speed=link.velocities.get(watch,Vector3.ZERO).length()
	var seconds=Power.duration(energy,estimate_speed,payload!="")
	var charge=c.phone_power.shown_percent()
	if hud.battery!=charge or Power.percent(energy)!=Power.percent(hud.energy) or hud.seconds!=seconds or hud.rate!=charge_rate or phase=="docked" and energy!=hud.energy:
		hud.queue_redraw()
	hud.energy=energy; hud.seconds=seconds; hud.battery=charge; hud.rate=charge_rate
	hud.phase=phase; hud.cells=cells; hud.serial=serial; hud.site=site
	if hud.buttons.has("DroneSwap"): hud.buttons.DroneSwap.self_modulate=hud.Amber if energy<=Power.WARNING else hud.White
	var goods={}
	for item in link.Cargo:
		if bag.get(item,0)>0: goods[item]=bag[item]
	var count=int(bag.get("drone",0))
	if force or live!=hud.live or hud.load_key!=payload or count!=hud.ready_count or channels!=hud.channels or hud.goods!=goods:
		hud.channels=channels; hud.goods=goods
		# Keep the existing hood's 3D suspension on the opaque preflight page.
		# The live lens needs the main world, not a second render target.
		c.handbook.phone.backdrop.visible=not live
		hud.configure(live,watch==mine,channels[watch],payload,count)
		if live: sample_in=0.
		if not live: stop(); release_lens()
		elif not was_live and watch==mine and phase=="manual" and energy>Power.WARNING: hud.toast("WASD 移动    ·    拖动转向    ·    H 查看操控")
		was_live=live
	if is_instance_valid(camera): camera.environment=c.device_optical_environment()

func aim(delta: Vector2):
	if device!="drone":
		if stream: pan_cab(-delta*.0042/hud.zoom)
		return
	if not hud.live or not hud.own or hud.phase!="manual": return
	gimbal=NAN
	# Accumulate distance, not mouse events. Distribute a flick over several
	# ticks instead of clipping the whole stroke to one command at 20 Hz.
	drag=(drag-delta*.0042/hud.zoom).limit_length(PI*.65)

func key(code: Key) -> float:
	return 1. if Input.is_physical_key_pressed(code) else 0.

func send(motion: Vector3,pan: Vector2,boost: bool):
	if c.game.authority:
		c.aircraft.steer(c.game.multiplayer.get_unique_id(),c.session_clock_epoch,motion,pan,boost)
	elif c.multiplayer.has_multiplayer_peer() and c.multiplayer.multiplayer_peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		c._drone_command.rpc_id(1,c.session_clock_epoch,motion,pan,boost)

func control(rows: Dictionary,dt: float):
	if not is_instance_valid(hud): return
	if not c.aircraft.viewing(): leave(); return
	if device!="drone":
		if not c.game.pointer.focused or hud.page!="":
			hud.release_stick(); return
		if stream:
			var axis=Vector2(key(KEY_LEFT)-key(KEY_RIGHT)+key(KEY_Q)-key(KEY_E),key(KEY_UP)-key(KEY_DOWN))
			if hud.orbit: axis-=hud.stick
			pan_cab(axis.limit_length()*dt*2./hud.zoom)
		return
	if watch!=mine or not rows.has(mine): return
	if not c.game.pointer.focused or hud.page!="" or not hud.live or not hud.own or hud.serial!=rows[mine].unit.id or rows[mine].phase!="manual":
		stop(); return
	var motion=Vector3(key(KEY_D)-key(KEY_A),key(KEY_SPACE)-key(KEY_CTRL),key(KEY_S)-key(KEY_W)).limit_length()
	var boost=Input.is_key_pressed(KEY_SHIFT)
	if teaching():
		var fading=coach.hint!=""
		coach.advance(dt,rows[mine].at[1],motion,boost)
		if fading or coach.hint!="": hud.queue_redraw()
	else: quiet()
	if hud.precision and not boost: motion*=.28
	if descent>0.:
		# Pilot movement always wins. Approach slowly and leave the final
		# release to the pilot and the host's existing ground/clearance test.
		if motion!=Vector3.ZERO or hud.height<=6. or hud.load_key=="" or descent<=dt:
			lower(false)
		else:
			descent-=dt; boost=false
			motion.y=-clampf((hud.height-5.4)*1.8,1.,7.)/c.aircraft.SPEED
	var pan=Vector2(key(KEY_LEFT)-key(KEY_RIGHT)+key(KEY_Q)-key(KEY_E),key(KEY_UP)-key(KEY_DOWN)).limit_length()
	if hud.orbit:
		# The right-button stick keeps turning even at the edge of the screen.
		var amount=maxf(0.,hud.stick.length()-.055)/.945
		pan=(pan-hud.stick.normalized()*pow(amount,1.45)).limit_length()
	# A fresh stick or key takes over its own axis immediately. Otherwise
	# a previous fast drag can cancel the opposite turn for almost a second.
	if pan.x!=0.: drag.x=0.
	if pan.y!=0.: drag.y=0.; gimbal=NAN
	pan*=(.55 if hud.precision and not boost else 1.)/hud.zoom
	var rate=c.aircraft.PAN_RATE
	if is_finite(gimbal):
		var error=gimbal-float(rows[mine].pitch)
		if absf(error)<.014: gimbal=NAN
		else: pan.y=clampf(error*6.,-1.,1.)
	var impulse=(drag/rate/maxf(dt,.001)).limit_length()
	drag-=impulse*rate*dt
	if drag.length_squared()<.0000001: drag=Vector2.ZERO
	pan=(pan+impulse).limit_length()
	var active=motion!=Vector3.ZERO or pan!=Vector2.ZERO
	var edge=active!=moving or boost!=last_boost or motion!=last_motion or pan.is_zero_approx()!=last_pan.is_zero_approx()
	if moving and not active: stop_packets=3
	moving=active
	send_in-=dt
	if (active or stop_packets>0) and (edge or send_in<=0 or c.game.authority and pan!=last_pan):
		send(motion,pan,boost)
		send_in=.04
		if not active: stop_packets-=1
		last_motion=motion; last_boost=boost; last_pan=pan
	var boosted=boost and motion!=Vector3.ZERO
	if hud.boosted!=boosted:
		hud.boosted=boosted
		hud.queue_redraw()

func pan_cab(delta: Vector2):
	var target=hud.cab_angle+delta
	hud.cab_angle=target.clamp(Vector2(-2.2,-.91),Vector2(2.2,.68))

func lens():
	previous=c.get_viewport().get_camera_3d()
	camera=FlightLens.new(); camera.name="FlightLens"
	camera.near=.045; camera.far=240.; camera.cull_mask=5
	camera.environment=c.device_optical_environment()
	c.add_child(camera)
	camera.make_current()

func vehicle_optics(dt: float):
	var v=c.rides.vehicles.get(hud.info.key)
	if not v or not is_instance_valid(v.body):
		stream=false; update_plate(); return
	if not is_instance_valid(camera): lens()
	var offset=Vector3(0,1.13,-.624) if v.motor else Vector3(0,.208,-.178)
	if v.car: offset=Vector3(0.,Status.Round.Cars.roof(v.code)+.12,-.39)
	var yaw=v.motion.yaw+hud.cab_angle.x
	if hud.yaw!=yaw:
		hud.yaw=yaw; hud.queue_redraw()
	var basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,hud.cab_angle.y)
	camera.follow(Transform3D(basis,v.frame*offset),ZOOM_FOV[hud.zoom],dt)

func optics(craft,dt: float):
	var fresh=not is_instance_valid(camera)
	if fresh:
		lens()
		airframe=craft; airframe.hide()
	# A level optical axis, independent of the body bank. Blend across north
	# along the shortest arc, including when remote snapshots wrap at +/- pi.
	var weight=1. if fresh else 1.-exp(-dt*32.)
	hud.yaw=lerp_angle(hud.yaw,craft.rotation.y,weight)
	hud.pitch=lerpf(hud.pitch,craft.gimbal,weight)
	var basis=Basis(Vector3.UP,hud.yaw)*Basis(Vector3.RIGHT,hud.pitch)
	camera.follow(Transform3D(basis,craft.global_position-basis.z*.12),ZOOM_FOV[hud.zoom],dt)

func tick(link,rows: Dictionary,dt: float):
	if not is_instance_valid(hud): return
	if not link.viewing(): leave(); return
	refresh_in-=dt
	if waiting_for_seat>0.:
		waiting_for_seat-=dt
		if c.rides.riders.has(c.game.multiplayer.get_unique_id()):
			c.close_panel(); return
	if device!="drone":
		if refresh_in<=0.:
			refresh_in=.2; update_plate()
	elif refresh_in<=0. or hud.phase!=rows.get(watch,{}).get("phase","packed"):
		refresh_in=.2
		refresh(link,rows)
	if c.notice.text!=last_notice:
		last_notice=c.notice.text
		var covered=last_notice.begins_with("无人机起飞") or last_notice.begins_with("无人机已着陆") or last_notice.begins_with("无人机已就地降落")
		if last_notice!="" and last_notice.length()<48 and not covered: hud.toast(last_notice)
	if hud.note_time>0:
		hud.note_time-=dt
		if hud.note_time<=0.: hud.queue_redraw()
	if device!="drone":
		if stream: vehicle_optics(dt)
		return
	if not hud.live or not rows.has(watch) or not link.rigs.has(watch): return
	var craft=link.rigs[watch]
	var row=rows[watch]
	var old_yaw=hud.yaw; var old_pitch=hud.pitch
	optics(craft,dt)
	if not hud.clear_view and absf(hud.yaw-old_yaw)+absf(hud.pitch-old_pitch)>.0001: hud.queue_redraw()
	sample_in-=dt
	if sample_in>0.: return
	sample_in=.1
	var eye=craft.global_position
	var player=c.game.local_player
	# Keep sampling the real ground under a hovering aircraft. Only the
	# drawing can be reused: a moving prop or teammate can change the HUD.
	var instruments=Vector4(hud.speed,hud.climb,hud.height,hud.distance)
	var home=hud.home; var pad=hud.pad_offset; var range_to_pad=hud.pad_distance
	var hit=c.game.ground.line(player,eye,eye-Vector3.UP*70.)
	hud.height=-1. if hit.is_empty() else eye.y-hit.position.y
	var offset=player.global_position-eye
	hud.home=Vector2(offset.x,offset.z); hud.distance=offset.length()
	var to_pad=c.ORIGIN+Dock.touchdown(row.unit)-eye
	hud.pad_offset=Vector2(to_pad.x,to_pad.z)
	hud.pad_distance=to_pad.length()
	var velocity=link.velocities.get(watch,Vector3.ZERO)
	estimate_speed=lerpf(estimate_speed,velocity.length(),.22)
	if estimate_speed<.05: estimate_speed=0.
	hud.speed=Vector2(velocity.x,velocity.z).length()
	hud.climb=velocity.y
	var prior=hud.at_station()
	var previous_offer=hud.offer
	if hud.own and hud.phase=="manual" and hud.buttons.has("DroneExchange"):
		hud.offer=link.Freight.approach(c,player,c.public,hud.load_key,eye)
	if hud.own and hud.phase=="manual" and (prior!=hud.at_station() or (hud.pitch< -1.2)!=hud.looking_down or (hud.buttons.has("DroneUnload") and hud.drop_ready!=(hud.height>=0. and hud.height<=6.))):
		hud.update_tools()
	elif not hud.clear_view and (previous_offer!=hud.offer or home!=hud.home or pad!=hud.pad_offset or range_to_pad!=hud.pad_distance or instruments!=Vector4(hud.speed,hud.climb,hud.height,hud.distance)):
		hud.queue_redraw()

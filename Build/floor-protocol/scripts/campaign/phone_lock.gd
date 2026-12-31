extends RefCounted
var phone
var security=preload("res://scripts/campaign/phone_security.gd").new()
var configured=false
var unlocked=false
var session=""
var path=""
var pin_hash=""
var salt=""
var face=""
var phase="pin"
var field: LineEdit
var lock_clock: Label
var pin_submit: Callable
var dots: Control
var message: Label
var ring: Control
var portrait: SubViewport
var portrait_actor: Node3D
var preview_box: Control
var face_pose: SkeletonModifier3D
var head_target=Vector2.ZERO
var head_turn=Vector2.ZERO
const SCAN_SECTORS=24
var coverage=PackedFloat32Array()
var mouse_samples=0
var scan_angle=0.0
var scan_has_angle=false
var last_tick=0
var recording=false
var scan_context="setup"
var scan_generation=0
var capturing=false
const ENROLLMENT_SUCCESS_HOLD=1.3
var enrollment_complete=false
var record_start=0
var unlock_start=0
var effect_until=0
var use_pin=false
var return_page="home"
var enrolled_frames=0
func load_profile():
	security.lock=self
	var c=phone.c; var key=str(c.public.get("seed",0))+":"+c.game.reconnect_token
	if session==key: return
	security.reset(); cancel_scan(); session=key; path="user://phone/security/"+key.sha256_text()+".cfg"
	configured=false; unlocked=false; phase="pin"; use_pin=false; pin_hash=""; salt=""; face=""
	var saved=ConfigFile.new()
	if saved.load(path)==OK:
		pin_hash=str(saved.get_value("lock","pin","")); salt=str(saved.get_value("lock","salt","")); face=str(saved.get_value("lock","face",""))
		configured=pin_hash.length()==64 and salt.length()==32
	use_pin=not has_face()
func has_face() -> bool: return not face.is_empty() and FileAccess.file_exists(path+".png")
func verify_pin(value: String) -> bool: return configured and value.length()==6 and (salt+value).sha256_text()==pin_hash
func save_credentials(new_hash: String,new_salt: String,new_face: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var saved=ConfigFile.new(); saved.set_value("lock","pin",new_hash); saved.set_value("lock","salt",new_salt); saved.set_value("lock","face",new_face)
	if saved.save(path+".tmp")!=OK: return false
	if DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
	pin_hash=new_hash; salt=new_salt; face=new_face; configured=true
	return true
func change_pin(value: String) -> bool:
	var new_salt=Crypto.new().generate_random_bytes(16).hex_encode()
	return save_credentials((new_salt+value).sha256_text(),new_salt,face)
func delete_face() -> bool:
	var previous_face=face
	if not save_credentials(pin_hash,salt,""): return false
	if FileAccess.file_exists(path+".png") and DirAccess.remove_absolute(path+".png")!=OK:
		save_credentials(pin_hash,salt,previous_face); return false
	use_pin=true; effect_until=0
	return true
func gate(page: String) -> String:
	load_profile()
	if page in ["inventory","fridge","setup","lock"] or phone.c.phone_power.level()<=0: return page
	# A phone without a local passcode opens directly. Protected profiles
	# still go through the original challenge on every open.
	if not configured:
		unlocked=true
		return page
	if not unlocked:
		use_pin=not has_face(); return_page=page; unlock_start=Time.get_ticks_msec(); return "lock"
	return page
func enroll():
	load_profile()
	if configured: return
	phase="pin"; return_page="home"; phone.open("setup")
func cancel_scan():
	if enrollment_complete: effect_until=0
	enrollment_complete=false
	scan_generation+=1; recording=false; capturing=false; scan_has_angle=false
	head_target=Vector2.ZERO; head_turn=Vector2.ZERO
	if is_instance_valid(face_pose): face_pose.turn=Vector2.ZERO
	ring=null; portrait=null; portrait_actor=null; preview_box=null; face_pose=null
func close():
	pin_submit=Callable()
	cancel_scan(); security.reset(); unlocked=false; unlock_start=0; effect_until=0; field=null; dots=null; message=null
	if not configured:
		phase="pin"
func page():
	var a=phone.apps; var c=phone.c
	if c.handbook.page=="lock":
		use_pin=use_pin or not has_face()
		lock_clock=a.text(c.panel_body,phone.time_text(),48)
		lock_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		a.text(c.panel_body,"输入密码" if use_pin else "人脸识别",24).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if not use_pin:
			var state=a.card(c.panel_body,"手机已锁定","看向手机，灵动岛正在验证你的身份。")
			message=a.text(state,"",16,a.MUTED)
			a.action(c.panel_body,"使用密码解锁",func(): use_pin=true; phone.open("lock",false))
		else: pin_pad(false)
		return
	if phase=="pin":
		a.text(c.panel_body,"密码与安全",16,a.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		a.text(c.panel_body,"创建六位密码",27).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		a.text(c.panel_body,"每次打开手机时用它解锁。请勿使用真实密码。",15,a.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; pin_pad(true)
	else:
		a.text(c.panel_body,"设置人脸识别",24)
		a.text(c.panel_body,"围绕人脸中心移动鼠标一圈即可录入，框内框外均可。",16,a.MUTED)
		face_preview(); message=a.text(c.panel_body,"可选 · 也可以稍后在“密码与安全”中设置",15,a.MUTED)
		a.action(c.panel_body,"开始录入",start_recording)
		a.action(c.panel_body,"稍后设置",skip_face)
func skip_face():
	if not configured: return
	cancel_scan(); phase="ready"; unlock()
func start_recording():
	if recording or capturing or not is_instance_valid(preview_box): return
	recording=true; record_start=Time.get_ticks_msec(); enrolled_frames=0; mouse_samples=0; scan_has_angle=false
	coverage.resize(SCAN_SECTORS); coverage.fill(0)
	head_target=Vector2.ZERO; head_turn=Vector2.ZERO; last_tick=Time.get_ticks_msec()
func input(event: InputEvent) -> bool:
	if pin_input(event): return true
	if not recording or not scan_visible() or not is_instance_valid(preview_box) or not event is InputEventMouseMotion: return false
	var rect=preview_box.get_global_rect(); var offset=event.position-rect.get_center()
	head_target=(offset/minf(rect.size.x*.30,98)).limit_length(1.0); mouse_samples+=1
	# Only the angle matters. Accept tiny circles and movement outside the frame;
	# fill directions crossed between events so fast circles cannot leave gaps.
	if offset.length_squared()>.000001:
		var angle=offset.angle()
		var sweep=wrapf(angle-scan_angle,-PI,PI)
		if scan_has_angle and absf(sweep)<PI-.001:
			var steps=maxi(1,ceili(absf(sweep)/(TAU/SCAN_SECTORS)*2))
			for i in range(steps+1): mark_sector(Vector2.from_angle(scan_angle+sweep*i/steps))
		else: mark_sector(offset)
		scan_angle=angle; scan_has_angle=true
	else: scan_has_angle=false
	update_scan()
	if enrolled_frames==SCAN_SECTORS: complete_enrollment()
	return true
func pin_input(event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	if not is_instance_valid(field) or field.is_queued_for_deletion() or not field.is_visible_in_tree(): return false
	var c=phone.c; var page=c.handbook.page
	if c.modal_key!="handbook" or not c.panel.visible: return false
	var entering=page=="setup" and phase=="pin" or page=="lock" and use_pin or page=="settings" and phone.settings.section=="security" and security.phase in ["authenticate","new"]
	if not entering: return false
	var key=event.keycode if event.keycode else event.physical_keycode
	# The visible PIN screen owns keyboard input before any game or GUI handler.
	# Do not depend on LineEdit focus: other global handlers can consume it first.
	if event.is_action("fullscreen"): return false
	if not event.pressed: return true
	if key==KEY_ESCAPE or (c.active and event.is_action_pressed("terminal",false,true)):
		if not event.echo: c.close_panel()
		return true
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		if event.ctrl_pressed and key==KEY_V and not event.echo:
			var digits=""
			for ch in DisplayServer.clipboard_get():
				if ch in "0123456789": digits+=ch
			edit_pin((field.text+digits).left(6))
		return true
	if key in [KEY_ENTER,KEY_KP_ENTER]:
		if not event.echo and pin_submit.is_valid(): pin_submit.call()
		return true
	if key==KEY_BACKSPACE: edit_pin(field.text.left(maxi(0,field.text.length()-1))); return true
	var digit=""
	if event.unicode>=48 and event.unicode<=57: digit=String.chr(event.unicode)
	elif event.unicode==0 and not event.shift_pressed:
		if key>=KEY_0 and key<=KEY_9: digit=str(key-KEY_0)
		elif key>=KEY_KP_0 and key<=KEY_KP_9: digit=str(key-KEY_KP_0)
	if digit.is_empty(): return true
	if not event.echo and field.text.length()<6: edit_pin(field.text+digit)
	return true
func mark_sector(direction: Vector2):
	var sector=sector_for(direction)
	if coverage[sector]>=1: return
	coverage[sector]=1; enrolled_frames+=1
func scan_visible() -> bool:
	if not phone.c.panel.visible: return false
	return phone.c.handbook.page=="setup" if scan_context=="setup" else phone.c.handbook.page=="settings" and phone.settings.section=="security" and security.phase=="face"
func sector_for(direction: Vector2) -> int:
	return posmod(roundi((direction.angle()+PI*.5)/TAU*SCAN_SECTORS),SCAN_SECTORS)
func scan_progress() -> float:
	var total=0.0
	for amount in coverage: total+=amount
	return total/SCAN_SECTORS
func set_pin_text(value: String):
	if not is_instance_valid(field) or field.is_queued_for_deletion(): return
	field.text=value
	field.caret_column=value.length()
	if is_instance_valid(dots): dots.filled=value.length()
	if value.length()==6 and pin_submit.is_valid(): pin_submit.call()
func edit_pin(value: String):
	if not is_instance_valid(field) or field.is_queued_for_deletion() or value==field.text: return
	# Only deliberate edits make a soft key sound. The sixth digit uses the
	# validation result; profile loading and clearing a rejected PIN are silent.
	if value.length()<6: phone.c.game.sound.ui("adjust")
	set_pin_text(value)
func show_error(text: String):
	if is_instance_valid(message): message.text=text
	phone.c.game.sound.ui("error")
func focus_pin(reference: WeakRef):
	var target=reference.get_ref()
	# A quick close or app switch can detach the field before this deferred
	# focus request runs. A newer PIN page owns its own separate request.
	if not is_instance_valid(target) or target!=field or target.is_queued_for_deletion() or not target.is_inside_tree() or not target.is_visible_in_tree(): return
	target.grab_focus()
func build_pin_pad(parent: Control,callback: Callable):
	var a=phone.apps
	pin_submit=callback
	field=LineEdit.new(); field.name="PhonePasscode"; field.secret=true; field.max_length=6; field.alignment=HORIZONTAL_ALIGNMENT_CENTER; field.custom_minimum_size.y=48; parent.add_child(field)
	focus_pin.bind(weakref(field)).call_deferred()
	field.placeholder_text=""; field.context_menu_enabled=false
	for color in ["font_color","font_selected_color","caret_color"]: field.add_theme_color_override(color,Color.TRANSPARENT)
	dots=preload("res://scripts/campaign/phone_pin_dots.gd").new(); dots.name="PasscodeDots"; field.add_child(dots); dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.text_changed.connect(func(value):
		var clean=""
		for ch in value:
			if ch in "0123456789": clean+=ch
		set_pin_text(clean.left(6)))
	field.text_submitted.connect(func(_value): callback.call())
	var keys=GridContainer.new()
	keys.columns=3; keys.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	keys.add_theme_constant_override("h_separation",22)
	keys.add_theme_constant_override("v_separation",9)
	parent.add_child(keys)
	for key in ["1","2","3","4","5","6","7","8","9","","0","删除"]:
		if key.is_empty():
			keys.add_child(Control.new())
			continue
		var button=a.action(keys,key,func():
			if key=="删除": edit_pin(field.text.left(maxi(0,field.text.length()-1)))
			elif field.text.length()<6: edit_pin(field.text+key))
		button.set_meta("ui_cue","")
		button.custom_minimum_size=Vector2(88,57)
		button.add_theme_font_size_override("font_size",18 if key=="删除" else 26)
		button.autowrap_mode=TextServer.AUTOWRAP_OFF
		for pair in [["normal",Color.TRANSPARENT if key=="删除" else a.Glass.LIFTED],["hover",Color("3e5263")],["pressed",Color("23668c")]]:
			button.add_theme_stylebox_override(pair[0],a.Glass.plate(pair[1],29,4))
		button.focus_mode=Control.FOCUS_NONE
	message=a.text(parent,"",15,Color("ffb5ae"))
func pin_pad(enroll: bool): build_pin_pad(phone.c.panel_body,func(): submit(enroll))
func submit(enroll: bool):
	if not is_instance_valid(field) or field.is_queued_for_deletion(): return
	var value=field.text
	if value.length()!=6: show_error("请输入六位数字。"); return
	if not enroll:
		if not verify_pin(value): show_error("密码错误，请重试。"); set_pin_text(""); return
		unlock(); return
	if phase!="pin": return
	if not change_pin(value): show_error("密码保存失败，请重试。"); return
	phase="face"; scan_context="setup"; phone.open("setup",false); phone.c.game.sound.ui("success")
func face_preview():
	cancel_scan(); coverage.resize(SCAN_SECTORS); coverage.fill(0)
	var c=phone.c; c.character_panel.c=c
	var preview=c.character_panel.build_preview(c.game.local_player); portrait_actor=preview.avatar
	var container=c.panel_body.get_child(c.panel_body.get_child_count()-1)
	container.custom_minimum_size.y=240; portrait=container.get_child(0); preview_box=container
	portrait_actor.rotation=Vector3.ZERO
	var rig=portrait_actor.skeleton as Skeleton3D
	var center=Vector3(0,1.60,0)
	if is_instance_valid(rig):
		face_pose=preload("res://scripts/campaign/phone_face_pose.gd").new(); rig.add_child(face_pose); face_pose.setup(portrait_actor)
		if face_pose.head_index>=0: center=rig.global_transform*rig.get_bone_global_pose(face_pose.head_index).origin+Vector3(0,.045,0)
	var lens=portrait.get_camera_3d(); lens.position=center+Vector3(0,0,1.15); lens.look_at(center); lens.fov=30
	last_tick=Time.get_ticks_msec()
	ring=preload("res://scripts/campaign/phone_face_ring.gd").new(); container.add_child(ring); ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func tick():
	var c=phone.c
	if is_instance_valid(lock_clock): lock_clock.text=phone.time_text()
	var now=Time.get_ticks_msec(); var delta=clampf((now-last_tick)/1000.0,0,.12); last_tick=now
	if is_instance_valid(field) and is_instance_valid(dots): dots.filled=field.text.length()
	if c.handbook.page=="lock" and c.panel.visible and not use_pin and not unlocked:
		if not has_face(): use_pin=true; phone.open("lock",false); return
		if now-unlock_start>=850:
			if c.game.local_player.avatar.appearance==face and not c.game.local_player.downed: unlock(true)
			else: use_pin=true; phone.open("lock",false); phone.c.game.sound.ui("error")
	if (recording or capturing) and not scan_visible(): cancel_scan(); return
	if not recording: return
	head_turn=head_turn.lerp(head_target,1-exp(-delta*12))
	if is_instance_valid(face_pose): face_pose.turn=Vector2(head_turn.x*.38,head_turn.y*.22)
	update_scan()
func update_scan():
	if is_instance_valid(ring):
		ring.coverage=coverage; ring.guide=head_target; ring.recording=true; ring.queue_redraw()
	if is_instance_valid(message): message.text="围绕人脸中心移动鼠标一圈  ·  %s%%"%roundi(scan_progress()*100)
func complete_enrollment():
	if capturing: return
	recording=false; capturing=true
	var generation=scan_generation; var profile_session=session; var context=scan_context
	if not is_instance_valid(portrait) or DisplayServer.get_name()=="headless": capturing=false; return
	if is_instance_valid(face_pose): face_pose.turn=Vector2.ZERO
	# Render a centered portrait, and reject completion after a close/navigation.
	await phone.c.get_tree().process_frame
	await RenderingServer.frame_post_draw
	if generation!=scan_generation or session!=profile_session or not scan_visible() or not is_instance_valid(portrait): return
	var shot=portrait.get_texture().get_image()
	if shot==null or shot.is_empty(): capturing=false; show_error("人脸影像获取失败，请重试。"); return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if shot.save_png(path+".png")!=OK: capturing=false; show_error("人脸影像保存失败，请重试。"); return
	if not save_credentials(pin_hash,salt,phone.c.game.local_player.avatar.appearance): capturing=false; show_error("人脸设置保存失败，请重试。"); return
	use_pin=false; enrollment_complete=true; effect_until=Time.get_ticks_msec()+roundi(ENROLLMENT_SUCCESS_HOLD*1000)
	if is_instance_valid(ring): ring.finish()
	if is_instance_valid(message): message.text="人脸录入完成"; message.add_theme_color_override("font_color",phone.apps.Glass.GREEN)
	for button in phone.c.panel_body.find_children("*","Button",true,false):
		if button.text=="开始录入": button.disabled=true; button.text="录入完成"
	await phone.c.get_tree().create_timer(ENROLLMENT_SUCCESS_HOLD).timeout
	if generation!=scan_generation or session!=profile_session or not scan_visible() or not is_instance_valid(ring): return
	capturing=false; enrollment_complete=false
	if context=="security":
		security.finish("人脸已录入"); phone.c.game.sound.ui("confirm")
	else: phase="ready"; unlock(true)
func unlock(biometric: bool=false):
	unlocked=true; use_pin=not has_face(); effect_until=Time.get_ticks_msec()+1300 if biometric else 0
	phone.c.game.sound.ui("confirm"); phone.open(return_page,false)

extends Node
const Passage=preload("res://scripts/campaign/safe07_walk.gd")

var game
var camera: Camera3D
var lamp: SpotLight3D
var target_id=0
var active=false
var ribbon
var remote_feed=false

# Pick the subject before the facility builds this frame's visible rooms.
func _ready():
	process_priority=-1

func observing(p) -> bool:
	return p.fully_dead() or p.rail_phase=="safe"

func candidates() -> Array:
	var ids=[]; var fallen=[]; var reserve=[]
	for id in game.players:
		var p=game.players[id]
		if p==game.local_player or p.captured or p.death_until>game.state.get("elapsed",0): continue
		if observing(p):
			# With one person through the gate and one body outside, keep
			# both cameras useful. These are the physical poses, never
			# another copy of the observer's own feed.
			if p.rail_phase=="safe" and game.local_player.fully_dead(): reserve.append(id)
			elif game.local_player.rail_phase=="safe" and p.fully_dead(): reserve.append(id)
			continue
		if p.downed: fallen.append(id)
		else: ids.append(id)
	if ids.is_empty(): ids=fallen if not fallen.is_empty() else reserve
	ids.sort()
	return ids

func restore_target():
	if game.players.has(target_id):
		var p=game.players[target_id]
		p.avatar.visible=not p.local and not p.hidden and not p.captured

func cycle(direction: int):
	var ids=candidates()
	restore_target()
	target_id=ids[posmod(ids.find(target_id)+direction,ids.size())] if not ids.is_empty() else 0

func input(event: InputEvent) -> bool:
	if not active or not game.pointer.focused or game.ui_block: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_LEFT,KEY_RIGHT]: cycle(-1 if key==KEY_LEFT else 1); return true
	if remote_feed and not event.is_action("pause") and not event.is_action("fullscreen"):
		if event is InputEventKey and event.physical_keycode in [KEY_F1,KEY_J]: return false
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var cursor=event.position
			if cursor.y>=ribbon.size.y-92: cycle(-1 if cursor.x<ribbon.size.x*.5 else 1)
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point=game.hud.local_point(event.position)
		if Rect2(430,795,90,60).has_point(point): cycle(-1); return true
		if Rect2(920,795,90,60).has_point(point): cycle(1); return true
	return false

func return_view():
	var p=game.local_player
	lamp.visible=false
	if camera.current:
		if is_instance_valid(p):
			p.camera.make_current()
			p.hearing.sync_view()
		else: camera.current=false
	if game.world.depth: game.world.depth.spans.observe(game)
	camera.environment=null

func stop():
	if not active: return
	restore_target(); target_id=0; active=false
	return_view()
	if ribbon: ribbon.hide()
	if remote_feed:
		if is_instance_valid(game.local_player) and not game.campaign.active: game.local_player.avatar.hide()
		game.pointer.resume_from_ui()
	else: game.pointer.release()
	remote_feed=false

func _process(_delta):
	var p=game.local_player
	if game.phase!="playing" or not is_instance_valid(p) or not (p.captured or observing(p)) or game.campaign_loading.busy:
		stop(); return
	if not camera:
		camera=Camera3D.new(); camera.near=.06; camera.far=90; add_child(camera)
		lamp=SpotLight3D.new(); lamp.light_energy=2.65; lamp.spot_range=19; lamp.spot_angle=38; lamp.shadow_enabled=true
		lamp.light_color=Color("e4e3c7"); camera.add_child(lamp)
	if not active:
		active=true; game.hud.rules_visible=false
		remote_feed=observing(p)
		if not game.ui_block:
			game.hud.close_modal(); game.hud.backpack.close(false)
		if remote_feed:
			if not ribbon:
				var layer=CanvasLayer.new(); layer.layer=10; layer.name="Relay"; add_child(layer)
				ribbon=preload("res://scripts/campaign/observer_ribbon.gd").new()
				layer.add_child(ribbon); ribbon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			game.pointer.suspend()
		else: game.pointer.release()
	var ids=candidates()
	if not ids.has(target_id): cycle(1)
	if remote_feed:
		if not game.campaign.active: p.avatar.visible=target_id!=0
		ribbon.present(self)
	if target_id==0:
		return_view(); return
	var target=game.players[target_id]
	if not camera.current:
		camera.make_current()
		p.hearing.sync_view()
	var lane=-1
	if game.world.depth and not game.campaign.active and not game.subway.active():
		game.world.depth.spans.observe(game)
		lane=Passage.lane(game.state,target)
	if lane<0: camera.environment=p.camera.environment
	camera.fov=65. if target.hidden else game.walking_fov
	camera.far=p.camera.far
	camera.global_position=target.global_position+Vector3(0,.4 if target.downed else 1.35 if target.hidden else 1.04 if target.crouching else 1.64,0)
	camera.global_rotation=Vector3(0 if target.hidden else target.pitch,target.hide_yaw if target.hidden else target.rotation.y,0)
	camera.cull_mask=Passage.view(lane) if lane>=0 else 1048571 if target.hidden else 1048573
	lamp.light_cull_mask=Passage.view(lane) if lane>=0 else 1
	target.avatar.visible=false
	lamp.visible=target.effective_flashlight()

func draw(h):
	var ink=Color("cbb58d"); var dim=Color("82968c")
	var field=preload("res://scripts/field_frame.gd").screen(h.canvas)
	h.rect(Rect2(field.position,Vector2(field.size.x,75.-field.position.y)),Color(.008,.015,.013,.92))
	h.rect(Rect2(field.position.x,781,field.size.x,field.end.y-781.),Color(.008,.015,.013,.94))
	h.text(Vector2(55,45),"身份待核验  /  同事随身影像",22,ink,true)
	var subject=game.players.get(target_id)
	var label=subject.name_tag if is_instance_valid(subject) else "暂无可观战同事 · 等待应急复核"
	h.text(Vector2(545,820),label.left(22),23,ink)
	h.text(Vector2(458,832),"◀",25,dim); h.text(Vector2(947,832),"▶",25,dim)
	h.text(Vector2(475,865),"← / → 切换同事    ·    获救后恢复自己的视角",16,dim)
	h.text(Vector2(55,101),"请同事前往西侧待核验室门外，长按 E 复核。",16,dim)
	if is_instance_valid(subject) and subject.hidden:
		h.rect(Rect2(field.position.x,75,field.size.x,255),Color(.008,.013,.01,.99)); h.rect(Rect2(field.position.x,568,field.size.x,213),Color(.008,.013,.01,.99))
		h.rect(Rect2(0,330,180,238),Color(.008,.013,.01,.98)); h.rect(Rect2(1260,330,180,238),Color(.008,.013,.01,.98))

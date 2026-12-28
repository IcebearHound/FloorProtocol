extends Node

var game
var camera: Camera3D
var lamp: SpotLight3D
var target_id=0
var active=false

func candidates() -> Array:
	var ids=[]
	for id in game.players:
		var p=game.players[id]
		if p!=game.local_player and not p.captured and p.death_until<=game.state.get("elapsed",0): ids.append(id)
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
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point=game.hud.local_point(event.position)
		if Rect2(430,795,90,60).has_point(point): cycle(-1); return true
		if Rect2(920,795,90,60).has_point(point): cycle(1); return true
	return false

func stop():
	if not active: return
	restore_target(); target_id=0; active=false
	camera.current=false; lamp.visible=false
	if is_instance_valid(game.local_player): game.local_player.camera.make_current()
	game.pointer.release()

func _process(_delta):
	var p=game.local_player
	if game.phase!="playing" or not is_instance_valid(p) or not p.captured:
		stop(); return
	if not camera:
		camera=Camera3D.new(); camera.near=.06; camera.far=90; camera.fov=79; add_child(camera)
		lamp=SpotLight3D.new(); lamp.light_energy=2.65; lamp.spot_range=19; lamp.spot_angle=38; lamp.shadow_enabled=true
		lamp.light_color=Color("e4e3c7"); camera.add_child(lamp)
	if not active:
		active=true; game.pointer.release(); game.hud.rules_visible=false
		game.hud.close_modal(); game.hud.backpack.close(false)
	var ids=candidates()
	if not ids.has(target_id): cycle(1)
	if target_id==0:
		camera.current=false; lamp.visible=false; p.camera.make_current(); return
	var target=game.players[target_id]
	camera.global_position=target.global_position+Vector3(0,1.35 if target.hidden else 1.04 if target.crouching else 1.64,0)
	camera.global_rotation=Vector3(0 if target.hidden else target.pitch,target.hide_yaw if target.hidden else target.rotation.y,0)
	camera.cull_mask=1048571 if target.hidden else 1048573 # Never render the captive's viewmodel.
	camera.make_current()
	target.avatar.visible=false
	lamp.visible=target.effective_flashlight()

func draw(h):
	var ink=Color("cbb58d"); var dim=Color("82968c")
	var field=preload("res://scripts/field_frame.gd").screen(h.canvas)
	h.rect(Rect2(field.position,Vector2(field.size.x,75.-field.position.y)),Color(.008,.015,.013,.92))
	h.rect(Rect2(field.position.x,781,field.size.x,field.end.y-781.),Color(.008,.015,.013,.94))
	h.text(Vector2(55,45),"身份待核验  /  同事随身影像",22,ink,true)
	var label="暂无可观战同事 · 等待应急复核" if target_id==0 else game.players[target_id].name_tag
	h.text(Vector2(545,820),label.left(22),23,ink)
	h.text(Vector2(458,832),"◀",25,dim); h.text(Vector2(947,832),"▶",25,dim)
	h.text(Vector2(475,865),"← / → 切换同事    ·    获救后恢复自己的视角",16,dim)
	h.text(Vector2(55,101),"请同事前往西侧待核验室门外，长按 E 复核。",16,dim)
	if target_id!=0 and game.players[target_id].hidden:
		h.rect(Rect2(field.position.x,75,field.size.x,255),Color(.008,.013,.01,.99)); h.rect(Rect2(field.position.x,568,field.size.x,213),Color(.008,.013,.01,.99))
		h.rect(Rect2(0,330,180,238),Color(.008,.013,.01,.98)); h.rect(Rect2(1260,330,180,238),Color(.008,.013,.01,.98))

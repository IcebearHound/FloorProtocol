extends RefCounted
var c
func page(phone):
	var p=c.game.local_player
	var a=phone.apps
	var columns=a.row(c.panel_body)
	var stage=PanelContainer.new()
	stage.custom_minimum_size.x=146
	stage.add_theme_stylebox_override("panel",a.Glass.plate(Color("233844"),20,5))
	columns.add_child(stage)
	var preview=build_preview(p,stage)
	var fields=VBoxContainer.new()
	fields.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fields.add_theme_constant_override("separation",9); columns.add_child(fields)
	a.text(fields,"姓名",16,a.MUTED)
	var name_field=LineEdit.new()
	name_field.name="CharacterName"; name_field.text=p.name_tag
	name_field.max_length=16; name_field.custom_minimum_size.y=46
	name_field.placeholder_text="请输入姓名"; fields.add_child(name_field)
	a.text(fields,"衣着",16,a.MUTED)
	var clothes=OptionButton.new()
	clothes.name="CharacterOutfit"; clothes.custom_minimum_size.y=46
	for name in c.wardrobe.LABELS: clothes.add_item(name)
	clothes.select(p.home_outfit); fields.add_child(clothes)
	clothes.item_selected.connect(func(index): preview.home_outfit=index; c.wardrobe.apply_outfit(preview))
	var save=func(): c.request("character",JSON.stringify({"name":name_field.text,"outfit":clothes.selected}))
	fields.add_spacer(false)
	var button=a.action(fields,"保存姓名与服饰",save)
	button.name="SaveCharacter"; button.theme_type_variation=&"PhoneMint"
	button.custom_minimum_size.y=48
	name_field.text_submitted.connect(func(_text): save.call())
	var turn=a.row(c.panel_body)
	var rotate=func(angle: float):
		var tween=stage.create_tween()
		tween.tween_property(preview.avatar,"rotation:y",angle,.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for direction in [["正面",-.2],["侧面",PI*.5],["背面",PI]]:
		var option=a.action(turn,direction[0],rotate.bind(direction[1]))
		option.tooltip_text="查看"+direction[0]
	var detail=a.text(c.panel_body,"保存后，队友会看到新的姓名和衣着。",16,a.MUTED)
	detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func build_preview(p,parent: Control=null) -> Dictionary:
	if parent==null: parent=c.panel_body
	var box=SubViewportContainer.new(); box.name="CharacterPreview"; box.custom_minimum_size=Vector2(0,240); box.stretch=true; box.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(box)
	var view=SubViewport.new(); view.size=Vector2i(430,240); view.own_world_3d=true; view.transparent_bg=true; box.add_child(view)
	var stage=Node3D.new(); view.add_child(stage)
	var actor=load("res://scripts/staff_avatar.gd").new(); actor.name="PreviewActor"; stage.add_child(actor); actor.build(false,p.role,p.avatar.appearance)
	actor.rotation.y=-.2
	var preview={"avatar":actor,"home_outfit":p.home_outfit}; c.wardrobe.apply_outfit(preview)
	var camera=Camera3D.new(); stage.add_child(camera); camera.position=Vector3(0,1.1,3.5); camera.look_at(Vector3(0,.97,0)); camera.fov=35; camera.current=true
	var environment=WorldEnvironment.new(); environment.environment=Environment.new(); environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("252e32")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; environment.environment.ambient_light_color=Color.WHITE; environment.environment.ambient_light_energy=.65; stage.add_child(environment)
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-35,-20,0); light.light_energy=1.2; stage.add_child(light)
	return preview
func apply(id: int,payload: String):
	if payload.length()>256: return
	var data=JSON.parse_string(payload)
	if not data is Dictionary or not data.get("name") is String: return
	var outfit=data.get("outfit",-1)
	if not (outfit is int or outfit is float) or not is_finite(float(outfit)) or outfit!=floor(outfit) or outfit<0 or outfit>=c.wardrobe.LABELS.size(): return
	var name=data.name.strip_edges()
	if name.is_empty() or name.length()>16: c.send_message(id,"姓名需要 1–16 个字。"); return
	for i in range(name.length()):
		if name.unicode_at(i)<32 or name.unicode_at(i)==127: return
	name=name.replace("[","［").replace("]","］")
	c._character_changed(id,name,int(outfit))
	for peer in c.game.room_peers(): c._character_changed.rpc_id(peer,id,name,int(outfit))
	c.remember_member(id)
	if c.active and not c.model.save_game(): c.send_message(id,"角色资料已应用，但存档写入失败，请检查保存位置。"); return
	c.game.players[id].avatar.play_action("interact",.7)
	c.send_message(id,"姓名与服饰已保存。")

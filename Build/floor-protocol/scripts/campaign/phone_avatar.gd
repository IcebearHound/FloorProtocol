extends RefCounted
## Contact portraits use the actual player's appearance and outfit when online.
const Portrait=preload("res://scripts/campaign/person_portrait.gd")
static var player_views={}

static func player_texture(c,p) -> Texture2D:
	for old in player_views.keys():
		if not is_instance_valid(player_views[old]): player_views.erase(old)
	var key=str(c.get_instance_id())+":"+str([p.avatar.appearance,p.role,p.home_outfit])
	if not player_views.has(key):
		# One portrait render per appearance, shared by every message bubble.
		var view=SubViewport.new(); view.name="JuxinPlayerPortrait"; view.size=Vector2i(128,128); view.own_world_3d=true; view.render_target_update_mode=SubViewport.UPDATE_ONCE; c.add_child(view)
		var actor=preload("res://scripts/staff_avatar.gd").new(); view.add_child(actor); actor.build(false,p.role,p.avatar.appearance); actor.set_process(false)
		c.wardrobe.apply_outfit({"avatar":actor,"home_outfit":p.home_outfit})
		var camera=Camera3D.new(); view.add_child(camera); camera.position=Vector3(0,1.63,1.35); camera.look_at(Vector3(0,1.50,0)); camera.fov=34
		var env=Environment.new(); env.background_mode=Environment.BG_COLOR; env.background_color=Color("293a52"); env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("dcecff"); env.ambient_light_energy=.9; camera.environment=env
		var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-30,-25,0); light.light_energy=1.6; view.add_child(light)
		player_views[key]=view
	return player_views[key].get_texture()
static func add(parent: Control,c,key: String,person: String,extent: int=48) -> Control:
	var holder=PanelContainer.new(); holder.name="ContactAvatar"; holder.custom_minimum_size=Vector2(extent,extent); holder.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN; holder.size_flags_vertical=Control.SIZE_SHRINK_BEGIN; holder.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(holder)
	var style=StyleBoxFlat.new(); style.bg_color=Color("293a52"); style.set_corner_radius_all(12); holder.add_theme_stylebox_override("panel",style); holder.clip_contents=true
	if key=="team":
		var image=TextureRect.new(); image.texture=load("res://assets/ui/library_icons/TwoPlayer.svg"); image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; image.modulate=Color("94b9fa"); image.mouse_filter=Control.MOUSE_FILTER_IGNORE; holder.add_child(image)
	elif key.begins_with("peer:") and c.game.players.has(int(key.trim_prefix("peer:"))):
		var p=c.game.players[int(key.trim_prefix("peer:"))]
		var image=TextureRect.new(); image.texture=player_texture(c,p); image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; image.mouse_filter=Control.MOUSE_FILTER_IGNORE; holder.add_child(image)
	elif key.begins_with("peer:") or key.begins_with("friend:"):
		var initial=Label.new(); initial.text=person.left(1); initial.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; initial.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; initial.add_theme_font_size_override("font_size",int(extent/2)); initial.mouse_filter=Control.MOUSE_FILTER_IGNORE; holder.add_child(initial)
	else:
		Portrait.add(holder,Portrait.skin_for(person),extent)
	return holder

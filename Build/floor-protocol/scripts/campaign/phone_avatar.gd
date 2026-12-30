extends RefCounted
## Contact portraits use the actual player's appearance and outfit when online.
const Portrait=preload("res://scripts/campaign/person_portrait.gd")
static var player_views={}

# Portrait textures can be shared by two identical outfits. Fade only the
# owner's contact print, never the cached portrait or another viewer's copy.
class OwnPhoto extends TextureRect:
	const Underprint=preload("res://scripts/campaign/safe07_underprint.gd")
	var game
	func _process(_delta):
		if not is_visible_in_tree() or not is_instance_valid(game): return
		self_modulate.a=1.-smoothstep(.38,.97,Underprint.trial_pressure(game))


# The same three faces as the pinned cards at the kennel. Rasterize each
# once at 2x; opening the shop never needs a live animal or a 3D viewport.
static var pet_faces={}
static func pet(kind: String) -> Texture2D:
	if pet_faces.has(kind): return pet_faces[kind]
	var paper={"dog":"9cbdb2","hound":"edb27f","shepherd":"8fc0bf"}[kind]
	var fur={"dog":"45404a","hound":"fff1d8","shepherd":"d08b49"}[kind]
	var ear="26212a" if kind=="dog" else "453134"
	var muzzle="ae9071" if kind=="dog" else "ffe6b7"
	var art='<rect width="80" height="80" rx="13" fill="#%s"/>'%paper
	var ears="M12 8L33 24 17 42Z M68 8L47 24 63 42Z" if kind=="shepherd" else "M31 19C10 13 0 49 11 56Q21 63 27 37Z M49 19C70 13 80 49 69 56Q59 63 53 37Z"
	art+='<path d="%s" fill="#%s"/><circle cx="40" cy="39" r="25" fill="#%s"/>'%[ears,ear,fur]
	match kind:
		"dog": art+='<path d="M26 30l6-2m16 0 6 2" stroke="#c39976" stroke-width="3.5" stroke-linecap="round"/>'
		"hound": art+='<path d="M17 31Q21 16 36 14C48 24 34 50 23 48Q14 46 17 31" fill="#453134"/>'
		"shepherd": art+='<path d="M30 16Q40 12 50 16C51 48 29 48 30 16" fill="#453134"/>'
	art+='<rect x="24" y="60" width="32" height="5" rx="2" fill="#95412b"/><circle cx="40" cy="66" r="3.6" fill="#f6bb5b"/>'
	art+='<rect x="36" y="52" width="8" height="11" rx="4" fill="#d45843"/>'
	for x in [29,51]:
		art+='<ellipse cx="%s" cy="38" rx="3.7" ry="4.4" fill="#211e24"/><circle cx="%s" cy="36.5" r="1.4" fill="#ffedc9"/>'%[x,x-1]
		art+='<ellipse cx="%s" cy="51" rx="9" ry="7.5" fill="#%s"/>'%[34 if x==29 else 46,muzzle]
	art+='<path d="M34 46C34 41 46 41 46 46Q40 55 34 46" fill="#211e24"/>'
	var image=Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 80 80">'+art+'</svg>')
	pet_faces[kind]=ImageTexture.create_from_image(image)
	return pet_faces[kind]

static func pet_icon(kind: String) -> TextureRect:
	var face=TextureRect.new()
	face.texture=pet(kind)
	face.custom_minimum_size=Vector2(62,62)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return face

static func player_texture(c,p) -> Texture2D:
	for old in player_views.keys():
		if not is_instance_valid(player_views[old]): player_views.erase(old)
	var key=str(c.get_instance_id())+":"+str([p.avatar.appearance,p.role,p.home_outfit])
	if not player_views.has(key):
		# One portrait render per appearance, shared by every message bubble.
		var view=SubViewport.new(); view.name="JuxinPlayerPortrait"; view.size=Vector2i(128,128); view.own_world_3d=true; view.render_target_update_mode=SubViewport.UPDATE_ONCE; c.add_child(view)
		var actor=preload("res://scripts/staff_avatar.gd").new(); view.add_child(actor); actor.build(false,p.role,p.avatar.appearance); actor.set_process(false)
		c.wardrobe.apply_outfit({"avatar":actor,"home_outfit":p.home_outfit})
		var camera=Camera3D.new(); view.add_child(camera); camera.position=Vector3(0,1.63,1.35); camera.look_at(Vector3(0,1.50,0)); camera.fov=28
		var env=Environment.new(); env.background_mode=Environment.BG_COLOR; env.background_color=Color("293a52"); env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("dcecff"); env.ambient_light_energy=.9; camera.environment=env
		var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-30,-25,0); light.light_energy=1.6; view.add_child(light)
		player_views[key]=view
	return player_views[key].get_texture()
static func add(parent: Control,c,key: String,person: String,extent: int=48) -> Control:
	var holder=PanelContainer.new(); holder.name="ContactAvatar"; holder.custom_minimum_size=Vector2(extent,extent); holder.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN; holder.size_flags_vertical=Control.SIZE_SHRINK_BEGIN; holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style=StyleBoxFlat.new(); style.bg_color=Color("293a52"); style.set_corner_radius_all(12); holder.add_theme_stylebox_override("panel",style); holder.clip_contents=true
	# Install the contact skin before entering a registry panel. Its inherited
	# 24/20 margins must never enlarge a 46 px portrait to 94 x 86.
	style.set_content_margin_all(0)
	holder.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	parent.add_child(holder)
	if key in ["team","notice","delivery"]:
		var glass=preload("res://scripts/campaign/phone_glass_theme.gd")
		var face={"team":["users","17483f",glass.GREEN],"notice":["archive","273f59",glass.BLUE],"delivery":["parcel","513626",glass.APRICOT]}[key]
		style.bg_color=Color(face[1]); style.set_content_margin_all(roundi(extent*.18))
		var image=TextureRect.new()
		image.texture=glass.glyph(face[0])
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.modulate=face[2]; image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		holder.add_child(image)
	elif key.begins_with("peer:") and c.game.players.has(int(key.trim_prefix("peer:"))):
		var p=c.game.players[int(key.trim_prefix("peer:"))]
		var self_print=p==c.game.local_player and c.game.state.has("section_file")
		var image=OwnPhoto.new() if self_print else TextureRect.new()
		if self_print: image.game=c.game
		image.texture=player_texture(c,p)
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		holder.add_child(image)
	elif key.begins_with("peer:") or key.begins_with("friend:"):
		var initial=Label.new(); initial.text=person.left(1); initial.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; initial.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; initial.add_theme_font_size_override("font_size",int(extent/2)); initial.mouse_filter=Control.MOUSE_FILTER_IGNORE; holder.add_child(initial)
	else:
		Portrait.add(holder,Portrait.skin_for(person),extent)
	return holder

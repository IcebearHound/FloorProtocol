extends RefCounted
## Fixed actor portraits are rendered by dev/build_prepared_ui.gd.
const Cast=preload("res://scripts/campaign/residential_cast.gd")
const PORTRAITS="res://assets/prepared/portraits.res"
static var portraits: Resource
static func add(parent: Control,skin: String,extent: int=64):
	if not portraits and ResourceLoader.exists(PORTRAITS): portraits=load(PORTRAITS)
	if portraits and portraits.steps.has(skin):
		var image=TextureRect.new(); image.texture=portraits.steps[skin]; image.custom_minimum_size=Vector2(extent,extent); image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; image.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(image); return image
	return add_live(parent,skin,extent)

static func add_live(parent: Control,skin: String,extent: int=64):
	var people=preload("res://scripts/cast.gd").employees()
	for i in people.size():
		if people[i].key!=skin: continue
		var texture=AtlasTexture.new(); texture.atlas=load("res://assets/textures/staff-grid.png")
		texture.region=Rect2((i%9)*108+26,int(i/9)*108+10,56,57)
		var portrait=TextureRect.new(); portrait.texture=texture; portrait.custom_minimum_size=Vector2(extent,extent); portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; parent.add_child(portrait); return portrait
	return photograph(parent,skin,extent)

static func photograph(parent: Control,skin: String,extent: int):
	var holder=SubViewportContainer.new(); holder.custom_minimum_size=Vector2(extent,extent); holder.stretch=true; holder.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(holder)
	var view=SubViewport.new(); view.size=Vector2i(extent*2,extent*2); view.own_world_3d=true; view.transparent_bg=false; view.render_target_update_mode=SubViewport.UPDATE_ONCE; holder.add_child(view)
	var actor=load("res://scripts/staff_avatar.gd").new(); view.add_child(actor); actor.build(false,3,skin); actor.set_process(false)
	var camera=Camera3D.new(); view.add_child(camera); camera.position=Vector3(0,1.63,1.35); camera.look_at(Vector3(0,1.50,0)); camera.fov=34
	var env=Environment.new(); env.background_mode=Environment.BG_COLOR; env.background_color=Color("263d58"); env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("dcecff"); env.ambient_light_energy=.9; camera.environment=env
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-30,-25,0); light.light_energy=1.6; view.add_child(light)
	return holder
static func skin_for(name: String) -> String:
	var names=["张阿姨","林护士","周师傅","许店长","小陈","老何"]
	for i in names.size():
		if name.contains(names[i]): return Cast.SKINS[i]
	# Service contacts use the same cast as their visible world actors.
	var contacts={"阿岚":"Character_30_Female","接诊护士":"Character_24_Female_Doctor","药师陈姐":"Character_23_Female_Doctor","餐厅老板":"Character_13","洗衣房店员":"Character_35_Female","园艺管理员":"Character_10","加油站":"Character_09","设备管理员":"Character_07","旧屋看护人":"Character_31","陈医生":"Character_25_Doctor","接待员":"Character_24_Female_Doctor","配餐员":"Character_Female_03","车队领队":"Character_17_Police","门卫老许":"Character_17_Police"}
	for contact in contacts:
		if name.contains(contact): return "cast/psx/"+contacts[contact]
	if name.contains("配送") or name.contains("小方"): return "cast/psx/Character_08"
	if name.contains("保安") or name.contains("值守"): return "cast/psx/Character_17_Police"
	return "cast/psx/Character_25_Doctor" if name.contains("医") else "cast/psx/Character_18_Police"

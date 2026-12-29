extends RefCounted
## One live render target per handset. Switching to a teammate never grants
## control of their aircraft. Flight is local radio, not a cellular purchase.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const MINT=Color("89e1c9")
var viewport: SubViewport
var camera: Camera3D
var status: Label
var watch=""
var fingerprint=""
var delay=0.
var drag=Vector2.ZERO
var cargo=""

func reset():
	if is_instance_valid(viewport): viewport.queue_free()
	viewport=null; camera=null; status=null; watch=""; fingerprint=""; drag=Vector2.ZERO; cargo=""

func local_token(c) -> String:
	return c.public.get("physical_items",{}).get("members",{}).get(str(c.game.multiplayer.get_unique_id()),"")

func signature(c,rows: Dictionary) -> String:
	var result=""
	for key in rows: result+=key+rows[key].load
	return result+str(c.public.get("physical_items",{}).get("bags",{}).get(local_token(c),{}))

func select_channel(phone,token: String):
	watch=token; phone.open("drone",false)

func overlay(frame: Control,text: String,at: Vector2,align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label=Label.new()
	frame.add_child(label); label.position=at
	label.text=text; label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=align
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_color_override("font_color",MINT)
	label.add_theme_color_override("font_outline_color",Color("182322"))
	label.add_theme_constant_override("outline_size",6)
	return label

func show(link,apps):
	var c=apps.c; var parent=c.panel_body
	if not c.active or c.map_kind!="home" or not c.five_day.enabled():
		apps.text(parent,"无人机仅在住宅街区可用。",18); return
	var rows=link.fleet(c.public)
	var mine=local_token(c)
	if not rows.has(watch): watch=mine
	var bag=c.public.get("physical_items",{}).get("bags",{}).get(mine,{})
	fingerprint=signature(c,rows)
	var top=apps.row(parent)
	var own=apps.action(top,"我的无人机",select_channel.bind(apps.phone,mine))
	own.disabled=watch==mine
	for peer in c.game.players:
		var token=c.public.physical_items.members.get(str(peer),"")
		if token==mine or not rows.has(token): continue
		var other=apps.action(top,"监看 · "+c.social.player_name(peer),select_channel.bind(apps.phone,token))
		other.disabled=watch==token
	if watch==mine and not rows.has(mine):
		var card=apps.card(parent)
		var icon=TextureRect.new(); icon.texture=Catalog.ui_icon("drone")
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.y=170; card.add_child(icon)
		var title=apps.text(card,"四旋翼无人机    /    图传遥控",24)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var tip=apps.text(card,"巡航 11 米/秒   ·   加速 23 米/秒   ·   单件运货",17,MINT)
		tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if bag.get("drone",0)>0:
			apps.text(card,"面向空地起飞。在身边装货，飞到目的地低空卸货。收起手机后悬停，队友可从「无人机」监看。",17)
			var launch=apps.action(card,"起飞   ·   背包内 %d 架"%int(bag.drone),c.request.bind("drone","launch",""))
			launch.name="DroneLaunch"; launch.theme_type_variation="PhonePrimary"
		else:
			apps.text(card,"完成首单后，在「商店 → 商城 → 补给」购买无人机。签收人可以驾驶，队友可看实时画面。",17)
			apps.action(card,"去商店  ·  ¥%d"%Catalog.DEFINITIONS.drone.price,func(): apps.store_section="商城"; c.five_day.delivery.aisle="补给"; apps.phone.open("shop"))
		return
	if not is_instance_valid(viewport):
		viewport=SubViewport.new(); viewport.name="QuadOptics"; viewport.size=Vector2i(1024,480)
		viewport.world_3d=c.game.get_world_3d(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		c.add_child(viewport)
		camera=Camera3D.new(); camera.fov=79.; camera.near=.04; camera.far=240.
		camera.cull_mask=5; viewport.add_child(camera)
	var feed=TextureRect.new(); feed.name="DroneLive"; parent.add_child(feed)
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	feed.custom_minimum_size.y=clampf(c.panel.size.y-308.,200.,505.)
	feed.texture=viewport.get_texture(); feed.mouse_filter=Control.MOUSE_FILTER_STOP
	feed.mouse_default_cursor_shape=Control.CURSOR_CROSS
	feed.gui_input.connect(func(event):
		if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT: drag-=event.relative*.016)
	status=overlay(feed,"●  实时图传",Vector2(16,12))
	var reticle=overlay(feed,"＋",Vector2.ZERO,HORIZONTAL_ALIGNMENT_CENTER)
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	if watch!=mine:
		apps.text(parent,"队友画面  ·  仅监看，驾驶权留在机主手中。",16,apps.MUTED); return
	var row=rows[mine]
	var actions=apps.row(parent)
	if row.load=="":
		var goods=link.Cargo.filter(func(key): return bag.get(key,0)>0)
		if not goods.is_empty():
			var select=OptionButton.new(); select.name="DroneFreight"
			select.size_flags_horizontal=Control.SIZE_EXPAND_FILL; actions.add_child(select)
			for key in goods: select.add_item("%s ×%d"%[Catalog.title(key),bag[key]])
			if cargo not in goods: cargo=goods[0]
			select.select(goods.find(cargo))
			select.item_selected.connect(func(i): cargo=goods[i])
			apps.action(actions,"装货",func(): c.request("drone","load",cargo)).name="DroneLoad"
		else: apps.text(actions,"货架空闲 · 背包暂无可运物品",16,apps.MUTED)
	else:
		apps.text(actions,"机腹  ·  "+Catalog.title(row.load),17,MINT)
		apps.action(actions,"放下货物",c.request.bind("drone","unload","")).name="DroneUnload"
	apps.action(actions,"收回背包",c.request.bind("drone","pack","")).name="DronePack"
	apps.text(parent,"WASD 飞行   ·   Shift 加速   ·   空格上升 / Ctrl 下降   ·   方向键或拖动画面转向   ·   松开悬停",16)
	apps.text(parent,"距机主 2.8 米内可装货，离地 6 米内可卸货。货物落地后，任何队友都能按 E 拾取。",15,apps.MUTED)

func key(code: Key) -> float:
	return 1. if Input.is_physical_key_pressed(code) else 0.

func tick(link,rows: Dictionary,dt: float):
	var c=link.c
	if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if not link.viewing():
		drag=Vector2.ZERO; return
	if signature(c,rows)!=fingerprint:
		c.handbook.open("drone",false)
		return
	if not rows.has(watch) or not is_instance_valid(status) or not is_instance_valid(viewport) or not link.rigs.has(watch): return
	var craft=link.rigs[watch]
	var row=rows[watch]
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	camera.environment=c.device_optical_environment()
	camera.global_transform=Transform3D(Basis(Vector3.UP,row.yaw)*Basis(Vector3.RIGHT,row.pitch),craft.to_global(Vector3(0,.008,-.178)))
	var speed=link.velocities.get(watch,Vector3.ZERO).length()
	var eye=craft.global_position
	var hit=c.game.ground.line(c.game.local_player,eye,eye-Vector3.UP*70.)
	var height="—" if hit.is_empty() else "%.1f m"%(eye.y-hit.position.y)
	status.text="●  LIVE    /    %s     离地 %s     %.1f m/s     距离 %d m"%["悬停" if speed<.1 else "飞行",height,speed,roundi(eye.distance_to(c.game.local_player.global_position))]
	if watch!=local_token(c) or not c.game.pointer.focused: return
	delay-=dt
	if delay>0: return
	delay=.05
	var turn=Vector2(key(KEY_LEFT)-key(KEY_RIGHT),key(KEY_UP)-key(KEY_DOWN))+drag
	drag=Vector2.ZERO
	var motion=Vector3(key(KEY_D)-key(KEY_A),key(KEY_SPACE)-key(KEY_CTRL),key(KEY_S)-key(KEY_W))
	var fast=Input.is_key_pressed(KEY_SHIFT)
	if c.game.authority: link.steer(c.game.multiplayer.get_unique_id(),c.session_clock_epoch,motion,turn,fast)
	else: c._drone_command.rpc_id(1,c.session_clock_epoch,motion,turn,fast)

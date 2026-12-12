extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Local optical frames are deliberately delayed; they are never a safety certificate.
const DELAY=2.0
const INTERVAL=.5
var MOUNT:
	get: return Space.point(c,"A02",Vector3(-19.35,2.75,-26.74))
var SUBJECT:
	get: return Space.point(c,"A02",Vector3(-20.4,.9,-26.65))
const PANEL="five_well_watch"
const TARGET="five_well_screen"
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var camera_model: Node3D
var viewport: SubViewport
var camera: Camera3D
var feed: TextureRect
var caption: Label
var frames=[]
var pending=false
var epoch=0
var next_sample=0.0
var displayed_at=-1.0
var opener_token=""

func setup(world):
	_world=weakref(world); c=w.c
	camera_model=preload("res://scripts/campaign/camera_mount.gd").build(w.root,MOUNT,c.ORIGIN+SUBJECT,Vector3.LEFT)
	camera_model.name="ServiceWellOptics"
	var bench=w.underground.repair.BENCH
	w.underground.repair.asset("office/computer_monitor",Vector3(.34,.34,.15),bench+Vector3(-.77,.83,.06),PI/2)
	w.anchor(TARGET,"检修台 · 井口延时影像",bench+Vector3(-.60,1.17,.03),bench+Vector3(-.60,.04,-1.05))
	c.targets[TARGET].get_child(0).shape.size=Vector3(.30,.18,.08)

func eye() -> Vector3:
	return preload("res://scripts/campaign/camera_mount.gd").lens_position(camera_model)

func permitted(view: Dictionary,p) -> bool:
	if view.five_day.event!="D5-03" or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return false
	return c.Reach.accessible(p,c.targets[TARGET],2.4) or c.Reach.accessible(p,c.targets.five_bypass_indicator,2.4)

func online() -> bool:
	return c.public.five_day.world.get("underground",{}).get("metro_power",false)

func local_token() -> String:
	return c.member_tokens.get(c.game.local_player.peer_id,c.game.reconnect_token.sha256_text())

func open():
	if not permitted(c.public,c.game.local_player): return
	c.open_panel(PANEL)

func panel(key: String) -> bool:
	if key!=PANEL: return false
	clear()
	opener_token=local_token()
	c.paragraph("井口固定机位 · 延时摄影\n图像延迟至少 2 秒。镜头外和墙后仍有盲区；离开画面不代表窄路已经安全。")
	feed=TextureRect.new(); feed.custom_minimum_size=Vector2(820,260); feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; c.panel_body.add_child(feed)
	caption=c.label("等待井口影像缓冲……",20); c.panel_body.add_child(caption)
	w.underground.aid.controls()
	w.underground.tools_line.controls()
	viewport=SubViewport.new(); viewport.size=Vector2i(640,360); viewport.world_3d=c.game.get_world_3d(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; w.root.add_child(viewport)
	camera=Camera3D.new(); viewport.add_child(camera); camera.global_position=eye(); camera.look_at(c.ORIGIN+SUBJECT); camera.fov=78; camera.near=.035; camera.cull_mask=1048571; camera.environment=c.environment; camera.current=true
	next_sample=0; return true

func clear():
	epoch+=1; pending=false; frames=[]; displayed_at=-1; opener_token=""
	if is_instance_valid(viewport): viewport.queue_free()
	viewport=null; camera=null; feed=null; caption=null

func sample(_now: float):
	if pending or not is_instance_valid(viewport) or DisplayServer.get_name()=="headless": return
	pending=true; var version=epoch; var source=viewport
	source.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if epoch!=version or not is_instance_valid(source): return
	var picture=source.get_texture().get_image()
	if online() and not picture.is_empty(): frames.append({"time":float(c.public.total_time),"texture":ImageTexture.create_from_image(picture)})
	pending=false

func visuals():
	c.targets[TARGET].collision_layer=4 if c.public.five_day.event=="D5-03" else 0
	if not is_instance_valid(viewport): return
	var p=c.game.local_player
	if c.modal_key!=PANEL or not c.panel.visible: clear(); return
	if c.paused or c.failure or not permitted(c.public,p) or opener_token!=local_token():
		c.close_panel(); clear(); return
	if not online():
		frames=[]; feed.texture=null; displayed_at=-1
		caption.text="井口影像离线 · 旁路供电尚未恢复。井口情况与机械标记仍可核对。\n"+alarm_status(); return
	var now=float(c.public.total_time)
	if now>=next_sample: next_sample=now+INTERVAL; sample(now)
	while not frames.is_empty() and now-float(frames[0].time)>=DELAY:
		var frame=frames.pop_front(); feed.texture=frame.texture; displayed_at=frame.time
	if displayed_at>=0 and now-displayed_at<=DELAY+1.5:
		caption.text="井口延时影像 · %.1f 秒前 · 井口观察：%s\n%s · %s"%[now-displayed_at,"发现身影" if c.public.five_day.world.well_repair.surface_people>0 else "未见人员", "末段已闭锁" if c.public.five_day.world.well_repair.latched else "末段未闭锁",alarm_status()]
	else:
		feed.texture=null; caption.text="等待井口影像缓冲……" if displayed_at<0 else "影像已过期 · 等待新帧，勿据旧图判断返回路线。"

func alarm_status() -> String:
	var f=c.public.five_day
	return "外放%s · 共用电池%d%%"%["发声" if f.world.get("well_aid",{}).get("alarm_on",false) else "待机",ceili(float(f.world.get("preparation",{}).get("alarm_energy",0)))]

func restore(): clear(); camera_model=null

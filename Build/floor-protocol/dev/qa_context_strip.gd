extends SceneTree
var failures=[]
var out=OS.get_environment("FLOOR_GUIDE_QA")
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	if not ok: failures.append(label); push_error(label)
func run():
	var screen=Control.new(); screen.size=Vector2(1440,900); root.add_child(screen)
	screen.theme=load("res://assets/ui/registry/night_registry.tres")
	var chapter=preload("res://scripts/campaign/chapter_director.gd").new()
	var label=chapter.label("",20); label.size=Vector2(720,90); screen.add_child(label)
	var strip=preload("res://scripts/campaign/context_icons.gd").new(); strip.source=label; screen.add_child(strip)
	var caption=Panel.new(); caption.position=Vector2(200,575); caption.size=Vector2(1040,162); screen.add_child(caption); strip.caption=caption
	var modal=Panel.new(); screen.add_child(modal); modal.hide(); strip.modal=modal
	label.text="[ E ] 反向操作 · 请让开门板滑动路径  [ Q ] 猫眼 / 询问  [ C ] 加固门框"
	for i in 4: await process_frame
	check(strip.visible and not label.visible and strip.get_child_count()==3,"three distinct key hints")
	check(strip.get_child(0).text.contains("请让开门板滑动路径") and strip.get_child(1).text.contains("猫眼 / 询问"),"warning and alternate meaning not truncated")
	check(strip.mouse_filter==Control.MOUSE_FILTER_IGNORE and strip.get_children().all(func(b): return b.focus_mode==Control.FOCUS_NONE and b.mouse_filter==Control.MOUSE_FILTER_IGNORE),"HUD cannot take mouse or keyboard focus")
	check(not strip.get_rect().intersects(caption.get_rect()),"chips clear passive dialogue")
	if not out.is_empty() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(out.path_join("shortcuts.png"))
	label.text="双手正忙\n[ E ] 放下纸箱\n沿楼梯下楼"
	await process_frame; await process_frame
	check(not label.visible and strip.visible and not strip.get_rect().intersects(caption.get_rect()),"mixed context remains whole and clear of subtitles")
	check(strip.get_child_count()==3 and strip.get_child(0).text=="双手正忙" and strip.get_child(1).binding=="E" and strip.get_child(2).text=="沿楼梯下楼","no condition lost around a keycap")
	caption.hide(); await process_frame; await process_frame
	check(strip.position.y==525,"primary position restored after dialogue")
	label.text="门已锁定 · 请等其他人回来"
	await process_frame; await process_frame
	check(strip.visible and not label.visible and strip.get_child_count()==1,"status without shortcuts has a dedicated surface")
	modal.show(); await process_frame; await process_frame
	check(not label.visible and not strip.visible,"modal suppresses stale hints")
	chapter.free(); screen.queue_free(); await process_frame
	print("CONTEXT_STRIP failures=",failures); quit(0 if failures.is_empty() else 1)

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
	label.text="[ E ] 反向操作 · 请让开门板滑动路径  [ 左键 ] 猫眼 / 询问  [ R ] 加固门框"
	for i in 4: await process_frame
	check(strip.visible and not label.visible and strip.get_child_count()==3,"three distinct key hints")
	check(strip.get_child(0).text.contains("请让开门板滑动路径") and strip.get_child(1).text.contains("猫眼 / 询问"),"warning and alternate meaning not truncated")
	check(strip.mouse_filter==Control.MOUSE_FILTER_IGNORE and strip.get_children().all(func(b): return b.focus_mode==Control.FOCUS_NONE and b.mouse_filter==Control.MOUSE_FILTER_IGNORE),"HUD cannot take mouse or keyboard focus")
	check(not strip.get_rect().intersects(caption.get_rect()),"chips clear passive dialogue")
	if not out.is_empty() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(out.path_join("shortcuts.png"))
	label.text="[ E ] 打开一楼卫生间灯  [ 左键 ] 看猫眼"
	strip.unavailable="E"
	await process_frame; await process_frame
	var light=strip.get_child(0)
	check(light.unavailable and light.text=="打开一楼卫生间灯" and not strip.get_child(1).unavailable,"only the affected binding is grey")
	strip.unavailable=""
	await process_frame; await process_frame
	check(light==strip.get_child(0) and not light.unavailable,"power returns without a new label or a new chip")
	label.text="[ 按住 E ] 推车"
	var hold={"source":"five_day","kind":"hold","key":"E","id":"cart","event":"D2-03","progress":0.,"status":"waiting","tip":"等同伴松手"}
	check(strip.inline_work(hold) and label.text=="[ 按住 E ] 推车","a busy hold adds no extra line")
	await process_frame; await process_frame
	check(strip.get_child_count()==1 and strip.get_child(0).unavailable,"busy hold uses the same grey key")
	strip.work={}
	await doors(strip,label,chapter)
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

func doors(strip,label,c):
	var pivot=Node3D.new(); root.add_child(pivot)
	strip.leaf=pivot
	label.text="[ E ] 开关门  [ 左键 ] 看猫眼"
	for row in [["hinge","开门","关门"],["sliding","拉开移门","合上移门"],["overhead","抬起车库门","放下车库门"],["shutter","升起卷帘","降下卷帘"]]:
		pivot.set_meta("door_motion",row[0]); strip.requested_open=false
		pivot.rotation=Vector3.ZERO; pivot.set_meta("opening",0.)
		await process_frame; await process_frame
		var chip=strip.door_chip
		check(is_instance_valid(chip) and chip.text==row[1] and chip.aperture==0.,row[0]+" closed leaf")
		strip.requested_open=true
		pivot.rotation=Vector3(PI*.25,PI*-.25,0); pivot.set_meta("opening",.5)
		await process_frame; await process_frame
		check(chip==strip.door_chip and chip.text==row[2] and is_equal_approx(chip.aperture,.5),row[0]+" pending close, physical gap halfway")
		check(strip.get_child(1).motion=="iris" and strip.get_child(1).position.x>=chip.position.x+chip.size.x,"lens and label keep separate keycaps")
		if not out.is_empty() and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp(out.path_join(row[0]+".webp"))
	pivot.set_meta("door_motion","hinge")
	strip.requested_open=false; label.text="[ E ] 开门"
	await process_frame; await process_frame
	check(strip.door_chip!=null and strip.door_chip.text=="开门","story owns the same physical leaf")
	label.text="[ E ] 让三人进屋"
	await process_frame; await process_frame
	check(strip.door_chip==null and strip.get_child(0).text=="让三人进屋","a story choice is not a generic toggle")
	var day={"event":"D3-06","world":{"night":{"started":true}}}
	var view={"flags":{"hall_door_open":true},"five_day":day}
	check(c.five_day.night.crossing(view,"hall_door"),"do not close on a crossing passenger")
	view.flags.hall_door_open=false
	check(not c.five_day.night.crossing(view,"hall_door"),"old closed-door save can still open")
	day.event="D3-05"; day.world.reinforcement={"active":true}
	check(c.five_day.reinforcement.stowed(day,"garage_rear") and not c.five_day.reinforcement.stowed(day,"garage_front"),"only the rear curtain is stowed")
	label.text="[ E ] 开关门  [ 左键 ] 看猫眼"
	await process_frame; await process_frame
	pivot.free()
	await process_frame; await process_frame
	check(strip.leaf==null and strip.door_chip==null and strip.get_child_count()==2 and strip.get_child(1).motion=="iris","room unload detaches a freed door without losing the lens shortcut")

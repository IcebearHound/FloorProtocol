extends SceneTree
func _initialize(): call_deferred("run")
func run():
	root.size=Vector2i(1440,900)
	var screen=Control.new(); root.add_child(screen)
	screen.size=Vector2(1440,900)
	screen.theme=load("res://assets/ui/adwitr/theme.tres")
	var box=load("res://scripts/dialogue/ev_textbox.gd").new()
	box.position=Vector2(200,575); box.size=Vector2(1040,0); box.bottom_limit=865
	screen.add_child(box); box.silent=true; box.enable_choices()
	var jobs=load("res://scripts/campaign/neighborhood_jobs.gd")
	box.present("小陈 · 202",jobs.JOBS.laundry.brief+"\n[委托] 限前两天办理，所需用品由委托人提供。","layout",false)
	box.details("","↑ / ↓ 选择 · Enter 确认 · 鼠标点击确认 · 空格 显示全文 · Esc 返回")
	box.choices.set_options([
		{"id":"talk","text":"聊聊近况"},
		{"id":"tidying","text":"小陈的杂物篮 / 询问进展"},
		{"id":"laundry","text":"一袋换洗衣物 / 询问进展"},
		{"id":"end","text":"结束交谈"}])
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var bounds=box.get_global_rect(); var choices=box.choices.get_global_rect()
	var ok=bounds.end.y<=900 and bounds.position.y>=0 and choices.end.y<=900 and choices.position.x>=bounds.end.x+20 and is_equal_approx(choices.end.y,865) and box.body.get_content_height()<=box.body.size.y+1
	root.get_texture().get_image().save_png("res://qa/narrative-dialogue-layout.png")
	print("NARRATIVE_LAYOUT ",ok," body=",bounds," choices=",choices)
	quit(0 if ok else 1)

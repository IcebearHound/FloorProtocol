extends SceneTree
## Regenerate the engine splash from the live launcher card.
## Run in a rendering editor with --script res://dev/bake_boot_print.gd
## -- --write-boot. No fake progress indicator or clickable prompts on frame 0.
const TARGET="res://assets/registry_boot.png"
const Card=preload("res://scripts/menu_preload.gd")

func _initialize(): call_deferred("paint")

func paint():
	if "--write-boot" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless" or not OS.has_feature("editor"):
		push_error("Use an editor binary with a display and -- --write-boot")
		quit(2); return
	var surface=SubViewport.new()
	surface.disable_3d=true; surface.size=Vector2i(1440,900)
	surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	var background=ColorRect.new()
	background.color=Card.BACK; background.size=surface.size
	surface.add_child(background)
	var card=Card.new()
	surface.add_child(card)
	card.set_process(false)
	card.caption.text="正在启动游戏"
	card.amount.hide(); card.progress.hide()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var sheet=surface.get_texture().get_image()
	if not sheet or sheet.get_size()!=surface.size or sheet.get_pixel(340,249).r<.68 or sheet.get_pixel(10,10).r>.1:
		push_error("Incomplete print"); quit(1); return
	sheet.convert(Image.FORMAT_RGB8)
	var result=sheet.save_png(TARGET)
	print("BOOT_PRINT ",surface.size," result=",result)
	quit(0 if result==OK else 1)

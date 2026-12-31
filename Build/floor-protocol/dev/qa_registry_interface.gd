extends SceneTree
## Production controls and the actual 3D room; writes only isolated QA data.
class Session extends "res://scripts/game.gd":
	func _load_settings(_path: String=""): super._load_settings("user://qa-registry-prefs.cfg")
	func save_settings(_path: String=""): super.save_settings("user://qa-registry-prefs.cfg")
class Pointer extends "res://scripts/pointer_policy.gd":
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false

var output="res://qa/registry-interface"
var game
var failures=[]
var checks=[]
func _initialize(): call_deferred("run")
func frames(n=4):
	for i in n: await process_frame
func check(ok: bool,message: String):
	checks.append({"label":message,"ok":ok}); print("UI_CHECK ",ok," ",message)
	if not ok: failures.append(message); push_error(message)
func shot(id: String):
	await frames()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(output.path_join(id+".webp"),false,.89)
func click(control: Control,ctrl=false):
	check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()),str(control.name)+" is reachable")
	for pressed in [true,false]:
		var event=InputEventMouseButton.new(); event.button_index=MOUSE_BUTTON_LEFT; event.pressed=pressed
		event.ctrl_pressed=ctrl
		event.position=control.get_global_rect().get_center(); event.global_position=event.position; root.push_input(event,true)
		await process_frame
func run():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.unfocusable=true; root.position=Vector2i(-12000,-12000); root.size=Vector2i(1440,900)
	Engine.max_fps=60
	game=Session.new(); root.add_child(game); await frames(3); root.position=Vector2i(-12000,-12000)
	game.campaign.model.save_path="user://qa-registry-story.json"
	game.pointer=Pointer.new(); game.pointer.setup(game); game.pointer.focused=true; game.pointer.engaged=true
	var stage=game.menu_stage; var hud=game.hud
	check(not stage.navigation.exploring and stage.buttons.new.is_visible_in_tree(),"start action appears on entry")
	await create_timer(.5).timeout
	await shot("01-menu")
	await click(stage.buttons.settings); await create_timer(.4).timeout
	check(hud.modal=="settings","settings opens from the rail")
	if hud.modal=="settings":
		var tab=hud.modal_controls.find_child("SettingsTab1",true,false); await click(tab)
		check(hud.modal_controls.find_child("GraphicsPage",true,false).is_visible_in_tree(),"graphics tab opens")
		await click(hud.modal_controls.find_child("SettingsTab0",true,false))
		var slider=hud.modal_controls.find_child("Slider_主音量",true,false)
		var previous=slider.value; slider.value=.62
		check(absf(db_to_linear(AudioServer.get_bus_volume_db(0))-.62)<.002,"audio slider writes the real bus")
		slider.value=previous
		await shot("02-settings"); await click(hud.modal_controls.find_child("SettingsBack",true,false)); await frames()
	await click(stage.buttons.network); await create_timer(.4).timeout
	var join=hud.menu_controls.find_child("NetworkChooseJoin",true,false)
	if is_instance_valid(join):
		await click(join); await frames()
		check(is_instance_valid(hud.ip_field),"join opens the address field")
		await shot("03-network")
	hud.show_menu(); await frames()
	root.size=Vector2i(1280,720); await frames()
	check(root.get_visible_rect().encloses(stage.buttons.exit.get_global_rect()),"last menu action fits at 720p")
	stage.navigation.set_exploring(true); await create_timer(.55).timeout
	check(not stage.navigation.panel.visible,"clear view of interactive room")
	stage.navigation.set_exploring(false,true); await create_timer(.45).timeout
	check(stage.buttons[stage.navigation.focus_key].has_focus(),"keyboard focus returns to navigation")
	root.size=Vector2i(1440,900); await frames()
	var loading=game.campaign_loading; loading.show(); loading.caption.text="正在准备值班室"; loading.progress.value=63
	await shot("04-loading"); loading.hide()
	if "--ui-campaign" in OS.get_cmdline_user_args(): await campaign()
	if "--ui-facility" in OS.get_cmdline_user_args(): await facility()
	print("REGISTRY INTERFACE: ",failures)
	var report=FileAccess.open(output.path_join("checks.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"failures":failures,"checks":checks},"  ")); report.close()
	if not failures.is_empty(): quit(1); return
	game.request_quit() # Exercise the same persistence and driver shutdown path as the menu.
func campaign():
	var c=game.campaign; c.model.save_path="user://qa-registry-story.json"
	c.campaign_inventory.layout_path="user://qa-registry-bag.cfg"
	await game.campaign_loading.begin(false)
	check(c.active and game.phase=="playing","story activated through the loading curtain")
	if not c.active: return
	game.set_physics_process(false); game.local_player.set_physics_process(false)
	var phone=c.handbook.phone
	await create_timer(.5).timeout
	# Dismiss optional enrollment exactly as the player can. Further phone
	# screens use an unlocked in-memory test profile, never a player's PIN.
	phone.lock.load_profile()
	c.close_panel(); await create_timer(.3).timeout; c.refresh_loaded_hud()
	check(c.objective_hud.is_visible_in_tree() and c.survival.health_bar.is_visible_in_tree() and not c.panel.visible,"day objective and vitals are visible in the field")
	await shot("05-field")
	c.handbook.open("inventory",false); await frames()
	check(c.panel.visible and c.handbook.phone.inventory_view.visible,"inventory grid opens")
	var occupied=phone.inventory_bag_slots.filter(func(b):return not b.item.is_empty() and b.is_visible_in_tree())
	if occupied.size()>1:
		await click(occupied[1],true)
		check(phone.selected_item==occupied[1].item and phone.inventory_detail.text.contains(c.campaign_inventory.item_title(occupied[1].item)),"item selection updates the detail panel")
	var viewport_rect=c.panel_body.get_parent().get_global_rect()
	check(viewport_rect.encloses(phone.inventory_count.get_global_rect()) and viewport_rect.encloses(phone.inventory_quick_slots[5].get_global_rect()),"capacity and all shortcuts fit beside the selected item without scrolling")
	await shot("06-inventory"); c.close_panel()
	phone.lock.configured=true; phone.lock.unlocked=true
	c.handbook.open("home",false); await create_timer(.65).timeout; await shot("07-phone-guide")
	var settings=c.panel_body.find_children("*","Button",true,false).filter(func(b):return b.text=="设置")
	if not settings.is_empty():
		await click(settings[0]); check(c.handbook.page=="settings","handset opens settings")
	else: check(false,"phone settings icon present")
	# After the onboarding steps, inspect the ordinary home screen and map.
	for step in c.five_day.phone_intro.STEPS: c.model.data.five_day.done[step]=true
	c.public=c.model.public_view()
	phone.open("home",false); await frames(); await shot("08-phone")
	var map=phone.c.panel_body.find_children("*","Button",true,false).filter(func(b):return b.text=="地图")[0]
	await click(map); check(c.handbook.page=="map","map is reachable from the home grid")
	await shot("09-map"); c.close_panel()
	c.open_panel("pause"); await frames()
	await click(c.panel_body.find_child("PauseSettings",true,false)); await frames()
	var back=c.panel_body.find_child("SettingsBack",true,false)
	check(is_instance_valid(back) and back.is_visible_in_tree(),"campaign pause uses the same settings")
	await click(back); await frames()
	check(not c.panel.visible,"resume returns control to the field")
	game.return_menu(); await frames(12)
	game.phase="result"; game.state={"result":"success","result_reason":"现场记录与交接档案均已核验。","shift_grade":"A","elapsed":745,"verified":8,"seed":217}
	game.hud.show_result(); await shot("10-closeout")
	var leave=game.hud.menu_controls.find_children("*","Button",true,false).filter(func(b):return b.text=="返回主菜单")[0]
	await click(leave); check(game.phase=="menu","closeout returns to the registry")


func facility():
	game.start_solo(); await frames()
	var hud=game.hud
	check(game.phase=="playing" and not game.campaign.active,"facility night shift is playable")
	hud.toggle_rules(); await shot("11-journal"); hud.toggle_rules()
	# The same native caption and answer controls that receive visitor lines.
	var box=game.reception.textbox
	box.show(); box.present("来访者","晚上好。我的名字应该在今天的值班簿上。","registry-proof",false)
	box.choices.set_options([{"id":"id","text":"请出示你的工作证。"},{"id":"record","text":"再核对一次登记记录。"}])
	box.choices.move_selection(1)
	check(box.choices.selected==1 and box.choices.buttons[1].button_pressed,"dialogue selection is visible and follows input")
	await shot("12-dialogue"); box.choices.set_options([]); box.hide()
	game.return_menu(); await frames(8)

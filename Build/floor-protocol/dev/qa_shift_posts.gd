extends SceneTree
## The menu is a real registry sheet with actual controls, not a screenshot.
const Sheet=preload("res://scripts/registry_sheet.gd")
var n=0
var failed=0
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
class Practice extends Node:
	var selected_difficulty=1
	var horror_fx=true
	var menu_stage={"drawer_inspecting":false,"pointer_mode":false}
	var hud=self
	var history=[]
	func button(parent: Control,r: Rect2,title: String,cb: Callable,_primary=false):
		var b=Button.new()
		b.position=r.position; b.size=r.size; b.text=title
		b.pressed.connect(cb)
		parent.add_child(b)
		return b
	func show_menu(): history.append("back")
	func start_solo(): history.append("night "+str(selected_difficulty))
	func start_metro_demo(): history.append("train")

func check(valid: bool,what: String):
	n+=1
	if valid: return
	print("FAIL ",what)
	failed+=1

func _initialize(): call_deferred("suite")

func settle():
	for i in 3: await process_frame

func point(node):
	var v=node.get_global_transform_with_canvas()*(node.size*.5)
	var move=InputEventMouseMotion.new()
	move.global_position=v; move.position=v; root.push_input(move,true)
	await settle()
	check(root.gui_get_hovered_control()==node,"hover "+str(node.name))
	return v

func click(node):
	var v=await point(node)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=v; event.global_position=v; event.pressed=down
		root.push_input(event,true)
		await settle()

func shot(label: String):
	if DisplayServer.get_name()=="headless" or folder.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),false,.96)==OK,"saved "+label)

func suite():
	var game=Practice.new(); root.add_child(game)
	var layer=Control.new(); root.add_child(layer)
	layer.scale=root.get_visible_rect().size/Vector2(1440,900)
	layer.size=Vector2(1440,900)
	var form=Sheet.new()
	layer.add_child(form); form.build(game,"modes")
	await create_timer(.37).timeout
	var back=form.get_node("Return")
	check(back.has_focus() and game.history.is_empty(),"neutral initial focus")
	var cards=[]
	for key in ["Solo","Metro","Difficulty0","Difficulty1","Difficulty2","Return"]:
		var b=form.get_node(key)
		for prev in cards: check(not b.get_rect().intersects(prev.get_rect()),"no overlapping actions "+key)
		cards.append(b)
		check(Rect2(Vector2.ZERO,form.size).encloses(b.get_rect()),"inside paper "+key)
		check(b==back or not b.accessibility_name.is_empty(),"spoken name "+key)
	check(cards[3].button_pressed,"formal assigned first")
	await point(cards[0])
	await shot("drawer")
	await create_timer(1.62).timeout
	check(cards[0].ink_density>.85 and cards[1].ink_density==0.,"second exposure only in the camera")
	await shot("watcher")
	for i in [0,2,1]:
		await click(cards[2+i])
		check(game.selected_difficulty==i and cards[2+i].button_pressed,"difficulty "+str(i))
		check(cards.slice(2,5).filter(func(b):return b.button_pressed).size()==1,"one stamp selected")
		if i==2:
			await click(cards[0])
			await point(cards[1]); await shot("train")
			check(cards[1].has_focus() and not cards[0].has_focus(),"after a click a moving pointer lifts only its own photo")
			cards[0].grab_focus()
			await settle()
			check(cards[0].has_focus() and not cards[1].has_focus(),"keyboard takes over under a stationary cursor")
			await click(cards[1])
	check(game.history==["night 2","train"],"one launch per ticket")
	await click(back)
	check(game.history.back()=="back","return")
	game.horror_fx=false
	form.queue_free()
	await settle()
	form=Sheet.new(); layer.add_child(form); form.build(game,"modes")
	await create_timer(.36).timeout
	var normal=form.get_node("Solo")
	await point(normal)
	check(normal.dissolve==null and normal.ink_density==0.,"a still print with horror effects off")
	layer.queue_free(); game.queue_free()
	await settle()
	print("SHIFT_POSTS %d checks %d failures"%[n,failed])
	quit(1 if failed else 0)

extends "./qa_till_ribbon.gd"
## This keeps the exchange, authority, witness and glass in the test.
## Shoot the real viewport at the same foot position, not a second camera.
# Preserve the actual engagement gate. The route pointer deliberately
# releases its session on every refresh in an unfocused script window.
# Only the OS cursor and focus are virtual in this test.
class LensPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus() -> bool: return true
	func refresh():
		if resume_pending and not blocked(): resume_pending=false

func lens_button(down: bool,which=MOUSE_BUTTON_MIDDLE):
	var button=InputEventMouseButton.new()
	button.button_index=which; button.pressed=down
	button.position=root.get_visible_rect().size*.5
	button.global_position=button.position
	game.set_process_input(true)
	Input.parse_input_event(button); Input.flush_buffered_events()
	game.set_process_input(false)
	print("LENS_INPUT down=",down," physical=",Input.is_mouse_button_pressed(which)," session=",game.pointer.engaged," held=",p.study.held," free=",p.free_look_presented," can=",p.study.allowed(p)," blocked=",game.pointer.blocked())

func capture_endpoint(tag: String="endpoint"):
	if tag=="before-sale":
		# The first click after releasing the cursor is for capture alone.
		game.pointer=LensPointer.new()
		game.pointer.game=game; game.pointer.focused=true
		lens_button(true,MOUSE_BUTTON_LEFT); await step(3)
		check(not p.study.held and game.pointer.engaged,"cursor re-engagement does not zoom")
		lens_button(false,MOUSE_BUTTON_LEFT); await step(2)
		lens_button(true); await step(18)
		check(p.study.held and p.camera.fov<46.,"a new press while free brings the world in")
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
		check(game.ui_block and not p.study.held and is_equal_approx(p.camera.fov,game.walking_fov),"pause returns the original lens")
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(7)
		check(not game.ui_block and not p.study.held and p.study.scale==1.,"no new focus while that button remains down")
		lens_button(false); await step(3)
		check(game.pointer.engaged and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"resume retains a prior gesture without locking the desktop")
	await super.capture_endpoint(tag)
	if tag!="evidence": return
	var full=p.camera.fov
	var place=p.camera.global_position
	var actor=c.five_day.actors.shop_customer
	var bag=actor.get_node("ShopEvidenceBag")
	var glass=c.targets.five_shop_window
	var sight=c.five_day.visitors.shop_sequence
	var can_touch=c.Reach.accessible(p,glass)
	var neutral=p.camera.global_basis
	var before=c.aim()
	var first=bag.sack.get_node("Cell0")
	var other=bag.sack.get_node("Cell1")
	var size_before=p.camera.unproject_position(first.global_position).distance_to(p.camera.unproject_position(other.global_position))
	var hint=c.five_day.hint("five_shop_window")
	print("READ_KEY ",hint," on screen ",c.prompt.text)
	if not c.public.five_day.done.has("bag"):
		check(hint.contains("鼠标中键") and hint.contains("袋子"),"context offers a mouse lens only at this point in the sale")
	lens_button(true)
	for i in 20: await step()
	var size_after=p.camera.unproject_position(first.global_position).distance_to(p.camera.unproject_position(other.global_position))
	print("LENS_STUDY ",full," -> ",p.camera.fov," scale=",p.study.scale," before=",size_before," after=",size_after," moved=",p.camera.global_position.distance_to(place))
	check(p.study.held and size_after>size_before*2.45 and size_after<size_before*3.1,"cells really project to distant, different screen locations")
	check(p.camera.global_position.distance_to(place)<.025 and p.camera.global_basis.is_equal_approx(neutral) and c.Reach.accessible(p,glass)==can_touch and c.aim()==before,"no change to viewpoint, aim or physical reach")
	check(sight.bag_lit(p) and not c.prompt.text.contains("按住看袋子"),"flashlight and bag stay visible without a command covering the evidence")
	check(c.detail_focus==1. and c.instrument.modulate.a<.01 and c.crosshair.modulate.a<.2 and c.handbook.stamina.is_visible_in_tree(),"only wayfinding and dot recede, vital signs remain")
	await super.capture_endpoint("two-cells")
	var yaw=p.yaw; var pitch=p.pitch
	p.screen_look(Vector2(26,0))
	check(absf(angle_difference(yaw,p.yaw)+26*game.sensitivity*p.study.scale)<.0001 and p.pitch==pitch,"mouse keeps screen displacement near the reticle")
	p.screen_look(Vector2(-26,0))
	lens_button(false); await step(18)
	check(absf(p.camera.fov-full)<.01 and p.study.scale==1. and not p.study.held,"release restores walking field of view and ordinary sensitivity")
	check(c.detail_focus==0. and c.instrument.modulate.a==1. and c.crosshair.modulate.a==1.,"unbroken HUD after release")
	await super.capture_endpoint("through-glass")

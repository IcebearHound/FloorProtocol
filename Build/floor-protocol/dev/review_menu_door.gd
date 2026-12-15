extends "res://dev/qa_registry_duty.gd"
## Capture with --write-movie <outside project>/office.avi --fixed-fps 30
## and the same isolated profile used for the interactive test.

# Replays ordinary mouse/keyboard events. The desktop cursor is not part of
# MovieWriter, so a small pointer records the viewport coordinates sent here.
class PointerDot extends Node2D:
	var down=false
	func _draw():
		draw_circle(Vector2.ZERO,6.5,Color("0e0e0dad"))
		draw_arc(Vector2.ZERO,6.5,0,TAU,32,Color("f9efdd"),1.35,true)
		draw_circle(Vector2.ZERO,2.75,Color("f28065") if down else Color("f5eedd"),true,-1.,true)
var dot=PointerDot.new()
var pos=Vector2(354,337)
func goto(at: Vector2,frames_total: int):
	var start=pos
	for i in frames_total:
		var f=smoothstep(0.,1.,float(i+1)/float(frames_total))
		pos=start.lerp(at,f)
		dot.position=pos
		move(pos)
		await process_frame
func hit():
	for pressed in [true,false]:
		dot.down=pressed; dot.queue_redraw()
		var ev=InputEventMouseButton.new()
		ev.position=pos; ev.global_position=pos; ev.button_index=MOUSE_BUTTON_LEFT; ev.pressed=pressed
		root.push_input(ev,true)
		await frames(2)
func goto_button(b: Control,steps: int):
	await goto(b.get_global_rect().get_center(),steps)
	await goto(b.get_global_rect().get_center(),4)
func note(state: String):
	print("MOVIE ",Engine.get_frames_drawn()," ",state," hover ",stage.hover," page ",stage.page," events ",stage.props.interactions)
func run():
	await open_office()
	stage.door.struck.connect(func(_uv,reply,_extra): note("reply" if reply else "tap"))
	var canvas=CanvasLayer.new(); canvas.layer=19; root.add_child(canvas)
	canvas.add_child(dot)
	dot.position=pos; dot.hide()
	await frames(32)
	note("ready")
	dot.show()
	await goto(Vector2(204,353),10)
	await goto(Vector2(225,477),15)
	await frames(10)
	await goto(Vector2(635,426),19)
	await goto(leaf(Vector2(.42,.46)),16)
	await frames(18)
	note("door")
	await hit()
	await goto(leaf(Vector2(.46,.42)),5)
	await hit()
	await goto(leaf(Vector2(.5,.44)),10)
	await hit()
	await goto(leaf(Vector2(.59,.55)),21)
	await frames(73)
	check(stage.door.response and beats.size()==7,"three taps, four replies")
	note("visitor")
	await goto_button(stage.buttons.lamp,28)
	await frames(12)
	await hit(); await frames(39)
	check(not stage.props.lamp_on,"desk lamp off")
	await hit(); await frames(26)
	await goto_button(stage.atmosphere.actions[0],24)
	await hit()
	await frames(28)
	note("room")
	await goto_button(stage.buttons.keys,36)
	await frames(12); await hit()
	await frames(44)
	await goto_button(stage.buttons.cabinet,38)
	await frames(13)
	var cabinet=stage.buttons.cabinet
	await goto(cabinet.get_global_transform()*cabinet.detail.get_center(),13)
	await frames(9); await hit()
	await frames(34)
	note("drawer")
	await goto(stage.camera.unproject_position(stage.props.center("identity")),18)
	await frames(29)
	check(stage.drawer_inspecting and stage.hover=="identity","personnel file")
	await goto(stage.camera.unproject_position(stage.props.center("modes")),20)
	await frames(25)
	await key(KEY_ESCAPE)
	await frames(32)
	await key(KEY_ESCAPE)
	dot.hide(); move(Vector2(-1,-1))
	await frames(44)
	note("end")
	check(not stage.navigation.exploring and stage.buttons.new.is_visible_in_tree(),"back to the start page")
	canvas.queue_free()
	if not failures.is_empty(): quit(1); return
	game.request_quit()

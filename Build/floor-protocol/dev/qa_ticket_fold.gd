extends SceneTree
## Exercise the actual ticket input filter and 1440x900 HUD without the
## world. A host does not have to tell the client which seat is genuine.
const Car=preload("res://scripts/subway.gd")
const Pad=preload("res://scripts/field_pad.gd")
const Cap=preload("res://scripts/pad_caps.gd")
const Foil=preload("res://scripts/campaign/ticket_foil.gd")
class Passenger extends Node:
	var peer_id=73
	var captured=false
	var monitor=false
	var death_until=0.
class Paper extends "res://scripts/hud.gd":
	func toggle_rules(): rules_visible=not rules_visible
var h=Paper.new()
var p=Passenger.new()
var car=Car.new()
var driver=Pad.new()
var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var state={"elapsed":3.,"remaining":148.,"campaign_mode":true}
var m={"verified":{},"inspected":{},"cycle":2,"escort":-1,"stage":"docked","issued":0,
	"reference":[8,27,41,49,71,91],"actors":[],"facts":{"destination":"回收站","red_lights":false,"window_shadow":false}}
var heard=0
var checks=0
var failures=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok: failures+=1; push_error(label)

var presses=0
func effect(cue: String,db: float):
	check(cue=="foil_press" and db<0,"press onto paper")
	presses+=1
	heard+=1

func ui(_cue: String):
	heard+=1

func action(name_: String):
	var e=InputEventAction.new(); e.action=name_; e.pressed=true
	check(car.ticket_input(e),"ticket captures "+name_)

func key(code: int,pressed=true):
	var e=InputEventKey.new()
	e.physical_keycode=code; e.keycode=code; e.pressed=pressed
	check(car.ticket_input(e),"keyboard "+str(code))

func click(at: Vector2,index=MOUSE_BUTTON_LEFT,down=true):
	var e=InputEventMouseButton.new(); e.button_index=index
	e.position=h.canvas.get_global_transform_with_canvas()*at; e.pressed=down
	check(car.ticket_input(e),"mouse on scaled slip "+str(at))

func shot(tag: String):
	if DisplayServer.get_name()=="headless" or out.is_empty(): return
	h.canvas.queue_redraw()
	await process_frame; await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(out.path_join(tag+".webp"),true,.93)==OK,tag)

func run():
	for name_ in ["rules","pause","fullscreen"]:
		if not InputMap.has_action(name_): InputMap.add_action(name_)
	state.metro=m
	car.game={"state":state,"hud":h,"phase":"playing","ui_block":false,"local_player":p,"sound":self,"campaign":null}
	driver.game=car.game; driver.mode="desk"
	h.canvas=Paper.Frame.new(); root.add_child(h.canvas)
	h.canvas.size=Vector2(1440,900)
	h.canvas.scale=root.get_visible_rect().size/h.canvas.size
	h.canvas.draw.connect(func():
		h.rect(Rect2(0,0,1440,900),Color("353941"))
		Car.Slip.boarding(h,car,m))
	h.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	var foil=car.foil
	for i in 2: m.actors.append({"id":i,"sample":[]})
	action("rules")
	check(h.rules_visible and foil.focus==-1 and not Car.Pass.mismatch(m),"unpunched pass has no answer")
	key(KEY_E); key(KEY_E,false)
	check(not foil.held and not heard,"cannot overlay before registering and measuring")
	await shot("fresh")
	m.verified.p73=true
	m.inspected.metro_destination=true
	m.actors[1].sample=m.reference.duplicate()
	var original=m.duplicate(true)
	key(KEY_E); state.elapsed+=.05
	var half=foil.y(state.elapsed)
	check(foil.held==KEY_E and foil.focus==1 and half>Foil.REFERENCE and half<Foil.row(1,2),"late team sample aligns without reopening")
	key(KEY_E)
	check(presses==1,"one contact, not a voice for each repeated press")
	key(KEY_E,false)
	check(is_equal_approx(half,foil.y(state.elapsed)),"reversing mid-travel stays continuous")
	state.elapsed+=.2
	check(foil.y(state.elapsed)==Foil.REFERENCE and m==original,"no writes to observations")
	check(Car.Pass.mismatch(m),"only inspected mismatch is visible")
	await shot("mismatch")
	m.actors[0].sample=[14,36,58,80]
	m.facts.destination="南出口"
	for fact in Car.FACTS: m.inspected[fact]=true
	key(KEY_1)
	await shot("punch")
	key(KEY_E)
	state.elapsed+=.2
	check(foil.focus==0 and foil.held==KEY_E and foil.y(state.elapsed)==Foil.row(0,2),"scan first independent pulse")
	await shot("different")
	key(KEY_RIGHT); state.elapsed+=.2
	check(foil.focus==1 and foil.y(state.elapsed)==Foil.row(1,2),"step while comparing")
	await shot("echo")
	key(KEY_Q); key(KEY_Q,false)
	check(m.escort==-1 and not m.issued,"Q cannot transfer through an open board")
	car.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not foil.held,"lost focus releases reference")
	key(KEY_E,false)
	for i in [2,3]: m.actors.append({"id":i,"sample":[] if i==2 else [14,36,58,80]})
	m.escort=1
	state.remaining=41.
	original=m.duplicate(true)
	click(Vector2(1063,Foil.row(3,4)))
	state.elapsed+=.2
	check(foil.held and foil.focus==3 and foil.y(state.elapsed)==Foil.row(3,4),"fourth of four")
	var drag=InputEventMouseMotion.new()
	drag.position=h.canvas.get_global_transform_with_canvas()*Vector2(952,Foil.row(1,4))
	car.ticket_input(drag)
	check(foil.focus==1 and foil.held==-1,"drag the strip")
	click(Vector2(42,60),MOUSE_BUTTON_LEFT,false)
	click(Vector2(930,310),MOUSE_BUTTON_WHEEL_DOWN)
	check(foil.focus==3 and not foil.held,"wheel skips blank rows and mouse-up works outside")
	click(Foil.PREVIOUS.get_center())
	check(foil.focus==1 and not foil.held,"previous control")
	click(Foil.COMPARE.get_center())
	key(KEY_E); key(KEY_E,false)
	check(foil.held==-1,"overlapping releases respect the original press")
	click(Vector2(179,328),MOUSE_BUTTON_LEFT,false)
	Cap.active=true; Cap.cursor=true
	check(driver.binding(JOY_BUTTON_LEFT_SHOULDER)==KEY_LEFT and driver.binding(JOY_BUTTON_RIGHT_SHOULDER)==KEY_RIGHT,"bumpers step through samples")
	check(driver.binding(Pad.RT)==KEY_E and driver.binding(JOY_BUTTON_A)==Pad.CLICK and driver.binding(JOY_BUTTON_B)==KEY_ESCAPE,"trigger compares; A still clicks and B goes back")
	key(driver.binding(JOY_BUTTON_RIGHT_SHOULDER))
	key(driver.binding(Pad.RT)); state.elapsed+=.3
	check(foil.focus==3 and foil.y(state.elapsed)==Foil.row(3,4),"controller comparison")
	await shot("four")
	key(KEY_E,false)
	check(original==m and car.truth.is_empty() and heard>0,"no authority state used or sent")
	Cap.active=false; Cap.cursor=false
	click(Foil.CLOSE.get_center())
	check(not h.rules_visible,"close by clicking the actual cap")
	action("rules"); action("pause")
	check(not h.rules_visible and not foil.held,"pause closes a fresh ticket")
	m.erase("escort")
	check(driver.binding(Pad.RT)==Pad.CLICK,"unrelated desk keeps native mouse binding")
	h.recorder.free(); h.tasks.free(); h.achievements.free()
	h.canvas.free(); car.free(); driver.free(); h.free(); p.free()
	print("TICKET_FOLD ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

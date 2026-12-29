extends SceneTree
## No level, video, hardware or injected gameplay events. Flip the same
## visual state used by the driver with active prompts already mounted.
const Pad=preload("res://scripts/pad_caps.gd")
const Cue=preload("res://scripts/pursuit_cue.gd")
const Pickup=preload("res://scripts/campaign/pickup_grip.gd")
const Tuner=preload("res://scripts/campaign/broadcast_tuner.gd")
const Evidence=preload("res://scripts/campaign/safe07_evidence_focus.gd")
const Pass=preload("res://scripts/boarding_pass.gd")
const Ticket=preload("res://scripts/campaign/pulse_ticket.gd")
const Dials=preload("res://scripts/facility_readout.gd")
const Film=preload("res://scripts/film_viewer.gd")
const Remote=preload("res://scripts/campaign/pad_remote.gd")
const Echo=preload("res://scripts/campaign/echo_strip.gd")

class Counter extends RefCounted:
	var rows=[{"id":"alarm"}]
	var accepted=0
	var selected=-1
	func select(n): selected=n
	func accept(): accepted+=1

class Run extends Node:
	var peer_id=1
	var position=Vector3.ZERO
	var yaw=0.
	var hidden=false
	var downed=false
	var captured=false
	var monitor=false
	var ui_block=false
	var crouching=false
	var inventory={"bag_open":false}
	var hud={"rules_visible":false,"modal":""}
	var state={"elapsed":1.,"monsters":[]}
	var director=self
	var monsters=self
	var campaign=self
	var survival=self
	var sidestep=self
	var open_sides=[-1,1]
	func second_bell_active(_s): return false
	func visible_to(_m,_p): return true
	func can_counter(_p,_m): return true
	func choices(_p,_m): return open_sides
	func windup(_m): return 1.
	func effective_flashlight(): return true

var checks=0
var failed=0
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",title)

func span(text: String,px: int) -> float:
	return Pad.Ink.BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func chase():
	var p=Run.new()
	var m={"pos":Vector3(0,0,-3),"heading":Vector3.BACK,"target":1,"kind":"brute","mode":"windup","until":1.5}
	p.state.monsters=[m]
	var mark=Cue.mark(p,p)
	check(mark.options==[-1,1] and mark.text=="侧闪" and Pad.label("A")=="LS←" and Pad.label("D")=="LS→","both legal stick directions")
	p.open_sides=[1]
	check(Cue.mark(p,p).options==[1],"wall still removes blocked direction")
	m.kind="listener"
	check(Cue.mark(p,p).text=="推开" and mark.fill==.5,"counter keeps original timing and action")
	m.mode="run"
	for kind in ["listener","watcher"]:
		m.kind=kind
		var source=Cue.KEYS[Cue.mark(p,p).text][0]
		check(source==("Ctrl" if kind=="listener" else "F") and Pad.label(source)==("B" if kind=="listener" else "Y"),"raw threat key "+kind)
	check(Pad.label(Cue.KEYS["C   抽回"][0])=="十字←","pivot")
	check(span("横推侧闪",21)<=94 and span("按下推开",19)<=120,"warning clearance")
	p.free()

func run():
	var surface=Control.new(); root.add_child(surface)
	var box=Pickup.new(); surface.add_child(box)
	box.offer({"key":"parcel","count":1},"包裹",null,0); box.show()
	var keys=box.counter_keys(); surface.add_child(keys)
	check(box.join_offer("[ E ] 抱起包裹") and keys.accessibility_name=="E 或 T  抱起包裹","original docked pickup")
	var tv=Tuner.new()
	tv.captions=RichTextLabel.new(); tv.add_child(tv.captions)
	Pad.watch(tv.waiting_caption)
	tv.waiting_caption()
	check(tv.captions.text.begins_with("按 F "),"waiting for first bulletin")
	check(Pass.ticket_button(false).is_empty() and Ticket.Pass==Pass,"the pulse ticket retains keyboard input")
	check(Dials.panel_hint(0)=="按顺序接通" and Dials.panel_hint(0,true).begins_with("1 / 2 / 3"),"keyboard dial legends")
	Pad.active=true
	check(keys.accessibility_name=="RT 或 View·T  抱起包裹" and box.join_offer("[ E ] 抱起包裹") and not box.requested,"cached pickup switches without input")
	check(Pass.ticket_button(false)=="十字↑" and Ticket.Pass.ticket_button(false)=="十字↑","the pulse ticket opens from the field")
	chase()
	var remote=Remote.new(); remote.open("field",false,false)
	var rescue=Echo.new(); surface.add_child(rescue)
	remote.select_by(Vector2i.LEFT)
	check(remote.current()==KEY_H and Pad.label("H")=="View·H" and Pad.label("E")=="RT","auxiliary loan and direct response keys")
	check(rescue.offer_text().contains("按住 A") and rescue.offer_text().contains("20 生命") and span(rescue.offer_text(),18)<=264,"both rescue choices fit and retain the life cost")
	remote.choice=8
	check(remote.current()==KEY_J and remote.name_at(8)=="重议" and remote.extras(0)=="背包","J reopens the platform vote; pack is never a battery hotkey")
	remote.open("field",false,true,false,false,true)
	remote.choice=8
	check(remote.current()==KEY_J and remote.name_at(8)=="值夜簿","spare remote labels the field journal outside a rescue")
	remote.flip(1)
	for n in 3:
		check(remote.current()==KEY_1+n,"View > RB digit "+str(n+1))
		remote.select_by(Vector2i.RIGHT)
	remote.close(); remote.free()
	check(Dials.panel_hint(0).contains("View → RB") and Dials.panel_hint(0,true,true)=="RT  确认配平" and Dials.panel_hint(.3,true)=="接点冷却","only actionable digits and submit")
	var seq=span(Dials.panel_hint(0),16)
	var dials=span(Dials.panel_hint(0,true),16)
	var wind=span(Film.WIND_HINT,18)
	print("WAY widths sequence=",seq,"/304 balance=",dials,"/304 film=",wind,"/342")
	check(maxf(seq,dials)<=288. and wind<=330.,"smallest console print, with inset")
	Pad.cursor=true
	check(tv.captions.text.begins_with("按 Y ") and span(tv.captions.text,23)<718.,"cached broadcast prompt uses Y")
	check(Pass.ticket_button(true)=="B","full ticket closes with controller back")
	var eye=Evidence.new(); surface.add_child(eye)
	for k in ["E","1","2","Esc"]:
		check(Pad.label(eye.badge_key(k))==("B" if k=="Esc" else "A"),"pointer click / back "+k)
	var picker=Counter.new()
	eye.station="alarm"; eye.picker=picker; eye.objects=[null]
	eye.hitboxes=[{"id":0,"label":Rect2(34,34,200,48),"surface":Rect2(45,45,80,30)}]
	var click=InputEventMouseButton.new(); click.position=Vector2(50,54); click.pressed=true; click.button_index=MOUSE_BUTTON_LEFT
	check(eye.input(click) and picker.accepted==1 and picker.selected==0,"pointer preserves alarm selection")
	tv.segment=2; tv.captions.text="播报中"
	Pad.active=false; Pad.cursor=false
	check(rescue.offer_text()=="按住 · 分出 20 生命","rescue keyboard wording")
	check(tv.captions.text=="播报中" and eye.badge_key("1")=="1" and keys.accessibility_name=="E 或 T  抱起包裹","live captions untouched and keyboard restored")
	tv.free(); surface.free()
	check(Pad.changes.changed.get_connections().is_empty(),"no stale device listeners")
	print("PAD_WAY ",checks," checks ",failed," failures")
	quit(0 if failed==0 else 1)

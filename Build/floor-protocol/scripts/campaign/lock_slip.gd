extends Label3D
## The first-person glass alone carries private notices. It borrows the
## locked clock's visibility and the route dial's already solved next leg.
## No second path query, ticking viewport or extra evidence in the save.
const Call=preload("res://scripts/campaign/handset_call.gd")
const Face=preload("res://scripts/registry_skin.gd")
enum { UNLIT, LEG, INCOMING, RECEIPT, SMS }
var ink:ShaderMaterial
var clock:Label3D
var current=UNLIT
var turn=0.
var last_revision=-1
var count=0
var region=""

func mount(body:Node3D):
	name="LockSlip"
	clock=body.get_node("StandbyClock")
	ink=body.get_node("HandsetOLED").material_override
	position=Vector3(.475,1.028,.268)
	font=Face.BODY
	font_size=112
	pixel_size=.0058
	outline_size=0
	modulate=Color("fff7eb")
	double_sided=false
	hide()
	body.add_child(self)

func write(mark:int,words:String="",theta:float=0.):
	if current!=mark or absf(theta-turn)>.014:
		turn=theta
		current=mark
		ink.set_shader_parameter("slip",Vector2(mark,theta))
		if mark==INCOMING: ink.set_shader_parameter("receiver_mark",Call.receiver_mark())
	if mark==UNLIT:
		if not text.is_empty(): text=""
		hide()
		return
	var numbers=mark in [LEG,RECEIPT]
	var face=Face.INDEX if numbers else Face.BODY
	if font!=face:
		font=face
		pixel_size=.0074 if numbers else .0058
	if text!=words: text=words
	show()

func unread(services) -> int:
	if last_revision!=services.revision:
		last_revision=services.revision
		count=0
		for item in services.notifications.entries:
			if not item.read and str(item.key).begins_with("npc-sms:"): count+=1
	return count

func offer(c):
	if not clock.visible or not c.active or c.failure or not is_instance_valid(c.instrument):
		last_revision=-1
		write(UNLIT)
		return
	var d=c.public
	var f=d.get("five_day",{})
	var event=f.get("event","")
	if region!=event:
		region=event
		last_revision=-1
	var call=f.get("world",{}).get("community_call",{}) if event=="D1-04" else {}
	var phase=call.get("phase","idle")
	var incoming=c.services.notifications.waiting
	if event in ["D1-04","D2-04"] and not incoming.is_empty() and phase=="idle" and incoming.get_slice("/",0)==event and not f.done.has(incoming.get_slice("/",1)):
		write(INCOMING,Call.CONTACTS[incoming][0])
		return
	# A report number exists before the stranger speaks. The lock screen
	# may repeat it only after the last line, while a callback is due.
	if phase=="await_callback" and not str(call.get("incident","")).is_empty():
		write(RECEIPT,str(call.incident).right(4))
		return
	var dial=c.instrument
	if dial.mode=="walk" and (c.game.auto_watch or dial.pin or not c.handbook.tracked_place.is_empty()):
		write(LEG,str(dial.meters)+" m",dial.heading)
		return
	if unread(c.services)>0 and not c.phone_power.preference("quiet"):
		write(SMS,("%d条短信"%count) if count<10 else "多条短信")
		return
	write(UNLIT)

extends "res://scripts/campaign/platform_face.gd"
## Keep the desk in frame. Only the physical speaker, the party tally and
## keys that work on this circuit are lit; no transcript or checkbox list.
var offer
var fare
var invite
var redial
var register
var confirm
var phase=""
var total=0
var counted=0
var reply=""
var number_ok=false
var seconds=0.
var answered=false

func open(owner,source: String):
	optics(owner,source,true)
	camera.fov=47.
	invite=action(KEY_E,"算他一个",send.bind("invite"))
	redial=action(KEY_R,"挂断，回拨社区",send.bind("dial"),"",MINT)
	if reader.e.Call.Fare.kept(c.public):
		fare=preload("res://scripts/campaign/handset_fare.gd").new()
		add_child(fare)
		fare.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		fare.anchor_right=.45
		fare.offer.connect(send.bind("return"))
		offer=action(KEY_Q,"递返程票",send.bind("return"),"把 004 号返程票递给黄线外那个人。",PAPER)
	register=action(KEY_Q,"补登记",send.bind("register"))
	confirm=action(KEY_E,"确认人数",verify,"",MINT)
	show_copy()
	refresh()

func send(value: String):
	c.game.sound.effect("switch",-16,.82)
	c.request("five_evac_line",value,"station_phone")
	# A host's input and a second key event can share a render frame.
	# Apply the committed phase before accepting any further button presses.
	if c.game.authority and is_visible_in_tree() and not is_queued_for_deletion(): refresh()

func verify():
	var task=reader.e.w.interaction.primary(station)
	if task.get("id","")=="answer": submit(task)

func _process(delta: float):
	if not is_instance_valid(reader) or not is_visible_in_tree() or c.paused: return
	clock+=delta
	refresh()

func refresh():
	var f=c.public.five_day
	var s=f.world.evacuation
	var call=reader.e.Call
	var now=float(c.public.total_time)
	var next=call.phase(f,now)
	if next.is_empty():
		c.close_panel()
		return
	var cb=s.sources.callback
	var members=s.get("live",{}).values()
	total=members.size()
	counted=members.filter(func(token): return cb.registry.get(token,false)).size()
	number_ok=cb.answer==s.sources.radio.answer and cb.answer==f.codes.answer
	reply=cb.answer
	seconds=call.elapsed(f,now)
	if next!=phase:
		if next=="accepted" and phase=="incoming": answered=true
		phase=next; clock=0.
		reader.listen(phase)
	if answered and phase=="accepted" and clock>1.36:
		answered=false
		c.game.sound.effect("door",-20,.75)
	if is_instance_valid(excerpt): excerpt.visible=phase=="reply"
	invite.visible=phase=="incoming"
	redial.visible=phase in ["incoming","accepted","returned"]
	if is_instance_valid(offer):
		offer.visible=phase=="incoming"
		fare.track(phase,clock)
		c.field_panel.keys[KEY_Q]=offer if offer.visible else register
	register.visible=phase=="reply" and not cb.registry.get(reader.e.identity(c.public,c.game.local_player.peer_id),false)
	confirm.visible=phase=="reply" and not f.done.has("answer") and number_ok and counted==total and total>0
	if invite.visible: c.field_panel.keys[KEY_E]=invite
	else: c.field_panel.keys[KEY_E]=confirm
	queue_redraw()

func screw(x: float,y: float):
	var v=Vector2(x,y)
	draw_circle(v,6,Color("101515"),true,-1,true)
	draw_circle(v+Vector2(0,-1),4,Color("777368"),true,-1,true)
	draw_line(v+Vector2(-2,1),v+Vector2(2,-3),PEN,1.7,true)

func tally(x: float,y: float,n: int,col: Color,wide: float,extra: bool):
	word(x,y+10,"%02d"%n,36,col,-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)
	var step=minf(19.,(wide-46.)/maxi(n,1))
	for i in n:
		var pt=Vector2(x+48+i*step,y-5)
		var ink=AMBER if extra and i==n-1 else Color("bdc7bc")
		var r=minf(4.,step*.29)
		draw_circle(pt+Vector2(0,-7),r,ink,true,-1,true)
		draw_line(pt,pt+Vector2(0,12),ink,2.5*r)
		if extra and i==n-1: draw_arc(pt,14,0.,TAU,26,Color(AMBER,.7),1.,true)

func _draw():
	if phase.is_empty(): return
	var left=ceilf(size.x*.45)
	var w=size.x-left
	draw_set_transform(Vector2(left,0))
	var live=phase=="reply"
	var dial=phase=="redial"
	var amber=phase in ["incoming","accepted"]
	var outer=amber or phase=="returned"
	var col=AMBER if amber or live and (not number_ok or counted!=total) else MINT
	rule(0,0,w,Color("2a312f"),408)
	rule(0,0,3,Color("111617"),408)
	rule(4,1,w-6,Color("6e7466"),2)
	for x in [17,w-17]:
		for y in [16,392]: screw(x,y)
	for i in 13:
		rule(w-167+i*10,26,5,Color("111918"),17)
		rule(w-167+i*10,43,5,Color("545a51"))
	word(35,42,"站台分机",18,PAPER)
	word(130,42,"07",21,PAPER,-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)
	rule(24,62,w-48,Color("555b50"),288)
	rule(24,59,w-48,Color("111515"),289)
	rule(29,64,w-58,Color("0d1c1b"),279)
	for i in 69: rule(29,66+i*4,w-58,Color("6687780b"))
	var x0=47.
	var width=w-94.
	draw_circle(Vector2(x0+6,97),5,col,true,-1,true)
	word(x0+22,104,"来电  /  号码不详" if outer else "回拨  /  社区值守",19,col)
	var n=clampi(int((width-191.)/5),4,38)
	for i in n:
		var v=sin(1.94*i+clock*8.)*sin(.37*i-clock*6.)
		var h=2.+9.*absf(v) if reader.line.playing else 2.
		rule(w-46-i*5,97-h,2.,Color(col,.86),h*2.)
	rule(x0,126,width,Color(col,.24))
	var msg=""
	var note=""
	match phase:
		"incoming": msg="你数漏了。"; note="黄线外那个，也算上吧？"
		"accepted": msg="好。我上车了。"; note="列车还没开门。"
		"returned":
			msg="咔嚓。".repeat(int(clock>=.203)+int(clock>=.619)+int(clock>=1.223))
			note="剪票钳的声音。" if clock<1.47 else "这回我没把他算进去。"
		"redial": msg="正在回拨"; note="通讯录 · 社区值守台"
		"reply":
			msg=reply
			note="随行人数已核实" if c.public.five_day.done.has("answer") else "请核对随行人数。"
			if not number_ok: note="与清晨的口令不符"
			elif counted<total: note="还缺你的登记。" if register.visible else "请未登记的队员来接电话。"
	var px=clampi(int(width/maxi(msg.length(),1)),21,31)
	word(x0,177,msg,px,Ink.INK,width)
	word(x0,218,note,20,col,width)
	rule(x0,242,width,Color(col,.24))
	if dial:
		meter(x0,280,width,clampf(seconds/reader.e.Call.DIAL_SECONDS,0.,1.),col)
	else:
		var split=width*.5
		word(x0,274,"本队",17,Ink.MUTED)
		tally(x0,309,total,Ink.INK,split,false)
		word(x0+split,274,"已登记" if live else "乘客" if phase=="returned" else "对方报数",17,col)
		tally(x0+split,309,counted if live else total+int(amber),col,split,amber)
	for i in 2:
		var x=x0+width*.5*i
		var hot=outer if i==0 else not outer
		var glow=AMBER if i==0 else MINT
		rule(x,370,21,glow if hot else Color("121c19"),10)
		word(x+32,382,"外线" if i==0 else "通讯录",17,PAPER if hot else Color("8a928b"))

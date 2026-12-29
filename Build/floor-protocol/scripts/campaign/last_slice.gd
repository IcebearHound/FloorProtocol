extends "res://scripts/campaign/guest_stage.gd"
## One place too many on the till roll. The cups, held slices, cancellation,
## stamina and seven-second dinner remain owned by the real table.
const Booth=preload("res://scripts/campaign/booth_toast.gd")
const Trays=[0,1,4,5]
var jaws={}
var ticket
var count_label
var cue=-1
var played=false
var rows=0

static func active(f) -> bool:
	var s=f.world.get("pizza",{})
	return not s.get("packed",false) and (s.get("active",false) or s.get("eaten",false))

func tick(w,_dt: float):
	var f=w.c.model.data.five_day
	var s=f.world.pizza
	if shared.is_empty():
		shared={"places":[],"count":clampi(int(s.get("covers",w.c.game.players.size())),1,8),"bill":-1.,"answer":false}
	if s.active:
		if s.seats.size()!=shared.count or shared.places.is_empty():
			shared.count=s.seats.size()
			s["covers"]=shared.count
			shared.places=[]
			for i in Trays.size():
				if Booth.occupied(s,Trays[i]) or Booth.occupied(s,Trays[i]+2):
					shared.places.append(i)
		if not shared.answer:
			for seat in s.seats.values():
				if Booth.age(s,int(seat))>1.06:
					shared.answer=true
					break
	elif s.eaten and shared.bill<0.:
		shared.bill=f.event_seconds
		if shared.places.is_empty(): shared.places=[0]
		if shared.answer:
			var head="驿站那联单子，原来还有下半张。" if w.c.model.has_fact("five_box_guest") else "结账单自己从桌上长了出来。"
			var n=int(shared.count)
			remember(w,"hungry_table","最后一炉 · 加座",head+"我们有 %d 个人，收据上写了 %d 位。最底下印着「随行壹人，不另收费」。"%[n,n+1])

func jaw(side: float):
	var b=Meshwork.new()
	var berry=Color("64182a")
	var muscle=Color("a63c38")
	var path=PackedVector3Array()
	var groove=PackedVector3Array()
	for j in range(-12,13):
		var k=j/12.
		var z=side*(.005-.031*k*k)
		var y=.011+.008*cos(k*PI*.5)
		path.append(Vector3(k*.112,y,z))
		groove.append(Vector3(k*.122,y-.005,z+.011*side))
	b.sweep(groove,.015,berry,b.GLAZE,13)
	b.sweep(path,.014,muscle,b.GLAZE,15)
	for j in range(-6,7):
		var a=j/6.3
		var length=.029+.008*cos(j*4.77+side)
		var tooth=Vector3(a*.108,.018,side*(.002-.031*a*a))
		var rot=Basis(Vector3.UP,.29*a*side)*Basis(Vector3.RIGHT,-side*(1.13+.127*sin(j*37.)))
		b.turn(tooth,[Vector2(.005,-.007),Vector2(.008,.002),Vector2(.008,length*.53),Vector2(.006,length*.88),Vector2(.003,length),Vector2(0,length)],Color("e1cc98") if j%3==0 else Color("fff0c1"),b.GLAZE,9,rot)
		b.turn(tooth,[Vector2(.009,-.001),Vector2(.009,.005),Vector2(.006,.01)],Color("ae6544"),b.PAINT,8,rot)
	return b

func setting():
	var root=branch(self,Vector3.ZERO)
	var gums=[]
	for side in [-1,1]: gums.append(prop(jaw(side),root,"Jaw"))
	var b=Meshwork.new()
	b.turn(Vector3.ZERO,[Vector2(0,-.002),Vector2(.128,-.001),Vector2(.126,.007),Vector2(.103,.013),Vector2(0,.013)],Color("1d080d"),b.PAINT,38)
	var throat=prop(b,root,"Gullet")
	var film=Meshwork.new()
	for i in 11:
		var x=sin(i*4.3)*.078
		film.sweep([Vector3(x,.023,-.056),Vector3(x+.003,.017,.009),Vector3(x-.004,.022,.056)],.00078 if i%3 else .00129,Color("e49265"),b.GLAZE,4)
	return {"root":root,"gums":gums,"throat":throat,"film":prop(film,root,"Threads")}

func mount(_w):
	ticket=branch(self,Vector3.ZERO)
	var b=Meshwork.new()
	var sepia=Color("702720")
	b.box(Vector3(0,.097,0),Vector3(.148,.194,.002),Color("f6e3b7"))
	for y in [.066,.099,.147,.181]:
		b.box(Vector3(0,y,.0011),Vector3(.131,.001,.0005),sepia)
	for i in 30: b.box(Vector3(i*.0043-.062,.033,.0012),Vector3(.001+.002*abs(sin(i*39.)),.022,.0005),sepia)
	prop(b,ticket,"Roll")
	var kit=Fit.new()
	kit.print_on(ticket,Vector3(0,.164,.0015),"槐荫  ·  外带",.017,sepia)
	count_label=kit.print_on(ticket,Vector3(0,.123,.0016),"",.029,b.INK)
	kit.print_on(ticket,Vector3(0,.082,.0016),"随行壹人  0.00",.017,sepia)
	kit.free()
	ticket.hide()

func sample(w,state: Dictionary,_dt: float):
	var s=w.c.public.five_day.world.pizza
	var diner=w.pizza
	if diner.food.is_empty():
		hide()
		return
	var t=float(s.elapsed)
	var table=state.places
	if table.is_empty(): return
	var printed=s.eaten and state.bill>=0.
	for i in table:
		if not jaws.has(i): jaws[i]=setting()
		var maw=jaws[i]
		var tray=diner.food[i]
		maw.root.global_position=tray.global_position+Vector3.UP*(.008 if not printed else -.014)
		var reveal=1.-smoothstep(.1,1.18,time-state.bill) if printed else smoothstep(.85,2.09,t)
		maw.root.visible=reveal>.02
		if not maw.root.visible: continue
		maw.root.scale=Vector3(1.32,1.5,1.29)*maxf(.01,reveal)
		var beat=.5+.5*sin(t*5.4+i*.84+.44*sin(t*4.1))
		var gap=clampf(.025+.055*beat+.024*(1.-smoothstep(.0,.54,absf(4.6-t))),.014,.079)
		maw.gums[0].position.z=-gap
		maw.gums[1].position.z=gap
		for k in 2:
			maw.gums[k].position.y=.011+.009*beat
			maw.gums[k].rotation.x=(1 if k==0 else -1)*(-.21-.37*beat)
		maw.throat.scale.z=(gap+.018)*7.
		maw.film.scale.z=gap*17.64
		maw.root.rotation.y=sin(t*2.+i)*.069
		maw.root.rotation.x=.09*cos(t*5.4+i)
	if not printed:
		var bite=floori(t*1.1)
		if t>1.62 and bite!=cue and bite%2==0:
			cue=bite
			w.c.game.sound.spatial("other_crust",diner.food[table[0]].global_position,-21)
		return
	var age=time-state.bill
	var root=diner.food[table[0]]
	ticket.visible=age>.19
	if not ticket.visible: return
	if rows!=state.count:
		rows=state.count
		count_label.text="共  %d  位"%(rows+1)
	if not played:
		if age<1.: w.c.game.sound.spatial("other_bill",root.global_position,-18)
		played=true
	ticket.global_position=root.global_position-Vector3.UP*.014
	var to_player=w.c.game.local_player.camera.global_position-root.global_position
	ticket.rotation=Vector3(-.37+.047*sin(age*2.),atan2(to_player.x,to_player.z),.024)
	ticket.scale=Vector3(1.93,2.04*maxf(.005,smoothstep(.19,.96,age)),1.)

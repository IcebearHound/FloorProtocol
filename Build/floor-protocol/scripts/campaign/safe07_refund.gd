extends "res://scripts/campaign/safe07_stairs.gd"
## The return wicket. The registration, hearing and transfer rolls are
## threaded in parallel. Each actual crossing moves a whole reel of three
## offices, never a camera or the visitor's clock. A held stamp belongs to
## the shift; a person deciding whether to stand still belongs to this peer.
const Carbon=preload("res://scripts/campaign/safe07_carbon.gd")
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const START=Vector3(25.7,-4.2,-23.01)
const PITCH=3.20
const COUNT=35
const MARK=Vector3(.08,0.,-.536)
const SETTLE=.76
const HORIZON=7.17
const NEAR=4
var feed=preload("res://scripts/campaign/safe07_paper_feed.gd").new()
var waiting={}
var rails=[]
var counters=[]
var fourth
const CUT=.733
const END=START+Vector3.RIGHT*6.*PITCH
var bulkhead: CollisionShape3D
var stop: Node3D

static func place(i: int) -> Vector3:
	return START+Vector3.RIGHT*(PITCH*(i+.5))

static func phase(at: Vector3) -> float:
	return (at.x-START.x)/PITCH

static func inside(book: Dictionary,at: Vector3) -> bool:
	return book.has("refund") and not book.refund.has("released") and phase(at)>9. and L.QUEUE.has_point(Vector2(at.x,at.z))

static func reading(book: Dictionary) -> Array:
	var n=book.refund.step
	return ["转运廊  /  退号复核","退号凭据   %d / 3  ·  %s"%[n,["未盖章","已撤交接","已撤问询"][n]]]

static func crop_label(index: int) -> Rect2i:
	return Press.tile([0,887,1774],[0,223,444,665,887],index)

func install(map: Node3D,world):
	stock=world.checkpoint.stock
	begin(map,"ReturnWicket",{})
	var mid=START+Vector3.RIGHT*L.QUEUE.size.x*.5
	solid(mid-Vector3.UP*.091,Vector3(L.QUEUE.size.x,.182,3.04),"")
	solid(mid+Vector3.UP*3.183,Vector3(L.QUEUE.size.x,.18,3.04),"")
	for side in [-1,1]:
		solid(mid+Vector3(0,1.55,side*1.513),Vector3(L.QUEUE.size.x,3.12,.348),"")
	solid(mid+Vector3(0,.511,-1.313),Vector3(L.QUEUE.size.x,1.022,.202),"")
	solid(START+Vector3(L.QUEUE.size.x,1.55,0),Vector3(.2,3.18,3.10),"")
	box(START+Vector3(L.QUEUE.size.x,1.55,0),Vector3(.2,3.18,3.10),OXIDE)
	# Seal the staff side of the first booth against the old masonry.
	box(START+Vector3(.032,1.48,-2.596),Vector3(.063,2.96,2.245),SLATE,SHEET)
	var frame=START+Vector3(-.047,2.767,0)
	box(frame,Vector3(.32,.67,3.091),OXIDE,GLAZED)
	box(frame+Vector3(-.076,-.338,0),Vector3(.133,.021,2.29),MILK,STRIP)
	Press.face(room,frame+Vector3.LEFT*.164,Vector2(2.032,.491),"reverse",crop_label(1),Basis(Vector3.UP,-PI*.5),.43)
	Carbon.sign_face(room,frame+Vector3.RIGHT*.164,PI*.5,8,2.03)
	for side in [-1,1]:
		box(START+Vector3(-.069,1.234,side*1.43),Vector3(.26,2.478,.162),SLATE,GLAZED)
		var rail=stock.piece("check_exitbox",room,START+Vector3(HORIZON,2.512,0))
		rail.rotation.y=side*PI*.5
		rails.append(rail)
	var bays=[]
	for i in COUNT: bays.append(Transform3D(Basis.IDENTITY,place(i)))
	series("check_wicket",bays)
	stop=stock.piece("check_stop",room,END+Vector3.LEFT*1.22)
	stop.rotation.y=-PI*.5
	feed.fit(world,stop,stock)
	var shade=bulb(stop,Vector3(0,2.224,-2.321),2.457,"ffe0bb")
	shade.light_energy=1.185
	bulkhead=solid(END+Vector3.RIGHT*.128+Vector3.UP*1.55,Vector3(.241,3.13,3.08),"")
	bulkhead.disabled=true
	stop.hide()
	for i in COUNT:
		world.depth.notices.pin("refund",place(i)+Vector3(-1.256,1.575,-1.338),Vector3.BACK)
		world.depth.notices.pin("refund",place(i)+Vector3(.934,1.837,1.501),Vector3.FORWARD)
		Carbon.sign_face(room,place(i)+Vector3(.093,2.454,-1.328),.0,i%3,1.814)
	# Only the actuators, guest lights and paper within reading distance
	# need individual nodes. They change section well behind the viewer.
	for i in 2*NEAR+1:
		var booth=stock.piece("check_punch",room)
		var die=stock.piece("check_die",booth,Vector3(.08,1.249,-1.418))
		var paid=Press.face(booth,Vector3(.936,1.312,-1.337),Vector2(.487,.196),"reverse",crop_label(7),Basis.IDENTITY,.46)
		var top=bulb(booth,Vector3(.2,2.64,-.34),4.38,"e6ecff")
		var rear=bulb(booth,Vector3(.08,2.36,-2.42),2.75,"ffe6c8")
		counters.append({"rig":booth,"die":die,"paid":paid,"top":top,"rear":rear,"id":-1})
		booth.hide()
	finish()
	room.get_node("Millwork").visibility_range_end=0.

static func bulb(parent: Node3D,at: Vector3,radius: float,tint: String) -> OmniLight3D:
	var source=OmniLight3D.new()
	source.position=at; source.omni_range=radius
	source.light_color=Color(tint)
	source.distance_fade_enabled=true
	source.distance_fade_begin=7.62; source.distance_fade_length=4.84
	parent.add_child(source)
	return source

# On the way in there are three legible stations before the first
# discontinuity. Afterwards both directions stay in the central strip.
# On release the press cuts the reel back to six stations, not three:
# an eastbound runner cannot hit the partition in the moment it returns.
static func wrap(game,p,shortened: bool) -> int:
	var u=phase(p.position)
	var cells=0
	if shortened:
		if u>=5.93: cells=-3*floori((u-2.93)/3.)
	elif u>=20.: cells=-3
	elif u>=3. and u<9.: cells=12
	elif u>=9. and u<14.: cells=3
	if not cells: return 0
	var at=p.position+Vector3.RIGHT*(PITCH*cells)
	if shortened: at.x=minf(at.x,END.x-.43)
	if not Seam.free_landing(game,p,at):
		# Three more offices preserve the number, room and footprints.
		var spare=at+Vector3.RIGHT*PITCH*(-3 if phase(at)>=17. else 3)
		if shortened: spare=at+Vector3.LEFT*PITCH*3.
		if phase(spare)>.132 and Seam.free_landing(game,p,spare): at=spare
	Seam.relocate(game,p,at)
	return cells

func close_end(ready: bool):
	if bulkhead.disabled==ready: bulkhead.disabled=not ready
	stop.visible=ready

func tick(game):
	var s=game.state
	var b=s.imprints
	var trimmed=s.elapsed-b.get("refund",{}).get("released",INF)>=CUT
	close_end(trimmed)
	feed.sync(s)
	if trimmed and not b.refund.has("returned"):
		var folded=Rect2(END.x-.24,L.QUEUE.position.y,L.QUEUE.end.x-END.x+.24,L.QUEUE.size.y)
		var n=Returns.collect(s,b.refund,folded,START+Vector3(.87,.032,.035),13)
		if n:
			game.log_event("失物收转","退号廊缩回去时，前三扇窗下多了 %d 件失物。"%n)
			game.broadcast("退号廊的失物已送回 01 至 03 窗口。",4.)
	for id in waiting.keys():
		if not game.players.has(id): waiting.erase(id)
	for p in game.players.values():
		var here=p.position
		if not Seam.member(game,p) or not L.QUEUE.has_point(Vector2(here.x,here.z)):
			waiting.erase(p.peer_id)
			if not b.has("transit") and absf(here.z-START.z)<1.77 and here.x>18. and here.x<START.x and Seam.member(game,p):
				b["transit"]=s.elapsed
			continue
		if not b.has("transit"): b["transit"]=s.elapsed
		if phase(here)<3.:
			waiting.erase(p.peer_id)
			continue
		if not b.has("refund"):
			b["refund"]={"at":s.elapsed,"step":0,"count":0}
			game.log_event("退号复核","走过第三扇窗。回头数了十五扇，来时的墙没了。")
		var entry=b.refund
		var done=entry.has("released")
		var stride=wrap(game,p,trimmed)
		if done:
			waiting.erase(p.peer_id)
			continue
		p.safe_until=maxf(p.safe_until,s.elapsed+2.13)
		if stride:
			entry.count+=1
			if entry.count==3: game.notify_player(p.peer_id,"灯箱下面有滚轮。墙上钉着一张退号须知。",3.66)
		listen(game,p,entry)

func listen(game,p,entry: Dictionary):
	var i=floori(phase(p.position))
	var relative=p.position-place(i)-MARK
	var id=p.peer_id
	var foot=absf(relative.x)<.569 and absf(relative.z)<.44 and absf(relative.y)<.158
	if not foot or p.monitor or p.focus_blocked or cos(p.yaw)<.69:
		waiting.erase(id)
		return
	var t=game.state.elapsed
	var spot=waiting.get(id,{})
	if spot.get("bay",-1)!=i or spot.base.distance_squared_to(p.position)>.011:
		waiting[id]={"bay":i,"at":t,"base":p.position}
		return
	if spot.has("hit") or t-spot.at<SETTLE: return
	spot["hit"]=true
	var k=i%3
	# A second body standing on a paid number cannot cancel a partner's
	# work. An out-of-order fresh number rewinds just the three carbons.
	if k>=3-entry.step: return
	entry["ink"]=t
	entry["bay"]=i
	var pass_order=k==2-entry.step
	entry["ok"]=pass_order
	if not pass_order:
		entry.step=0
		game.notify_player(id,"印台弹了回来，前几联也退白了。",2.6)
		return
	entry.step+=1
	if entry.step<3: return
	entry["released"]=t
	game.log_event("退号回执","交接、问询、登记。退了三联。墙那头又落了一次章。")
	for person in game.players.values():
		if L.QUEUE.has_point(Vector2(person.position.x,person.position.z)):
			game.notify_player(person.peer_id,"西边的路通了。东头……谁又盖了一次章？",4.2)

func display(game):
	if not is_instance_valid(game.local_player): return
	var p=game.local_player
	var here=p.position
	var info=game.state.get("imprints",{}).get("refund",{})
	var age=game.state.elapsed-info.get("released",INF)
	close_end(age>=CUT)
	feed.sync(game.state)
	room.visible=here.x>4.9 and absf(here.z-START.z)<12. and absf(here.y-START.y)<3.15
	if not room.visible: return
	var t=game.state.elapsed
	var book=game.state.get("imprints",{})
	var paid=info.get("step",0)
	var at=info.get("ink",INF)
	var slip=t-at
	var match_id=info.get("bay",-20)
	var entry=t-book.get("transit",-INF)
	if age>=CUT: match_id=3
	var v=clampi(floori(phase(here)),0,COUNT-1)
	for side in 2:
		var x=maxf(here.x,START.x)+HORIZON*(side*2-1)
		if age>0.: x=lerpf(x,START.x+.49,smoothstep(.38,2.71,age))
		rails[side].visible=x>START.x+.187 and (age<.42 or side==0)
		rails[side].position.x=x
	for i in range(v-NEAR,v+NEAR+1):
		var unit=counters[posmod(i,counters.size())]
		unit.rig.visible=i>=0 and i<(6 if age>=CUT else COUNT)
		if not unit.rig.visible: continue
		if i!=unit.id:
			unit.rig.position=place(i)
			unit.top.light_color=Color("fff0dc" if i%3==0 else "e6ecff")
			unit.id=i
		var pulse=slip if i==match_id else -INF
		var valid=info.get("ok",false)
		var action=smoothstep(.0,.165,pulse)-smoothstep(.235,.476,pulse)
		unit.die.position.y=1.249-(.164 if valid else .075)*action
		unit.paid.visible=i%3>=3-paid and (i!=match_id or slip>.14)
		# On acceptance all the staff lights cut out. Only the lights in
		# the return direction come back, one by one towards the real door.
		var delay=.058*maxi(match_id-i,0)
		var restore=smoothstep(1.24+delay,1.71+delay,age)
		var on=1.-smoothstep(.22,.52,age)+restore*(.22 if i>match_id else 1.)
		var flicker=entry-.117*i
		if flicker>0. and flicker<.26: on*=.17 if flicker<.13 or flicker>.206 else .76
		unit.top.light_energy=1.54*on
		unit.rear.light_energy=1.14*on+action
		if pulse>=.0 and pulse<1.:
			var xy=place(i)+Vector3(.08,1.11,-1.412)
			game.world.imprint.play(game,at+.159,"foil_press" if valid else "case_clasp",xy,-2.)
			game.world.imprint.play(game,at+.404,"drawer_catch",xy,-9.)
	if age>=CUT:
		game.world.imprint.play(game,info.released+1.53,"foil_press",END+Vector3(.46,1.24,0),1.)
		game.world.imprint.play(game,info.released+2.769,"desk_knock",END+Vector3(.15,1.54,0),-3.)
	if book.has("transit"):
		game.world.imprint.play(game,book.transit,"drawer_slide",START+Vector3(3.,1.927,-1.2),-6.)
	wrong_side(p,age)
	feed.display(game,p,info,age)

func wrong_side(p,age: float):
	# On the fourth stroke the applicant is on the employee side of
	# the fourth window. It is the observer's own issue of uniform.
	var show_copy=age>=CUT and age<9.83 and phase(p.position)>.15
	if is_instance_valid(fourth): fourth.visible=show_copy
	if not show_copy or DisplayServer.get_name()=="headless": return
	var look=p.avatar.appearance
	if not is_instance_valid(fourth):
		fourth=Avatar.new()
		room.add_child(fourth)
		fourth.build(false,0,look,true)
	elif fourth.appearance!=look: fourth.change_appearance(look)
	fourth.position=END+Vector3(.916,-.057-1.971*smoothstep(9.27,9.83,age),-.095)
	fourth.rotation.y=PI*.5-PI*smoothstep(1.28,1.57,age)

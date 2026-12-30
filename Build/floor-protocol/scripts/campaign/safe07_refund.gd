extends RefCounted
## A rack of three registration jobs repeats under the original public rails.
## The punches move for every witness; standing still at a particular stamp
## belongs to one person. Only the five near castings carry moving parts.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const START=Walk.QUEUE
const PITCH=Walk.WINDOW
const MARK=Vector3(.0,.0,1.437)
const SETTLE=.76
const HORIZON=11.37
const NEAR=2
var feed=preload("res://scripts/campaign/safe07_paper_feed.gd").new()
var waiting={}
var rails=[]
var counters=[]
var fourth
const CUT=.733
var blind: Node3D
var room: Node3D
var reveal=-INF
var issue=-INF

static func place(i: int) -> Vector3:
	return START+Vector3.RIGHT*(PITCH*(i+.5))

static func phase(at: Vector3) -> float:
	return (at.x-START.x)/PITCH

static func reading(book: Dictionary) -> Array:
	var n=book.refund.step
	return ["交档厅  /  退号复核","退号凭据   %d / 3  ·  %s"%[n,["未盖章","已撤交接","已撤问询","存根待取"][n]]]

static func crop_label(index: int) -> Rect2i:
	return Press.tile([0,887,1774],[0,223,444,665,887],index)

func install(map: Node3D,world):
	room=Node3D.new()
	room.name="ReturnWicket"
	map.add_child(room)
	var stock=world.checkpoint.stock
	blind=map.get_node("Areas/B1/Details/blind_04")
	var link=Node3D.new()
	room.add_child(link)
	link.position=place(0)+Vector3(0,.01,1.531)
	feed.fit(world,link,stock)
	for side in [-1,1]:
		var rail=stock.piece("check_exitbox",room,place(0)+Vector3(HORIZON,2.738,4.017))
		rail.rotation.y=side*PI*.5
		rails.append(rail)
	for i in range(-1,2):
		world.depth.notices.pin("refund",place(i)+Vector3(-2.568,1.846,.16),Vector3.BACK)
		world.depth.notices.pin("refund",place(i)+Vector3(1.696,1.692,5.839),Vector3.FORWARD)
	for i in 2*NEAR+1:
		var booth=Node3D.new()
		room.add_child(booth)
		var die=stock.piece("check_die",booth,Vector3(.0,1.344,.313))
		var paid=Press.face(booth,Vector3(.856,1.407,.394),Vector2(.487,.196),"reverse",crop_label(7),Basis.IDENTITY,.45)
		var top=bulb(booth,Vector3(.0,2.719,2.576),5.69,"fff0dc")
		var rear=bulb(booth,Vector3(.0,2.37,-1.674),4.97,"ffe6c8")
		top.light_cull_mask=Walk.view(Walk.RETURN)
		rear.light_cull_mask=Walk.view(Walk.RETURN)
		counters.append({"rig":booth,"die":die,"paid":paid,"top":top,"rear":rear,"id":-1})
		booth.hide()

static func bulb(parent: Node3D,at: Vector3,radius: float,tint: String) -> OmniLight3D:
	var source=OmniLight3D.new()
	source.position=at; source.omni_range=radius
	source.light_color=Color(tint)
	source.distance_fade_enabled=true
	source.distance_fade_begin=7.62; source.distance_fade_length=4.84
	parent.add_child(source)
	return source

func tick(game):
	var s=game.state
	var b=s.imprints
	var trimmed=s.elapsed-b.get("refund",{}).get("released",INF)>=CUT
	feed.sync(s)
	if trimmed and not b.refund.has("returned"):
		var n=Returns.collect(s,b.refund,Rect2(),place(0)+Vector3(-1.41,.032,2.332),5,Walk.RETURN)
		if n:
			game.log_event("失物收转","退号廊缩回去时，04 窗下多了 %d 件失物。"%n)
			game.broadcast("退号廊的失物已送回 04 窗口。",4.)
	for id in waiting.keys():
		if not game.players.has(id): waiting.erase(id)
	for p in game.players.values():
		var here=p.position
		var lane=Walk.lane(s,p)
		var in_strip=lane==Walk.RETURN or (lane<0 and absf(here.y)<1.7 and L.QUEUE.has_point(Vector2(here.x,here.z)))
		if not Seam.member(game,p) or not in_strip:
			waiting.erase(p.peer_id)
			continue
		if not b.has("transit"): b["transit"]=s.elapsed
		# The public route runs WEST from 01 to 04. Leave the ordinary
		# archive, the filing tray and the drawers accessible.
		if lane<0 and (phase(here)>1.072 or phase(here)<.177 or here.z>3.637 or s.get("elevator_called",false)):
			waiting.erase(p.peer_id)
			continue
		if not b.has("refund"):
			b["refund"]={"at":s.elapsed,"step":0,"count":0}
			game.log_event("退号复核","走过封存窗，第四扇又是登记。柜台对面的钟全停在同一刻。")
		var entry=b.refund
		if entry.has("released"):
			waiting.erase(p.peer_id)
			continue
		Walk.enter(s,p,Walk.RETURN)
		p.safe_until=maxf(p.safe_until,s.elapsed+2.13)
		var reel=floori(phase(here)/3.)
		if not entry.has("reels"): entry["reels"]={}
		if entry.reels.get(p.peer_id)!=reel:
			entry.reels[p.peer_id]=reel
			entry.count+=1
			if entry.count==3: game.notify_player(p.peer_id,"灯箱下面有滚轮。墙上钉着一张退号须知。",3.66)
		listen(game,p,entry)

func listen(game,p,entry: Dictionary):
	var i=floori(phase(p.position))
	var relative=p.position-place(i)-MARK
	var id=p.peer_id
	var foot=absf(relative.x)<.517 and absf(relative.z)<.428 and absf(relative.y)<.164
	var yaw=p.yaw if p.local else p.target_yaw
	if not foot or p.monitor or p.focus_blocked or cos(yaw)<.69:
		waiting.erase(id)
		return
	var t=game.state.elapsed
	var spot=waiting.get(id,{})
	if spot.get("bay")!=i or spot.base.distance_squared_to(p.position)>.011:
		waiting[id]={"bay":i,"at":t,"base":p.position}
		return
	if spot.has("hit") or t-spot.at<SETTLE: return
	spot["hit"]=true
	var k=posmod(-i,3)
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
		if Walk.lane(game.state,person)==Walk.RETURN:
			game.notify_player(person.peer_id,"沿原路回到 04 窗。刚才……谁又盖了一次章？",4.2)

func display(game):
	if not is_instance_valid(game.local_player): return
	var p=game.local_player
	var here=p.position
	var book=game.state.get("imprints",{})
	var info=book.get("refund",{})
	var t=game.state.elapsed
	var age=t-info.get("released",INF)
	feed.sync(game.state)
	var extended=Walk.lane(game.state,p)==Walk.RETURN
	var opening=smoothstep(.753,1.483,age)
	blind.scale.y=1.-.928*opening
	blind.visible=opening<1.
	room.visible=extended or (absf(here.y)<3.24 and here.distance_squared_to(place(0))<24.*24.)
	if age<.0 or t<reveal or info.get("released",-INF)!=issue:
		issue=info.get("released",-INF)
		reveal=-INF
	if not room.visible: return
	var paid=info.get("step",0)
	var at=info.get("ink",INF)
	var slip=t-at
	var match_id=info.get("bay",null)
	var v=floori(phase(here))
	for side in 2:
		rails[side].visible=extended
		if extended:
			var run=t-info.get("at",t)
			var reach=HORIZON+2.19*sin(run*1.479+side*.982)
			rails[side].position.x=here.x+lerpf(reach,3.97,smoothstep(.34,2.66,age))*(side*2-1)
	for i in range(v-NEAR,v+NEAR+1):
		var unit=counters[posmod(i,counters.size())]
		unit.rig.visible=extended
		if not extended: continue
		if i!=unit.id or unit.get("fresh",true):
			unit["fresh"]=false
			unit.rig.position=place(i)
			unit.top.light_color=Color("fff0dc" if i%3==0 else "e6ecff")
			unit.id=i
		var pulse=slip if i==match_id else -INF
		var valid=info.get("ok",false)
		var action=smoothstep(.0,.165,pulse)-smoothstep(.235,.476,pulse)
		var chase=.0
		if extended and age<.0 and absf(phase(here)-i-.5)>1.:
			var offset=absf(float(i))*PITCH/6.42
			var cycle=32./6.42
			var beat=info.at+offset+floorf((t-info.at-offset)/cycle)*cycle
			var lag=t-beat
			chase=smoothstep(.0,.121,lag)-smoothstep(.151,.394,lag)
			if lag<.45 and absf(phase(here)-i-.5)<2.74:
				game.world.imprint.play(game,beat+.124,"drawer_catch",place(i)+Vector3(0,1.131,.317),-16.)
		unit.die.position.y=1.344-maxf((.164 if valid else .075)*action,.113*chase)
		unit.paid.visible=posmod(-i,3)>=3-paid and (i!=match_id or slip>.14)
		var delay=.108*absf(float(match_id-i)) if match_id!=null else .0
		var on=lerpf(.074,1.,game.world.display.feed)*(1.-.61*smoothstep(.24+delay,1.14+delay,age))
		unit.top.light_energy=1.41*on
		unit.rear.light_energy=1.07*on+action+2.73*chase
		if pulse>=.0 and pulse<1.:
			var xy=place(i)+Vector3(.0,1.11,.319)
			game.world.imprint.play(game,at+.159,"foil_press" if valid else "case_clasp",xy,-2.)
			game.world.imprint.play(game,at+.404,"drawer_catch",xy,-9.)
	if age>=CUT:
		game.world.imprint.play(game,issue+.849,"drawer_slide",place(0)+Vector3(0,1.964,.0),-6.)
		if not extended and reveal==-INF and here.distance_to(place(0))<6.8:
			reveal=t
	if reveal!=-INF:
		game.world.imprint.play(game,reveal+.683,"foil_press",place(0)+Vector3(.46,1.24,0),1.)
		game.world.imprint.play(game,reveal+1.883,"desk_knock",place(0)+Vector3(.15,1.54,0),-3.)
	if book.has("transit"):
		game.world.imprint.play(game,book.transit,"drawer_slide",place(2)+Vector3(0,1.927,-1.2),-6.)
	wrong_side(p,t-reveal)
	feed.display(game,p,info,age)

func wrong_side(p,age: float):
	# On the fourth stroke the applicant is on the employee side of
	# the fourth window. It is the observer's own issue of uniform.
	var show_copy=age<9.83 and not (p.collision_mask & Walk.BITS)
	if is_instance_valid(fourth): fourth.visible=show_copy
	if not show_copy or DisplayServer.get_name()=="headless": return
	var look=p.avatar.appearance
	if not is_instance_valid(fourth):
		fourth=Avatar.new()
		room.add_child(fourth)
		fourth.build(false,0,look,true)
	elif fourth.appearance!=look: fourth.change_appearance(look)
	fourth.position=place(0)+Vector3(.573,-.057-1.971*smoothstep(9.27,9.83,age),-1.283)
	fourth.rotation.y=PI*(1.-smoothstep(.77,1.48,age))

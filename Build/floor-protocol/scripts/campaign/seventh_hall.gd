extends RefCounted
## The stair is a threshold, not a corridor added to House A. Only the
## server admits a body and reads its gestures. The visitor's own view
## animates the reply, so another player cannot bow on their behalf.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const Gallery=preload("res://scripts/campaign/return_gallery.gd")
const Stage=preload("res://scripts/campaign/seventh_stage.gd")
const Motion=preload("res://scripts/player_motion_guard.gd")
const START=Rite.START
const REACH=2.12
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var house: Node3D
var room: StaticBody3D
var stage
var night=0
var holding={}
var sites={}

func setup(world):
	_world=weakref(world); c=w.c
	house=c.map.get_node("Buildings/HouseA")
	var door=house.to_global(Gallery.JAMBS+Vector3(.128,1.21,0.))-c.ORIGIN
	site(Rite.DOOR,"楼梯转角",door,landing()-c.ORIGIN,Vector3(.16,2.26,1.46))
	site(Rite.EXIT,"来路",Vector3(0,1.25,Rite.GATE-.14),START,Vector3(1.72,2.33,.21))
	site(Rite.KNOT,"红绸",Rite.THREAD,Rite.CUSHION,Vector3(.76,.68,.26),2)
	for i in 2:
		var at=Vector3((-1. if i==0 else 1.)*Rite.RICE.x,Rite.RICE.y,Rite.RICE.z)
		site(Rite.BOWLS[i],"一双筷子",at,Vector3(at.x,0,at.z+1.14),Vector3(.52,.59,.45),3)
	site(Rite.REST,"第七席",Rite.TRAY,Rite.PLACE_STEP,Vector3(.65,.88,.8),3)
	site(Rite.STRING,"牵影线",Rite.CORD,Vector3(0,0,-8.83),Vector3(.69,1.64,.23),4)

func site(key: String,title: String,at: Vector3,approach: Vector3,size: Vector3,which: int=0):
	var base=Vector3.ZERO if key==Rite.DOOR else Rite.ORIGIN
	w.anchor(key,title,at+base,approach+base)
	var target=c.targets[key]
	target.get_child(0).shape.size=size
	target.collision_layer=0
	sites[key]=which

func solid(at: Vector3,size: Vector3):
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new(); shape.shape.size=size
	shape.position=at; room.add_child(shape)

func configure(next: int):
	if next==night: return
	if is_instance_valid(room):
		if is_instance_valid(stage):
			stage.hide()
			stage.horizon.suspend(true)
		room.collision_layer=0
		room.queue_free()
	room=null; stage=null; night=next; holding.clear()
	for key in sites:
		c.targets[key].collision_layer=4 if night>0 and sites[key] in [0,night] else 0
	if not night: return
	c.targets[Rite.DOOR].set_meta("title","楼梯转角 · "+Rite.NAMES[night])
	room=StaticBody3D.new(); room.name="SeventhRoom"
	room.position=Rite.ORIGIN; room.collision_layer=1; room.collision_mask=0
	w.root.add_child(room)
	var center=Rite.GATE*.5-5.7
	var length=Rite.GATE+11.6
	solid(Vector3(0,-.11,center),Vector3(7.,.22,length))
	solid(Vector3(0,3.7,center),Vector3(7.,.2,length))
	solid(Vector3(0,1.8,Rite.GATE+.08),Vector3(7.,3.6,.16))
	var stop={2:-8.31,3:-9.68,4:-10.14}[night]
	solid(Vector3(0,1.8,stop),Vector3(7.,3.6,.2))
	for side in [-1.,1.]:
		solid(Vector3(side*3.32,1.8,center),Vector3(.28,3.6,length))
		solid(Vector3(side*2.44,1.8,(Rite.GATE+Rite.MOUTH)*.5),Vector3(1.82,3.6,Rite.GATE-Rite.MOUTH))
		solid(Vector3(side*2.94,1.,-6.97),Vector3(.68,2.,6.64))
	if night==3:
		solid(Vector3(0,.47,-9.43),Vector3(3.01,.94,.92))
		solid(Rite.TRAY-Vector3(0,.51,0),Vector3(.66,.84,.83))

func restore():
	holding.clear(); sites.clear()
	night=0; stage=null; room=null; house=null; c=null; _world=null

func inside(at: Vector3) -> bool:
	return c!=null and Rite.INSIDE.has_point(at-c.ORIGIN-Rite.ORIGIN)

func landing() -> Vector3:
	return house.to_global(Rite.LANDING)

func in_scene() -> bool:
	if not night or not is_instance_valid(c.game.local_player): return false
	var at=c.game.local_player.global_position
	return inside(at) or at.distance_squared_to(landing())<3.55*3.55 or local_beat()==Rite.HOME

func local_beat() -> int:
	return int(Rite.visitor(c.public,c.game.local_player.peer_id).get("beat",Rite.OUTSIDE))

func present(delta: float):
	if not is_instance_valid(house): return
	configure(Rules.hall_night(c.public.five_day))
	if not night or DisplayServer.get_name()=="headless" or not is_instance_valid(c.game.local_player): return
	var p=c.game.local_player
	var here=inside(p.global_position)
	if not here and not is_instance_valid(stage) and p.global_position.distance_squared_to(landing())>19.*19.: return
	if not is_instance_valid(stage):
		stage=Stage.new(); room.add_child(stage)
		stage.fit(night,c.public.five_day,c.game.sound)
	stage.assemble(here)
	if not here:
		if stage.visible:
			stage.horizon.suspend(true)
			# A reliable step can arrive before the next visit snapshot.
			# Invalidate only the previous local cue, not the host's ledger.
			stage.beat=Rite.OUTSIDE
		stage.hide()
		return
	var row=Rite.visitor(c.public,p.peer_id)
	# Show the real room even if the reliable crossing beats the public
	# snapshot. Only a live first-person view can wake its witnesses.
	var present_now=row.get("beat",Rite.OUTSIDE) not in [Rite.OUTSIDE,Rite.HOME]
	if present_now and not (c.paused or c.failure or c.game.ui_block) and p.camera.current:
		stage.play(row,room.to_local(p.global_position),clampf(delta,0.,.1),night==2 and p.effective_flashlight())
	else:
		stage.horizon.suspend(false)
	stage.show()

func cross(p,revision: int,entering: bool):
	p.trail_revision=revision
	var dest=c.ORIGIN+Rite.ORIGIN+START if entering else landing()
	Motion.place(p,dest,0. if entering else -PI*.56)
	p.pitch=-.075 if entering else .08
	p.face_yaw(p.yaw)
	if not p.local: return
	if is_instance_valid(p.camera):
		p.camera.rotation=Vector3(p.pitch,0.,0.)
		p.camera.reset_physics_interpolation()
	c.game.sound.spatial("sleeve_swish",dest+Vector3.UP*1.4,-9.)
	Stage.part(c.ui,night,entering)

func admit(p,entering: bool):
	holding.erase(p.peer_id)
	cross(p,p.trail_revision+1,entering)
	if not p.local and not c.game.practice:
		c._seventh_step.rpc_id(p.peer_id,c.session_clock_epoch,p.trail_revision,entering)

func able(p) -> bool:
	if not is_instance_valid(p) or not c.member_tokens.has(p.peer_id): return false
	if p.hidden or p.downed or p.captured or p.restrained() or p.traversing or p.lift_riding or p.monitor or p.revive_target: return false
	if p.focus_blocked or p.inventory.bag_open or (p.local and c.game.ui_block) or c.slap.stunned(c,p.peer_id): return false
	return c.furniture.session(p.peer_id).is_empty() and not c.life_view.sleeping

func facing(p,key: String) -> bool:
	var target=c.targets[key]
	if not c.Reach.accessible(p,target,REACH): return false
	var eye=p.global_position+Vector3.UP*(1.06 if p.crouching else 1.61)
	var aim=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	return c.Reach.brushes(target,eye,eye+aim*REACH,.14)

func at_door(p) -> bool:
	var at=house.to_local(p.global_position)-Gallery.JAMBS
	return at.x>.12 and at.x<1.76 and absf(at.z)<1.1 and absf(at.y)<.52

func closed() -> bool:
	if night!=2 or local_beat()!=Rite.OUTSIDE or DisplayServer.get_name()=="headless": return true
	var memory=c.home_lighting.memory
	if not is_instance_valid(memory): return false
	var feast=memory.get_node_or_null("ReturnFeast")
	return feast!=null and feast.passage!=null and feast.passage.sealed

func press(key: String):
	if key==Rite.DOOR and not closed(): return
	if not facing(c.game.local_player,key): return
	c.request(Rite.ACTION,c.public.five_day.event,key)

func request(id: int,event: String,key: String):
	var data=c.model.data; var f=data.five_day
	var p=c.game.players.get(id)
	if event!=f.event or not night or Rules.hall_night(f)!=night or not able(p): return
	if not sites.has(key) or sites[key] not in [0,night] or not facing(p,key): return
	var row=Rite.visitor(data,id); var beat=int(row.get("beat",Rite.OUTSIDE))
	if key==Rite.DOOR:
		if not at_door(p): return
		if p.local and not closed(): return
		admit(p,true)
		# A resident who already returned may go back to help a teammate.
		record(id,clampi(beat,Rite.ARRIVED,Rite.RELEASED))
		return
	if not inside(p.global_position) or beat in [Rite.HOME,Rite.OUTSIDE]: return
	var at=room.to_local(p.global_position)
	if key==Rite.EXIT:
		admit(p,false)
		record(id,Rite.HOME if beat==Rite.RELEASED else beat)
	elif key==Rite.KNOT and beat==Rite.CLAIM and Rite.on_mat(at):
		record(id,Rite.RELEASED)
	elif key in Rite.BOWLS and beat==Rite.ARRIVED:
		if Rite.BOWLS[Rite.hot_side(f)]==key:
			record(id,Rite.ANSWER)
		elif not row.get("cold",false) or float(f.elapsed)-float(row.at)>1.55:
			row.cold=true
			record(id,beat)
			c.send_message(id,"冷饭有人吃。找那碗还冒热气的。","activity")
	elif key==Rite.REST and beat==Rite.ANSWER:
		record(id,Rite.RELEASED)
	elif key==Rite.STRING and beat==Rite.CLAIM:
		record(id,Rite.RELEASED)

func record(id: int,beat: int):
	var f=c.model.data.five_day
	var token=c.member_tokens[id]
	if not f.world.has("seventh"): f.world.seventh={}
	var row=f.world.seventh.get(token,{})
	row.beat=beat; row.at=f.elapsed
	f.world.seventh[token]=row
	holding.erase(id)
	c.remember_member(id,false)
	if beat==Rite.HOME and returned(): finish(id)
	else: w.commit()

func returned() -> bool:
	if not Rite.all_home(c.model.data,c.game.players.keys()): return false
	for p in c.game.players.values():
		if inside(p.global_position): return false
	return true

func finish(id: int):
	w.finish_task(c.model.data.five_day.event,"seventh",{"id":id,"online":c.game.players.keys(),"station":Rite.DOOR,"token":c.member_tokens[id]})

func tick(delta: float):
	var f=c.model.data.five_day
	configure(Rules.hall_night(f))
	if not night: return
	# If the last outstanding visitor disconnects, do not strand the rest.
	if returned():
		finish(c.game.players.keys()[0]); return
	if night==3: return
	for id in holding.keys():
		if not c.game.players.has(id): holding.erase(id)
	for id in c.game.players:
		var p=c.game.players[id]
		var row=Rite.visitor(c.model.data,id)
		if not able(p) or not inside(p.global_position) or row.get("beat",0) not in [Rite.ARRIVED,Rite.ANSWER]:
			holding.erase(id); continue
		var at=room.to_local(p.global_position)
		var span=gesture(p,at,f,row)
		if span<=0.:
			holding.erase(id); continue
		holding[id]=float(holding.get(id,0.))+clampf(delta,0.,.1)
		if holding[id]>=span: record(id,int(row.beat)+1)

func gesture(p,at: Vector3,f: Dictionary,row: Dictionary) -> float:
	if night==2 and Rite.on_mat(at):
		var turn=atan2(at.x,at.z+9.94)
		if cos(p.yaw-turn)<.78: return 0.
		if row.beat==Rite.ARRIVED and absf(p.pitch)<.53: return .32
		if row.beat==Rite.ANSWER and f.elapsed-row.at>.55 and (p.pitch<-.7 or p.crouching): return .38
	if night==4 and Rite.on_strip(at) and cos(p.yaw)>.74 and absf(p.pitch)<.61:
		if row.beat==Rite.ARRIVED and absf(at.x)<.56: return .22
		if row.beat==Rite.ANSWER and absf(at.x-Rite.mark(f))<Rite.MARGIN: return .58
	return 0.

func bed_hint() -> String:
	return "等同伴从门里回来" if local_beat()==Rite.HOME else "楼梯转角还有一扇门"

func hint(key: String) -> String:
	if not night: return ""
	var p=c.game.local_player
	var beat=local_beat()
	if key==Rite.DOOR:
		if not at_door(p): return "走到楼梯转角，面对"+Rite.NAMES[night]
		if not closed(): return "她还没走到门前"
		if not facing(p,key): return "对准"+Rite.NAMES[night]
		if beat==Rite.HOME: return "[ E ] 进门接应同伴"
		return "[ E ] 推开"+Rite.NAMES[night]
	if not inside(p.global_position): return ""
	if not facing(p,key): return ""
	if key==Rite.EXIT: return "[ E ] 推门回家" if beat==Rite.RELEASED else "[ E ] 暂时退回楼梯"
	if key==Rite.KNOT and beat==Rite.CLAIM:
		return "[ E ] 接过红绸" if Rite.on_mat(room.to_local(p.global_position)) else "回到绣垫上"
	if key in Rite.BOWLS and beat==Rite.ARRIVED: return "[ E ] 抽出筷子"
	if key==Rite.REST and beat==Rite.ANSWER: return "[ E ] 把筷子横放在席签前"
	if key==Rite.STRING and beat==Rite.CLAIM: return "[ E ] 剪断红线"
	return ""

func guide() -> Array:
	if not night or not is_instance_valid(c.game.local_player): return []
	var p=c.game.local_player; var f=c.public.five_day
	var row=Rite.visitor(c.public,p.peer_id)
	var beat=int(row.get("beat",Rite.OUTSIDE))
	if beat==Rite.HOME:
		var count=0
		for id in c.game.players:
			if Rite.visitor(c.public,id).get("beat",0)==Rite.HOME: count+=1
		return ["楼梯转角","回到家的人  %d / %d"%[count,c.game.players.size()],"等同伴从门里回来"]
	var title={2:"喜门 · 回礼",3:"白门 · 撤席",4:"戏门 · 还影"}[night]
	if not inside(p.global_position):
		if not in_scene():
			var facts=c.public.get("evidence",{})
			var why="后巷安静了。该回家了。"
			if night==2:
				match f.get("world",{}).get("backwash",""):
					"dry": why="回执说影子落在了 04 号机里。\n一路上，我总忍不住低头。"
					"wet": why="回执说我带错了影子。\n那脚下跟着的是谁？"
			elif night==3:
				why="昨晚那根红绸还在腕上。\n转角又亮了。" if facts.has("five_red_cord") else "门刚修好，楼梯上又亮了灯。"
			elif night==4:
				why="昨晚那席留给了「当值人」。\n今晚，又轮到谁？" if facts.has("five_hot_rice") else "屋里查过了，只剩楼梯转角。"
			return ["楼梯转角",why,"回家，去楼梯转角" if night==2 else "查看楼梯转角"]
		var lines={2:"门上写着「恭迎新人」。",3:"挂红绸的地方，换上了白布。",4:"门后有台戏，还差一个人。"}
		var action="推开"+Rite.NAMES[night]
		if at_door(p) and not closed(): action="看着她走到门前"
		return [title,lines[night],action]
	var at=room.to_local(p.global_position)
	if beat==Rite.RELEASED:
		var reason={2:"盖头底下是空的。",3:"席签上是「当值人」。",4:"这回，影子跟着我走了。"}
		return [title,reason[night],"沿桥回到「归」字门" if at.z<Rite.GATE-3. else "从来时的门回家"]
	if at.z>Rite.MOUTH and beat==Rite.ARRIVED:
		var path={2:"过桥，去新娘面前的绣垫上",3:"过桥，找到还冒热气的饭",4:"过桥，站到戏幕前的灯下"}
		return [title,["她站在桥的另一头。","桥那头的饭还冒着热气。","是谁在拉这些线？"][night-2],path[night]]
	if night==2:
		if not Rite.on_mat(at): return [title,"地上还空着一张绣垫。","站上绣垫，面向新娘"]
		if beat==Rite.CLAIM: return [title,"她什么时候走过来的？","抬头，接过红绸"]
		if beat==Rite.ANSWER: return [title,"她给我行了一礼。","面向她，低头或蹲下回礼"]
		return [title,"她在等我。","看着新娘"]
	if night==3:
		if beat==Rite.ANSWER: return [title,"第七席在来时的门边。","面向「归」字门，把筷子横放在左侧席签前"]
		return [title,"冷饭留给故人。","取走热饭里的那双筷子"]
	if beat==Rite.CLAIM:
		var bow="我站直了。它还在回喜门的礼。" if c.public.get("evidence",{}).has("five_red_cord") else "我一走，它还在行礼。"
		return [title,bow,"走到幕前，剪断红线"]
	if beat!=Rite.ANSWER: return [title,"幕上空了一个人。","站到灯下正中，面向戏幕"]
	if not Rite.on_strip(at): return [title,"灯照不到我了。","回到灯下，面向戏幕"]
	var miss=Rite.mark(f)-at.x
	var move="面向戏幕，站稳别动" if absf(miss)<Rite.MARGIN else ("向左" if miss<0. else "向右")+"移，让影子对准金边"
	return [title,"幕上那个人跟着我动。",move]

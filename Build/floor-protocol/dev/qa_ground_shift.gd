extends SceneTree
## Two real inventory components on a small physics floor. No save needed.
class Shift extends Node:
	var campaign=null
	var authority=true
	var phase="playing"
	var state={"elapsed":20.,"team_fuses":1}
	var local_player
	var world=Node3D.new()
	var storage=preload("res://scripts/storage.gd").new()
	var subway=self
	func task_complete(_label,_id): pass
	func frozen(): return false
	func notify_player(_id,_text,_seconds): pass

const Ground=preload("res://scripts/ground_items.gd")
const Player=preload("res://scripts/player.gd")
var failed=0
var count=0

func check(ok: bool,label: String):
	count+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func _initialize(): call_deferred("run")

func run():
	var g=Shift.new()
	root.add_child(g)
	g.add_child(g.world); g.storage.game=g
	var ground=Ground.new(); ground.game=g
	var floor_body=StaticBody3D.new()
	var hit=CollisionShape3D.new(); hit.shape=BoxShape3D.new(); hit.shape.size=Vector3(8,.2,8)
	floor_body.add_child(hit); g.add_child(floor_body); floor_body.position.y=-.1
	var a=Player.new(); var b=Player.new()
	g.local_player=a
	for p in [a,b]:
		p.game=g; p.process_mode=Node.PROCESS_MODE_DISABLED
		g.add_child(p)
	b.peer_id=2
	await physics_frame; await physics_frame
	a.inventory.counts.fuse=1
	a.inventory.tape_ids=["tape_7"]
	for item in a.inventory.ORDER:
		if item in ["phone","powerbank","case"]: continue # Separate campaign/unique case tests.
		if item!="tapes":
			a.inventory.counts[item]=1
			b.inventory.counts[item]=0
		a.inventory.equipped=item; a.flashlight=item=="flashlight"
		g.state.elapsed+=1.
		ground.transact(a,"ground_drop",item)
		var rows=g.state.get("ground",{})
		check(rows.size()==1 and not a.inventory.available(item,a) and a.inventory.equipped=="none" and not a.flashlight,"debit "+item)
		if rows.is_empty(): continue
		var id=rows.keys()[0]
		ground.sync()
		var model=ground.visuals[id]
		var bounds=ground.library.bounds(model)
		check(not model.has_meta("unregistered") and bounds.size.length()>0. and absf(bounds.position.y-Ground.position(rows[id]).y)<.002,"registered floor model rests on its landing: "+item)
		if item in Ground.LOOPS: check(model.has_node("WristCord"),"floor cord: "+item)
		if item=="tapes": check(model.get_node("Archive").text.ends_with("08"),"physical tape label follows ID")
		if item=="fuse": check(g.state.team_fuses==0,"ground fuse is not in team stock")
		check(Ground.valid(bytes_to_var(var_to_bytes(g.state))),"save "+item)
		var at=Ground.position(rows[id])+Vector3.UP*.09
		b.pitch=atan2(at.y-1.64,-at.z)
		b.position.x=4.
		ground.transact(b,"ground_take",id)
		check(rows.size()==1,"distant peer denied")
		b.position.x=0.
		g.authority=false
		ground.transact(b,"ground_take",id)
		check(rows.size()==1,"client has no write path")
		g.authority=true
		ground.transact(b,"ground_take",id)
		g.state.elapsed+=1.
		ground.transact(a,"ground_take",id)
		ground.sync()
		check(ground.visuals.is_empty(),"pickup removes floor model: "+item)
		check(rows.is_empty() and b.inventory.amount(item,b)==1 and a.inventory.amount(item,a)==0,"exactly one receiver: "+item)
	check(g.state.team_fuses==1 and b.inventory.tape_ids==["tape_7"],"fuse count and recording ID")
	var filled={}
	# 24 cm batteries fit eight on the outer ring and four in between.
	for i in 12:
		var slot=ground.landing(a,filled,"battery")
		if slot.is_empty(): break
		for previous in filled.values():
			check(Ground.position(previous).distance_to(Ground.position({"at":slot}))>=.265,"each battery clears all earlier drops")
		filled[str(i+1)]={"region":"facility","at":slot,"item":"battery"}
	if filled.size()==12:
		g.state.ground=filled
		a.inventory.counts.battery=1; a.inventory.equipped="battery"
		g.state.elapsed+=1.
		var serial=g.state.ground_serial
		ground.transact(a,"ground_drop","battery")
		check(g.state.ground_serial==serial and filled.size()==12 and a.inventory.equipped=="battery" and a.inventory.counts.battery==1,"full landing keeps held stock and sequence unchanged")
	check(filled.size()==12 and ground.landing(a,filled,"battery").is_empty(),"twelve separate landing sites, then no stacking")
	# The centre at 83 cm is clear, but a flat object would cross this wall.
	var wall=StaticBody3D.new()
	var face=CollisionShape3D.new(); face.shape=BoxShape3D.new(); face.shape.size=Vector3(3,2,.1)
	wall.add_child(face); g.add_child(wall); wall.position=Vector3(0,1,-.91)
	a.yaw=0.
	await physics_frame; await physics_frame
	var clear=ground.landing(a,{},"dirty_laundry")
	check(not clear.is_empty() and clear[2]<-.4 and clear[2]-Ground.span("dirty_laundry")*.5>-.86,"the entire item clears the wall")
	var first={"item":"dirty_laundry","at":clear,"region":"facility"}
	var adjacent=ground.landing(a,{"1":first},"clean_laundry")
	check(not adjacent.is_empty() and Ground.position(first).distance_to(Ground.position({"at":adjacent}))>.54,"two bundles spread out")
	g.state.ground={"1":first}
	var edge=Ground.position(first)+Vector3(.25,.09,0)-Vector3.UP*1.64
	a.yaw=atan2(-edge.x,-edge.z); a.pitch=atan2(edge.y,Vector2(edge.x,edge.z).length())
	check(ground.target(a)=="1","aim at the cuff, not only the centre")
	first.item="badge"
	check(ground.target(a).is_empty(),"small items do not inherit the wider aim")
	var bank={"item":"powerbank","region":"home","at":[0,0,0],"charge":1}
	var saved={"ground":{"1":bank},"ground_serial":1}
	for uses in [0,1,2,.5,-1,3,"1"]:
		bank.charge=uses
		check(Ground.valid(JSON.parse_string(JSON.stringify(saved)))==(uses is int and uses>=0 and uses<=2),"bank save "+str(uses))
	bank.charge=1
	check(Ground.valid(saved),"legacy drop without rotation")
	for facing in [0.,-.67,NAN,INF,"x"]:
		bank.yaw=facing
		check(Ground.valid(saved)==(facing is float and is_finite(facing)),"ground rotation "+str(facing))
	print("GROUND SHIFT ",count," checks; ",failed," failures")
	g.free()
	quit(1 if failed else 0)

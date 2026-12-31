extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Skill=preload("res://scripts/campaign/five_day_skill_check.gd")
var checks=0
var failures=[]

func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); push_error(label)

func model():
	var m=State.new(); m.begin_five_day(26141003); Rules.enter(m,"D2-04")
	m.data.five_day.done.call=true; m.data.five_day.done.isolate=true
	return m

func context(m) -> Dictionary:
	return {"id":1,"station":Rules.find_task(m.data,"module").station,"online":[1],"held":true,"task":"module","token":"a".repeat(64)}

func _initialize(): call_deferred("run")

func run():
	check(not Skill.selected("D2-04","module"),"alley connector has no random timed key")
	# The later door conversion retired its needle too. Both old saves
	# must continue through the work-specific input, never a random key.
	check(Skill.retired("D3-05","front_fit") and not Skill.selected("D3-05","front_fit"),"front lock still uses its physical fitting instead of the retired needle")
	var m=model(); var who=context(m)
	check(Rules.start_hold(m,"D2-04","module",who).ok,"ordinary held interaction starts alley connector")
	var hold=m.data.five_day.holds.module
	check(not hold.has("skill_check"),"new alley work creates no needle")
	Rules.hold_tick(m,.25,{1:who}); var progress=float(hold.progress)
	Rules.hold_tick(m,.25,{})
	check(is_equal_approx(hold.progress,progress),"release suspends connector work without penalty")
	check(not Rules.act(m,"D2-04","module",who).ok,"instant action cannot bypass physical work duration")
	var duration=float(Rules.find_task(m.data,"module").seconds)
	for i in ceili(duration/.25)+1: Rules.hold_tick(m,.25,{1:who})
	check(is_equal_approx(hold.progress,duration),"held connector reaches duration without Space")
	check(Rules.act(m,"D2-04","module",who).ok and m.data.five_day.done.has("module"),"ordinary completion keeps original module effects")

	var legacy=model(); var old=context(legacy)
	Rules.start_hold(legacy,"D2-04","module",old)
	var original=legacy.data.five_day.holds.module; original.progress=.75
	Skill.ensure(original,str(old.token))
	check(Rules.valid(legacy.data.five_day),"legacy valid in-flight alley needle remains readable")
	var path="user://qa-alley-stable-work-%d.json"%Time.get_ticks_usec()
	var loaded=State.new()
	var restored=legacy.save_game(path) and loaded.load_game(path) and not loaded.loaded_backup
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	check(restored,"actual saved unfinished alley work loads")
	if restored:
		check(is_equal_approx(loaded.data.five_day.holds.module.progress,.75),"load preserves connector progress")
		check(Rules.start_hold(loaded,"D2-04","module",context(loaded)).ok,"ordinary E resumes legacy work")
		check(not loaded.data.five_day.holds.module.has("skill_check"),"resume retires legacy needle")
		check(is_equal_approx(loaded.data.five_day.holds.module.progress,.75),"retiring needle does not restart work")
		Rules.hold_tick(loaded,.25,{1:context(loaded)})
		check(is_equal_approx(loaded.data.five_day.holds.module.progress,1),"resumed ordinary work advances")
	var malformed=model(); Rules.start_hold(malformed,"D2-04","module",context(malformed))
	Skill.ensure(malformed.data.five_day.holds.module,"a".repeat(64)); malformed.data.five_day.holds.module.skill_check.clock=INF
	check(not Rules.valid(malformed.data.five_day),"compatibility still rejects malformed retired needle")
	await test_gate(m)
	print("ALLEY_STABLE_WORK checks=",checks," failures=",failures.size()," scope=rules_save_gate_and_reveal")
	quit(0 if failures.is_empty() else 1)

class Inventory extends RefCounted:
	var bag_open=false
	var occupied=false
	var equipped="phone"
	func busy(_p): return occupied
class Operator extends CharacterBody3D:
	var inventory=Inventory.new()
	var captured=false
	var hidden=false
	var downed=false
	var traversing=false
	var crouching=false
	var monitor=false
	var lift_riding=false
	var camera=Camera3D.new()
	var target_yaw=0.
	var pitch=0.
	var yaw=0.
	func _init():
		add_child(camera); camera.position.y=1.64
	func restrained() -> bool: return false
class Street extends Node3D:
	var players={}
class Fixture extends RefCounted:
	const ORIGIN=Vector3.ZERO
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var model
	var c
	var map
	var game=Street.new()
	var actors={}
	var target
	var targets={}
	var public={}
	func action_target(_station): return target
	func spawn_actor(key: String,_person: int,at: Vector3,phase: String):
		model.data.five_day.world.actors[key]={"phase":phase,"target":0,"yaw":PI,"until":0.}
		actors[key].position=at

func test_gate(m):
	const Items=preload("res://scripts/campaign/physical_items.gd")
	var w=Fixture.new(); w.model=m; w.c=w; w.map=Node3D.new(); root.add_child(w.map)
	w.map.add_child(w.game)
	var a=preload("res://scripts/campaign/five_day_alley.gd").new()
	a.w=w; a.c=w
	var p=Operator.new(); w.map.add_child(p); w.game.players[1]=p
	var other=Operator.new(); w.map.add_child(other); w.game.players[2]=other
	p.position=a.GATE+Vector3(0,0,2)
	w.target=Area3D.new(); w.target.collision_layer=4; w.map.add_child(w.target)
	w.target.position=a.GATE+Vector3(0,1.64,1)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.7,1.2,.4)
	w.target.add_child(shape)
	m.data.physical_items={"members":{"1":"host","2":"guest"},"bags":{"host":{},"guest":{"wedge":2}}}
	var f=m.data.five_day; f.done.cover=true; f.done.light=true; f.items.wedge=true
	f["world"]={"actors":{}}; a.initialize("D2-04")
	await physics_frame
	check(not Items.task_guard(w,"D2-04","wedge",1).is_empty(),"guest's wedges are not in the host's pocket")
	m.data.physical_items.bags.host["wedge"]=1
	check(Items.task_guard(w,"D2-04","wedge",1).is_empty(),"targeted cord can take an owned wedge while a phone is selected")
	p.inventory.occupied=true
	check(not Items.task_guard(w,"D2-04","wedge",1).is_empty(),"a busy hand cannot spend the pocket part")
	p.inventory.occupied=false; p.yaw=PI
	check(not Items.task_guard(w,"D2-04","wedge",1).is_empty(),"turning away from the cord still fails the physical ray")
	p.yaw=0.; other.position=a.GATE+Vector3(.1,0,-.6)
	check(not a.guard("D2-04","wedge",{}).is_empty(),"last teammate must be through before pulling")
	other.position=a.GATE+Vector3(-.4,0,2)
	check(a.guard("D2-04","wedge",{}).is_empty(),"all players clear the leaves before the pull")
	var visitor=preload("res://scripts/campaign/five_day_actor.gd").new()
	w.map.add_child(visitor)
	visitor.position=a.GATE+Vector3(1.55,0,-1.77)
	w.actors["alley_figure"]=visitor
	f.world.actors["alley_figure"]={"phase":"pursuit"}
	check(not a.gate_warning(f.world.actors).is_empty() and not a.guard("D2-04","wedge",{}).is_empty(),"a live pursuer in the arc blocks both prompt and spend")
	var departed={"alley_figure":{"phase":"left"}}
	check(a.gate_warning(departed).is_empty() and not a.guard("D2-04","wedge",{}).is_empty(),"client hint reads the replica but cannot clear an authoritative obstruction")
	f.world.actors=departed
	check(a.guard("D2-04","wedge",{}).is_empty(),"a departed actor does not obstruct the pull")
	other.position=a.GATE+Vector3(1.55,0,-1.77)
	check(a.gate_occupied() and not a.gate_occupied(.94),"a passed sector stops blocking the rest of the closing stroke")
	other.position=a.GATE+Vector3(-.49,0,-3.07)
	check(not a.gate_occupied(.9667),"recorded pursuer pose cannot pin a nearly closed grid")
	other.position=a.GATE+Vector3(-1.5,0,-.1)
	check(a.gate_occupied(.9667),"a body actually in the remaining arc blocks closure")
	check(Rules.available(m.data,Rules.find_task(m.data,"escape")),"sprinting without a wedge is still possible")
	f.done.escape=true
	check(not Rules.available(m.data,Rules.find_task(m.data,"wedge")),"a late pull after reaching safety cannot consume another item")
	f.done.erase("escape")
	await reveal(w,a,visitor)
	w.c=null; w.map.queue_free()

func obstacle(parent: Node,at: Vector3,size: Vector3):
	var body=StaticBody3D.new(); parent.add_child(body); body.position=at
	var slab=CollisionShape3D.new(); slab.shape=BoxShape3D.new(); slab.shape.size=size
	body.add_child(slab)

func reveal(w,a,visitor):
	# The switch, not a voluntary glance, starts the current reveal. Exercise
	# the live actor's timed turn and swept movement, without a visual rig.
	var m=w.model
	var f=m.data.five_day
	var p=w.game.players[2]
	var other=w.game.players[1]
	w.targets.home_door=w.target
	m.connected_members={1:"host",2:"guest"}
	p.position=a.START+Vector3.RIGHT*4.; p.yaw=0.
	other.position=Vector3(-10,.5,-26)
	visitor.collision_layer=2; visitor.collision_mask=9; visitor.can_jump=false
	var hull=CollisionShape3D.new(); hull.shape=CapsuleShape3D.new()
	hull.shape.height=1.68; hull.shape.radius=.26; hull.position.y=.87
	visitor.add_child(hull); visitor.original_collider=hull
	obstacle(w.map,a.START+Vector3(2.,-.1,0.),Vector3(10.,.2,6.))
	obstacle(w.map,a.START+Vector3(2.,1.,0.),Vector3(.25,3.,3.))
	a.effect("D2-04","light",{"id":2})
	var row=f.world.actors.alley_figure
	var s=f.world.alley
	await physics_frame; await physics_frame
	a.tick(.016); w.public=m.public_view()
	check(s.lamps==1 and a.locked(w.public,2) and not a.locked(w.public,1),"only the switch operator is held from first light")
	a.face_runner(p,.5)
	check(is_zero_approx(p.yaw),"the dark interval does not spin the camera early")
	other.position=a.GATE+Vector3(2.,0.,-4.95)
	m.data.total_time=s.light_at+1.2
	a.tick(.016); a.move("alley_figure",visitor,row,.016)
	check(s.lamps==2 and row.phase=="wall","a teammate crossing the exit cannot trigger an early turn")
	m.data.total_time=s.light_at+2.41
	a.tick(.016); a.move("alley_figure",visitor,row,.016)
	w.public=m.public_view(); a.face_runner(p,.5)
	check(s.lamps==3 and row.phase=="turn" and absf(p.yaw-PI*.5)<.03,"third lamp reveals the figure even when the operator was facing away")
	m.data.total_time=row.turned_at+1.43
	a.move("alley_figure",visitor,row,.016)
	check(row.phase=="rush" and a.locked(m.data,2),"the turn is followed by a locked rush")
	var replacement=Operator.new(); w.map.add_child(replacement)
	replacement.position=a.GATE+Vector3(-9.,0.,1.5)
	w.game.players[2]=replacement; w.game.players[7]=p
	m.connected_members={1:"host",2:"replacement",7:"guest"}
	w.public=m.public_view()
	var projected=w.public.five_day.world.alley
	check(not projected.has("switch_owner") and projected.switched_by==7 and a.locked(w.public,7) and not a.locked(m.data,2),"reconnected operator alone is locked, without publishing the owner credential")
	for i in 36:
		m.data.total_time=row.rush_at+(i+1)/60.
		a.move("alley_figure",visitor,row,1./60.)
		await physics_frame
	check(row.phase=="rush" and row.target==7 and visitor.position.x>a.START.x+.2 and visitor.position.x<a.START.x+2.,"the rush advances but cannot pass through a solid wall")
	m.data.total_time=row.rush_at+2.61
	a.move("alley_figure",visitor,row,.016)
	check(row.phase=="pursuit" and not a.locked(m.data,7) and row.until>m.data.total_time,"a blocked rush releases controls before its first windup")
	check(m.data.dialogue_log.back().actor==7 and a.escape_witness(s)==7,"the operator gets the chase line and the eventual escape receipt, not the first peer")
	check(not a.guard("D2-04","escape",{}).is_empty(),"a released camera is not a safe return")
	a.effect("D2-04","escape",{"id":7})
	check(row.phase=="left" and s.switched_by==7 and not s.has("switch_owner"),"a finished chase retains the correct seat, not a reconnect credential")

	# Reuse of an old seat during the rush cannot make the newcomer speak.
	a.initialize("D2-04"); a.effect("D2-04","light",{"id":7})
	row=f.world.actors.alley_figure
	row.phase="rush"; row.rush_at=m.data.total_time
	var lines=m.data.dialogue_log.size()
	m.connected_members[7]="newcomer"
	a.move("alley_figure",visitor,row,.016)
	check(row.phase=="pursuit" and row.target==0 and m.data.dialogue_log.size()==lines,"missing operator releases immediately without borrowing a replacement's voice")
	check(a.escape_witness(f.world.alley)==1,"the nearest survivor can still finish an unclaimed team escape")
	var old=f.world.alley
	old.erase("switch_owner"); old.switched_by=7
	row.phase="rush"; row.target=7
	visitor.position=p.position+Vector3.FORWARD*1.8
	check(a.locked(m.data,7),"old unbound reveals retain their original target")
	a.move("alley_figure",visitor,row,.016)
	check(row.phase=="pursuit" and not a.locked(m.data,7),"near contact releases an unobstructed legacy rush without waiting for timeout")

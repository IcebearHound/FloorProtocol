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
	var path="user://qa-alley-stable-work-current.json"; legacy.save_path=path; legacy.save_game()
	var loaded=State.new()
	check(loaded.load_game(path),"actual saved unfinished alley work loads")
	check(is_equal_approx(loaded.data.five_day.holds.module.progress,.75),"load preserves connector progress")
	check(Rules.start_hold(loaded,"D2-04","module",context(loaded)).ok,"ordinary E resumes legacy work")
	check(not loaded.data.five_day.holds.module.has("skill_check"),"resume retires legacy needle")
	check(is_equal_approx(loaded.data.five_day.holds.module.progress,.75),"retiring needle does not restart work")
	Rules.hold_tick(loaded,.25,{1:context(loaded)})
	check(is_equal_approx(loaded.data.five_day.holds.module.progress,1),"resumed ordinary work advances")
	var malformed=model(); Rules.start_hold(malformed,"D2-04","module",context(malformed))
	Skill.ensure(malformed.data.five_day.holds.module,"a".repeat(64)); malformed.data.five_day.holds.module.skill_check.clock=INF
	check(not Rules.valid(malformed.data.five_day),"compatibility still rejects malformed retired needle")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await test_gate(m)
	print("ALLEY_STABLE_WORK checks=",checks," failures=",failures.size()," scope=rules_save_and_gate_fixture")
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
	var local=false
	var focus_blocked=false
	var pitch=0.
	var yaw=0.
class Street extends Node3D:
	var players={}
	var ui_block=false
	func clear_line(a: Vector3,b: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,9)).is_empty()
class Fixture extends RefCounted:
	const ORIGIN=Vector3.ZERO
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var model
	var c
	var map
	var game=Street.new()
	var actors={}
	var target
	func station_target(_station): return target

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
	var visitor=Operator.new(); w.map.add_child(visitor)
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
	p.position=a.PANEL+Vector3(1,-1,0); p.yaw=PI*.5
	other.position=Vector3(-10,.5,-26)
	check(not a.witnessed(),"a teammate still at home cannot trigger the actor's turn")
	p.position=a.GATE+Vector3(0,0,-1.3)
	check(a.witnessed(),"running from the cabinet starts the turn without a forced camera")
	visitor.position=a.START
	p.position=a.PANEL+Vector3(10.,-1.,0.)
	p.yaw=atan2(p.position.x-a.START.x,p.position.z-a.START.z)+deg_to_rad(45.)
	check(a.witnessed(),"clear oblique view outside the old cabinet bounds")
	p.focus_blocked=true
	check(not a.witnessed(),"no visual trigger from an open remote menu")
	p.focus_blocked=false
	var wall=StaticBody3D.new(); w.map.add_child(wall)
	wall.position=p.position.lerp(a.START,.5)+Vector3.UP
	var slab=CollisionShape3D.new(); slab.shape=BoxShape3D.new(); slab.shape.size=Vector3(.25,3,3)
	wall.add_child(slab)
	await physics_frame; await physics_frame
	check(not a.witnessed(),"a solid wall still blocks both face and torso")
	p.position=a.GATE+Vector3(2.,0.,-4.95); p.yaw=PI
	check(a.witnessed(),"running along either side starts a turn sooner")
	p.position=a.GATE+Vector3(-9.,0.,1.5)
	check(not a.witnessed(),"the far side of the shop is not the exit lane")
	w.c=null; w.map.queue_free()

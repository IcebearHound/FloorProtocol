extends SceneTree
## Original rod/pin resources, real pressure/hold/effect/save logic, tiny stage.
## No main scene, image rendering, medical module, audio or ENet simulation.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Assets=preload("res://scripts/campaign/five_day_assets.gd")
const Hatch=preload("res://scripts/campaign/five_day_hatch_struggle.gd")
class Player extends Node3D:
	var peer_id=1
	var health=100.0
	var downed=false
	var hidden=false
	var traversing=false
class Game extends RefCounted:
	var authority=true
	var players={}
class Layout extends RefCounted:
	static func in_bathroom(_c,_at) -> bool: return true
class Reach extends RefCounted:
	static func accessible(_p,_target,_distance=2.1) -> bool: return true
class Vitals extends RefCounted:
	func damage(p,amount,_who="",hit={}):
		assert(hit.kind=="hatch")
		p.health-=amount
class Context extends RefCounted:
	var model=State.new()
	var public={}
	var game=Game.new()
	var Layout
	var Reach
	var vitals=Vitals.new()
	var ready_peers=[]
	var member_tokens={1:"a".repeat(64)}
	var ORIGIN=Vector3.ZERO
	var map: Node3D
	var targets={}
	func remember_members(): pass
class Reserve extends RefCounted:
	var goods={"parts":2}
	func state() -> Dictionary: return {"goods":goods}
class World extends RefCounted:
	var c
	var Rules
	var Assets
	var root: Node3D
	var underground={}
	var preparation={"reserve":Reserve.new()}
	func anchor(key,title,at,approach):
		var node=Area3D.new(); node.name=key; node.position=at; node.set_meta("title",title); node.set_meta("approach",approach); root.add_child(node); c.targets[key]=node
		var sensor=CollisionShape3D.new(); sensor.shape=BoxShape3D.new(); node.add_child(sensor)
var c=Context.new()
var w=World.new()
var h=Hatch.new()
var p=Player.new()
var checks=0
var failures=[]
class Probe extends Node3D:
	var changed=false
	func _ready(): set_notify_transform(true)
	func _notification(what):
		if what==NOTIFICATION_TRANSFORM_CHANGED: changed=true
func _initialize():
	create_timer(25).timeout.connect(func(): print("HATCH_BAR_DEFORMATION watchdog"); quit(2))
	call_deferred("run")
func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func sync_visuals(): c.public=c.model.public_view(); h.visuals()
func hold(task_id: String) -> Dictionary:
	var task=Rules.find_task(c.model.data,task_id); var who={"id":1,"online":[1],"station":task.station,"token":c.member_tokens[1],"pressure_held":true}
	var result=Rules.start_hold(c.model,"D5-06",task_id,who)
	if not result.ok: return result
	for i in ceili(float(task.seconds)/.25):
		var held=who.duplicate(); held.task=task_id; held.held=true; Rules.hold_tick(c.model,.25,{1:held})
	result=Rules.act(c.model,"D5-06",task_id,who)
	if result.ok: h.effect(task_id,who)
	return result
func root_vertices() -> Array:
	var result=[]
	for surface in h.bar_mesh.surfaces:
		var rendered=surface.node.bake_mesh_from_current_blend_shape_mix()
		for index in rendered.get_surface_count():
			for vertex in rendered.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]: result.append(surface.transform*vertex*surface.scale)
	return result
func end_vertices(points: Array) -> Array: return points.filter(func(v): return absf(absf(v.y)-.55)<.0002)
func run():
	w.c=c; w.Rules=Rules; w.Assets=Assets; c.Layout=Layout; c.Reach=Reach
	w.root=Node3D.new(); root.add_child(w.root); root.add_child(p); c.game.players={1:p}
	c.map=Node3D.new(); root.add_child(c.map)
	var entries=Node3D.new(); entries.name="Entrances"; c.map.add_child(entries)
	var entry=Node3D.new(); entry.name="A02_Bathroom"; entries.add_child(entry); entry.set_meta("shaft_center",Vector3.ZERO)
	var cover=Node3D.new(); c.map.add_child(cover); w.underground.cover=cover
	var plank=MeshInstance3D.new(); plank.name="WoodenPanelThickness"; plank.mesh=BoxMesh.new()
	plank.mesh.size=Vector3(1.10,.055,1.10); cover.add_child(plank)
	var old_lock=Assets.instantiate("hatch_lock_corroded"); old_lock.name="HatchFitting2"; cover.add_child(old_lock)
	w.underground.lock_fittings=[null,null,old_lock]
	var fixed_lock_base: Node3D=old_lock.get_node("LatchBase")
	var loaded_lock_pin: Node3D=old_lock.get_node("SlidingPin")
	var fixed_lock_rest=fixed_lock_base.transform; var lock_pin_rest=loaded_lock_pin.transform
	var untouched=Assets.instantiate("hatch_brace_pipe")
	var untouched_mesh=untouched.find_children("*","MeshInstance3D",true,false)[0].mesh
	var source_vertices=untouched_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].duplicate()
	var source_material=untouched_mesh.surface_get_material(0)
	c.model.begin_five_day(84512); Rules.enter(c.model,"D5-06"); c.model.data.five_day["world"]={}; c.public=c.model.public_view()
	h.setup(w)
	var pending=c.public
	c.public=pending.duplicate(true); c.public.five_day.event="D5-02"
	h.visuals()
	check(h.rod.visible and h.rod.position==c.targets.five_final_bar.position and h.fittings.stem.visible,"red bar waits in its rack during the earlier survey")
	check(h.pin_visual.visible and h.rod_supports.visible and h.rod_rack.visible and not c.targets.five_final_pin.collision_layer and not c.targets.five_final_bar.collision_layer,"installed hardware does not steal early input")
	var shoes=h.fittings.pads
	check(shoes.all(func(row):return row.shoe.is_visible_in_tree() and cover.is_ancestor_of(row.shoe) and row.lamp.emission_energy_multiplier==0.) and h.fittings.latch.is_visible_in_tree(),"unlit pedals and closed catch stay on the wood")
	var probes=[]
	for part in [h.rod,h.sliding_pin,h.handle,h.fittings.stem]:
		var probe=Probe.new(); part.add_child(probe); probe.force_update_transform()
		probe.changed=false; probes.append(probe)
	loaded_lock_pin.position.x+=.04
	var axial=loaded_lock_pin.position
	h.visuals()
	for probe in probes: probe.force_update_transform()
	check(probes.all(func(probe):return not probe.changed) and loaded_lock_pin.position==axial,"parked hardware stays still and lets the earlier pin slide")
	loaded_lock_pin.transform=lock_pin_rest
	c.public=pending; h.initialize(); sync_visuals()
	var fixed_seats=h.rod_supports
	var fixed_seat_pose=fixed_seats.transform
	check(fixed_seats.visible and fixed_seats.get_parent()==w.root and fixed_seats.get_child_count()==2 and fixed_seats.find_children("*","CollisionObject3D",true,false).is_empty(),"two stationary original-frame sockets do not add collision or move with cover")
	var pickup=c.targets.five_final_bar
	var reach=pickup.get_child(0).shape.size
	check(pickup.position.is_equal_approx(h.rod.position) and reach.x*.5<.18 and reach.y*.5>.18+.12,"the red sleeve stays inside the pickup column while lifting, clear of the spare")
	var stock=root_vertices(); var ends=end_vertices(stock)
	check(stock.size()>source_vertices.size() and stock.any(func(v): return absf(v.y)<.1),"original two-ring pipe receives real mid-span geometry")
	check(ends.size()>0 and stock.all(func(v): return absf(v.y)<=.5501 and absf(v.x)<=.0326 and absf(v.z)<=.0326),"original exported offset is centered into actual 1.1m fitted rod")
	check(h.bar_mesh.surfaces[0].node.mesh.surface_get_material(0)==source_material,"indexed original rod material is retained")
	check(h.bar_mesh.surfaces[0].node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV].size()==stock.size(),"subdivision retains interpolated original texture coordinates")
	check(not h.pin_visual.is_ancestor_of(h.rod) and h.rod.get_meta("asset_source","")=="urban/pipe","actual indexed rod is reused as separate carried/installed prop")
	check(hold("press").ok and h.state().stop,"real press hold produces existing single-player stop")
	check(hold("bar").ok and h.state().bar=="carried","real take-bar hold retains original holder identity")
	sync_visuals(); check(root_vertices()==stock,"carried rod remains unbent")
	var before_pin=h.sliding_pin.position.x
	c.model.data.five_day.holds.pin={"actor":1,"station":"hatch_pin","progress":1.5}; sync_visuals()
	check(h.sliding_pin.position.x<before_pin and h.sliding_pin.position.x>h.sliding_pose.origin.x,"actual SlidingPin moves progressively during existing three-second hold")
	c.model.data.five_day.holds.erase("pin")
	check(hold("pin").ok and h.state().bar=="wedged" and h.state().grabbed,"real pin hold/effect still creates wedge and mandatory grab")
	check(w.preparation.reserve.goods.parts==1 and h.state().pin_spent and p.health==82,"existing final pin consumes once and preserves bite damage")
	var f=c.model.data.five_day
	f.grace=0
	for i in 20: Rules.tick(c.model,.25,[1],0); h.update_load(.25)
	var mesh_before=h.bar_mesh.surfaces[0].node.mesh
	var low_bend=h.state().bar_bend; sync_visuals()
	check(mesh_before==h.bar_mesh.surfaces[0].node.mesh and mesh_before.get_blend_shape_count()==1,"pressure changes the mesh weight, not its RID")
	check(low_bend>0 and low_bend<.08,"real rising pressure progressively bends installed mid-span")
	var bent=root_vertices()
	check(end_vertices(bent)==ends and fixed_seats.transform==fixed_seat_pose,"both fixed support endpoints stay seated while center bows and cover flexes")
	var worst=0.
	for i in stock.size():
		var z=clampf(stock[i].y/.55,-1.,1.)
		var bow=h.bar_mesh.last_bend*(1.-z*z)*(1.-z*z)
		worst=maxf(worst,bent[i].distance_to(stock[i]+Vector3.RIGHT*bow))
	check(worst<.00005,"all effective vertices match the old analytic deflection to 50 microns")
	check(bent.any(func(v): return absf(v.y)<.1 and v.x>.04),"actual mesh center rises under below-cover load")
	var fixed_base: MeshInstance3D=h.pin_visual.get_node("LatchBase")
	var contact: AABB=h.pin_visual.transform*fixed_base.transform*fixed_base.mesh.get_aabb()
	check(h.pin_visual.get_parent()==cover and is_equal_approx(contact.position.y,plank.mesh.get_aabb().end.y),"final mounting plate stays flush with the moving plank")
	check(h.sliding_pin.rotation.z>h.sliding_pose.basis.get_euler().z,"the movable final pin visibly strains under pressure")
	check(fixed_lock_base.transform==fixed_lock_rest and loaded_lock_pin.transform!=lock_pin_rest,"only the corroded fitting's inner pin responds to load")
	check(untouched_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==source_vertices,"shared indexed source mesh is never mutated")
	for i in 20: Rules.tick(c.model,.25,[1],0); h.update_load(.25)
	check(h.state().bar_bend>low_bend,"greater real pressure leaves a greater persistent bow")
	var held_bend=h.state().bar_bend; f.pressure=0
	for i in 4: h.update_load(.25)
	check(h.state().bar_bend>=held_bend,"releasing load cannot straighten plastically bent rod")
	var frozen=h.state().duplicate(true); c.game.authority=false; h.tick(.25)
	check(h.state()==frozen,"client visuals cannot mutate authoritative bend state")
	c.game.authority=true
	h.state().escape.phase=3; h.state().escape.ready=true; h.state().escape.beat="free"; h.state().escape.clock=0.
	check(hold("release").ok and h.state().released,"existing release effect still transfers actual injury")
	var handle_before=h.handle.transform
	f.holds.latch={"actor":1,"station":"hatch","progress":1.5}; sync_visuals()
	check(h.handle.transform!=handle_before,"existing latch hold progressively turns physical final catch")
	f.holds.erase("latch")
	check(hold("latch").ok and c.model.data.five_day.event=="D5-07" and h.state().latched,"real latch hold preserves fixed state and advances to care")
	var parts=w.preparation.reserve.goods.parts
	for i in 28: h.tick(.25)
	sync_visuals(); var retained=h.state().bar_bend; var retained_mesh=root_vertices()
	check(retained>=held_bend and h.rod.visible and fixed_seats.visible and is_equal_approx(h.rod.rotation.z,PI/2),"visible bowed rod remains seated after transition and diminishing knocks")
	check(w.preparation.reserve.goods.parts==parts,"post-latch knocks do not create recurring material consumption")
	for i in 80: h.tick(.25)
	sync_visuals()
	check(h.state().bar_bend==retained and root_vertices()==retained_mesh,"after finite two knocks geometry stays stable without repeating repairs")
	check(c.model.valid(c.model.data),"optional bend/strain fields pass production save validator")
	var path="user://qa-hatch-bar-deformation.json"; var loaded=State.new()
	check(c.model.save_game(path) and loaded.load_game(path),"actual save/load retains deformed rod and lock state")
	c.model.data=loaded.data; sync_visuals()
	check(is_equal_approx(h.state().bar_bend,retained) and root_vertices()==retained_mesh,"JSON reconstruction restores same settled mesh")
	var old=h.state().duplicate(true)
	for key in ["bar_bend","lock_strain","load_seconds","settle_seconds"]: old.erase(key)
	check(Hatch.valid(old),"old struggle saves without deformation fields remain accepted")
	c.model.data.five_day.world.hatch_struggle=old; sync_visuals()
	check(h.rod.visible and root_vertices().any(func(v): return absf(v.y)<.1 and v.x>.07),"legacy latched state restores visible residual bow without new mandatory fields")
	for value in [-.01,.141,NAN,INF,"bent"]:
		var bad=old.duplicate(true); bad.bar_bend=value; check(not Hatch.valid(bad),"validator rejects invalid optional bend: "+str(value))
	var bad_strain=old.duplicate(true); bad_strain.lock_strain=1.1
	check(not Hatch.valid(bad_strain),"validator rejects impossible lock strain")
	var at_rest=h.rod.position
	c.public.five_day.event="E-01"; c.public.five_day.done={"open":true}
	h.visuals(.18)
	check(h.rod.visible and h.rod.position!=at_rest and h.rod.position!=pickup.position,"unlock lifts the same bent bar toward the rack")
	h.visuals(.4)
	check(h.rod.position.is_equal_approx(pickup.position) and h.pin_visual.visible and h.fittings.latch.is_visible_in_tree(),"fitted sockets and latch stay after stow")
	var attached_pin=h.pin_visual
	h.restore()
	check(loaded_lock_pin.transform==lock_pin_rest,"runtime reset returns the corroded pin to its unloaded pose")
	await process_frame
	check(not is_instance_valid(attached_pin),"reset removes the final pin from the persistent hinge")
	untouched.free(); p.free(); w.root.free(); c.map.free()
	print("HATCH_BAR_DEFORMATION ",checks," checks ",failures.size()," failures; original meshes, no rendered-world claim")
	quit(0 if failures.is_empty() else 1)

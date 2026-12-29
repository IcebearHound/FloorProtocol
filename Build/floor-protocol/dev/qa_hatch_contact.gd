extends SceneTree
## Exercise the post-animation contacts against every selectable resident,
## including short arms, grouped fingers and independent fingers.
const Contact=preload("res://scripts/campaign/hatch_contact.gd")
const PIN=Vector3(-.10,.22,-.17)
class Resident extends Node3D:
	var avatar
	var equipment: SkeletonModifier3D
	var game={"campaign":null,"state":{}}
	var inventory={"equipped":"hatch_bar"}
	var local=false
	var held_item=preload("res://scripts/held_item_state.gd").new()
	var perch=preload("res://scripts/campaign/shoulder_pose.gd").new()
	var crouching=false
	var traversing=false
	var hidden=false
	var captured=false
	func carrying_cargo(): return false

var failed=0
var checks=0
var label=""
var worst=0.
var max_brace=0.
var sample={}
func _initialize(): call_deferred("run")
func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label," ",what)
func capture(eq):
	var arm=eq.chains.right
	var other=eq.chains.left
	sample={"wrist":eq.world_pose(arm.hand).origin,"elbow":eq.world_pose(arm.forearm).origin,
		"brace":eq.world_pose(other.hand).origin,"foot":eq.world_pose(other.foot).origin}

func run():
	var pool=preload("res://scripts/cast.gd").employees()
	var gap=Node3D.new(); root.add_child(gap); gap.position=Vector3(-.3,0,.50)
	var grip=Node3D.new(); root.add_child(grip)
	var fingers=preload("res://scripts/campaign/hatch_grasp.gd").new(); fingers.build(grip)
	var wound=Node3D.new(); root.add_child(wound)
	var dressing=Node3D.new(); root.add_child(dressing)
	var surfaces={"w":{"hatch_struggle":{"fittings":{"split":gap}}},"grip":grip,"fingers":fingers,"forearm":wound,"dressing":dressing}
	for i in pool.size():
		label=pool[i].key
		var p=Resident.new(); root.add_child(p)
		p.position=PIN+Vector3(.37+i%5*.15,-.22,.18); p.rotation.y=i*.4
		p.held_item.current="hatch_bar"
		var a=preload("res://scripts/staff_avatar.gd").new(); p.add_child(a); p.avatar=a
		a.build(false,3,label); a.set_process(false); a.animation.pause()
		a.animation.play("motion/hatch_trapped"); a.animation.pause(); a.animation.seek(.4,true)
		var eq=preload("res://scripts/actor_equipment.gd").new()
		p.equipment=eq
		a.skeleton.add_child(eq); eq.build(p,a.skeleton)
		var bag=preload("res://scripts/carried_backpack.gd").new()
		bag.player=p; p.add_child(bag)
		var contact=Contact.new(); contact.attach(eq,surfaces)
		a.skeleton.skeleton_updated.connect(capture.bind(eq))
		var start=p.transform
		var path=[]
		for phase in 4:
			sample={}
			contact.update(PIN,0.,true,{"phase":mini(2,phase),"progress":1.5 if phase==3 else 0.},phase)
			a.animation.advance(.01)
			await process_frame; await process_frame
			if sample.is_empty(): check(false,"no final pose"); break
			var anchor=sample.elbow.lerp(sample.wrist,.62)
			check(grip.global_position.distance_to(anchor)<.001 and grip.global_basis.y.dot((sample.wrist-sample.elbow).normalized())>.999,"claw crosses the final forearm")
			check(fingers.limb.to_global(Vector3(.1,0,0)).distance_to(gap.global_position)<.001,"rooted in opening")
			check(eq.current_item=="" and p.transform==start,"no duplicate bar or collider movement")
			check(bag.global_basis.y.y<.7 and bag.global_position.distance_to(grip.global_position)<.98,"pack on the flexed torso")
			check(absf(sample.foot.y-.088)<.012,"planted foot")
			var frame=Basis.looking_at((p.position-PIN).slide(Vector3.UP).normalized())
			var target=PIN+frame*Vector3(-.062-contact.pull.x,.028+contact.pull.y,.005-contact.pull.z)
			var brace=sample.brace.distance_to(PIN+frame*Vector3(.465,-.13,-.35))
			max_brace=maxf(max_brace,brace)
			check(brace<.035,"bracing hand %.4f"%brace)
			var error=sample.wrist.distance_to(target)
			worst=maxf(error,worst)
			check(error<.035,"release target %.4f"%error)
			path.append(sample.wrist)
		check(path.size()==4 and path[1].distance_to(path[0])>.08 and path[2].y-path[1].y>.06 and path[2].distance_to(path[3])>.12,"three distinct movements")
		p.held_item.current="none"; p.inventory.equipped=""; a.locomotion="injured_guard"
		a.animation.play("motion/injured_guard"); a.animation.pause(); a.animation.seek(.4,true)
		for clock in [5.,5.5]:
			contact.update(PIN,0.,false,{},clock)
			a.animation.advance(.01); await process_frame; await process_frame
		check(not contact.at_cover() and sample.wrist.distance_to(sample.brace)<.14 and sample.wrist.y>.96,"protects the arm after release")
		check(wound.global_position.distance_to(sample.elbow.lerp(sample.wrist,.62))<.001,"mark follows wrist")
		contact.detach()
		check(eq.hatch_contact==null,"reset removes modifier")
		p.queue_free(); await process_frame
	print("HATCH_CONTACT rigs=",pool.size()," checks=",checks," failures=",failed," max_error=",worst," max_brace=",max_brace)
	quit(int(failed>0))

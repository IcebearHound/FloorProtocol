extends SceneTree
## Only eight source seat meshes and pure identity rules. No map/main scene.
const Ride=preload("res://scripts/campaign/five_day_train_ride.gd")
var checks=0
var failures=0
class Arms extends RefCounted:
	func conceal(): pass
class Avatar extends Node3D:
	var locomotion="idle"
	var moving=false
	var skeleton=null
	func play_action(_action: String,_duration: float): pass
class Passenger extends CharacterBody3D:
	var peer_id=1
	var avatar=Avatar.new()
	var camera=Camera3D.new()
	var local=true
	var target_pos=Vector3.ZERO
	var last_safe=Vector3.ZERO
	var grounded=false
	var crouching=false
	var traversing=false
	var yaw=0.0
	var pitch=0.0
	var study=preload("res://scripts/campaign/eye_focus.gd").new()
	var free_look_presented=false
	var arm_motion=Arms.new()
	var equipment=null # this fixture covers the seat before the skin is bound
	var lamp=OmniLight3D.new()
	func _init(): add_child(avatar); add_child(camera); add_child(lamp); collision_mask=9
class Game extends RefCounted:
	var players={}
class Context extends RefCounted:
	var public={}
	var ORIGIN=Vector3.ZERO
	var game=Game.new()
	var member_tokens={}
class Evacuation extends RefCounted:
	var c=Context.new()
	var train_frame=Node3D.new()
	var staff=[]
	func identity(_view: Dictionary,id: int) -> String: return str(c.member_tokens.get(id,""))
func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func _initialize(): call_deferred("run")
func run():
	for count in range(1,9):
		var tokens=[]
		for i in count: tokens.append(str(i).sha256_text())
		var assigned=Ride.allocate({},tokens)
		check(assigned.size()==count and assigned.values().all(func(slot):return assigned.values().count(slot)==1),"unique original-identity seats for "+str(count)+" passengers")
		var changed=tokens.duplicate(); changed.reverse()
		check(Ride.allocate(assigned,changed)==assigned,"reorder/new peer IDs retain saved seats for "+str(count)+" passengers")
	var token="patient".sha256_text(); var other="helper".sha256_text()
	check(Ride.valid({}),"legacy evacuation save remains accepted")
	check(Ride.valid({"seats":{token:0,other:1},"ride_seconds":5,"card_return":{"token":token,"from":other,"returned":true}}),"returned card preserves original patient and donor")
	check(not Ride.valid({"seats":{token:0,other:0}}),"duplicate seat rejected")
	check(not Ride.valid({"seats":{token:8}}),"ninth seat rejected")
	check(not Ride.valid({"ride_seconds":4,"card_return":{"token":token,"from":"medic","returned":true}}),"premature card return rejected")
	var distant="distant".sha256_text()
	check(Ride.nearest_donor({token:0,distant:1,other:2},token,[token,distant,other],[{"point":Vector3.ZERO},{"point":Vector3(4,0,0)},{"point":Vector3(.8,0,0)}])==other,"actual closest seated passenger returns patient card regardless of manifest order")
	check(Ride.nearest_donor({token:0},token,[token],[{"point":Vector3.ZERO}])=="medic","solo patient receives original card from existing medic")
	var packed=load("res://huaiyin_v6/map/prefabs/metro_connected.tscn") as PackedScene
	var scene=packed.get_state(); var measured=[]
	var source=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(17.873428,-11.47328,79.89))
	var rotation=Basis(Vector3.UP,PI)
	var relocation=Transform3D(rotation,Vector3(-11,-.16,-60.9)-rotation*Vector3(77.78607,-.15999985,63.71))
	# Match the existing metro connection and v8 native train relocation.
	var frame=Node3D.new(); root.add_child(frame)
	for i in scene.get_node_count():
		var name=str(scene.get_node_name(i))
		if not name.begins_with("seats"): continue
		var mesh=MeshInstance3D.new(); frame.add_child(mesh)
		var transform=Transform3D.IDENTITY
		for j in scene.get_node_property_count(i):
			var key=str(scene.get_node_property_name(i,j)); var value=scene.get_node_property_value(i,j)
			if key=="mesh": mesh.mesh=value
			if key=="transform": transform=value
		mesh.transform=relocation*source*transform; mesh.position+=Vector3(-5.7977-17,0,4.0958)
		var cushion=Ride.cushion_surface(mesh,-10.00145,Vector3.ZERO)
		print("SOURCE_CUSHION ",name," ",cushion)
		check(not cushion.is_empty(),"actual native cushion measured: "+name)
		if not cushion.is_empty(): measured.append(cushion.point)
	check(measured.size()==8,"all eight actual native seats have usable horizontal cushions")
	for i in measured.size():
		check(measured.all(func(point):return point==measured[i] or point.distance_to(measured[i])>.65),"actual seat spacing clears passenger body: "+str(i))
	var evacuation=Evacuation.new(); root.add_child(evacuation.train_frame)
	var ride=Ride.new(); ride._evac=weakref(evacuation)
	for point in measured: ride.seats.append({"point":Vector3(point.x,-10.00145,point.z),"yaw":0.0})
	var original=Passenger.new(); root.add_child(original); evacuation.c.game.players[1]=original; evacuation.c.member_tokens[1]=token
	var s={"boarded":true,"arrived":false,"ride_seconds":2.5,"seats":{token:0},"medical":{"token":token,"time":60,"part":"前臂","used":["密封敷料"]},"card_return":{"token":token,"from":"medic","returned":false}}
	evacuation.c.public={"stage":"home","five_day":{"event":"E-02","injury":{"token":token},"world":{"evacuation":s}}}
	check(ride.pose(original) and original.avatar.locomotion=="seated" and original.position==ride.point(0,2.5) and is_equal_approx(original.camera.position.y,1.04),"normal boarded pose sits on measured cushion with original low camera")
	s.ride_seconds=10.0; ride.pose(original)
	check(original.position==ride.point(0,10) and original.collision_mask==0,"seated original moves with current carriage instead of standing at entry")
	var replacement=Passenger.new(); replacement.peer_id=42; root.add_child(replacement)
	evacuation.c.game.players.erase(1); evacuation.c.member_tokens.erase(1); evacuation.c.game.players[42]=replacement; evacuation.c.member_tokens[42]=token
	check(ride.slot(evacuation.c.public,42)==0 and ride.pose(replacement) and replacement.position==ride.point(0,10),"same original identity with new peer ID resumes same measured cushion")
	var medical_card=preload("res://scripts/campaign/five_day_medical_card.gd").new(); medical_card.setup(frame)
	var paper=medical_card.paper; ride.card=paper; ride.medical_card=medical_card; ride.card_label=medical_card.record_label
	var medic=Avatar.new(); evacuation.train_frame.add_child(medic); evacuation.staff=[Avatar.new(),medic]
	s.ride_seconds=2.5; ride.visuals()
	check(ride.offered and paper.get_parent()==evacuation.train_frame and is_instance_valid(ride.card_label) and ride.card_label==medical_card.record_label,"automatic medic offer moves original hospital paper with same printed face")
	s.ride_seconds=6.0; s.card_return.returned=true; ride.visuals()
	check(paper.global_position.distance_to(replacement.global_position)<1.1 and ride.card_label.text.contains("01 : 00") and medical_card.record==s.medical,"automatic completed offer places exact card beside original patient with actual record time")
	var old_fov=replacement.camera.fov
	# Release during a latched close look, not after restoring it by hand.
	replacement.study.plain=old_fov
	replacement.study.held=true
	replacement.study.latched=true
	replacement.study.phase=1.
	replacement.study.projected=32.
	replacement.camera.fov=32.
	s.arrived=true; ride.pose(replacement)
	check(is_equal_approx(replacement.camera.fov,old_fov) and not replacement.study.held and not replacement.study.latched,"control returns to the original lens even if focus remained latched")
	check(not replacement.traversing and replacement.collision_mask==9 and replacement.camera.position.y==0,"arrival releases saved collision mask and original camera transform")
	medical_card.place("care",frame,Vector3.ZERO); ride.visuals()
	check(medical_card.record_label.visible and medical_card.paper.visible,"inactive train presentation cannot hide shared hospital/Day5 printed record face")
	ride.restore(); original.queue_free(); replacement.queue_free(); evacuation.staff[0].free(); evacuation.train_frame.queue_free(); frame.queue_free()
	print("LATE_TRAIN_RIDE_GUARDS ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)

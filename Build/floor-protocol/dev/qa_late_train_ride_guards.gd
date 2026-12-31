extends SceneTree
## Source cushions, seated/standing transitions and passenger identities.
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
	var downed=false
	var captured=false
	var revive_target=0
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
	var model={}
	var ORIGIN=Vector3.ZERO
	var game=Game.new()
	var member_tokens={}
class Evacuation extends RefCounted:
	var c=Context.new()
	var ride
	func state() -> Dictionary: return c.public.five_day.world.evacuation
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
	check(not Ride.valid({"seats":{token:Ride.PLACES}}),"out-of-carriage slot rejected")
	check(not Ride.valid({"ride_seconds":4,"card_return":{"token":token,"from":"medic","returned":true}}),"premature card return rejected")
	var distant="distant".sha256_text()
	check(Ride.nearest_donor({token:0,distant:1,other:2},token,[token,distant,other],[{"point":Vector3.ZERO},{"point":Vector3(4,0,0)},{"point":Vector3(.8,0,0)}])==other,"actual closest seated passenger returns patient card regardless of manifest order")
	check(Ride.nearest_donor({token:0},token,[token],[{"point":Vector3.ZERO}])=="medic","solo patient receives original card from existing medic")
	var palm={"palms":{"right":{"page_edges":[Vector2i(0,1)]}}}
	var slope=PackedVector3Array([Vector3(-.04,.04,0),Vector3(-.04,.02,-.106)])
	check(is_equal_approx(Ride.Handoff.Page.support(palm,slope,Ride.Handoff.CORNER),.03),"paper meets the edge halfway between cuff and finger, not the lower endpoint")
	var packed=load("res://huaiyin_v6/map/prefabs/metro_connected.tscn") as PackedScene
	var scene=packed.get_state(); var measured=[]
	var source=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(17.873428,-11.47328,79.89))
	var rotation=Basis(Vector3.UP,PI)
	var relocation=Transform3D(rotation,Vector3(-11,-.16,-60.9)-rotation*Vector3(77.78607,-.15999985,63.71))
	# Match the existing metro connection and v8 native train relocation.
	var frame=Node3D.new(); root.add_child(frame)
	var center:=Vector3.ZERO
	var benches=[]
	for i in scene.get_node_count():
		var name=str(scene.get_node_name(i))
		if not name.begins_with("seats") and name!="subway_car": continue
		var mesh=MeshInstance3D.new(); frame.add_child(mesh)
		mesh.name=name
		var transform=Transform3D.IDENTITY
		for j in scene.get_node_property_count(i):
			var key=str(scene.get_node_property_name(i,j)); var value=scene.get_node_property_value(i,j)
			if key=="mesh": mesh.mesh=value
			if key=="transform": transform=value
		mesh.transform=relocation*source*transform; mesh.position+=Vector3(-5.7977-17,0,4.0958)
		if name=="subway_car": center=(mesh.transform*mesh.get_aabb()).get_center()
		else: benches.append(mesh)
	for mesh in benches:
		var seat=Ride.seat_for(mesh,-10.00145,Vector3.ZERO,center)
		print("SOURCE_CUSHION ",mesh.name," ",seat)
		check(not seat.is_empty(),"actual native cushion measured: "+str(mesh.name))
		if seat.is_empty(): continue
		var front:=Vector3.FORWARD.rotated(Vector3.UP,seat.yaw)
		check(absf(front.x)<.001 and (center.z-seat.point.z)*front.z>1.,"hips point directly across the aisle: "+seat.source)
		check(absf(seat.cushion.y-seat.point.y-.443)<.008,"upper upholstery, not the lower shell: "+seat.source)
		if (mesh.transform*mesh.get_aabb()).size.x>3.:
			check(absf(seat.point.x-(mesh.transform*mesh.get_aabb()).get_center().x)>.7,"elbow and card clear the divider: "+seat.source)
		measured.append(seat)
	check(measured.size()==8,"all eight actual native seats have usable horizontal cushions")
	measured=Ride.places(measured)
	check(measured.size()==32,"four long benches of six and four short benches of two")
	for i in measured.size():
		check(measured.all(func(seat):return seat==measured[i] or seat.point.distance_to(measured[i].point)>.65),"actual seat spacing clears passenger body: "+str(i))
	var evacuation=Evacuation.new(); root.add_child(evacuation.train_frame)
	var ride=Ride.new(); ride._evac=weakref(evacuation)
	ride.seats=measured
	var original=Passenger.new(); root.add_child(original); evacuation.c.game.players[1]=original; evacuation.c.member_tokens[1]=token
	var s={"boarded":true,"arrived":false,"ride_seconds":2.5,"seats":{token:0},"medical":{"token":token,"time":60,"part":"前臂","used":["密封敷料"]},"card_return":{"token":token,"from":"medic","returned":false}}
	evacuation.c.public={"stage":"home","five_day":{"event":"E-02","injury":{"token":token},"world":{"evacuation":s}}}
	check(ride.pose(original) and original.avatar.locomotion=="seated" and original.position==ride.point(0,2.5) and is_equal_approx(original.camera.position.y,Ride.Seat.EYE),"normal boarded pose sits on measured cushion at seated eye height")
	var facing=original.basis
	original.yaw+=1.32; original.pitch=-1.4; ride.pose(original)
	check(original.basis.is_equal_approx(facing) and original.camera.position.y>1.18 and original.camera.position.z<-.05,"looking down and aside cannot rotate the hips or sink the lens into the shirt")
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
	evacuation.ride=ride
	evacuation.c.model={"data":evacuation.c.public}
	s.manifest={token:true,other:true}
	s.seats[other]=1
	original.local=false
	evacuation.c.game.players[1]=original
	evacuation.c.member_tokens[1]=other
	var aisle=ride.aisle
	aisle.center=ride.seats[0].point-Vector3(0.,0.,1.42)
	aisle.floor_area=Rect2(-10.,-1.4,20.,2.8)
	aisle.benches.append(Rect2(-2.,.79,4.,1.1))
	aisle.poles.append(Vector2(1.,0.))
	check(aisle.move(Vector2.ZERO,Vector2(3.,0.)).x<.72 and aisle.move(Vector2.ZERO,Vector2(0.,3.)).y<.79,"a slow frame cannot tunnel through a post or seat")
	check(aisle.move(Vector2(0.,-.65),Vector2(12.,0.)).x==10.,"open aisle reaches but never crosses the end wall")
	s.ride_seconds=2.5; s.card_return.returned=false
	for i in 7:
		aisle.accept(evacuation,42,Vector2(.35,0.),0.)
		aisle.tick(evacuation,s,.08)
	ride.visuals()
	check(replacement.avatar.locomotion=="walk" and is_equal_approx(replacement.camera.position.y,1.64) and not paper.visible and not s.card_return.returned,"movement during the exchange stands up without prematurely advancing the story")
	check(original.avatar.locomotion=="seated" and original.position==ride.point(1,2.5) and not s.walkers.has(other),"a teammate stays on their own cushion while the patient walks")
	s.ride_seconds=6.; s.card_return.returned=true
	ride.visuals()
	check(not paper.visible and medical_card.record==s.medical,"the exchange stays stowed and keeps the same medical record")
	var saved=JSON.parse_string(JSON.stringify(s))
	check(Ride.valid(saved) and saved.walkers.has(token),"walking state survives a JSON save under the original identity")
	saved.walkers[token].x=89.
	check(not Ride.valid(saved),"off-car save rejected")
	ride.release(replacement)
	evacuation.c.game.players.erase(42); evacuation.c.member_tokens.erase(42)
	replacement.peer_id=43; evacuation.c.game.players[43]=replacement; evacuation.c.member_tokens[43]=token
	var held=replacement.position
	replacement.position=Vector3.ZERO
	check(ride.pose(replacement) and replacement.position.is_equal_approx(held),"walking passenger resumes in the aisle after a peer ID change")
	aisle.tick(evacuation,s,.25)
	s.ride_seconds=9.
	ride.visuals()
	check(replacement.position.is_equal_approx(held+Vector3.RIGHT*(Ride.Departure.displacement(9.)-Ride.Departure.displacement(6.))),"stale input stops; the passenger travels only with the train")
	check(ride.action(replacement,s)==0,"the vacated place is still in reach")
	aisle.accept(evacuation,43,Vector2.ZERO,0.,0)
	for i in 6: aisle.tick(evacuation,s,.08)
	ride.visuals()
	check(replacement.position==ride.point(0,9.) and replacement.avatar.locomotion=="seated" and not paper.visible,"sit back down without replaying the exchange")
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
	consultation(evacuation,center,replacement,original,token,other)
	ride.restore(); original.queue_free(); replacement.queue_free(); evacuation.staff[0].free(); evacuation.train_frame.queue_free(); frame.queue_free()
	print("LATE_TRAIN_RIDE_GUARDS ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)

func consultation(e,center: Vector3,hurt,peer,token: String,other: String):
	var ride=e.ride
	var aisle=ride.aisle
	aisle.benches.clear(); aisle.poles.clear()
	center.y=ride.seats[0].point.y
	aisle.center=center
	var s=e.state()
	s.arrived=false; s.ride_seconds=0.
	hurt.position=center+Vector3(.16,-.03,.73)
	peer.position=center+Vector3(-.23,-.03,.44)
	hurt.yaw=.84; hurt.pitch=-.53
	var before=hurt.position
	ride.board(s)
	ride.visuals()
	check(s.walkers.size()==2 and hurt.position.is_equal_approx(before) and hurt.yaw==.84 and hurt.pitch==-.53 and hurt.avatar.locomotion=="idle","boarding preserves both walkers and the live view")
	check(not ride.card.visible and s.card_return.from=="medic" and Ride.valid(JSON.parse_string(JSON.stringify(s))),"original paper stays away while the consultation is pending")
	var doctor=e.staff[1]
	var from=doctor.global_position
	s.ride_seconds=Ride.Departure.CLOSE_SECONDS
	for i in 160: Ride.Visit.tick(ride,s,.1)
	ride.visuals()
	var place=s.card_return.place
	var facing=ride.point(place,s.ride_seconds)-doctor.global_position
	facing.y=0.
	check(doctor.global_position.distance_to(from)>3. and doctor.global_basis.z.dot(facing.normalized())>.99 and not ride.card.visible,"doctor walks in and turns to the selected cushion; waiting alone cannot return the card")
	var invalid=JSON.parse_string(JSON.stringify(s))
	invalid.card_return.place=-1
	check(not Ride.valid(invalid),"invalid invitation cannot start a handoff")
	# Both players request the same cushion in the same host tick. The
	# first in the host roster wins; never auto-sit the other one.
	var lip=aisle.start(ride.seats[place].point)
	for who in [token,other]:
		s.walkers[who].x=lip.x; s.walkers[who].z=lip.y
	aisle.accept(e,peer.peer_id,Vector2.ZERO,0.,place)
	aisle.accept(e,hurt.peer_id,Vector2.ZERO,0.,place)
	for i in 6: aisle.tick(e,s,.08)
	check(not s.walkers.has(other) and s.seats[other]==place and s.walkers.has(token) and ride.action(hurt,s)==aisle.NONE,"one owner only; a blocked key cannot choose a neighbouring place")
	Ride.Visit.tick(ride,s,.1)
	check(s.card_return.place!=place and s.card_return.has("visit") and not s.card_return.returned,"doctor offers a different vacant cushion, never the companion's seat")
	aisle.accept(e,peer.peer_id,Vector2.ZERO,0.,aisle.STAND_UP)
	aisle.tick(e,s,.08)
	check(not aisle.vacant(s,place,token),"a rising passenger still occupies the cushion")
	for i in 5: aisle.tick(e,s,.08)
	for index in ride.seats.size():
		lip=aisle.start(ride.seats[index].point)
		s.walkers[token].x=lip.x; s.walkers[token].z=lip.y
		check(ride.action(hurt,s)==index,"walk up to place "+str(index))
		aisle.accept(e,hurt.peer_id,Vector2.ZERO,0.,index)
		for i in 6: aisle.tick(e,s,.08)
		check(ride.action(hurt,s)==aisle.STAND_UP and s.seats[token]==index and Ride.valid(s),"sit and preserve unique slots "+str(index))
		aisle.accept(e,hurt.peer_id,Vector2.ZERO,0.,aisle.STAND_UP)
		for i in 6: aisle.tick(e,s,.08)
		check(s.walkers[token].rise==1. and not s.card_return.get("stowed",false),"stand without losing a pending visit "+str(index))
	place=s.card_return.place
	lip=aisle.start(ride.seats[place].point)
	s.walkers[token].x=lip.x; s.walkers[token].z=lip.y
	for i in 200: Ride.Visit.tick(ride,s,.1)
	aisle.accept(e,hurt.peer_id,Vector2.ZERO,0.,place)
	aisle.tick(e,s,.08); Ride.Visit.tick(ride,s,.08)
	check(s.card_return.has("visit"),"no paper during the turn and descent")
	for i in 5: aisle.tick(e,s,.08)
	Ride.Visit.tick(ride,s,.08); ride.visuals()
	check(not s.card_return.has("visit") and not s.card_return.returned and ride.card.visible and s.walkers.has(other),"only the seated patient starts the real exchange; their companion is still free to walk")

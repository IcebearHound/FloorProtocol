extends "res://scripts/campaign/guest_stage.gd"
## A second exposure after receiving the door cameras. The server samples
## only the one moving resident, not a playback uploaded by another peer.
## It freezes at the last distinct position when the walker turns around.
const DELAY=1.72
const SOLE=preload("res://shaders/wet_sole.gdshader")
const STAMPS=9
const PRINT=preload("res://shaders/missing_frame.gdshader")
# Use the chosen actor's original wardrobe atlas for the photographic
# emulsion. The live version's multi-pass eyes/hair would outlast the film.
class Negative extends "res://scripts/staff_avatar.gd":
	func install_detail(_include_headless: bool=false): pass
var original
var token=""
var trail=[]
var starts={}
var moved_at=0.
var sampled=Vector3.INF
var draw_at=-1.
var stare=0.
var developed=false
var last_pos=Vector3.INF
var last_stamp=Vector3.INF
var plate
var carrier
var frame
var dyes=[]
var marks: MultiMeshInstance3D
var film=ShaderMaterial.new()
var count=0
var exposed=-1.
var snapped=false

static func active(f) -> bool:
	return f.done.has("receive") and not f.done.has("side_camera")

func lose():
	original=null
	trail.clear()
	starts.clear()
	sampled=Vector3.INF
	token=""
	shared={}
	draw_at=-1.
	stare=0.
	last_pos=Vector3.INF

static func ready_player(c,p) -> bool:
	return in_room(p) and not p.perch.active() and not p.lift_riding and not str(c.member_tokens.get(p.peer_id,"")).is_empty()

func select_walker(c):
	var best=.095
	for p in c.game.players.values():
		if not ready_player(c,p) or not field_focus(c,p): continue
		var key=p.get_instance_id()
		if not starts.has(key): starts[key]=p.global_position
		var delta=p.global_position-starts[key]
		delta.y=0.
		if delta.length()>2.4:
			starts[key]=p.global_position
			continue
		if delta.length()<=best or p.global_position.distance_squared_to(c.targets.home_door.global_position)>15.*15.: continue
		best=delta.length()
		original=p
		token=c.member_tokens[p.peer_id]

static func sees_body(who: int,s) -> bool:
	return not s.paired or who!=s.walker or s.end>=0.

func guide(c,s: Dictionary) -> Array:
	var p=c.game.local_player
	var age=c.public.five_day.event_seconds-s.at
	if age<1.37 or age>6.77 or s.end>=0. or not present_body(p) or p.global_position.distance_to(s.pos)>10.: return []
	if p.peer_id!=s.walker: return ["重曝","两个人穿着一样的衣服。","和同伴一起看向后面那个"]
	return ["重曝","身后多了一串湿脚印。","停下，和同伴一起回头看" if s.paired else "停下，回头看那串脚印"]

func tick(w,dt: float):
	var c=w.c
	var now=float(c.model.data.five_day.event_seconds)
	if developed or shared.is_empty() and c.model.has_fact("five_exposure"): return
	if token!="":
		if not is_instance_valid(original) or c.game.players.get(original.peer_id)!=original or c.member_tokens.get(original.peer_id)!=token or not ready_player(c,original): lose()
	if not is_instance_valid(original):
		select_walker(c)
		if not is_instance_valid(original): return
	if not shared.is_empty() and shared.end>=0.:
		if now-shared.end>1.73:
			developed=true
			lose()
		return
	var pos=original.global_position
	if not sampled.is_finite() or pos.distance_squared_to(sampled)>.0049:
		sampled=pos
		moved_at=now
	if last_pos.is_finite() and pos.distance_squared_to(last_pos)>2.4*2.4:
		lose()
		return
	last_pos=pos
	if now>=draw_at:
		trail.append([now,pos,original.yaw])
		draw_at=now+.071
	while trail.size()>1 and trail[1][0]<=now-DELAY: trail.pop_front()
	if trail.is_empty() or now-trail[0][0]<DELAY-.04: return
	var old=trail[0]
	var separation=old[1].distance_to(pos)
	if shared.is_empty():
		if separation<1.55:
			if trail.back()[1].distance_to(trail.front()[1])<.067: lose()
			return
		shared={"at":now,"walker":original.peer_id,"pos":old[1],"yaw":old[2],"paired":false,"end":-1.,"moving":false,"met":false}
	if pos.distance_squared_to(shared.pos)>17.*17.:
		lose()
		return
	shared.moving=separation>1.36 and shared.pos.distance_squared_to(old[1])>.001
	# Leave room to face the second set of footsteps. Never press its
	# head against the camera or chase a player still standing.
	if separation>1.36:
		shared.pos=old[1]
		shared.yaw=old[2]
	var other=false
	var witnesses=false
	for p in c.game.players.values():
		if p==original or not ready_player(c,p) or p.global_position.distance_squared_to(shared.pos)>13.*13.: continue
		other=true
		if sees(c,p,shared.pos+Vector3.UP*1.2,13.,.88): witnesses=true
	shared.paired=other
	var steady=now-moved_at>.19
	if steady and sees(c,original,shared.pos+Vector3.UP*1.02,10.,.73) and (witnesses or not other):
		stare+=dt
	else: stare=maxf(0.,stare-dt*2.)
	if stare>.69 or now-shared.at>17.:
		shared.end=now
		if stare>.69:
			shared.met=true
			var body="我停下，转身。它多走了两步才记起也该停下。"
			if other: body="我看到一行湿鞋印。他们看到另一个我。等我们一起盯住脚印，它才想起来转身。"
			remember(w,"exposure","门前摄像头 · 重曝",body)

static func develop(node: Node3D,paints: Array):
	for part in node.find_children("*","MeshInstance3D",true,false):
		if not part.mesh: continue
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		for i in part.mesh.get_surface_count():
			var source=part.get_active_material(i)
			if not source is StandardMaterial3D: continue
			var mat=ShaderMaterial.new()
			mat.shader=PRINT
			mat.set_shader_parameter("dye",source.albedo_color)
			if source.albedo_texture: mat.set_shader_parameter("wardrobe",source.albedo_texture)
			part.set_surface_override_material(i,mat)
			paints.append(mat)

func replace(p):
	if is_instance_valid(frame):
		frame.hide()
		frame.queue_free()
	frame=branch(self,Vector3.ZERO)
	carrier=p
	dyes=[]
	plate=Negative.new()
	frame.add_child(plate)
	plate.remove_from_group("dialogue_actors")
	plate.build(false,p.role,p.avatar.appearance)
	develop(plate,dyes)
	last_stamp=Vector3.INF
	marks.multimesh.visible_instance_count=0
	snapped=false
	count=0

func mount(_w):
	var sole=PlaneMesh.new()
	sole.size=Vector2(.171,.346)
	film.shader=SOLE
	sole.material=film
	var prints=MultiMesh.new()
	prints.transform_format=MultiMesh.TRANSFORM_3D
	prints.use_custom_data=true
	prints.mesh=sole
	prints.instance_count=STAMPS
	prints.visible_instance_count=0
	marks=MultiMeshInstance3D.new()
	marks.name="SecondSole"
	marks.multimesh=prints
	marks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	marks.set_meta("optical_only",true)
	add_child(marks)

# One floor query at each new step, never per frame. The camera and the
# copy can be on different stair treads. Airborne steps leave no paint.
func stamp(pos: Vector3,yaw: float,age: float):
	var side=1. if count%2==0 else -1.
	var at=pos+Vector3(.096*side,0,0).rotated(Vector3.UP,yaw)
	var query=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.21,at-Vector3.UP*.32,9)
	var floor_hit=get_world_3d().direct_space_state.intersect_ray(query)
	var sole_pose=Transform3D(Basis.IDENTITY,at)
	var on_floor=not floor_hit.is_empty() and floor_hit.normal.y>.67
	if on_floor:
		var n: Vector3=floor_hit.normal
		var back=Vector3.BACK.rotated(Vector3.UP,yaw-side*.077).slide(n).normalized()
		sole_pose=Transform3D(Basis(n.cross(back),n,back),floor_hit.position+n*.008)
	var prints=marks.multimesh
	var slot=count%STAMPS
	prints.set_instance_transform(slot,marks.global_transform.affine_inverse()*sole_pose)
	prints.set_instance_custom_data(slot,Color(.5+.5*side,fposmod(count*.618,1.),age,1. if on_floor else 0.))
	prints.visible_instance_count=mini(count+1,STAMPS)

func sample(w,s: Dictionary,dt: float):
	var c=w.c
	var viewer=c.game.local_player
	var p=c.game.players.get(int(s.walker))
	if not is_instance_valid(p) or not is_instance_valid(p.avatar):
		hide()
		return
	if not is_instance_valid(carrier) or carrier!=p or not is_instance_valid(plate) or exposed!=s.at:
		replace(p)
		exposed=s.at
		frame.global_position=s.pos
		marks.global_position=s.pos
		frame.rotation.y=s.yaw+PI
	var gap=frame.global_position.distance_to(s.pos)
	frame.global_position=frame.global_position.lerp(s.pos,1. if gap>1.66 else 1.-exp(-dt*17.))
	var pos=frame.global_position
	var closing=s.end>=0.
	var age=time-s.at
	var end=time-s.end if closing else 0.
	var turn=atan2(p.global_position.x-pos.x,p.global_position.z-pos.z) if closing else s.yaw+PI
	frame.rotation.y=lerp_angle(frame.rotation.y,turn,1.-exp(-dt*(14. if closing else 8.)))
	plate.moving=not closing and gap>.031
	plate.locomotion="walk" if plate.moving else "idle"
	frame.visible=sees_body(viewer.peer_id,s) and viewer.global_position.distance_squared_to(pos)>.65
	var rip=smoothstep(.46,1.32,end)
	var shape=smoothstep(0.,.52,age)*(1.-smoothstep(.86,1.52,end))
	frame.scale=Vector3(1.-.79*rip,1.+.68*rip,1.)
	for ink in dyes: ink.set_shader_parameter("copy",Vector4(time,pos.y,shape,rip))
	if closing and not snapped and end<.46:
		snapped=true
		c.game.sound.spatial("other_shutter",pos+Vector3.UP*1.42,-16)
	if not closing and (not last_stamp.is_finite() or last_stamp.distance_to(pos)>.54):
		stamp(pos,s.yaw,age)
		if count%2==0: c.game.sound.spatial("other_trail",pos,-16 if viewer==p else -19)
		last_stamp=pos
		count+=1
	marks.visible=rip<.99 and count>0
	if marks.visible: film.set_shader_parameter("course",Vector3((count-1)%STAMPS,1.-rip,age))

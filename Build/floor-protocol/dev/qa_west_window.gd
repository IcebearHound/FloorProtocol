extends SceneTree
## Small fixture: the production 07 rig, the authored Glass_003 transform,
## and the two sightlines. No campaign, replay of the sound or second light.
const West=preload("res://scripts/campaign/west_window.gd")
const DETAIL="res://assets/cast_detail/07.res"
const WALK=Vector3(-17.41089,3.783508,-24.71387)
const TARGET=Vector3(-18.5,5.4,-25.25)
class Witness extends Node3D:
	var crouching=false

var room=Node3D.new()
var face=preload("res://scripts/staff_avatar.gd").new()
var skin: MeshInstance3D
var art=West.new()
var s={"face_started":false,"face_finished":false,"trace":false,"face_time":0.,"observer":8}
var players={1:Witness.new(),8:Witness.new()}
var points=PackedVector3Array()
var base: Transform3D
var pane: AABB
var gap=INF
var eye_error=0.
var axis_errors=0
var eye_margin=INF
var checks=0
var failures=0
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if DisplayServer.get_name()!="headless" else ""

func _initialize():
	run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if ok: return
	failures+=1
	if failures<=12: printerr("FAIL ",label)

func setup():
	root.add_child(room); room.position=Vector3(3000,0,0)
	for p in players.values(): room.add_child(p)
	players[8].position=WALK; players[1].position=Vector3(-17.42,3.78,-25.91)
	# Six faces of the vendor's window cube. The thin local Y axis is -X.
	var glass=Transform3D(Vector3(0,0,-100),Vector3(-100,0,0),Vector3(0,100,0),Vector3(-18.773763,5.5242486,-25.3051525))
	pane=glass*AABB(Vector3(-.005545244,-.0002295034,-.008136248),Vector3(.011090487,.0004590068,.016272496))
	room.add_child(face)
	face.build(false,3,"cast/psx/Character_07")
	face.scale=West.SIZE; face.rotation.y=PI/2; face.set_process(false); face.animation.stop()
	base=face.transform
	skin=face.model.find_children("*","MeshInstance3D",true,false)[0]
	if DisplayServer.get_name()=="headless":
		skin.mesh=load(DETAIL); skin.set_surface_override_material(0,null)
		face.detailed_face=skin
	check(skin.mesh.resource_path==DETAIL and skin.get_node(skin.skeleton)==face.skeleton,"original 07 Skin, skeleton and detailed face")
	var top=preload("res://scripts/cast.gd").posed_bounds(face.model,face).end.y
	check((top-.13)*5.5>8. and (top-.13)*5.5<11.,"original night height contract")
	art.attach(face,pane)
	check(art.mist.mesh==art.trace.mesh and art.mist.transform==art.trace.transform,"morning uses exactly the same surface")
	var sheet=art.mist.transform*art.mist.mesh.get_aabb()
	check(abs(pane.position.x-sheet.get_center().x-.0018)<.0001 and sheet.position.y>pane.position.y and sheet.end.y<pane.end.y and sheet.position.z>pane.position.z and sheet.end.z<pane.end.z,"film within sash, 1.8 mm off exterior")
	check(room.find_children("*","Light3D",true,false).size()==1,"only the old street reflection")
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output)
	var camera=Camera3D.new()
	room.add_child(camera)
	camera.position=WALK+Vector3.UP*1.64; camera.fov=79.
	camera.look_at(room.to_global(TARGET)); camera.make_current()

func skin_points():
	var rig=face.skeleton
	var xf=face.global_transform.affine_inverse()*rig.global_transform
	var binds=[]
	for k in skin.skin.get_bind_count():
		var index=rig.find_bone(skin.skin.get_bind_name(k))
		binds.append(xf*rig.get_bone_global_pose(index)*skin.skin.get_bind_pose(k))
	var eyes=[0,0]
	var nose=Vector3.ZERO
	var cheek=skin.get_active_material(art.portrait).get_shader_parameter(&"cheek")
	for i in skin.mesh.get_surface_count():
		var data=skin.mesh.surface_get_arrays(i)
		var pos=data[Mesh.ARRAY_VERTEX]; var weight=data[Mesh.ARRAY_WEIGHTS]; var ids=data[Mesh.ARRAY_BONES]
		var stride=weight.size()/pos.size()
		for j in pos.size():
			var pt=Vector3.ZERO
			for k in range(j*stride,(j+1)*stride):
				if weight[k]>0.: pt+=weight[k]*(binds[ids[k]]*pos[j])
			points.append(pt)
			if i!=art.portrait: continue
			if pt.z>nose.z: nose=pt
			if data[Mesh.ARRAY_COLOR][j].b<.8: continue
			var uv=data[Mesh.ARRAY_TEX_UV][j]
			var metric=data[Mesh.ARRAY_TEX_UV2][j]
			var side=signf(uv.x-cheek.x+37.*cheek.z)
			eyes[int(side>0.)]+=1
			var center=Vector3(West.EYE.x*side,West.EYE.y,West.EYE.z)
			var at=(pt-center)*1000.
			var actual=Vector2((at.x+.032*side*at.y)/1.02,at.y/.995+1.1)
			if actual.distance_to(metric)>.2 or absf(at.length()-12.1)>.7: axis_errors+=1
	check(eyes.min()>800 and axis_errors==0,"UV2 points right and up on both eyes "+str(eyes)+" errors="+str(axis_errors))
	check(nose.distance_to(West.NOSE)<.0002,"visible tip of real nose")
	print("WEST_SKIN points=",points.size()," eyes=",eyes," nose=",nose," axis errors=",axis_errors)

func tick(t: float):
	s.face_time=t
	var before=s.duplicate()
	art.present(s,players)
	check(s==before,"no writes to host state")
	if not art.showing: return
	check(is_equal_approx(float(art.mist.material_override.get_shader_parameter(&"elapsed")),t),"same clock as host")
	for point in points:
		gap=minf(gap,pane.position.x-(face.transform*point).x)

func aim(id: int):
	var eye=players[id].position+Vector3.UP*(1.04 if players[id].crouching else 1.64)
	var gaze=skin.get_instance_shader_parameter(&"offer")
	if not check_parameter(gaze): return
	for side in [-1.,1.]:
		var origin=face.transform*Vector3(West.EYE.x*side,West.EYE.y,West.EYE.z)
		var dy=(gaze.y+.39-1.1)*.995
		var dx=(gaze.x-side*gaze.w)*1.02-.032*side*dy
		var ray=face.basis*Vector3(dx,dy,sqrt(12.1*12.1-dx*dx-dy*dy))
		var angle=rad_to_deg(ray.angle_to(eye-origin))
		var strike=origin.lerp(eye,(pane.position.x-origin.x)/(eye.x-origin.x))
		var inside=strike.z>pane.position.z and strike.z<pane.end.z and strike.y>pane.position.y and strike.y<pane.end.y
		check(inside,"iris sightline through the opening")
		eye_margin=minf(eye_margin,strike.y-art.mist.position.y)
		eye_error=maxf(eye_error,angle)
		check(angle<4.,"binocular gaze at witness "+str(id)+" "+str(angle))

func check_parameter(value) -> bool:
	check(value is Vector4,"portrait instance parameters")
	return value is Vector4

func shot(key: String):
	if output.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join("west-"+key+".webp"),false,.96)==OK,key)

func run():
	setup()
	skin_points()
	tick(0.)
	check(not face.visible and not art.mist.visible and not art.trace.visible and not art.street.visible,"waiting")
	s.face_started=true
	tick(.96)
	var seek=skin.get_instance_shader_parameter(&"offer")
	check(seek.x< -2.,"initial sweep")
	tick(1.09)
	check(skin.get_instance_shader_parameter(&"offer").x>1.5,"scan before settling")
	await shot("search")
	tick(1.32)
	check(float(skin.get_instance_shader_parameter(&"blink"))>.95,"brief blink hides the saccade")
	tick(1.8)
	aim(8)
	await shot("found")
	var replay=face.transform; var glance=skin.get_instance_shader_parameter(&"offer")
	tick(2.42)
	aim(8)
	await shot("close")
	var tip=face.transform*West.NOSE
	var mouth=art.mist.transform.affine_inverse()*(face.transform*Vector3(0,1.61915,.07872))
	print("WEST_CLOSE tip mm=",1000.*(pane.position.x-tip.x)," mouth vs film=",mouth)
	check(absf(pane.position.x-tip.x-.02)<.001 and absf(mouth.x)<.18 and absf(mouth.y+.09)<.06,"breath aligned with the actual lips")
	var held=face.transform
	tick(2.42)
	check(face.transform==held,"paused time fixes the pose")
	players[8].crouching=true
	tick(2.44)
	aim(8)
	players[8].crouching=false
	s.observer=1
	tick(2.45)
	check(skin.get_instance_shader_parameter(&"offer").x*glance.x<0.,"same camera; other peer triggers opposite glance")
	aim(1)
	s.observer=8
	tick(2.88)
	await shot("drag")
	tick(3.36)
	await shot("wipe")
	tick(3.97)
	check((face.transform*West.EYE).y+1.<pane.position.y,"below the sill before retirement")
	tick(1.8)
	check(face.transform==replay and skin.get_instance_shader_parameter(&"offer")==glance,"rewind restores same orientation and eyes")
	s.observer=65535
	tick(2.29)
	check(face.transform.is_finite(),"lost witness")
	s.face_finished=true; s.trace=true
	tick(4.)
	check(not face.visible and not art.mist.visible and art.trace.visible and not art.street.visible,"trace only")
	check(face.transform==base and skin.get_surface_override_material(art.portrait)==art.original and skin.get_instance_shader_parameter(&"offer")==Vector4.ZERO and skin.get_instance_shader_parameter(&"speech")==Vector2.ZERO,"reset body, eyes and lips")
	check(gap>.008,"all visible vertices stay outside the glass")
	check(eye_margin>.148,"both sightlines above condensed breath")
	check(art.trace.material_override.get_shader_parameter(&"elapsed")==4. and art.mist.material_override.get_shader_parameter(&"elapsed")==0.,"morning retains the exact stroke while the exhale resets")
	art.present({},players)
	check(not art.trace.visible,"clear saved trace on new chapter")
	print("WEST_WINDOW checks=",checks," failed=",failures," min clearance mm=",gap*1000.," max gaze error=",eye_error," min iris height on pane mm=",eye_margin*1000.)
	room.free()
	quit(1 if failures else 0)

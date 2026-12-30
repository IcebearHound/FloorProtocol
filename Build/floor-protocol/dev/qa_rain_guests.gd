extends "res://dev/qa_rain_tailoring.gd"
## A daylight rig check, also runnable without a display. The rainy events
## themselves run against the furnished bedroom and street in qa_rain_cards.
const Sill=preload("res://scripts/campaign/rain_sill.gd")
const Wick=preload("res://scripts/campaign/rain_wick.gd")
const Cast=preload("res://scripts/cast.gd")
var stretch=0.
var floor_range=Vector2(INF,-INF)
var grip_error=0.

func pane():
	var wall=MeshInstance3D.new()
	wall.mesh=BoxMesh.new()
	wall.mesh.size=Vector3(8.,2.,.148)
	gallery.add_child(wall)
	wall.position=Vector3(0,1.,.071)
	var ledge=Sill.new()
	gallery.add_child(ledge); ledge.position.y=2.
	var generator=RandomNumberGenerator.new()
	generator.seed=617
	if not ledge.stage(generator):
		check(false,"fitted bedroom figure"); return
	var figure=ledge.guest
	lens(Vector3(0,2.58,1.56),Vector3(0,2.36,0.),38.)
	for startled in [false,true]:
		ledge.scare=startled; ledge.heard=false
		ledge.release=-1.; ledge.side=-1. if startled else 1.
		for i in 271:
			ledge.age=i*.05
			if i==172: ledge.release=ledge.age
			ledge.pose(ledge.to_local(cam.global_position))
			stretch=maxf(stretch,figure.strain)
			for j in 2:
				var sign_x=-1. if j==0 else 1.
				var point=figure.bones.get_bone_pose(3+2*j)*(figure.WRIST*Vector3(sign_x,1.,1.))
				grip_error=maxf(grip_error,point.distance_to(figure.hands[j].transform*figure.CUFF))
				check(figure.hands[j].position.z+figure.position.z<-.022,"palm cannot pass through glass")
			if not startled and i in [30,90,157,225]:
				await still("sill-%d"%i)
			if i==30: check(ledge.head.y<.0,"fingers appear before the eyes")
			if i==157: check(ledge.head.y>.56 and ledge.heard,"breath anchored before withdrawal")
			if i==225: check(not figure.visible,"only the wet glass remains")
	check(grip_error<.0001,"both hands stay attached")
	check(stretch<1.08,"arm reach stays within binding allowance")
	ledge.free(); wall.free()

func lane():
	var runner=Wick.Guest.new()
	gallery.add_child(runner)
	if not runner.dress():
		check(false,"wrapped runner and retargeted library"); return
	for name in ["idle","walk","run"]:
		var clip=runner.player.get_animation("motion/"+name)
		check(clip!=null and clip.get_meta("capture_take","")==("slump" if name=="idle" else name),"wrapped capture "+name)
	runner.position=Vector3.ZERO
	lens(Vector3(.12,1.41,4.36),Vector3(0,1.,0.),34.)
	var step_count=0
	for i in 384:
		var speed=.0 if i<66 or i>=320 else 1.02 if i<164 else 5.19
		var lit=smoothstep(.67,1.49,i/60.)*(1.-smoothstep(5.19,5.61,i/60.))
		var fade=smoothstep(5.65,6.56,i/60.)
		if runner.animate(1./60.,i/60.,speed,lit,Vector3.UP,fade): step_count+=1
		if i%6==0:
			var gap=Cast.posed_bounds(runner.skin,runner).position.y
			floor_range.x=minf(floor_range.x,gap); floor_range.y=maxf(floor_range.y,gap)
		if i in [54,128,177,195,201,236,313,356]:
			var id=runner.skeleton.find_bone("head")
			var active=runner.skeleton.global_transform*runner.skeleton.get_bone_global_pose(id)
			var rest=runner.skeleton.global_transform*runner.skeleton.get_bone_global_rest(id)
			print("RAIN ",i," ",runner.pose," head ",runner.head," face ",(active*rest.affine_inverse()).basis.z.normalized())
			await still("wick-%d"%i)
		if i==195:
			lens(Vector3(.366,1.62,2.22),runner.head+Vector3.UP*.032,22.)
			await still("wick-profile")
			lens(Vector3(.12,1.41,4.36),Vector3(0,1.,0.),34.)
		check(runner.head.is_finite() and runner.floor_mark.transform.is_finite(),"finite retargeted skin and wet contact")
	check(step_count>=6,"changes of planted foot")
	check(floor_range.x>-.016 and floor_range.y<.08,"runner plants its feet, allowing a short flight phase")
	runner.free()

func start():
	render=DisplayServer.get_name()!="headless"
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if render: root.msaa_3d=Viewport.MSAA_2X
	studio()
	for m in actors: m.free()
	actors=[]
	await pane()
	await lane()
	gallery.queue_free()
	await process_frame
	print("RAIN GUESTS stretch=",stretch," wrist_m=",grip_error," floor_m=",floor_range," failures=",failures)
	quit(failures)

extends "res://dev/render_menu_cctv.gd"
## Sample the same 24 fps master without touching the menu's packed film.
## Full-size PIP framing and live repair still run through qa_repair_cut.gd.
var failed=0
var checks=0
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var events=[]
var pieces=[]

func _process(_delta: float) -> bool:
	return false

func start():
	super.start()
	call_deferred("inspect")

func effect(key: String,_volume: float,_speed: float):
	events.append(key)

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failed+=1
		push_error("CAM 01 "+what)

func sample(frame: int,expected: String,tag: String):
	clock=frame/24.
	var actor=monitor.visitor
	var player=monitor.performer
	var flash=player.advance(clock,false,self)
	monitor.material.set_shader_parameter("clock",clock)
	monitor.material.set_shader_parameter("dropout",flash)
	stamp.text="CAM 01  /  101 门前     23:17:%02d    ● REC"%int(24+clock)
	await process_frame
	await RenderingServer.frame_post_draw
	check(player.phase==expected and actor.visible==(expected!="empty"),tag+" phase")
	check([player.smile.mesh,player.teeth.mesh,actor.detailed_face.mesh]==pieces,tag+" original live meshes")
	if expected=="closeup":
		var joint=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(player.head_bone)
		var mouth=joint*actor.detailed_face.mesh.get_meta("lip_socket")
		var gap=mouth.origin.distance_to(player.face.global_position)
		var lens=monitor.camera.to_local(mouth.origin)
		var focus=actor.detailed_face.get_instance_shader_parameter(&"offer")
		print("CAM01_CLOSE t=",clock," bind_error=",gap," lens=",lens," eyes=",focus)
		check(gap<.0001 and absf(lens.x)<.035 and absf(lens.y)<.089 and lens.z<-.175 and lens.z>-.27,"in-frame dental socket follows the skull to .1 mm")
		check(focus.w>1.3 and absf(actor.global_basis.determinant()-1.)<.001,"near convergence with the same life-size performer")
		check((flash>.5)==(frame==102),"single lens dropout")
	if frame==72: check(player.smile_amount==0.,"the smile does not precede the turn")
	if frame==89: check(player.smile_amount>.999 and player.smile.visible and player.teeth.visible,"smile at the door")
	var image=root.get_texture().get_image()
	check(image.save_webp(folder.path_join(tag+".webp"),true,.97)==OK,"save "+tag)

func inspect():
	var player=monitor.performer
	var portrait=player.portrait
	check(is_instance_valid(portrait) and portrait.mesh.has_meta("lip_socket"),"plate with skinned head and collar")
	if is_instance_valid(portrait):
		pieces=[player.smile.mesh,player.teeth.mesh,portrait.mesh]
		check(player.smile.mesh!=player.teeth.mesh and player.smile.mesh.get_blend_shape_count()==1 and player.teeth.mesh.get_blend_shape_count()==1,"two articulated arches")
		await sample(14,"knock","01-knock")
		await sample(65,"turn","02-turn")
		await sample(72,"smile","03-still")
		await sample(89,"smile","04-smile")
		await sample(102,"closeup","05-dropout")
		await sample(114,"closeup","06-overlay")
		await sample(135,"closeup","07-stare")
		await sample(138,"empty","08-empty")
		check(events==["locker_tap","locker_tap","locker_tap","threat"],"three knocks and one threat")
	print("SURVEILLANCE_REEL ",checks," checks ",failed," failures")
	quit(0 if failed==0 else 1)

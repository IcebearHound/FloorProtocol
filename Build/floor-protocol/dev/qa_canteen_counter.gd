extends SceneTree
## All eight servings, the actual pose modifier and motion clip. This
## also exercises the later trays that a single guest will never reach.
const DURATION=preload("res://scripts/campaign/safe07_intake.gd").DURATIONS.take
const Service=preload("res://scripts/campaign/safe07_counter_service.gd")
const Staff=preload("res://scripts/staff_avatar.gd")
const Cast=preload("res://scripts/cast.gd")
const Setting=preload("res://scripts/campaign/opposite_setting.gd")
var station
var cook
var plate
var arms
var coverage=0
var worst=0.
var seam=0.
var rear=INF
var frames=0
var requests=0
var diagnostics=false
var sampling=false
var serving=false
var bones={}
var skin=preload("res://scripts/actor_equipment.gd").new()

var panels={}
var nearest=Vector2(INF,-INF)
var lowest=INF
var others=INF
var max_tick=0
var portion=0
var first={}

func _initialize():
	start.call_deferred()

func start():
	diagnostics="--trace-skin" in OS.get_cmdline_user_args()
	cook=Staff.new()
	root.add_child(cook)
	cook.build(false,2,Cast.pool("staff")[29].key)
	cook.position=Vector3(0,0,-6)
	station=Service.new()
	root.add_child(station)
	station.setup({2:cook})
	plate=Setting.porcelain()
	root.add_child(plate)
	cook.set_process(false)
	cook.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arms=station.poses[2]
	skin.actor=cook
	skin.rig=cook.skeleton
	for side in ["left","right"]: skin.chains[side]={"hand":arms.joints[side+"_hand"]}
	skin.cache_palms()
	for side in ["left","right"]:
		panels[side]=skin.push.edges(skin.palms[side])
	cook.animation.play("motion/offer")
	cook.skeleton.skeleton_updated.connect(sample)
	for i in cook.skeleton.get_bone_count():
		var n=cook.skeleton.get_bone_name(i).to_lower().replace("mixamorig_","").replace("mixamorig:","")
		if n.contains("hand"): bones[n]=i
	cook.animation.advance(.0)
	await process_frame
	if diagnostics:
		print("FITTING ",cook.appearance," ",arms.joints," ",bones)
		for key in ["hips","spine","neck","head","left_arm","left_forearm","left_hand"]:
			print("FITTING ",key," ",cook.to_local(station.tunic.joint(key)))
	for i in 8:
		portion=i
		var spot=station.HotPlate.well(i)
		for n in 51:
			var t=n/50.
			cook.animation.seek(DURATION*t,true)
			station.serve(cook,plate,spot,t*DURATION,DURATION)
			serving=t>=.22 and t<=.56
			max_tick=n
			if serving: requests+=2
			sampling=true
			await process_frame
			sampling=false
			if diagnostics and i in [0,7] and t in [.22,.32,.4,.5,.56]: print("HAND ",i,"/",t," ",first," reach=",arms.assigned)
		station.idle(2,cook)
		await process_frame
	print("SKIN rim_mm=",nearest*1000," hob_mm=",lowest*1000," neighbor_mm=",others*1000)
	print("CANTEEN slots=8 frames=",frames," hands=",coverage,"/",requests," worst_mm=",worst*1000," collar_mm=",seam*1000," table_mm=",rear*1000)
	var ok=frames==408 and coverage==requests and requests==288 and worst<.002 and seam<.001 and rear>.001 and nearest.x>0. and nearest.y<.003 and lowest>.003 and others>.003
	print("CANTEEN_POSE ",("OK" if ok else "FAIL"))
	skin.free()
	quit(0 if ok else 1)

func sample():
	if not sampling: return
	# A deferred rest notification can follow the rendered pose in
	# the same frame. Count the applied modifier only once.
	sampling=false
	frames+=1
	var dress=station.tunic
	seam=maxf(seam,dress.bodice.to_global(Vector3.UP*.5).distance_to(dress.joint("neck")))
	rear=minf(rear,-5.586-(dress.joint("hips").z+.209))
	if not serving: return
	for k in arms.assigned:
		worst=maxf(worst,arms.assigned[k]); coverage+=1
	for side in arms.assigned: measure(side)
	if not diagnostics: return
	first={}
	for k in bones:
		if k in ["lefthand","lefthandindex1","lefthandindex3","lefthandthumb2","lefthandpinky2"]:
			first[k]=arms.pose(bones[k]).origin-plate.global_position

func clearance(pos: Vector3) -> float:
	if pos.y>.036: return pos.y-.036+maxf(0.,Vector2(pos.x,pos.z).length()-.135)
	var r=minf(.135,minf(.135+.286*(pos.y-.031),minf(.133+.333*(pos.y-.024),minf(.131+.7143*(pos.y-.018),.121+1.05556*(pos.y-.004)))))
	return Vector2(pos.x,pos.z).length()-r

func measure(side: String):
	var start=skin.world_pose(skin.chains[side].hand).origin
	var offset=start-plate.global_position
	var pts=skin.palm_points(side,Basis.IDENTITY)
	var best=INF
	var adjacent=[]
	for i in 8:
		if i!=portion:
			var p=station.HotPlate.well(i)
			if start.distance_squared_to(p)<.38*.38: adjacent.append(p)
	for v in pts:
		var pt=v+offset
		lowest=minf(lowest,v.y+start.y-.955)
		best=minf(best,clearance(pt))
		for p in adjacent:
			var dist=clearance(v+start-p)
			if diagnostics and dist<others and dist<.001:print("NEAR ",portion," t=",max_tick," ",v+start," ",p)
			others=minf(others,dist)
		var level=v+start
		if level.z> -5.462 and level.z< -4.547:
			others=minf(others,Vector2(.968-absf(level.x),1.003-level.y).length()-.018)
	for edge in panels[side]:
		var a=pts[edge.x];var b=pts[edge.y]
		if a.distance_squared_to(b)>.005*.005:
			for t in [.25,.5,.75]:
				best=minf(best,clearance(offset+a.lerp(b,t)))
	nearest.x=minf(nearest.x,best); nearest.y=maxf(nearest.y,best)

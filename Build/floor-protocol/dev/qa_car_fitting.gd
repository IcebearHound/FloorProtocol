extends "res://dev/qa_ride_fitting.gd"
## Runs the live SkeletonModifier solver on each selectable employee. The
## chassis stays at the origin: the clearance tests are in metres, not pixels.
const Street=preload("res://scripts/campaign/street_car.gd")
const Cars=Street.Cars
const Wheel=preload("res://scripts/campaign/car_pose.gd")
var vehicles=[]
var peaks={}
var tallest=0.

func run():
	var args=OS.get_cmdline_user_args()
	for model in Cars.keys():
		var v=Street.new()
		v.build({"map":root},model,Transform3D.IDENTITY,load(Cars.path_for(model)).instantiate())
		peaks[model]=[0.,"",0.,0.,0.,0.]
		vehicles.append(v)
	if not peaks.has("elva") or ("--full-fleet" in args and peaks.size()!=Cars.MODELS.size()): faults+=1
	for entry in Cast.employees():
		if "--uniforms" in args and entry.key not in [Cast.uniform(0),Cast.uniform(1),Cast.uniform(2),Cast.uniform(3)]: continue
		check_rig(entry.key)
		if rig_count%5==0: await process_frame
	for v in vehicles:
		print("CAR GRIP ",v.code," worst mm / rig / lock / roof mm / foot mm / passenger mm: ",peaks[v.code])
		v.body.free()
	vehicles.clear()
	print("CAR FITTING rigs=",rig_count," cars=",peaks.size()," tests=",tested," faults=",faults," hands=",hands," feet=",feet," roof=",tallest)
	quit(1 if faults>0 or rig_count==0 else 0)

func check_rig(skin: String):
	var p=Player.new(); root.add_child(p)
	var a=load("res://scripts/staff_avatar.gd").new(); p.avatar=a; p.add_child(a)
	a.build(false,3,skin); a.rotation.y=PI; a.set_process(false)
	var rig=a.skeleton
	if not rig or not a.animation.has_animation("motion/seated"):
		print("CAR MISSING RIG ",skin); faults+=1; p.free(); return
	var e=load("res://scripts/actor_equipment.gd").new()
	rig.add_child(e); e.active=false; e.build(p,rig)
	rig.skeleton_updated.disconnect(e.capture_final_pose)
	for key in ["left","right"]:
		if not e.palms.has(key) or not e.chains.has(key) or not e.chains[key].has("foot"):
			print("CAR MISSING CHAIN ",skin," ",key); faults+=1; p.free(); return
	rig_count+=1
	a.locomotion="seated"; a.animation.play("motion/seated",0.)
	var clip=a.animation.get_animation("motion/seated")
	for v in vehicles:
		var peak=peaks[v.code]
		for i in v.seats.size():
			var hip=Cars.hip(v.code,i)
			var side=1. if hip.x>=0. else -1.
			v.begin(i,Vector3(side*(v.spec.hull.x*.5+.62),.025,hip.z))
			v.phases[i]=1.
			var rec={"v":v,"seat":i,"side":side,"time":0.,"bones":{},"measure":[]}
			Wheel.start(rec)
			p.position=Vector3(hip.x,0.,hip.z)
			for turn in ([-1.,-.52,0.,.52,1.] if i==0 else [-1.,0.,1.]):
				rig.reset_bone_poses()
				rec.time=clip.length*(turn*.38+.49)
				a.animation.seek(rec.time,true)
				var m=v.motion
				m.steer=turn; m.bank=turn*.053; m.pitch=turn*.045
				v.pose_parts(Vector4(0.,m.pitch,m.bank,-turn*.636))
				rec.measure=[]
				Rider.bind_body(e,rec); tested+=1
				if rec.measure.is_empty():
					faults+=1; continue
				var error=rec.measure[2]
				var ceiling=rec.measure[1].y+.192-Cars.roof(v.code) if v.code not in ["elva","spagattialfresco"] else 0.
				var foot=rec.measure[3]
				if i==0:
					hands=maxf(hands,error)
					if error*1000.>peak[0]:
						peak[0]=error*1000.; peak[1]=skin; peak[2]=turn
				else: peak[5]=maxf(peak[5],error*1000.)
				feet=maxf(feet,foot); tallest=maxf(tallest,ceiling)
				peak[3]=maxf(peak[3],ceiling*1000.)
				peak[4]=maxf(peak[4],foot*1000.)
				if not rec.measure[0].is_finite() or not rec.measure[1].is_finite() or not is_finite(error) or not is_finite(foot) or error>.005 or foot>.005 or ceiling>.0:
					faults+=1
					if faults<=8: print("CAR FITERR ",skin," ",v.code," seat ",i," lock ",turn," ",rec.measure," roof ",ceiling)
	p.free()

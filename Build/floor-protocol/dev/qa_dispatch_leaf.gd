extends SceneTree
## Isolated 07 door rig, with the actual arrival and departure motor.
## --headless --script res://dev/qa_dispatch_leaf.gd
const Leaf=preload("res://scripts/campaign/dispatch_leaf.gd")
const Car=preload("res://scripts/campaign/dispatch_car.gd")

func _initialize(): call_deferred("test")

func test(): quit(Probe.new().run(root))

class Probe extends RefCounted:
	var checks=0
	var failures=0
	var surfaces=0
	var faces=0
	var rig=[]
	var boxes=[]
	var blades=0
	var stock_area=0.

	func check(ok: bool,label: String):
		checks+=1
		if not ok:
			print("MISS ",label)
			failures+=1

	func active() -> bool: return false
	var heard=[]
	var time=0.
	func spatial(key,pos,_db):
		heard.append([key,time])
		check(pos.distance_to(Car.THRESHOLD)<.01,"sound at the door, not at the centre of the car")

	func test_track():
		var before=7.5
		var s={"campaign_mode":true,"case_delivered":true,"elevator_called":true,"elapsed":before,"elevator_ready_at":10.}
		for frame in 306:
			time=7.5+frame/60.
			s.elapsed=time
			if frame==151: s.lift_full_at=time
			if frame==170: s.erase("lift_full_at")
			if frame==189: s.lift_full_at=time
			Car.called_sound(self,s,before)
			Car.called_sound(self,s,time)
			before=time
		check(heard.map(func(row):return row[0])==["lift_drive","lift_drive","lift_seal"],"one opening, one closing; no slam for the cancelled departure or a paused clock")
		if heard.size()==3:
			check(absf(heard[0][1]-(10.-Car.OPEN))<.017,"opening sound")
			check(absf(heard[1][1]-(s.lift_full_at+Car.DWELL))<.017,"close sound")
			check(absf(heard[2][1]+Car.CONTACT-(s.lift_full_at+Car.DWELL+Car.CLOSE))<.017,"closure and rubber impact within a frame")
		heard.clear()
		for frame in 47:
			time=1.5+frame/49.
			Car.travel_sound(self,time-1./49.,time,1.57,2.25-1.57)
		check(heard.size()==2 and heard[1][0]=="lift_seal" and absf(heard[1][1]+Car.CONTACT-2.25)<.021,"shorter pocket travel hits its own mark")
		heard.clear()
		Car.travel_sound(self,1.,4.12,4.,Car.CLOSE)
		Car.travel_sound(self,4.05,4.,4.,Car.CLOSE)
		Car.travel_sound(self,Car.CLOSE+.22,Car.CLOSE+.24,0.,Car.CLOSE)
		check(heard.is_empty(),"no catch-up rattle on restore or a stale network update")
		for key in ["lift_drive","lift_seal"]:
			var sample=load("res://assets/night_round/"+key+".wav")
			check(sample is AudioStreamWAV and sample.mix_rate==48000 and not sample.stereo and absf(sample.get_length()-(.7 if key=="lift_drive" else 1.071))<.01,"point source "+key)
		check(preload("res://scripts/nearby_sounds.gd").kind("lift_seal")>=0,"impacts have an optional direction cue")

	func inspect(node: MeshInstance3D,hand: int):
		var mesh=node.mesh
		var box=mesh.get_aabb()
		boxes.append(box)
		check(box.position.is_equal_approx(Vector3(-.685,-1.34,-.037)) and box.end.is_equal_approx(Vector3(.685,1.34,.0625)),"original perimeter and warning envelope")
		check(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.layers==1 and not node.get_child_count(),"passive moving skin")
		var front_area=0.
		var reverse_area=0.
		var mapped=true
		var wound=true
		var corners=Rect2(.5,.5,0.,0.)
		for i in mesh.get_surface_count():
			var mat=node.get_active_material(i)
			var data=mesh.surface_get_arrays(i)
			var v=data[Mesh.ARRAY_VERTEX]
			var n=data[Mesh.ARRAY_NORMAL]
			var idx=data[Mesh.ARRAY_INDEX]
			var uv=data[Mesh.ARRAY_TEX_UV]
			var steel=mat.albedo_texture==Leaf.STOCK
			if steel:
				check(not mat.texture_repeat and not mat.uv1_triplanar and mat.roughness<.53 and mat.metallic>.3,"non-repeating satin steel")
				for j in v.size():
					if n[j].z<=0.: continue
					var point=v[j]
					var expected=Vector2(.5-hand*point.x/1.37,.5-point.y/2.68)
					mapped=mapped and uv[j].distance_to(expected)<.0001
					corners=corners.expand(uv[j])
			for j in range(0,idx.size(),3):
				var a=idx[j]; var b=idx[j+1]; var c=idx[j+2]
				var face=(v[c]-v[a]).cross(v[b]-v[a])
				if not face.is_finite() or n[a].dot(face.normalized())<.8: wound=false
				if steel:
					front_area+=maxf(0.,face.z*.5)
					reverse_area-=minf(0.,face.z*.5)
		check(mapped and corners.position.is_equal_approx(Vector2.ZERO) and corners.end.is_equal_approx(Vector2.ONE),"one upright image extends to all four corners")
		# Outside of the nickel return, not its narrower clear throat.
		var port=.590*.362-2.*.011*.011
		check(absf(front_area-1.37*2.68+port)<.0001 and absf(reverse_area-1.37*2.68)<.0001,"vent is cut into front only")
		check(wound,"nondegenerate outward folds")
		stock_area=front_area
		var solid=TriangleMesh.new()
		solid.create_from_faces(mesh.get_faces())
		check(absf(depth(solid,0.,.5)-.022)<.001 and absf(depth(solid,.55,.493)-.042)<.001,"pressed field and proud shoulder")
		for j in 7:
			var y=-.71+(j-3)*.044
			var angle=solid.intersect_segment(Vector3(0,y,.5),Vector3(0,y,-.5))
			var open=depth(solid,0.,y-.025)
			var lip=depth(solid,0.,y-.011)
			var ok=not angle.is_empty() and angle.normal.y>.8 and open<-.02 and lip>.02 and lip<.037
			if ok: blades+=1
			check(ok,"inclined blade and open slot "+str(j))
			var eye=Vector3(-hand*.91,.18,3.17)
			var through=solid.intersect_segment(eye,eye.direction_to(Vector3(0,y-.025,0))*4.+eye)
			check(not through.is_empty() and through.position.z<-.02,"approach view sees between the blades "+str(j))
		for y in [-.256,-.191,-.112]:
			for k in 15:
				var x=hand*(-.57+.053*k)
				if depth(solid,x,y)>=.055: check(false,"obstructed lettering or icon")
		check(depth(solid,-hand*.274,-.191)<.055 and depth(solid,hand*.095,-.185)<.055,"enamel warning plane")
		check(depth(solid,-hand*.665,.54)>.053,"rubber lip")

	func depth(data: TriangleMesh,x: float,y: float) -> float:
		var hit=data.intersect_segment(Vector3(x,y,.5),Vector3(x,y,-.5))
		return INF if hit.is_empty() else hit.position.z

	func clearance(width: float):
		var left=rig[0].transform*boxes[0]
		var right=rig[1].transform*boxes[1]
		check(absf(right.position.x-left.end.x-width)<.0001 and absf(left.end.x+right.position.x)<.0001,"clear span "+str(width))
		check(left.end.z<.0845 and right.end.z<.0845 and left.position.z>-.028 and right.position.z>-.028,"in front of serials and behind pocket cover")

	func run(root) -> int:
		test_track()
		var frame=Node3D.new()
		root.add_child(frame)
		frame.position=Vector3(0,0,19.32)
		frame.rotation.y=PI
		var film=Leaf.STOCK.get_size()
		check(absf(film.y/film.x-2.)<.01,"portrait whole-leaf scan")
		for hand in [-1,1]:
			var leaf=Node3D.new()
			frame.add_child(leaf)
			leaf.position=Vector3(hand*.69,1.37,.012)
			rig.append(leaf)
			inspect(Leaf.fit(leaf,hand),hand)
		var lower=Leaf.kick_grilles(frame)
		check(lower.mesh.get_aabb().position.z>.15 and lower.mesh.get_aabb().end.y<.4,"under reader and beyond leaf pocket")
		for item in frame.find_children("*","MeshInstance3D",true,false):
			surfaces+=item.mesh.get_surface_count()
			faces+=item.mesh.get_faces().size()/3
		check(surfaces<=8 and faces<=3400 and frame.find_children("*","CollisionObject3D",true,false).is_empty(),"draw and body budget")
		clearance(.010)
		for hand in [-1,1]: rig[0 if hand<0 else 1].position.x=hand*(.69+.418)
		clearance(.846)
		var cabin=Car.new()
		frame.add_child(cabin)
		cabin.glow=cabin.light(cabin,Vector3.ZERO,Color.WHITE,0.,1.)
		cabin.car_lights=StandardMaterial3D.new()
		cabin.channel=cabin.print_on(cabin,Vector3.ZERO,"",.12)
		cabin.count_text=cabin.print_on(cabin,Vector3.ZERO,"",.08)
		cabin.marker=Node3D.new()
		cabin.add_child(cabin.marker)
		var state={"campaign_mode":true,"case_delivered":true,"elevator_called":true,"elapsed":0.,"elevator_ready_at":10.}
		var game={"state":state,"subway":self,"sound":self,"players":{}}
		var stop=StaticBody3D.new()
		var back=MeshInstance3D.new()
		frame.add_child(stop); frame.add_child(back)
		for step in [[8.,.01,1],[10.-Car.OPEN*.5,1.413,1],[10.,2.816,0],[10.6,2.816,0],
				[10.+Car.DWELL+Car.CLOSE*.5,1.413,1],[10.+Car.DWELL+Car.CLOSE+.25,.01,1]]:
			state.elapsed=step[0]
			if state.elapsed>=10.: state.lift_full_at=10.
			cabin.motor(game,stop,back,rig)
			clearance(step[1])
			check(stop.collision_layer==step[2],"original threshold policy "+str(step[0]))
		frame.free()
		print("DISPATCH_LEAF checks=",checks," failures=",failures," stock_px=",film," front_m2=",stock_area," blades=",blades," triangles=",faces," batches=",surfaces)
		return 0 if failures==0 else 1

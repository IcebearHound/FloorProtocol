extends SceneTree
## Native B10 geometry, no campaign, save or rendering. Run --headless
## --script res://dev/qa_carriage_keepsake.gd after importing the project.
const Gear=preload("res://scripts/campaign/carriage_keepsake.gd")

func _initialize(): call_deferred("test")

func test():
	quit(Probe.new().run(root,load("res://huaiyin_v6/map/prefabs/metro_connected.tscn"),
		load("res://scripts/campaign/five_day_train_ride.gd"),load("res://scripts/campaign/line_fittings.gd")))

class Probe extends RefCounted:
	var checks=0
	var failures=0
	var source={}
	var riders=[]
	var reserved=[]
	var batches=0
	var faces=0
	var pixels={}

	func check(ok: bool,label: String):
		checks+=1
		if not ok:
			print("MISS ",label)
			failures+=1

	func triangles(v: PackedVector3Array) -> TriangleMesh:
		var body=TriangleMesh.new()
		body.create_from_faces(v)
		return body

	func clear_segment(parts: Dictionary,a: Vector3,b: Vector3) -> bool:
		for body in parts.values():
			if not body.intersect_segment(a,b).is_empty(): return false
		return true

	func measure(root,scene,ride,liner):
		# Keep just the visible triangle data. Never add a station body to
		# the test world. Match Underground/B10 and build_train's local floor.
		var train=scene.instantiate()
		var map_pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(17.873428,-11.47328,79.89))
		var shell=train.get_node("subway_car")
		var origin=(map_pose*shell.transform*shell.mesh.get_aabb()).get_center()
		origin.y=-10.00145
		map_pose.origin-=origin
		var support=Node3D.new()
		root.add_child(support)
		liner.carriage(support,Vector3.ZERO,0.)
		var straps=support.get_node("StrapsAndRails")
		source[straps.name]=triangles(straps.mesh.get_faces())
		for part in train.get_children():
			if not part is MeshInstance3D: continue
			var key=str(part.name)
			if not (key.begins_with("seats") or key.begins_with("Railing_V") or key in ["subway_car","Door_002","Door_003"]): continue
			var pose=map_pose*part.transform
			source[key]=triangles(pose*part.mesh.get_faces())
			if not key.begins_with("seats"): continue
			var cushion=MeshInstance3D.new()
			cushion.mesh=part.mesh
			cushion.transform=pose
			support.add_child(cushion)
			var seat=ride.seat_for(cushion,0.,Vector3.ZERO,Vector3.ZERO)
			var p: Vector3=seat.point
			var toward=Basis(Vector3.UP,seat.yaw)
			var pitch: float=ride.Seat.PITCH
			riders.append({"source":key,"eye":p+toward*ride.Seat.eye(0.,pitch,0.),"look":toward*Basis(Vector3.RIGHT,pitch)})
			for offset in [Vector3.ZERO,ride.Seat.MEDIC,ride.Seat.STAND_CLEAR]:
				reserved.append(AABB(p+toward*offset-Vector3(.34,0,.34),Vector3(.68,1.85,.68)))
			reserved.append(AABB(p+toward*Vector3(.13,.77,-.37)-Vector3(.23,.18,.23),Vector3(.46,.36,.46)))
		riders.sort_custom(func(a,b): return a.source.naturalnocasecmp_to(b.source)<0)
		# Boarding gap, full swept pair, baggage header, roll-call point,
		# last passenger's aisle and both glass traces.
		reserved.append_array([AABB(Vector3(-.25,-.05,.59),Vector3(1.37,2.7,1.6)),
			AABB(Vector3(-1.18,-.04,1.744),Vector3(3.23,2.54,.14)),
			AABB(Vector3(-.19,2.,1.),Vector3(1.25,.27,.16)),
			AABB(Vector3(.08,.95,-1.36),Vector3(.71,.50,.19)),
			AABB(Vector3(-4.78,0,-.25),Vector3(7.34,1.96,1.10))])
		for x in [-2.49,2.11]: reserved.append(AABB(Vector3(x-.33,1.,-1.84),Vector3(.66,.88,.33)))
		support.free()
		train.free()
		check(riders.size()==8,"all native cushion places")

	func clear_volumes(v: PackedVector3Array) -> bool:
		for i in range(0,v.size(),3):
			var face=AABB(v[i],Vector3.ZERO).expand(v[i+1]).expand(v[i+2])
			for region in reserved:
				if region.intersects(face): return false
		return true

	func on_rail(v: PackedVector3Array) -> bool:
		var rail=source["Railing_V_004"]
		for i in range(0,v.size(),3):
			for j in 3:
				if not rail.intersect_segment(v[i+j],v[i+(j+1)%3]).is_empty(): return false
		return true

	func sight(tag: String,p: Vector3):
		var cam=riders[0]
		var at=cam.look.inverse()*(p-cam.eye)
		var projected=Vector2(720,450)+Vector2(at.x,-at.y)*(-450./(tan(deg_to_rad(39.5))*at.z))
		pixels[tag]=Vector2i(projected)
		check(at.z<0. and Rect2(30,30,1380,840).has_point(projected) and clear_segment(source,cam.eye,p),"seat 0 sees "+tag)

	func run(root,scene,ride,liner) -> int:
		measure(root,scene,ride,liner)
		var model=Gear.new()
		var frame=Node3D.new()
		var center=Vector3(13,-10.00145,57)
		root.add_child(frame)
		model.install(frame,center)
		var extra={}
		for piece in frame.get_children():
			check(piece is MeshInstance3D and piece.layers==1 and piece.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not piece.get_child_count(),"passive "+str(piece.name))
			batches+=piece.mesh.get_surface_count()
			var local=piece.transform.translated(-center)*piece.mesh.get_faces()
			faces+=local.size()/3
			check(clear_volumes(local),"clear of passengers and travel: "+str(piece.name))
			extra[piece.name]=triangles(local)
		check(frame.get_child_count()==3 and batches<=9 and faces<9600,"detail budget")
		var boarding_eye=Vector3(.434,1.56,3.03)
		for x in [-.15,.434,1.02]:
			for y in [2.02,2.23]:
				check(clear_segment(extra,boarding_eye,Vector3(x,y,1.12)),"toolbox header unobstructed")
		check(clear_segment(extra,boarding_eye,Vector3(.434,1.2,-1.265)),"manifest unobstructed")
		sight("sealed release",Vector3(-1.519,1.415,1.6458))
		sight("amber lens",Vector3(-1.029,1.963,1.682))
		sight("louvres",Vector3(-1.875,.206,1.071))
		var memory=Transform3D.IDENTITY
		var limit=Vector2.ZERO
		var gap=0.
		for t in [0.,.25,.9,2.5,14.,33.,35.,2.5,0.]:
			frame.position.x=Gear.Trip.displacement(t)
			var opening=clampf(1.-1.25*t,0.,1.)
			model.sync(t,opening)
			check(model.lamp.emission_enabled==(opening>.01),"real opening "+str(t))
			var item=model.umbrella
			var pose=item.global_transform.translated(-frame.position-center)
			check(pose.origin.is_equal_approx(Gear.HOOK),"same moving pivot "+str(t))
			if t==2.5 and memory==Transform3D.IDENTITY: memory=item.transform
			if t==2.5: check(item.transform==memory,"repeatable on restore")
			if t<=1. or t>=35.: check(item.rotation.z==0.,"at rest "+str(t))
			if t in [.25,.9,35.]: continue
			var angle=rad_to_deg(item.rotation.z)
			limit=Vector2(minf(limit.x,angle),maxf(limit.y,angle))
			var cloth=pose*item.mesh.get_faces()
			check(clear_volumes(cloth) and on_rail(cloth),"clear while swinging "+str(t))
			var ray=Gear.HOOK+Vector3(.004,0,.002)
			var top=source["Railing_V_004"].intersect_segment(ray+Vector3.UP,ray)
			var hook=triangles(cloth).intersect_segment(ray,ray+Vector3.UP)
			gap=hook.position.y-top.position.y if not (top.is_empty() or hook.is_empty()) else INF
			check(gap>=0. and gap<.002,"crook on rail "+str(t))
			for point in [Vector3(.077,-.367,-.042),Vector3(.077,-.55,-.035),Vector3(.077,-.79,0)]:
				sight("tie" if point.y>-.4 else ("tip" if point.y<-.7 else "canopy"),pose*(Basis(Vector3.RIGHT,.116)*point))
		check(limit.x<-.9 and limit.y>.8 and limit.length()<2.5,"opposite braking response")
		print("B10_DETAIL checks=",checks," failures=",failures," triangles=",faces," surfaces=",batches," range_deg=",limit," rest_gap_mm=",gap*1000.," pixels=",pixels)
		frame.free()
		return 0 if failures==0 else 1

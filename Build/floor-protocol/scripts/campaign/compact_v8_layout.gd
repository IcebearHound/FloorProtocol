extends RefCounted
## Native geometry authored from the v8 JSON. Plot dimensions never scale rooms.
const DATA="res://data/neighborhood-v8.json"
const REVISION="single-villa-compact-v8-bathroom-1f"
const ALIASES={"A01":["Buildings/NPCResidence"],"A02":["Buildings/HouseA"],"B01":["Buildings/Hospital"],"B02":["Buildings/GasStation"],"B03":["Buildings/Restaurant"],"B04":["Buildings/Laundry"],"B05":["Buildings/SixTwelve"],"B06":["Buildings/PizzaShop"],"B07":["Buildings/ParcelOffice"]}
const KEEP_GROUND=["ShopForecourt"]
var map: Node3D
var data={}
var offsets={}
var audit={"missing_paths":[],"oversize":[],"features":[],"portals":[],"route_segments":0}
var ground: Node3D
var tunnels: Node3D
var shapes={}
var mesh_arrays={}
var mats={}
func point(v: Array) -> Vector3: return Vector3(v[0],v[1],v[2])
func material(color: String) -> StandardMaterial3D:
	var m=StandardMaterial3D.new(); m.albedo_color=Color(color); m.roughness=1; return m
func box(parent: Node3D,name: String,at: Vector3,size: Vector3,mat: Material,solid: bool=true):
	var node=MeshInstance3D.new(); parent.add_child(node); node.name=name; node.position=at
	var cube=BoxMesh.new(); cube.size=size; cube.material=mat; node.mesh=cube
	if solid:
		var body=StaticBody3D.new(); node.add_child(body); body.collision_layer=1; body.collision_mask=2
		var shape=CollisionShape3D.new(); body.add_child(shape); shape.shape=BoxShape3D.new(); shape.shape.size=size
	return node
func relative(node: Node3D) -> Transform3D:
	return map.global_transform.affine_inverse()*node.global_transform
func relocate(node: Node3D,delta: Vector3):
	var pose=relative(node); pose.origin+=delta; node.global_transform=map.global_transform*pose
func apply(source: Node3D):
	map=source; data=JSON.parse_string(FileAccess.get_file_as_string(DATA))
	assert(data.version==8 and data.layout_revision==REVISION)
	mats={"grass":material("52623e"),"road":material("41454a"),"walkway":material("85817a"),"crosswalk":material("e6e2cc"),"underground":material("60655e"),"wall":material("77776e"),"metal":material("565c59")}
	# Snapshot source centers before moving either a building or its aliases.
	for f in data.features:
		if not f.has("source_geometry") or f.id in ["B10","B10-underground"]: continue
		var old=f.source_geometry.position
		offsets[f.id]=Vector3(f.position[0]-old[0],0,f.position[1]-old[1])
	# Align the existing interior hole exactly to the planned bathroom portal.
	var old_center: Vector3=map.get_node("Entrances/A02_Bathroom").get_meta("shaft_center")
	offsets.A02=Vector3(5-old_center.x,0,-24-old_center.z)
	for f in data.features:
		if not offsets.has(f.id): continue
		var n=map.get_node_or_null(f.source_path)
		if not n is Node3D: audit.missing_paths.append(f.source_path); continue
		relocate(n,offsets[f.id]); n.set_meta("v8_feature",f.id)
		for path in ALIASES.get(f.id,[]):
			var alias=map.get_node_or_null(path)
			if alias is Node3D: relocate(alias,offsets[f.id])
		# Grounds, trees and ornamental perimeter fences are re-authored below.
		# Retain rooms, doors and stairs at their native metric dimensions.
		for child in n.get_children():
			if str(child.name).to_lower() in ["grass_soil","rocks","water"]: child.free()
		if f.id=="A04":
			# Keep the indexed pool inside A04's planned plot, clear of the east gate.
			var pool=n.get_node_or_null("Pisina")
			if pool is MeshInstance3D:
				var pb=relative(pool)*pool.mesh.get_aabb()
				relocate(pool,Vector3(15-pb.get_center().x,0,22-pb.get_center().z))
			var index=0
			for child in n.get_children():
				if not child is MeshInstance3D or not str(child.name).begins_with("Basura"): continue
				var cb=relative(child)*child.mesh.get_aabb()
				if cb.position.z<5:
					var center=cb.get_center(); relocate(child,Vector3(10+(index%4)*2-center.x,0,24+(index/4)*1.2-center.z)); index+=1
		var bounds=preload("res://scripts/asset_library.gd").new().bounds(n,map.global_transform.affine_inverse()*n.get_parent().global_transform)
		if f.has("width") and (bounds.size.x>float(f.width)+1 or bounds.size.z>float(f.depth)+1):
			audit.oversize.append({"id":f.id,"actual_extent":[bounds.size.x,bounds.size.z],"planned_plot":[f.width,f.depth],"reason":"source exterior props need individual reauthoring; indoor scale preserved"})
		audit.features.append({"id":f.id,"offset":[offsets[f.id].x,0,offsets[f.id].z],"scale_unchanged":true})
	audit["retired_source_gate_measurements"]=audit.oversize.filter(func(row): return str(row.id).begins_with("G-"))
	audit.oversize=audit.oversize.filter(func(row): return not str(row.id).begins_with("G-"))
	retire_old_surroundings()
	build_ground()
	build_boundary()
	build_underground()
	move_station()
	build_access()
	build_planting()
	map.set_meta("layout_revision",REVISION); map.set_meta("v8_source",DATA); map.set_meta("v8_offsets",offsets)
	map.set_meta("prepared_runtime_layout",true); map.set_meta("prepared_runtime_render",true)
	map.set_meta("v8_audit",audit)
func retire_old_surroundings():
	for path in ["Navigation","District","LegacyCity","CityApproach","StreetLights","Decoration","Vegetation","Backdrop","CompoundGates","PetBoarding","ResidentRoutes"]:
		var n=map.get_node_or_null(path)
		if n: n.free()
	var old_ground=map.get_node("Ground")
	for child in old_ground.get_children():
		if str(child.name) not in KEEP_GROUND: child.free()
		else: relocate(child,offsets.B05)
	ground=Node3D.new(); ground.name="CompactV8"; old_ground.add_child(ground)
	for key in ["A03","A05","HouseB"]:
		var n=map.get_node_or_null("Buildings/"+key)
		if n: n.free()
	var underground=map.get_node("Underground")
	for child in underground.get_children():
		if str(child.name) not in ["B10","MineWorkshop"]: child.free()
	tunnels=Node3D.new(); tunnels.name="CompactV8Passages"; underground.add_child(tunnels)
func subtract(a: Rect2,b: Rect2) -> Array:
	var hit=a.intersection(b)
	if not hit.has_area(): return [a]
	return [Rect2(a.position,Vector2(a.size.x,hit.position.y-a.position.y)),Rect2(Vector2(a.position.x,hit.end.y),Vector2(a.size.x,a.end.y-hit.end.y)),Rect2(Vector2(a.position.x,hit.position.y),Vector2(hit.position.x-a.position.x,hit.size.y)),Rect2(Vector2(hit.end.x,hit.position.y),Vector2(a.end.x-hit.end.x,hit.size.y))].filter(func(r): return r.has_area())
func collision_for(node: MeshInstance3D): node.create_trimesh_collision()
func polygons(kind: String,polys: Array,y: float):
	if not mesh_arrays.has(kind): mesh_arrays[kind]=[]
	for poly in polys:
		# Every axis-aligned road/path tile shares the same portal cutouts.
		# Cutting only the grass would leave an invisible walkway over the hole.
		var bounds_=Rect2(Vector2(poly[0][0],poly[0][1]),Vector2.ZERO)
		for p in poly: bounds_=bounds_.expand(Vector2(p[0],p[1]))
		if poly.size()==4 and poly.all(func(p): return (is_equal_approx(p[0],bounds_.position.x) or is_equal_approx(p[0],bounds_.end.x)) and (is_equal_approx(p[1],bounds_.position.y) or is_equal_approx(p[1],bounds_.end.y))):
			var rectangles_=[bounds_]; var cut_applied=false
			for portal in data.portals:
				var hole=Rect2(portal.surface[0]-.58,portal.surface[2]-.58,1.16,1.16) if portal.access_type=="ladder" else Rect2(-19.62,-67.27,5.23,10.74)
				if not bounds_.intersects(hole): continue
				cut_applied=true; var next=[]
				for r in rectangles_: next.append_array(subtract(r,hole))
				rectangles_=next
			if cut_applied:
				for r in rectangles_:
					var pts_=[Vector3(r.position.x,y,r.position.y),Vector3(r.end.x,y,r.position.y),Vector3(r.end.x,y,r.end.y),Vector3(r.position.x,y,r.end.y)]
					mesh_arrays[kind].append_array([pts_[0],pts_[1],pts_[2],pts_[0],pts_[2],pts_[3]])
				continue
		var pts=PackedVector2Array()
		for p in poly: pts.append(Vector2(p[0],p[1]))
		var indices=Geometry2D.triangulate_polygon(pts)
		for i in range(0,indices.size(),3):
			var tri=[]
			for j in 3: tri.append(Vector3(pts[indices[i+j]].x,y,pts[indices[i+j]].y))
			if (tri[1]-tri[0]).cross(tri[2]-tri[0]).y>0: tri.reverse()
			mesh_arrays[kind].append_array(tri)
func rectangles(kind: String,rects: Array,y: float):
	for r in rects: polygons(kind,[[[r.position.x,r.position.y],[r.end.x,r.position.y],[r.end.x,r.end.y],[r.position.x,r.end.y]]],y)
func commit_ground():
	for kind in mesh_arrays:
		var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(mats.get(kind,mats.walkway))
		for v in mesh_arrays[kind]: st.set_normal(Vector3.UP); st.set_uv(Vector2(v.x,v.z)*.15); st.add_vertex(v)
		var node=MeshInstance3D.new(); ground.add_child(node); node.name=kind; node.mesh=st.commit()
		if kind!="crosswalk": node.create_trimesh_collision()
func build_ground():
	var base=[Rect2(data.bounds.x,data.bounds.z,data.bounds.width,data.bounds.depth)]
	var public_hole=Rect2(-19.62,-67.27,5.23,10.74)
	var uncovered=[]
	for r in base: uncovered.append_array(subtract(r,public_hole))
	base=uncovered
	for p in data.portals:
		if p.access_type!="ladder": continue
		var cut=Rect2(p.surface[0]-.58,p.surface[2]-.58,1.16,1.16); var next=[]
		for r in base: next.append_array(subtract(r,cut))
		base=next
	rectangles("grass",base,0)
	for s in data.surfaces:
		if s.layer!="ground": continue
		polygons(s.kind,s.polygons,.015 if s.kind=="road" else .025 if s.kind=="crosswalk" else .008)
	for path in data.garden_paths:
		if path.id.contains("indoor") or float(path.width)<=0: continue
		for i in range(1,path.points.size()):
			var a=Vector2(path.points[i-1][0],path.points[i-1][1]); var b=Vector2(path.points[i][0],path.points[i][1])
			if a.distance_to(b)<.01: continue
			var side=(b-a).normalized().orthogonal()*float(path.width)*.5
			polygons("walkway",[[[a.x+side.x,a.y+side.y],[b.x+side.x,b.y+side.y],[b.x-side.x,b.y-side.y],[a.x-side.x,a.y-side.y]]],.02)
	for mark in data.markings:
		for i in range(1,mark.points.size()):
			var a=Vector2(mark.points[i-1][0],mark.points[i-1][1]); var b=Vector2(mark.points[i][0],mark.points[i][1]); var len=a.distance_to(b)
			if len<.001: continue
			var dash=mark.get("dash"); var length=float(dash[0]) if dash is Array else len
			var gap=float(dash[1]) if dash is Array else 0.0; var cursor=0.0; var direction=(b-a)/len
			while cursor<len:
				var start=a+direction*cursor; var end=a+direction*minf(len,cursor+length); var side=direction.orthogonal()*float(mark.width)*.5
				polygons("crosswalk",[[[start.x+side.x,start.y+side.y],[end.x+side.x,end.y+side.y],[end.x-side.x,end.y-side.y],[start.x-side.x,start.y-side.y]]],.030)
				cursor+=length+gap
	commit_ground()
func build_boundary():
	var boundary=Node3D.new(); boundary.name="CompoundGates"; map.add_child(boundary)
	var compound=Rect2(data.compound.position[0],data.compound.position[1],data.compound.size[0],data.compound.size[1])
	for horizontal in [true,false]:
		for side in [-1,1]:
			var edge=(compound.position.y if side==-1 else compound.end.y) if horizontal else (compound.position.x if side==-1 else compound.end.x)
			var lo=compound.position.x if horizontal else compound.position.y; var hi=compound.end.x if horizontal else compound.end.y; var gate=-9.0 if horizontal else -1.0
			for interval in [[lo,gate-2.14],[gate+2.14,hi]]:
				var length=interval[1]-interval[0]; var center=(interval[0]+interval[1])*.5
				box(boundary,"Boundary",Vector3(center,1,edge) if horizontal else Vector3(edge,1,center),Vector3(length,2,.14) if horizontal else Vector3(.14,2,length),mats.metal)
	for f in data.features:
		if not f.id.begins_with("G-"): continue
		var gate=Node3D.new(); boundary.add_child(gate); gate.name=f.id; gate.position=Vector3(f.position[0],0,f.position[1]); gate.set_meta("compound_gate",f.id)
		# Walkable four-gate opening; gate-leaf gameplay migration is separately audited.
		box(gate,"LeftPost",Vector3(-2.25,1,0) if f.id in ["G-N","G-S"] else Vector3(0,1,-2.25),Vector3(.2,2,.2),mats.metal)
		box(gate,"RightPost",Vector3(2.25,1,0) if f.id in ["G-N","G-S"] else Vector3(0,1,2.25),Vector3(.2,2,.2),mats.metal)
func segments() -> Array:
	var rows=[]
	for route in data.routes:
		if route.get("kind","")=="vertical_access" or route.id=="metro-public-stairs": continue
		for i in range(1,route.points.size()):
			var a=point(route.points[i-1]); var b=point(route.points[i])
			if Vector2(a.x-b.x,a.z-b.z).length()<.01: continue
			rows.append({"a":a,"b":b,"width":float(route.width),"id":route.id+"_"+str(i)})
	# The story's service lift and workbench need a dry alcove off the
	# residential connector; the plan's main route remains unchanged.
	rows.append({"a":Vector3(-2.3,-10,-24),"b":Vector3(-2.3,-10,-20),"width":4.0,"id":"service-maintenance-alcove"})
	audit["story_service_alcove"]={"connection":[-2.3,-10,-24],"end":[-2.3,-10,-20],"width":4.0}
	return rows
func build_underground():
	var rows=segments(); var rectangles_=[]
	for row in rows:
		var a: Vector3=row.a; var b: Vector3=row.b; var width=float(row.width); var horizontal=absf(b.x-a.x)>absf(b.z-a.z)
		rectangles_.append(Rect2(minf(a.x,b.x)-(.0 if horizontal else width*.5),minf(a.z,b.z)-(width*.5 if horizontal else .0),absf(b.x-a.x)+(0 if horizontal else width),absf(b.z-a.z)+(width if horizontal else 0)).grow(.02))
	for i in rows.size():
		var row=rows[i]; var a: Vector3=row.a; var b: Vector3=row.b; var length=Vector2(b.x-a.x,b.z-a.z).length(); var horizontal=absf(b.x-a.x)>absf(b.z-a.z)
		var parent=Node3D.new(); tunnels.add_child(parent); parent.name=row.id; parent.position=(a+b)*.5; parent.rotation.y=atan2(-(b-a).z,(b-a).x)
		if absf(a.y-b.y)<.01: box(parent,"Floor",Vector3(0,-.1,0),Vector3(length+.1,.2,row.width),mats.underground)
		else:
			# The compact plan rises 4 m in 4 m. Short .2 m treads catch a
			# standing capsule at every rounded toe; keep the visible steps but
			# support the player with one continuous 45-degree collision ramp.
			var angle=atan2(b.y-a.y,length)
			var ramp=box(parent,"StairSupport",Vector3(0,-.10/cos(angle),0),Vector3(sqrt(length*length+(b.y-a.y)*(b.y-a.y))+.12,.20,row.width),mats.underground)
			ramp.rotation.z=angle
			var ceiling=box(parent,"StairRoofSupport",Vector3(0,3.1,0),Vector3(sqrt(length*length+(b.y-a.y)*(b.y-a.y))+.12,.20,row.width+.2),mats.wall)
			ceiling.rotation.z=angle
			var n=ceili(absf(a.y-b.y)/.2)
			for j in n:
				var t=(j+.5)/n; var at=a.lerp(b,t); at.y=a.lerp(b,float(j+1)/n).y-.1
				box(tunnels,"Stair",at,Vector3(length/n+.025,.2,row.width) if horizontal else Vector3(row.width,.2,length/n+.025),mats.underground,false)
				for side in [-1,1]:
					box(tunnels,"SideStair",at+Vector3(0,1.6,side*(float(row.width)*.5+.075)) if horizontal else at+Vector3(side*(float(row.width)*.5+.075),1.6,0),Vector3(length/n+.025,3,.15) if horizontal else Vector3(.15,3,length/n+.025),mats.wall)
		if absf(a.y-b.y)<.01: box(parent,"Roof",Vector3(0,3.1,0),Vector3(length+.1,.2,row.width+.2),mats.wall)
		# Carve actual junction openings from every side wall, including elbows.
		for side in [-1,1] if absf(a.y-b.y)<.01 else []:
			var intervals=[Rect2(-length*.5,0,length,1)]
			for j in rectangles_.size():
				if i==j: continue
				var r: Rect2=rectangles_[j]; var side_point=relative(parent)*Vector3(0,0,side*float(row.width)*.5)
				var edge=side_point.z if horizontal else side_point.x
				if edge<(r.position.y if horizontal else r.position.x) or edge>(r.end.y if horizontal else r.end.x): continue
				var start=(r.position.x if horizontal else r.position.y)-(parent.position.x if horizontal else parent.position.z)
				var end=(r.end.x if horizontal else r.end.y)-(parent.position.x if horizontal else parent.position.z)
				if (b.x<a.x if horizontal else b.z<a.z): var swap=start; start=-end; end=-swap
				var next=[]
				for interval in intervals: next.append_array(subtract(interval,Rect2(start-.1,0,end-start+.2,1)))
				intervals=next
			for interval in intervals: box(parent,"Side",Vector3(interval.get_center().x,1.5,side*(float(row.width)*.5+.075)),Vector3(interval.size.x,3,.15),mats.wall)
		audit.route_segments+=1
	# Final geometric pass proves every crossing opens through both walls.
	# It preserves all floors, roofs and upper lintels while cutting a clear body passage.
	var wall_meshes=tunnels.find_children("Side*","MeshInstance3D",true,false)
	# At an elbow a level corridor's roof overlaps the ascending flight.
	# Replace that overlap with the flight's sloped ceiling as well as its floor.
	for i in rows.size():
		if absf(float(rows[i].a.y)-float(rows[i].b.y))<.01: continue
		var stair_rect: Rect2=rectangles_[i].grow(.3)
		var ceiling_cut=AABB(map.to_global(Vector3(stair_rect.position.x,minf(rows[i].a.y,rows[i].b.y)+2.8,stair_rect.position.y)),Vector3(stair_rect.size.x,absf(rows[i].a.y-rows[i].b.y)+.6,stair_rect.size.y))
		for roof in tunnels.find_children("Roof","MeshInstance3D",true,false): preload("res://scripts/campaign/vent_geometry_cut.gd").cut(self,roof,ceiling_cut,false,true)
	for i in rows.size():
		for j in range(i+1,rows.size()):
			var intersection: Rect2=rectangles_[i].intersection(rectangles_[j])
			if not intersection.has_area(): continue
			intersection=intersection.grow(.30)
			var center=intersection.get_center(); var heights=[]
			for row in [rows[i],rows[j]]:
				var start=Vector2(row.a.x,row.a.z); var end=Vector2(row.b.x,row.b.z)
				var t=clampf((center-start).dot(end-start)/start.distance_squared_to(end),0,1)
				heights.append(lerpf(row.a.y,row.b.y,t))
			if absf(heights[0]-heights[1])>1.5: continue
			# Cut down through the wall foot. A thin surviving strip at floor level
			# still intersects the standing capsule and blocks an otherwise open elbow.
			var cut=AABB(map.to_global(Vector3(intersection.position.x,minf(heights[0],heights[1])-.25,intersection.position.y)),Vector3(intersection.size.x,3.30+absf(heights[0]-heights[1]),intersection.size.y))
			for mesh in wall_meshes:
				if is_instance_valid(mesh): preload("res://scripts/campaign/vent_geometry_cut.gd").cut(self,mesh,cut,false,true)
func move_station():
	var station=map.get_node("Underground/B10"); var delta=Vector3(-5.7977,0,4.0958)
	relocate(station,delta); offsets["B10"]=delta
	var removed=[]
	# Keep the source train complete at its native scale, in the retained track.
	for child in station.get_children():
		if not child is MeshInstance3D: continue
		var key=str(child.name)
		var bounds=relative(child)*child.mesh.get_aabb()
		if key=="subway_car" or key.begins_with("seats") or key.begins_with("Railing_V") or key.begins_with("Door_") and not key.begins_with("Door_A") or key=="Door" or key.begins_with("Glass_") and bounds.position.x>30:
			relocate(child,Vector3(-17,0,0)); continue
		if bounds.position.x>=40: removed.append(key); child.free()
	var retained=AABB(map.to_global(Vector3(-25,-13,-82)),Vector3(65,20,30))
	for key in ["St_01","St_02","St_03"]:
		var mesh=station.get_node_or_null(key)
		if mesh: preload("res://scripts/campaign/vent_geometry_cut.gd").cut(self,mesh,retained,true,true)
	# A short threshold joins the planned service landing to the original hall.
	var entrance=AABB(map.to_global(Vector3(-20.1,-6.25,-69.45)),Vector3(1.5,3.5,2.9))
	preload("res://scripts/campaign/vent_geometry_cut.gd").cut(self,station.get_node("St_03"),entrance,false,true)
	box(tunnels,"MetroThreshold",Vector3(-19.6,-5.98637,-68),Vector3(2.2,.2,2.6),mats.underground)
	# The new landing meets the old public stairs on its north side as well.
	# Open only that side wall; the imported treads and the landing floor remain.
	var public_access=AABB(map.to_global(Vector3(-19.8,-6.25,-67.15)),Vector3(3.3,3.5,1.1))
	for mesh in tunnels.get_node("metro-service_4").find_children("Side*","MeshInstance3D",true,false): preload("res://scripts/campaign/vent_geometry_cut.gd").cut(self,mesh,public_access,false,true)
	box(tunnels,"MetroEastEnd",Vector3(40,-7.85,-72.7),Vector3(.2,5.65,13.25),mats.wall)
	# Use real source stairs for the public entrance and cut every surface above them.
	map.set_meta("metro_exit",Vector3(-17,.04,-55.5))
	map.set_meta("metro_entrance_hole",Rect2(-19.62,-67.27,5.23,10.74))
	map.set_meta("metro_connector_path",PackedVector3Array([Vector3(-9,-10,-45),Vector3(-27,-10,-45),Vector3(-27,-10,-68),Vector3(-23,-6,-68),Vector3(-17,-5.88637,-68)]))
	map.set_meta("metro_maintenance_route",PackedVector3Array([Vector3(-17,-5.88637,-68),Vector3(-6,-5.88637,-68)]))
	audit["metro"]={"service_opening":true,"retired_repeat_parts":removed,"train_translation":[-17,0,0],"native_stairs_retained":true,"campaign_coordinates_migrated":false}
func build_access():
	var entrances=map.get_node("Entrances"); var shafts=map.get_node("AccessShafts")
	for child in entrances.get_children():
		if str(child.name)=="A03_Bathroom": child.free()
	for child in shafts.get_children():
		if str(child.name)=="A03_Bathroom": child.free()
	for p in data.portals:
		var entry=entrances.get_node(p.id); var surface=point(p.surface); var bottom=point(p.tunnel)
		if p.access_type=="ladder":
			var shaft=shafts.get_node(p.id); var original: Vector3=entry.get_meta("shaft_center"); relocate(shaft,surface-original)
			for child in shaft.get_children():
				if str(child.name)!="CoverHinge": child.free()
			var lower=bottom.y+2.35
			for zside in [-1,1]: box(shafts,"ShaftSide",Vector3(surface.x,(surface.y+lower)*.5,surface.z+zside*.66),Vector3(1.46,surface.y-lower,.15),mats.wall)
			for xside in [-1,1]: box(shafts,"LadderRail",Vector3(surface.x+.45,(surface.y+bottom.y)*.5,surface.z+xside*.30),Vector3(.04,surface.y-bottom.y,.04),mats.metal,false)
			var y=bottom.y+.15
			while y<surface.y:
				box(shafts,"LadderRung",Vector3(surface.x+.45,y,surface.z),Vector3(.04,.035,.65),mats.metal,false); y+=.3
			entry.set_meta("shaft_center",surface); entry.set_meta("climb_top",surface); entry.set_meta("climb_bottom",bottom)
		entry.set_meta("surface_position",surface); entry.set_meta("tunnel_position",bottom)
		entry.set_meta("v8_portal",true); audit.portals.append({"id":p.id,"surface":p.surface,"tunnel":p.tunnel})
func build_planting():
	# Local asset inventory: assets/courtyard/sources.json maps this original tree.
	var source="res://assets/courtyard/forest/Tree_Type2__1.obj"
	if not ResourceLoader.exists(source): audit["missing_tree_asset"]=source; return
	var mesh: Mesh=load(source); var bounds=mesh.get_aabb()
	var trees=Node3D.new(); trees.name="CompactV8Planting"; map.add_child(trees)
	for i in data.trees.size():
		var row=data.trees[i]; var node=MeshInstance3D.new(); node.mesh=mesh; trees.add_child(node); node.name="Tree"+str(i)
		var factor=float(row.radius)*2/maxf(bounds.size.x,bounds.size.z)
		node.scale=Vector3.ONE*factor; node.position=Vector3(row.position[0],0,row.position[1])-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
		for surface in mesh.get_surface_count():
			var mat=mesh.surface_get_material(surface)
			if mat is StandardMaterial3D and mat.resource_name.contains("leaf"):
				var leaves=mat.duplicate(); leaves.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; leaves.alpha_scissor_threshold=.45; leaves.cull_mode=BaseMaterial3D.CULL_DISABLED; leaves.roughness=1; node.set_surface_override_material(surface,leaves)
		var body=StaticBody3D.new(); trees.add_child(body); body.name="Trunk"+str(i); body.collision_layer=1
		var shape=CollisionShape3D.new(); body.add_child(shape); shape.shape=CylinderShape3D.new(); shape.shape.radius=.14; shape.shape.height=1.8; body.position=Vector3(row.position[0],.9,row.position[1])
	audit["planting"]={"asset":source,"trees":data.trees.size(),"native_collision":"trunk_only"}

extends "./qa_v6_tree_lods.gd"
const Street=preload("res://scripts/campaign/avenue_fittings.gd")
func photograph(at: Vector3,toward: Vector3,label: String):
	await super.photograph(at,toward,label)
	if label=="rain":
		# Two unsigned posts on the north road, looking west through the
		# old 46 m fade band. Keep the same fog, framing and road surface.
		var pair=Vector3(-94.7,.53,-53.03)
		for d in [58,46,38,35,10]:
			await super.photograph(pair+Vector3(d,1.19,0),pair,"collars-%dm"%d)
		return
	if label!="street": return
	var marks=c.map.get_node_or_null("Decoration/Roadside")
	if not marks:
		check(false,"no roadside")
		return
	var poles=[]
	for pole in c.map.get_node("StreetLights").get_children():
		if not pole is MeshInstance3D: continue
		if pole.get_meta("static_shadow_batch",false):
			check(pole.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and pole.has_meta("sources"),"shadow-only proxy is not a physical pole")
		else: poles.append(pole)
	check(poles.size()==76 and poles.size()==c.map.get_meta("streetlights_aligned"),"all authored street lamps remain")
	check(poles.all(func(pole):return pole.has_meta("road_inward") and pole.global_basis.x.normalized().dot(pole.get_meta("road_inward"))>.999),"every bulb points over the real carriageway")
	var level=true; var banked=0
	var n=0; var count_sign=0; var paired=0; var distance=0.
	var same=true; var pointed=true
	var continuous=true

	for post in marks.get_children():
		var tree=post.name.begins_with("TreeWell")
		var heights=[]
		for offset in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]:
			var origin=post.global_position+offset*(.5 if tree else .28)
			var ray=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.33,origin-Vector3.UP*.71,1)
			var hit=post.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty(): heights.append(snappedf(hit.position.y-post.global_position.y,.001))
		heights.sort()
		if tree:
			if heights.size()==4 and absf(heights[2])<.004: banked+=1
			else: print("MISS_TREE ",post.name," ",post.position," ",heights)
			continue
		if heights.is_empty() or heights[0]<post.mesh.get_aabb().position.y or heights[-1]>.187:
			level=false; print("MISS_POST ",post.name," ",post.position," ",heights)
		var lamp=poles[n]; n+=1
		var foot=Street.LAMP.pole_base(lamp)-c.ORIGIN
		foot.y=post.position.y
		distance=maxf(distance,foot.distance_to(post.position))
		for part in [lamp,post]:
			continuous=continuous and part.visibility_range_begin==0. and part.visibility_range_end==0. and part.transparency==0.
		continuous=continuous and post.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if not post.has_meta("faces"): continue
		print("WAYPOST ",post.name," ",post.position," -> ",post.basis.z," ",post.get_meta("faces").map(func(row):return row.name))
		count_sign+=1
		var faces=post.get_meta("faces")
		var look=Vector2(post.basis.x.x,post.basis.x.z)
		for i in range(0,faces.size(),2):
			var a=faces[i]; var b=faces[i+1]
			same=same and a.normal==-b.normal and a.facing==b.facing and a.at==b.at and a.name==b.name
			var direction=a.at-Vector2(post.position.x,post.position.z)
			pointed=pointed and direction.dot(look)*a.facing>1.
			paired+=1
		if foot.distance_to(Vector3(-17.7,0,-58.52))<1.5:
			for side in [-1,1]:
				await super.photograph(foot+post.basis.z*(3.65 if side>0 else 1.68)*side+Vector3.UP*1.65,foot+Vector3.UP*2.63,"finger-%d"%side)
			await super.photograph(foot+post.basis.z*2.+Vector3.UP*1.45,foot+Vector3.UP*.78,"cast")
	check(banked==43 and level,"planters match the four-point ground survey and the lamp skirts reach below the kerbs")
	print("BRACKETS feet=",n," posts=",count_sign," pointers=",paired," gap=",distance," tree wells=",marks.get_meta("tree_wells"))
	check(n==poles.size() and n==76 and distance<.002,"iron fittings rest on surveyed lamp feet")
	check(continuous,"signed and unsigned collars stay opaque at the same ranges as their poles")
	check(count_sign==Street.GUIDE.size() and paired==18 and same,"both faces of every direction, without mirroring text")
	check(pointed,"follow the sign towards the real entrance's side of the street")
	check(marks.get_meta("tree_wells")==43 and marks.get_child_count()==n+43,"one root flare on every tree")
	check(marks.find_children("*","CollisionObject3D",true,false).is_empty(),"no new movement blockers")
	Street.install(c.map)
	check(marks.get_child_count()==n+43,"reopening does not duplicate fixtures")

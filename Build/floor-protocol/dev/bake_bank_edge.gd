extends SceneTree
## Turn the six faces of each surveyed strip into a continuous book of
## masonry. Work in garden coordinates, before the campaign origin shift.
## The foot of every blade comes from an actual planting triangle.
const GARDEN="res://scenes/neighborhood/courtyard_garden.scn"
const TILE=4.25
const FIELD=preload("res://scripts/campaign/courtyard_sedge.gd").FIELD
const RES=Vector2i(1920,2000)
var pixels=PackedByteArray()
const DENSITY=51.
var rng=RandomNumberGenerator.new()
var cuts={}
var exclusions={}
var cells={}
var total=0
var area=0.
var walls=0

func key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x),floori(p.z))

func mask(table: Dictionary,lo: Vector3,hi: Vector3,record):
	var a=key(lo)
	var b=key(hi)
	for z in range(a.y,b.y+1):
		for x in range(a.x,b.x+1):
			var k=Vector2i(x,z)
			if not table.has(k): table[k]=[]
			table[k].append(record)

func flatten(p: Vector3) -> Vector3: return Vector3(p.x,0,p.z)

func stamp(point: Vector2,r: float,strength: float):
	var center=(point-FIELD.position)*20.-Vector2(.5,.5)
	var extent=maxf(1.,r*20.)
	var inv=1./(extent*extent)
	for y in range(maxi(0,ceili(center.y-extent)),mini(RES.y,1+floori(center.y+extent))):
		var row_start=y*RES.x
		var w=1.-(center.y-y)*(center.y-y)*inv
		for x in range(maxi(0,ceili(center.x-extent)),mini(RES.x,1+floori(center.x+extent))):
			var s=w-(center.x-x)*(center.x-x)*inv
			if s>0.:
				var i=row_start+x
				pixels[i]=maxi(pixels[i],roundi(strength*s*s))

func shade_map(garden: Node3D) -> ImageTexture:
	# UV on the original terrain is in surveyed metres, independent of camera
	# and of the campaign's floating origin. Store a single-channel root shade.
	var records=garden.get_meta("plants",[]).duplicate()
	for node in garden.get_children():
		if str(node.name).begins_with("Bench_"):
			for i in range(-5,6):
				var at=node.transform*Vector3(i*.17,0,0)
				records.append({"at":[at.x,at.z],"category":"seat","radius":.77})
			for x in [-.8,.8]:
				for z in [-.188,.19]:
					var foot=node.transform*Vector3(x,0,z)
					records.append({"at":[foot.x,foot.z],"category":"foot","radius":.28})
		elif str(node.name).begins_with("SmallBin_"):
			records.append({"at":[node.position.x,node.position.z],"category":"foot","radius":.61})
	for row in records:
		var point=Vector2(row.at[0],row.at[1])

		var r: float
		var strength=160.
		match row.category:
			"seat": r=row.radius; strength=141.
			"foot": r=row.radius; strength=251.
			"tree": r=clampf(row.radius*.88,1.,2.35); strength=200.
			"shrub": r=row.radius*1.24; strength=215.
			"fern": r=row.radius*1.09; strength=212.
			"grass": r=maxf(row.radius*1.4,.14); strength=81.
			_: r=row.radius*.82
		stamp(point,r,strength)
	var data=Image.create_from_data(RES.x,RES.y,false,Image.FORMAT_R8,pixels)
	data.generate_mipmaps()
	return ImageTexture.create_from_image(data)

func masonry(kerb: MeshInstance3D) -> ArrayMesh:
	var faces=kerb.mesh.get_faces()
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	assert(kerb.transform==Transform3D.IDENTITY and faces.size()%18==0)
	for i in range(0,faces.size(),18):
		var a=flatten(faces[i+6])
		var b=flatten(faces[i+7])
		var c=flatten(faces[i+12])
		var d=flatten(faces[i+13])
		if d==c: d=flatten(faces[i+14])
		# Two windings around an island. Start both side walls at the
		# same crosscut, even where the knife turns a tight corner.
		if a.distance_squared_to(d)+b.distance_squared_to(c)<a.distance_squared_to(c)+b.distance_squared_to(d):
			var t=c; c=d; d=t
		var p=(a+c)*.5
		var q=(b+d)*.5
		var span=p.distance_to(q)
		var r=Vector3.ONE*.17
		mask(cuts,p.min(q)-r,p.max(q)+r,[p,q])
		var steps=ceili(span*23.)
		for k in steps:
			var feet=p.lerp(q,float(k)/steps)
			stamp(Vector2(feet.x,feet.z),.274,204.)
		var count=maxi(1,roundi(span/.969))
		var course=rng.randi_range(0,80)
		var offset=0.
		if span<.61:
			# Several pieces of the original outer arc can be just
			# millimetres long. Don't carve miniature stones into it.
			offset=.5-.5*span
		var side0=(faces[i+8]-faces[i+6]).cross(faces[i+7]-faces[i+6]).normalized()
		var side1=(faces[i+14]-faces[i+12]).cross(faces[i+13]-faces[i+12]).normalized()
		var sides=Color(side0.x,side0.z,side1.x,side1.z)*.5+Color(.5,.5,.5,.5)
		var axis=(q-p).normalized()
		var lookup={a:Vector2(0,0),b:Vector2(1,0),c:Vector2(0,1),d:Vector2(1,1)}
		for face in 6:
			var at=i+face*3
			var n=(faces[at+2]-faces[at]).cross(faces[at+1]-faces[at]).normalized()
			for j in 3:
				var v=faces[at+j]
				var layout=lookup[flatten(v)]
				var t=axis.dot(v-p)*float(count)/span if span>=.61 else layout.x*span
				tool.set_color(sides)
				tool.set_uv(Vector2(course+t+offset,layout.y))
				tool.set_uv2(Vector2(float(face<2),span))
				tool.set_normal(n)
				tool.add_vertex(v)
		walls+=1
	tool.index()
	return tool.commit()

func mow(p: Vector3):
	var flat=flatten(p)
	var id=key(p)
	var margin=1.
	for line in cuts.get(id,[]):
		var closest=Geometry3D.get_closest_point_to_segment(flat,line[0],line[1])
		var delta=flat.distance_squared_to(closest)
		if delta<.0098: return
		margin=minf(margin,smoothstep(.0098,.053,delta))
	for root in exclusions.get(id,[]):
		if flat.distance_squared_to(root[0])<root[1]: return
	var drift=.5+.25*cos(p.z*3.33+2.7*sin(p.x*2.69))+.25*sin(p.x*5.31-p.z*2.56)
	if rng.randf()<.049+.35*smoothstep(.61,.98,drift): return
	var col=Vector2i(floori(p.x/TILE),floori(p.z/TILE))
	if not cells.has(col): cells[col]=[]
	var height=rng.randf_range(.62,1.23)*lerpf(.71,1.32,1.-drift)*lerpf(.79,1.,margin)
	var angle=rng.randf_range(-PI,PI)
	var radial=rng.randf_range(.64,1.26)*lerpf(.537,1.,margin)
	var u=cos(angle)*radial
	var v=sin(angle)*radial
	var straw=clampf(.089+.64*drift+rng.randf_range(-.3,.24),.016,.967)
	var record=PackedFloat32Array([
		u,0.,v,p.x, 0.,height,0.,p.y-.004, -v,0.,u,p.z,
		straw,rng.randf(),margin,rng.randf()])
	stamp(Vector2(p.x,p.z),.107*radial,155.)
	cells[col].append(record)
	total+=1

func plant(garden: Node3D):
	for row in garden.get_node("FlowerBeds").get_meta("flowers"):
		var p=Vector3(row.at[0],0.,row.at[1])
		var radius=(.354+1.965*row.radius)*rng.randf_range(.63,.77)
		var r=Vector3.ONE*radius
		mask(exclusions,p-r,p+r,[p,radius*radius])
	for bed in garden.get_children():
		if not bed is MeshInstance3D or not str(bed.name).begins_with("PlantedTerrain_"): continue
		var faces=bed.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var a=bed.transform*faces[i]
			var u=bed.transform*faces[i+1]-a
			var v=bed.transform*faces[i+2]-a
			var spread=-.5*u.cross(v).y
			if spread<=0: continue
			area+=spread
			for j in floori(spread*DENSITY+rng.randf()):
				var x=rng.randf(); var y=rng.randf()
				if x+y>1.: x=1.-x; y=1.-y
				mow(a+u*x+v*y)

func make_wisp() -> ArrayMesh:
	# No alpha sheets. A few blades bend at the knee, the rest have
	# different lean, taper, spine and tip. The field drops away by root.
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fine=PackedInt32Array()
	var coarse=PackedInt32Array()
	var count=0
	for n in 12:
		var angle=(n+.5)*2.4
		var reach=Vector3(cos(angle),0,sin(angle))
		var side=reach.cross(Vector3.UP)
		var base=reach*rng.randf_range(.007,.045)
		var tall=rng.randf_range(.049,.124)
		var tip=base+Vector3.UP*tall+reach*rng.randf_range(.047,.087)
		var knee=lerp(base,tip,.512)+Vector3.UP*tall*.176-reach*.011
		var dw=side*rng.randf_range(.0032,.0064)
		var hue=rng.randf()
		var blade=[base-dw,base+dw,tip]
		if n<4: blade.append_array([knee-dw*.58,knee+dw*.58])
		for j in blade.size():
			tool.set_uv(Vector2(hue,0. if j<2 else (1. if j==2 else .588)))
			tool.set_normal((Vector3.UP-reach*.24).normalized())
			tool.add_vertex(blade[j])
		for i in ([0,1,3,3,1,4,3,4,2] if n<4 else [0,1,2]): fine.append(count+i)
		if n<6: coarse.append_array(PackedInt32Array([count,count+1,count+2]))
		count+=blade.size()
	var data=tool.commit_to_arrays()
	data[Mesh.ARRAY_INDEX]=fine
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.0057:coarse})
	return mesh

func _initialize():
	var target=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if target.is_empty():
		quit(2); return
	rng.seed=271934
	var source=load(GARDEN).instantiate()
	var garden=source.get_node("GardenLandscape")
	var row=Node3D.new()
	row.name="Windrows"
	pixels.resize(RES.x*RES.y)
	row.set_meta("edging",masonry(garden.get_node("GardenConcreteEdging")))
	plant(garden)
	row.set_meta("shade",shade_map(garden))
	var seedling=make_wisp()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/bank_grass.gdshader")
	for cell in cells:
		var records=cells[cell]
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=seedling
		mm.use_custom_data=true
		mm.instance_count=records.size()
		var packed=PackedFloat32Array()
		var lo=Vector3.ONE*INF
		var hi=-lo
		for record in records:
			packed.append_array(record)
			var p=Vector3(record[3],record[7],record[11])
			lo=lo.min(p)
			hi=hi.max(p)
		mm.buffer=packed
		mm.custom_aabb=AABB(lo,hi-lo).grow(.272)
		var piece=MultiMeshInstance3D.new()
		piece.name="Run_%d_%d"%[cell.x,cell.y]
		piece.multimesh=mm
		piece.material_override=mat
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.visibility_range_end=10.25
		piece.visibility_range_end_margin=.3
		row.add_child(piece)
		piece.owner=row
	var scene=PackedScene.new()
	var ok=total>46000 and cells.size()>85 and walls==794 and scene.pack(row)==OK
	if ok: ok=ResourceSaver.save(scene,target.path_join("windrows.scn"),ResourceSaver.FLAG_COMPRESS)==OK
	print("WINDROWS ",walls," stones; ",area," m²; ",total," clumps / ",cells.size()," runs. saved=",ok)
	row.free()
	source.free()
	quit(0 if ok else 1)

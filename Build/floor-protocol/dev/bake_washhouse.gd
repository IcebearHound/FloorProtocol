extends SceneTree
## Use -- --bake to replace the shipping mesh. With no switches this
## re-measures the real prefab and verifies the installed kit without writing.
const Kit=preload("res://dev/weave_04.gd")
const BLOCK="res://huaiyin_v6/map/prefabs/laundry.tscn"
const FIXED="res://assets/night_round/washhouse.res"
const PIECES=["basket","basket_001","basket_002","basket_003","trash_can","trash_can_001"]
const YAW=[-1.25,1.13,-.32,-.91,-PI*.5,PI]
var checks=0
var failures=0

func check(ok: bool,item: String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",item)

func assembled(shop: Node3D) -> ArrayMesh:
	var maker=Kit.new()
	var seats=[]
	for index in PIECES.size():
		var part=shop.get_node(PIECES[index])
		var bounds=part.transform*part.get_aabb()
		var seat=bounds.get_center()
		seat.y=bounds.position.y
		# The legacy baskets were partly sunk into the washer and bench.
		if index==0: seat.y=(shop.get_node("NurbsCurve_001").transform*shop.get_node("NurbsCurve_001").get_aabb()).end.y
		if index==1: seat.y=(shop.get_node("Laundry_013").transform*shop.get_node("Laundry_013").get_aabb()).end.y
		check(absf(bounds.position.y-seat.y)<.023,"support within original plinth: "+PIECES[index])
		seats.append(seat)
		maker.pose=Transform3D(Basis(Vector3.UP,YAW[index]),seat)
		if index<4: maker.hamper(index<2,index==0)
		else: maker.disposal()
	var kit=maker.bake()
	kit.set_meta("anchors",PackedVector3Array(seats))
	kit.set_meta("shells",PackedStringArray(PIECES))
	return kit

func examine(kit: ArrayMesh):
	if not kit:
		check(false,"missing kit")
		return
	var seats=kit.get_meta("anchors")
	check(kit.get_meta("shells")==PackedStringArray(PIECES) and seats.size()==6,"source identity")
	check(kit.get_surface_count()==5,"five finishes for two bins and four hampers")
	var bounds=[]
	for pt in seats: bounds.append(AABB(pt,Vector3.ZERO))
	var triangles=0
	var swatches=0
	for i in kit.get_surface_count():
		var material=kit.surface_get_material(i)
		if material.albedo_texture in [Kit.WICKER,Kit.TOWEL]:
			check(material.albedo_texture.get_image().has_mipmaps(),"minified fibres")
			swatches+=1
		var arrays=kit.surface_get_arrays(i)
		var vertices=arrays[Mesh.ARRAY_VERTEX]
		var normals=arrays[Mesh.ARRAY_NORMAL]
		var bad=0
		for j in vertices.size():
			var v=vertices[j]
			if not v.is_finite() or not normals[j].is_normalized(): bad+=1
			var closest=0
			var nearest=INF
			for k in seats.size():
				var delta=v-seats[k]
				var dist=delta.x*delta.x+delta.z*delta.z
				if dist<nearest: nearest=dist; closest=k
			bounds[closest]=bounds[closest].expand(v)
		check(bad==0,"finite vertices, unit normals "+str(i))
		triangles+=arrays[Mesh.ARRAY_INDEX].size()/3
	check(swatches==2,"both original material scans")
	check(triangles<54000,"static triangle budget: "+str(triangles))
	for i in bounds.size():
		var b=bounds[i]
		check(absf(b.position.y-seats[i].y)<.002,"nothing protrudes below "+PIECES[i])
		check(b.size.x<.693 and b.size.z<.693,"within counter or bench: "+PIECES[i])
		check(absf(b.size.y-(.60 if i<4 else .99))<.026,"unchanged silhouette: "+PIECES[i])
	print("WASHHOUSE ",triangles," triangles, ",swatches," scans")

func _initialize():
	var shop=load(BLOCK).instantiate()
	var kit=assembled(shop)
	shop.free()
	examine(kit)
	if "--bake" in OS.get_cmdline_user_args() and failures==0:
		check(ResourceSaver.save(kit,FIXED,ResourceSaver.FLAG_COMPRESS)==OK,"save")
	if failures==0:
		var live=ResourceLoader.load(FIXED,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE)
		examine(live)
		if live:
			check(live.get_meta("anchors")==kit.get_meta("anchors"),"chair, bench, washer and floor coordinates")
			for index in kit.get_surface_count():
				check(live.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]==kit.surface_get_arrays(index)[Mesh.ARRAY_VERTEX],"matches master profile "+str(index))
	print("WEAVE_04 ",checks," checks ",failures," failures")
	quit(int(failures>0))

extends SceneTree
## Run with the pinned editor after importing the atlases. Bake the projected
## silhouettes (dev/bake_rain_echo.gd) after changing a pattern or pose.
const Mask=preload("res://dev/rain_masks.gd")
const Coat=preload("res://dev/rain_couture.gd")
const Relic=preload("res://dev/rain_relics.gd")
const DEST="res://assets/fieldwork/rain_watch.res"
var stock=MeshLibrary.new()
var order=0
var errors=0

func add(label: String,mesh: ArrayMesh):
	var tris=0
	for s in mesh.get_surface_count():
		tris+=mesh.surface_get_array_index_len(s)/3
		var arrays=mesh.surface_get_arrays(s)
		if arrays[Mesh.ARRAY_VERTEX].is_empty() or not mesh.surface_get_material(s): errors+=1
		for p in arrays[Mesh.ARRAY_VERTEX]:
			if not p.is_finite(): errors+=1
		if not label.ends_with("coat"): continue
		var weights=arrays[Mesh.ARRAY_WEIGHTS]
		if weights.size()!=4*arrays[Mesh.ARRAY_VERTEX].size():
			errors+=1; continue
		for i in range(0,weights.size(),4):
			if absf(weights[i]+weights[i+1]+weights[i+2]-1.)>.001: errors+=1
	stock.create_item(order)
	stock.set_item_name(order,label)
	stock.set_item_mesh(order,mesh)
	print("RAIN ",label," triangles=",tris," surfaces=",mesh.get_surface_count())
	order+=1

func _initialize():
	for pale in [false,true]:
		var code="Ash" if pale else "Ink"
		add(code+"coat",Coat.new(pale).make())
		add(code+"veil",Mask.new(pale).make())
	for label in ["grip","Glove","Trouser","Shin","Boot","bamboo","strap","bell"]:
		var b=Relic.new()
		match label:
			"grip","Glove": b.hand(label=="Glove")
			"Trouser","Shin": b.leg(label=="Shin")
			"Boot": b.boot()
			"bamboo": b.bamboo()
			"strap": b.strap()
			"bell": b.bell()
		add(label,b.bake())
	add("canopy",Relic.new().canopy())
	if errors or order!=13:
		push_error("Invalid bindings or geometry: %d"%errors)
		quit(1)
		return
	var result=ResourceSaver.save(stock,DEST,ResourceSaver.FLAG_COMPRESS)
	print("RAIN tailored ",order," pieces: ",error_string(result))
	quit(0 if result==OK else 1)

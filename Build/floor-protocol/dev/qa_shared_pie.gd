extends SceneTree
## Check the real food model used by both inventory and the booth.
const Slice=preload("res://scripts/campaign/five_day_pizza_slice.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
var checks=0
var failures=0

func check(ok: bool,detail: String):
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",detail)

func sealed(data: Array) -> bool:
	var points=data[Mesh.ARRAY_VERTEX]
	var triangles=data[Mesh.ARRAY_INDEX]
	var count={}
	for i in range(0,triangles.size(),3):
		for j in 3:
			var a=Vector3i((points[triangles[i+j]]*1.e6).round())
			var b=Vector3i((points[triangles[i+(j+1)%3]]*1.e6).round())
			if a==b: return false
			var key=[a,b] if a<b else [b,a]
			count[key]=count.get(key,0)+(1 if a<b else -1)
	return count.values().all(func(n):return n==0)

func vacant_place():
	var drinks=preload("res://scripts/campaign/booth_toast.gd")
	var album=drinks.Album
	var meal={"seats":{"1":0},"active":true,"elapsed":1.05,"toasts":{"0":.34}}
	check(drinks.keepsake(meal)==album.NEXT_DOOR,"a raised drink is not yet a reply")
	meal.elapsed=1.58
	check(drinks.keepsake(meal)==album.EMPTY and drinks.served(meal)==[0,2],"the vacant place answers after the tap")
	check(drinks.pendant_dip(meal,0)>.35 and drinks.pendant_dip(meal,1)==0. and drinks.pendant_dip(meal,4)==0.,"only the pendant above a replying table dips")
	meal.seats["2"]=2
	check(drinks.pendant_dip(meal,0)==0.,"a real companion leaves the light alone")
	check(drinks.keepsake(meal)==album.NEXT_DOOR and drinks.served(meal)==[0,2],"no invented reply on behalf of a silent companion")
	meal.toasts["2"]=1.14
	check(drinks.keepsake(meal)==album.NEXT_DOOR,"second cup has not reached the meeting point")
	meal.elapsed=3.0
	check(drinks.keepsake(meal)==album.FRIENDS,"two real diners keep the crowded print")
	meal.seats["3"]=1; meal.toasts["1"]=1.18
	check(drinks.keepsake(meal)==album.EMPTY and 3 in drinks.served(meal),"one vacant seat beside the pair")
	for i in 8:
		meal.seats[str(i+1)]=[0,2,1,3,4,6,5,7][i]
		meal.toasts[str(i)]=.32
	check(drinks.keepsake(meal)==album.FRIENDS and drinks.served(meal).size()==8,"no ninth reply")
	check(drinks.keepsake({"active":false,"eaten":true})==album.NEXT_DOOR,"legacy save keeps the original print")
	check(drinks.keepsake({"active":false,"eaten":true,"souvenir":album.EMPTY})==album.EMPTY,"settled print survives leaving the table")

func _initialize():
	vacant_place()
	var source=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pizza")
	var master=source.get_node("IndexedPizza").mesh
	var areas={}
	for number in 8:
		var rotation=Basis(Vector3.UP,number*PI/4.)
		for bite in 3:
			var piece=Slice.build(source,bite,number)
			var mesh=piece.get_node("IndexedPizza").mesh
			var label="slice %d bite %d "%[number,bite]
			if mesh==master or not mesh.has_meta("sealed_cuts"):
				check(false,label+"district model not dressed"); piece.free(); continue
			var data=mesh.surface_get_arrays(0)
			var points=data[Mesh.ARRAY_VERTEX]
			var tex=data[Mesh.ARRAY_TEX_UV]
			var normals=data[Mesh.ARRAY_NORMAL]
			var lip=Slice.BITTEN[bite]
			check(is_equal_approx(mesh.get_aabb().position.x,lip) and mesh.get_aabb().end.x>.201,label+"keeps the crust; tip recedes")
			check(sealed(data),label+"closed cut sides and bite marks")
			Props.close_pizza_cuts(piece,lip)
			check(piece.get_node("IndexedPizza").mesh==mesh and mesh==Slice.Oven.portion(number,lip),label+"no double caps; geometry shared by trays")
			if number in [2,6]:
				var fresh=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pizza")
				Slice.cut(fresh,fresh.scene_file_path,bite,number)
				Props.close_pizza_cuts(fresh,lip)
				check(fresh.get_node("IndexedPizza").mesh==mesh and fresh.get_meta("pie_segment")==number and source.get_node("IndexedPizza").mesh==master,label+"an owned hand prop uses the tray mesh and leaves the source intact")
				fresh.free()
			var worst=0.; var reached=false
			for i in points.size():
				var p=points[i]
				if normals[i].y<.99 or p.x>.164: continue
				if absf(p.x-lip)<.00001 and absf(p.z)<.0001: reached=true
				var global=rotation*p
				var expected=Vector2(.5,.5)+Vector2(global.x,global.z)*2.37
				worst=maxf(worst,tex[i].distance_to(expected))
			check(reached and worst<.0001,label+"continuous cheese across seams and contact at the lip")
			if not bite: areas[tex[4]]=true
			piece.free()
	check(areas.size()==8 and source.get_node("IndexedPizza").mesh==master,"eight independent sections; source remains intact")
	source.free()
	var carried=Props.create("pizza",preload("res://scripts/asset_library.gd").new())
	var held=carried.find_child("IndexedPizza",true,false)
	check(held and held.mesh==Slice.Oven.portion(0,0.),"a takeaway has the same raised crust")
	carried.free()
	print("SHARED_PIE ",checks," checks ",failures," failures")
	quit(int(failures>0))

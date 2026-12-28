extends SceneTree
## Bake from the two actual imported mesh origins. Loading the published
## game never requires a modelling tool or the dev room.
const Beds=preload("res://dev/cottage_beds.gd")
func _initialize():
	call_deferred("run")

func run():
	var rooms=load("res://huaiyin_v6/map/prefabs/house.tscn").instantiate()
	for id in ["bed_02","bed_03"]:
		var bed=rooms.get_node(id)
		var mesh=Beds.new().make(bed)
		var file="dawn_bed" if id=="bed_02" else "stars_bed"
		print("WOVEN ",file," surfaces=",mesh.get_surface_count()," faces=",mesh.get_faces().size()/3)
		if mesh.get_surface_count()!=4 or ResourceSaver.save(mesh,"res://assets/after_hours/"+file+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			rooms.free()
			quit(1)
			return
	rooms.free()
	quit()

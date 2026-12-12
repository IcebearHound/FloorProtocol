extends RefCounted
## Surveyed against the rendered House mesh. Coordinates use its source origin.
const OFFSET=Vector3(3.70704746,-.07,-6.8261562)
const SITES={
	"living":[Vector3(4.8,3.531638,-2.4),Vector3.DOWN,Vector3(7.3,1.4,-6),Vector3(4.8,.5,-2.4)],
	"foyer":[Vector3(2.05,3.451199,.5),Vector3.DOWN,Vector3(2.05,1.5,-.85),Vector3(2.05,.43,-.95)],
	"backyard":[Vector3(6,3.853017,-14),Vector3(0,-.988318,.152404),Vector3(6,1,-20),Vector3(6,.5,-15.2)],
	"north":[Vector3(2,3.853017,-14),Vector3(0,-.988318,.152404),Vector3(2,1,-18),Vector3(3.2,.5,-15.2)],
	"south":[Vector3(-4.024886,2.7,-2),Vector3.LEFT,Vector3(-6,1,4),Vector3(-5.2,.5,-2)],
	"west":[Vector3(-4.024886,2.7,-8),Vector3.LEFT,Vector3(-8,1,-8),Vector3(-5.2,.5,-8)]
}
static func apply(home: Node3D):
	var gameplay=home.get_node("Gameplay")
	for marker in home.get_node("CameraMounts").get_children():
		var site=SITES[str(marker.name)]
		marker.position=site[0]-OFFSET
		marker.set_meta("look_at",site[2]-OFFSET)
		marker.set_meta("surface_normal",site[1].normalized())
		var key={"foyer":"entry","north":"elevator"}.get(str(marker.name),str(marker.name))
		key="camera_"+("b_" if home.name=="HouseB" else "")+key
		for target in gameplay.get_children():
			if target.get_meta("campaign_target","")!=key: continue
			target.position=gameplay.to_local(marker.global_position)
			target.set_meta("surface_normal",(home.global_basis*site[1]).normalized())
			target.set_meta("approach",gameplay.to_local(home.to_global(site[3]-OFFSET)))

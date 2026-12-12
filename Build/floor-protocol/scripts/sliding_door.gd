extends RefCounted

# Rigid, surface-mounted leaves. Geometry and colliders remain in the editable
# scene; animation only changes local translation along the visible rail.
static func build(world, key: String, x: float, z: float, angle: float, title: String):
	var main=key=="door_entry"
	var root=Node3D.new(); root.name="Door_"+key
	root.position=Vector3(x,0,z); root.rotation.y=angle; world.add_child(root)
	var opening=3.72 if main else 2.10
	var travel=1.98 if main else 2.18
	var rail_length=7.8 if main else 4.5
	var rail_center=0.0 if main else 1.10
	for side in [-1,1]:
		var jamb=world.box(Vector3(0,1.33,side*(opening*.5+.10)),Vector3(.32,2.66,.26),world.mats.trim,true,root)
		jamb.name="JambLeft" if side<0 else "JambRight"
	var rail=world.box(Vector3(.24,2.70,rail_center),Vector3(.32,.20,rail_length),world.mats.trim,false,root)
	rail.name="OverheadSlideRail"
	world.box(Vector3(.42,2.68,rail_center),Vector3(.025,.055,rail_length-.12),world.mats.black,false,root)
	var threshold=world.box(Vector3(.12,.014,0),Vector3(.66,.025,opening),world.mats.trim,false,root)
	threshold.name="FlushThreshold"
	var leaves=[]
	var material=world.mats.door.duplicate()
	# World UVs are right for walls, but would swim across a moving door.
	material.uv1_world_triplanar=false
	for side in [-1,1] if main else [1]:
		var width=opening*.5 if main else opening+.07
		var closed=Vector3(.24,1.29,side*opening*.25 if main else 0.0)
		var leaf=world.box(closed,Vector3(.14,2.56,width),material,true,root)
		leaf.name="SlidingLeafLeft" if side<0 else "SlidingLeafRight"
		leaf.get_child(0).collision_layer=8
		leaf.set_meta("closed_position",closed)
		leaf.set_meta("slide_offset",Vector3(0,0,side*travel))
		# Recessed solid panel, steel edge and a handle on each side.
		for face in [-1,1]:
			world.box(Vector3(face*.076,.04,0),Vector3(.012,1.78,width-.22),world.mats.black,false,leaf)
			world.box(Vector3(face*.087,.04,0),Vector3(.012,1.65,width-.30),material,false,leaf)
			var grip_z=-side*(width*.5-.19)
			world.box(Vector3(face*.12,-.04,grip_z),Vector3(.07,.42,.055),world.mats.brass,false,leaf)
			for y in [-1.1,1.1]:
				world.box(Vector3(face*.079,y,0),Vector3(.02,.045,width-.14),world.mats.brass,false,leaf)
		for wheel_z in [-width*.32,width*.32]:
			world.box(Vector3(0,1.31,wheel_z),Vector3(.11,.14,.09),world.mats.black,false,leaf)
		leaves.append(leaf)
	var light=world.box(Vector3(.43,2.70,0),Vector3(.035,.055,.30),world.mats.warm_emit,false,root)
	light.name="DoorStatusLamp"
	world.doors[key]={"root":root,"slab":leaves[0],"leaves":leaves,"opened":false,"amount":0.0,"light":light,"angle":angle,"locked":false,"ai_next":0.0,"opening_width":opening}
	world.target(key,Vector3(x,1.25,z),title+" · E 抽拉开关",Vector3(.75,2.4,opening) if absf(cos(angle))>.5 else Vector3(opening,2.4,.75))

static func tick(door: Dictionary, delta: float):
	door.amount=move_toward(door.amount,1.0 if door.opened else 0.0,delta/0.62)
	var eased=door.amount*door.amount*(3.0-2.0*door.amount)
	for leaf in door.leaves:
		leaf.position=leaf.get_meta("closed_position")+leaf.get_meta("slide_offset")*eased


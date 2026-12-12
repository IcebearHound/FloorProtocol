extends RefCounted
## Bind the unrigged Blood Juggernaut in its authored T-pose. Points are
## relative to the fitted mesh's height, centred horizontally at the soles.
## The first 13 joints keep GeneratedRig's order, then add both ankles.
const POINTS=[
	Vector3(0,.446,0),Vector3(0,.62,0),Vector3(0,.80,.02),
	Vector3(-.19,.72,-.01),Vector3(-.367,.714,-.023),
	Vector3(.19,.72,-.01),Vector3(.367,.714,-.023),
	Vector3(-.138,.435,0),Vector3(-.155,.256,-.038),
	Vector3(.138,.435,0),Vector3(.155,.256,-.038),
	Vector3(-.497,.714,-.04),Vector3(.497,.714,-.04),
	Vector3(-.157,.088,-.045),Vector3(.157,.088,-.045)
]

# Measure actual contact under each ankle once, while baking clips. With
# the long sloping feet, grounding the joint alone buries the heel in a run.
static func sole_points(rig: Skeleton3D) -> Dictionary:
	var samples={}
	var body=rig.get_child(0)
	var arrays=body.mesh.surface_get_arrays(1)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var joints=arrays[Mesh.ARRAY_BONES]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]
	for foot in [13,14]:
		var points=PackedVector3Array()
		var inverse=body.skin.get_bind_pose(foot)
		for i in vertices.size():
			if joints[i*4+2]==foot and weights[i*4+2]>.999:
				points.append(inverse*vertices[i])
		if not points.is_empty(): samples[foot]=points
	return samples

static func breathe(role: String,t: float) -> Vector3:
	var breath=sin(t*TAU)
	match role:
		"spine": return Vector3(.075+.032*breath,0,-.018)
		"head": return Vector3(-.045-.035*breath,.055*cos(t*TAU),0)
		"left_forearm": return Vector3(-.39+.045*breath,0,0)
		"right_forearm": return Vector3(-.15+.032*breath,0,0)
	return Vector3.ZERO

static func bind_vertex(v: Vector3,surface: int,ids: PackedInt32Array,weights: PackedFloat32Array):
	var side=0 if v.x<0 else 1
	var x=absf(v.x)
	if surface==0:
		# Helmet follows the head. The spikes belong to the shoulders, not
		# the head, even though their highest points overlap the helmet.
		var helmet=smoothstep(.807,.847,v.y)
		ids.append_array([2,1,0,0])
		weights.append_array([helmet,1.-helmet,0.,0.])
	elif surface==2:
		ids.append_array([1,3+side*2,0,0])
		weights.append_array([.82,.18,0.,0.])
	elif surface==3 or v.y<.49:
		var thigh=7+side*2
		var leg=(1.-smoothstep(.392,.485,v.y))*smoothstep(.018,.072,x)
		var shin=1.-smoothstep(.21,.297,v.y)
		var foot=1.-smoothstep(.07,.135,v.y)
		ids.append_array([thigh,thigh+1,13+side,0])
		weights.append_array([leg*(1.-shin),leg*(shin-foot),leg*foot,1.-leg])
	elif v.y>.64 and x>.141:
		var upper=3+side*2
		var arm=smoothstep(.141,.244,x)
		var elbow=smoothstep(.334,.41,x)
		var wrist=smoothstep(.47,.521,x)
		ids.append_array([upper,upper+1,11+side,1])
		weights.append_array([arm*(1.-elbow),arm*(elbow-wrist),arm*wrist,1.-arm])
	else:
		var chest=smoothstep(.49,.655,v.y)
		ids.append_array([0,1,0,0])
		weights.append_array([1.-chest,chest,0.,0.])

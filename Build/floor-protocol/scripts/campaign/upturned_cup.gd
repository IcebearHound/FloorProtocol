extends "res://scripts/campaign/casting_surface.gd"
## The opening's original collision table and indexed mug. Keep the mug's
## ear and replace just its pentagonal wall with turned, printed porcelain.
## The bridge on the cup is upside down. The teapot stays on the far side.
const Kitchen=preload("res://scripts/campaign/porcelain_kitchen.gd")
const DRY=Color("f5ebd2")
const INDIGO=Color("295591")
const LACQUER=Color("842f1f")
const TEA=Color("341e12")
const LIP=.012
const POSITION=Vector3(.178,LIP,-.019)

static func service(parent: Node3D,top: Vector3) -> Node3D:
	var service_root=Node3D.new()
	service_root.name="TeaForOne"
	parent.add_child(service_root)
	service_root.position=top
	var b=new()
	b.bamboo()
	b.pot()
	var mesh=b.attach(service_root,"RedTray")
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return service_root

static func invert(cup: Node3D):
	var body=cup if cup is MeshInstance3D else cup.find_children("*","MeshInstance3D",true,false)[0]
	var old=body.mesh.surface_get_arrays(0)
	var points=old[Mesh.ARRAY_VERTEX]
	# The untouched ear is a separate island outside the five-sided shell.
	var ear=PackedInt32Array()
	var ids=old[Mesh.ARRAY_INDEX]
	for k in range(0,ids.size(),3):
		var belongs=true
		for i in 3:
			var v=points[ids[k+i]]
			if v.x<=0. or v.z<=0. or v.y<.001 or v.y>.122:
				belongs=false; break
		if belongs:
			for i in 3: ear.append(ids[k+i])
	var china=Kitchen.new()
	china.turn([[0,5,DRY],[37,5,DRY],[39,1,INDIGO],[41,0,DRY],[46,0,DRY],[48,3,DRY],[48,6,INDIGO],[54,9,DRY],[57,13,DRY],[58,16,INDIGO],[58,21,DRY]])
	china.turn([[58,21,1.],[59,46,.71],[61,81,.31],[62,107,0.]],0)
	china.turn([[62,107,DRY],[62,113,INDIGO],[62,116,DRY],[62,120,INDIGO],[61,123,INDIGO],[58,123,DRY],[56,119,DRY],[52,22,DRY],[48,16,DRY],[0,15,DRY]])
	var out=ArrayMesh.new()
	china.clay.bake(out)
	china.accent.bake(out)
	old[Mesh.ARRAY_INDEX]=ear
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,old)
	var white=StandardMaterial3D.new()
	white.albedo_color=DRY; white.roughness=.32
	out.surface_set_material(out.get_surface_count()-1,white)
	body.mesh=out
	cup.rotation=Vector3(PI,.811,0)
	cup.set_meta("ear_faces",ear.size()/3)

func bamboo():
	# Rim and worn lacquer. Expose a little of the wood at the corners.
	soft(Vector3(0,.005,0),Vector3(.736,.01,.282),.042,LACQUER,PAINT)
	soft(Vector3(0,.01,0),Vector3(.713,.004,.263),.04,Color("bd7846"),WOOD,Basis.IDENTITY,.001)
	for side in [-1,1]:
		soft(Vector3(0,.016,.136*side),Vector3(.652,.024,.012),.004,LACQUER,GLAZE)
		rod(Vector3(-.318,.026,.143*side),Vector3(.318,.026,.143*side),.0017,Color.WHITE,COPPER,7)
		soft(Vector3(.361*side,.015,0),Vector3(.014,.021,.202),.004,LACQUER,GLAZE)
		for z in [-.058,.058]:
			rod(Vector3(.357*side,.014,z),Vector3(.377*side,.058,z),.005,Color.WHITE,COPPER,8)
		rod(Vector3(.377*side,.058,-.062),Vector3(.377*side,.058,.062),.008,TEA,GLAZE)
	for i in 37:
		var x=(i-18)*.017
		soft(Vector3(x,.011,0),Vector3(.015,.002,.213),.004,Color("efb778") if i%4 else Color("e7a660"),WOOD,Basis.IDENTITY,.0007)

func pot():
	var base=Vector3(-.145,LIP,0)
	# A vented lid, bail, spout, pins and grip. No moving lid or water mesh.
	turn(base,[Vector2(0,0),Vector2(.074,0),Vector2(.088,.01),Vector2(.098,.073),Vector2(.096,.124),Vector2(.091,.143),Vector2(.069,.171),Vector2(.062,.175),Vector2(.062,.18)],Color("e08a65"),IRON,32)
	turn(base,[Vector2(.078,.004),Vector2(.09,.007),Vector2(.092,.016),Vector2(.089,.019)],Color.WHITE,ZINC,32)
	turn(base,[Vector2(.097,.105),Vector2(.097,.109)],Color("f8c57b"),COPPER,32)
	turn(base,[Vector2(.061,.172),Vector2(.068,.175),Vector2(.068,.184),Vector2(.057,.19),Vector2(.034,.197),Vector2(0,.198)],Color.WHITE,ZINC,32)
	turn(base,[Vector2(.009,.192),Vector2(.01,.209),Vector2(.022,.218),Vector2(.021,.229),Vector2(0,.23)],Color.WHITE,RUBBER,16)
	turn(base+Vector3(.04,.19,.012),[Vector2(.006,0),Vector2(.005,.008),Vector2(.003,.008)],Color("463129"),METAL,12)
	var direction=Vector3(.93,0,.35).normalized()
	var path=[base+direction*.082+Vector3.UP*.058,base+direction*.126+Vector3.UP*.088,base+direction*.151+Vector3.UP*.15,base+direction*.179+Vector3.UP*.17]
	for j in 3:
		var segment=path[j+1]-path[j]
		var axis=segment.normalized()
		var across=axis.cross(direction.cross(Vector3.UP)).normalized()
		var tilt=Basis(across,axis,across.cross(axis))
		var a=[.033,.026,.019][j]
		var b=[.026,.019,.022][j]
		turn(path[j],[Vector2(a,0),Vector2(b,segment.length()),Vector2(.016,segment.length())],Color.WHITE,ZINC,20,tilt)
		if j==2:
			turn(path[3],[Vector2(.018,-.002),Vector2(.018,-.001),Vector2(0,-.001)],Color("251e19"),PAINT,20,tilt)
	for x in [-1,1]:
		var pin=base+Vector3(0,.133,x*.096)
		soft(pin,Vector3(.048,.044,.013),.016,Color.WHITE,ZINC,FACE)
		rod(pin,pin+Vector3.BACK*x*.015,.012,Color.WHITE,COPPER,12)
	var loop=[]
	for i in 17:
		var theta=PI*i/16.
		loop.append(base+Vector3(0,.137+.171*sin(theta),.107*cos(theta)))
	tube(loop,.006,Color.WHITE,ZINC)
	tube(loop.slice(5,12),.013,Color.WHITE,RUBBER)
	for j in [5,11]:
		rod(loop[j],loop[j]+(loop[j-1]-loop[j])*.21,.015,Color.WHITE,COPPER,12)

extends "res://scripts/campaign/residential_mesh.gd"
## Measured in metres, from the back of the crest towards the foot.
## The quilt shoulders and bound selvages sit under the two striped rugs;
## the pillows remain live geometry (the fourth night's contact print).
const Case=preload("res://scripts/campaign/walnut_cases.gd")
const PATCH=5
const RHOMBUS=preload("res://assets/after_hours/eider.png")
const SAWN=Color("d69866")
const JOINT=Color("744a38")
const BEECH=Color("e4b47d")
const CLASP=Color("e4bf74")
const SEAT=4.426
var sole=0.
var north=false
var head=0.
var crest=0.
var nose=0.
var half=0.
var hem=Color.WHITE
var dye=Color.WHITE
var grain=0
var reg=Transform3D.IDENTITY

func surface(finish: int) -> StandardMaterial3D:
	if finish==WOOD: return Case.new().surface(WOOD)
	if finish==PATCH:
		var mat=super.surface(PAINT)
		mat.albedo_texture=RHOMBUS
		mat.texture_repeat=false
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness=.976
		mat.metallic_specular=.18
		Surfaces.relief(mat,Surfaces.WEAVE,.072)
		return mat
	return super.surface(finish)

func point(p: Vector3,n: Vector3,c: Color):
	if tool==sections.get(WOOD):
		match grain:
			1: tool.set_uv(Vector2(p.x*1.12+p.z,p.y*.742+p.x*.149))
			2: tool.set_uv(Vector2(p.y*1.9+p.x,p.z*.672+p.y*.18))
			_: tool.set_uv(Vector2(p.y*1.46+p.z*.92,p.x*.82+p.y*.26))
	super.point(p,n,c)

func make(bed: MeshInstance3D) -> ArrayMesh:
	north=bed.name=="bed_03"
	var box_at=bed.transform*bed.mesh.get_aabb()
	var axis=Vector3.RIGHT if north else Vector3.LEFT
	var origin=box_at.get_center()
	origin.y=0.
	origin-=axis*box_at.size.x*.5
	nose=box_at.size.x
	crest=box_at.end.y
	sole=box_at.position.y
	half=box_at.size.z*.5
	head=.00023 if north else .00519
	hem=Color("38485d") if north else Color("ae5c3a")
	dye=Color("a8c5c7") if north else Color("f4d1a0")
	reg=bed.transform.affine_inverse()*Transform3D(Basis(Vector3.UP.cross(axis),Vector3.UP,axis),origin)
	pose=reg
	bedstead()
	crown()
	mattress()
	counterpane()
	for finish in [WOOD,PATCH]: sections[finish].generate_tangents()
	var mesh=bake()
	for i in sections.size(): mesh.surface_set_name(i,{WOOD:"Beech",CLOTH:"Ticking",METAL:"Ferrule",PATCH:"Eider"}[sections.keys()[i]])
	return mesh

func bedstead():
	var runner=nose-.0625
	# Rail in shadow; each leg has a raised cuff and a recessed tenon.
	grain=2
	box(Vector3(0,4.147,nose*.5),Vector3((half-.067)*2.,.153,nose-.153),JOINT,WOOD)
	for side in [-1,1]:
		var x=side*(half-.091)
		soft(Vector3(x,4.145,nose*.5),Vector3(.083,.196,nose-.15),.012,SAWN,WOOD)
		box(Vector3(x+side*.041,4.099,nose*.5),Vector3(.006,.017,nose-.179),JOINT,WOOD)
		box(Vector3(x+side*.046,4.195,nose*.5),Vector3(.012,.023,nose-.18),BEECH,WOOD)
	grain=0
	var foot_y=4.323 if north else 4.482
	soft(Vector3(0,(4.069+foot_y)*.5,runner),Vector3(half*2.-.112,foot_y-4.069,.092),.017,SAWN,WOOD)
	soft(Vector3(0,foot_y,runner),Vector3(half*2.-.092,.043,.121),.014,BEECH,WOOD)
	box(Vector3(0,foot_y-.032,runner+.049),Vector3(half*2.-.18,.012,.009),JOINT,WOOD)
	for i in 2:
		var height=foot_y-4.181
		var x=(2*i-1)*(half-.157)*.5
		var center=Vector3(x,4.097+height*.5,runner+.045)
		box(center,Vector3(half-.16,height,.016),JOINT,WOOD)
		soft(center+Vector3.BACK*.007,Vector3(half-.187,height-.022,.021),.007,SAWN,WOOD)
	grain=1
	for side in [-1,1]:
		for footward in [false,true]:
			var z=runner if footward else .0575
			var high=foot_y+.037 if footward else crest-.041
			var x=side*(half-.066)+(0. if footward else head)
			soft(Vector3(x,(sole+high)*.5,z),Vector3(.112,high-sole,.106),.013,SAWN,WOOD)
			soft(Vector3(x,sole+.043,z),Vector3(.116,.028,.11),.013,JOINT,WOOD)
			soft(Vector3(x,high-.049,z),Vector3(.117,.032,.115),.011,BEECH,WOOD)
			var y=4.172 if footward else crest-.134
			for gap in [-.032,.032]:
				var outer=Vector3(x+side*.056,y+gap,z)
				rod(outer,outer+Vector3.RIGHT*side*.004,.011,JOINT,WOOD,10)

func crown():
	grain=0
	# Book-matched slats for the south room. The north rail has small
	# turned spindles and brass collars instead of a solid panel.
	var w=half*2.-.172
	var y=crest-.087
	soft(Vector3(0,crest-.024,.061),Vector3(half*2.,.048,.118),.013,BEECH,WOOD,Basis.IDENTITY,.011)
	soft(Vector3(head,y,.045),Vector3(w,.078,.08),.012,SAWN,WOOD)
	box(Vector3(head,4.413,.036),Vector3(w,.409,.061),SAWN,WOOD)
	soft(Vector3(head,4.632,.041),Vector3(w,.052,.076),.008,BEECH,WOOD)
	grain=1
	var low=4.652
	var height=y-.026-low
	var count_bars=15 if north else 11
	for i in count_bars:
		var x=head+(float(i)/(count_bars-1)-.5)*(w-.196)
		if north:
			turn(Vector3(x,low,.041),[Vector2(.019,0),Vector2(.015,.03),
				Vector2(.012,height*.48),Vector2(.017,height*.8),Vector2(.019,height)],SAWN,WOOD,10)
		else:
			soft(Vector3(x,low+height*.5,.041),Vector3(.096,height,.043),.012,SAWN,WOOD)
		var pin=Vector3(x,y,.084)
		rod(pin,pin+Vector3.BACK*.006,.011,CLASP,METAL,10)
	for side in [-1,1]:
		var x=head+side*(half-.066)
		var pad=Vector3(x,crest-.112,.106)
		rod(pad,pad+Vector3.BACK*.007,.027,JOINT,WOOD,20)
		rod(pad,pad+Vector3.BACK*.01,.021,CLASP,METAL,20)

func mattress():
	var bed_end=nose-.127
	var start=.082
	var h=.201 if north else .217
	soft(Vector3(0,SEAT-h*.5,(bed_end+start)*.5),Vector3(half*2.-.103,h,bed_end-start),
		.069,Color("cbb8a2"),CLOTH,Basis.IDENTITY,.043)
	for y in [SEAT-.036,SEAT-h+.035]:
		soft(Vector3(0,y,(bed_end+start)*.5),Vector3(half*2.-.099,.015,bed_end-start+.005),
			.069,hem,CLOTH,Basis.IDENTITY,.005)

## (depth in the room, lift off ticking, seam). The turn-down is the
## short roll at the head. The last rows tuck in behind the foot rail.
func counterpane():
	var tail=nose-.172
	var top=4.467 if north else 4.522
	var rows=[[.441,-.061,0],[.418,-.022,0],[.433,.003,0],[.484,.022,0],[.563,.025,0],
		[.678,.016,0],[.695,.017,1],[.701,.017,2],[.72,.015,2],[.729,.012,1],[.739,-.001,0],
		[.747,-.007,1],[.771,-.001,0]]
	for i in 24: rows.append([lerpf(.791,tail-.042,i/23.),0.,0])
	for e in [[-.011,-.003],[.019,-.014],[.027,-.031],[.029,-.077],[.043,-.136],[.04,-.221]]:
		rows.append([tail+e[0],e[1],0])
	# Cross-section from left binding to right binding, continuous across
	# the folds. UV follows the fabric over the edge, never the floor.
	var hem_len=.333 if north else .344
	var rim=half-.033
	var edge=[
		[-.002,-hem_len+.019,2],[.007,-hem_len,2],[.014,-hem_len+.006,2],
		[.016,-hem_len+.018,2],[.016,-hem_len+.023,1],[.016,-hem_len+.034,0],
		[.012,-.226,0],[.006,-.141,0],[.003,-.073,0],[0.,-.04,0],
		[-.009,-.018,0],[-.033,-.006,0],[-.072,0.,0]]
	var columns=[]
	for item in edge: columns.append([-rim-item[0],item[1],item[2]])
	for j in 32: columns.append([lerpf(-rim+.096,rim-.096,j/31.),0.,0])
	for j in range(edge.size()-1,-1,-1):
		columns.append([rim+edge[j][0],edge[j][1],edge[j][2]])
	var verts=PackedVector3Array()
	var local_uv=PackedVector2Array()
	var rgb=PackedColorArray()
	for i in rows.size():
		var v=rows[i]
		for j in columns.size():
			var u=columns[j]
			var x=float(u[0]); var z=float(v[0])
			var drop=-float(u[1])/hem_len
			var corner=smoothstep(.23,.4,drop)*smoothstep(tail-.21,tail,z)
			var lip=(1.-smoothstep(.4,.85,z))
			var waves=.007*sin(22*x+3*z)+.014*sin(6*x-4*z)
			z+=lip*(.024*sin(x*4.2)+waves)
			var pressed=smoothstep(1.5,1.71,z)
			var billow=(.0031*sin(15*x+6*z)+.0055*cos(9*x-9*z)+.0014*cos(28*x+4*z))*(1.-pressed)
			var fold=sin(z*18.+x)*.66+sin(36.*z+1.78)*.34
			x+=signf(x)*drop*(1.-pressed)*(.009+.006*fold)
			x-=signf(x)*corner*.041
			var y=top+v[1]+u[1]+billow+(1.-pressed)*drop*.028*fold+corner*(.046+.146*smoothstep(.045,.194,-float(v[1])))
			verts.append(Vector3(x,y,z))
			var cloth_v=(v[0]-.406+absf(v[1])*.73)/(tail-.14)
			var cloth_u=.5+(u[0]+signf(x)*drop*.288)/2.31
			local_uv.append(Vector2(cloth_u,cloth_v))
			var c=dye
			if u[2]==2 or v[2]==2: c=hem
			elif u[2]==1 or v[2]==1: c=IVORY
			elif i<7: c=IVORY.lerp(dye,.18)
			else: c=c.darkened(.064*drop*(1.-fold)+.044*smoothstep(1.43,1.7,z))
			rgb.append(c)
	use(PATCH)
	var stride=columns.size()
	for i in rows.size():
		for j in stride:
			var id=i*stride+j
			var dx=verts[id+int(j<stride-1)]-verts[id-int(j>0)]
			var dz=verts[id+stride*int(i<rows.size()-1)]-verts[id-stride*int(i>0)]
			tool.set_uv(local_uv[id])
			point(verts[id],dz.cross(dx).normalized(),rgb[id])
		if i>0: join(count-stride*2,stride,false)

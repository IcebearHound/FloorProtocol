extends RefCounted
## The five sealed housing types in Backdrop/ContinuousNeighborhood only.
## Keep the pivot and the L return of the imported lot. Give every elevation
## real balcony depth and a stair core without a draw per house or window.
const TILE=preload("res://assets/fieldwork/walkup_courts.png")
const BRICK=preload("res://assets/fieldwork/walkup_brick.png")
const WALL=preload("res://shaders/walkup.gdshader")
const SQUARE=[Vector2(0,17),Vector2(17,17),Vector2(17,0),Vector2(0,0)]
const CORNER=[Vector2(0,18),Vector2(21,18),Vector2(21,-9),Vector2(9,-9),Vector2(9,0),Vector2(0,0)]
# Starting on +Z, clockwise: window, loggia, entry stair, kitchen,
# blind service stack, secondary stair. On -X the gate is at z=7.5
# (L) or z=8.5 (square), exactly where the original recess stood.
const KIND={"w":0,"b":1,"g":2,"k":3,"p":4,"s":5}
const STOCK={
	"urban/flat_Lshape_large_alt":[9,TILE,["bbwkwwb","wbbwswbbw","kwpk","wkw","kwp","bwgkwb"]],
	"urban/flat_square_concrete":[5,TILE,["bwkwb","kwspk","wbbww","wwgkb"]],
	"urban/flat_Lshape":[5,BRICK,["wwbbsww","bwwbwbbwk","kppw","pkw","wwk","bwgwwb"]],
	"urban/flat_square_brick":[5,BRICK,["kwspk","bwwbb","wpkkw","bwgww"]],
	"urban/flat_Lshape_vertical_stripes":[9,TILE,["wbbsbbw","bwwkwkwwb","pksk","wkw","wpk","kwgwbw"]]
}
const CHALK=Color("c0b9a8")
const LIME=Color("aba999")
const IRON=Color("526562")
const CAP=Color("757771")
const SOOT=Color("414846")
const MAIN=6
var tool=SurfaceTool.new()
var count=0
var faces=0
var floors: int
var eaves: float
var corners: Array

static func matches(source: MultiMeshInstance3D) -> bool:
	var recipe=STOCK.get(source.get_meta("asset_source",""))
	if not recipe: return false
	var model=source.multimesh.mesh
	if model.get_surface_count()!=1: return false
	var size=Vector3(17,17,17) if recipe[2].size()==4 else Vector3(21,29 if recipe[0]==9 else 17,27)
	var start=Vector3.ZERO if recipe[2].size()==4 else Vector3(0,0,-9)
	var box=model.get_aabb()
	return box.position.distance_to(start)<.02 and box.size.distance_to(size)<.02

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,kind:=MAIN,key:=0,bottom:=0.,top:=1.):
	var normal=(c-a).cross(b-a).normalized()
	tool.set_normal(normal)
	tool.set_color(tint)
	tool.set_uv2(Vector2(kind,key))
	tool.set_uv(Vector2(0,bottom)); tool.add_vertex(a)
	tool.set_uv(Vector2(0,top)); tool.add_vertex(b)
	tool.set_uv(Vector2(1,top)); tool.add_vertex(c)
	tool.set_uv(Vector2(1,bottom)); tool.add_vertex(d)
	for i in [0,1,2,0,2,3]: tool.add_index(count+i)
	count+=4
	faces+=6

func box(center: Vector3,size: Vector3,dye: Color,rot:=Basis.IDENTITY):
	var h=size*.5
	for i in 3:
		var x=rot[(i+1)%3]*h[(i+1)%3]
		for sign_y in [-1.,1.]:
			var p=center+rot[i]*h[i]*sign_y
			var y=rot[(i+2)%3]*h[(i+2)%3]*sign_y
			quad(p-x-y,p-x+y,p+x+y,p+x-y,dye)

func floor_plate(x: float,z: float,w: float,depth: float):
	var o=Vector3(x,eaves,z)
	var r=Vector3.RIGHT*w
	var f=Vector3.FORWARD*depth
	quad(o,o+f,o+f+r,o+r,CAP)

func elevation(edge: int,run: String):
	var a: Vector2=corners[edge]
	var b: Vector2=corners[(edge+1)%corners.size()]
	var right=Vector3(b.x-a.x,0,b.y-a.y).normalized()
	var start=Vector3(a.x,0,a.y)
	var width=right*a.distance_to(b)/run.length()
	var top=Vector3.UP*eaves
	var first=top/floors
	var out=right.cross(Vector3.UP)
	var ledge=out*.797
	for j in run.length():
		var p=start+width*j
		var kind: int=KIND[run[j]]
		var key=edge*12+j
		if kind!=1:
			quad(p,p+top,p+width+top,p+width,Color.WHITE,kind,key,0.,float(floors))
			continue
		# No coincident faces behind a projection or between joined loggias.
		quad(p,p+first,p+width+first,p+width,Color.WHITE,0,key)
		var q=p+ledge
		quad(q+first,q+top,q+width+top,q+width+first,Color.WHITE,1,key,1.,float(floors))
		quad(p+first,q+first,q+width+first,p+width+first,IRON)
		quad(q+top,p+top,p+width+top,q+width+top,CHALK)
		if j==0 or run[j-1]!="b":
			quad(p+first,p+top,q+top,q+first,LIME)
		if j+1==run.length() or run[j+1]!="b":
			quad(q+width+first,q+width+top,p+width+top,p+width+first,LIME)
	var end=start+width*run.length()
	var lip=top+Vector3.UP
	quad(start+top,start+lip,end+lip,end+top,CHALK)
	quad(end+top,end+lip,start+lip,start+top,CAP)

func parapet(edge: int):
	var a: Vector2=corners[edge]
	var b: Vector2=corners[(edge+1)%corners.size()]
	var right=Vector3(b.x-a.x,0,b.y-a.y).normalized()
	var centre=Vector3((a.x+b.x)*.5,eaves+.942,(a.y+b.y)*.5)
	box(centre,Vector3(a.distance_to(b)+(.25 if edge%2==0 else -.25),.138,.25),IRON,Basis(right,Vector3.UP,right.cross(Vector3.UP)))

func stair_head(at: Vector3):
	box(at+Vector3.UP*1.368,Vector3(3.88,2.786,3.158),LIME)
	box(at+Vector3.UP*2.816,Vector3(4.297,.231,3.553),IRON)
	var a=at+Vector3(-1.382,1.423,1.584)
	quad(a,a+Vector3.UP*.81,a+Vector3(2.773,.81,0),a+Vector3.RIGHT*2.773,SOOT)

func solar(at: Vector3):
	var slope=Basis(Vector3.RIGHT,.731)
	box(at+Vector3.UP*.743,Vector3(2.08,.09,2.177),Color("3c5161"),slope)
	box(at+Vector3(0,1.724,-.845),Vector3(2.24,.441,.431),CHALK,slope)
	box(at+Vector3(.82,.823,-.82),Vector3(.071,1.706,.083),IRON)
	box(at+Vector3(-.82,.823,-.82),Vector3(.071,1.706,.083),IRON)

func build(source: MultiMeshInstance3D) -> ArrayMesh:
	return build_lot(source.get_meta("asset_source"))

func build_lot(key: String) -> ArrayMesh:
	var stock=STOCK[key]
	var runs: Array=stock[2]
	floors=stock[0]
	corners=SQUARE if runs.size()==4 else CORNER
	eaves=28. if floors==9 else 16.
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge in runs.size(): elevation(edge,runs[edge])
	if runs.size()==4:
		floor_plate(0.,17.,17.,17.)
	else:
		floor_plate(0.,18.,21.,18.)
		floor_plate(9.,0.,12.,9.)
	var hut=Vector3(3.607,eaves,8.5 if runs.size()==4 else 7.5)
	stair_head(hut)
	if floors==9: stair_head(Vector3(17.,eaves,4.25))
	var wide=faces
	# Keep the core in silhouette at every distance. Flues, copings and
	# the paired solar cylinders leave the index list as they go subpixel.
	for edge in runs.size(): parapet(edge)
	var rear=Vector3(13.5,eaves,3.63 if runs.size()==4 else -5.607)
	for dx in [0.,1.47]:
		box(rear+Vector3(dx,.959,0),Vector3(.815,1.977,.715),Color("92715e"))
		box(rear+Vector3(dx,2.009,0),Vector3(1.053,.176,.937),CAP)
	var medium=faces
	solar(Vector3(8.34,eaves,14.178))
	if runs.size()!=4: solar(Vector3(11.164,eaves,14.178))
	var mast=hut+Vector3(.982,2.928,.549)
	box(mast+Vector3.UP*1.88,Vector3(.079,3.811,.079),IRON)
	box(mast+Vector3.UP*3.5,Vector3(2.965,.071,.11),SOOT)
	for i in 4:
		box(mast+Vector3(-1.2+.793*i,3.55,0),Vector3(.068,.056,1.87-i*.354),CAP)
	var arrays=tool.commit_to_arrays()
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var lods={.164:indices.slice(0,medium),.573:indices.slice(0,wide)}
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	var mat=ShaderMaterial.new()
	mat.shader=WALL
	mat.set_shader_parameter("sheet",stock[1])
	mat.set_shader_parameter("brick",stock[1]==BRICK)
	mat.set_shader_parameter("roof_height",eaves)
	result.surface_set_material(0,mat)
	return result

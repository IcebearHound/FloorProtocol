extends "res://scripts/campaign/casting_surface.gd"
## PublicApron uses map metres before the B02 offset. Only two visual
## batches: the wear film and the fixed metalwork. Never build a support.
const Thresholds=preload("res://scripts/campaign/huaiyin_shop_thresholds.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const DECK=Thresholds.DECK
const CORNER=Vector3(-98.28613,0.,15.90971)
const OXIDE=Color("657270")
const RECESS=Color("232427")
const FLASH=Color("c2c8bd")

class ApronFilm extends RefCounted:
	var surface=SurfaceTool.new()

	func _init():
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	# UV is measured from the lip, in metres along and into the walk.
	# Retain the actual bevel triangles, including the two vertical ends.
	func sheet(paving,at: Vector3,out: Vector3,kind: int,half:=0.):
		var along=Vector3(out.z,0,-out.x)
		var v=paving.faces
		for k in range(0,v.size(),3):
			var n=(v[k+2]-v[k]).cross(v[k+1]-v[k]).normalized()
			var face=n.y<.5
			for j in range(k,k+3):
				var d=v[j]-at
				surface.set_uv(Vector2(d.dot(along),v[j].y if face else -d.dot(out)))
				surface.set_uv2(Vector2(2 if face and kind==1 else kind,half))
				surface.set_normal(n)
				surface.add_vertex(v[j]+(out if face else Vector3.UP)*.0016)

	func walk(at: Vector3,out: Vector3,half: float,left: float,right: float,depth: float):
		var paving=Thresholds.Paving.new()
		Thresholds.pocket(paving,at,out,half)
		var across=Vector3(out.z,0,-out.x)
		var rear=at-out*Thresholds.DEPTH
		var shoulder=half+.4
		paving.quad(at-out*depth-across*shoulder,at-out*depth+across*shoulder,
			rear+across*shoulder,rear-across*shoulder)
		for ends in [[left,-shoulder],[shoulder,right]]:
			var a=at+across*ends[0]
			var b=at+across*ends[1]
			paving.quad(a-out*depth,b-out*depth,b,a)
			paving.quad(a,b,b-Vector3.UP*DECK,a-Vector3.UP*DECK)
		sheet(paving,at,out,1,half)

	func lay():
		walk(Vector3(-112.8,DECK,16.8591),Vector3.BACK,.79,-3.21,5.25,1.164)
		walk(Vector3(-99.44222,DECK,9.344),Vector3.LEFT,.64,-1.135,6.565,1.155)
		var floor_sheet=Thresholds.Paving.new()
		floor_sheet.along_z(-116.01,-99.44222,16.8591,22.74,0.,0.)
		floor_sheet.along_z(-107.2788,-99.44222,8.22,16.8591,0.,0.)
		floor_sheet.along_z(-99.44222,-93.78,CORNER.z,18.11,0.,0.)
		sheet(floor_sheet,Vector3.ZERO,Vector3.BACK,0)
		# Return round the two real masonry planes, ending before the
		# bathroom jamb. No sheet across its door or either threshold.
		for out in [Vector3.LEFT,Vector3.BACK]:
			var wall=Thresholds.Paving.new()
			var west=out==Vector3.LEFT
			var a=CORNER+Vector3.UP*DECK+Vector3.FORWARD*6.02 if west else CORNER
			var b=CORNER+Vector3.UP*DECK if west else CORNER+Vector3.RIGHT*4.506
			var head=Vector3.UP*(3.455-DECK if west else 3.455)
			wall.quad(a+head,b+head,b,a)
			sheet(wall,CORNER,out,3 if west else 4)
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://shaders/forecourt_apron.gdshader")
		mat.set_shader_parameter("grit",preload("res://assets/forecourt/concrete.png"))
		mat.set_shader_parameter("wash",preload("res://assets/fieldwork/old_zinc.png"))
		mat.render_priority=-3
		surface.set_material(mat)
		return surface.commit()

# The shop gully occupies the 1.44 m spare between the white cradle and
# crossing. The other grate seats the downpipe, not a second service pit.
func grate(at: Vector3,width: float,bars: int):
	box(at+Vector3.UP*.002,Vector3(width,.004,.172),RECESS)
	for side in [-1,1]:
		box(at+Vector3(0,.004,side*.083),Vector3(width,.006,.014),FLASH,ZINC)
		box(at+Vector3((width-.042)*.5*side,.005,0),Vector3(.042,.006,.15),OXIDE,ZINC)
		rod(at+Vector3((width-.042)*.5*side,.008,0),at+Vector3((width-.042)*.5*side,.01,0),.01,RECESS,PAINT,6)
	var step=(width-.084)/bars
	for i in bars:
		var x=(i+.5-bars*.5)*step
		box(at+Vector3(x,.005,0),Vector3(step*.49,.006,.148),FLASH,ZINC)
	box(at+Vector3.UP*.004,Vector3(width-.08,.005,.012),OXIDE,ZINC)

func vent(z: float):
	# Rain hood over high-level extraction, well above the side door.
	var at=Vector3(z,2.672,0.)
	box(at,Vector3(1.085,.533,.026),RECESS)
	for side in [-1,1]:
		box(at+Vector3(side*.532,0,.031),Vector3(.04,.571,.084),FLASH,ZINC)
	box(at+Vector3(0,-.265,.043),Vector3(1.133,.044,.118),FLASH,ZINC)
	for j in 6:
		var blade=at+Vector3(0,.19-j*.078,.045)
		box(blade,Vector3(1.03,.018,.11),Color("93a19c"),ZINC,Basis(Vector3.RIGHT,.54))
	box(at+Vector3(0,.278,.079),Vector3(1.166,.026,.199),FLASH,ZINC,Basis(Vector3.RIGHT,.18))
	box(at+Vector3(0,.25,.173),Vector3(1.166,.038,.018),OXIDE,ZINC)

func annex():
	# Folded edge follows the existing concrete parapet; the brickwork
	# continues behind a narrow rendered splash course down to each grade.
	for west in [true,false]:
		pose=Transform3D(Basis(Vector3.UP,-PI*.5) if west else Basis.IDENTITY,CORNER)
		var x=-3.85 if west else 2.253
		var span=7.71 if west else 4.52
		var offset=.084 if west else .055
		box(Vector3(x,3.56,offset),Vector3(span+.14,.085,.026),FLASH,ZINC)
		box(Vector3(x,3.51,offset-.005),Vector3(span+.13,.02,.012),RECESS)
		for j in (5 if west else 3):
			var seam=x+span*((j+.5)/(5. if west else 3.)-.5)
			box(Vector3(seam,3.566,offset),Vector3(.034,.089,.038),OXIDE,ZINC)
		var edge=-3.01 if west else x
		box(Vector3(edge,.39,.013),Vector3(6.02 if west else span,.039,.041),Color("948777"))
		if west:
			vent(-4.4); vent(-1.72)
	# Scupper and shoe for the roof above the right-hand return.
	var pipe=Vector3(.495,0,.103)
	box(pipe+Vector3(0,3.37,.012),Vector3(.284,.238,.236),OXIDE,ZINC)
	box(pipe+Vector3(0,3.479,.012),Vector3(.32,.046,.245),FLASH,ZINC)
	rod(pipe+Vector3.UP*.435,pipe+Vector3.UP*3.27,.058,FLASH,ZINC,12)
	for h in [.533,1.973,3.166]:
		box(pipe+Vector3(0,h,-.067),Vector3(.226,.054,.082),OXIDE,ZINC)
		rod(pipe+Vector3.UP*(h-.03),pipe+Vector3.UP*(h+.03),.069,OXIDE,ZINC,12)
	sweep(PackedVector3Array([pipe+Vector3.UP*.49,pipe+Vector3.UP*.197,pipe+Vector3(0,.134,.025),
		pipe+Vector3(0,.094,.076),pipe+Vector3(0,.094,.138)]),.073,Color("434443"),PAINT,12)
	rod(pipe+Vector3(0,.094,.137),pipe+Vector3(0,.094,.142),.055,RECESS,PAINT,12)
	rod(pipe+Vector3.UP*.446,pipe+Vector3.UP*.498,.086,OXIDE,ZINC,12)
	grate(Vector3(.495,0,.32),.536,10)

static func fit(yard: Node3D):
	var kit=new()
	kit.grate(Vector3(-108.405,0,16.97),1.24,26)
	kit.annex()
	var metal=kit.attach(yard,"ApronDrainage")
	var layer=kit.mount_mesh(yard,"ApronWear",ApronFilm.new().lay())
	for part in [metal,layer]:
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.set_meta(&"optical_only",true)
		Street.detail(part,36.)

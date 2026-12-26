extends "res://scripts/campaign/field_hardware.gd"
## One display per well, derived exclusively from the shared container.
## Three AA cells fit the rails, with any additional stock on the label.
const RED=Color("aa3d31")
const CANVAS=Color("d8ceac")
const DEVICES={"lure":"exploration/Voice_Recorder","tool":"exploration/Spirit_Box","detector":"exploration/EMF_Detector"}
const Battery=preload("res://scripts/campaign/nickel_cell.gd")
var cells=[]

# The tray, the local palm and the other player's hand use the same object.
# Its bottom is y=0, its controls face upward, and no label faces the camera.
func fit(key: String,library):
	match key:
		"aid": pad()
		"fuse": cartridge()
		"battery":
			var cell=Battery.cell()
			add_child(cell)
			cell.rotation.z=-PI*.5
			settle(library,cell)
		_:
			var model=library.place(self,DEVICES[key],Vector3.ZERO,.162,-1)
			var bounds=library.bounds(model)
			if bounds.size.y>bounds.size.z: model.rotation.x=PI/2
			if key=="lure": model.rotate_z(PI*.5)
			settle(library,model)
			if key=="detector": preload("res://scripts/campaign/induction_meter.gd").fit(self)

func cartridge():
	const Form=preload("res://scripts/campaign/residential_mesh.gd")
	var b=Form.new()
	var axis=Basis(Vector3.BACK,-PI/2)
	var centre=Vector3.UP*.0195
	# Glazed ceramic fuse, fluted shoulders, formed ferrules and brass
	# contact studs. The rims, not the tube, come to rest on the shelf.
	b.turn(centre,[Vector2(.015,-.059),Vector2(.0157,-.047),Vector2(.0157,.047),Vector2(.015,.059)],PAPER,b.GLAZE,32,axis)
	var copper=Color("d7a664")
	for side in [-1,1]:
		var rot=Basis(Vector3.BACK,-PI/2*side)
		for j in 4:
			var x=.033+.006*j
			b.turn(centre,[Vector2(.0156,x),Vector2(.017,x+.001),Vector2(.017,x+.003),Vector2(.0154,x+.0042)],Color("ded2b3"),b.GLAZE,24,rot)
		b.turn(centre,[Vector2(.014,.055),Vector2(.018,.055),Vector2(.0195,.056),Vector2(.0195,.06),Vector2(.018,.0605),Vector2(.018,.074),Vector2(.017,.077),Vector2(.014,.078),Vector2(.012,.076),Vector2(.007,.077)],copper,b.METAL,32,rot)
		b.turn(centre,[Vector2(.0182,.061),Vector2(.0182,.064)],INK,b.PAINT,32,rot)
		b.turn(centre,[Vector2(.009,.076),Vector2(.009,.079),Vector2(.007,.08),Vector2(.007,.087),Vector2(.0058,.0885),Vector2(0,.0885)],Color("e6dacc"),b.METAL,20,rot)
		for j in 24:
			var dir=Vector3.UP.rotated(Vector3.RIGHT,TAU*j/24.)
			b.rod(centre+dir*.0178+Vector3.RIGHT*.065*side,centre+dir*.0178+Vector3.RIGHT*.073*side,.00068,copper,b.METAL,5)
		b.turn(centre,[Vector2(.01593,.022),Vector2(.01593,.026)],TEAL,b.PAINT,32,rot)
		b.turn(centre,[Vector2(.01595,.019),Vector2(.01595,.02)],CAST,b.PAINT,32,rot)
		# A short witness stripe on the insulated sleeve.
		for j in 8:
			var face=Basis(Vector3.RIGHT,j*PI/4.)
			b.box(centre+face.z*.01605,Vector3(.004,.001,.00055),TEAL,b.PAINT,face)
	b.turn(centre,[Vector2(.016,-.015),Vector2(.016,.015)],Color("eb992b"),b.PAINT,32,axis)
	for j in 4:
		var face=Basis(Vector3.RIGHT,j*PI*.5)
		for offset in [-1,1]:
			b.box(centre+face*Vector3(.004*offset,0,.01625),Vector3(.012,.0025,.0006),INK,b.PAINT,face*Basis(Vector3.BACK,-.55))
		b.box(centre+face.z*.01633,Vector3(.004,.007,.0007),INK,b.PAINT,face)
	b.mount(self,"CeramicLink")

func batteries(library):
	for i in 3:
		var cell=Battery.cell(.129)
		add_child(cell)
		cell.rotation.x=PI*.5
		cell.rotation.y=PI if i==1 else 0.
		settle(library,cell)
		cells.append(cell)

func amount(count: int):
	var n=clampi(count,0,cells.size())
	for i in cells.size():
		cells[i].visible=i<n
		cells[i].position.x=.054*(i-(n-1)*.5)

func settle(library,model):
	var ext=library.bounds(model)
	model.position-=Vector3(ext.get_center().x,ext.position.y,ext.get_center().z)

# Sewn, rounded corners around a narrow dark zipper. Use one mesh, with
# the same red fabric band and cross as the item in the bag.
func pad():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows=[Vector2(.0,.013),Vector2(.006,.006),Vector2(.013,.002),Vector2(.028,.0),Vector2(.03,.003),Vector2(.034,.003),Vector2(.036,.0),Vector2(.049,.002),Vector2(.057,.009),Vector2(.060,.017)]
	for j in rows.size():
		var row=rows[j]
		for i in 24:
			var corner=int(i/6)
			var angle=(corner+float(i%6)/5.)*PI*.5
			var radial=Vector2(cos(angle),sin(angle))
			var q=Vector2(.061,.035)*[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)][corner]+radial*(.023-row.y)
			var slope=rows[mini(rows.size()-1,j+1)]-rows[maxi(0,j-1)]
			st.set_normal(Vector3(radial.x*slope.x,slope.y,radial.y*slope.x).normalized())
			st.set_color((CAST if j in [4,5] else CANVAS).srgb_to_linear())
			st.add_vertex(Vector3(q.x,row.x,q.y))
			if j==0: continue
			var a=(j-1)*24+i; var b=(j-1)*24+(i+1)%24
			for idx in [a,b,a+24,b,b+24,a+24]: st.add_index(idx)
	var start=(rows.size()-1)*24
	for i in range(1,23):
		for idx in [start,start+i,start+i+1,0,i+1,i]: st.add_index(idx)
	var shell=StandardMaterial3D.new()
	shell.vertex_color_use_as_albedo=true; shell.roughness=.87
	st.set_material(shell)
	var model=MeshInstance3D.new(); model.mesh=st.commit(); add_child(model)
	# Soft woven band, a pair of stitched hems and one zipper pull. Use
	# the same indexed ribbon when the kit is turned over in inspection.
	var b=preload("res://scripts/campaign/residential_mesh.gd").new()
	for i in 2:
		var side=1 if i else -1
		for j in range(1,rows.size()):
			var a: Vector2=rows[j-1]; var z: Vector2=rows[j]
			var link=z-a
			var mid=(a+z)*.5
			var at=Vector3(0,mid.x,side*(.059-mid.y))
			var rot=Basis(Vector3.RIGHT,-side*link.angle())
			b.box(at,Vector3(.062,link.length()+.001,.0022),RED,b.CLOTH,rot)
			for end in [-1,1]:
				b.box(at+rot*Vector3(end*.028,0,side*.001),Vector3(.0012,link.length()+.001,.0008),Color("f07f61"),b.CLOTH,rot)
		var h=.061 if side>0 else -.001
		b.box(Vector3(0,h,0),Vector3(.062,.0024,.12-2.*rows[-1 if i else 0].y),RED,b.CLOTH)
		for end in [-1,1]:
			for dash in 12:
				b.box(Vector3(end*.028,h+side*.00145,-.0385+dash*.007),Vector3(.0012,.0008,.0046),Color("e5be94"),b.CLOTH)
	b.box(Vector3(0,.0626,0),Vector3(.043,.001,.013),PAPER,b.CLOTH)
	b.box(Vector3(0,.063,0),Vector3(.013,.001,.043),PAPER,b.CLOTH)
	for i in 5:
		b.box(Vector3(.045,.0603,-.022+i*.01),Vector3(.016,.001,.002),Color("9d896c"),b.PAINT)
	b.soft(Vector3(.054,.032,.057),Vector3(.014,.007,.012),.002,TRIM,b.METAL)
	for h in [.028,.035]:
		b.rod(Vector3(.034,h,.064),Vector3(.054,h,.064),.0016,b.BRASS)
	for end in [.034,.054]:
		b.rod(Vector3(end,.028,.064),Vector3(end,.035,.064),.0016,b.BRASS)
	b.soft(Vector3(.036,.0315,.064),Vector3(.009,.009,.004),.001,INK,b.PAINT)
	b.mount(self,"SewnStrap")

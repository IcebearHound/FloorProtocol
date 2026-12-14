extends "res://scripts/campaign/field_hardware.gd"
## One display per well, derived exclusively from the shared container.
## Three AA cells fit the rails, with any additional stock on the label.
const RED=Color("aa3d31")
const CANVAS=Color("d8ceac")
const DEVICES={"lure":"exploration/Voice_Recorder","tool":"exploration/Spirit_Box","detector":"exploration/EMF_Detector"}
var cells=[]

# The tray, the local palm and the other player's hand use the same object.
# Its bottom is y=0, its controls face upward, and no label faces the camera.
func fit(key: String,library):
	match key:
		"aid": pad()
		"fuse": cartridge()
		"battery":
			var cell=library.place(self,"survival/Battery",Vector3.ZERO,.078,-1)
			cell.rotation.z=-PI*.5
			settle(library,cell)
		_:
			var model=library.place(self,DEVICES[key],Vector3.ZERO,.162,-1)
			var bounds=library.bounds(model)
			if bounds.size.y>bounds.size.z: model.rotation.x=PI/2
			if key=="lure": model.rotate_z(PI*.5)
			settle(library,model)

func cartridge():
	for row in [[0.,.127,.016,PAPER],[0.,.026,.0164,PAINT],[-.018,.005,.0164,TEAL],[.018,.005,.0164,TEAL]]:
		sleeve(row[0],row[1],row[2],row[3])
	for side in [-1,1]:
		sleeve(side*.068,.022,.019,Color("c19859"))
		sleeve(side*.062,.004,.0195,CAST)
		sleeve(side*.083,.011,.008,TRIM)

func sleeve(x: float,length: float,radius: float,color: Color):
	var part=MeshInstance3D.new()
	var body=CylinderMesh.new()
	body.top_radius=radius; body.bottom_radius=radius; body.height=length; body.radial_segments=24
	var material=StandardMaterial3D.new(); material.albedo_color=color
	material.metallic=.56 if absf(x)>.05 else .08
	material.roughness=.42
	part.mesh=body; part.material_override=material
	part.rotation.z=PI*.5; part.position=Vector3(x,.0195,0)
	add_child(part)

func batteries(library):
	for i in 3:
		var cell=library.place(self,"survival/Battery",Vector3.ZERO,.129,-1)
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
		for idx in [start,start+i,start+i+1]: st.add_index(idx)
	var shell=StandardMaterial3D.new()
	shell.vertex_color_use_as_albedo=true; shell.roughness=.87
	st.set_material(shell)
	var model=MeshInstance3D.new(); model.mesh=st.commit(); add_child(model)
	for side in [-1,1]:
		plate(self,Vector3(side*.027,.031,0),Vector3(.007,.062,.119),RED)
	plate(self,Vector3(0,.061,0),Vector3(.058,.004,.112),RED)
	for dim in [Vector3(.041,.002,.013),Vector3(.013,.002,.042)]:
		plate(self,Vector3(0,.064,0),dim,PAPER)
	for i in 5:
		plate(self,Vector3(.045,.062,-.022+i*.01),Vector3(.016,.001,.002),Color("9d896c"))
	plate(self,Vector3(.054,.032,.06),Vector3(.014,.007,.016),TRIM)
	plate(self,Vector3(.044,.026,.07),Vector3(.03,.006,.008),INK)

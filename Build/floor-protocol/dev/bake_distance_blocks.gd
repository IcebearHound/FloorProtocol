extends SceneTree
## Bake the five elevations of each reviewed city block. Render its real
## materials in an isolated world. No player camera, sky or time-of-day
## lighting is imprinted on the distant skin. Run with Forward+.
const DIM=512
const CELLS={
	"006": AABB(Vector3(-7.,0.,-12.),Vector3(12.,17.,12.)),
	"009": AABB(Vector3(-9.,0.,-16.),Vector3(20.,28.,16.)),
	"012": AABB(Vector3(-7.,0.,-12.),Vector3(14.,25.,12.))
}
const NORMALS=[Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.UP]
const RIMS={"006":.215,"009":.291,"012":.507}
var folder: String
var view: SubViewport
var camera: Camera3D
var stand: MeshInstance3D

func _initialize():
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty() or DisplayServer.get_name()=="headless":
		quit(2); return
	call_deferred("bake")

func rig():
	view=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(DIM,DIM)
	view.msaa_3d=Viewport.MSAA_4X
	view.mesh_lod_threshold=.05
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	camera=Camera3D.new()
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("786c59")
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	camera.make_current()
	stand=MeshInstance3D.new()
	view.add_child(stand)

func dress(mesh: ArrayMesh) -> bool:
	stand.mesh=mesh
	for i in mesh.get_surface_count():
		var m=mesh.surface_get_material(i) as StandardMaterial3D
		if not m: return false
		var clean=m.duplicate()
		clean.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		clean.next_pass=null
		clean.emission_enabled=false
		stand.set_surface_override_material(i,clean)
	return true

func expose(plate: Image,index: int):
	for tick in 4:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var image=view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	plate.blit_rect(image,Rect2i(0,0,DIM,DIM),Vector2i(index%3,index/3)*DIM)

func panel(st: SurfaceTool,index: int,pose: Transform3D,face: Rect2,depth: float):
	var base=Vector2(index%3,index/3)
	st.set_normal(pose.basis.z)
	for uv in [Vector2.ZERO,Vector2.UP,Vector2(1,-1),Vector2.ZERO,Vector2(1,-1),Vector2.RIGHT]:
		var p=face.position+face.size*Vector2(uv.x,-uv.y)
		var unit=.5*Vector2.ONE+Vector2(p.x,-p.y)/camera.size
		st.set_uv((base+unit)/Vector2(3.,2.))
		st.add_vertex(pose*Vector3(p.x,p.y,depth))

func skin(key: String,source: ArrayMesh) -> bool:
	if not dress(source): return false
	var plate=Image.create(DIM*3,DIM*2,false,Image.FORMAT_RGB8)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box: AABB=CELLS[key]
	var rim: float=RIMS[key]
	var finish=box.size.y
	camera.size=finish+2.
	for index in NORMALS.size():
		var n= NORMALS[index]
		var t=Vector3.UP if n.y==0. else Vector3.FORWARD
		var axis=t.cross(n)
		var pose=Transform3D(Basis(axis,t,n),box.get_center())
		camera.transform=pose.translated(n*66.)
		await expose(plate,index)
		var x=.5*box.size.dot(axis.abs())
		var y=.5*box.size.dot(t.abs())
		var z=.5*box.size.dot(n.abs())
		if index==4:
			panel(st,index,pose,Rect2(-x-rim,-y-rim,2.*(x+rim),2.*(y+rim)),z)
		else:
			# A small setback behind the actual coping. Preserve the
			# parapet's overhang in silhouette at grazing incidence.
			panel(st,index,pose,Rect2(-x,-y,x*2.,finish-.44),z)
			panel(st,index,pose,Rect2(-x-rim,y-.44,(x+rim)*2.,.44),z+rim)
			var lip=Transform3D(pose.basis*Basis(Vector3.RIGHT,PI*.5),pose*Vector3(0,y-.44,z))
			panel(st,index,lip,Rect2(-x-rim,0.,(x+rim)*2.,rim),.0)
	plate.generate_mipmaps()
	var texture=PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer=true
	texture.create_from_image(plate,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,.957)
	var m=StandardMaterial3D.new()
	m.albedo_texture=texture; m.roughness=.89
	m.metallic_specular=.21
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.resource_name="Eaves "+key
	st.set_material(m)
	var mesh=st.commit()
	mesh.custom_aabb=source.get_aabb()
	mesh.resource_name="Horizon "+key
	if plate.save_webp(folder.path_join(key+".webp"),false,.96)!=OK: return false
	print("EAVES ",key," faces ",mesh.get_faces().size()/3," stored ",texture.get_size()," bounds ",mesh.get_aabb())
	return ResourceSaver.save(mesh,folder.path_join("sky_"+key+".res"),ResourceSaver.FLAG_COMPRESS)==OK

func bake():
	rig()
	var map=load("res://scenes/neighborhood/huaiyin_v6.scn").instantiate()
	for key in CELLS:
		var piece=map.get_node("Backdrop/ContinuousNeighborhood/Scenery_"+key)
		if not await skin(key,piece.multimesh.mesh):
			map.free(); quit(1); return
	map.free()
	view.queue_free()
	await process_frame
	quit()

extends RefCounted
## Once a year the studio next door gave the couple a print. Nothing here
## is a task target. Don't label the photos, or explain the empty place.
const ALBUM=preload("res://assets/fieldwork/xiaoman_album.png")
const FLYERS=preload("res://assets/fieldwork/xiaoman_prints.png")
const WAX=preload("res://assets/fieldwork/xiaoman_soda.png")
const POSTERS=["048","049","051","053","059","064"]
const PHOTOS=["050","052","054","055","056","060","062","068"]
const NEXT_DOOR=6
const EMPTY=7
const FRIENDS=2

static func printed(paper: Texture2D) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=paper
	mat.roughness=.84; mat.metallic_specular=.18
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

static func sleeve(cup: MeshInstance3D,sun: bool):
	# The tapered side uses the top half of Godot's cylinder UV rectangle.
	# The star field wraps behind the hand, not through the logo.
	var wrap=MeshInstance3D.new()
	wrap.name="Sun" if sun else "Moon"
	var shell=CylinderMesh.new()
	shell.bottom_radius=.0388; shell.top_radius=.0456
	shell.height=.079; shell.radial_segments=36; shell.rings=0
	shell.cap_bottom=false; shell.cap_top=false
	wrap.mesh=shell; wrap.position.y=.0715
	wrap.rotation.y=.48 if sun else PI-.26
	var paper=printed(WAX)
	paper.uv1_scale=Vector3(1,.982,1)
	paper.uv1_offset.y=.004 if sun else .505
	wrap.material_override=paper
	wrap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cup.add_child(wrap)

static func photo(index: int) -> Rect2:
	return Rect2(.004+.5*(index%2),.004+.25*int(index/2),.492,.242)

# Small framed prints sit upright on the counter and the window table.
static func easel(factory,parent: Node3D,position: Vector3,yaw: float,width: float) -> MeshInstance3D:
	var frame=factory.mount(parent,position+Vector3.UP*(width*.275),yaw)
	var h=width*.55
	frame.rotation.x=-.13
	factory.plate(frame,Vector3.ZERO,Vector3(width,h,.009),Color("5a331f"))
	factory.plate(frame,Vector3(0,0,.0046),Vector3(width*.96,h-.012,.002),Color("ebdbbb"))
	factory.plate(frame,Vector3(0,-h*.49,0),Vector3(width+.01,.012,.069),Color("77462a"))
	var card=MeshInstance3D.new(); card.name="Souvenir"
	card.mesh=QuadMesh.new(); card.mesh.size=Vector2(width-.026,(width-.026)*.5)
	card.material_override=printed(ALBUM)
	card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.position.z=.0062; frame.add_child(card)
	for side in [-1,1]:
		var clip=factory.plate(frame,Vector3((width*.5-.012)*side,h*.5-.013,.007),Vector3(.024,.005,.0015),Color("987442"))
		clip.rotation.z=-side*.785
	expose(card,NEXT_DOOR)
	return card

static func expose(card: MeshInstance3D,index: int):
	if card.get_meta("photo",-1)==index:return
	var cell=photo(index)
	card.set_meta("photo",index)
	card.material_override.uv1_scale=Vector3(cell.size.x,cell.size.y,1)
	card.material_override.uv1_offset=Vector3(cell.position.x,cell.position.y,0)

static func hang(map: Node3D,host: Node3D):
	var room=map.get_node_or_null("Buildings/B06")
	if not room: return
	var prints=room.find_children("Decorative_Sign_*","MeshInstance3D",true,false)
	var pose=map.global_transform.affine_inverse()
	if prints.is_empty(): return
	var bounds=pose*prints.front().global_transform*prints.front().get_aabb()
	for node in prints: bounds=bounds.merge(pose*node.global_transform*node.get_aabb())
	var aisle=bounds.get_center().x
	# Retain the original pin locations, but leave some breathing room.
	# A pair of surfaces replaces a jumble of 28 unrelated adverts.
	for group in [POSTERS,PHOTOS]:
		var fly=group==POSTERS
		var sheet=SurfaceTool.new()
		sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
		var used=0
		for node in prints:
			var index=group.find(str(node.name).get_slice("_",2))
			if index<0: continue
			var wall=pose*node.global_transform*node.get_aabb()
			var normal=Vector3.RIGHT if wall.get_center().x<aisle else Vector3.LEFT
			var center=wall.get_center()+normal*.004
			var cell=Rect2(.003+(index%3)/3.,.004+int(index/3)*.5,.327,.492) if fly else photo(index)
			var extent=Vector2(.4,.60) if fly else Vector2(.48,.238)
			var tilt=Basis(normal,(index%3-1)*.042)
			for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var point=extent*(uv-Vector2(.5,.5))
				sheet.set_normal(normal)
				sheet.set_uv(cell.position+uv*cell.size)
				sheet.add_vertex(center+tilt*(Vector3.UP.cross(normal)*point.x-Vector3.UP*point.y))
			used+=1
		if used:
			var wall=MeshInstance3D.new()
			wall.name="Posters" if fly else "Album"
			sheet.set_material(printed(FLYERS if fly else ALBUM))
			wall.mesh=sheet.commit()
			wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wall.visibility_range_end=38.
			host.add_child(wall)
	if host.has_node("Posters") and host.has_node("Album"):
		for node in prints: node.hide()

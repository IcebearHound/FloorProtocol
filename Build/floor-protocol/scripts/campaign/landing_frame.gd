extends RefCounted
## The stair return is the inner face of A02/Home_004, just above Frame.
## Its plaster recedes by 1.735 mm over 2.586 m. Both layouts move the
## visual house and HouseA together; all dimensions below are house-local.
const Joinery=preload("res://scripts/campaign/residential_mesh.gd")
const PLASTER=Vector3(-2.394973,4.42,1.18)
const PRINT=Vector2(.936,.624)
const DEPTH=.022

static func hang(room: Node3D,mask: int,emulsion: Material) -> MeshInstance3D:
	var paper=QuadMesh.new()
	paper.size=PRINT
	var photo=MeshInstance3D.new()
	photo.name="LandingPrint"
	photo.basis=Basis(Vector3.UP,PI*.5-.00067085)
	photo.position=PLASTER+photo.basis.z*DEPTH
	photo.mesh=paper
	photo.material_override=emulsion
	photo.layers=mask
	photo.visibility_range_end=18.
	photo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(photo)

	var frame=Joinery.new()
	# Profile coordinates are (margin beyond the print, height off plaster).
	# A worn high arris, recessed quirk and small gilt sight edge.
	profile(frame,Joinery.WOOD,[
		[Vector2(.098,.0003),Color("493730")],
		[Vector2(.104,.006),Color("674838")],
		[Vector2(.104,.037),Color("79543e")],
		[Vector2(.099,.042),Color("bd915e")],
		[Vector2(.096,.043),Color("906343")],
		[Vector2(.083,.043),Color("85583e")],
		[Vector2(.080,.040),Color("ab7c51")],
		[Vector2(.079,.036),Color("48332c")],
		[Vector2(.076,.036),Color("553e30")],
		[Vector2(.074,.038),Color("986937")],
		[Vector2(.071,.038),Color("92633b")],
		[Vector2(.065,.031),Color("724c35")],
		[Vector2(.065,.024),Color("453327")]])
	# The last millimetre of the cut linen tucks *under* the photograph.
	profile(frame,Joinery.CLOTH,[
		[Vector2(.065,.024),Color("ad977d")],
		[Vector2(.057,.024),Color("e6decc")],
		[Vector2(.007,.024),Color("ede6d8")],
		[Vector2(.003,.021),Color("b6a58d")],
		[Vector2(-.001,.021),Color("817465")]])
	profile(frame,Joinery.METAL,[
		[Vector2(.0738,.0381),Color("b38650")],
		[Vector2(.0712,.0385),Color("d1a571")]])
	for side in [-1,1]:
		var corner=Vector3(side*(PRINT.x*.5+.0895),-PRINT.y*.5-.0895,.044)
		frame.box(corner-Vector3.RIGHT*side*.022,Vector3(.054,.010,.002),Color("b38955"),Joinery.METAL)
		frame.box(corner+Vector3.UP*.027,Vector3(.010,.044,.002),Color("ad804d"),Joinery.METAL)
		for shift in [Vector3.LEFT*side,Vector3.UP]:
			frame.turn(corner+shift*.040+Vector3.BACK*.001,
				[Vector2(.0025,0),Vector2(.0019,.0008),Vector2(0,.0011)],
				Color("d6b477"),Joinery.METAL,8,Basis(Vector3.RIGHT,PI*.5))

	# A narrow contact falloff rather than a second quad over the image.
	profile(frame,Joinery.PAINT,[
		[Vector2(.126,.0013),Color(0,0,0,0)],
		[Vector2(.106,.0013),Color(0,0,0,.13)],
		[Vector2(.094,.0013),Color(0,0,0,.28)]],Vector3(.003,-.006,0))
	var trim=frame.mount(photo,"Moulding",mask)
	trim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var finishes=frame.sections.keys()
	var wood=trim.mesh.surface_get_material(finishes.find(Joinery.WOOD))
	wood.uv1_triplanar=false
	var shadow=trim.mesh.surface_get_material(finishes.find(Joinery.PAINT))
	shadow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.metallic_specular=0.
	return photo

## Sweep a section around four mitred rails. Along-grain UVs follow each
## board independently, including across the bevel where the finish wears.
static func profile(frame,finish: int,points: Array,offset=Vector3.ZERO):
	frame.use(finish)
	for side in 4:
		var along=[Vector3.RIGHT,Vector3.DOWN,Vector3.LEFT,Vector3.UP][side]
		var out=Vector3.BACK.cross(along)
		var half_width=PRINT[side%2]*.5
		var half_height=PRINT[1-side%2]*.5
		var across=side*.21
		for i in range(1,points.size()):
			var delta: Vector2=points[i][0]-points[i-1][0]
			var tangent=(out*delta.x+Vector3.BACK*delta.y).normalized()
			var normal=tangent.cross(along)
			var k=frame.count
			for j in 4:
				var row=points[i-1 if j<2 else i]
				var margin: float=row[0].x
				var u=(half_width+margin)*(1. if j==1 or j==2 else -1.)
				if finish==Joinery.WOOD:
					frame.tool.set_tangent(Plane(tangent,1.))
					frame.tool.set_uv(Vector2(across+(0. if j<2 else delta.length()),u))
				frame.point(offset+along*u+out*(half_height+margin)+Vector3.BACK*(row[0].y-DEPTH),normal,row[1])
			frame.tri(k,k+1,k+2)
			frame.tri(k,k+2,k+3)
			across+=delta.length()

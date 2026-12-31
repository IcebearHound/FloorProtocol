extends Node3D
## The bar pins the back of the leaf. Only the planks in front of it
## buckle. Keep the original collision under everyone's feet, and keep
## the paint in the original mesh coordinates on both halves.
const CUT=.08
const EMERGE=.48
const GRASP_TIME=1.26
const Clip=preload("res://scripts/campaign/vent_geometry_cut.gd")
var boards=[]
var fittings={}
var axis=Vector3(0,0,CUT)
var bent=false

# The final pull reverses the reach before the host hands control back.
# Only a successful third pull can peel the last fingers away.
static func retreat(escape: Dictionary) -> float:
	var effort=float(escape.get("phase",0))+float(escape.get("progress",0))/1.5
	return smoothstep(2.48,2.94,effort)

static func reach(s: Dictionary) -> float:
	var out=clampf(inverse_lerp(EMERGE,GRASP_TIME,float(s.get("load_seconds",2.))),0.,1.)
	return out*(1.-retreat(s.get("escape",{})))

func fit(cover: Node3D):
	# The pin and treadles sit a few millimetres above the wood.
	axis.y=to_local(cover.global_position).y
	for key in ["OriginalFloorboardSurface","WoodenPanelThickness"]:
		var board:=cover.get_node_or_null(key) as MeshInstance3D
		if not board: continue
		var halves=divide(board)
		var front=MeshInstance3D.new()
		front.mesh=halves[0]
		front.material_overlay=board.material_overlay
		front.layers=board.layers
		add_child(front)
		front.global_transform=board.global_transform
		front.hide()
		boards.append({"board":board,"original":board.mesh,"back":halves[1],"front":front})
	for key in ["HatchFitting1","FrontHingeStrap"]:
		var part=cover.get_node_or_null(key)
		if part: fittings[part]=part.transform

# Clip once at assembly, not on the render path. The top is unindexed,
# the solid edge indexed. Retain wood grain, normals and the stencil.
func divide(board: MeshInstance3D) -> Array:
	var tools=[SurfaceTool.new(),SurfaceTool.new()]
	for tool in tools:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(board.get_active_material(0))
	var a=board.mesh.surface_get_arrays(0)
	var ids=a[Mesh.ARRAY_INDEX]
	if ids==null or ids.is_empty(): ids=range(a[Mesh.ARRAY_VERTEX].size())
	var inverse=board.transform.affine_inverse()
	for i in range(0,ids.size(),3):
		var poly=[]
		for j in 3:
			var k=ids[i+j]
			poly.append({"p":board.transform*a[Mesh.ARRAY_VERTEX][k],"n":a[Mesh.ARRAY_NORMAL][k],
				"uv":a[Mesh.ARRAY_TEX_UV][k],"c":a[Mesh.ARRAY_COLOR][k] if a[Mesh.ARRAY_COLOR]!=null else Color.WHITE})
		var halves=Clip.split_polygon(poly,Vector3.AXIS_Z,CUT,1.)
		for side in 2:
			var face=halves[side]
			var tool=tools[side]
			for j in range(1,face.size()-1):
				for v in [face[0],face[j],face[j+1]]:
					tool.set_color(v.c); tool.set_normal(v.n); tool.set_uv(v.uv)
					tool.add_vertex(inverse*v.p)
	for tool in tools: tool.generate_tangents()
	return [tools[0].commit(),tools[1].commit()]

func lift(angle: float):
	var raised=angle>.0001
	if raised!=bent:
		bent=raised
		for row in boards:
			row.board.mesh=row.back if raised else row.original
			row.front.visible=raised
	var turn=Basis(Vector3.RIGHT,-angle)
	transform=Transform3D(turn,axis-turn*axis)
	var seam=Vector3(0,0,CUT)
	for part in fittings:
		part.transform=Transform3D(turn,seam-turn*seam)*fittings[part]

extends "res://scripts/campaign/residential_mesh.gd"
## Both the cloth-bound volumes and the loose magazines use the same two
## local issues. A single indexed surface per stack. +Z is the page foot.
const PAPER_INK=7

func surface(finish: int) -> StandardMaterial3D:
	if finish!=PAPER_INK: return super.surface(finish)
	var ink=super.surface(PAINT)
	ink.albedo_texture=preload("res://assets/fieldwork/river_editions.png")
	ink.texture_repeat=false
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ink.roughness=.79; ink.metallic_specular=.24
	return ink

func issue(center: Vector3,span: Vector2,seventh: bool,rot:=Basis.IDENTITY):
	use(PAPER_INK)
	var first=count
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var p=(uv-Vector2.ONE*.5)*span
		# Leave a few texels either side of the fold for oblique sampling.
		tool.set_uv(Vector2((.503 if seventh else .003)+uv.x*.494,.004+uv.y*.992))
		point(center+rot*Vector3(p.x,0,p.y),rot.y,Color.WHITE)
	tri(first,first+1,first+2); tri(first,first+2,first+3)

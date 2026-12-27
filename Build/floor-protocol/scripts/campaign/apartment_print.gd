extends "res://scripts/campaign/casting_surface.gd"
## Rolled stock, transfer prints and letter paper used by the apartment.
## Crop in the mesh UVs so all the pieces on one sheet share a draw call.
enum { SWALLOW=11, LABEL, PATINA, STAMP, FLYER, ADDRESS }
const PRINTS={
	SWALLOW:preload("res://assets/fieldwork/returning_swallow.png"),
	LABEL:preload("res://assets/fieldwork/waybill.png"),
	PATINA:preload("res://assets/fieldwork/old_zinc.png"),
	STAMP:preload("res://assets/fieldwork/river_editions.png"),
	FLYER:preload("res://assets/fieldwork/xiaoman_prints.png"),
	ADDRESS:preload("res://assets/fieldwork/porch_number.png")
}

func surface(finish: int) -> StandardMaterial3D:
	if finish<SWALLOW: return super.surface(finish)
	var m=super.surface(PAINT)
	m.albedo_texture=PRINTS[finish]
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.32 if finish==SWALLOW else .85
	m.metallic_specular=.17 if finish==ADDRESS else .34
	if finish==ADDRESS: m.roughness=.7
	if finish==LABEL: m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if finish==PATINA:
		m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*3.9
		m.albedo_color=Color(1.57,1.54,1.61); m.roughness=.52
	return m

func panel(at: Vector3,span: Vector2,finish: int,angle:=Basis.IDENTITY,crop:=Rect2(0,0,1,1),tint:=Color.WHITE):
	use(finish)
	var k=count
	for d in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
		tool.set_uv(crop.get_center()+d*crop.size*Vector2(.5,-.5))
		point(at+angle.x*span.x*.5*d.x+angle.y*span.y*.5*d.y,angle.z,tint)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

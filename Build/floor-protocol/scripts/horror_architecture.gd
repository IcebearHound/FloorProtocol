extends Node3D
## Material catalogue for movable equipment and the concrete service runs.
## Walls and floors are authored in scenes/section; never build a second shell.
var world: Node3D
var surfaces={}

func prepare():
	for key in world.library.manifest.haunted_surfaces:
		var material=world.mat("c3bcb0")
		material.albedo_texture=load(world.library.manifest.haunted_surfaces[key].path)
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.uv1_triplanar=true
		material.uv1_world_triplanar=true
		material.uv1_scale=Vector3(.35,.35,.35)
		material.roughness=.91
		surfaces[key]=material
	for key in ["rust","grating"]:
		surfaces[key].metallic=.35; surfaces[key].roughness=.65
	world.mats.wall=surfaces.plaster
	world.mats.floor=surfaces.tile
	world.mats.ceiling=surfaces.ceiling
	world.mats.wood=surfaces.wood
	world.mats.door=surfaces.rust

func surface_at(pos: Vector3,flooring: bool=false) -> Material:
	return world.layout.surface(pos,flooring)

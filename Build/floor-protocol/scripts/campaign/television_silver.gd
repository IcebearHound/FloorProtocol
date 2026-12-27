extends RefCounted
## Project the real curtains into an idle set. All four sets share a single
## dirt mask. No mirror camera, new light, texture readback or process node.
const WEAR=preload("res://assets/night_round/oxide_glass.png")
# Ceiling circuit and actual window(s) on the viewing side of the set.
const ROOMS={
	"TV_03":["living","north",""],
	"TV_03_001":["bedroom0","west","west_front"],
	"TV_FiveDaySouth":["bedroom1","south",""],
	"TV_04":["bedroom2","north_room",""]
}
var revision=-1
var switched=[]
var fitted=0

static func sash(glass: ShaderMaterial,suffix: String,rod: Dictionary):
	glass.set_shader_parameter("frame"+suffix,rod.centre)
	glass.set_shader_parameter("weave"+suffix,rod.weave)

func fit(binding: Dictionary,lights,memory):
	var layout=ROOMS[binding.node.name]
	var glass: ShaderMaterial=binding.material
	glass.set_shader_parameter("house",memory.global_transform.affine_inverse())
	glass.set_shader_parameter("wear",WEAR)
	sash(glass,"_a",memory.mirrors[layout[1]])
	if not layout[2].is_empty(): sash(glass,"_b",memory.mirrors[layout[2]])
	var lamp=lights.fixtures[lights.PREFIX+layout[0]].rig
	glass.set_shader_parameter("shade",memory.to_local(lamp.global_position))

func sync(lights,bindings: Array):
	var memory=lights.memory
	if not is_instance_valid(memory) or memory.mirrors.is_empty(): return
	var attach=memory.get_instance_id()!=fitted
	if not attach and revision==memory.sky_revision and switched==lights.circuit_signature: return
	revision=memory.sky_revision
	# HomeLighting replaces this snapshot rather than mutating it.
	switched=lights.circuit_signature
	fitted=memory.get_instance_id()
	for b in bindings:
		if attach: fit(b,lights,memory)
		var keys=ROOMS[b.node.name]
		var bulb=lights.fixtures[lights.PREFIX+keys[0]]
		var second=0. if keys[2].is_empty() else memory.transmission(keys[2])
		b.material.set_shader_parameter("apertures",Vector2(memory.transmission(keys[1]),second))
		b.material.set_shader_parameter("lamplit",bool(bulb.on))
		b.material.set_shader_parameter("sky",memory.sky_in_glass)

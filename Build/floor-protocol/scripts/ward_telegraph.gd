extends Node3D
## Non-flashing warning repeaters. All lenses on a circuit share one local
## material; never modify the imported housing or another session's bank.
const CASE=preload("res://assets/cast_detail/night_ward/relay.res")
const ARROWS=preload("res://assets/cast_detail/night_ward/directory.res")
const STATIONS=[
	[0.,-41.409,0.],[-1.409,-35.71,PI*.5],[1.609,-17.425,-PI*.5],
	[6.78,-21.391,PI],[-14.,-1.309,0.],[-25.7,-15.509,0.],
	[17.309,-3.,-PI*.5],[17.,4.591,0.],[30.,-14.309,0.],
	[-16.06,-41.409,0.],[27.,-54.509,0.],[-20.,-64.309,0.]
]
const GLASS=[Color("ffcf2a"),Color("ff872b"),Color("ff3622")]
var game
var batches: Array[StandardMaterial3D]=[]
var mask=-1

func install(parent: Node3D,shape: Mesh,key: String) -> MeshInstance3D:
	var unit=MeshInstance3D.new()
	unit.mesh=shape
	unit.name=key
	unit.visibility_range_end=21.
	unit.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(unit)
	return unit

func fit(owner_game):
	game=owner_game
	var shape=SphereMesh.new()
	shape.radial_segments=22; shape.rings=10; shape.radius=.101; shape.height=.202
	for tint in GLASS:
		var lens=StandardMaterial3D.new()
		lens.albedo_color=tint.darkened(.72)
		lens.roughness=.231
		lens.emission_enabled=true
		lens.emission=tint
		lens.emission_energy_multiplier=0.
		batches.append(lens)
	for i in STATIONS.size():
		var mount=Node3D.new()
		var at=STATIONS[i]
		mount.name="Call%02d"%(i+1)
		mount.position=Vector3(at[0],1.904,at[1])
		mount.rotation.y=at[2]
		add_child(mount)
		install(mount,CASE,"Relay")
		if not i: install(mount,ARROWS,"Routes")
		for j in 3:
			var lens=install(mount,shape,["Blackout","Standby","Stop"][j])
			lens.position=Vector3(.326*(j-1),.064,.166)
			lens.scale.z=.634
			lens.material_override=batches[j]

func _process(_delta: float):
	if not is_instance_valid(game) or game.phase!="playing": return
	var s=game.state
	if not s.has("rules"): return
	var next=1 if game.is_yellow() else 0
	var phase=fmod(float(s.elapsed),48.)
	if game.director.second_bell_active(s): next|=4
	elif s.rules.has("bell") and phase>=36. and phase<40.: next|=2
	if mask==next: return
	mask=next
	var level=1.56 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 3.48
	for i in 3:
		batches[i].emission_energy_multiplier=level if mask&(1<<i) else 0.

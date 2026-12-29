extends RefCounted
## The same engraved face and perforated spools are used at both distances.
const Office=preload("res://scripts/menu_office.gd")
const FACE=preload("res://assets/ui/registry/listening_deck.svg")
const REEL=preload("res://assets/ui/registry/listening_spool.svg")
const AXLES=[Vector2(179,184),Vector2(461,184)]
const WIDTH=.402
const UNIT=WIDTH/640.
# Scale the case, hardware, axes and pick box together, never the album UI.
const DESK_SCALE=.26/WIDTH
var spools: Array[MeshInstance3D]=[]

func finish(texture: Texture2D) -> StandardMaterial3D:
	var m=Office.finish("f6e6cb",.12,.54)
	m.albedo_texture=texture
	m.emission_enabled=true
	m.emission_texture=texture
	m.emission=Color("ffdba9")
	m.emission_energy_multiplier=.18
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return m

func install(scene: Node3D,props,at: Vector3):
	var deck=Node3D.new()
	deck.name="OpenReel"
	scene.add_child(deck)
	deck.position=at
	deck.rotation.y=.155
	deck.scale=Vector3.ONE*DESK_SCALE
	var casing=Office.finish("472b1d",.06,.58)
	var rim=Office.finish("242824",.48,.47)
	for x in [-.158,.158]:
		Office.box(deck,Vector3(x,.008,0),Vector3(.048,.016,.18),rim)
	var housing=Office.box(deck,Vector3(0,.214,0),Vector3(WIDTH,.4,.174),casing)
	Office.box(deck,Vector3(0,.215,0),Vector3(.379,.403,.177),rim)
	Office.front(deck,Vector3(0,.215,.09),Vector2.ONE*WIDTH,finish(FACE))
	var reel=finish(REEL)
	for axle in AXLES:
		var center=Vector3((axle.x-320.)*UNIT,.215+(320.-axle.y)*UNIT,.108)
		Office.pipe(deck,center-Vector3.BACK*.019,center-Vector3.BACK*.002,.071,rim)
		spools.append(Office.front(deck,center,Vector2.ONE*(270.*UNIT),reel))
	var light=Office.finish("fe812f")
	light.emission_enabled=true
	light.emission=Color("ff460e"); light.emission_energy_multiplier=2.4
	Office.box(deck,Vector3(.127,.13,.091),Vector3(.041,.01,.004),light)
	for i in 4:
		Office.box(deck,Vector3(-.132+i*.06,.057,.094),Vector3(.054,.033,.011),Office.finish("bfbba0",.27,.36))
	Office.pipe(deck,Vector3(.129,.071,.09),Vector3(.129,.071,.107),.025,rim)
	props.add_fixture("tape",deck,housing,AABB(Vector3(-.2,.01,-.087),Vector3(.4,.406,.196)),"原声带","收听《隔墙》")

func wind(at: float):
	for i in spools.size(): spools[i].rotation.z=-at*(.57+i*.16)+i*1.2

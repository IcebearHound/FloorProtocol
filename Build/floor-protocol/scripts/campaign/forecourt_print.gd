extends RefCounted
## Finished ImageGen enamel, not text over a colour chip. Each moving
## display owns its UV offset; no shared material is edited in place.
const BAYS=preload("res://assets/forecourt/bay_signs.png")
const FLEET=preload("res://assets/forecourt/district_plates.png")
const LANE=preload("res://assets/forecourt/lane_enamel.png")
const LED=preload("res://assets/forecourt/bay_panel.png")
const WORK=preload("res://assets/forecourt/shift_stock.png")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const NUMBERS=["槐A·37K01","槐B·69411","槐A·08J74","槐A·10762","槐C·63418","槐B·5N282",
	"槐A·57216","槐B·32M58","槐C·67N30","槐A·3F929","槐B·72015","槐B·72016"]
enum { ONE, TWO, THREE, TAXI, DECOY, MILK, TEA, AIR }
enum { CARDS, CALL, STOP, FIRE, RIGHT, LEFT, JACK, EXIT, SERVICE, INFLATE, PASSENGER, COLD, BUS, BUS_ID, NIGHT, MAIL }
enum { CLOSED, BLOCKED, CLOSING, CLEAR, WARNING, REPAIRS, OFF, LOCKED, PERSON, STAFF, WAIT, CELL, PARK, BACK, REST, CUP }

enum { SEVENTEEN, TWENTY_FOUR, PUNCH, ROSTER, PRICE, INTERCOM, KEYCAP, ORDER, SLIP, UNKNOWN, CLAIM, STUB, DAIRY, ATLAS, PULL, CLOCK }

static func select(face: MeshInstance3D,index: int):
	if face.get_meta(&"print",-1)==index: return
	var mat=face.material_override as StandardMaterial3D
	var atlas=mat.albedo_texture
	var rows=4. if atlas==BAYS else 6. if atlas==FLEET else 8.
	var guard=.003
	mat.uv1_scale=Vector3(.5-guard*2.,1./rows-guard*2.,1.)
	mat.uv1_offset=Vector3((index%2)*.5+guard,floorf(index*.5)/rows+guard,0.)
	face.set_meta(&"print",index)

static func mount(parent: Node3D,at: Vector3,size: Vector2,atlas: Texture2D,index: int,yaw:=0.,glow:=.09,reach:=32.) -> MeshInstance3D:
	var face=MeshInstance3D.new()
	var enamel=StandardMaterial3D.new()
	enamel.albedo_texture=atlas
	enamel.emission_enabled=glow>0.
	enamel.emission_texture=atlas
	enamel.emission_energy_multiplier=glow
	enamel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	enamel.roughness=.4; enamel.metallic=.13
	face.material_override=enamel
	var card=QuadMesh.new()
	card.size=size; face.mesh=card
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.position=at; face.rotation.y=yaw
	face.set_meta(&"optical_only",true)
	Street.detail(face,reach)
	select(face,index)
	parent.add_child(face)
	return face

static func registration(parent: Node3D,number: String,nose: Vector3,boot: Vector3,mask:=1):
	for end in [1,-1]:
		var plate=mount(parent,nose if end==1 else boot,Vector2(.405,.13),FLEET,NUMBERS.find(number),0. if end==1 else PI,.055,19.)
		plate.name="FrontPlate" if end==1 else "RearPlate"
		plate.layers=mask
		plate.set_meta(&"registration",number)

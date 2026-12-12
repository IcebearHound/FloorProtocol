extends "res://scripts/campaign/nutrition_pizza_hands.gd"
## Same bottle and palm contact as normal equipment. The mouth is derived
## from the player's own head, not a fixed height above the standing pose.
var bounds: AABB
var tilt=0.0
var mouth_error=INF

func configure(owner,c,p,bottle):
	super.configure(owner,c,p,bottle)
	name="DrinkingHand"
	bounds=equipment.library.bounds(prop,prop.transform.affine_inverse())

# First person already has its own stable equipment lens. Do not bring
# camera-hidden shoulders back when the player looks down to drink.
func update_arms(): pass

func bottle_pose() -> Transform3D:
	var skin=equipment.flashlight_skin_contact()
	var hand=equipment.world_pose(equipment.chains.right.hand) if skin.is_empty() else skin.skin_hand
	var frame=hand.basis.orthonormalized()*equipment.palms.right.frame
	var basis=Basis(-frame.x,-frame.z,-frame.y)
	var contact=hand.origin+basis*equipment.palm_contact("right",basis,0,-1) if skin.is_empty() else skin.contact
	return Transform3D(basis,contact-basis*Vector3(bounds.end.x-.006,bounds.get_center().y,bounds.get_center().z))

func _process_modification():
	if not usable(): return
	var t=float(nutrition.effects[player.peer_id].time)
	var amount=smoothstep(.12,.83,t)*(1.0-smoothstep(1.04,1.48,t))
	tilt=amount*(1.58+.09*smoothstep(.85,1.04,t))
	var base=player.avatar.global_basis.orthonormalized()
	var attitude=base*Basis(Vector3.RIGHT,-tilt)
	var frame=equipment.flashlight_skin_to_rig()*Basis(attitude.x,attitude.z,-attitude.y)
	var mouth=equipment.pizza_mouth().get("point",player.avatar.to_global(Vector3(0,1.60,.12)))
	var rest=player.avatar.to_global(Vector3(.17,1.08-(.4 if player.crouching else 0.0),.34))
	var center=rest.lerp(mouth-attitude.y*bounds.end.y,amount)
	equipment.solve("right",center)
	equipment.orient_grip("right",frame)
	for pass_index in 3:
		var correction=center-bottle_pose().origin
		if correction.length_squared()<.000009: break
		equipment.solve("right",equipment.world_pose(equipment.chains.right.hand).origin+correction)
		equipment.orient_grip("right",frame)

func capture():
	if not usable(): return
	prop.global_transform=bottle_pose()
	var face=equipment.pizza_mouth()
	if not face.is_empty() and tilt>1.54:
		mouth_error=(prop.global_position+prop.global_basis.y*bounds.end.y).distance_to(face.point)

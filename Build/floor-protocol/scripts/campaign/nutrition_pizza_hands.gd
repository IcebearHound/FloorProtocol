extends "res://scripts/campaign/five_day_board_hands.gd"
## A real source Skin hand supports the food; the shared meal is independent.
var _nutrition: WeakRef
var _chapter: WeakRef
var nutrition:
	get: return _nutrition.get_ref() if _nutrition else null
var chapter:
	get: return _chapter.get_ref() if _chapter else null
var prop: Node3D
var contact_error=0.0
var serving=""
var apple

# The pizza is visible to the world camera. Other first-person meals
# already have a single matched arm in the equipment viewport.
func update_arms():
	if serving in ["pizza","apple"]: super.update_arms()

func bind_closeup():
	if player.local and not player.dev_third_person and is_instance_valid(player.held_arms):
		player.arm_motion.bind_sleeve(equipment,serving,prop)

func configure(owner,c,p,food):
	_nutrition=weakref(owner); _chapter=weakref(c); player=p; equipment=p.equipment; rig=equipment.rig; prop=food
	serving=owner.effects[p.peer_id].item
	if serving=="apple": apple=preload("res://scripts/campaign/cupped_fruit.gd").new()
	name="NutritionOriginalPizzaHand" if serving=="pizza" else "MealHand"
	rig.skeleton_updated.connect(capture)
func usable() -> bool:
	return nutrition!=null and chapter!=null and is_instance_valid(player) and is_instance_valid(equipment) and player.equipment==equipment and equipment.rig==rig and equipment.chains.has("right") and equipment.palms.has("right") and is_instance_valid(prop) and nutrition.effects.has(player.peer_id) and player.held_item.shows("nutrition") and not player.downed and not player.hidden and not player.captured and not player.inventory.bag_open
func _process_modification_with_delta(_delta: float):
	if not usable() or not equipment.chains.has("right") or not equipment.palms.has("right"): return
	if apple:
		apple.pose(equipment,player,nutrition.effects[player.peer_id])
		return
	var t=float(nutrition.effects[player.peer_id].time)
	var basis=player.avatar.global_basis.orthonormalized()
	var hand=player.avatar.to_global(Vector3(.23,1.10,.32))
	var face=equipment.pizza_mouth()
	var mouth=face.get("point",player.avatar.to_global(Vector3(0,1.65,.12)))
	equipment.orient_pizza_grip()
	var support=equipment.pizza_skin_support(basis)
	var wrist=equipment.world_pose(equipment.chains.right.hand).origin
	var offset=support.get("point",wrist)-wrist
	var box=equipment.library.bounds(prop,prop.transform.affine_inverse())
	var mouth_wrist=mouth+basis*Vector3(box.end.x-.025-box.position.x,box.position.y-box.end.y,0)-offset
	if serving!="pizza":
		# Centre the dish on the open palm; bring its near rim to the lips.
		mouth_wrist=mouth+basis*Vector3(0,box.position.y-box.end.y,box.end.z)-offset
	var amount=smoothstep(.45,.90,t)*(1.0-smoothstep(1.15,1.5,t))
	var desired=hand.lerp(mouth_wrist,amount)+offset
	equipment.solve("right",hand.lerp(mouth_wrist,amount))
	equipment.orient_pizza_grip()
	# Hand/forearm Skin weights change the rendered palm as the elbow bends.
	# Correct that physical support point after the original IK solution.
	for iteration in 2:
		var actual=equipment.pizza_skin_support(basis)
		if actual.is_empty(): break
		var correction=desired-actual.point
		equipment.solve("right",equipment.world_pose(equipment.chains.right.hand).origin+correction)
		equipment.orient_pizza_grip()
func capture():
	if not usable():
		if is_instance_valid(arms): arms.hide()
		return
	if apple:
		apple.attach(equipment,player,prop)
		show_hands()
		return
	var basis=player.avatar.global_basis.orthonormalized()
	var support=equipment.pizza_skin_support(basis)
	if support.is_empty(): return
	var palm=support.point
	var box=equipment.library.bounds(prop,prop.transform.affine_inverse())
	var grip=Vector3(box.end.x-.025 if serving=="pizza" else box.get_center().x,box.position.y,box.get_center().z)
	prop.global_transform=Transform3D(basis,palm-basis*grip)
	contact_error=(prop.global_transform*grip).distance_to(palm)
	if serving=="pizza": update_arms()
	else: bind_closeup()

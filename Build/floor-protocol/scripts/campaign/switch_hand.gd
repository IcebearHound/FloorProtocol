extends RefCounted
## One right hand in the world lens, never a screen-space cutout. The
## pad follows the moving hole until it reaches the finger stop. The
## index then lifts clear before the wheel starts its return.
const Palm=preload("res://scripts/field_hand.gd")
const Cast=preload("res://scripts/campaign/exchange_cast.gd")
const PAD=Vector3(-.04668,.14276,-.05466)
const REST=Vector3(.185,.038,.174)
var model: Node3D
var tip=REST
var amount=0.

func fit(parent: Node3D,equipment=null):
	model=Palm.MODEL.instantiate()
	model.name="DialHand"; model.hide()
	parent.add_child(model)
	var rig=model.get_node("Skeleton3D")
	var mesh=rig.get_node("FieldHand")
	var shade=Palm.new()
	shade.finish=ShaderMaterial.new()
	shade.finish.shader=Palm.FINISH
	if is_instance_valid(equipment) and equipment.chains.has("right"):
		shade.dress(equipment)
		# On the dial the knuckles are only a palm's width from the
		# reading lamp. Keep the creases out of the clipped highlights.
		var tint=shade.finish.get_shader_parameter("skin")
		if tint is Color and shade.finish.get_shader_parameter("glove")==0.:
			shade.finish.set_shader_parameter("skin",tint.darkened(.138))
	mesh.material_override=shade.finish
	mesh.layers=parent.layers
	var pose=model.get_node("AnimationPlayer")
	pose.play("Knock")
	pose.seek(pose.get_animation("Knock").length,true)
	pose.pause()
	rig.set_bone_pose_position(rig.find_bone("Socket"),Vector3.ZERO)
	rig.set_bone_pose_rotation(rig.find_bone("Socket"),Quaternion.IDENTITY)
	for joint in ["Base","Mid","Tip"]:
		var pitch={"Base":-.36,"Mid":-.48,"Tip":-.16}[joint]
		var curl=Quaternion(Vector3.RIGHT,pitch*.5)
		if joint=="Base": curl*=Quaternion(Vector3.BACK,-.025)
		for name in ["Index"+joint+"Roll","Index"+joint]:
			rig.set_bone_pose_rotation(rig.find_bone(name),curl)

func place(contact: Vector3,strength: float,plane: Transform3D=Cast.DIAL):
	model.visible=strength>0.
	if not model.visible: return
	var yaw=.59+contact.x*2.1
	var wrist=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-.5*PI-.38)*Basis(Vector3.UP,-.28)
	var t=smoothstep(.0,.84,strength)
	var pad=REST.lerp(contact,t)
	pad.y+=.029*sin(t*PI)+.027*(1.-smoothstep(.8,1.,strength))
	model.transform=plane*Transform3D(wrist,pad-wrist*PAD)

func follow(finger: int,angle: float,delta: float):
	if finger>=0: tip=Cast.direction(finger).rotated(Vector3.UP,-angle)*Cast.RING+Vector3.UP*.0019
	if finger<0 and amount==0.: return
	amount=move_toward(amount,1. if finger>=0 else 0.,delta/(.083 if finger>=0 else .18))
	place(tip,amount)

func remove():
	if is_instance_valid(model): model.queue_free()

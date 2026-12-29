extends "res://scripts/campaign/field_hardware.gd"
## Bolt new ventilated leaves to the native hinge nodes. The authored
## cabinet's footprint, solids and swept path remain the collision source.
const MARKS={"hide_supply":"01","hide_archive":"02","hide_medical":"03","hide_office":"04","hide_pump":"05"}
const ENAMEL=Color("355659")
const BAND=Color("c58a43")
const SHADE=Color("233336")
const IDLE=Color("86eacb")
const BUSY=Color("ff9146")
const ALERT=Color("ff6240")
var lamp: StandardMaterial3D
var handle: Node3D
var pilot: OmniLight3D
var tint=IDLE

func build(rig,world):
	var key=rig.key
	var tag=MARKS.get(key,"07")
	rig.get_node("Interaction").set_meta("interaction",key)
	var top=Vector3(0,2.085,.008)
	plate(self,top,Vector3(.963,.157,.051),CAST)
	plate(self,top+Vector3(0,0,.029),Vector3(.80,.123,.011),INK)
	for label in world.find_children("*","Label3D",true,false):
		if label.text!="静 默 更 衣 柜" or label.global_position.distance_to(rig.to_global(top))>.65: continue
		label.global_transform=rig.global_transform*Transform3D(Basis.IDENTITY,top+Vector3(0,0,.038))
		label.pixel_size=.092/float(label.font_size)
		label.billboard=BaseMaterial3D.BILLBOARD_DISABLED; label.outline_size=0
		label.modulate=PAPER
		break
	for side in [-1,1]:
		plate(self,Vector3(.466*side,1.109,.011),Vector3(.04,1.83,.036),TRIM)
		for y in [.322,1.073,1.87]:
			plate(self,Vector3(.458*side,y,.035),Vector3(.039,.106,.037),CAST)
	plate(self,Vector3(0,.156,0),Vector3(.939,.121,.042),CAST)
	for leaf in rig.leaves:
		for old in leaf.node.get_children():
			if old is MeshInstance3D: old.hide()
		var side=leaf.side
		var panel=mount(leaf.node,Vector3(-side*.225,0,.094))
		# The slit is real. Its apparent height changes with the camera
		# angle, so the person outside remains in the same 3D space.
		plate(panel,Vector3(0,.769,0),Vector3(.441,1.104,.04),ENAMEL)
		plate(panel,Vector3(0,1.943,0),Vector3(.441,.145,.04),ENAMEL)
		for post in [-1,1]:
			plate(panel,Vector3(post*.204,1.596,0),Vector3(.034,.553,.037),ENAMEL)
		for i in 5:
			var y=1.31+i*.14
			plate(panel,Vector3(0,y,0),Vector3(.386,.048,.059),SHADE).rotation.x=.25
			plate(panel,Vector3(0,y+.029,-.028),Vector3(.384,.005,.008),TRIM)
			plate(panel,Vector3(0,y+.017,.032),Vector3(.384,.006,.007),CAST)
		plate(panel,Vector3(0,1.183,.022),Vector3(.444,.098,.005),BAND)
		for i in 3:
			plate(panel,Vector3(side*(.105+.04*i),1.183,.027),Vector3(.021,.101,.003),INK).rotation.z=-.38
		for i in 4:
			plate(panel,Vector3(0,.359+i*.049,.023),Vector3(.303,.023,.009),INK)
		var patch=mount(panel,Vector3(-side*.096,1.18,.027))
		if side<0:
			preload("res://scripts/campaign/safe07_print.gd").number(patch,Vector3(0,0,.004),Vector2(.147,.082),int(tag)-1)
		else:
			plate(patch,Vector3.ZERO,Vector3(.138,.063,.008),INK)
			lamp=lit(plate(patch,Vector3(0,0,.005),Vector3(.103,.021,.007),IDLE),IDLE)
			lamp.emission_energy_multiplier=2.1
			handle=mount(panel,Vector3(-.123,.964,0))
			for z in [-1,1]:
				plate(handle,Vector3(0,0,.038*z),Vector3(.08,.214,.034),INK)
				plate(handle,Vector3(0,0,.058*z),Vector3(.047,.161,.044),TRIM)
			pilot=light(panel,Vector3(-.11,1.182,-.178),BUSY,0.,.62)
	var mat=palette[ENAMEL]
	# Reuse the level's texture. Preloading it from the scene's
	# background script graph strands a loader handle on 4.9-dev.
	mat.albedo_texture=world.mats.wall.albedo_texture; mat.metallic=.18; mat.roughness=.58
	light(self,Vector3(-.155,1.877,.632),Color("c0dbd9"),.36,1.63)

func sync(occupied: bool,check: Dictionary,now: float):
	if not is_instance_valid(handle): return
	var stage=check.get("stage","")
	var next=BUSY if occupied else IDLE
	if stage=="opening": next=ALERT
	if tint!=next:
		tint=next; lamp.emission=next; lamp.albedo_color=next; pilot.light_color=next
	handle.rotation.z=-.9+.18*sin(now*35.) if stage=="opening" else -.15 if occupied else 0.
	pilot.light_energy=(.38+.18*sin(now*16.)) if stage=="opening" else .14 if occupied else 0.

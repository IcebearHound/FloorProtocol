extends "res://scripts/campaign/field_hardware.gd"
## The printed surface, not a world-space caption, is the observation target.
const WARM=Color("efdfb8")
const COLD=Color("f5f0da")

func attach(box: Node3D,food: bool,number: String,width: float=.65) -> Label3D:
	box.add_child(self)
	if food:
		position=Vector3(.007,.189,.17)
		rotation.z=-.053
		for side in [-1,1]:
			plate(self,Vector3(side*.19,-.016,-.003),Vector3(.054,.305,.003),Color("355568"))
		plate(self,Vector3(.009,-.011,-.001),Vector3(.327,.187,.003),Color("af9d7e")).rotation.z=.062
	else:
		# CopyPaperBox is open. Close it and tape the folded slip to the lid.
		var factor=width/.65
		var top=mount(box,Vector3.UP*.18*factor,PI)
		top.scale=Vector3.ONE*factor
		plate(top,Vector3.ZERO,Vector3(.657,.017,.426),Color("6d7370"))
		for x in [-.267,.267]:
			plate(top,Vector3(x,.009,0),Vector3(.058,.003,.428),Color("9c835f"))
			plate(top,Vector3(x,-.043,.215),Vector3(.058,.11,.003),Color("997f58"))
		plate(top,Vector3(0,.009,0),Vector3(.382,.003,.038),Color("c0a979"))
		scale=Vector3.ONE*factor
		position=Vector3(0,.238,-.05)*factor
		rotation=Vector3(-1.075,PI,0.)
		plate(top,Vector3(0,.058,-.119),Vector3(.323,.192,.003),Color("dacdb6")).rotation.x=1.075
		light(self,Vector3(.14,.09,.48),Color("fff1d7"),.28,1.23)
	var tint=Color("aa4526") if food else TEAL
	plate(self,Vector3.ZERO,Vector3(.324,.192,.004),WARM if food else COLD)
	plate(self,Vector3(-.146,0,.003),Vector3(.022,.19,.002),tint)
	plate(self,Vector3(.009,.03,.003),Vector3(.266,.003,.002),tint)
	print_on(self,Vector3(.008,.061,.006),"冷  链    /    -18°C" if food else "槐 荫 快 递    /    House",.026,tint)
	var text=print_on(self,Vector3(.01,-.008,.006),"速冻披萨" if food else number,.055 if food else .074 if number.length()<=4 else .032,INK)
	text.name="DeliveryLabel"; text.set_meta("paper_waybill",true)
	for i in 32:
		plate(self,Vector3(-.121+i*.006,-.065,.004),Vector3(.001+(i%4)*.0009,.024,.001),CAST)
	if food:
		plate(self,Vector3(.107,-.062,.005),Vector3(.072,.027,.002),tint).rotation.z=.107
		print_on(self,Vector3(.107,-.062,.008),"已签收",.018,COLD).rotation.z=.107
	return text

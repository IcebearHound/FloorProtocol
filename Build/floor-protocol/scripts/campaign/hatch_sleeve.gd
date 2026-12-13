extends "res://scripts/campaign/field_hardware.gd"

func fit(parent: Node3D,spare: bool):
	parent.add_child(self)
	if spare:
		plate(self,Vector3.ZERO,Vector3(.084,.35,.084),TEAL)
		for side in [-1,1]:
			for y in [.155,.50,.55]:
				plate(self,Vector3.UP*y*side,Vector3(.086,.024,.086),GOLD)
	else:
		for y in [-.11,.11]:
			plate(self,Vector3.UP*y,Vector3(.078,.018,.078),PAPER)
		plate(self,Vector3.ZERO,Vector3(.074,.21,.074),Color("bd3b23"))
		for i in 7:
			plate(self,Vector3.UP*(-.079+.027*i),Vector3(.078,.01,.078),Color("86271a"))

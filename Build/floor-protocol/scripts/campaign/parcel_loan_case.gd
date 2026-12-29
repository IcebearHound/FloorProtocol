extends "res://scripts/campaign/field_hardware.gd"
## Foam-lined community loan case on the dispatch counter. The paper
## slip belongs to the case; no floating quest text or duplicate beacon.
const Surface=preload("res://scripts/campaign/prop_surface.gd")
const Assets=preload("res://scripts/campaign/five_day_assets.gd")
const SHELL=Color("335760")
const FOAM=Color("252c30")
const EDGE=Color("527678")
var ticket: Label3D
var coverage: Label3D
var beacon: Node3D

static func block(s,x,y,z,width,height,depth,tint):
	s.strip(Vector2(x-width*.5,z),Vector2(x+width*.5,z),depth,y,y+height,tint)

func build():
	name="CommunityLoanCase"
	hide()
	var s=Surface.new()
	# Millimetres. Body and raised lid share a single opaque surface.
	block(s,0,0,0,454,144,312,SHELL)
	block(s,0,142,0,464,16,322,INK)
	block(s,0,157,0,441,4,297,FOAM)
	block(s,0,159,-146,458,255,26,SHELL)
	block(s,0,176,-130,419,219,10,FOAM)
	for n in 20:
		block(s,n*20-190,180,-123,10,208,6,CAST)
	block(s,0,402,-146,458,12,31,INK)
	for side in [-1,1]:
		block(s,side*219,161,-146,20,250,33,INK)
		block(s,side*206,0,0,27,147,321,EDGE)
		block(s,side*160,72,160,44,81,17,INK)
		block(s,side*160,96,174,32,46,14,PAINT)
		block(s,side*160,89,177,38,11,16,TRIM)
		block(s,side*162,0,0,108,13,323,INK)
	# Thermal receipt, striped pickup edge and clips.
	block(s,0,20,161,246,115,8,INK)
	block(s,0,26,167,232,104,3,PAPER)
	block(s,-97,26,170,30,104,2,PAINT)
	for n in 28:
		block(s,-65+n*6,34,170,2+(n*17%5)*.62,16,2,INK)
	# Padded well and the folded camera pair, with recessed lens rings.
	block(s,-110,161,4,188,23,196,INK)
	for i in 2:
		var x=58+i*91
		block(s,x,161,18,82,44,171,CAST)
		block(s,x,191,14,77,61,154,TRIM)
		block(s,x,192,93,68,53,13,INK)
		block(s,x,247,19,82,11,178,PAPER)
	var inserts=Surface.new()
	for x in [58,149]:
		inserts.disc(Vector2(x,-219),21,99,107,CAST,24)
		inserts.disc(Vector2(x,-219),16,107,112,INK,24)
		inserts.disc(Vector2(x,-219),10,112,114,TEAL,20)
		inserts.disc(Vector2(x+4,-223),3,114,116,PAPER)
	var glass=MeshInstance3D.new()
	glass.mesh=inserts.finish()
	glass.rotation.x=PI/2
	add_child(glass)
	var chassis=MeshInstance3D.new()
	chassis.mesh=s.finish()
	add_child(chassis)
	beacon=Assets.instantiate("fixed_alarm")
	add_child(beacon)
	beacon.position=Vector3(-.11,.185,.004)
	light(self,Vector3(.04,.39,.53),Color("ffefd8"),.63,1.06)
	ticket=print_on(self,Vector3(.014,.091,.173),"",.067,INK)
	coverage=print_on(self,Vector3(-.103,.339,-.115),"",.028,PAPER)
	print_on(self,Vector3(.103,.333,-.115),"槐荫里",.038,PAPER)
	print_on(self,Vector3(.103,.287,-.115),"应 急 借 用",.021,Color("ffd090"))

func show_order(order: Dictionary,supplement: int):
	visible=order.get("status","")=="reserved"
	if not visible: return
	beacon.visible=supplement==0
	var count=supplement if supplement>0 else int(order.get("camera_count",0))
	var label=("补领 × " if supplement>0 else "机位 × ")+str(count) if count>0 else ""
	if coverage.text!=label: coverage.text=label
	var code=str(order.get("number","")).trim_prefix("LOCAL-")
	if ticket.text!=code: ticket.text=code

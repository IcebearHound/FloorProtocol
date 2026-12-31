extends "res://scripts/campaign/residential_mesh.gd"
## The short run of wall between the shaft and the closed inner door.
## Use the installed shaft datum: it already includes the house offset.
const SEAT=.233
const HEIGHT=.15
const WALL=Vector3(.645,0,.827)
const NAVY=Color("29496e")
const THREAD=Color("eeb069")
const FAWN=Color("ddc297")

func unfold(root: Node3D,shaft: Vector3,blanket: Node3D) -> Node3D:
	var pad=Node3D.new()
	pad.name="DoorwayQuilt"
	root.add_child(pad)
	pad.position=shaft+WALL
	pad.rotation.y=-PI*.5
	# Fold the existing wool blanket onto a stitched bottom pad. Its loose
	# upper edge remains visible rather than travelling with the player.
	blanket.reparent(pad,false)
	blanket.transform=Transform3D(Basis.from_scale(Vector3(.738,.57,.406)),Vector3(0,.11,.245))
	blanket.show()
	var weave=surface(CLOTH)
	weave.albedo_color*=Color("d8b583")
	for piece in blanket.find_children("*","MeshInstance3D",true,false): piece.material_override=weave
	soft(Vector3(0,.041,.24),Vector3(.65,.078,.452),.057,NAVY,CLOTH,Basis.IDENTITY,.028)
	soft(Vector3(0,.053,.24),Vector3(.653,.007,.454),.058,THREAD,CLOTH)
	# A padded vertical fold, a compressed lumbar roll and two bound edges.
	var upright=Basis(Vector3.RIGHT,PI*.5)
	soft(Vector3(0,.427,.042),Vector3(.618,.076,.614),.056,NAVY,CLOTH,upright,.027)
	for i in 5:
		soft(Vector3((i-2)*.115,.439,.072),Vector3(.114,.043,.538),.045,Color("436389"),CLOTH,upright,.018)
	for side in [-1.,1.]:
		soft(Vector3(side*.278,.434,.091),Vector3(.019,.008,.525),.008,THREAD,CLOTH,upright)
		rod(Vector3(side*.311,.115,.082),Vector3(side*.311,.115,.432),.006,FAWN,CLOTH)
	rod(Vector3(-.308,.70,.071),Vector3(.308,.70,.071),.017,FAWN,CLOTH,14)
	rod(Vector3(-.295,.227,.084),Vector3(.295,.227,.084),.063,NAVY,CLOTH,20)
	for side in [-1.,1.]:
		rod(Vector3(side*.212,.227,.084),Vector3(side*.24,.227,.084),.065,THREAD,CLOTH,20)
	mount(pad,"QuiltBinding")
	pad.hide()
	return pad

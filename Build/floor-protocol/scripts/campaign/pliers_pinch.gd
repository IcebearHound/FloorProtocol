extends RefCounted
## One presentation grip, on the local FieldHand only. The stock Pliers
## clip wraps two separated handles. At the transfer it is the much narrower
## closed nose between the index pad above and the thumb below.
const CURL={
	"Index":[Vector3(-.20,0,0),Vector3(-.36,0,0),Vector3(-.20,0,0)],
	"Middle":[Vector3(-.73,0,0),Vector3(-.47,0,0),Vector3(-.22,0,0)],
	"Ring":[Vector3(-.91,0,0),Vector3(-.81,0,0),Vector3(-.22,0,0)],
	"Little":[Vector3(-1.,0,0),Vector3(-.91,0,0),Vector3(-.55,0,0)],
	"Thumb":[Vector3(-.15,-.093,.10),Vector3(.38,0,-.43),Vector3(-.01,0,-.19)]
}
const LINKS=["Base","Mid","Tip"]
var joints=[]
var index_tip: int
var thumb_tip: int
var wrist_to_prop: Basis

func _init(hand):
	var rig=hand.rig
	wrist_to_prop=rig.get_bone_global_pose(hand.socket).basis.orthonormalized().inverse()
	index_tip=rig.find_bone("IndexTip")
	thumb_tip=rig.find_bone("ThumbTip")
	for digit in CURL:
		var parent=Basis.IDENTITY
		for i in LINKS.size():
			var joint=rig.find_bone(digit+LINKS[i])
			var roll=rig.get_bone_parent(joint)
			var a=rig.get_bone_pose_rotation(roll)
			var b=rig.get_bone_pose_rotation(joint)
			var start=Basis(a*b)
			# Offsets are in the wrist frame. Split the bend equally
			# across the two co-located skin bones as in the baked clip.
			var v=CURL[digit][i]
			var bend=Basis(Vector3.BACK,v.z)*Basis(Vector3.UP,v.y)*Basis(Vector3.RIGHT,v.x)
			var target=parent.inverse()*bend*parent*start
			var half=Quaternion.IDENTITY.slerp(target.orthonormalized().get_rotation_quaternion(),.5)
			joints.append({"bone":roll,"handle":a,"pinch":half})
			joints.append({"bone":joint,"handle":b,"pinch":half})
			parent*=start
	# Return to the actual open clip, not the original handle grip.
	# Sample once so duplicate skeleton updates cannot compound the bend.
	hand.place(hand.model.global_transform,"Pliers",0.)
	for row in joints:
		row.relaxed=rig.get_bone_pose_rotation(row.bone)

func frame(across: Vector3) -> Basis:
	# Show the thumb edge, not the flat palm. The other fingers fold
	# towards the heel of the hand on the outside of the steel.
	var side=Vector3(.32,-.23,-.92).normalized()
	var reach=Vector3(-.29,.90,-.33).slide(side).normalized()
	var wrist=Basis(side,reach,side.cross(reach))
	return Basis(across,Vector3.BACK.cross(across),Vector3.BACK)*wrist*wrist_to_prop

func close(hand,amount: float):
	for row in joints:
		var source=row.handle if hand.curl==1. else row.relaxed
		hand.rig.set_bone_pose_rotation(row.bone,source.slerp(row.pinch,amount))

# Centres measured on the weighted distal skin, in each link's own frame.
func index_pad(hand) -> Vector3:
	return hand.bone_pose(index_tip)*Vector3(-.002,.013,-.003)

func thumb_pad(hand) -> Vector3:
	return hand.bone_pose(thumb_tip)*Vector3(-.009,.012,-.001)

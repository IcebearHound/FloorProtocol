extends RefCounted
## The same field case in three sizes. The robot's latches line up with
## its cell cradle. The panniers leave both the saddle and footrests clear.
const Kit=preload("res://scripts/campaign/casting_surface.gd")
const LoadBay=preload("res://scripts/campaign/fleet_load.gd")
const CRADLE=preload("res://scripts/campaign/service_walker.gd").CELL_SEAT
var parcel: MeshInstance3D
var count=0

func display(parent: Node3D,key: String,rows: Array):
	if count==rows.size(): return
	count=rows.size()
	if count==0:
		if is_instance_valid(parcel): parcel.hide()
		return
	if DisplayServer.get_name()=="headless": return
	if not is_instance_valid(parcel):
		var kit=Kit.new()
		match LoadBay.kind(key):
			"spiderbot": shell(kit,CRADLE+Vector3.UP*.003,Vector3(.16,.109,.15))
			"motorcycle":
				for sign_side in [-1.,1.]:
					var rack=Vector3(.245*sign_side,.503,.854)
					kit.rod(rack-Vector3.RIGHT*sign_side*.13,rack,.012,Color.WHITE,Kit.ZINC)
					shell(kit,rack,Vector3(.148,.23,.28))
			"board":
				for side in [-1.,1.]:
					kit.rod(Vector3(.061*side,.105,.077),Vector3(.061*side,.143,.226),.008,Color.WHITE,Kit.ZINC)
				shell(kit,Vector3(0,.148,.215),Vector3(.222,.122,.115))
		parcel=kit.attach(parent,"FreightCase")
		parcel.visibility_range_end=36.
	parcel.show()

func shell(kit,at: Vector3,extent: Vector3):
	var lid=at+Vector3.UP*extent.y*.85
	kit.soft(at+Vector3.UP*extent.y*.42,extent*Vector3(.97,.84,.97),.02,Color("638292"),Kit.JADE)
	kit.soft(lid,extent*Vector3(1.,.25,1.),.02,Color.WHITE,Kit.IRON)
	for side in [-1.,1.]:
		var strap=lid+Vector3(side*extent.x*.28,0,0)
		kit.box(strap+Vector3.UP*extent.y*.13,Vector3(.018,.004,extent.z+.002),Kit.BELT)
		for end in [-1.,1.]:
			var joint=strap+Vector3.BACK*extent.z*.5*end
			kit.box(joint-Vector3.UP*extent.y*.36,Vector3(.018,extent.y,.004),Kit.BELT)
			kit.box(joint+Vector3.DOWN*.018,Vector3(.025,.026,.008),Color.WHITE,Kit.RUBBER)
	kit.box(lid+Vector3.UP*extent.y*.13,Vector3(.05,.004,.031),Kit.LIGHT)

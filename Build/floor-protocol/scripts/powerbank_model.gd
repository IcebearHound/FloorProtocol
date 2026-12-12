extends RefCounted
const Device=preload("res://scripts/campaign/phone_device.gd")
static func create() -> Node3D:
 var root=Node3D.new(); root.name="PowerBank"
 var metal=Device.material(Color("d1d8dc"),.7); metal.cull_mode=BaseMaterial3D.CULL_DISABLED
 Device.rounded(root,Vector3(.075,.14,.022),.009,Vector3.ZERO,metal)
 var black=Device.material(Color("1d2733")); black.cull_mode=BaseMaterial3D.CULL_DISABLED
 for z in [-.012,.012]:
  Device.rounded(root,Vector3(.050,.028,.002),.004,Vector3(0,.030,z),black)
  for x in [-.015,-.005,.005,.015]:
   var led=Device.material(Color("72e7c9")); led.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
   Device.block(root,Vector3(x,.030,z*1.12),Vector3(.004,.003,.001),led)
 Device.block(root,Vector3(0,.070,0),Vector3(.018,.002,.007),black)
 return root

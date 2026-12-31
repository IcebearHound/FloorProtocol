extends "res://scripts/campaign/paper_writing.gd"
## The carbon top copy is held by the left hand. The right hand checks
## the printed reference, signs and lifts before the original handoff.
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const Carbon=preload("res://scripts/campaign/counterfoil_stock.gd")
const Ninth=preload("res://scripts/campaign/ninth_shift.gd")
const Stub=preload("res://scripts/campaign/safe07_underprint.gd")
const HEADINGS={
	"D1-02/parcel":["槐荫驿站   /   交接单","101 代领","取件码"],
	"D4-02/pickup":["槐荫驿站   /   设备交接单","设备包","取件码"],
	"pickup":["槐荫驿站   /   自提交接单","柜台自提","订单号"],
	"rush":["无人机急送   /   签收联","急送","订单号"],
	"door_claim":["槐荫驿站   /   配送签收联","送到家","订单号"],
	"stub_sign":["留置底联   /   代为签收","试签","留置号"],
	"shift":["夜班交接单   /   替班联","替班","岗号"]
}
var identity=[]
var sheet: Node3D
var registering=false

static func current(p) -> Array:
	var c=p.game.campaign
	if is_instance_valid(c) and c.active:
		return c.signatures.poses.get(p.peer_id,[])
	if p.hold_progress<=0.: return []
	if p.hold_key=="stub_sign": return ["stub_sign","07-乙",minf(1.,p.hold_progress/Stub.HOLD)]
	if p.hold_key in Ninth.PRESS and Ninth.offered(p.game.state): return ["shift","09",minf(1.,p.hold_progress/Ninth.NINTH)]
	return []

func mount(parent: Node3D,layer: int):
	sheet=Node3D.new(); sheet.name="SigningSheet"; parent.add_child(sheet)
	sheet.add_child(self)
	var leaves=Carbon.new()
	leaves.build(Vector2(.26,.19),Color("233f75"))
	leaves.mount(self,"Carbon",layer,0.)
	Print.inset(self,Vector3(.004,-.056,.0015),Vector2(.227,.048))
	var header=Print.Press.face(self,Vector3(0,.051,.0016),Vector2(.238,.045),Print.FORMS,Rect2i(Print.REGISTER.position,Vector2i(617,121)))
	header.name="Registration"
	var title=caption("",0,-50,207); title.name="Heading"; title.modulate=Color("fff4dc")
	for i in 3: caption("",(i-1)*76,-3,68).name="Cell"+str(i)
	var field=caption("签名",-79,45,34); field.name="By"; field.modulate=Color("973620")
	caption("",-78,64,58).name="Signer"
	mount_tools()
	set_layers(layer)

func prepare(p,form: Array):
	var kind=str(form[0]); var serial=str(form[1]); var signer=str(p.name_tag)
	if identity==[kind,serial,signer]: return
	identity=[kind,serial,signer]
	registering=kind=="register"
	$Registration.visible=registering
	$Heading.visible=not registering
	$By.text="代签" if kind=="stub_sign" else "签名"
	if registering:
		var stock=p.game.campaign.public.get("custody",{})
		if p.game.campaign.safe07.live_row(p.peer_id).get("serial","")!=serial: $By.text="代签"
		$Cell0.text=serial
		$Cell1.text="药 %d  电 %d"%[int(stock.get("aid",0)),int(stock.get("battery",0))]
		$Cell2.text="零件 %d"%int(stock.get("parts",0))
	elif kind=="sale":
		$Heading.text="弧光   /   购车单"
		$Cell0.text=serial.get_slice("|",0); $Cell1.text=serial.get_slice("|",1); $Cell2.text=serial.get_slice("|",2)
	else:
		var fields=HEADINGS[kind]
		$Heading.text=fields[0]; $Cell0.text=fields[1]; $Cell1.text=fields[2]; $Cell2.text=serial
	for cell in [$Cell0,$Cell1,$Cell2]:
		cell.pixel_size=minf(12.,68./maxi(1,cell.text.length()))/48000.
	$Signer.text=signer
	$Signer.pixel_size=minf(12.,58./maxi(1,signer.length()))/48000.
	# An individual flourish tied to the printed signer, independent of
	# peer order and frame rate. A new holder doesn't inherit another hand.
	var tilt=0; var tail=0
	for i in signer.length():
		tilt=(tilt*7+signer.unicode_at(i))%13
		tail=(tail+signer.unicode_at(i)*(i+1))%15
	strokes.clear(); progress=-1.
	stroke([0,4,5,10,18,-4],85,13,.085,.17)
	stroke([0,8,9,6,29,0,36,-1,38,1,36,4,23,12,9,18,6,18,7,15,24,-4,30,-7,32,-5,29,3,18,24,15,28,19,26,37,11],-43,46,.25,.48)
	stroke([0,3,16,-2,24,-3,21,1,7,12,2,18,5,19,17,13,33,-9-tilt*.45,35,-8,30,2,18,21,15,25,20,22,37,11,42,10,39,16,43,17,54,10,56,15,71+tail,7],-1,47,.51,.77)
	stroke([0,0,-12,1,-65,4,-96,8,-101,10,-95,11,-50,8,-3,6,16+tail,2],67,65,.79,.89)

func present(p,form: Array,delta: float,close_up: bool):
	sheet.show()
	prepare(p,form)
	var target=float(form[2])
	var t=target
	if progress>=0. and progress<target and target-progress<.19:
		t=move_toward(progress,target,delta*(1.3 if form[0]=="stub_sign" else .67))
	pose_pen(t,true,delta,close_up)

func lower():
	sheet.hide(); rise=0.; progress=-1.

func closeup(view):
	var rest=Transform3D(Basis.from_euler(Vector3(-.68,-.18,.10)),Vector3(.035,-.24,-.38))
	var at=Vector3(.008,.006,-.30)
	if identity[0] in ["shift","stub_sign"]: at=Vector3(-.12,-.136,-.397)
	var ready=Transform3D(Basis.from_euler(Vector3(-.20,-.08,.037)),at)
	sheet.transform=rest.interpolate_with(ready,smoothstep(0.,1.,rise))
	view.prepare_hand(view.player.equipment)
	view_hands(view)

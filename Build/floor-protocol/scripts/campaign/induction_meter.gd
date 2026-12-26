extends "res://scripts/campaign/portable_mesh.gd"
## Three-range induction receiver. A common, hand-fitted head over the
## original 162 mm field case, both in the tray and on a moving wrist.
const BAKELITE=Color("222628")
const SEAL=Color("425055")
const AMBER=Color("ec963e")
const CARD=Color("f6e6c0")
const PALETTE=[Color("7addbd"),Color("ffc26e"),Color("ff7044")]
const HEAD=Vector3(0,0,-13.6)
const PIVOT=Vector3(0,30.55,-26.4)
const HALF=.736
const STEEL_GREY=Color("aeb5b6")
static var moulds={}

func casing():
	# Reader's thumb reaches -31.2 mm during the draw. The back edge
	# of the meter hood is -33.5 mm; leave the grip in its FBX frame.
	pose.origin=HEAD
	soft(Vector3(0,11,-54.8),Vector3(69,20,69.8),8.,Color.WHITE,VULCANITE,Basis.IDENTITY,3.)
	soft(Vector3(0,17,-54.8),Vector3(69.8,2,68.6),7.,Color.WHITE,OXIDE,Basis.IDENTITY,.6)
	soft(Vector3(0,23,-54.8),Vector3(68,11,68.5),6.,Color.WHITE,BLUE,Basis.IDENTITY,2.)
	for side in [-1,1]:
		for i in 5:
			var z=-76.+i*6.
			box(Vector3(side*34.35,12,z),Vector3(2.,14.,3.2),SEAL)
			box(Vector3(side*34.4,19.25,z),Vector3(1.9,1.,2.6),BAKELITE)
		for z in [-82.5,-27.]:
			fastener(Vector3(29.7*side,28.5,z),Basis.IDENTITY,side*z*.69)
	# Selector ferrules and a rolled lower boot, without thickening the
	# thumb contact band or changing the plane which rests on the tray.
	pose.origin=Vector3.ZERO
	soft(Vector3(0,10.5,73.),Vector3(39.,21.,15.7),5.,Color.WHITE,BLUE,Basis.IDENTITY,3.)
	soft(Vector3(0,10.5,68.),Vector3(39.4,20.6,4.),1.8,Color.WHITE,OXIDE,Basis.IDENTITY,1.)
	for side in [-1,1]:
		fastener(Vector3(14*side,21.,74.),Basis.IDENTITY,side*.63)
		for i in 3: box(Vector3(19.35*side,11,71.+3.*i),Vector3(1.8,13.,1.),BAKELITE)
	# Coin-slot zero adjustment. The dark chevrons on the band point
	# away from the operator, in the same direction as the pickup.
	turn(Vector3(0,20.42,52),[Vector2(6.5,0),Vector2(6.5,.8),Vector2(5.8,1.4),Vector2(0,1.4)],BRASS,METAL,24)
	turn(Vector3(0,21.8,52),[Vector2(4.,0),Vector2(3.6,.63),Vector2(0,.63)],STEEL_GREY,METAL,18)
	box(Vector3(0,22.45,52),Vector3(5.,.15,.95),BAKELITE,PAINT,Basis(Vector3.UP,.52))
	for i in 3:
		for side in [-1,1]:
			box(Vector3(side*4.,20.47,29.+i*4.),Vector3(8.3,.3,1.8),AMBER,PAINT,Basis(Vector3.UP,-side*.32))
	# The pickup guard follows the meter, clear of the grip.
	pose.origin=HEAD
	soft(Vector3(0,23,-88.5),Vector3(48.,7.,6.),2.,Color.WHITE,BRONZE,Basis.IDENTITY,1.)
	for i in 6: box(Vector3(-17.5+7.*i,24,-91.5),Vector3(3.1,4.8,1.),BAKELITE)
	panel()

func panel():
	# Pilot windows, separate from the zero stop and the return spring.
	soft(Vector3(0,28.35,-80),Vector3(49.,2.3,11.),3.,BAKELITE,PAINT,Basis.IDENTITY,.76)
	for i in 3:
		var x=(i-1.)*15.
		soft(Vector3(x,29.54,-80),Vector3(13.4,1.5,8.),1.5,STEEL_GREY,METAL,Basis.IDENTITY,.57)
		soft(Vector3(x,30.2,-80),Vector3(12.,.75,6.4),1.2,PALETTE[i].darkened(.51),PAINT,Basis.IDENTITY,.28)
	# A light enamel scale with heavier range divisions, an independent
	# striped danger band and a shadow under the moving pointer.
	soft(Vector3(0,28.6,-50.1),Vector3(61.8,3.5,45.),4.,BAKELITE,PAINT,Basis.IDENTITY,1.)
	soft(Vector3(0,30.24,-50.4),Vector3(57.8,.42,40.7),3.1,CARD,PAINT,Basis.IDENTITY,.14)
	for side in [-1,1]:
		soft(Vector3(29.97*side,31.,-50.7),Vector3(2.,4.1,39.),.96,Color.WHITE,OXIDE,Basis.IDENTITY,.45)
	var pivot=Vector3(0,30.49,PIVOT.z)
	for i in 30:
		var rot=Basis(Vector3.UP,HALF-(i+.5)*2.*HALF/30.)
		var ink=[Color("2a8379"),Color("d89532"),Color("c3432e")][i/10]
		box(pivot+rot*Vector3(0,0,-42),Vector3(2.12,.19,3.65),ink,PAINT,rot)
	for i in 16:
		var rot=Basis(Vector3.UP,HALF-i*2.*HALF/15.)
		var length=8. if i%5==0 else 3.7
		box(pivot+rot*Vector3(0,.04,-40.+length*.5),Vector3(1.6 if i%5==0 else .72,.19,length),BAKELITE,PAINT,rot)
	for side in [-1,1]:
		var centre=Vector3(21.*side,30.53,-44.)
		box(centre,Vector3(6.,.22,1.46),BAKELITE)
		if side>0: box(centre+Vector3.UP*.05,Vector3(1.46,.22,6.),BAKELITE)
	turn(PIVOT,[Vector2(6.1,-2.8),Vector2(6.1,.62),Vector2(5.7,1.),Vector2(0,1.)],BAKELITE,PAINT,24)
	turn(PIVOT,[Vector2(4.3,.84),Vector2(4.3,2.2),Vector2(3.5,2.86),Vector2(0,2.86)],Color.WHITE,BRONZE,24)
	fastener(PIVOT+Vector3.UP*2.8,Basis.IDENTITY,.74)
	# Terminal reserve has its own narrow window below the moving scale.
	soft(Vector3(-17.,30.48,-35.55),Vector3(17.,.64,6.6),1.,BAKELITE)
	box(Vector3(-8.,30.55,-35.55),Vector3(2.3,.39,3.3),BAKELITE)
	for i in 3: box(Vector3(-22.+5.*i,30.82,-35.55),Vector3(3.94,.15,4.6),SEAL)
	for i in 3: box(Vector3(17.5,30.59,-34.-i*2.4),Vector3(11.,.24,1.),SEAL)

func glazed_scale():
	soft(Vector3(0,32.7,-50.95),Vector3(59.,.7,43.),3.1,Color.WHITE,PAINT,Basis.IDENTITY,.26)

func pointer():
	box(Vector3(0,0,-21),Vector3(2.23,.72,38.),BAKELITE)
	box(Vector3(0,.43,-28),Vector3(1.39,.22,27.),Color("e14324"))
	box(Vector3(0,.14,-7),Vector3(3.76,.91,8.4),STEEL_GREY,METAL)

func lamps(level: int):
	for i in level:
		soft(Vector3((i-1.)*15.,30.67,-80.),Vector3(11.9,.69,6.37),1.,PALETTE[i],GLAZE)
		box(Vector3((i-1.)*15.,31.03,-81.),Vector3(9.7,.21,1.4),IVORY,GLAZE)

func reserve(bars: int):
	if bars==0:
		box(Vector3(-23.9,31.,-35.55),Vector3(1.55,.22,4.6),Color("ff5939"),GLAZE)
	for i in bars:
		box(Vector3(-22.+5.*i,31.,-35.55),Vector3(3.94,.22,4.6),Color("91ecd0"),GLAZE)

static func fit(holder: Node3D):
	if moulds.is_empty():
		var factory=load("res://scripts/campaign/induction_meter.gd")
		var s=factory.new(); s.casing(); moulds.hood=s.bake()
		s=factory.new(); s.pointer(); moulds.needle=s.bake()
		s=factory.new(); s.glazed_scale(); moulds.glass=s.glazing()
		moulds.signal=[null]
		moulds.charge=[]
		for level in 4:
			if level>0:
				s=factory.new(); s.lamps(level); moulds.signal.append(s.bake())
			s=factory.new(); s.reserve(level); moulds.charge.append(s.bake())
	part(holder,"InductionHead",moulds.hood)
	part(holder,"Window",moulds.glass).position=HEAD*.001
	var needle=part(holder,"Needle",moulds.needle)
	needle.position=(HEAD+PIVOT+Vector3.UP*1.2)*.001
	needle.rotation.y=HALF
	var returns=part(holder,"Signal",moulds.signal[1])
	returns.position=HEAD*.001; returns.hide()
	var reserve_bar=part(holder,"Charge",moulds.charge[0])
	reserve_bar.position=HEAD*.001; reserve_bar.hide()

# The scan samples *once*. Drive both replicas from the accepted result and
# its existing cooldown, without polling the map or extending detection.
static func sense(holder: Node3D,player):
	var live=player.emf_until>0.
	var level=clampi(player.emf_signal,0,3) if live else 0
	var bars=0 if player.battery<5. else clampi(ceili(player.battery*.03),1,3)
	var lamps_row=holder.get_node("Signal")
	lamps_row.visible=level>0
	if level>0 and lamps_row.mesh!=moulds.signal[level]: lamps_row.mesh=moulds.signal[level]
	var charge=holder.get_node("Charge")
	charge.visible=true
	if charge.mesh!=moulds.charge[bars]: charge.mesh=moulds.charge[bars]
	var age=clampf(6.-player.emf_until,0.,6.)
	var travel=float(level)/3.
	if age<.58:
		var spring=exp(-age*9.7)
		travel=travel*(1.-spring*cos(19.*age))+.09*spring*sin(19.*age)
	var angle=HALF*(1.-2.*clampf(travel,0.,1.055))
	var needle=holder.get_node("Needle")
	if not is_equal_approx(needle.rotation.y,angle): needle.rotation.y=angle

# The cast uses three different wrist creases around this wide, stepped
# head. With an opposing thumb, move the neck to the base of the fingers.
# A short shared hinge instead supports the housing on the heel.
static func seat(holder: Node3D,grip):
	match grip.hand_type:
		grip.Hand.PINCH:
			var spread=smoothstep(.045,.049,grip.reach)
			holder.translate_object_local(Vector3(-.022,.001,-.012).lerp(Vector3(-.026,.002,-.020),spread))
			holder.rotate_object_local(Vector3.BACK,lerpf(.03,.19,spread))
			holder.rotate_object_local(Vector3.RIGHT,-.2)
		grip.Hand.SPLIT:
			holder.translate_object_local(Vector3(-.025,0.,0.))
		grip.Hand.SHORT:
			holder.translate_object_local(Vector3(-.002,.002,0.))
			holder.rotate_object_local(Vector3.BACK,-.1)
			holder.rotate_object_local(Vector3.RIGHT,.2)

static func display_basis(player) -> Basis:
	# Lift the calibrated face slightly into view as the coil energises.
	var t=clampf(6.-player.emf_until,0.,6.)
	var lift=sin(minf(1.,t/.56)*PI) if player.game.head_bob else 0.
	return Basis.from_euler(Vector3(.93+.087*lift,-.12,-.08+.051*lift))

# The authored security desk ends 136 mm short of its reader, 70 mm below
# the instrument. A cantilever cradle bridges that gap without moving
# the interactable or adding collision. Keep the imported base and controls.
func cradle():
	for row in [-76.,65.]:
		soft(Vector3(-94.,-65.,row),Vector3(308,10,36),6.,Color.WHITE,OXIDE,Basis.IDENTITY,2.4)
		fastener(Vector3(-217.,-60.,row),Basis.IDENTITY,row*.2)
		fastener(Vector3(-172.,-60.,row),Basis.IDENTITY,row*.117)
		for side in [-1,1]:
			box(Vector3(side*55.,-37.,row),Vector3(8.,48.,31.),Color.WHITE,BLUE)
			rod(Vector3(side*55.,-19.,row),Vector3(-131.,-62.,row),5.,Color.WHITE,OXIDE,10)
	soft(Vector3(0,-9.,-19.),Vector3(157.,14.,331.),15.,Color.WHITE,BLUE,Basis.IDENTITY,4.)
	for side in [-1,1]:
		soft(Vector3(side*72.,-.5,-42.),Vector3(13.,22.,256.),6.,Color.WHITE,VULCANITE,Basis.IDENTITY,3.)
		for j in 3:
			box(Vector3(side*72.,10.5,35.+15.*j),Vector3(12.,1.,6.),AMBER,PAINT,Basis(Vector3.UP,.34))
	for row in [-64.,54.]: soft(Vector3(0,-1.,row),Vector3(127.,2.,36.),4.,Color.WHITE,VULCANITE)

static func security_desk(holder: Node3D):
	if not holder or holder.has_node("BenchGauge"): return
	var unit=Node3D.new(); unit.name="BenchGauge"
	holder.add_child(unit)
	unit.scale=Vector3.ONE*holder.get_meta("normalized_size").z/.162
	fit(unit)
	var jig=load("res://scripts/campaign/induction_meter.gd").new()
	jig.cradle()
	part(holder,"BenchCradle",jig.bake())

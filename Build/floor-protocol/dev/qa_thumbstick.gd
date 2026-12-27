extends SceneTree
## godot --headless --script res://dev/qa_thumbstick.gd
## No scene, device, synthetic input events or player state required.
const Stick=preload("res://scripts/campaign/thumbstick.gd")
var pad=Stick.new()
var checks=0
var failures=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

# Hold the same position for the exact same wall time across frame schedules.
func degrees(raw: Vector2,seconds: float,frames: Array) -> float:
	pad.reset()
	var total=0.
	var i=0
	while seconds>1.e-9:
		var dt=minf(seconds,frames[i%frames.size()])
		total+=pad.look(raw,dt).length()
		seconds-=dt
		i+=1
	return rad_to_deg(total)

func directions():
	for i in 32:
		var axis=Vector2.from_angle(TAU*i/32.)
		check(pad.walk(axis*.18)==Vector2.ZERO and pad.cursor(axis*.16)==Vector2.ZERO and pad.look(axis*.16,.1)==Vector2.ZERO,"neutral at angle "+str(i))
		var pace=pad.walk(axis*.5)
		check(pace.is_equal_approx(axis*(.32/.77)) and pad.walk(axis*.95).is_equal_approx(axis),"analog and full movement at angle "+str(i))
		check(pad.cursor(axis*1.1).is_equal_approx(axis) and pad.cursor(axis*.25).length()<.05,"cursor speed at angle "+str(i))
		var precise=pad.look(axis*.25,.1)
		check(precise.normalized().is_equal_approx(axis) and rad_to_deg(precise.length())>.3 and rad_to_deg(precise.length())<.5,"fine aim direction "+str(i))
		check(absf(degrees(axis,.24,[1./37.])-52.2)<.001,"full radial speed "+str(i))
	var corner=Vector2(1,-1)
	check(pad.walk(corner).is_equal_approx(corner.normalized()) and absf(degrees(corner,.24,[.24])-52.2)<.001,"square gates never exceed unit-circle speed")
	check(pad.walk(Vector2(.08,-.6)).x>0.,"a shallow curve is not snapped to an axis")
	var last=0.
	for i in range(17,96):
		var rate=degrees(Vector2.RIGHT*(i*.01),1.,[1.])
		check(rate>last,"no notch in the response curve at "+str(i))
		last=rate

func timing():
	var worst=0.
	for schedule in [[1./15.],[1./24.],[1./30.],[1./60.],[1./120.],[1./144.],[1./240.],[.008,.103,.014,.19,.021]]:
		for seconds in [.085,.12,.24,.5,.7133333333,1.]:
			for amount in [.25,.5,.83,1.]:
				var raw=Vector2.RIGHT*amount
				var delta=absf(degrees(raw,seconds,schedule)-degrees(raw,seconds,[seconds]))
				worst=maxf(worst,delta)
		print("THUMBSTICK_TURN dt=",schedule," degrees_at_0.71333s=",degrees(Vector2.RIGHT,.7133333333,schedule))
	check(worst<.001,"frame subdivision must not change the integrated turn")
	check(absf(degrees(Vector2.RIGHT,.7133333333,[.1])-180.)<.001,"full throw reaches a half turn on time")
	print("THUMBSTICK_RATES quarter=",degrees(Vector2.RIGHT*.25,1.,[1./60.])," half=",degrees(Vector2.RIGHT*.5,1.,[1./60.])," max_error_degrees=",worst)

func interruptions():
	var dt=1./60.
	pad.reset()
	var first=pad.look(Vector2.RIGHT,dt)
	pad.look(Vector2.RIGHT,.4)
	check(absf(rad_to_deg(pad.look(Vector2.RIGHT,dt).x)/dt-270.)<.001,"sustained rim rate")
	check(pad.look(Vector2.LEFT,dt).is_equal_approx(-first),"reverse immediately at fresh speed")
	pad.look(Vector2.LEFT,.4)
	check(pad.look(Vector2(.09,-.1),dt)==Vector2.ZERO and pad.walk(Vector2.ZERO)==Vector2.ZERO,"release kills motion without a tail")
	check(pad.look(Vector2.RIGHT,dt).is_equal_approx(first),"neutral clears turn boost")
	pad.look(Vector2.RIGHT,.4)
	var trim=pad.look(Vector2.RIGHT*.4,dt)
	pad.reset()
	check(trim.is_equal_approx(pad.look(Vector2.RIGHT*.4,dt)),"small corrections never inherit turn boost")
	pad.look(Vector2.RIGHT,.4)
	pad.reset()
	check(pad.look(Vector2.DOWN,dt,.5).is_equal_approx(Vector2(0,first.x*.5)),"positive Y, gain applied once")
	pad.reset()
	check(pad.look(Vector2.DOWN,dt).is_equal_approx(Vector2(0,first.x)),"focus reset discards prior acceleration")
	check(pad.look(Vector2.RIGHT,0.)==Vector2.ZERO and pad.look(Vector2.RIGHT,dt,0.)==Vector2.ZERO,"no time or muted gain means no motion")

func _initialize():
	directions()
	timing()
	interruptions()
	print("THUMBSTICK ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

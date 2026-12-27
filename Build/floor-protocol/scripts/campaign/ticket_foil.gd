extends RefCounted
## The clear pulse strip belongs to this viewport. A selection is neither
## evidence nor a vote: only the wristband at the platform can take a ticket.
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
const CLOSE=Rect2(1112,721,158,53)
const STUB=Rect2(868,242,365,348)
const REFERENCE=296.
const COMPARE=Rect2(650,719,226,58)
const PREVIOUS=Rect2(179,719,48,58)
const NEXT=Rect2(227,719,48,58)
var focus=-1
var held=0
var start=REFERENCE
var goal=REFERENCE
var at=0.

static func row(i: int,count: int) -> float:
	# A short platform still uses all of the trace paper.
	return roundf(355.+(i+.5)*(212./maxi(1,count)))

func ready(m: Dictionary,p) -> Array:
	var ids=[]
	if not Pulse.signed_in(m,p): return ids
	for a in m.actors:
		if not a.sample.is_empty(): ids.append(a.id)
	return ids

func unfold(m: Dictionary,p):
	held=0; start=REFERENCE; goal=REFERENCE; at=0.
	var ids=ready(m,p)
	focus=ids[0] if not ids.is_empty() else -1

func y(now: float) -> float:
	return lerpf(start,goal,smoothstep(0.,.155,now-at))

func glide(to: float,now: float):
	if to==goal: return
	start=y(now); at=now; goal=to

func release(now: float):
	held=0; glide(REFERENCE,now)

func input(g,event: InputEvent):
	var m=g.state.metro
	var now=g.state.elapsed
	var mouse=event is InputEventMouseButton
	var motion=event is InputEventMouseMotion
	var key=event is InputEventKey
	if not mouse and not motion and not key: return
	var step=0
	var bind=0
	var target=-1
	var point=Vector2.ZERO
	if key:
		if event.echo: return
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_E or code==KEY_SPACE: bind=code
		elif not event.pressed: return
		elif code in [KEY_LEFT,KEY_UP]: step=-1
		elif code in [KEY_RIGHT,KEY_DOWN]: step=1
		elif code>=KEY_1 and code<=KEY_4: target=code-KEY_1
		else: return
	else:
		point=g.hud.canvas.get_global_transform_with_canvas().affine_inverse()*event.position
		if mouse:
			if event.button_index==MOUSE_BUTTON_LEFT:
				bind=-1
				if event.pressed:
					if CLOSE.has_point(point):
						release(now); g.hud.toggle_rules(); return
					if PREVIOUS.has_point(point): step=-1
					elif NEXT.has_point(point): step=1
					elif not STUB.has_point(point) and not COMPARE.has_point(point): return
					if step: bind=0
			elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				step=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			else: return
	if bind and not event.pressed:
		if bind==held: release(now)
		return
	var ids=ready(m,g.local_player)
	if ids.is_empty(): return
	if not ids.has(focus): focus=ids[0]
	var old=focus
	if step: target=ids[posmod(ids.find(focus)+step,ids.size())]
	elif STUB.has_point(point) and point.y>=355. and point.y<567.:
		target=floori((point.y-355.)*m.actors.size()/212.)
	elif motion: return
	if target>=0:
		if not ids.has(target): return
		focus=target
	if bind and not held:
		held=bind
		g.sound.effect("foil_press",-12.)
	if held: glide(row(focus,m.actors.size()),now)
	if not motion and not bind and old!=focus: g.sound.ui("tab")

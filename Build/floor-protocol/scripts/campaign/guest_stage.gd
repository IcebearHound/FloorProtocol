extends Node3D
## An apparition can leave a fact but never a character, an inventory row
## or a physics body. All seeing players share the host's stage clock.
const Items=preload("res://scripts/campaign/physical_items.gd")
const Fit=preload("res://scripts/campaign/field_hardware.gd")
const Meshwork=preload("res://scripts/campaign/residential_mesh.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
var shared={}
var time=0.
var mounted=false

func tick(_w,_delta: float): pass
func mount(_w): pass
func sample(_w,_state: Dictionary,_delta: float): pass
func retire(): pass
func guide(_c,_s: Dictionary) -> Array: return []

func present(w,state: Dictionary,dt: float):
	var c=w.c
	if state.is_empty():
		hide()
		return
	var stamp=float(c.public.five_day.event_seconds)
	if not mounted:
		mount(w)
		mounted=true
		time=stamp
	show()
	time=stamp if c.game.authority else clampf(time+dt,stamp,stamp+.17)
	sample(w,state,dt)

static func eye(p) -> Vector3:
	return p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)

static func look(p) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)

static func in_room(p) -> bool:
	return Items.live(p) and not p.restrained()

static func present_body(p) -> bool:
	return in_room(p) and not p.monitor and not p.inventory.bag_open

# Match the remote pose packet's busy bit on the host too. A phone or a
# lost window leaves the last aim intact, but not a pair of watching eyes.
static func field_focus(c,p) -> bool:
	if not present_body(p) or p.focus_blocked: return false
	return not p.local or (not c.game.ui_block and not c.game.hud.rules_visible and c.game.pointer.gameplay())

static func sees(c,p,at: Vector3,distance: float,cosine: float) -> bool:
	return field_focus(c,p) and in_view(c,p,at,distance,cosine)

static func in_view(c,p,at: Vector3,distance: float,cosine: float) -> bool:
	var from=eye(p)
	var ray=at-from
	return ray.length_squared()<distance*distance and look(p).dot(ray.normalized())>cosine and c.game.clear_line(from,at)

static func remember(w,key: String,source: String,words: String):
	if not w.c.game.authority or w.c.model.has_fact("five_"+key): return
	w.Rules.evidence(w.c.model,key,source,words)
	w.commit()

static func branch(parent: Node3D,at: Vector3) -> Node3D:
	var root=Node3D.new()
	parent.add_child(root)
	root.position=at
	return root

static func prop(b,parent: Node3D,key: String,distance:=18.) -> MeshInstance3D:
	var obj=b.mount(parent,key,1,distance)
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	obj.set_meta("optical_only",true)
	return obj

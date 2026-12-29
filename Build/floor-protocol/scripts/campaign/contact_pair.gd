extends Node
## A contact print on the back of two negatives. This viewer can see
## the other phone being put away, never which page its owner is reading.
## Nothing in this node is a photograph, a file, or a network message.
const Print=preload("res://scripts/campaign/third_print.gd")
const FOCUS=.58
const WAIT=18.
var c
var panes=[]
var photos=[]
var reader
var facing
var hold=0.
var ready_for=0.
var shutter=-1.
var elapsed=0.
var wait=0.
var lowered=0.

func mount(chapter,first,second):
	name="ThirdPrint"
	c=chapter
	reader=c.game.local_player
	panes=[first,second]
	second.add_child(self)

static func available(p) -> bool:
	return is_instance_valid(p) and p.health>0. and not (p.hidden or p.downed or p.captured or p.monitor or p.traversing or p.restrained() or p.lift_riding)

static func front(p) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)

static func across(g,a,b) -> bool:
	if not available(a) or not available(b) or a==b: return false
	var v=b.global_position-a.global_position
	if absf(v.y)>.81: return false
	v.y=0.
	if v.length_squared()<.36 or v.length_squared()>10.24: return false
	var axis=v.normalized()
	if front(a).dot(axis)<.80 or front(b).dot(axis)>-.80: return false
	return g.clear_line(a.global_position+Vector3.UP*(.95 if a.crouching else 1.35),b.global_position+Vector3.UP*(.95 if b.crouching else 1.35))

static func pose(campaign,id: int) -> String:
	# A missing/stale peer, a QR code and a camera are NOT a stow.
	var view=campaign.social.views.get(id,{})
	return str(view.get("pose","missing"))

static func nearest(campaign,p):
	var other
	for q in campaign.game.players.values():
		if p==q or not is_instance_valid(q) or pose(campaign,q.peer_id)!="reading": continue
		if not across(campaign.game,p,q): continue
		if not other or q.global_position.distance_squared_to(p.global_position)<other.global_position.distance_squared_to(p.global_position): other=q
	return other

func frame():
	var names=[]
	for p in [reader,facing]:
		var label=str(p.name_tag).replace("\n"," ").replace("\r"," ").strip_edges().left(6)
		names.append(label if not label.is_empty() else "住户")
	for pane in panes:
		var photo=Print.new()
		pane.add_child(photo)
		photo.setup(pane.left,names)
		photos.append(photo)
		pane.get_node("Reply").hide()
	c.game.sound.effect("other_fold",-23.,.84)

func withdraw():
	for photo in photos: photo.queue_free()
	for pane in panes:
		if is_instance_valid(pane) and pane.has_node("Reply"): pane.get_node("Reply").show()
	photos.clear()
	set_physics_process(false)

func _physics_process(delta: float):
	if not is_instance_valid(c) or not is_instance_valid(panes[0]):
		set_physics_process(false)
		return
	if c.paused or c.failure or not panes[1].is_visible_in_tree(): return
	var dt=minf(delta,.08)
	if shutter>=0.:
		var previous=shutter
		shutter+=dt
		if previous<.14 and shutter>=.14: c.game.sound.effect("other_shutter",-21.,.83)
		if previous<1.35 and shutter>=1.35: c.game.sound.effect("other_inside",-23.,.86)
		if previous<2.66 and shutter>=2.66: c.game.sound.effect("other_latch",-20.,1.1)
		photos[1].present(ready_for,shutter)
		if shutter>4.1: set_physics_process(false)
		return
	# Give the first, ordinary two-part reply time to be read.
	if not panes[0].has_node("Reply") or not panes[1].has_node("Reply"): return
	elapsed+=dt
	if elapsed<1.66: return
	if not photos.is_empty():
		ready_for+=dt
		for photo in photos: photo.present(ready_for,-1.)
	wait+=dt
	if wait<.1: return
	var interval=wait
	wait=0.
	if not c.active or not available(reader) or c.game.local_player!=reader or pose(c,reader.peer_id)!="reading" or ready_for>WAIT:
		withdraw()
		return
	if photos.is_empty():
		var other=nearest(c,reader)
		if other==null or other!=facing:
			hold=0.
			facing=other
		if not other:
			if elapsed>WAIT: withdraw()
			return
		hold+=interval
		if hold>=FOCUS: frame()
		return
	# Only a living, facing partner who really put the phone down can
	# release the second shutter. Swapping bodies mid-exposure spoils it.
	if not is_instance_valid(facing) or c.game.players.get(facing.peer_id)!=facing or not across(c.game,reader,facing):
		withdraw()
		return
	match pose(c,facing.peer_id):
		"reading": lowered=0.
		"":
			lowered+=interval
			if lowered>=.2 and ready_for>=.64: shutter=0.
		_: withdraw()

extends CanvasLayer
## Local observer only. Reads confirmed state on both host and guest and
## never sets a world flag, captures the pointer or uses the message slot.
const Seal=preload("res://scripts/night_seal.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Lanes=preload("res://scripts/campaign/field_lanes.gd")
var ledger=preload("res://scripts/night_achievements.gd").new()
var hud
var latest=""
var album
var receipt=Control.new()
var queue: Array[String]=[]
var time=0.
var initial=true
var next_read=0.

func install(display):
	hud=display
	# The phone queue and the current frame's caption have first refusal.
	process_priority=5
	name="NightAchievements"; layer=31
	ledger.open("--development" in hud.game.boot_args)
	ledger.earned.connect(collect)
	hud.add_child(self)
	receipt.name="StampReceipt"
	receipt.size=Vector2(380,96)
	receipt.mouse_filter=Control.MOUSE_FILTER_IGNORE
	receipt.draw.connect(draw_receipt)
	add_child(receipt)
	receipt.hide()
	get_viewport().size_changed.connect(fit)
	fit()

func fit():
	var extent=get_viewport().get_visible_rect().size
	receipt.scale=Vector2.ONE*minf(extent.x/1440.,extent.y/900.)
	receipt.position=Vector2(extent.x-410.*receipt.scale.x,32.*receipt.scale.y)

func collect(id: String):
	latest=id
	if is_instance_valid(album) and album.visible and album.selected()==id: return
	queue.append(id)

func read_stamp(id: String):
	# Opening a receipt in the album retires its notification, not the
	# other stamps earned during the same chase.
	if not queue.is_empty() and queue.front()==id:
		time=0.
		receipt.hide()
	queue.erase(id)

func show_album(anchor: Control):
	if is_instance_valid(album) and album.visible: return
	receipt.hide()
	album=load("res://scripts/achievement_album.gd").new()
	album.mount(self,anchor)

func result(state: Dictionary):
	var c=hud.game.campaign
	var player=hud.game.local_player
	if is_instance_valid(c) and c.enabled: ledger.story(c.public,true,player.peer_id if is_instance_valid(player) else 0)
	ledger.result(state)

func _process(delta):
	var g=hud.game
	var c=g.campaign
	if g.phase!="playing":
		initial=true
	elif not g.campaign_loading.busy and is_instance_valid(c) and c.enabled and not c.public.is_empty() and is_instance_valid(g.local_player):
		next_read-=delta
		if initial or next_read<=0.:
			ledger.story(c.public,initial,g.local_player.peer_id)
			next_read=.2; initial=false
		if c.active:
			ledger.encounter(c.public.get("five_day",{}),g.local_player.peer_id)
	if queue.is_empty(): return
	if not available(g,c):
		receipt.hide()
		return
	if not receipt.visible:
		receipt.show()
		receipt.queue_redraw()
	time+=delta
	receipt.modulate.a=smoothstep(0.,.16,time)*(1.-smoothstep(3.5,4.,time))
	receipt.position.y=(32.+12.*(1.-smoothstep(0.,.22,time)))*receipt.scale.y
	if time>=4.:
		queue.pop_front()
		receipt.hide()
		time=0.

func available(g,c) -> bool:
	if not hud.modal.is_empty() or (is_instance_valid(album) and album.visible): return false
	if g.campaign_loading.busy or g.campaign_loading.foreground_claimed or not g.pointer.owns_focus(): return false
	if g.phase=="menu": return g.menu_stage.page.is_empty()
	if g.phase=="result": return true
	if g.phase!="playing" or g.ui_block or hud.backpack.visible or hud.rules_visible: return false
	var p=g.local_player
	if not is_instance_valid(p) or p.captured or p.downed or p.hidden or p.monitor or p.death_until>g.state.get("elapsed",0.): return false
	if is_instance_valid(c) and c.enabled:
		if c.failure or c.paused or c.panel.visible: return false
		# Pause this stamp's own clock. Never consume a hidden receipt or
		# dismiss a banner (including its fade) to announce a reward.
		if is_instance_valid(c.services) and is_instance_valid(c.services.notifications.toast): return false
		if Lanes.hold_post(c): return false
		if c.active and c.notice.is_visible_in_tree() and not c.notice.text.is_empty(): return false
		var rain=c.public.get("five_day",{}).get("world",{}).get("rain",{})
		if rain.get("mode","gone") not in ["track","gone","retreat","hit"]: return false
	return true

func draw_receipt():
	if queue.is_empty(): return
	var id=queue.front()
	var color=Color("f2a17c")
	receipt.draw_rect(Rect2(0,0,380,96),Color("0e1817f5"))
	receipt.draw_rect(Rect2(0,0,4,96),color)
	Seal.stamp(receipt,id,Vector2(55,48),33,color,-.16)
	receipt.draw_string(Ink.BODY,Vector2(106,34),"成就已解锁    /    %02d"%(ledger.ids.find(id)+1),HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)
	receipt.draw_string(Ink.DISPLAY,Vector2(104,73),ledger.ENTRIES[id][0],HORIZONTAL_ALIGNMENT_LEFT,-1,28,Ink.INK)

func _exit_tree():
	if ledger.unsaved: ledger.save()

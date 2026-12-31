extends CanvasLayer
## A transient team receipt. It lives above the phone and inventory, has no
## input or world effects, and leaves the objective and warning slots alone.
const Ink=preload("res://scripts/registry_skin.gd")
const PREFIX="任务完成\n"
const MINT=Color("#92e1c2")
const STAMP=.16
var hud
var card=Control.new()
var pending: Array[String]=[]
var elapsed=0.
var duration=0.

func install(display):
	hud=display
	name="TaskTransition"
	layer=30
	hud.add_child(self)
	card.name="CompletionReceipt"
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.draw.connect(draw_receipt)
	add_child(card)
	clear()

# Keep the ordinary reliable room message readable on earlier builds, too.
func message(result: String,actor: String) -> String:
	return PREFIX+result.replace("\n"," ")+("\n"+actor.replace("\n"," ") if not actor.is_empty() else "")

func enqueue(receipt: String):
	pending.append(receipt)
	set_process(true)

func clear():
	pending.clear()
	card.hide()
	elapsed=0.
	set_process(false)

func fit(alpha: float):
	var extent=get_viewport().get_visible_rect().size
	var factor=minf(extent.x/1440.,extent.y/900.)
	var g=hud.game
	var c=g.campaign
	# Use the empty margin beside a raised handset, not its status bar.
	var space=extent.x
	if c.modal_key=="handbook" and c.panel.visible:
		var margin=c.panel.position.x
		if margin>=(card.size.x+48.)*factor: space=margin
	var rise=(1.-alpha)*12. if g.head_bob and g.horror_fx else 0.
	card.scale=Vector2.ONE*factor
	card.position=Vector2((space-card.size.x*factor)*.5,(34.-rise)*factor).round()

func _process(delta: float):
	var g=hud.game
	if g.phase!="playing" or g.campaign.failure:
		clear()
		return
	if g.campaign_loading.busy or g.campaign_loading.foreground_claimed:
		card.hide()
		return
	# The solo field instrument and handset each acknowledge their own
	# actions. Never replay an old purchase on top of a new conversation.
	var c=g.campaign
	if c.State.FiveDay.active(c.public) and (g.roster.size()<=1 or c.scene_has_floor()):
		clear()
		return
	if hud.modal=="settings" or (c.modal_key=="pause" and c.panel.visible):
		card.hide()
		return
	# Never fast-forward through an entire receipt on a map-loading frame.
	if elapsed==0.:
		var receipt=pending.front()
		card.accessibility_name=receipt
		var width=Ink.BODY.get_string_size(receipt.get_slice("\n",1),HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		card.size=Vector2(clampf(width+108.,352.,536.),80.)
		duration=1.85
	if pending.size()>1: duration=minf(duration,maxf(1.15,elapsed+.22))
	var previous=elapsed
	elapsed+=minf(delta,.1)
	if elapsed>=duration:
		pending.pop_front()
		card.hide()
		elapsed=0.
		set_process(not pending.is_empty())
		return
	if previous<STAMP and elapsed>=STAMP: g.sound.ui("success",&"task")
	var alpha=smoothstep(0.,STAMP,elapsed)*smoothstep(0.,.22,duration-elapsed)
	card.modulate.a=alpha
	fit(alpha)
	card.show()
	card.queue_redraw()

func draw_receipt():
	if pending.is_empty(): return
	var receipt=pending.front()
	var result=receipt.get_slice("\n",1)
	var actor=receipt.get_slice("\n",2)
	var w=card.size.x
	card.draw_rect(Rect2(0,4,w,80),Color(0,0,0,.26))
	card.draw_rect(Rect2(0,0,w,80),Color("#101d1df7"))
	card.draw_rect(Rect2(0,0,w,80),Color("#48685e"),false,1.)
	card.draw_rect(Rect2(0,0,4,80),MINT)
	card.draw_line(Vector2(69,17),Vector2(69,63),Color("#38584f"),1.)
	card.draw_string(Ink.BODY,Vector2(86,29),"任务完成",HORIZONTAL_ALIGNMENT_LEFT,-1,17,MINT)
	if not actor.is_empty():
		card.draw_string(Ink.BODY,Vector2(171,29),actor,HORIZONTAL_ALIGNMENT_RIGHT,w-191,16,Ink.MUTED)
	card.draw_string(Ink.BODY,Vector2(86,59),result,HORIZONTAL_ALIGNMENT_LEFT,w-101,20,Ink.INK)
	var center=Vector2(37,40)
	var t=smoothstep(.04,.26,elapsed)
	card.draw_arc(center,18,-PI/2,TAU*minf(1.,elapsed/STAMP)-PI/2,48,MINT,2.,true)
	var corner=center+Vector2(-2,6)
	card.draw_line(center+Vector2(-9,-1),(center+Vector2(-9,-1)).lerp(corner,minf(1.,t*3.)),MINT,3.,true)
	if t>1./3.: card.draw_line(corner,corner.lerp(center+Vector2(10,-7),(t*3.-1.)*.5),MINT,3.,true)

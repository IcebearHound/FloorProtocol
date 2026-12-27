extends Control
## A signed receipt for custody changes, never a second inventory. Only a
## confirmed server transfer may issue one. Keep the reticle and dialogue free.
const Ink=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const Verbs={
	"make":"制成","drop":"放下","take":"捡起","give":"递出","receive":"接过","return":"代管",
	"pull":"取出","put":"存回","fit":"装入","issue":"领取","seal":"封存",
	"charge":"补电","treat":"急救","repel":"驱散","arm":"布置",
}
const ARRIVALS=["make","take","receive","return","pull","issue","seal"]
const IN=Color("9adecb")
const OUT=Color("ffc188")
var c
var item=""
var flow=""
var amount=0
var deadline=0.
var remaining=0.
var legend=""
var title=""
var icon: Texture2D
var issued=0
var lifetime=0
var compact=false
var owner_generation=0

func issue(chapter,entries: Array):
	c=chapter
	name="StockSlip"
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	var now=Time.get_ticks_msec()
	var first=entries[0]
	if now-issued>1450 or first.key!=item or first.flow!=flow or first.flow=="return" or owner_generation!=chapter.boot_generation: amount=0
	owner_generation=c.boot_generation
	issued=now; item=first.key; flow=first.flow
	lifetime=4000 if flow in ["arm","issue","seal","make"] else 3500 if flow=="return" else 2040
	deadline=float(first.get("deadline",0.))
	legend=""
	match flow:
		"charge": legend="终端  %d%%"%first.n
		"treat":
			legend="暴露 %d"%first.n
			if first.has("health"): legend="生命 %d  "%first.health+legend
		"fit": legend="回路  %d / 2"%first.n
		"make": legend="躲好再往别处扔"
		"issue": legend=Caps.label("Z")+"  扫描 · 5% 电量"
		"seal": legend="送到电梯"
		"take" when item=="case": legend="送到电梯"
		"arm": legend="快走"
	var kinds={}
	for row in entries:
		amount+=int(row.get("count",1))
		kinds[row.key]=true
	var positive=flow in ARRIVALS
	title=c.game.ground.title(item)
	if item=="powerbank": title="充电宝"
	if kinds.size()>1: title+="等 %d 种"%kinds.size()
	icon=c.campaign_inventory.item_icon(item) if c.enabled else Catalog.ui_icon(item)
	accessibility_name="%s%s，%s %d 件"%[Verbs[flow],title,"增加" if positive else "减少",amount]
	if not legend.is_empty(): accessibility_name+="，"+legend
	c.game.sound.ui("move")
	queue_redraw()
	_process(0.)

func _process(_delta):
	var t=Time.get_ticks_msec()-issued
	if t>=lifetime or c.boot_generation!=owner_generation or c.game.phase!="playing":
		hide(); queue_free(); return
	var modal=c.enabled and is_instance_valid(c.panel) and c.panel.visible
	var bag=modal and c.modal_key=="handbook" and c.handbook.page=="inventory"
	var shift=not c.active and c.game.hud.backpack.visible
	if flow=="arm":
		remaining=clampf(deadline-c.game.state.get("elapsed",0.),0.,3.)
		legend="快走  %.1f 秒"%remaining if remaining>0. else "开始播放"
		queue_redraw()
	if modal and not bag or c.active and (c.paused or c.failure or not c.actions.talking.is_empty()) or (not c.active and c.game.hud.rules_visible):
		hide(); return
	if compact!=(bag or shift):
		compact=bag or shift; queue_redraw()
	if shift:
		var pack=c.game.hud.backpack
		if not pack.container.is_empty() or is_instance_valid(pack.inspection) and pack.inspection.enlarged:
			hide(); return
		size=Vector2(254,32); position=Vector2(765,118)
	elif compact:
		# Live in the free stretch of the Main pocket heading. Never cover
		# a slot, the capacity counter or the drop button on repeated clicks.
		var phone=c.handbook.phone
		if not is_instance_valid(phone.inventory_count) or not phone.inventory_count.is_visible_in_tree() or phone.inventory_inspection.enlarged:
			hide(); return
		var counter=phone.inventory_count.get_global_rect()
		var head=phone.inventory_count.get_parent().get_global_rect()
		var start=head.position.x+74.
		if is_instance_valid(phone.dividers) and phone.dividers.visible:
			start=phone.dividers.tabs.back().get_global_rect().end.x+8.
		var width=minf(254.,counter.position.x-start-12.)
		if width<166.: hide(); return
		size=Vector2(width,minf(head.size.y-2.,32.))
		global_position=Vector2(counter.position.x-size.x-12.,roundf(head.get_center().y-size.y*.5))
	else:
		var hint_width=Ink.BODY.get_string_size(legend,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		size=Vector2(maxf(248.,116.+ceilf(hint_width)),58)
		var edge=get_parent().size
		var top=roundf(edge.y*.48)
		var other=c.item_intro.pickup
		if is_instance_valid(other) and other.is_visible_in_tree(): top=maxf(top,other.get_global_rect().end.y+8)
		position=Vector2(edge.x-size.x-32+14.*pow(1.-minf(1.,t/145.),3.),top)
	show()
	modulate.a=smoothstep(0.,80.,t)*smoothstep(0.,300.,lifetime-t)

func _draw():
	var positive=flow in ARRIVALS
	var ink=IN if positive else OUT
	var h=size.y
	var w=size.x
	var cy=roundf(h*.5)
	var side=24. if compact else 42.
	var pad=4. if compact else 9.
	if not compact:
		draw_rect(Rect2(0,0,w,h),Color("0c1215eb"))
		draw_rect(Rect2(w-2,0,2,h),ink)
		draw_rect(Rect2(pad,cy-side*.5,side,side),Color(ink,.065))
	if icon:
		var dims=icon.get_size()
		dims*=minf(side/dims.x,side/dims.y)
		draw_texture_rect(icon,Rect2((Vector2(pad+side*.5,cy)-dims*.5).round(),dims),false)
	var left=pad+side+10.
	var label_w=w-left-53.
	var dy=cy+5 if compact else 22.
	draw_string(Ink.BODY,Vector2(left,dy),Verbs[flow],HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
	if compact: left+=39; label_w-=39
	elif not legend.is_empty():
		draw_string(Ink.BODY,Vector2(left+43,dy),legend,HORIZONTAL_ALIGNMENT_LEFT,w-left-49.,15,Ink.INK)
		if flow=="arm": draw_rect(Rect2(0,h-3.,(w-2.)*remaining/3.,3.),OUT)
	var pt=15 if compact else 17
	var word=title
	if Ink.BODY.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>label_w:
		while word.length()>1 and Ink.BODY.get_string_size(word+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>label_w: word=word.left(-1)
		word+="…"
	draw_string(Ink.BODY,Vector2(left,dy if compact else 45.),word,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Ink.INK)
	draw_string(Ink.INDEX,Vector2(w-50,cy+6 if compact else 45. if not legend.is_empty() else cy+8),("+" if positive else "-")+str(amount),HORIZONTAL_ALIGNMENT_RIGHT,38,18 if compact else 22,ink)

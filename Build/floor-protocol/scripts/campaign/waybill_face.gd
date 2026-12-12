extends "res://scripts/campaign/field_face.gd"
## One slip for the box in sight. Cycling the counter queue never examines
## a box, claims one out of order, or consults the host's hidden visitor type.
var delivery
var pickup=false
var page=0
var counter=""
var serial=""
var contents: Label
var status=""
var ring
var refuse
var next
var elapsed=0.

func open(source,station: String):
	delivery=source; pickup=station==delivery.PICKUP
	mount(delivery.c,320)
	contents=Label.new()
	contents.position=Vector2(80,155)
	contents.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	contents.mouse_filter=MOUSE_FILTER_IGNORE
	Ink.type(contents,Ink.BODY,19,PEN)
	add_child(contents)
	if pickup:
		next=action(KEY_1,"下一张",turn)
	else:
		ring=action(KEY_1,"回拨驿站",operate.bind("five_delivery","callback","phone"))
		refuse=action(KEY_2,"隔门拒收",operate.bind("five_delivery","reject",station),"保持关门，拒收来访",Ink.RED)
	refresh()

func turn():
	page+=1
	refresh()

func _process(delta: float):
	if not is_visible_in_tree(): return
	elapsed+=delta
	if elapsed<.25: return
	elapsed=0
	refresh()

func refresh():
	var f=c.public.five_day
	var orders=f.get("delivery",delivery.initial())
	if pickup:
		var waiting=orders.orders.filter(func(row): return row.status=="station")
		next.visible=waiting.size()>1
		page=page%maxi(waiting.size(),1)
		counter="%02d  /  %02d"%[page+1,waiting.size()] if not waiting.is_empty() else "00"
		if waiting.is_empty():
			serial="没有待取件"; contents.text="次晨到站。"; status="拒收的货也会退回这里"
		else:
			var row=waiting[page]
			serial=row.number; contents.text=delivery.describe(row.goods)
			status="先取柜台上那一件" if page>0 else "放下面单后按 E 取件" if row.get("station_examined",false) else "放下面单，看清柜台上的纸箱"
	else:
		var visit=orders.visit
		var actor=f.world.get("actors",{}).get(delivery.ACTOR,{})
		var row=orders.orders.filter(func(item):return int(item.id)==int(visit.get("order",-1)))
		if visit.is_empty() or row.is_empty(): c.close_panel(); return
		serial=row[0].number
		var waiting=actor.get("phase","") in ["waiting","backing","leaving","left"]
		ring.visible=waiting
		refuse.visible=waiting and not actor.get("chasing",false) and row[0].status not in ["claimed","refunded"]
		counter="HOUSE"
		contents.text=str(visit.get("observed","已看清，记录见手机。")) if visit.get("examined",false) else "订购物品："+delivery.describe(row[0].goods)
		status="脚步还在靠近…" if not waiting else "看清箱子上的单号再签收" if not visit.get("examined",false) else "已回拨 · 去门边核对实物" if visit.get("checked",false) else "留着门闩，先打给驿站"
	contents.size=Vector2(maxf(size.x-113,470.),0)
	# Label's first layout can still report one glyph per line. Measure the
	# printed width, not the transient minimum of a just-mounted label.
	var print_size=Ink.BODY.get_multiline_string_size(contents.text,HORIZONTAL_ALIGNMENT_LEFT,470.,19)
	custom_minimum_size.y=maxf(320,print_size.y+242)
	queue_redraw()

func _draw():
	tag("驿站留底" if pickup else "我的订单",counter)
	word(80,127,serial,32,PEN,-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX if serial.begins_with("HY-") else Ink.BODY)
	var x=size.x-198.
	for i in 46:
		var w=1+(serial.unicode_at(i%serial.length())+i)%4 if not serial.is_empty() else 2
		rule(x,93,w,PEN,39); x+=w+1
	rule(80,size.y-66,size.x-110,Color("a99672"))
	word(80,size.y-28,status,19,SEAL)

extends Control
## A local, north-up schematic. Pins only bind the existing map action.
const Flow=preload("res://scripts/campaign/five_day_workflow.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const PEACH=Color("ffc56a")
const CHALK=Color("e4d2fc")
const INK=Color("241936")
const CIRCUIT=Color("82ceff")
# Short callouts fan out from the actual wall sockets. Normalized positions
# keep the two adjacent panes by the entry individually selectable.
const PINS={
	"front":["前门",.501,.23,.50,.115],"back":["后门",.671,.839,.68,.922],
	"shutter":["卷帘",.252,.23,.208,.115],"inner":["内门",.454,.556,.45,.56],
	"board_east":["东窗",.865,.46,.852,.53],"board_north":["北窗",.7,.145,.777,.085],
	"board_entry_side":["玄关",.545,.19,.506,.094],
	"board_west_front":["西北窗",.251,.23,.24,.115],"board_south":["南窗",.617,.839,.62,.92],
	"board_west":["西窗",.135,.55,.139,.548],"board_north_room":["北窗",.70,.145,.75,.089],
	"board_bath":["浴室窗",.865,.48,.853,.50],
	"board_latch":["后门锁扣",.68,.839,.685,.925],"board_release":["外锁罩",.158,.23,.225,.11]
}
var zone=""
var points={}
var finished=[]
var here=Vector2(-1,-1)
var facing=Vector2.UP
var selected=""
var linked=[]
var message: Label

func setup(c,where: String,options: Array,caption: Label,choose: Callable):
	name="HousePlan_"+where
	custom_minimum_size=Vector2(282,308)
	size_flags_horizontal=SIZE_EXPAND_FILL; mouse_filter=MOUSE_FILTER_IGNORE
	zone=where; message=caption
	var f=c.public.five_day
	var player=c.game.local_player
	var pos=Space.legacy(c,"A02",player.global_position-c.ORIGIN)
	if (zone=="二楼")==(pos.y>2.8) and pos.y>-.5:
		here=Vector2(remap(pos.x,-18.8,-5.35,.135,.865),remap(pos.z,-16.95,-31.1,.145,.839))
		facing=Vector2(-sin(player.yaw),cos(player.yaw))
		if here.x<.135 or here.x>.865 or here.y<(.23 if here.x<.54 else .145) or here.y>.839: here=Vector2(-1,-1)
	var sites=Flow.DOOR_KEYS if zone=="门框" else Flow.BOARD_ZONES[zone]
	for key in sites:
		if f.done.has(key): finished.append(key)
	for task in options:
		if Flow.zone(f.event,task.id)!=zone: continue
		var key=str(task.id).get_slice("_",0) if zone=="门框" else str(task.id)
		var spec=PINS[key]
		var b=Button.new(); b.name="WorkPoint_"+str(task.id); b.text=spec[0]
		var symbol="garage" if key=="shutter" else "door" if zone=="门框" else "lock" if zone=="锁件" else "window"
		Signs.decorate(b,symbol,17)
		b.add_theme_constant_override("h_separation",3)
		b.add_theme_color_override("icon_hover_color",INK); b.add_theme_color_override("icon_pressed_color",INK)
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size",17)
		b.add_theme_color_override("font_hover_color",INK); b.add_theme_color_override("font_pressed_color",INK)
		b.add_theme_stylebox_override("hover",chip(PEACH,PEACH))
		b.add_theme_stylebox_override("pressed",chip(CHALK,CHALK))
		b.add_theme_stylebox_override("focus",chip(Color.TRANSPARENT,Color.WHITE))
		var peer=int(f.get("holds",{}).get(task.id,{}).get("actor",0))
		var other=peer!=0 and peer!=player.peer_id
		var text=c.five_day.Rules.action_words(c.public,task)
		if not task.required: text="选装 · "+text
		if other: text="同伴正在处理 · "+str(spec[0])
		b.accessibility_name="追踪："+text
		b.pressed.connect(choose.bind(c.five_day.physical_key(task.station),str(f.event)))
		b.mouse_entered.connect(highlight.bind(key)); b.focus_entered.connect(highlight.bind(key))
		points[key]={"button":b,"text":text,"busy":other}
		add_child(b)
	resized.connect(place_buttons)
	place_buttons()

func activate():
	if not points.is_empty(): highlight(points.keys()[0] if selected.is_empty() else selected)

func chip(fill: Color,edge: Color) -> StyleBoxFlat:
	var s=StyleBoxFlat.new(); s.bg_color=fill; s.border_color=edge
	s.set_corner_radius_all(19); s.set_border_width_all(1); s.set_content_margin_all(3)
	return s

func highlight(key: String):
	selected=key
	# Show the common release independently of keyboard/mouse focus.
	# A lone fitted-by-hand pane stays brass, even in the same room.
	linked=points.keys().filter(func(id):return not Flow.circuit(id).is_empty())
	if not is_instance_valid(message): return
	message.text=points[key].text
	for id in points:
		var b=points[id].button; var hot=id==selected
		var tint=CHALK if points[id].busy else CIRCUIT if id in linked and linked.size()>1 else PEACH
		b.add_theme_stylebox_override("normal",chip(tint if hot else Color("382754"),tint))
		b.add_theme_color_override("font_color",INK if hot else tint)
		b.add_theme_color_override("icon_normal_color",INK if hot else tint)
	queue_redraw()

func place_buttons():
	for key in points:
		var spec=PINS[key]; var b=points[key].button
		b.size=Vector2(64 if b.text.length()<=2 else 82 if b.text.length()==3 else 100,42)
		var pivot=Vector2(spec[3],spec[4])*size
		b.position=(pivot-b.size*.5).clamp(Vector2(4,2),(size-b.size-Vector2(4,2)).max(Vector2(4,2))).round()
	queue_redraw()

func line(a: Vector2,b: Vector2,color: Color,width: float=1.0):
	draw_line(a*size,b*size,color,width,true)

func room(x: float,y: float,label: String):
	var at=Vector2(x,y)*size
	draw_string(get_theme_default_font(),at+Vector2(-44,6),label,HORIZONTAL_ALIGNMENT_CENTER,88,16,CHALK)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	for x in range(8,int(size.x),16): draw_line(Vector2(x,0),Vector2(x,size.y),Color("ffffff09"))
	for y in range(8,int(size.y),16): draw_line(Vector2(0,y),Vector2(size.x,y),Color("ffffff09"))
	var hull=PackedVector2Array()
	for v in [Vector2(.135,.23),Vector2(.54,.23),Vector2(.54,.145),Vector2(.865,.145),Vector2(.865,.839),Vector2(.135,.839)]: hull.append(v*size)
	draw_colored_polygon(hull,Color("37274e"))
	hull.append(hull[0]); draw_polyline(hull,Color("b295d7"),3,true)
	var wall=Color("9683bf")
	for pair in [[.23,.51],[.597,.839]]: line(Vector2(.454,pair[0]),Vector2(.454,pair[1]),wall,3)
	if zone=="二楼":
		line(Vector2(.54,.35),Vector2(.865,.35),wall,2.5)
		line(Vector2(.69,.35),Vector2(.69,.50),wall,2.5)
		line(Vector2(.454,.61),Vector2(.59,.61),wall,2.5)
		line(Vector2(.67,.61),Vector2(.865,.61),wall,2.5)
		room(.298,.4,"西卧"); room(.697,.263,"北卧"); room(.656,.734,"南卧")
		for v in [Vector2(.265,.677),Vector2(.56,.72),Vector2(.805,.25)]:
			draw_rect(Rect2((v-Vector2(.035,.065))*size,Vector2(.07,.13)*size),wall,false,1.5)
			line(v-Vector2(.035,.036),v+Vector2(.035,-.036),wall)
	else:
		line(Vector2(.495,.62),Vector2(.58,.62),wall,2.5)
		line(Vector2(.71,.62),Vector2(.865,.62),wall,2.5)
		room(.29,.462,"车库"); room(.666,.42,"客厅"); room(.68,.741,"厨房")
		for i in 8: line(Vector2(.179+.019*i,.226),Vector2(.179+.019*i,.236),CHALK,2)
		draw_arc(Vector2(.466,.23)*size,23,0,PI*.5,18,CHALK,1.2,true)
		line(Vector2(.466,.23),Vector2(.466,.302),CHALK)
	for i in 9: line(Vector2(.498,.305+i*.019),Vector2(.564,.305+i*.019),wall)
	draw_string(get_theme_default_font(),Vector2(8,19),"北",HORIZONTAL_ALIGNMENT_LEFT,20,14,CHALK)
	Signs.stamp(self,Vector2(15,32),"north",16,CHALK)
	if linked.size()>1:
		# Follow the outside walls, never draw across room labels or stairs.
		var path=[Vector2(.545,.19),Vector2(.545,.177),Vector2(.70,.177),Vector2(.835,.177),Vector2(.835,.46)]
		if zone=="二楼":
			path=[Vector2(.70,.177),Vector2(.573,.177),Vector2(.573,.263),Vector2(.167,.263),Vector2(.167,.806),Vector2(.617,.806)]
		var tint=CIRCUIT if selected in linked else Color(CIRCUIT,.68)
		for i in range(1,path.size()):
			draw_dashed_line(path[i-1]*size,path[i]*size,tint,2.,5.,true,true)
		for id in linked:
			var spec=PINS[id]
			var at=Vector2(spec[1],spec[2])
			var foot={"board_entry_side":0,"board_north":2,"board_east":4,"board_north_room":0,"board_west":3,"board_south":5}[id]
			var edge=path[foot]
			if id=="board_west": edge.y=at.y
			line(at,edge,tint,2.)
	for key in finished:
		var spec=PINS[key]; var at=Vector2(spec[1],spec[2])*size
		draw_circle(at,10,CIRCUIT,true,-1,true)
		draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(5,-4)]),INK,2.4,true)
	if here.x>=0:
		var at=here*size
		draw_circle(at,10,Color("8bddf338"),true,-1,true)
		draw_line(at,at+facing*15,Color("8bddf3"),3,true)
		draw_circle(at,5,Color("8bddf3"),true,-1,true)
	for key in points:
		var spec=PINS[key]; var at=Vector2(spec[1],spec[2])*size
		var b=points[key].button
		var tint=CIRCUIT if key in linked and linked.size()>1 else PEACH
		draw_line(at,b.position+b.size*.5,tint,1.5,true)
		if key==selected: draw_arc(at,9.,0.,TAU,24,tint,1.6,true)
		draw_circle(at,5,tint,true,-1,true)

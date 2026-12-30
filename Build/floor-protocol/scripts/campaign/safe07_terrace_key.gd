extends RefCounted
## Linked stair symbols and the three printable survey bands. Wall, paper
## and player use the same origin. Never extrapolate a fourth floor tab.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const COLORS=[Color("f4f5f9"),Color("ffdb94"),Color("9fcfff"),Color("ffac85")]
const CENTRAL=preload("res://assets/last_service/check_exchange.png")
const W=84.
var chosen=0
var tabs=[]
var tracked=-2

func build(plan):
	for index in 4:
		var b=Button.new()
		b.name="Storey%d"%index
		b.tooltip_text="恢复全图" if index==0 else L.name_of(index)+"  /  "+["","−06.30","−10.50","−14.70"][index]+" m"
		b.accessibility_name=b.tooltip_text
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var plate=AtlasTexture.new()
		plate.atlas=Sheet.ANNEX_ART
		plate.region=Rect2(Sheet.Signs.index_tile(index))
		plate.filter_clip=true
		for state in ["normal","hover","pressed","hover_pressed"]:
			var skin=StyleBoxTexture.new()
			skin.texture=plate
			skin.modulate_color=Color("bccde4") if state=="normal" else Color("ffdf9c") if state in ["pressed","hover_pressed"] else Color.WHITE
			b.add_theme_stylebox_override(state,skin)
		b.toggle_mode=true
		b.pressed.connect(frame.bind(plan,index))
		b.mouse_entered.connect(plan.hover.bind(""))
		plan.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		b.offset_left=(index-2)*W+2.; b.offset_right=b.offset_left+W-4.
		b.offset_top=11.; b.offset_bottom=40.
		tabs.append(b)
	select(0)

func select(index: int):
	chosen=index
	for i in tabs.size(): tabs[i].set_pressed_no_signal(i==index)

func frame(plan,index: int):
	plan.show_deck(index)

func status(plan,p):
	var current=L.number(p.position) if plan.known(p) else -1
	if current!=tracked:
		tracked=current
		for i in tabs.size():
			tabs[i].accessibility_name=("所在楼层，" if current==i else "")+tabs[i].tooltip_text
	# The amber latch indicates the selected view. The pale locator above
	# it follows the player independently, even when viewing another floor.
	var left=Vector2(plan.size.x*.5-W*2.,0.)
	var latch=left+Vector2((chosen+.5)*W,44.)
	plan.draw_line(latch-Vector2(30,0),latch+Vector2(30,0),Sheet.GOLD,3.,true)
	if current>0:
		var mid=left+Vector2((current+.5)*W,10.)
		plan.draw_colored_polygon(PackedVector2Array([mid-Vector2(8,8),mid+Vector2(8,-8),mid]),Sheet.AQUA)
	elif current<0:
		var badge=Rect2(plan.size.x*.5-119.,50.,89.,29.)
		plan.draw_texture_rect_region(Sheet.ANNEX_ART,badge,Rect2(Sheet.Signs.index_tile(7)))
		var note="楼层读数中断"
		if L.private_floor(p.position): note="最后读数  −14.70 m"
		var pen=badge.position+Vector2(99.,20.)
		plan.draw_string_outline(Ink.BODY,pen,note,HORIZONTAL_ALIGNMENT_LEFT,155.,15,5,Sheet.GROUND)
		plan.draw_string(Ink.BODY,pen,note,HORIZONTAL_ALIGNMENT_LEFT,155.,15,Sheet.ALERT)

static func tint(region: int) -> Color:
	return COLORS[clampi(region,0,3)]

static func elevator(canvas: Control,c: Vector2,d: float,ink: Color):
	canvas.draw_rect(Rect2(c-Vector2.ONE*d,Vector2.ONE*d*2.),Sheet.GROUND)
	canvas.draw_rect(Rect2(c-Vector2.ONE*d,Vector2.ONE*d*2.),ink,false,1.3,true)
	for s in [-1,1]:
		var p=c+Vector2(-.312*s,0.)*d
		var apex=Vector2.UP*s*d*.59
		canvas.draw_line(p-apex,p+apex,ink,1.4,true)
		for a in [-1,1]:
			canvas.draw_line(p+apex,p+apex*.34+Vector2.RIGHT*a*d*.256,ink,1.3,true)

static func exchange(origin: Vector2,scale_m: float) -> Rect2:
	var center=origin+Vector2(L.EXCHANGE.x,L.EXCHANGE.z)*scale_m
	var half=Vector2.ONE*L.CORE*scale_m
	return Rect2(center-half,half*2.)

static func stairs(canvas: Control,origin: Vector2,scale_m: float,deck: int):
	if deck==3:
		var core=exchange(origin,scale_m)
		canvas.draw_rect(core,Color("132440"))
		canvas.draw_rect(core,Sheet.DIM,false,1.4)
		var bar=Vector2.ONE*scale_m*.457
		for k in 4:
			var direction=Vector2.DOWN.rotated(k*PI*.5)
			var center=core.get_center()+direction*scale_m*L.CORE
			var extent=bar*(Vector2(1.,.365) if k%2 else Vector2(.365,1.))
			canvas.draw_rect(Rect2(center-extent,extent*2.),Sheet.GOLD)
		var caption=Vector2(1.,.25)*clampf(scale_m*5.8,18.,109.)
		if scale_m>6.:
			canvas.draw_texture_rect_region(CENTRAL,Rect2(core.get_center()-caption*.5,caption),Rect2(891,448,878,214))
	var ink=tint(deck)
	for run in L.WELLS:
		if run.tag>=5 or deck<run.first or deck>run.last: continue
		var bounds=L.region(run)
		var box=Rect2(origin+bounds.position*scale_m,bounds.size*scale_m)
		var anchor=origin+Vector2(run.x,run.z)*scale_m
		canvas.draw_rect(box.grow(-1.),Color("334e77"))
		if scale_m>=5.:
			var count=12 if scale_m>=10. else 6
			for side in [-1.,1.]:
				var first=anchor+Vector2(side*1.51,L.MID)*scale_m*run.sign
				for k in count+1:
					var at=first+Vector2.DOWN*(L.RUN*k/count*scale_m*run.sign)
					canvas.draw_line(at-Vector2.RIGHT*scale_m*1.15,at+Vector2.RIGHT*scale_m*1.15,Color(ink,.61),1.,true)
				var last=first+Vector2.DOWN*L.RUN*scale_m*run.sign
				var end=(first if side>0 else last).lerp(last if side>0 else first,.18)
				var d=Vector2.DOWN*side*run.sign*scale_m*.51
				if deck==run.last: d*=-1.
				if deck==run.last: end=first+last-end
				canvas.draw_line(first,last,ink,1.15,true)
				canvas.draw_polyline(PackedVector2Array([end+d+d.orthogonal()*.65,end,end+d-d.orthogonal()*.65]),ink,1.5,true)
		var mid=anchor+Vector2(0.,1.55 if scale_m>=5. else 3.4)*scale_m*run.sign
		var em=clampi(roundi(scale_m*1.95),12,18)
		canvas.draw_circle(mid,em*.675,Sheet.GROUND,true,-1.,true)
		canvas.draw_string(Ink.BODY,mid-Vector2(13.,-em*.37),L.LETTERS[run.tag],HORIZONTAL_ALIGNMENT_CENTER,26.,em,ink)
	var freight=origin+Vector2(L.FREIGHT.x,L.FREIGHT.z)*scale_m
	elevator(canvas,freight,clampf(scale_m*1.18,6.,14.),ink)
	if scale_m>=6.:
		canvas.draw_string(Ink.BODY,freight+Vector2(-18.,-maxf(10.,scale_m*1.33)), "F1",HORIZONTAL_ALIGNMENT_CENTER,36.,14,ink)

static func stamps(origin: Vector2,scale_m: float,deck: int) -> Array:
	var marks=[]
	if deck==3: marks.append(exchange(origin,scale_m))
	for run in L.WELLS:
		if run.tag<5 and deck>=run.first and deck<=run.last:
			marks.append(Rect2(origin+L.region(run).position*scale_m,L.region(run).size*scale_m))
	var c=origin+Vector2(L.FREIGHT.x,L.FREIGHT.z)*scale_m
	marks.append(Rect2(c-Vector2(16,32),Vector2(32,48)))
	return marks

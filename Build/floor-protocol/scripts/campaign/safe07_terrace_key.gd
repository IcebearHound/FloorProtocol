extends RefCounted
## Linked stair symbols and the three printable survey bands. Wall, paper
## and player use the same origin. Never extrapolate a fourth floor tab.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const REGIONS=[Rect2(),Rect2(-35.,-23.4,66.5,44.4),Rect2(-21.,-49.1,55.,32.),Rect2(-25.,-64.4,58.9,21.8)]
const COLORS=[Color("f4f5f9"),Color("ffdb94"),Color("9fcfff"),Color("ffac85")]
const LABELS=["全图","B1  核验","B2  监管","B3  运维"]
const W=84.
var chosen=0
var tabs=[]
var tracked=-1

func build(plan):
	for index in 4:
		var b=Button.new()
		b.name="Storey%d"%index
		b.text=LABELS[index]
		b.tooltip_text="恢复全图" if index==0 else L.name_of(index)+"  /  "+["","−06.30","−10.50","−14.70"][index]+" m"
		b.accessibility_name=b.tooltip_text
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font",Ink.BODY)
		b.add_theme_font_size_override("font_size",15)
		for state in ["normal","hover","pressed","hover_pressed"]:
			var skin=StyleBoxFlat.new()
			skin.bg_color=Color("22385b") if state=="normal" else Color("3e577c")
			skin.set_corner_radius_all(4)
			skin.border_color=COLORS[index]
			if state in ["pressed","hover_pressed"]: skin.border_width_bottom=3
			b.add_theme_stylebox_override(state,skin)
			b.add_theme_color_override("font_"+state+"_color",COLORS[index])
		b.toggle_mode=true
		b.pressed.connect(frame.bind(plan,index))
		b.mouse_entered.connect(plan.hover.bind(""))
		plan.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		b.offset_left=(index-2)*W+1.; b.offset_right=b.offset_left+W-2.
		b.offset_top=9.; b.offset_bottom=44.
		tabs.append(b)
	select(0)

func select(index: int):
	chosen=index
	for i in tabs.size(): tabs[i].set_pressed_no_signal(i==index)

func frame(plan,index: int):
	if index==0: plan.magnify(0.)
	else: plan.frame_region(REGIONS[index])
	select(index)

func status(plan,p):
	var current=-1 if L.private_floor(p.position) else L.number(p.position)
	if current!=tracked:
		tracked=current
		for i in tabs.size(): tabs[i].text=("• " if current==i else "")+LABELS[i]
	if current<0:
		var label="定位中断   /   最后读数  −14.70 m"
		var rect=Rect2(plan.size.x*.5-139.,49.,278.,29.)
		plan.draw_rect(rect,Sheet.GROUND)
		plan.draw_string(Ink.BODY,rect.position+Vector2(0,20),label,HORIZONTAL_ALIGNMENT_CENTER,278.,15,Sheet.ALERT)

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

static func stairs(canvas: Control,origin: Vector2,scale_m: float,wall=false):
	for run in L.RETURNS+[L.STRAIGHTS[0]]:
		var bounds=L.region(run)
		var fill=Color("cbb593") if wall else Color("485571") if run.upper==1 else Color("375781")
		var ink=Color("1b3760") if wall else tint(run.upper)
		var box=Rect2(origin+bounds.position*scale_m,bounds.size*scale_m)
		canvas.draw_rect(box.grow(-1.),fill)
		var two=run.has("jamb")
		for i in 2:
			var side=run.sign if i==0 or not two else -run.sign
			var x=run.x+(L.RUN*run.sign*i if two else (run.first+(L.RUN+run.mid)*i)*side)
			var z=run.z+(.5*run.span*(1.-i*2.) if two else 0.)
			var width=run.span*(.368 if two else .764)
			var count=12 if scale_m>=13. else 6
			for k in count+1:
				var at=origin+Vector2(x+L.RUN*side*k/count,z)*scale_m
				canvas.draw_line(at-Vector2.DOWN*width*scale_m,at+Vector2.DOWN*width*scale_m,Color(ink,.64),1.,true)
		var mid=box.get_center()
		if two: mid.x=origin.x+(run.x+(L.RUN+L.APRON*.52)*run.sign)*scale_m
		var size=clampf(scale_m*1.39,12.,18.)
		canvas.draw_circle(mid,size*.672,Sheet.GROUND,true,-1.,true)
		canvas.draw_string(Ink.BODY,mid-Vector2(13.,-size*.37),L.LETTERS[run.tag],HORIZONTAL_ALIGNMENT_CENTER,26.,roundi(size),ink if not wall else Color.WHITE)
	for car in L.CARS:
		var at=origin+Vector2(car.x,car.z)*scale_m
		elevator(canvas,at,clampf(scale_m*1.014,7.,14.),tint(car.upper))

static func stamps(origin: Vector2,scale_m: float) -> Array:
	var marks=[]
	for run in L.RETURNS+[L.STRAIGHTS[0]]:
		marks.append(Rect2(origin+L.region(run).position*scale_m,L.region(run).size*scale_m))
	for car in L.CARS:
		var at=origin+Vector2(car.x,car.z)*scale_m
		marks.append(Rect2(at-Vector2.ONE*10.,Vector2.ONE*20.))
	return marks

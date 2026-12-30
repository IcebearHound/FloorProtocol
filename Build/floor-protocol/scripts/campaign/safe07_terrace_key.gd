extends RefCounted
## Linked stair symbols and the three printable survey bands. Wall, paper
## and player use the same origin. Never extrapolate a fourth floor tab.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const REGIONS=[Rect2(),Rect2(-35.,-23.4,66.5,44.4),Rect2(-21.,-49.1,55.,32.),Rect2(-25.,-69.66,58.9,27.06)]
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
	if index==0: plan.magnify(0.)
	else: plan.frame_region(REGIONS[index])
	select(index)

func status(plan,p):
	var current=-1 if L.private_floor(p.position) else L.number(p.position)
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
		var note="最后读数  −14.70 m" if L.number(p.position)>=3 else "最后读数  −10.50 m"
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

static func stairs(canvas: Control,origin: Vector2,scale_m: float,wall=false):
	var core=exchange(origin,scale_m)
	canvas.draw_rect(core,Color("ccb996") if wall else Color("132440"))
	canvas.draw_rect(core,Color("26324b") if wall else Sheet.FLOOR,false,1.8)
	var bar=Vector2.ONE*scale_m*.594
	for k in 4:
		var direction=Vector2.DOWN.rotated(k*PI*.5)
		var center=core.get_center()+direction*scale_m*3.04
		var size=bar*(Vector2(1.,.365) if k%2 else Vector2(.365,1.))
		canvas.draw_rect(Rect2(center-size,size*2.),Color("9e361d") if wall else Sheet.GOLD)
	var caption=Vector2(1.,.25)*clampf(scale_m*6.45,32.,109.)
	canvas.draw_texture_rect_region(CENTRAL,Rect2(core.get_center()-caption*.5,caption),Rect2(891,448,878,214))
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
	var marks=[exchange(origin,scale_m)]
	for run in L.RETURNS+[L.STRAIGHTS[0]]:
		marks.append(Rect2(origin+L.region(run).position*scale_m,L.region(run).size*scale_m))
	for car in L.CARS:
		var at=origin+Vector2(car.x,car.z)*scale_m
		marks.append(Rect2(at-Vector2.ONE*10.,Vector2.ONE*20.))
	return marks

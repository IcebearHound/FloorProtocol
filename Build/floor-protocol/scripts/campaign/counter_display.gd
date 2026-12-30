extends Control
## One orthographic stage for the entire counter. No duplicate camera
## per product, and no more GPU work once the chosen item settles.
const Props=preload("res://scripts/held_prop_factory.gd")
const Rules=preload("res://scripts/campaign/counter_service.gd")
const Fonts=preload("res://scripts/registry_skin.gd")
const FRAME=Vector2(788,468)
const INK=Color("292514")
const CHERRY=Color("972e1e")
const ANGLES={
	"battery":Vector3(.22,.29,.23),"water":Vector3(.28,-.36,.12),
	"flashlight":Vector3(.31,1.11,-.07),"aid":Vector3(1.08,.35,.03),
	"medicine":Vector3(.27,.48,-.03),"parts":Vector3(.92,.65,.11),
	"defibrillator":Vector3(1.15,.18,-.14),"pizza":Vector3(1.10,.85,0.),
	"bread":Vector3(.58,.2,.04),"muffin":Vector3(.32,.15,.03),
	"sandwich":Vector3(.39,.18,.02),"bandage":Vector3(.69,.45,-.10)
}
signal picked(index: int)
var surface: SubViewport
var pieces=[]
var buttons=[]
var selection=-1
var count=0
var columns=0
var rows=0
var cell=Vector2.ZERO
var rung=0.

func stock(items: Array,library):
	name="CounterDisplay"
	size=FRAME
	columns=2 if items.size()<=4 else 3 if items.size()==9 else 5 if items.size()>12 else 4
	count=items.size()
	rows=ceili(float(count)/columns)
	cell=FRAME/Vector2(columns,rows)
	cell.y=minf(cell.y,318.)
	surface=SubViewport.new()
	surface.size=Vector2i(FRAME*1.5)
	surface.own_world_3d=true; surface.transparent_bg=true
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE
	preload("res://scripts/render_quality.gd").closeup(surface,Viewport.MSAA_2X)
	add_child(surface)
	var camera=Camera3D.new(); surface.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=FRAME.y*.001; camera.position=Vector3(0,0,1)
	camera.near=.1; camera.far=2.
	var room=Environment.new()
	room.background_mode=Environment.BG_COLOR
	room.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color=Color("d4e5dc"); room.ambient_light_energy=.64
	camera.environment=room
	for row in [[Vector3(-44,-27,0),Color("ffe8c9"),1.83],[Vector3(-23,154,0),Color("bbeaff"),1.82]]:
		var light=DirectionalLight3D.new()
		light.rotation_degrees=row[0]; light.light_color=row[1]; light.light_energy=row[2]
		surface.add_child(light)
	for i in items.size():
		var item=items[i]
		var product=Props.create(item,library)
		var mount=Node3D.new(); mount.name="Stock_"+item
		surface.add_child(mount); mount.add_child(product)
		var base=Basis.from_euler(Vector3(.22,.42,-.11) if item in Rules.Catalog.Food.CANS else ANGLES.get(item,Vector3(.77,.17,0.)))
		var box=library.bounds(product,Transform3D(base,Vector3.ZERO))
		product.position-=base.inverse()*box.get_center()
		var factor=minf(minf(252.,cell.x*.78)/box.size.x,minf(212.,cell.y-74.)/box.size.y)
		var tile=slot(i)
		var xy=tile.get_center()-Vector2(0,24)
		var rest=(xy-size*.5)*Vector2(.001,-.001)
		pieces.append({"item":item,"mount":mount,"base":base.scaled(Vector3.ONE*factor*.001),
			"rest":Vector3(rest.x,rest.y,0.),"width":factor*box.size.x,"height":factor*box.size.y,"mix":0.})
		place(pieces.back(),0.,0.)
		var button=Button.new()
		button.name="Choose_"+item
		button.flat=true; button.focus_mode=Control.FOCUS_NONE
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for style in ["normal","hover","pressed","focus"]: button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		button.position=tile.position; button.size=tile.size
		var offer=Rules.Catalog.DEFINITIONS[item]
		button.accessibility_name="%s，%d 元"%[offer.name,offer.price]
		button.mouse_entered.connect(func():picked.emit(i))
		button.pressed.connect(func():picked.emit(i))
		add_child(button); buttons.append(button)
	set_process(false)
	queue_redraw()

func slot(i: int) -> Rect2:
	var left=(columns-count%columns)*cell.x*.5 if count%columns!=0 and i/columns==rows-1 else 0.
	return Rect2(Vector2(left,(FRAME.y-cell.y*rows)*.5)+Vector2(i%columns,i/columns)*cell,cell)

func pick(index: int):
	if selection==index: return
	selection=index
	queue_redraw()
	set_process(true)

func ring():
	rung=1.
	set_process(true)

func place(row: Dictionary,amount: float,cash: float):
	row.mix=amount
	var up=amount*(1.-cash)
	var factor=1.+.055*up-.084*cash
	var turn=Basis(Vector3.UP,.17*up)*Basis(Vector3.BACK,-.04*up)
	row.mount.transform=Transform3D((turn*row.base).scaled(Vector3.ONE*factor),row.rest+Vector3.UP*(up*.006-cash*.004))

func _process(delta: float):
	var moving=false
	rung=move_toward(rung,0.,delta*4.)
	for i in pieces.size():
		var to=1. if i==selection else 0.
		var row=pieces[i]
		var amount=move_toward(row.mix,to,delta*6.4)
		place(row,amount,sin(PI*rung)*to)
		if amount!=to: moving=true
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()
	if not moving and rung==0.:set_process(false)

func _draw():
	if pieces.is_empty():return
	for i in pieces.size():
		var desc=pieces[i]
		var r=slot(i)
		var center=r.get_center()+Vector2(0,desc.height*.32-23.)
		draw_set_transform(center,0.,Vector2(minf(desc.width*.55,cell.x*.45),minf(14.,desc.width*.09)))
		for j in 6:draw_circle(Vector2.ZERO,1.11-j*.13,Color(0,0,0,.16))
		draw_set_transform(Vector2.ZERO)
		if selection==i:
			var pad=r.grow(-7)
			draw_rect(pad,Color("ffcf760d"))
			for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
				var v=Vector2.ONE-2*corner
				var at=pad.position+pad.size*corner
				for dir in [Vector2.RIGHT,Vector2.DOWN]: draw_line(at,at+v*dir*14,Color("ffc877"),2.5)
	draw_texture_rect(surface.get_texture(),Rect2(Vector2.ZERO,size),false)
	for i in pieces.size():
		var key=pieces[i].item
		var item=Rules.Catalog.DEFINITIONS[key]
		var tile=slot(i)
		var w=cell.x-12. if columns==5 else minf(cell.x-44.,190.)
		var tag=Rect2(tile.get_center().x-w*.5,tile.end.y-50.,w,35.)
		draw_rect(Rect2(tag.position+Vector2(1,4),tag.size),Color("0000008d"))
		draw_rect(tag,Color("ffc77a") if selection==i else Color("dfd6b7"))
		draw_rect(Rect2(tag.position,Vector2(4,tag.size.y)),CHERRY)
		var y=tag.position.y+24.
		draw_string(Fonts.BODY,Vector2(tag.position.x+10.,y),Rules.LABELS.get(key,item.name),HORIZONTAL_ALIGNMENT_LEFT,-1,18,INK)
		draw_string(Fonts.INDEX,Vector2(tag.end.x-69.,y),"¥%d"%item.price,HORIZONTAL_ALIGNMENT_RIGHT,60.,19,CHERRY)

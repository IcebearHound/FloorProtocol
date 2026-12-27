extends Node3D
## Same carbon copy on the till and in the close-up. The cashier uncovers
## it after asking the caller through the glass. Only the original sight
## test can add evidence; printing and reading never write story state.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Sequence=preload("res://scripts/campaign/five_day_shop_sequence.gd")
const COUNTER=Vector3(4.513,1.887,-77.786)
const SLOT=Vector3(-.156,.197,.028)
const EYE=COUNTER+Vector3(.064,.294,.156)
const INK=Color("2a3532")
const RED=Color("ac382d")
const TITLE=Color("245446")
const Tags=preload("res://scripts/registry_skin.gd")
const STOCK=preload("res://assets/fieldwork/waybill.png")
const SHOP=preload("res://assets/fieldwork/storefronts.png")
const TORCH=preload("res://assets/fieldwork/torch.png")
const CELL=preload("res://assets/fieldwork/battery.png")
const PAGE=Vector2(310,374)
var stand: MeshInstance3D
var display: TextureRect
var print_time=-1.
var revealed=-1.
var roll: SubViewport

class Inked extends Control:
	func _draw():
		var w=PAGE.x
		var cut=STOCK.get_size()
		draw_texture_rect_region(STOCK,Rect2(Vector2.ZERO,PAGE),Rect2(cut*Vector2(.117,.34),cut*Vector2(.733,.38)))
		draw_texture_rect_region(SHOP,Rect2(13,12,w-26,71),Rect2(Vector2.ZERO,SHOP.get_size()*Vector2(1,.496)))
		draw_string(Tags.BODY,Vector2(19,112),"收银存根",HORIZONTAL_ALIGNMENT_LEFT,136,20,TITLE)
		draw_string(Tags.INDEX,Vector2(175,112),"01  /  POS 02",HORIZONTAL_ALIGNMENT_RIGHT,113,19,INK)
		for row in 2:
			var y=126+row*87
			for x in range(16,293,9):
				draw_line(Vector2(x,y),Vector2(x+5,y),INK,1.25)
			draw_string(Tags.INDEX,Vector2(18,y+51),"19:03" if row==0 else "19:05",HORIZONTAL_ALIGNMENT_LEFT,66,22,INK)
			var frame=Rect2(82,y+10,66,66)
			draw_texture_rect(TORCH if row==0 else CELL,frame,false)
			draw_string(Tags.BODY,Vector2(155,y+51),"手电" if row==0 else "电池",HORIZONTAL_ALIGNMENT_LEFT,65,23,INK)
			draw_string(Tags.INDEX,Vector2(221,y+54),"× 1" if row==0 else "× 2",HORIZONTAL_ALIGNMENT_CENTER,69,30,RED if row==0 else TITLE)
		draw_line(Vector2(18,301),Vector2(w-18,301),INK,1.4)
		draw_texture_rect_region(STOCK,Rect2(23,317,165,37),Rect2(cut*Vector2(.116,.748),cut*Vector2(.557,.195)))
		draw_set_transform(Vector2(251,330),-.12)
		draw_rect(Rect2(-39,-17,78,38),RED,false,2.)
		draw_rect(Rect2(-36,-14,72,32),RED,false,1.)
		draw_string(Tags.BODY,Vector2(-34,9),"已 售",HORIZONTAL_ALIGNMENT_CENTER,68,19,RED)

func install(c,parent: Node3D):
	name="LastSale"
	parent.add_child(self)
	transform=Transform3D(Basis(Vector3.UP,PI*.5),Space.point(c,"B05",COUNTER)).translated_local(SLOT)
	hide()

# The stationary parts share the till's existing paint and metal batches.
# Work from the paper nip. +Z is the customer's side; the laminate surface
# sits a millimetre above the original COUNTER anchor.
const WIDTH=.137
const ARC=WIDTH*PAGE.y/PAGE.x
const ENTRY=15.*PI/180.
const EXIT=56.*PI/180.
const ROLLER=.0065

static func fit_press(b):
	var old=b.pose
	b.pose=old.translated_local(SLOT)
	var shell=Color("c0bba9")
	var graphite=Color("47585a")
	var slot=Color("172227")
	var lever=Color("bf6e3c")
	b.soft(Vector3(0,-.186,-.027),Vector3(.212,.020,.225),.019,b.RUBBER)
	b.soft(Vector3(0,-.12,-.027),Vector3(.224,.126,.242),.022,shell,b.PAINT,Basis.IDENTITY,.010)
	b.soft(Vector3(0,-.053,-.027),Vector3(.221,.011,.239),.020,slot)
	b.soft(Vector3(0,-.041,-.027),Vector3(.225,.014,.244),.021,graphite)
	# Hinged roll cover, rear pivot, vents and side release.
	b.soft(Vector3(0,-.021,-.079),Vector3(.221,.054,.136),.018,graphite,b.PAINT,Basis.IDENTITY,.014)
	for side in [-1,1]:
		var x=side*.112
		b.rod(Vector3(x*.88,-.030,-.120),Vector3(x,-.030,-.120),.012,b.RUBBER,b.PAINT,12)
		b.rod(Vector3(x,-.030,-.120),Vector3(x+side*.001,-.030,-.120),.006,b.STEEL,b.METAL,10)
		for i in 7:
			b.box(Vector3(x,-.099,-.108+i*.012),Vector3(.002,.036,.005),graphite)
		b.box(Vector3(x,-.081,.029),Vector3(.003,.025,.055),b.RUBBER)
		b.box(Vector3(x+side*.0017,-.081,.029),Vector3(.002,.017,.042),lever)
	# Dark open throat, side guides, rubber platen tangent to the sheet.
	b.box(Vector3(0,-.018,0),Vector3(.190,.033,.027),slot)
	for side in [-1,1]:
		b.box(Vector3(.085*side,-.010,0),Vector3(.023,.024,.034),graphite)
		b.box(Vector3(.075*side,-.005,0),Vector3(.005,.014,.023),b.STEEL,b.METAL)
	var axle=-Vector3(0,sin(ENTRY),cos(ENTRY))*ROLLER
	b.rod(axle-Vector3.RIGHT*.074,axle+Vector3.RIGHT*.074,ROLLER,b.RUBBER,b.PAINT,24)
	b.box(Vector3(0,-.004,.005),Vector3(.146,.009,.009),b.STEEL,b.METAL)
	b.box(Vector3(0,-.002,.006),Vector3(.145,.008,.004),b.INK)
	# Inclined console: sink the feed switch and two indicator lenses into
	# the panel rather than drawing a row of floating squares on the body.
	b.pose=b.pose*Transform3D(Basis(Vector3.RIGHT,.35),Vector3(0,-.034,.052))
	b.soft(Vector3.ZERO,Vector3(.221,.034,.084),.014,graphite,b.PAINT,Basis.IDENTITY,.007)
	b.box(Vector3(0,.017,0),Vector3(.185,.003,.052),slot)
	b.soft(Vector3(.059,.020,0),Vector3(.048,.009,.034),.006,lever)
	for i in 3: b.box(Vector3(.059,.0245,-.006+i*.006),Vector3(.031,.0015,.002),b.SAFFRON)
	for i in 2:
		var lens=Vector3(-.074+i*.026,.018,0)
		b.rod(lens,lens+Vector3.UP*.003,.0075,graphite,b.PAINT,12)
		b.rod(lens,lens+Vector3.UP*.004,.0046,Color("7fe2b3") if not i else Color("8e6744"),b.GLAZE,12)
	b.pose=old.translated_local(SLOT)
	# Under-cut for the roll-door catch on the customer face.
	b.box(Vector3(0,-.088,.094),Vector3(.132,.026,.003),graphite)
	b.box(Vector3(0,-.083,.097),Vector3(.114,.016,.007),shell)
	b.box(Vector3(0,-.139,.094),Vector3(.056,.009,.003),b.ENAMEL)
	b.pose=old

# Circular arc, constant print pitch. The old forward curl turned the
# entire printed side away from the counter light. Feed towards the roll;
# the paper faces the customer and picks up the overhead pool.
static func stock_point(u: float,t: float) -> Vector3:
	var angle=lerpf(ENTRY,EXIT,t)
	var radius=ARC/(EXIT-ENTRY)
	return Vector3((u-.5)*WIDTH,radius*(sin(angle)-sin(ENTRY)),radius*(cos(angle)-cos(ENTRY)))

static func sheet(texture: Texture2D) -> ArrayMesh:
	var face=StandardMaterial3D.new()
	face.albedo_texture=texture
	face.albedo_color=Color("d1cfca")
	face.roughness=.96; face.metallic_specular=.06
	face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	face.texture_repeat=false
	# A weak, ink-masked return like the breakfast chits. Never add a
	# uniform white floor to dark type, even in the backlit shop.
	face.emission_enabled=true; face.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	face.emission_texture=texture; face.emission=Color("fffcf6")
	face.emission_energy_multiplier=.28
	var paper=SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start=0
	for rear in [false,true]:
		for i in 13:
			# The fine teeth only subdivide the last strip. The reverse
			# samples blank stock at the margin, never mirrored evidence.
			var cuts=48 if i==12 else 1
			for j in range(cuts+1):
				var u=float(j)/cuts
				for edge in 2:
					var t=(i+edge)/13.
					if i==12 and edge and j%2: t-=.006
					var angle=lerpf(ENTRY,EXIT,t)
					var normal=Vector3(0,sin(angle),cos(angle))
					paper.set_uv(Vector2(.017,.5) if rear else Vector2(u,1.-t))
					paper.set_normal(-normal if rear else normal)
					paper.add_vertex(stock_point(u,t))
				if j:
					for v in ([0,2,1,2,3,1] if rear else [0,1,2,2,1,3]):
						paper.add_index(start-2+v)
				start+=2
	paper.set_material(face)
	return paper.commit()


func make_copy(c):
	roll=SubViewport.new(); roll.name="Counterfoil"
	roll.size=Vector2i(PAGE*2); roll.disable_3d=true
	roll.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(roll)
	var ticket=Inked.new()
	ticket.size=PAGE; ticket.scale=Vector2.ONE*2
	roll.add_child(ticket)
	stand=MeshInstance3D.new()
	stand.name="Curl"; stand.mesh=sheet(roll.get_texture())
	stand.set_meta("optical_only",true)
	stand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stand)
	display=TextureRect.new()
	display.name="ReceiptLoupe"; display.texture=roll.get_texture()
	display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	display.size=PAGE; display.pivot_offset=PAGE*.5
	display.rotation=-.026; display.hide()
	display.accessibility_name="六一二便利店 · 收银存根　19:03 手电一支，19:05 电池两节"
	c.prompt.get_parent().add_child(display)
	display.set_anchors_preset(Control.PRESET_CENTER_RIGHT)

func update(visitor,story: Dictionary,customer: Dictionary):
	var ready_to_read=story.event=="D1-05" and (customer.get("shop_line",0)>=Sequence.LINES.size() or story.done.has("receipt") or story.done.has("bag"))
	visible=ready_to_read
	if not ready_to_read:
		print_time=-1.; revealed=-1.
		if is_instance_valid(display):
			display.queue_free(); display=null
			stand.queue_free(); stand=null
			roll.queue_free(); roll=null
		return
	var c=visitor.c
	var now=float(c.public.total_time)
	if not is_instance_valid(stand): make_copy(c)
	if print_time<0. or now<print_time:
		print_time=now-(.5 if story.done.has("receipt") else 0.)
	if now-print_time<=.5 or stand.scale.y<.999:
		var fraction=lerpf(.035,1.,smoothstep(0.,.4,now-print_time))
		stand.scale=Vector3(1,fraction,fraction)
		stand.get_active_material(0).uv1_scale=Vector3(1,fraction,1)
	var p=c.game.local_player
	var reading=is_instance_valid(p) and c.active and not c.paused and not c.failure and not c.panel.visible and c.actions.talking.is_empty() and not c.game.ui_block and p.camera==p.get_viewport().get_camera_3d()
	reading=reading and visitor.shop_sequence.inside(p) and visitor.w.interaction.looking(p,c.targets.five_shop_register)
	display.visible=reading
	if not reading: revealed=-1.; return
	if revealed<0. or now<revealed: revealed=now
	var amount=smoothstep(0.,.16,now-revealed)
	if amount==1. and display.modulate.a==1.: return
	display.offset_left=-PAGE.x-54.+(1.-amount)*27.
	display.offset_right=display.offset_left+PAGE.x
	display.offset_top=-PAGE.y*.5-25.; display.offset_bottom=display.offset_top+PAGE.y
	display.modulate.a=amount

func _exit_tree():
	if is_instance_valid(display): display.queue_free()

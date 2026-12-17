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

func make_copy(c):
	roll=SubViewport.new(); roll.name="Counterfoil"
	roll.size=Vector2i(PAGE*2); roll.disable_3d=true
	roll.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(roll)
	var ticket=Inked.new()
	ticket.size=PAGE; ticket.scale=Vector2.ONE*2
	roll.add_child(ticket)
	var face=StandardMaterial3D.new()
	face.albedo_texture=roll.get_texture()
	face.roughness=.92; face.metallic_specular=.09
	face.cull_mode=BaseMaterial3D.CULL_DISABLED
	face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var paper=SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var t=i/12.
		for side in 2:
			paper.set_uv(Vector2(side,1.-t))
			paper.set_normal(Vector3(0,-.61*t,1).normalized())
			paper.add_vertex(Vector3((side-.5)*.137,.157*t,.048*t*t))
		if i>0:
			var k=(i-1)*2
			for v in [k,k+2,k+1,k+1,k+2,k+3]: paper.add_index(v)
	paper.set_material(face)
	stand=MeshInstance3D.new()
	stand.name="Curl"; stand.mesh=paper.commit()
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
	if print_time<0.:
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
	if revealed<0.: revealed=now
	var amount=smoothstep(0.,.16,now-revealed)
	if amount==1. and display.modulate.a==1.: return
	display.offset_left=-PAGE.x-54.+(1.-amount)*27.
	display.offset_right=display.offset_left+PAGE.x
	display.offset_top=-PAGE.y*.5-25.; display.offset_bottom=display.offset_top+PAGE.y
	display.modulate.a=amount

func _exit_tree():
	if is_instance_valid(display): display.queue_free()

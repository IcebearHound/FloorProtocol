extends Control
## Pick the evidence, not a line of dialogue. The existing choice model still
## owns the selected ID, shortcuts and authority checks. No extra inventory.
const Prompts=preload("res://scripts/campaign/safe07_actions.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const Body=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Pad=preload("res://scripts/pad_caps.gd")
const GOLD=Color("ffc186")
const WHITE=Color("f1ede2")
const SHADOW=Color("0b110ffc")
const DURATION=1.12
var picker
var camera: Camera3D
var station=""
var objects=[]
var current=""
var clock=0.
var initial: Transform3D
var hitboxes=[]
var hand: Node3D
var mark: MeshInstance3D
var refund: Label3D
var actions
var receiver
var captions=[]

func _ready():
	name="CounterEvidence"
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Pad.watch(queue_redraw)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	process_priority=6
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide(); set_process(false)

func enter(c,key: String):
	station=key; actions=c.actions
	picker=actions.textbox.choices; camera=actions.camera
	picker.optic=self; picker.scroll.hide()
	receiver=c.safe07.fittings.intercom
	if key=="meal":
		hand=c.safe07.service_view
		camera.cull_mask|=2
		objects=[c.safe07.serving_bowls[0],c.safe07.fittings.ward.ticket]
		captions=["在碗底画圈","退餐，拿走票"]
	else:
		objects=[receiver.handset]
		captions=["核实重号"]
	show(); set_process(true); queue_redraw()

func restore_prop():
	if current.is_empty(): return
	var part=objects[0 if current=="list" else 1]
	if is_instance_valid(part): part.transform=initial
	if is_instance_valid(hand):
		if current=="list" and is_instance_valid(hand.setting) and hand.setting.sticks.visible:
			hand.setting.on_counter(actions.c.safe07.hot,0.)
		hand.inspecting=false; hand.hide_view()
	if is_instance_valid(mark): mark.hide(); mark.queue_free()
	if is_instance_valid(refund): refund.hide(); refund.queue_free()
	refund=null
	mark=null; current=""; clock=0.; queue_redraw()

func leave():
	restore_prop()
	if is_instance_valid(picker):
		picker.optic=null; picker.scroll.show()
	objects.clear(); hitboxes.clear(); captions.clear()
	actions=null; hand=null; camera=null; picker=null; receiver=null; station=""
	set_process(false); hide()

func allowed(index: int) -> bool:
	return index>=0 and index<objects.size() and index<picker.rows.size() and picker.rows[index].id!="__end" and not picker.rows[index].get("disabled",false)

func activate(index: int):
	if not current.is_empty() or not allowed(index): return
	picker.select(index)
	if station=="alarm":
		picker.accept()
		return
	if not is_instance_valid(objects[index]): return
	current="list" if index==0 else "withdraw"
	hand.inspecting=true
	initial=objects[index].transform
	clock=0.
	actions.c.game.sound.spatial("cloth",objects[index].global_position,-16)
	if index==0:
		mark=receiver.Tape.ink_circle(objects[0],true)
		mark.hide()
	else:
		refund=Print.refund(objects[1],Vector3(.018,.034,.007),.028)
		refund.hide()
	queue_redraw()

func _process(delta):
	if not is_instance_valid(camera) or not camera.current or not is_instance_valid(picker): leave(); return
	if current.is_empty(): return
	var index=0 if current=="list" else 1
	if not allowed(index) or not is_instance_valid(objects[index]): restore_prop(); return
	var prop=objects[index]
	clock+=delta
	var t=clampf(clock/DURATION,0.,1.)
	var out=smoothstep(.0,.34,t)
	var dropping=smoothstep(.7,1.,t)
	# A marked place needs a short lead-in: clear the rim before
	# turning the dish, then put the pair back after touchdown.
	if index==0 and hand.setting.sticks.visible:
		var aside=smoothstep(.0,.11,t)*(1.-smoothstep(.89,1.,t))
		hand.setting.on_counter(actions.c.safe07.hot,aside)
		out=smoothstep(.11,.35,t)
		dropping=smoothstep(.67,.89,t)
	var palm=hand.raise_evidence(actions.c,camera,out-dropping,index==1)
	var from_counter=prop.get_parent().global_transform*initial
	# Bring the actual counter object into the same measured palm used at
	# supper. Turn the bottom towards the player, then set the bowl back.
	var grasp=palm*Transform3D(Basis(Vector3.RIGHT,-1.86),Vector3(-.03,.103,-.014))
	if index==0:
		prop.global_transform=from_counter.interpolate_with(grasp,out-dropping)
		if t>=.32:
			mark.show()
			mark.material_override.set_shader_parameter("amount",smoothstep(.32,.49,t))
	else:
		grasp=palm*Transform3D(Basis(Vector3.BACK,-.115),Vector3(-.129,.052,.016))
		prop.global_transform=from_counter.interpolate_with(grasp,out)
		if t>=.45 and not refund.visible:
			refund.show()
			actions.c.game.sound.spatial("switch",prop.global_position,-19)
	if t>=1.:
		# Esc and a peer taking the other branch can both cancel a reach.
		# Restore before dispatch: accepting may synchronously close this shot.
		restore_prop()
		if actions.c.game.pointer.focused and allowed(index):
			picker.select(index); picker.accept()

func local_point(node: Node3D) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse()*camera.unproject_position(node.global_position)

# This shot has a free pointer. A clicks the actual bowl, ticket or
# receiver, rather than dispatching a number to the selected row.
static func badge_key(key: String) -> String:
	return "鼠标左键" if Pad.active and Pad.cursor and key!="Esc" else key

func label_box(center: Vector2,cap: String,copy: String,selected: bool) -> Rect2:
	var width=maxf(144.,copy.length()*23.+70.)
	var box=Rect2(Vector2(clampf(center.x-width*.5,18.,size.x-width-18.),center.y-24.),Vector2(width,48.))
	var tint=Color("ffce85") if selected else Color("e8eee7")
	if copy=="核实重号":
		var start=box.position+Vector2(46,32)
		draw_string_outline(Body,start,copy,HORIZONTAL_ALIGNMENT_LEFT,-1,23,7,SHADOW)
		draw_string(Body,start,copy,HORIZONTAL_ALIGNMENT_LEFT,-1,23,tint)
	else: Prompts.show_print(self,box,Prompts.CHOICES.find(copy),tint)
	var key=Pad.label(badge_key(cap))
	var extent=minf(width*.192,34.)
	var badge=Rect2(box.position+Vector2(width*.128,24)-Vector2.ONE*extent*.5,Vector2.ONE*extent)
	Prompts.keycap(self,badge,key,Color.WHITE if selected else tint)
	return box

func _draw():
	hitboxes.clear()
	if not is_instance_valid(camera) or not is_instance_valid(picker): return
	if current.is_empty():
		for i in objects.size():
			if not allowed(i) or not is_instance_valid(objects[i]): continue
			var radio=station=="alarm"
			var selected=picker.selected==i
			var center=local_point(objects[i])
			var reach=Vector2(65,112) if radio else Vector2(76,54) if i==0 else Vector2(151,43)
			var side=-1. if i==0 else 1.
			var dot=center+Vector2(side*reach.x,0) if not radio else center+Vector2(62,-20)
			var pin=dot+Vector2(side*105,-91) if not radio else dot+Vector2(21,178)
			var elbow=Vector2(pin.x,dot.y)
			var color=GOLD if selected else WHITE
			for stroke in [true,false]:
				draw_polyline(PackedVector2Array([dot,elbow,pin]),SHADOW if stroke else color,4. if stroke else 1.6,true)
			draw_circle(dot,8,SHADOW); draw_circle(dot,6,color,selected,-1. if selected else 2.,true)
			var area=label_box(pin,"E" if radio else str(i+1),captions[i],selected)
			hitboxes.append({"id":i,"surface":Rect2(center-reach,reach*2.),"label":area})
	var exit=label_box(Vector2(size.x-108,55),"Esc","挂断" if station=="alarm" else "退开",false)
	hitboxes.append({"id":-2,"label":exit,"surface":exit})

func hit(point: Vector2) -> int:
	var local=get_global_transform_with_canvas().affine_inverse()*point
	for h in hitboxes:
		if h.surface.has_point(local) or h.label.has_point(local): return h.id
	return -1

func input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_ESCAPE: return false
		if not current.is_empty(): return true
		if event.alt_pressed or event.is_command_or_control_pressed(): return false
		if key in [KEY_LEFT,KEY_RIGHT] and station=="meal":
			picker.move_selection(-1 if key==KEY_LEFT else 1); return true
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_1,KEY_2]:
			if not event.echo: activate(key-KEY_1 if key in [KEY_1,KEY_2] else picker.selected)
			return true
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var i=hit(event.position)
		if event is InputEventMouseMotion:
			if current.is_empty() and allowed(i): picker.select(i)
		elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if i==-2: picker.confirmed.emit("__end")
			else: activate(i)
		return true
	return false

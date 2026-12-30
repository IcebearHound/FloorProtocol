extends MarginContainer
## A cutout of the actual recovered item shares the field instrument's
## lighting. The rest of the strip is for the result, never the next step.
const Gauge=preload("res://scripts/campaign/field_instrument.gd")
const Icons=preload("res://scripts/item_icons.gd")
var main=Label.new()
var finding=Label.new()
var extra=Label.new()
var mark=Control.new()
var picture: Texture2D
var text=""
var item=""
var bearing=""
var positive=false

func _init():
	name="FieldStamp"
	hide()
	add_theme_constant_override("margin_left",6)
	add_theme_constant_override("margin_right",11)
	add_theme_constant_override("margin_top",4)
	add_theme_constant_override("margin_bottom",5)
	var line=HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	add_child(line)
	mark.custom_minimum_size=Vector2(33,32)
	mark.draw.connect(impress)
	line.add_child(mark)
	var rows=VBoxContainer.new()
	rows.alignment=BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation",0)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(rows)
	for label in [finding,main,extra]:
		label.add_theme_font_override("font",Gauge.FACE)
		label.add_theme_font_size_override("font_size",17 if label==main else 16)
		label.add_theme_color_override("font_color",Gauge.WARM if label==finding else Gauge.BONE if label==main else Gauge.COOL)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing",1)
		rows.add_child(label)
	for n in [self,line,mark,rows,finding,main,extra]: n.mouse_filter=Control.MOUSE_FILTER_IGNORE

func present(lines: String,model,clear: bool):
	var caption=model.findings.caption if clear else ""
	var art=model.artwork if lines.begins_with("✓ ") else ""
	var serial=model.single.get("id","") if not lines.is_empty() else ""
	var stamp="发现疑点  /  "+caption if not caption.is_empty() else ""
	if text!=lines or item!=art or bearing!=serial or finding.text!=stamp:
		text=lines; item=art; bearing=serial
		finding.text=stamp
		finding.visible=not stamp.is_empty()
		main.visible=not lines.is_empty()
		visible=main.visible or finding.visible
		if not visible: return
		positive=text.begins_with("✓ ")
		accessibility_name=stamp+"。"+text if finding.visible else text
		picture=Icons.field_texture(item)
		main.text=text.get_slice("\n",0).trim_prefix("✓ ")
		extra.visible=text.contains("\n")
		extra.text=text.substr(text.find("\n")+1) if extra.visible else ""
		mark.custom_minimum_size=Vector2(46,44) if picture else Vector2(33,29)
		queue_redraw()
		mark.queue_redraw()
	if visible:
		var ttl=maxf(maxf(model.remaining,model.money_remaining),model.findings.remaining)
		modulate.a=smoothstep(0.,.33,ttl)
		finding.modulate.a=smoothstep(0.,.33,model.findings.remaining)

func _draw():
	var frame=Rect2(Vector2.ZERO,size)
	draw_rect(frame,Color("071011ed"))
	draw_rect(Rect2(0,0,size.x,1),Color("466462"))
	draw_rect(Rect2(0,1,3,size.y-1),Gauge.COOL if positive and not finding.visible else Gauge.WARM)
	for i in 3:
		var at=Vector2(size.x-8-i*4,5)
		draw_line(at,at+Vector2(-2,4),Color("597069"),1.25,true)

func impress():
	var p=mark.size*.5
	var ink=Gauge.COOL if positive and not finding.visible else Gauge.WARM
	if bearing=="threshold" and positive:
		# The handle, mouth, and inverted foot. Water falls beside it.
		mark.draw_polyline(PackedVector2Array([p+Vector2(-10,8),p+Vector2(-8,-8),p+Vector2(3,-8),p+Vector2(5,8)]),ink,2.,true)
		mark.draw_line(p+Vector2(-13,8),p+Vector2(11,8),ink,2.,true)
		mark.draw_line(p+Vector2(-6,-11),p+Vector2(1,-11),ink,2.,true)
		mark.draw_arc(p+Vector2(5,0),4.,-PI*.5,PI*.5,10,ink,2.,true)
		mark.draw_line(p+Vector2(10,-12),p+Vector2(10,-7),Gauge.WARM,2.,true)
		mark.draw_circle(p+Vector2(13,-2),1.5,Gauge.WARM,true,-1.,true)
		return
	if finding.visible and not picture:
		# An open eye, not a check mark beside a suspect's claim.
		var contour=PackedVector2Array()
		for i in 25:
			var a=i*TAU/24.
			contour.append(p+Vector2(13.*cos(a),7.*sin(a)*absf(sin(a))))
		mark.draw_polyline(contour,ink,1.75,true)
		mark.draw_circle(p,3.5,ink,true,-1.,true)
		return
	if picture:
		mark.draw_circle(p,20,Color("293739"),true,-1.,true)
		mark.draw_texture_rect(picture,Rect2(p-Vector2.ONE*22,Vector2.ONE*44),false)
		p+=Vector2(16,13)
		mark.draw_circle(p,8,Gauge.INK,true,-1.,true)
	else:
		mark.draw_arc(p,11.,.17,TAU-.17,32,ink,1.25,true)
	if positive:
		var r=.78 if picture else 1.
		mark.draw_polyline(PackedVector2Array([p+Vector2(-5,0)*r,p+Vector2(-1,4)*r,p+Vector2(6,-4)*r]),ink,2.,true)
	else:
		mark.draw_line(p-Vector2(5,0),p+Vector2(5,0),ink,2.,true)
		mark.draw_line(p-Vector2(0,5),p+Vector2(0,5),ink,2.,true)

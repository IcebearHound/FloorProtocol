extends Control
## Current charge is solid. The engraved strokes show the part one cell
## can actually restore before the unit hits its ceiling.
const Ink=preload("res://scripts/registry_skin.gd")
const Key=preload("res://scripts/field_prompt.gd")
const Art=preload("res://scripts/item_icons.gd")
const Rubber=preload("res://assets/fieldwork/vulcanite.png")
const GREEN=Color("a3dcb5")
const HONEY=Color("ffc788")
var stock={}
var action_width=0.

func bind(data: Dictionary):
	stock=data
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	accessibility_name=stock.title+" %d%%  "%stock.level+stock.hint
	action_width=Key.width("左键",stock.verb)
	if stock.cells>0:
		accessibility_name+="   换后 %d%%"%stock.goal
	else: accessibility_name+="   暂不可用"
	custom_minimum_size=Vector2(208+action_width+(66 if stock.cells>0 else 0),56.)

func _draw():
	var tint=GREEN if stock.level>50 else HONEY if stock.level>20 else Color("ff8964")
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a1013ed"))
	draw_texture_rect_region(Rubber,Rect2(0,0,204,56),Rect2(41,20,477,130),Color(.75,.85,.85,.62))
	draw_string(Ink.BODY,Vector2(13,24),stock.title,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Ink.INK)
	draw_string(Ink.INDEX,Vector2(119,24),"%d%%"%stock.level,HORIZONTAL_ALIGNMENT_RIGHT,70,22,tint)
	for i in 20:
		var pos=Vector2(14+i*8.8,34)
		draw_rect(Rect2(pos,Vector2(7,9)),Color("475350"))
		var bar=clampf(stock.level/5.-i,0.,1.)
		if bar>0.: draw_rect(Rect2(pos,Vector2(maxf(1.,7.*bar),9)),tint)
		elif stock.cells>0 and i*5<stock.goal: draw_line(pos+Vector2(1.,8.),pos+Vector2(6.,1.),GREEN,1.65,true)
	draw_rect(Rect2(9,30,184,17),Color("90978e"),false,1.)
	draw_rect(Rect2(193,35,3,7),Color("90978e"))
	Key.paint(self,Vector2(208,5),"左键",stock.verb,true,stock.cells>0)
	if stock.cells<=0: return
	var x=210.+action_width
	draw_texture_rect(Art.field_texture("battery"),Rect2(x,10,36,36),false)
	draw_string(Ink.INDEX,Vector2(x+36,36),"×1",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Ink.INK)

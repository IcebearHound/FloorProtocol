extends Control
## A resident has one draw per dispenser, even if the bucket is replaced.
## Never swap E and Q when using one of them would waste the player's turn.
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
const Strip=preload("res://scripts/campaign/snoblin_status_strip.gd")
const Art=preload("res://scripts/item_icons.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Key=preload("res://scripts/field_prompt.gd")
const Shell=preload("res://assets/fieldwork/vulcanite.png")
const WATER=Color("91cfdf")
var tap={}
var controls=true

static func offer(c,key: String) -> Dictionary:
	var id=c.game.multiplayer.get_unique_id()
	var view=c.public
	var left=int(Nutrition.source(view,key).remaining)
	var level=float(Nutrition.state(view,id).hydration)
	var gain=roundi(minf(100.,level+Nutrition.FOODS.water.hydration))-roundi(level)
	var state=""
	if Nutrition.drawn(view,id,key): state="你已取过"
	elif left<=0: state="明天换桶" if view.day<5 else "空桶"
	elif c.Household.carrying(view,id): state="先放下货物"
	elif c.nutrition_view.effects.has(id) or float(view.total_time)<float(c.nutrition_cooldowns.get(id,0)): state="双手占用"
	var fill=state.is_empty()
	var drink=fill and level<100.
	var benefit="+%d"%gain if gain>0 else "+<1"
	var hint="饮水机   %d/%d   每人一份"%[left,Nutrition.CAPACITY]
	if drink: hint+="   [ E ] 饮用  水分 "+benefit
	if fill: hint+="   [ Q ] 装瓶"
	else: hint+="   "+state
	return {"left":left,"drink":drink,"fill":fill,"state":state,"benefit":benefit,"hint":hint}

func bind(data: Dictionary,hotkeys=true):
	name="DispenserMeter"
	tap=data; controls=hotkeys
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	accessibility_name=tap.hint
	custom_minimum_size=Vector2(206,62)
	if not tap.fill: custom_minimum_size.x+=132
	elif controls:
		custom_minimum_size.x+=Key.width("Q","装瓶")+51
		if tap.drink: custom_minimum_size.x+=Key.width("E","饮用")+76

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("091116ed"))
	draw_texture_rect_region(Shell,Rect2(0,0,204,62),Rect2(39,20,450,149),Color(.7,.82,.84,.6))
	# Blue inspection window with one notch per real serving.
	draw_rect(Rect2(12,9,30,44),Color("172a32"))
	draw_rect(Rect2(12,9,30,44),Color("98bac1"),false,1.)
	for i in Nutrition.CAPACITY:
		var tint=WATER if i<tap.left else Color("3b4b50")
		draw_rect(Rect2(15,47-i*5,24,4),tint)
	draw_string(Ink.BODY,Vector2(54,27),"饮水机",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK)
	draw_string(Ink.BODY,Vector2(54,49),"每人一份",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Ink.MUTED)
	draw_string(Ink.INDEX,Vector2(135,40),"%d / %d"%[tap.left,Nutrition.CAPACITY],HORIZONTAL_ALIGNMENT_RIGHT,53,23,WATER if tap.left else Ink.WARM)
	if not tap.fill:
		draw_string(Ink.BODY,Vector2(204,38),tap.state,HORIZONTAL_ALIGNMENT_CENTER,132,18,Ink.WARM)
		return
	if not controls: return
	var x=209.
	if tap.drink:
		Key.paint(self,Vector2(x,8),"E","饮用")
		x+=Key.width("E","饮用")
		draw_texture_rect(Strip._status_texture("hydration"),Rect2(x+1,19,24,24),false,WATER)
		draw_string(Ink.INDEX,Vector2(x+26,38),tap.benefit,HORIZONTAL_ALIGNMENT_LEFT,-1,20,WATER)
		x+=76
	Key.paint(self,Vector2(x,8),"Q","装瓶",not tap.drink)
	draw_texture_rect(Art.field_texture("water"),Rect2(x+Key.width("Q","装瓶")-1,10,42,42),false)

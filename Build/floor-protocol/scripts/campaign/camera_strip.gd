extends Control
## Occupied rooms, the shutter, the yard and the street posts. Installation
## means a fitted camera; power and live image are checked in the monitor.
const Ink=preload("res://scripts/registry_skin.gd")
const Key=preload("res://scripts/field_prompt.gd")
const FIT=Color("98dfc8")
const MUTED=Color("a5abb2")
const LIT=Color("ffbf86")
const SLOT=86
var sites=[]
var commands=[]

func configure(rows: Array,actions: Array):
	sites=rows.duplicate(true); commands=actions
	mouse_filter=Control.MOUSE_FILTER_IGNORE; focus_mode=Control.FOCUS_NONE
	var spoken=PackedStringArray()
	for row in sites: spoken.append(row[1]+("已安装" if row[2] else "已标记" if row[3] else "待安装"))
	for action in commands: spoken.append(action[0]+" "+action[1])
	accessibility_name="，".join(spoken)
	custom_minimum_size=Vector2(maxf(474,sites.size()*SLOT+32),165)

func camera(at: Vector2,color: Color):
	draw_polyline(PackedVector2Array([at+Vector2(-14,-8),at+Vector2(9,-8),at+Vector2(14,0),at+Vector2(9,4),at+Vector2(-11,4),at+Vector2(-14,-8)]),color,2.,true)
	draw_line(at+Vector2(5,-7),at+Vector2(9,3),color,2.,true)
	draw_polyline(PackedVector2Array([at+Vector2(0,4),at+Vector2(-4,10),at+Vector2(-13,10)]),color,2.,true)

func _draw():
	var count=sites.filter(func(row): return row[2]).size()
	draw_rect(Rect2(0,0,size.x,111),Color("090e13ee"))
	camera(Vector2(32,22),LIT)
	draw_string(Ink.BODY,Vector2(58,29),"联防监控",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK)
	draw_string(Ink.BODY,Vector2(size.x-161,29),"已安装   %d / %d"%[count,sites.size()],HORIZONTAL_ALIGNMENT_RIGHT,143,17,FIT if count==sites.size() else LIT)
	var start=(size.x-SLOT*(sites.size()-1))*.5
	draw_line(Vector2(start,59),Vector2(size.x-start,59),Color("48505b"),2.)
	for i in sites.size():
		var row=sites[i]; var center=Vector2(start+SLOT*i,59)
		var tint=FIT if row[2] else LIT if row[3] else MUTED
		draw_circle(center,16,Color("0b1014"),true,-1,true)
		if row[2]:
			draw_circle(center,11,tint,true,-1,true)
			draw_polyline(PackedVector2Array([center+Vector2(-5,0),center+Vector2(-1,4),center+Vector2(6,-4)]),Ink.BASE,2.4,true)
		elif row[3]:
			draw_arc(center,11,0,TAU,32,tint,2.,true)
			draw_circle(center,5,tint,true,-1,true)
			for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]: draw_line(center+8*d,center+15*d,tint,2.)
		else:
			draw_arc(center,9,0,TAU,24,tint,1.7,true)
		draw_string(Ink.BODY,center+Vector2(-SLOT*.5,36),row[1],HORIZONTAL_ALIGNMENT_CENTER,SLOT,18,tint)
	var width=0.
	for action in commands: width+=Key.width(action[0],action[1])+7
	var x=(size.x-width+7)*.5
	for i in commands.size():
		var action=commands[i]
		Key.paint(self,Vector2(x,118),action[0],action[1],i==0)
		x+=Key.width(action[0],action[1])+7

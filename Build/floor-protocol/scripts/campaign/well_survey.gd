extends RefCounted
## Pencil notes on the two existing maps. The street route still belongs to
## navigation; the red ring on the lower sheet is a fault, not a waypoint.
const RUST=Color("bd371f")
const BLUE=Color("1b527d")
const AMBER=Color("ffb161")
const SKY=Color("9edcff")

static func ring(sheet: Control,at: Vector2,radii: Vector2,tint: Color,outline: Color):
	var stroke=PackedVector2Array()
	for i in 63:
		var angle=-1.13+i*.112
		var pressure=1.+.022*sin(angle*3.5)+.012*sin(angle*7.)+.0017*(i-28)
		stroke.append(at+(Vector2(cos(angle),sin(angle))*radii*pressure).rotated(-.15))
	sheet.draw_polyline(stroke,outline,5.,true)
	sheet.draw_polyline(stroke,tint,2.7,true)
	sheet.draw_polyline(stroke.slice(6,24),tint,3.4,true)

static func active(chapter) -> bool:
	var f=chapter.public.get("five_day",{})
	return f.get("event","")=="D5-03" or (f.get("event","")=="D5-02" and f.done.has("indicator"))

static func note(f: Dictionary) -> String:
	var s=f.world.get("underground",{})
	if s.get("metro_latched",false): return "闸门修好了。带拓印回屋等通知。"
	if s.get("metro_power",false): return "已经通电。等指针回位，再摇紧红轮。"
	return "通往车站的地铁闸断电了。备用开关在侧院井底。"

static func points(chapter,lower: bool) -> Array:
	if not active(chapter): return []
	var u=chapter.five_day.underground
	if u.c==null or not is_instance_valid(u.gates.get("metro")): return []
	var f=chapter.public.five_day
	var s=f.world.get("underground",{})
	var ready=s.get("metro_latched",false)
	var power=s.get("metro_power",false)
	var well=chapter.map.to_local(chapter.ORIGIN+u.well.CENTER)
	if lower:
		var gate=chapter.map.to_local(u.gates.metro.global_position)
		var text="地铁闸 · 已修好" if ready else "地铁闸 · 待锁紧" if power else "地铁闸 · 断电不通"
		return [
			{"at":Vector2(gate.x,gate.z),"label":text,"color":SKY if ready else AMBER},
			{"at":Vector2(well.x,well.z),"label":"检修台 · 取拓印" if ready and not f.done.has("rubbing") else "检修井底" if ready else "井底 · 备用电源","color":SKY}]
	var eye=chapter.map.to_local(chapter.targets.five_bypass_indicator.global_position)
	var home=chapter.map.to_local(chapter.targets.home_door.global_position)
	var inside="屋内 · 看井口" if f.done.has("cage") else "屋内 · 送工具" if not f.items.get("fixed_alarm",false) else "屋内 · 喇叭和导索"
	return [
		{"at":Vector2(well.x,well.z),"label":"侧院井口 · 返回" if ready else "侧院井口 · 下井接电" if not power else "侧院井口 · 井下作业","color":BLUE if ready else RUST},
		{"at":Vector2(home.x,home.z) if ready else Vector2(eye.x,eye.z),"label":"回屋等广播" if ready else inside,"color":RUST if ready else BLUE}]

static func draw(sheet,font,lower: bool,here: Vector2):
	var rows=points(sheet.chapter,lower)
	var under=Color("0b3149") if lower else sheet.PAPER
	var visible=[]
	for row in rows:
		var point=sheet.screen_point(row.at)
		if not Rect2(0,sheet.HEADER,sheet.size.x,sheet.size.y-sheet.HEADER).has_point(point): continue
		row.center=point
		var r=21. if here.distance_to(point)<20. else 15.
		row.radius=r
		if rows.size()>1 and sheet.screen_point(rows[0].at).distance_to(sheet.screen_point(rows[1].at))<2.*r+6.:
			row.radius=10.
		sheet.occupied_labels.append(Rect2(point-Vector2.ONE*row.radius,Vector2.ONE*2*row.radius))
		visible.append(row)
	# Reserve all the pencil marks and the player before placing either
	# label. No label catches taps, moves a real pin or covers a task flag.
	for row in visible:
		var p: Vector2=row.center
		var r: float=row.radius
		ring(sheet,p,Vector2(r*1.07,r),row.color,under)
		sheet.draw_circle(p,4,under,true,-1,true)
		sheet.draw_circle(p,2.5,row.color,true,-1,true)
		var width=ceilf(font.get_string_size(row.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
		var direction=-1. if p.x<sheet.size.x*.5 else 1.
		var placed=false
		for offset in [-45.,47.,-78.,81.,-111.,114.]:
			for side in [direction,-direction]:
				var left=p.x+side*(r+14.)-(width if side<0 else 0.)
				var x=clampf(left,8.,maxf(8.,sheet.size.x-width-8.))
				var area=Rect2(x-4,p.y+offset-12,width+8,24)
				if not sheet.vacant(area): continue
				sheet.occupied_labels.append(area)
				var elbow=Vector2(clampf(p.x+side*30.,x,x+width),area.end.y)
				var from=p+p.direction_to(elbow)*r
				var line=PackedVector2Array([from,elbow,Vector2(x+width if side>0 else x,elbow.y)])
				sheet.draw_polyline(line,under,4.,true)
				sheet.draw_polyline(line,row.color,1.8,true)
				var baseline=Vector2(x,area.end.y-6).round()
				sheet.draw_string_outline(font,baseline,row.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,6,under)
				sheet.draw_string(font,baseline,row.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,row.color)
				placed=true
				break
			if placed: break
		if not placed: sheet.map_label(font,p,row.label,row.color,r)

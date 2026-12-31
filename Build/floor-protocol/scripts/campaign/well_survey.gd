extends RefCounted
## Pencil notes on the two existing maps. The street route still belongs to
## navigation; the amber ring on the lower sheet is a fault, not a waypoint.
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

# These are the numbers on the actual three tabs. A used tab is not
# another objective, even if a different teammate tested it.
static func lock_hint(tested: Array) -> String:
	if tested.is_empty(): return "对准三处锁扣，逐个按 E 试扣"
	if tested.size()==1:
		if 2 in tested: return "还剩马桶旁的 01 和 02 号锁扣"
		return "再试 %s 和 03 号锁扣"%("02" if 0 in tested else "01")
	if tested.size()==2:
		if 2 not in tested: return "只剩靠墙的 03 号锁座"
		return "只剩马桶旁的 %s 号锁扣"%("02" if 0 in tested else "01")
	return "对准盖板按 E 确认锁扣"

static func note(chapter) -> String:
	var f=chapter.public.five_day
	if f.event=="D5-02":
		if not f.done.has("route"): return "先到一楼卫生间，对照图纸确认活板门。"
		return lock_hint(f.world.underground.locks)+"。"
	if f.done.has("rubbing"): return "从原来的梯子回卫生间，等同伴上来再扣门。"
	if f.done.has("crank"): return "闸门已锁。拓下手轮下面的路段编号。"
	if f.done.has("breaker"): return "转动红色手轮，把闸门落到底。"
	return "从卫生间下梯，岔口往北走。断路器就在闸门右侧。"

static func pin(chapter,position: Vector3,label: String,tint: Color,keys: Array) -> Dictionary:
	var at=chapter.map.to_local(position)
	return {"at":Vector2(at.x,at.z),"label":label,"color":tint,"anchors":keys}

static func device(chapter,key: String,label: String,tint: Color=SKY) -> Dictionary:
	return pin(chapter,chapter.targets[key].global_position,label,tint,[key])

static func points(chapter,lower: bool) -> Array:
	if not active(chapter): return []
	var u=chapter.five_day.underground
	if u.c==null or not is_instance_valid(u.gates.get("metro")): return []
	var f=chapter.public.five_day
	var back=f.done.has("rubbing")
	if lower:
		var station="gate_rubbing" if f.done.has("crank") else "gate_crank" if f.done.has("breaker") else "gate_breaker"
		var label="闸门已锁" if back else "拓下段号" if f.done.has("crank") else "手轮落锁" if f.done.has("breaker") else "闸门断路器"
		return [device(chapter,u.repair.BINDINGS[station],label,SKY if back else AMBER),
			device(chapter,u.repair.ASCENT,"原路上梯" if back else "卫生间竖梯")]
	return [device(chapter,"five_hatch","卫生间 · 扣好活板门" if back else "卫生间 · 活板门",BLUE)]

static func draw(sheet,font,lower: bool,here: Vector2) -> Array:
	var rows=points(sheet.chapter,lower)
	var marked=[]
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
		marked.append_array(row.anchors)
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
	return marked

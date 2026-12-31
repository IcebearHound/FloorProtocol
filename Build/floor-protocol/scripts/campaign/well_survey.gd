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

static func supporting(chapter) -> bool:
	var owner=int(chapter.public.five_day.world.get("well_lift",{}).get("owner",0))
	return owner not in [0,chapter.game.local_player.peer_id]

static func note(chapter) -> String:
	var f=chapter.public.five_day
	var s=f.world.get("underground",{})
	if supporting(chapter):
		if s.get("metro_latched",false): return "铁门修好了。盯住井口，接应带拓印的队友。"
		if s.get("metro_power",false): return "电通了。去卫生间看井口，有人靠近就提醒队友。"
		return "队友在侧院井底接电。通电后指示窗才能看井口。"
	if s.get("metro_latched",false):
		if not f.done.has("rubbing"): return "铁门修好了。拿走红轮旁的段号拓印。"
		return "带拓印回屋等广播，撤离时用段号认路。"
	if s.get("metro_power",false):
		if f.done.has("mark"): return "转红轮锁紧铁门，撤离时才能从屋里开。"
		return "电通了。等小窗显示「到位」，再转红轮。"
	return "通往车站的铁门断电了。备用电源在侧院井底。"

static func pin(chapter,position: Vector3,label: String,tint: Color,keys: Array) -> Dictionary:
	var at=chapter.map.to_local(position)
	return {"at":Vector2(at.x,at.z),"label":label,"color":tint,"anchors":keys}

static func device(chapter,key: String,label: String,tint: Color=SKY) -> Dictionary:
	return pin(chapter,chapter.targets[key].global_position,label,tint,[key])

# The lift lands three metres away from the bench. Circle the working part
# on the lower sheet, not the projection of the street entrance above it.
static func workpoint(chapter,u,f: Dictionary,ready: bool,power: bool) -> Dictionary:
	var station=u.repair.BINDINGS
	if ready:
		if not f.done.has("rubbing"): return device(chapter,station.well_rubbing,"红轮旁 · 取拓印")
		var up=f.world.get("well_repair",{}).get("surfaced",false)
		if up or u.watch.checked or f.world.get("well_lift",{}).get("riding",false):
			return pin(chapter,chapter.ORIGIN+u.well.CENTER,"检修井底" if up else "梯笼 · 回地面",SKY,[u.lift.DOOR,u.lift.CONTROL])
		return device(chapter,u.watch.TARGET,"台下监视器 · 看井口")
	if power:
		if f.done.has("mark"): return device(chapter,station.well_crank,"检修台 · 转红轮")
		return device(chapter,station.well_mark,"黄把手旁 · 看小窗")
	if f.done.has("cage") and not f.done.has("plate"): return device(chapter,station.well_plate,"检修台 · 看铭牌")
	return device(chapter,station.well_module,"检修台 · 备用电源")

static func points(chapter,lower: bool) -> Array:
	if not active(chapter): return []
	var u=chapter.five_day.underground
	if u.c==null or not is_instance_valid(u.gates.get("metro")): return []
	var f=chapter.public.five_day
	var s=f.world.get("underground",{})
	var ready=s.get("metro_latched",false)
	var power=s.get("metro_power",false)
	if lower:
		var text="车站铁门 · 已修好" if ready else "车站铁门 · 待锁紧" if power else "车站铁门 · 断电不通"
		return [pin(chapter,u.gates.metro.global_position,text,SKY if ready else AMBER,[]),workpoint(chapter,u,f,ready,power)]
	var returning=ready and f.done.has("rubbing")
	var title="侧院井口 · 下井接电"
	if returning: title="侧院井口 · 返回"
	elif f.done.has("cage"): title="侧院井口 · 井下作业"
	var well=pin(chapter,chapter.ORIGIN+u.well.CENTER,title,BLUE if returning else RUST,[u.lift.CALL,u.lift.DOOR,u.lift.CONTROL])
	if returning and not supporting(chapter): return [well,device(chapter,"home_door","带拓印回屋",RUST)]
	var inside="卫生间 · 送工具"
	if f.event=="D5-02": inside="卫生间 · 指示窗"
	elif power: inside="卫生间 · 看井口"
	elif f.done.has("cage"): inside="指示窗 · 通电后看井口"
	elif f.world.get("well_tools",{}).get("mode","") in ["outbound","at_well","taken"]: inside="卫生间 · 工具已送出"
	return [well,device(chapter,"five_bypass_indicator",inside,BLUE)]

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

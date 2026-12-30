extends "res://scripts/campaign/guest_stage.gd"
## One place too many on the till roll. The cups, held slices, cancellation,
## stamina and seven-second dinner remain owned by the real table.
const Booth=preload("res://scripts/campaign/booth_toast.gd")
const Trays=Booth.TRAYS
const RIFT=preload("res://shaders/table_fissure.gdshader")
const STAIN=preload("res://assets/fieldwork/last_supper_open.png")
var rift: MeshInstance3D
var skin: ShaderMaterial
var sight=-1
var ticket
var count_label
var cue=0
var played=false
var rows=0

static func active(f) -> bool:
	var s=f.world.get("pizza",{})
	return not s.get("packed",false) and (s.get("active",false) or s.get("eaten",false))

func tick(w,_dt: float):
	var f=w.c.model.data.five_day
	var s=f.world.pizza
	if shared.is_empty():
		shared={"places":[],"count":clampi(int(s.get("covers",w.c.game.players.size())),1,8),"bill":-1.,"answer":false}
	if s.active:
		if s.seats.size()!=shared.count or shared.places.is_empty():
			shared.count=s.seats.size()
			s["covers"]=shared.count
			shared.places=[]
			for i in Trays.size():
				if Booth.occupied(s,Trays[i]) or Booth.occupied(s,Trays[i]+2):
					shared.places.append(i)
		if not shared.answer:
			for seat in s.seats.values():
				if Booth.age(s,int(seat))>1.06:
					shared.answer=true
					break
	elif s.eaten and shared.bill<0.:
		shared.bill=f.event_seconds
		if shared.places.is_empty(): shared.places=[0]
		if shared.answer:
			var head="驿站那联单子，原来还有下半张。" if w.c.model.has_fact("five_box_guest") else "结账单自己从桌上长了出来。"
			var n=int(shared.count)
			remember(w,"hungry_table","最后一炉 · 加座",head+"我们有 %d 个人，收据上写了 %d 位。最底下印着「随行壹人，不另收费」。"%[n,n+1])

# An optical guest, not one pair of dentures per table. Each seated
# witness sees the same single split in front of them. The head count,
# missing portion, timing and receipt are common to the entire party.
static func witness(s: Dictionary,id: int,tables: Array) -> int:
	var seat=int(s.get("seats",{}).get(str(id),-1))
	if seat>=0 and Booth.tray(seat) in tables: return Booth.tray(seat)
	return int(tables[0])

static func opening(t: float) -> float:
	# A hairline after the first bite, a long hold, then it flinches
	# before anyone takes the last bite. No oscillating chewing loop.
	var slit=.18*smoothstep(1.47,2.18,t)
	var breath=.65*smoothstep(2.33,3.36,t)-.18*smoothstep(3.68,3.86,t)
	var tear=.35*smoothstep(4.11,4.37,t)
	return (slit+breath+tear)*(1.-smoothstep(5.68,5.91,t))

func mount(_w):
	rift=MeshInstance3D.new()
	rift.name="BehindTheCrust"
	rift.set_meta("optical_only",true)
	var surface=PlaneMesh.new()
	surface.size=Vector2(.326,.216)
	surface.subdivide_width=31; surface.subdivide_depth=23
	rift.mesh=surface
	skin=ShaderMaterial.new(); skin.shader=RIFT
	skin.set_shader_parameter("fissure",STAIN)
	rift.material_override=skin
	rift.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rift.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(rift)
	rift.hide()
	ticket=branch(self,Vector3.ZERO)
	var b=Meshwork.new()
	var sepia=Color("702720")
	b.box(Vector3(0,.097,0),Vector3(.148,.194,.002),Color("f6e3b7"))
	for y in [.066,.099,.147,.181]:
		b.box(Vector3(0,y,.0011),Vector3(.131,.001,.0005),sepia)
	for i in 30: b.box(Vector3(i*.0043-.062,.033,.0012),Vector3(.001+.002*abs(sin(i*39.)),.022,.0005),sepia)
	prop(b,ticket,"Roll")
	var kit=Fit.new()
	kit.print_on(ticket,Vector3(0,.164,.0015),"槐荫  ·  外带",.017,sepia)
	count_label=kit.print_on(ticket,Vector3(0,.123,.0016),"",.029,b.INK)
	kit.print_on(ticket,Vector3(0,.082,.0016),"随行壹人  0.00",.017,sepia)
	kit.free()
	ticket.hide()

func sample(w,state: Dictionary,_dt: float):
	var s=w.c.public.five_day.world.pizza
	var diner=w.pizza
	if diner.food.is_empty():
		hide()
		return
	var t=float(s.elapsed)
	var table=state.places
	if table.is_empty(): return
	var printed=s.eaten and state.bill>=0.
	rift.visible=not printed and s.active and opening(t)>.001
	if not printed:
		var player=w.c.game.local_player
		var id=player.peer_id if is_instance_valid(player) else -1
		sight=witness(s,id,table)
		var tray=diner.food[sight]
		if rift.visible:
			rift.global_position=tray.global_position+Vector3.UP*.0175
			rift.rotation.y=PI if (int(s.seats.get(str(id),0))&2)==0 else 0.
			skin.set_shader_parameter("gape",opening(t))
			skin.set_shader_parameter("pull",smoothstep(4.86,5.73,t))
		if cue==0 and t>=5.62:
			cue=1
			if t<5.99: w.c.game.sound.spatial("other_crust",tray.global_position,-18)
		return
	var age=time-state.bill
	var root=diner.food[table[0]]
	ticket.visible=age>.19
	if not ticket.visible: return
	if rows!=state.count:
		rows=state.count
		count_label.text="共  %d  位"%(rows+1)
	if not played:
		if age<1.: w.c.game.sound.spatial("other_bill",root.global_position,-18)
		played=true
	ticket.global_position=root.global_position-Vector3.UP*.014
	var to_player=w.c.game.local_player.camera.global_position-root.global_position
	ticket.rotation=Vector3(-.37,atan2(to_player.x,to_player.z),.024)
	ticket.scale=Vector3(1.93,2.04*maxf(.005,smoothstep(.19,.96,age)),1.)

extends Node3D
## A terminal is a child of its interaction area. The back plane, gasket,
## screen, type and sensor all rotate and move with that single anchor.
const Case=preload("res://scripts/campaign/terminal_enclosure.gd")
const Glass=preload("res://shaders/terminal_glass.gdshader")
const Marks=preload("res://assets/fieldwork/terminal_marks.svg")
const FontFace=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Pad=preload("res://scripts/pad_caps.gd")
const Hunt=preload("res://scripts/exposure_hunt.gd")
const Care=preload("res://scripts/campaign/facility_care.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const PAPER=Color("edf7ff")
const MUTED=Color("afc4d7")
const ICE=Color("63dafa")
const MINT=Color("68eac1")
const AMBER=Color("ffbb64")
const ALERT=Color("ff806e")
# Title, engraved channel, atlas cell.
const TYPES={
	"rescue":["身份复核","07 / ID",0], "charge":["终端充电","07 / DC",1],
	"coffee":["热咖啡","07 / A",2], "radio":["区内广播","07 / PA",3],
	"valve":["冷却回路","07 / CL",4], "facility_dense":["封存目录","07 / IX",5],
	"relay_office":["西区通信","07 / TX",6], "relay_ward":["隔离区负压","07 / DP",7],
	"exit":["电梯核验","07 / EL",8], "medical_station":["急救站","",9],
	"relay_pump":["泵房旁路","",10], "facility_hub":["监控基准","07 / CCTV",11]
}
var key: String
var cabinet: Node3D
var face: ShaderMaterial
var status: Label3D
var detail: Label3D
var action: Label3D
var compact=false
var accent=Color.TRANSPARENT
var progress=-1.
var engaged=false
var read_at=-10.
var released_at=-10.
var releases=-1

static func install(targets: Dictionary,game=null) -> Dictionary:
	var units={}
	var frames={}
	# The main survey and the editable FacilityTasks scene bind separately.
	for id in TYPES:
		if not targets.has(id): continue
		var area: Area3D=targets[id].area
		var unit=new()
		unit.name="Terminal"
		unit.key=id
		unit.position.z=-area.get_child(0).shape.size.z*.5
		area.add_child(unit)
		unit.build(frames,game)
		units[id]=unit
	return units

func build(frames: Dictionary,game):
	compact=key in ["relay_pump",Care.KEY]
	var reader=key in ["rescue","exit"]
	var variant=key if compact else "reader" if reader else "service"
	if not frames.has(variant):
		var chassis=Case.new()
		if compact: chassis.strip(key)
		else: chassis.frame(reader)
		frames[variant]=chassis.bake()
	var rim=MeshInstance3D.new()
	rim.mesh=frames[variant]
	rim.name="Recess"
	rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)
	if key==Care.KEY:
		cabinet=preload("res://scripts/campaign/first_aid_cabinet.gd").new()
		add_child(cabinet)
		cabinet.build(game)
	var spec=TYPES[key]
	var screen=MeshInstance3D.new()
	screen.name="Glass"
	screen.position=Case.center(key)
	screen.mesh=QuadMesh.new()
	screen.mesh.size=Case.STRIP if compact else Case.FULL
	face=ShaderMaterial.new()
	face.shader=Glass
	face.set_shader_parameter("marks",Marks)
	face.set_shader_parameter("tile",Vector2(spec[2]%6,floori(spec[2]/6.)))
	face.set_shader_parameter("compact",compact)
	screen.material_override=face
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	if compact:
		line(screen,.15,.31,.048,HORIZONTAL_ALIGNMENT_LEFT,spec[0],PAPER)
		detail=line(screen,.15,.627,.036,HORIZONTAL_ALIGNMENT_LEFT)
		status=line(screen,.521,.455,.052,HORIZONTAL_ALIGNMENT_CENTER)
		action=line(screen,.96,.455,.04,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		line(screen,.112,.10,.06,HORIZONTAL_ALIGNMENT_LEFT,spec[0],PAPER)
		line(screen,.943,.103,.039,HORIZONTAL_ALIGNMENT_RIGHT,spec[1])
		status=line(screen,.417,.344,.079,HORIZONTAL_ALIGNMENT_LEFT)
		detail=line(screen,.42,.519,.044,HORIZONTAL_ALIGNMENT_LEFT)
		action=line(screen,.5,.824,.055,HORIZONTAL_ALIGNMENT_CENTER)
	present("待机","07 号设施","等待接入",ICE)

func line(screen: MeshInstance3D,u: float,v: float,height: float,align: int,words:="",tint:=MUTED) -> Label3D:
	var label=Label3D.new()
	label.font=FontFace
	label.font_size=64
	label.pixel_size=height/64.
	label.horizontal_alignment=align
	label.outline_size=0
	label.double_sided=false
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end=16.
	label.position=Vector3((u-.5)*screen.mesh.size.x,(.5-v)*screen.mesh.size.y,.0015)
	label.modulate=tint
	label.text=words
	screen.add_child(label)
	return label

func present(main: String,sub: String,hint: String,tint: Color,value:=0.,busy:=false):
	if status.text!=main: status.text=main
	if detail.text!=sub: detail.text=sub
	if action.text!=hint: action.text=hint
	if tint!=accent:
		accent=tint
		status.modulate=tint
		action.modulate=PAPER
		face.set_shader_parameter("signal_color",tint)
	var amount=clampf(value,0.,1.)
	if amount!=progress:
		progress=amount
		face.set_shader_parameter("fill",amount)
	if busy!=engaged:
		engaged=busy
		face.set_shader_parameter("engaging",busy)

# This tap only reads the local employee's record. The host's hold path
# is the only place that can release a colleague or alter exposure.
func can_inquire(g) -> bool:
	var p=g.local_player
	return g.expedition.detained()==0 and not p.inventory.busy(p) and g._near(p,key)

func inquire(g):
	if not can_inquire(g): return
	read_at=g.state.elapsed
	released_at=-10.
	g.sound.ui("open")
	sync(g)

func showing_receipt(now: float) -> bool:
	return (now>=read_at and now-read_at<5.) or (now>=released_at and now-released_at<2.5)

func hold_fraction(g,member) -> float:
	# Compare fractions, not seconds: two roles can move the same actuator
	# at different rates. Use the actual completion timers on the host.
	match key:
		"rescue": return member.hold_progress/g.expedition.rescue_time(member)
		"valve",Care.KEY:
			var campaign_care=key==Care.KEY and g.guidance.campaign_facility()
			return member.hold_progress/(Care.DRAW if campaign_care else g.expedition.service_time(member,key))
		"exit": return member.hold_progress/g.director.filing_time()
		"facility_dense","facility_hub": return member.hold_progress/g.facilities.JOBS[key].duration
	return member.hold_progress/g.world.wing.throw_duration(key)

func sync(g):
	var s=g.state
	var p=g.local_player
	var operator=p
	var stroke=0.
	# Shared mechanisms follow the furthest real pull, including a peer's.
	# A personal battery reading or identity query stays local.
	if key not in ["charge","coffee","radio"]:
		for member in g.players.values():
			if member.captured or member.hold_key!=key or member.hold_progress<=0.: continue
			var amount=hold_fraction(g,member)
			if amount>stroke:
				operator=member
				stroke=amount
	var button=Pad.label("E")
	var hold="按住 "+button+"  "
	match key:
		"rescue": identity(g,stroke,button)
		"charge":
			var full=p.battery>=100.
			var charging=p.hold_key==key and not full
			present("%d%%"%floori(p.battery),"已充满" if full else "正在充电" if charging else "随身终端",
				"充电完成" if full else "松开停止充电" if charging else hold+"充电",MINT if full or charging else ICE,p.battery/100.,charging)
		"coffee","radio": lounge(g,button)
		"facility_dense","facility_hub": service(g,stroke,hold)
		"valve":
			if s.overheat:
				present("过热","终端耗电加倍",hold+"排障",ALERT,stroke,stroke>0.)
			else: present("正常","冷却循环","无需排障",MINT,1.)
		Care.KEY:
			var stock="配给  %d / 2"%s.medical_uses
			var story=g.guidance.campaign_facility()
			if s.medical_uses<=0: present("已用完",stock,"使用随身急救包",AMBER)
			elif stroke>0.: present("取用中",stock,hold+"取用",ICE,stroke,true)
			elif p.station_latched and p.hold_key==key: present("已取用",stock,"请松开 "+button,MINT)
			elif (not Care.needed(p) if story else p.exposure<10.): present("待命",stock,"无需取用",MINT,s.medical_uses*.5)
			else: present("可取用",stock,hold+"取用",ICE)
		"exit": lift(g,operator,stroke,hold)
		_: relay(g,stroke,hold)

func identity(g,amount: float,button: String):
	var s=g.state
	var count=g.expedition.detained()
	var log_line="本班解封  %02d"%s.rescues
	if s.elapsed<released_at or s.rescues<releases: released_at=-10.
	if releases>=0 and s.rescues>releases: released_at=s.elapsed
	releases=s.rescues
	if count>0:
		read_at=-10.
		present("解封中" if amount>0. else "待复核","收容中  %02d 人"%count,"按住 "+button+"  解封",AMBER,amount,amount>0.)
	elif s.elapsed>=released_at and s.elapsed-released_at<2.5:
		present("已解封",log_line,"收容室已清空",MINT,1.)
	elif s.elapsed>=read_at and s.elapsed-read_at<5. and g._near(g.local_player,key):
		var t=(s.elapsed-read_at)/.65
		if t<1.: present("核验中","读取个人工牌","请稍候",ICE,t,true)
		else:
			var p=g.local_player
			var exposure=p.exposure
			var employee=p.name_tag.replace("\n"," ").replace("\r"," ").replace("\t"," ").strip_edges()
			var badge=g.ROLES[p.role]
			if not employee.is_empty():
				var room=9-badge.length()
				badge+="  ·  "+(employee if employee.length()<=room else employee.left(room-1)+"…")
			var pursuit=Hunt.seconds(s,p.peer_id)
			var tone=ALERT if pursuit>0 or exposure>=65 else AMBER if exposure>=20 else MINT
			present("%d%%"%floori(exposure),"追击剩余 %d 秒"%pursuit if pursuit>0 else "个人暴露度",badge,tone,exposure/100.)
	else:
		read_at=-10.
		present("收容 0 人",log_line,button+"  查验本人身份",ICE)

func lounge(g,button: String):
	var s=g.state
	var coffee=key=="coffee"
	var left=(s.coffee_next if coffee else s.radio_next)-s.elapsed
	var cycle=g.expedition.COFFEE_RESET if coffee else g.expedition.RADIO_RESET
	var broadcasting=not coffee and s.noise_pos.is_equal_approx(Levels.seated(g.world.targets[key].position))
	if broadcasting and s.noise_at>s.elapsed:
		present("待开播","%d 秒后开播"%ceili(s.noise_at-s.elapsed),"离开广播区",AMBER,1.-(s.noise_at-s.elapsed)/g.expedition.SOUND_DELAY,true)
	elif broadcasting and s.noise_active and s.noise_until>s.elapsed:
		present("广播中","剩余 %d 秒"%ceili(s.noise_until-s.elapsed),"请远离声源",AMBER,(s.noise_until-s.elapsed)/g.expedition.SOUND_SPAN,true)
	elif coffee and left>cycle-2.:
		present("已出杯","供应完成","设备复位中",MINT,1.)
	elif left>0.:
		present("复位中","剩余 %d 秒"%ceili(left),"请稍候",AMBER,1.-left/cycle)
	elif not coffee and s.noise_at>0: present("忙线","声源已排队","请稍候",AMBER)
	elif coffee: present("就绪","恢复体力",button+"  取咖啡",MINT)
	else: present("就绪","延迟 %d 秒开播"%g.expedition.SOUND_DELAY,button+"  启动广播",ICE)

func service(g,stroke: float,hold: String):
	var dense=key=="facility_dense"
	var s=g.state
	if s.facility_done.get(key,false):
		if dense: present("已核对","交接延长 %d 秒"%g.facilities.EXTRA_TIME,"目录已归档",MINT,1.)
		else:
			var left=ceili(s.clean_until-s.elapsed)
			present("已校准","监控线路","净化剩余 %d 秒"%left if left>0 else "净化已结束",MINT,1.)
	elif not s.power_done: present("断电","备用供电","先恢复主配电",AMBER)
	elif dense: present("核对中" if stroke>0. else "就绪","封存记录",hold+"核对目录",ICE,stroke,stroke>0.)
	else: present("校准中" if stroke>0. else "就绪","监控干扰校正",hold+"校准监控",ICE,stroke,stroke>0.)

func relay(g,stroke: float,hold: String):
	var pump=key=="relay_pump"
	if g.state.wing_relays.get(key,false): present("已接通","回路正常","运行中",MINT,1.)
	elif not g.state.power_done: present("断电","备用供电","先恢复主配电",AMBER)
	elif not g.facilities.ready_for(key):
		var task="关闭进水阀" if not g.state.facility_done.get("facility_inlet",false) else "开启泄压阀"
		if not pump: task="提取通信授权" if key=="relay_office" else "校准冷链探头"
		present("联锁","等待检修",task,AMBER)
	else:
		present("就绪","联锁解除",hold+("合闸" if pump else "重启"),ICE,stroke,stroke>0.)

func lift(g,p,stroke: float,hold: String):
	var s=g.state
	var step=g.director.lift_step(p)
	match step:
		"off": present("断电","电梯停用","先恢复主配电",AMBER)
		"orders": present("未放行","交接未完成","查阅值班簿",AMBER)
		"lost","escort","equip": present("待交档","核验档案箱","找回档案箱" if step=="lost" else "等待持档人" if step=="escort" else "取出档案箱",AMBER)
		"wait": present("已呼叫","%d 秒后抵达"%ceili(s.elevator_ready_at-s.elapsed),"等待电梯",ICE,1.-(s.elevator_ready_at-s.elapsed)/18.)
		"gather": present("已到站","等待全员","请在电梯集合",MINT,1.)
		_: present("已到站" if step=="depart" else "就绪","全员到齐" if step=="depart" else "交接放行",
				hold+("核验" if step=="depart" else "交档呼梯" if step=="file" else "呼梯"),MINT,stroke,stroke>0.)

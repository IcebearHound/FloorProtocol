extends RefCounted
## The case travels on two records. One witness per department is
## enough. The fourth ticket proves a time, not a repair. Retain the
## normal relay effects; a legacy shift never gains a new seal condition.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const October=preload("res://scripts/campaign/october88_case.gd")
const Admission=preload("res://scripts/campaign/replacement.gd")
const PALM="stub_palm"
const SHORT=["抽回底联","代为签收","剪断交班线"]
const COSTS=["两联同消，你的名字也会被抹掉","另一个你留下，替你值夜班","剪掉岗号。两个人的名字都留下"]
const CONFIRM=1.48
const COMPARE=.86
const SETTLE=.65
const SWITCH="night_call"
const TRACE="23:17，07-乙 从 −18.90 米打来。转接单在 01 窗。"
const FOURTH="return_stub"
const RECEIPT="04 窗存根：23:17 赵建新签收。23:29，他才到。"
const SECOND=["facility_office","facility_cold"]
const THIRD=["facility_dense","facility_outlet"]
const KEYS=["stub_withdraw","stub_sign","stub_retire"]
const CAPTIONS=["抽回底联 · 注销重号","替对方签收 · 留下两份登记","剪断交班线 · 注销 07 临时岗"]
const CHOICES=["withdraw","sign","retire"]
const STAMPS=["已注销重号","已代为签收","临时岗已撤 · 人名保留"]
const REACH=2.18
const HOLD=.94
const END=Vector3(-27.,-8.4,-19.)
const VERNIER=Vector3(-29.038,-6.599,-18.807)
const DEAD_END=Rect2(-29.62,-19.,4.98,3.)
const RECEIVING=Rect2(-12.,-7.,6.,6.)

static func active(s: Dictionary) -> bool:
	return s.has("double_entry") and s.has("section_file")

static func witness(s: Dictionary,keys: Array) -> bool:
	if keys==THIRD and s.get("imprints",{}).get("ring",{}).has("closed"): return true
	if keys==SECOND and s.get("imprints",{}).get("refund",{}).has("claimed"): return true
	var done=s.get("facility_done",{})
	for key in keys:
		if done.get(key,false): return true
	return false

static func signed(s: Dictionary) -> bool:
	return not active(s) or (witness(s,SECOND) and witness(s,THIRD))

static func unaccounted(s: Dictionary) -> String:
	if not active(s): return ""
	if not witness(s,SECOND): return "到场 · B1 内线、04 窗或 B2 冷柜"
	if not witness(s,THIRD): return "标高 · B1 密集库、B3 泵房或交换室"
	return ""

static func solved(s: Dictionary) -> bool:
	return witness(s,SECOND) and witness(s,THIRD) and s.get("imprints",{}).get("notices",{}).has_all(October.TAGS)

# A saved lamp is presentation, never proof. Refresh the contacts from
# the host's handover record on approach and on every held stroke.
static func contacts(game):
	var evidence=game.campaign.public.get("evidence",{})
	var file=game.state.section_file
	file["brake"]=evidence.has("line_brake")
	file["receipt"]=evidence.has("line_receipt")
	file["meal"]=evidence.has("morning_bowl") or evidence.has("morning_stub")
	file["gate"]=evidence.has("morning_log")

static func lock_reason(s: Dictionary) -> String:
	var file=s.get("section_file",{})
	if file.has("choice"): return "本班已结"
	if s.get("elevator_called",false): return "撤离电梯已召回"
	if not witness(s,SECOND): return "缺到场记录"
	if not witness(s,THIRD): return "缺标高记录"
	var known=s.get("imprints",{}).get("notices",{})
	for i in October.TAGS.size():
		if not known.has(October.TAGS[i]):
			return ["对墙点名，听完第九声","对墙叠卡，再试一次注销","对墙回拨六盏灯"][i]
	if not file.get("brake",false): return "下层制动杆无人接应"
	if not file.get("receipt",false): return "接待台缺夏禾的交班联"
	if not file.get("meal",false): return "缺第十三份早餐的凭据"
	if not file.get("gate",false): return "缺医务门禁原件"
	return ""

static func evidence(game,key: String) -> bool:
	var s=game.state
	if not s.has("section_file"): return false
	var file=s.section_file
	var line=""
	match key:
		SWITCH: line=TRACE
		FOURTH: line=RECEIPT
		"facility_office": line="赵建新的内线录音：「我在中间平台。别放行，我还没到登记处。」"
		"facility_cold": line="S-07 同时测出两个体温。两处隔了十二级台阶。"
		"facility_outlet": line="压力表归零了。最下端的回水口还在响，标高 −18.90 米。"
		"facility_dense": line="第四张交接单寄往西干管 07-乙，−18.90 米。"
		_: return false
	var kind="voice" if key in SECOND or key==FOURTH else "depth"
	if not file.has(kind): file[kind]=key
	game.log_event("交接记录",line)
	game.broadcast(line+("  ·  交接延长 60 秒" if key=="facility_dense" else "  ·  旁路可合闸" if key=="facility_outlet" else ""),5.6)
	if witness(s,SECOND) and witness(s,THIRD) and not file.has("matched"):
		file["matched"]=s.elapsed
		game.log_event("值班附记","图纸只到 −14.70 米。西干管检修终点，先看封板，再转身等第二声。")
	return true

static func looking(p) -> bool:
	var eye=p.position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var yaw=p.yaw if p.local else p.target_yaw
	var dir=Vector3(-sin(yaw)*cos(p.pitch),sin(p.pitch),-cos(yaw)*cos(p.pitch))
	return dir.dot(eye.direction_to(END+Vector3.UP*1.55))>.68 or dir.dot(eye.direction_to(VERNIER))>.8

static func tick(game):
	if not game.authority: return
	var s=game.state
	if not s.has("section_file"): return
	var file=s.section_file
	check_offer(game)
	if s.get("elevator_called",false): return
	if active(s) and signed(s) and not file.has("matched"):
		file["matched"]=s.elapsed
		game.log_event("交接单背面","07-乙，西干管。图纸在这里少画了一层。")
	if file.has("matched") and not file.has("opened") and not file.has("note") and s.elapsed-file.matched>5.8:
		file["note"]=true
		game.broadcast("「下面还有人没上来。从 B3 双梯前室沿电缆廊往西。看着 07-乙 封板，听到一声再转身。」",6.4)
		game.broadcast_sound("desk_knock",END+Vector3.UP*1.3)
	if not witness(s,SECOND) or not witness(s,THIRD): return
	if file.has("opened"):
		if not file.has("choice"): contacts(game)
		for p in game.players.values():
			if not Cues.awake(s,p): continue
			if not L.unlisted(p.position): continue
			# No timed chase in the unrecorded corridor. The ordinary clock
			# still runs. A single allowance covers the first optional detour.
			p.safe_until=maxf(p.safe_until,s.elapsed+2.25)
			if not file.has("entered") and p.position.y<=-12.12 and L.LOWER.has_point(Vector2(p.position.x,p.position.z)):
				file["entered"]=s.elapsed
				s.remaining+=64.
				game.log_event("未列入图纸的楼层","B4 留置底联  /  −18.90 米  /  交接钟复位 64 秒")
				game.broadcast("交接钟复位，退了 64 秒。楼梯还在。",3.8)
			if not file.has("at_desk") and at_counter(p.position) and file.has("entered"):
				file["at_desk"]=s.elapsed
				var who=October.resident(s)
				game.log_event("七楼 · 三天前","上班栏写着"+who+"。上一位值班员的离岗栏还是空的。")
				var cue="剪口朝着岗号。" if solved(s) else "身后三台机器，还能按。"
				game.broadcast("「你总算来了。等你换班，等了三天。」　"+cue,5.2)
		return
	var target
	var present=[]
	var readers=file.get("readers",[])
	for p in game.players.values():
		if not Cues.awake(s,p) or p.dev_noclip or p.dev_flying or p.focus_blocked: continue
		if absf(p.position.y-END.y)>.51 or not DEAD_END.has_point(Vector2(p.position.x,p.position.z)): continue
		present.append(p.peer_id)
		if looking(p):
			if not file.has("knock") and Cues.calm(s,p):
				file["knock"]=s.elapsed
				Cues.enter(s,p,"end_stop",5.53)
			if file.has("knock") and p.peer_id not in readers:
				readers.append(p.peer_id)
				game.notify_player(p.peer_id,"咚。　牌上多了一行字：请背对封板。",3.7)
		elif p.peer_id in readers and cos(p.yaw if p.local else p.target_yaw)<-.53:
			if Cues.calm(s,p): target=p
	# Each witness owns their turn. A bystander facing away never opens
	# the wall, and another player watching the door can see it move.
	if not file.has("knock"): return
	var waiting=readers.filter(func(id): return id in present)
	if waiting.is_empty():
		file.erase("knock")
		file.erase("readers")
		return
	file["readers"]=waiting
	if not target or s.elapsed<file.knock+.84: return
	file.erase("readers")
	file["opened"]=s.elapsed
	Cues.enter(s,target,"return_knock",4.79)
	game.log_event("西干管 07-乙","第二声从墙的这一面传来。检修终点后面还有两跑楼梯。")

# Phone archive; never publish the name of the hidden floor before entry.
static func transcript(s: Dictionary,day: int,peer: int=1) -> Dictionary:
	var out={}
	var file=s.get("section_file",{})
	var marks=s.get("imprints",{})
	preload("res://scripts/campaign/safe07_notices.gd").append(out,marks,day)
	October.append(out,s,day)
	if marks.get("notices",{}).has("asbuilt"):
		out["measure:asbuilt"]={"source":"竣工剖面图 · 原图","text":"图上只有三层，最底下是机房。\n机房标高：−14.70 米。\nHY-07　1988 年 10 月","day":day,"cutting":"asbuilt"}
	if marks.has("overprint") and s.elapsed-marks.overprint>=2.89:
		var impression="玻璃没动。图上的机房往上挪了一格。\n底下多出五扇窗。第一扇里坐着个人。"
		if s.elapsed-marks.overprint>=5.04:
			match file.get("choice"):
				"withdraw": impression+="\n图纸已经变回去，留底上还有那个人。"
				"sign": impression+="\n最下面那盏红灯，一直没灭。"
				"retire": impression+="\n最下面一排窗收了回去，灯也没再亮。"
		out["measure:asbuilt_recall"]={"source":"竣工剖面图 · 复拍","text":impression,"day":day,"cutting":"asbuilt_recall"}
	if marks.has("ring"):
		var circuit=marks.ring
		var entry="进门正对 01 窗。铜铃下面是块黑玻璃。\n一回头，门没了。原地排着四台线柜。"
		if circuit.turns>0: entry="按图绕总机房一圈，过了 04 就该回到 01。\n我又拐了个弯。多出来的那面墙上挂着红牌。"
		if circuit.has("wrong"): entry="按错了，四只簧片一起落了下去。\n门口还是那四台线柜。"
		if circuit.has("reply"): entry="回铃后，耳机慢慢转过来，正对着我。\n玻璃后面有人戴着它。\n我只看得见耳机。"
		out["measure:ring"]={"source":"交换室 · 接线记录","text":entry,"day":day}
		if circuit.has("closed"):
			var message="23:17　07-乙 呼叫 05 总机。\n来电标高：−18.90 米。\n第五席没了，01 窗的纸上还留着它的号码。"
			if marks.get("refund",{}).has("claimed"): message+="\n04 窗的存根，签收也是这一分钟。"
			out["measure:patchlog"]={"source":"夜班转接单 · 23:17","text":message,"day":day,"cutting":"patchlog"}
	var loop=preload("res://scripts/campaign/safe07_walk.gd").water(marks,peer)
	if loop.has("folded"):
		out["measure:step"]={"source":"平台复测","text":"两跑，每跑十二级。\n中间平台抄了两次表，都是 −08.40 米。\n又走了一层。两块表还是 −08.40 米。\n脚下的水正顺着台阶往上流。","day":day}
	if not loop.is_empty():
		var note="我往下走，水却从鞋尖往鞋跟爬。\n手轮上方钉着一张检修图。"
		if loop.stage==1: note="关掉倒灌那路，水停在台阶边。\n另两只表的刻度还是对不上。"
		if loop.has("restored"): note="水面齐了，台阶才接上。多走了 %d 级。\n登记簿上，%s 签了两次到。"%[loop.count*12,October.resident(s)]
		out["measure:valve"]={"source":"回水联锁 · "+L.LETTERS[loop.leg]+" 梯","text":note,"day":day}
	if marks.has("headline"):
		var issue="《地下三层全部贯通》\n1988 年 10 月 12 日　第四版\n看报的人只在电视里。\n翻报纸的声音却在我背后。"
		out["measure:meal"]={"source":"职工休息室 · 槐荫晚报","text":issue,"day":day,"cutting":"gazette"}
		if marks.has("last_copy"):
			out["measure:voucher"]={"source":"夜餐券 · 已领","text":"第四版里夹着一张 S-07，已经领过了。\n桌上那张还是完整的。\n两张都印着「一人一券」。","day":day,"cutting":"voucher"}
	if marks.has("payroll"):
		var order="电话一挂，针式打印机就往外吐纸。\n纸头横穿房间，直奔对面那台打字机。"
		if marks.has("payee"):
			order="纸钻进打字机。整卷只印了一个人。\n赵建新，行政科副科长。\n1988 年 10 月调往办公室。\n每份都盖了「注销」。纸尾还粘着他的考勤卡。"
			if marks.has("last_copy"): order+="\n档号 S-07，和那两张夜餐券一样。"
		out["measure:personnel"]={"source":"人事科 · 调动记录","text":order,"day":day,"cutting":"dossier" if marks.has("payee") else "directory"}
	var slip=marks.get("call_slip",{})
	if slip.has("seen"):
		var film="档案架里有间小得出奇的复核室。\n话筒、传递槽，一样不少。\n蓝椅子上坐着%s。"%October.resident(s)
		if slip.has("sealed"): film+="\n我一转身，号牌就换成了「S-07 已归档」。"
		out["measure:pigeonhole"]={"source":"调卷单 · 第 %02d 架"%(slip.index+1),"text":film,"day":day}
	if marks.has("inversion"):
		var pool="进水一关，地上的水珠一颗颗落到天花板上。\n水里映着楼上的入闸口。\n排队的人都在抬头看我。"
		if marks.has("discharge"): pool+="\n泄压后，天花板先干了。"
		out["measure:rain"]={"source":"回水口 · 管线点检","text":pool,"day":day}
	if marks.has("bed_seen"):
		var chart="隔离 %02d 室。床尾卡从「空床」换成 S-07。\n我拉开帘子，枕头中间陷着一个窝。\n被子底下有人吸了口气。"%(marks.first_bed+1)
		if marks.has("bed_return"): chart="对照床也挂上了 S-07。刚才那张床平了。\n交接单上，两个「空」都划掉了。\n旁边只写了个 1。"
		out["measure:admission"]={"source":"隔离病区 · 护理交接","text":chart,"day":day}
	if marks.has("negative"):
		var note="五扇窗，五张桌子。同一份值班记录。\n总闸旁边钉着一张冲印规程。"
		if marks.negative.has("dark"): note="灯一灭，玻璃后面落下五张底片。\n我挪了半步，底片上的手也挪了半步。"
		if marks.negative.has("clear"): note="我往旁边让了让，那只手还贴在原处。\n按下铜片，玻璃里面敲了一声。\n墙背后又敲了一声。"
		out["measure:negative"]={"source":"留置室 · 显影记录","text":note,"day":day}
	if marks.has("sounding"):
		var dial=marks.sounding
		var text="一层两跑，每跑十二级。\n我往上走，读数最低到了 −%.2f 米。\n铜钉对面的纸是新的。"%(.1*(189+21*dial.deepest))
		if dial.has("restored"): text+="\n照着鞋印退了十二步。灯亮了。\n铁板那边还多走了一步。"
		out["measure:sounding"]={"source":"B4 · 铜钉读数","text":text,"day":day}
	if marks.has("refund"):
		var ink="04 窗后面原来有三排椅子。\n走过去，又是 04 窗。\n每个窗口边都贴着退号须知。"
		if marks.refund.has("released"): ink="交接、问询、登记。退了三个号，盖了三次章。\n又响了第四声。\n最后那张纸从值班员那边退了回来。"
		out["measure:refund"]={"source":"交档厅 · 退号联","text":ink,"day":day}
		if marks.refund.has("claimed"):
			var copy="23:17 签收。23:29 本人到场。\n1988 年 10 月 12 日　04 窗\n我抽出粉色存根，往右一挪。\n玻璃那头，另一联也跟着往右滑。"
			if marks.has("last_copy"): copy+="\n和晚报里那张夜餐券一样，编号 S-07。"
			out["measure:stub"]={"source":"04 窗 · 退号存根","text":copy,"day":day,"cutting":"stub"}
	if marks.has("ahead"):
		out["measure:well"]={"source":"防火玻璃","text":"对面那跑楼梯上，有人停下来等了我两秒。\n我一抬头，他已经转过去了。","day":day}
	if file.has("voice") and file.voice!=FOURTH:
		var line="「我在中间平台。别放行，我还没到登记处。」\n赵建新打来这通内线时，签收栏已经填好了。" if file.voice==SECOND[0] else "同一条 S-07 手环，同时测出两个体温。\n两个测点之间，隔了十二级台阶。"
		out["measure:time"]={"source":"到场复核 · "+("内线" if file.voice==SECOND[0] else "医务冷柜"),"text":line,"day":day}
	if file.has("depth"):
		out["measure:pipe"]={"source":"B3 西干管复测","text":"竣工图最底层　−14.70 米\n西干管最末端　−18.90 米\n差了 4.20 米。刚好一层。","day":day}
	if file.has("matched"):
		out["measure:end"]={"source":"交接单背面","text":"从 B3 双梯前室出发，沿电缆廊往西。\n看着 07-乙 的检修终点牌，听第一声。\n再背对封板，等第二声。","day":day}
	if file.has("at_desk") and s.elapsed>=file.at_desk+2.7:
		var shift="上一班失踪三天了。茶却每两分钟热一次。\n101 拔掉了，乙排却还有个 101。"
		shift+="\n洗衣房的声音慢半拍。这里的笔快了一步。\n%s 还没落笔，底联上就有了签名。"%October.resident(s)
		out["measure:relief_book"]={"source":"七楼 · 交班簿留底","text":shift,"day":day}
	if file.has("compared"):
		var label=October.resident(s)
		out["measure:palm"]={"source":"留置台 · 掌纹复核","text":"第一联："+label+"。\n第二联："+label+"。\n两只手叠在一起，连掌心那道断纹都对上了。","day":day}
	if file.has("entered"):
		var text="交接钟背面写着「复位 64 秒」。\n楼梯还在。往上走能回西干管。"
		match file.get("choice"):
			"withdraw": text="签收栏里只划了一道，两个名字一起消失了。"
			"sign": text="我替玻璃后面的%s签了收条。\n那边接了班，得等下一个重号。"%October.resident(s)
			"retire": text="红线断在 07 的岗号上。\n夏禾和%s的名字都在。\n交班簿再也没翻页。"%October.resident(s)
		out["measure:carbon"]={"source":"B4 留置底联","text":text,"day":day}
	if marks.has("rollcall") and s.elapsed-marks.rollcall>=2.5:
		var n=marks.weighed
		var report="内闸闭锁。进闸 %02d 人。"%n
		if file.choice=="sign":
			report+="\n登记轮先走到 %02d。\n玻璃响了一声，实测轮也跟了上去。"%(n+1)
			if marks.has("emptylock"): report+="\n最后一个人出闸以后，两只表都停在 01。"
		elif file.choice=="retire":
			report+="\n登记、实测，都是 %02d。\n玻璃上没有手印。"%n
			if marks.has("emptylock"): report+="\n人走完，两只表一道归零。"
		else:
			report+="\n实测轮跳到 %02d，登记轮没动。\n手从玻璃上滑下去，实测轮才退回来。"%(n+1)
			if marks.has("emptylock"): report+="\n再看时，都是 00。"
		var door=Cues.Air.LABEL[Cues.Census.gate(marks)]
		out["measure:rollcall"]={"source":door+" · 回程复秤","text":report,"day":day}
	return out

static func quiet(s: Dictionary) -> bool:
	var f=s.get("section_file",{})
	return f.get("choice")=="withdraw" and s.elapsed-f.filed<90.

# The live peer on the public band owns the choice. Hiding, using the
# phone or being on a different floor must not silently transfer consent.
static func able(s: Dictionary,p) -> bool:
	return is_instance_valid(p) and not (p.captured or p.downed or p.death_until>s.elapsed)

static func owner(game) -> int:
	var id=Admission.holder(game.state)
	return id if id>0 and able(game.state,game.players.get(id)) else 0

# Both the local phone and the inspection cuff read the same physical
# stroke. A solo proposal may remain in the machine after the hand lifts.
static func trial_pressure(game) -> float:
	var p=game.local_player
	var s=game.state
	var file=s.get("section_file",{})
	if not file.has("entered") or file.has("choice") or game.phase!="playing": return 0.
	if not able(s,p) or not at_counter(p.position) or p.peer_id!=Admission.holder(s): return 0.
	var offer=file.get("offer",{})
	if offer.get("key")==KEYS[0] and offer.actor==p.peer_id:
		if p.station_latched or (p.hold_key==PALM and p.hold_progress>0.): return 1.
	if p.hold_key==KEYS[0]: return clampf(p.hold_progress/HOLD,0.,1.)
	return 0.

static func paired(game,p) -> bool:
	for other in game.players.values():
		if other!=p and able(game.state,other): return true
	return false

static func cancel(game):
	var file=game.state.section_file
	if not file.has("offer"): return
	file.erase("offer")
	for actor in game.players.values():
		if actor.hold_key==PALM or actor.hold_key in KEYS:
			actor.hold_progress=.0
			if actor.task_hold: actor.station_latched=true

static func reset_transient(s: Dictionary):
	# A save may only be a shallow copy of the playing state.
	if s.has("section_file"):
		var file=s.section_file.duplicate()
		for key in ["offer","drums","last_call","knock","readers"]: file.erase(key)
		s.section_file=file
	elif s.has("imprints") and s.imprints.has("drums"):
		s.imprints=s.imprints.duplicate()
		s.imprints.erase("drums")

# A carrier in B1 must not disable the desk underneath another player.
# A missing or incapacitated wristband never becomes a dead exit lock.
static func hold_departure(game,p) -> bool:
	if p.station_latched or last_call(game,p): return true
	var s=game.state
	if not active(s) or not signed(s) or s.section_file.has("choice") or s.elevator_called: return false
	var holder=owner(game)
	for ally in game.players.values():
		if ally==p or not able(s,ally): continue
		var below=L.unlisted(ally.position)
		if not below and (ally.peer_id!=holder or ally.position.distance_to(p.position)<=7.): continue
		p.station_latched=true
		game.notify_player(p.peer_id,"楼下还有人。等同伴上来再交档。" if below else "先请 "+October.band(s)+" 到门边。",3.6)
		return true
	return false

static func last_call(game,p) -> bool:
	var s=game.state
	if not game.authority or not active(s) or not signed(s): return false
	var file=s.section_file
	if file.has("choice") or s.get("elevator_called",false): return false
	if p.station_latched: return true
	if file.has("last_call"): return false
	file["last_call"]=s.elapsed
	# Several players can touch the reader in the same tick. None of
	# those original presses authorises departure after the knock.
	for actor in game.players.values():
		if actor==p or (actor.task_hold and actor.task_target in ["exit","campaign_service"]):
			actor.hold_progress=.0
			actor.station_latched=true
	var line="西干管 07-乙 又报到一个%s。"%October.resident(s)
	if file.has("entered"): line="下面的%s还在等你签收。"%October.resident(s)
	game.broadcast(line+"　松手再按，照常离开。",5.4)
	game.broadcast_sound("desk_knock",p.position+Vector3.UP*1.5)
	game.log_event("末班点名",line)
	return true

static func check_offer(game):
	var s=game.state
	var file=s.section_file
	if not file.has("offer"): return
	var pending=file.offer
	var p=game.players.get(pending.actor)
	if not able(s,p) or owner(game)!=pending.owner or paired(game,p)!=pending.pair \
		or p.get_instance_id()!=pending.body or Admission.personal(s,p.peer_id).serial!=pending.serial \
		or s.get("elevator_called",false) or file.has("choice") or not at_counter(p.position):
		cancel(game)
		return
	if pending.key==KEYS[2]:
		contacts(game)
		if not lock_reason(s).is_empty():
			cancel(game)
			return
	# The lever is spring-loaded with two live operators. The original
	# hand must STILL hold the selected lever when the other palm lands.
	if pending.pair and (not p.station_latched or not p.task_hold or p.task_target!=pending.key or not October.operable(game,p,pending.key,REACH)):
		cancel(game)

static func at_counter(at: Vector3) -> bool:
	return absf(at.y-L.datum(4))<.67 and RECEIVING.has_point(Vector2(at.x,at.z))

static func reason(game,p,key: String) -> String:
	var s=game.state
	var file=s.get("section_file",{})
	if not file.has("entered") or file.has("choice"): return "本班已结"
	if s.get("elevator_called",false): return "撤离电梯已召回"
	var exposure=s.get("imprints",{}).get("negative",{})
	if not exposure.is_empty() and not exposure.has("clear"): return "先复核冲印窗"
	var pending=file.get("offer",{})
	if key==PALM:
		if pending.is_empty(): return ""
		if pending.pair and pending.actor==p.peer_id: return "请同伴按掌印"
		if not pending.pair and pending.actor!=p.peer_id: return "等当事人落印"
		if s.elapsed-pending.at<SETTLE: return "等纸停稳再按"
		return ""
	if key==KEYS[2]:
		var locked=lock_reason(s)
		if not locked.is_empty(): return locked
	if not pending.is_empty() and pending.actor!=p.peer_id: return "同伴已选，去左边按掌印"
	var id=owner(game)
	if id!=0 and id!=p.peer_id: return "等 "+October.band(s)+" 本人试压"
	return ""

static func instructions(game,p,key: String) -> Array:
	var s=game.state
	var pending=s.get("section_file",{}).get("offer",{})
	if key==PALM:
		if pending.is_empty(): return ["叠合两枚掌印","比对姓名和腕带"]
		var i=KEYS.find(pending.key)
		return ["落印 · "+SHORT[i],COSTS[i]]
	var i=KEYS.find(key)
	if pending.get("key")==key and pending.actor==p.peer_id:
		if pending.pair or p.station_latched: return ["试签 · "+SHORT[i],""]
		return ["再按撤回试签","要落印，去左窗"]
	return ["试压 · "+SHORT[i],COSTS[i]]

static func duration(s: Dictionary,key: String) -> float:
	if key!=PALM: return HOLD
	return CONFIRM if s.get("section_file",{}).has("offer") else COMPARE

static func hold(game,p,key: String,delta: float) -> bool:
	if key!=PALM and key not in KEYS: return false
	var s=game.state
	if not s.has("section_file") or not October.operable(game,p,key,REACH) or not at_counter(p.position):
		p.hold_progress=0.
		return true
	var file=s.section_file
	check_offer(game)
	if p.station_latched:
		p.hold_progress=0.
		return true
	if key==KEYS[2]: contacts(game)
	var blocked=reason(game,p,key)
	if not blocked.is_empty():
		p.hold_progress=.0
		p.station_latched=true
		game.notify_player(p.peer_id,blocked,2.5)
		game.broadcast_sound("drawer_catch",game.world.targets[key].position)
		return true
	p.hold_progress+=delta
	if p.hold_progress<duration(s,key): return true
	p.hold_progress=0.
	p.station_latched=true
	if key==PALM:
		if not file.has("offer"):
			file["compared"]=s.elapsed
			game.broadcast_sound("desk_knock",game.world.targets[key].position)
			game.notify_player(p.peer_id,"连指纹的断口都一样。两行都是 "+October.resident(s)+"。",3.8)
			return true
		var offer=file.offer
		commit(game,game.players[offer.actor],offer.key)
		return true
	if file.get("offer",{}).get("key")==key:
		cancel(game)
		game.notify_player(p.peer_id,"退回了。还没落印。",2.3)
		return true
	var pair=paired(game,p)
	file["offer"]={"key":key,"at":s.elapsed,"pair":pair,"owner":owner(game),"actor":p.peer_id,
		"serial":Admission.personal(s,p.peer_id).serial,"body":p.get_instance_id()}
	var preview=SHORT[KEYS.find(key)]
	for other in game.players.values():
		if other!=p and other.task_hold and (other.task_target in KEYS or other.task_target==PALM):
			other.hold_progress=0.
			other.station_latched=true
		if other==p:
			game.notify_player(p.peer_id,"别松手。等同伴按左窗掌印，松手就撤回。" if pair else "松手，去左窗落印。再按原处就撤回。",4.)
		elif able(s,other) and at_counter(other.position):
			game.notify_player(other.peer_id,preview+"？　要签，就按左窗掌印。",3.7)
	game.broadcast_sound("desk_paper",game.world.targets[key].position)
	return true

static func commit(game,p,key: String):
	var s=game.state
	var file=s.section_file
	cancel(game)
	var selected=KEYS.find(key)
	file["choice"]=CHOICES[selected]
	file["filed"]=s.elapsed
	var finding=""
	if file.choice=="withdraw":
		s.mimic_repel_until=maxf(s.mimic_repel_until,s.elapsed+90.)
		s.mimic_active=false
		s.get("grip",{}).clear(); game.director.contact.clear()
		for member in game.players.values():
			if not member.captured: member.exposure=0.
		finding="两联都白了。凝视客认不出你，离开了 90 秒。"
	elif file.choice=="sign":
		s.remaining+=120.
		finding="另一个%s接了班。封楼推迟两分钟。"%October.resident(s)
	else:
		finding="夏禾：「我这头也拔了。听。」"
	game.log_event("留置底联",finding)
	game.task_complete(CAPTIONS[selected],p.peer_id)
	game.broadcast(finding+" 出右手门，沿回程廊去 07-乙 原梯。",6.1)
	game.broadcast_sound("record",game.world.targets[key].position)

extends RefCounted
## Working notes, never an independent quest log. A visit only exists once
## the story has actually entered it. All earlier leaves are read-only.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Threads=preload("res://scripts/campaign/night_connections.gd")
const START={
	"D1-01":"八点。我把手机举到窗边，又放下。\n信号一直是满的，网页还是一片白。",
	"D1-02":"老周说，昨晚有人敲过 101 的门。\n他刚走，101 的张阿姨就发来了消息。",
	"D1-03":"纸箱搁在餐桌上，还没来得及松口气，\n敲门声就跟到了我家。",
	"D1-04":"外头刚静下来，又有电话。\n屏幕上光有一串数字，没名字。",
	"D1-05":"订好的摄像头明天才到。\n偏偏今晚，整排房子的灯都灭了。",
	"D2-01":"睡前把订单尾号写在了手背上。\n早上枕套上也有一份，反的。",
	"D2-02":"刚装好镜头，社区又来托我跑一趟。\n洗一件外套，替人收一块干净帆布。",
	"D2-03":"社区给我留了台电源。\n今晚要是再停电，门口那双眼睛还能用。",
	"D2-04":"刚充满电，电话亮了。是老周。\n这回轮到他找我了。",
	"D3-01":"从洗衣房带回的帆布还叠得好好的。\n门外有人。我想起社区提过的领条。",
	"D3-02":"林护士托我送一车密封用品。\n还说，碰见个拿照片的，就叫他老钱。",
	"D3-03":"小满明天歇业。店主留了靠窗那一桌。\n我已经很久没跟人好好吃过一顿饭了。",
	"D3-04":"店主让我托住盒底，别把晚饭撒了。\n我现在只想赶在东门关上以前进去。",
	"D3-05":"小区门那么厚，合上时还直打颤。\n家里那四扇呢？",
	"D3-06":"我把老周看过的照片又放大了一回。\n玻璃边上那截锁舌，隔着窗都够得到。",
	"D4-01":"昨晚还贴在窗边的气声听不见了。\n今天门前来了三个人。",
	"D4-02":"东门是我亲手关的。\n现在要出去找吃的，得另问一条路。",
	"D4-03":"我没敢翻身。\n床边那块地板，踩上去会响。",
	"D4-04":"白天练习时，怕警报吵到邻居。\n现在恨不得它响到街对面。",
	"D5-01":"北巷的画面断了一夜。\n天刚亮，电视忽然响了。",
	"D5-02":"街上已经走不通了。社区来信说，\n我家地板底下还有一条路。",
	"D5-03":"通往车站的门卡住了，就剩一条缝。\n要是修不好，明早谁也走不了。",
	"D5-04":"铁门锁住了。昨晚备在卫生间的食水，\n现在倒是离退路最近的东西。",
	"D5-05":"我把收音机的音量拧小一格。\n要听得清广播，也要听得见地板底下。",
	"D5-06":"广播说六点才走。\n底下已经有人等不及了。",
	"D5-07":"盖板扣住了。袖子上全是血。\n林护士给的那张卡，我收在哪儿了？",
	"E-01":"窗口的天一点点发白。六点了。\n昨晚只改了时间，没说轮到谁。",
	"E-02":"过了桥，我一眼就看到了地上那条黄线。\n医院里也有这么一条。",
}
const END={
	"D1-01":"老周说 101 昨晚有人来抄表。\n他赶下楼的时候，走廊里已经没人了。",
	"D1-02":"我还是把纸箱带了回来。\n取件码底下那句「别搁我门口」，我没删。",
	"D1-03":"脚步声终于停了。\n餐桌上那只箱子还在原处。",
	"D1-04":"社区联系上了张阿姨。她还在城西。\n我订了两台摄像头，得看看人从哪儿来。",
	"D1-05":"我打着手电，沿着一排黑窗走回家。\n躺下前，又伸手摸了一下开关。",
	"D2-01":"门前和侧院的画面都亮了起来。\n原来从台阶绕到侧面，只用走这么几步。",
	"D2-02":"阿姨的手还在柜台上数着零钱。\n我站住以后，身后又走了两步。",
	"D2-03":"三号位隔开以后，我才敢去领电源。\n盯着最后一格灯，一直盯到它亮起来。",
	"D2-04":"跑出后巷，老周只问人齐不齐。\n他没问我看见了什么。",
	"D3-01":"护士站认得领条。林护士还问我，\n能不能帮忙送一车密封用品进去。",
	"D3-02":"我把伤情卡夹在医疗包里。\n时间那格，林护士特意指给我看过。",
	"D3-03":"街上的人都在往东门跑。\n云底下，倒挂着另一个小区。",
	"D3-04":"侧门扣紧了。我靠在门上喘了好一阵。\n才听出来，另一头也有人在喘。",
	"D3-05":"四道门都试过了。发了照片给老周，\n他偏偏一眼看中了玻璃旁的锁。",
	"D3-06":"破口堵上了。刚挨着枕头，\n窗玻璃上又贴过来一口气。",
	"D4-01":"三个人轮流替对方作证。\n我把他们的名字写成了一圈。",
	"D4-02":"水和吃的都收进了一楼卫生间。\n关了灯，我把过去的路又走了一遍。",
	"D4-03":"录像断在车库。切回实时画面，\n卧室外面，站着人。",
	"D4-04":"睡前装好了前门插销和车库横杆。\n还是给机器狗留了充电的地方。",
	"D5-01":"电视里说，暂定零点半撤离。\n外面挤满了人。地面上哪还有路？",
	"D5-02":"三处锁扣都能扳动。只有三号锁座，\n在我掌心留了一弯红锈。",
	"D5-03":"摇到最后几圈，手掌都硌麻了。\n我把拓印折好，夹回原图的同一段。",
	"D5-04":"把门从里面锁好了。\n食水、图纸、工具，全挨在脚边。",
	"D5-05":"我把零点半划掉，改成六点。\n「第　批」中间，还是空的。",
	"D5-06":"闩扣上了。我好不容易抽回胳膊，\n袖口下多了一排牙印。",
	"D5-07":"我把伤情卡放在最上面，给接手的人看。\n等我再抬头，天亮了。",
	"E-01":"照着拓印选了路，一直走到桥那头。\n回头点人时，我又从头数了一遍。",
	"E-02":"下车以后，我又点了一遍人。\n和过桥那回一样，一个没少。",
}
const CHOICES={
	"invitation":{"excuse":"没跟她进门","accuse":"当面质问了她","speaker":"让她听了电话外放","enter":"跟她进了屋","retreat":"在门槛前退了回来"},
	"door":{"open":"给来人开过门","refuse":"没开前门"},
	"courier":{"open":"放行了送货人","reject":"拒收保温箱"},
	"donation":{"donate":"捐出了帆布","decline":"把帆布留在了家里"},
	"visitors":{"open":"给三人开了门","reject":"没有放行"},
	"broadcast_choice":{"wait":"留在原地等通知","descend":"打开了活地板"},
	"power_priority":{"power_light":"把电留给了灯","power_camera":"优先保住监控"},
}

## Write from this visit, not from what the next chapter needs us to know.
## Only durable observations and choices survive turning the page.
static func recollection(f: Dictionary,id: String,active: bool,reader: String="",facts: Dictionary={}) -> String:
	var d: Dictionary=f.get("done",{}) if active else {}
	var b: Dictionary=f.get("branches",{})
	var world: Dictionary=f.get("world",{})
	match id:
		"D1-01":
			if d.has("network"): return END[id]
			if d.has("pliers"): return "老周接过钳子，顺口提起 101。\n昨晚有人敲她家门，说是来抄表的。"
			if d.has("admit"): return "他在屋里摆弄接头，我在旁边听着。\n几声咔嗒，比他说什么都叫人放心。"
			if d.has("callback"): return "打电话前，还怕他嫌我多事。\n隔着猫眼一看，单子还好好地举着。"
			if d.has("slip"): return "他把单号举到猫眼前。隔着这层玻璃，\n小小几个数字，倒比脸看得清楚。"
			if d.has("repair_sms") and b.get("asked_about_knock",false): return "老周说他还在路口。\n我把耳朵从门上挪开了。"
		"D1-02":
			if d.has("threshold") or b.get("saw_cup",false) or b.get("invitation")=="retreat":
				return "我知道那阵水声哪里不对了。\n桌上就一只杯子，杯底朝上。"
			match b.get("invitation",""):
				"enter": return "好歹跑出来了。过门槛的时候，\n纸箱的棱在我胳膊上硌出一道印。"
				"speaker": return "我把电话开了外放。\n她听见自己的声音，朝我扑了过来。"
				"accuse": return "「你到底是谁？」我才问了这一句，\n她就冲了过来。"
				"excuse": return "我随口推说一会儿再去。\n她倒像是当了真。"
			if d.has("private_call"): return "听筒里的人还在城西。\n我没敢把电话从耳边拿下来。"
			if d.has("question") or d.has("pressure"): return "她叫我去喝茶。我抱着箱子，\n又从头读了一遍她的短信。"
			if d.has("sms"): return "我把取件码抄在手背上。\n又看了一遍她特地嘱咐的最后一句。"
		"D1-03":
			if d.has("open") or not active and b.get("door")=="open":
				return "她一进来就朝人扑。\n说是来拿箱子的，连桌子都没看一眼。"
			if not active and b.get("door")=="refuse": return "我守着前门，她去砸了侧窗。\n量完窗框，铅笔头断在了应急板上。"
			if d.has("window"): return "我还以为她在门口。\n侧窗的碎玻璃，落了满地。"
			if d.has("ask") and b.get("aunt_exposed",false): return "「东西给我。」\n她这次连句客套话都省了。"
		"D1-04":
			if d.has("callback"): return "受理号对得上。张阿姨还在城西。\n我对着餐桌上那只纸箱，站了好久。"
			if d.has("incoming"): return "电话那头的人竟然让我挂了重打。\n上一次肯这么等我的是老周。"
		"D1-05":
			if not active and f.get("items",{}).get("paper_map",false):
				return "我拿手电照着许店长给的地图。背面写着：\n「我一回头，红伞就停。再转回去，它又走了。」"
			if d.has("paper_map"): return "许店长塞给我一张纸地图。\n上回有人怕我找不到家，还是小时候。"
			if d.has("bag") and d.has("receipt"): return "袋子里只有电池。小票上那支手电，\n这会儿还握在我自己手里。"
		"D2-01":
			if not active and b.get("courier")=="open": return "我以为他是要腾出手来递箱子。\n躲到脚步声消失，我才敢回头看。"
			if d.has("receive"): return "两台镜头都在。如果昨天就装好了，\n我能看见她是怎么走到门前的。"
			if active and d.has_all(["label","station"]) and not b.has("courier"):
				return "我把驿站报的单号记在了手上。\n再抬头，他还举着那只箱子。"
			if (d.has("label") and d.has("station")) or not active and b.get("courier")=="reject":
				return "驿站说是灰纸箱。门外那人怀里，\n却是一只贴着速冻披萨面单的保温箱。"
		"D2-02":
			if d.has("voice"): return "里面那个人，连我刚才在什么地方\n停了一口气，都学得一模一样。"
			if d.has("admin"): return "柜台那位也转过头。刚才叫我进去的，\n明明是她的声音。"
			if d.has("coat"): return "往里面看，门上是 04。\n从里面往外看，也是。"
			if d.has("cloth"): return "我把帆布搭在手上。\n身后那台机器，什么时候停的？"
			if d.has("load"): return "「帆布我等机器停了再取。」\n机器太响，我说得格外慢。"
		"D2-03":
			if facts.has("five_crew_return"):
				if world.get("fuel",{}).has("claim_at"): return "「是我喊的。可那是下午一点啊。」\n他碰翻了茶杯。墙上的钟正好两点。"
				if Rules.Forecourt.counted(f): return "两张卡。两枚红章。十三点四十。\n签退钟的分针已经走到十二了。"
				return "回执上印着十三点四十，两人签退。\n我看了眼手机。两点整。"
			if facts.has("five_line_101") and "D1-03" in f.get("history",[]): return "我按了 101。\n昨天我家门外的声音，从油岛里传出来了。"
			if d.has("manager"): return "一点钟，是司机在喊。\n两点钟，店长说他看着我的嘴。"
			if d.has("empty"): return "公路没了。店长隔着玻璃看我。\n他敲的最后一下，我听见了。"
			if world.get("fuel",{}).has("road"): return "轮胎朝着天。雨水从我鞋尖往上落。\n路的尽头还有路。"
			if d.has("cart"): return "黄把手还没松，三号位就有人喊：\n「这儿漏了！来个人！」"
			if d.has("register"): return "店长指了指雨棚下的备用蓄电池。\n又特意嘱咐我，价牌屏上的数不对。"
		"D2-04":
			if d.has("seventh"): return "我欠了欠身，算是还她一礼。\n再抬头，腕子上系了根红绸。"
			if d.has("escape"): return END[id]
			if d.has("call"): return "老周走不开。电话那头一句一句教我，\n这回，换我来修。"
		"D3-01":
			if b.get("donation")=="decline": return "我说想留着布，他就去问下一家了。\n没有追问我要留着做什么。"
			if b.get("donation")=="donate":
				if world.get("hospital_visit",{}).get("collected",false):
					return "他拿走帆布的时候，我还贴着门听。\n这回，外头只剩一阵远去的脚步声。"
				if not active or d.has("place"): return "布放进了绿箱子。\n说好了，等我把门关严他再来取。"
			if d.has("hospital"): return "林护士认得 H03-17。\n等我挂了电话，门外的人还在等。"
			if d.has("ask"): return "外面那个人说，可以等我打完电话。\n老周那天也是这么等着。"
		"D3-02":
			if b.get("visit_line")=="guilan": return "老钱接过去，比她又多敲了一下。\n走到一楼，还听见他们在敲。"
			if b.get("visit_line")=="repeat": return "我把老钱的声音接给了老钱。\n他没再问了。"
			if d.has("visit_note"): return "两通电话，都说是桂兰。\n我又读了一遍照片底下的留言。"
			if d.has("record"): return "「要是真伤着了，记一下几点。」\n我把那张卡翻过来看了看。"
			if d.has("extension"): return "挂了内线，林护士发来短信。\n他妻子叫桂兰。她也带着那张照片。"
			if d.has("wheelchair"): return "他问护士，老婆找着没有。\n门外跟着问了一遍，一字不差。"
			if (d.has("cargo") or d.has("lane")) and b.get("donation")=="donate":
				return "H03-17，早上写在绿箱子上。\n这几笔，我已经认得了。"
		"D3-03":
			const Album=preload("res://scripts/campaign/booth_album.gd")
			var photo=world.get("pizza",{}).get("souvenir")
			if not active or d.has("share") and not d.has("pack"):
				if photo==Album.EMPTY: return "有人朝空位举了杯。店主看着窗边，\n说她从前就爱坐那儿。"
				if photo==Album.FRIENDS: return "店主说，开业那天也是我们桌最热闹。\n他记得。我自己都快忘了。"
			if d.has("pack"): return "店主还在嘱咐我托住盒底。电话一响，\n话就变成了「你说谁进去了？」"
			if d.has("gather"): return "汽水里的小泡挨个冒上来。\n有一会儿，我真把今天当成了星期天。"
		"D3-05":
			if d.has("weakness"): return END[id]
		"D3-06":
			if d.has("rest"): return END[id]
			if d.has("seventh"): return "第七席还摆着一碗热饭。\n该写人名的地方，只写了「当值人」。"
			if d.has("breach"): return "加固过的门框还好好的。\n碎的偏偏是老周指给我看的那块玻璃。"
		"D4-01":
			if b.get("visitors")=="open":
				if active and not d.has("escape"): return "门闩才拨开，三个人就挤了进来。\n我听见自己的呼吸，太响了。"
				return "我在心里数到十，又多等了一会儿。\n谁先挤进来的？我居然记不起来了。"
			if active and d.has("camera") and not b.has("visitors"):
				return "我把录像往回拖了两秒。\n三个人的手都快拖到地上了。"
			if d.has("camera") or facts.has("five_group_camera"):
				return "路上那三个人的脖子伸得老长。\n到了门口，又都缩回去了。"
			if d.has("callback") or facts.has("five_group_callback"): return "电话里刚说了句「我是社区」，\n一阵电流声就把后半句吞了。"
		"D4-02":
			if active and facts.has("five_watch_rain") and not d.has("lure"):
				return "两路画面的钟，一秒也没差。\n雨点却朝两个方向走。"
			if int(f.get("local_order",{}).get("loaves_received",0))>0:
				return "H03-17。昨天还夹在绿箱子上，\n今天跟着一袋面包回来了。"
			if d.has("lure"): return "试完最后一段路，机器狗回到充电座。\n这回，楼下终于静了。"
		"D4-03":
			if facts.has("five_watch_shadow"):
				return "红伞停在了雨棚底下。\n我等着门上再响一声。没等到。"
			if d.has("record"): return "卷帘底下，一双脚跨了进来。\n我把画面切到了卧室门口。"
		"D4-04":
			if d.has("rest"): return END[id]
			if d.has("seventh"): return "谢幕了。剪刀合上以前，\n幕布上那个我，还在给人行礼。"
			if d.has("signal"): return "画面一黑，我下意识去看充电座。\n它该倒着回来，慢慢对准。"
			if active and facts.has("five_watch_alarm") and not d.has("clear"):
				return "最后一枚手印也淡了。\n我贴着门听，没急着开。"
		"D5-01":
			if d.has("broadcast"): return "我把「预计」两个字圈了起来。\n零点半。什么时候动身，还要等通知。"
		"D5-02":
			if d.has("route"):
				if 2 in world.get("underground",{}).get("locks",[]): return "三号锁座上的锈，沾了我一手。\n图上画得倒和另外两处一样结实。"
				return "我从排水道那头往回划。\n没经过车站那道门，就划到了脚底下。"
			if d.has("indicator"): return "我把图纸举到指示窗旁。\n地铁那一头，正好是没电的那一头。"
			if d.has("folder"): return "图上的线一直通到地铁。\n起点就在我每天刷牙的地方。"
		"D5-03":
			if not active and world.get("well_repair",{}).get("call_sent",false):
				return "那声「上来吧」响起时，门还没锁。\n我把拓印折好，夹回原图的同一段。"
			if d.has("rubbing"): return END[id]
			if d.has("crank") and world.get("well_repair",{}).get("cough_sent",false): return "红轮拧到底，铁门终于合上了。\n舱门外，有人咳了一声。"
			if active and world.get("well_repair",{}).get("call_sent",false):
				return "「好了，上来吧。」\n那声催得太早。红轮还没摇到底。"
		"D5-04":
			if b.get("extra_bar",false): return "我多扣了一道横杆。\n坐下来时，后脚跟正好挨着它。"
		"D5-05":
			if d.has("correction"): return END[id]
			if d.has("back"): return "盖板合上了。收音机里还在沙沙响。\n我头一次觉得这声音好听。"
			if d.has("inspect"): return "白线那边一直不见动静。\n喇叭催得倒急。"
			if d.has_all(["archive","radio"]): return "喇叭让我关机。我伸手去拧旋钮，\n又把手收了回来。"
			if d.has("radio"): return "一根线进了墙，另一台只装了电池。\n两段话，我分两行记了下来。"
			if d.has("archive"): return "我把白天那份通告翻到背面，\n记下了刚才的广播。"
			if d.has("wire"): return "「本批人员」。我在纸上写了个「第」。\n笔尖停在那儿，等他往下念。"
		"D5-06":
			if active and d.has("release"): return "手抽出来了。横杆还在颤。\n门闩只差那么一点。"
			if active and d.has("pin"):
				if companion(f,reader): return "盖板下伸出一只手，扣住了同伴的胳膊。\n横杆还压着，怎么伸上来的？"
				return "横杆压进去了。\n我往回抽手，底下也在往回拉。"
			if not active and companion(f,reader):
				return "闩扣上了。同伴卷起袖子。\n我看见一排牙印。"
		"D5-07":
			var lesson=world.get("clinic",{}).get("recorded",true)
			if d.has("dress") and not d.has("record"): return "纱布上没再渗血。我摊开那张卡，\n找到林护士指给我看的那一格。" if lesson else "我翻过图示卡，背面还有几栏空着。\n头一栏要填时间。"
			if active and not d.has("record") and companion(f,reader):
				return "同伴的袖口还在滴血。\n我记得那张卡，夹在医疗包里。"
			if d.has("record") or not active:
				var minute=int(f.get("injury",{}).get("time",-1))
				if minute>=0:
					var line="我把时间那一格描重了一遍。"
					match b.get("power_priority"):
						"power_light": line="灯下看得清了。门外的事只能靠听。"
						"power_camera": line="监控还亮着。我用手电又照了一遍卡。"
					var memory="林护士教我填过这张卡。" if lesson else "我照着图示卡填好了。"
					return "前臂，%02d:%02d。%s\n%s"%[minute/60,minute%60,memory,line]
		"E-01":
			if d.has("sign"): return "拓印折了三回，最后一位还很清楚。\n分流器上，同样的号码亮了。"
			if d.has("steps"): return "我停了。身后又走了两步。\n影子撞上铁网，灯就灭了。"
			if d.has("open") and world.get("evacuation",{}).get("route",{}).get("gate_secured",false):
				return "门闩落下去了。\n我把脚跟也贴在地上，没再往前走。"
			if d.has("observe"): return "昨晚我在图上划过的那条排水道，\n现在横着一道落到底的栅。"
			if d.has("radio") and facts.has("five_wire_notice") and f.get("codes",{}).has("batch"):
				return "「第%s批」。我把昨晚那一格填上。\n又把抄件和拓印上的段号对了一遍。"%f.codes.batch
			if d.has("radio"): return "收音机报了批次和口令。\n我把抄件和拓印摊在一起，核对段号。"
		"E-02":
			var trip=world.get("evacuation",{})
			var call=trip.get("line",{})
			var sent=call.get("returned",false) and facts.has("ferry_return")
			var seen=float(trip.get("watch",{}).get("gone",-1))>=0.
			if not active:
				if sent and seen: return "下车后，我又摸了一遍口袋。\n004 号票只剩半张。人一个也没少。"
				if call.get("invited",false): return "下车以后，我又点了一遍人。\n这次，没把电话里那个人算进去。"
				return END[id]
			if seen:
				if sent: return "咔嚓，咔嚓，咔嚓。\n钳子一合上，过道里就没人了。"
				if call.get("invited",false): return "「好。我上车了。」原来他没说谎。\n有人一回头，脚步声就断了。"
				return "一抬头，过道里多了一个人。\n再数座位，一个人也没多。"
			var card=trip.get("card_return",{})
			if card.get("returned",false):
				if card.get("from","")=="medic": return "护士把卡递回我手里。\n我又摸了一下昨晚填过的那一格。"
				if not reader.is_empty() and card.get("from","")==reader: return "我捏着卡片的一角，\n递到同伴没受伤的那只手里。"
				if companion(f,reader): return "我看着卡片传到同伴手里。\n从昨晚起，那条胳膊总算能歇歇了。"
				return "伤情卡从前排一只手传到另一只手。\n从医院带出来时，时间那一格还是空的。"
			if d.has("board"): return "工具箱塞进了座位底下。\n我还在看前排，等那张卡传回来。"
			if d.has("train"):
				if trip.has("knock_at"): return "换了另一边，开关亮了。\n玻璃上的掌印还没松开。"
				return "玻璃那边没坐人，也没挂红灯笼。\n我按了干净的那一边。"
			if d.has("medical"): return "我正要报受伤时间，护士低下了头。\n她已经在看那一格了。"
			if trip.has("knock_at"): return "我只按了一下。\n玻璃里面也有一只手按了一下。"
			if d.has("answer"):
				if call.get("invited",false): return "我答应把他算上。可回拨过去，\n名单上没有他的名字。"
				if facts.has("five_repair_callback"): return "第一天，等我打完电话的是老周。\n今天，黄线那头也有人肯等。"
				return "话筒里报的口令，和清晨的一样。\n我挨个数过去，人数也对得上。"
			if d.has("route"):
				if sent: return "黄线外那个人没上前。\n他看着我的脚，像在等我踮起来。"
				if call.get("invited",false): return "我说，算他一个。\n电话里说他已经上车了。"
				return "检修图还没折好，左边的电话就响了。\n我没有拨过号。"
			if d.has("batch"): return "接应牌上的批次，跟抄件一样。\n我把检修图从箱子里抽出来。"
			if "stop" in trip.get("receiver",{}).get("announced",[]): return "「先别过线。」\n头一回，有人拦住我，我反倒松了口气。"
	return START[id] if active else END[id]

## Two players can finish unrelated steps in either order. The catalog (or
## sorted keys in a restored save) cannot tell us which really happened last.
static func last_receipt(data: Dictionary,definition: Dictionary) -> String:
	var f=data.five_day
	var done=f.get("done",{})
	var receipts=[]
	for task in definition.tasks:
		if done.has(task.id):
			var line=Rules.task_receipt(f.event,task,f)
			if line!=task.title: receipts.append(line)
	if receipts.is_empty(): return ""
	if done.size()==1: return receipts.front()
	var log=data.get("dialogue_log",[])
	for i in range(log.size()-1,-1,-1):
		var row=log[i]
		if row.get("kind")!="activity" or int(row.get("day",-1))!=int(data.get("day",0)): continue
		var line=str(row.get("text","")).get_slice("  ·  ",0)
		if line in receipts: return line
	return ""

static func companion(f: Dictionary,reader: String) -> bool:
	var patient=f.get("injury",{}).get("token","")
	return not reader.is_empty() and not patient.is_empty() and reader!=patient

static func reader_for(c) -> String:
	var f=c.public.five_day
	var world=f.get("world",{})
	if not world.has("false_platform") and not world.get("siege",{}).has("portraits") and f.get("injury",{}).get("token","").is_empty(): return ""
	return preload("res://scripts/campaign/near_callers.gd").reader(c)

static func live_key(f: Dictionary,reader: String) -> Array:
	var w=f.get("world",{})
	var platform=w.get("false_platform",{})
	var trip=w.get("evacuation",{})
	return [f.event,f.get("done",{}).keys(),f.get("branches",{}).duplicate(),
		w.get("hospital_visit",{}).get("collected",false),w.get("pizza",{}).get("souvenir"),
		2 in w.get("underground",{}).get("locks",[]),w.get("well_repair",{}).get("call_sent",false),
		w.get("medical_care",{}).get("outside_voice",false),f.get("correction_published",false),
		companion(f,reader),trip.get("card_return",{}).get("returned",false),
		not reader.is_empty() and trip.get("card_return",{}).get("from","")==reader,
		trip.get("route",{}).get("gate_secured",false),"stop" in trip.get("receiver",{}).get("announced",[]),
		trip.get("line",{}).get("invited",false),trip.get("line",{}).get("returned",false),
		trip.has("knock_at"),float(trip.get("watch",{}).get("gone",-1))>=0.,
		float(platform.get("seen",{}).get(reader,0.))>=3.,platform.get("returned",false)]

static func pages(data: Dictionary,signal_note: String="",reader: String="") -> Array:
	var f=data.five_day
	var marks=0
	var again=false
	if not reader.is_empty():
		var world=f.get("world",{})
		marks=preload("res://scripts/campaign/near_callers.gd").mark(world.get("siege",{}),reader)
		again=float(world.get("false_platform",{}).get("seen",{}).get(reader,0.))>=3.
	const Handle=preload("res://scripts/campaign/second_handle.gd")
	var took=Handle.collected(data)
	const Fare=preload("res://scripts/campaign/river_fare.gd")
	var fare=Fare.kept(data)
	var returned=Fare.sent(f.get("world",{}).get("evacuation",{}))
	var reached=Handle.home_safe(f)
	var scored=Handle.TOOL in f.get("injury",{}).get("used",[])
	# At intake E-02 is still the last event, but it has already closed.
	var history: Array=f.get("history",[])
	var sequence=history.duplicate()
	if f.event not in history: sequence.append(f.event)
	var result=[]
	for id in sequence:
		if not START.has(id) or not Rules.catalog().has(id): continue
		var definition=Rules.catalog()[id]
		var active=id==f.event and id not in history
		var codes=f.get("codes",{})
		var entry={"id":id,"day":Rules.event_day(definition,codes),"live":active,"choice":"",
			"clock":Clock.text(data) if active else "%02d:%02d"%[int(definition.minute)/60,int(definition.minute)%60],
			"heading":Rules.field_title(data) if active else Rules.field_title({"five_day":{"event":id,"done":{},"branches":f.get("branches",{})}}),
			"body":recollection(f,id,active,reader,data.get("evidence",{}))}
		for group in definition.get("groups",[]):
			entry.choice=CHOICES.get(group,{}).get(f.get("branches",{}).get(group,""),"")
		if id=="D5-05":
			if not active: entry.clock=Rules.Film.wire_time(codes)
			# The team can come back without everyone having looked down the tracks.
			var back=f.get("world",{}).get("false_platform",{}).get("returned",false)
			if back or active and f.get("done",{}).has("back"):
				entry.choice="重新关上了活地板"
				if again:
					entry.body="二号站台没有车。沿原路往回走，\n手一直没敢松开扶手。"
					if not active or f.done.has("correction"):
						entry.body="二号站台没有车。我划掉零点半。\n六点。「第　批」中间，还是空的。"
			elif active and again:
				entry.body="我顺着铁轨看到尽头。\n广播里催着上车的地方，空荡荡的。"
		var connection=Threads.for_page(data,id,active)
		if not connection.is_empty(): entry["thread"]=connection
		if id=="D4-03":
			var choice=f.get("world",{}).get("preparation",{}).get("priority","")
			entry.choice={"rear":"我加固了后门","lens":"监控提前六秒提醒了我","store":"储备箱里多了面包和水","siren":"楼下的警报器接上了外墙喇叭"}.get(choice,"")
			var palm=f.get("world",{}).get("intrusion",{}).get("palm",{})
			if palm.get("released",-1.)>=0:
				entry.body="照着它，它才松手。那节电池\n滚出来的时候，还是热的。"
			elif active and not palm.is_empty():
				entry.body="谁在西卧床尾敲地板？\n把手电拿来，照久一点。"
		if id=="D3-04" and not active and reached:
			entry.body="她过来了。路边、绞盘、铁门外，\n我见了三次那两道黑杠。"
		if active and id=="D3-05" and Handle.available(data):
			entry.body="门里门外，怎么会是同一张脸？\n回去看看。副把手上拴了张纸。"
		if took and (entry.day==4 or id in ["D3-04","D3-05","D3-06"] or (id=="D5-07" and not marks)):
			entry["east_tag"]=true
			entry["tooth"]=scored
		if fare and (id in ["D4-02","D4-03","D4-04","E-02"]):
			entry["fare"]=true
			entry["returned"]=returned
			if id=="D4-02": entry.body="敲了三下。船上站起来三个小人。\n我来回数了两遍。票是四号。"
		if marks and entry.day>=5:
			entry["portraits"]=marks
			entry["again"]=again
			if id=="D5-01" and not active:
				entry.body="那条缝只够一只眼睛往外看。\n他们倒是都看见我了。"
		if active:
			if id=="D2-04" and not signal_note.is_empty(): entry.body=signal_note
			var done=f.get("done",{})
			entry["done"]=done.size()
			entry["previous"]=last_receipt(data,definition)
		result.append(entry)
	return result

static func options(c) -> Array:
	var result=[]
	var view=c.public
	var f=view.five_day
	var inventory=c.campaign_inventory
	var peer=c.game.local_player.peer_id
	var stock=inventory.contents()
	for task in c.task_focus.ordered(c):
		var station=Rules.guide_station(f,task)
		if f.event=="D2-03" and task.id=="rollcall" and c.handbook.tracked_event==f.event:
			station=Rules.Forecourt.WITNESSES.get(c.handbook.tracked_place,station)
		var key=c.five_day.physical_key(station) if not station in c.five_day.phone.STATIONS and station!="" else ""
		var needed=Physical.errand_item(str(f.event),str(task.id))
		var gear=""
		var have=false
		if not needed.is_empty():
			have=int(stock.get(needed,0))>0
			gear=inventory.item_title(needed)
		var reserved=int(f.get("holds",{}).get(task.id,{}).get("actor",0)) not in [0,peer]
		var route=key if not task.has("group") and not reserved and c.targets.has(key) and c.handbook.task_uses_route_key(task,key) else ""
		var goal=c.goal_text() if result.is_empty() else Rules.field_action(view,task,peer)
		if not result.is_empty() and c.inquiry.current(view):
			goal=c.inquiry.source_title(f,task,goal)
		var location=""
		if station in c.five_day.phone.STATIONS:
			location={"phone":"手机","phone_shop":"手机商店","phone_map":"手机地图","bedroom_monitor":"卧室监控"}.get(station,"")
		elif is_instance_valid(c.targets.get(key)):
			location=str(c.targets[key].get_meta("title","")).get_slice("/",0)
		var placed=not route.is_empty() and not have and not Physical.loose(view,peer,needed).is_empty()
		result.append({"id":task.id,"placed":placed,"title":str(goal).strip_edges().replace("\n","　"),"route":route,
			"place":location,"phone":station in ["phone","phone_shop","phone_map"],
			"tracked":route!="" and c.handbook.tracked_place==route and c.handbook.tracked_event==f.event,
			"label":gear,"gear":needed,"have":have,"busy":reserved,"choice":task.has("group")})
	preload("res://scripts/campaign/registry_job.gd").add_note(c,result,peer)
	return result

extends RefCounted
## Authored speech only. Identity, rewards and evidence remain in campaign_state.
const RESIDENTS=[
	{
		"greet":"回来了？我早上买的菜还没择完呢。菜篮一直搁右手，换只手总觉得别扭。103 的包裹也往我这儿送，周师傅忙起来顾不上拿。",
		"help":"这水我给楼上送去，他腿脚不方便。你等一下，回礼放这儿了，别空着手走。",
		"repeat":"够了够了，水已经送上去了。你自己也留一点。",
	},
	{
		"greet":"我住 102。平时十九点去上夜班，陈医生来接班我才能回来。进门先换鞋，医院穿过的鞋不往屋里带。你有事就现在说，我还有几分钟。",
		"help":"正缺这些。电池给你，拿回去先试一下。家里也留份急救用品，别全送出来了。",
		"repeat":"收到了，已经补进值班点的急救包。你们自己留好剩下的。",
	},
	{
		"greet":"刚才敲门的是我，两下，听见了吧？我敲完都会报一声，省得吓着人。最近修住户楼的电梯灯，有事到 103 找我。",
		"help":"料对，能用。电梯灯我来收拾，多出来的加固件给你留着，门框上用得着。",
		"repeat":"灯修好了。料别再往我这儿拿，你家门框还得用。",
	},
	{
		"greet":"来拿东西？还是上回那几样？我这儿每天十六点收配送单，缺货会写在柜台上，省得你们白跑。",
		"help":"水放这边。签收联你拿好，上面有时间。再带份吃的，搬这一趟总不能让你饿着。",
		"repeat":"这单结清了，东西也给你了。签收联别弄丢。",
	},
	{
		"greet":"我住 202。平常六点接女儿回来，楼道里吵的多半就是她。你看，钥匙这根红绳也是她非要系的，说爸爸老找不着。",
		"help":"谢谢，真帮上忙了。我给你拿组电池。你有事出去就招呼我，我替你看着楼道。",
		"repeat":"吃的收好了，够这阵子用。电池拿着了吧？别跟我客气。",
	},
	{
		"greet":"早上吵着你没有？我那收音机一到点就报时，听惯了。林护士上夜班，她那几盆花平时我顺手照看。找我就到 203。",
		"help":"有声了，你听。电池钱先欠着，水拿回去。我再听听救援用哪个频道，记下来给你。",
		"repeat":"还响着呢，不用换了。频道我听着，有消息就告诉你。",
	}
]

# Each task has its own hand-in and reminder; no universal NPC reward sentence.
const JOBS={
	"sorting":{"pending":"还差 %s 箱，照面单放，别把门牌看串了。","done":"这下好找了。五块钱和点心，你收着。张阿姨那边也缺个帮手，见着她帮我问一声。","repeat":"这批分完了，钱也结了。谢啦，路上留神。"},
	"cleaning":{"pending":"客厅还剩 %s 处。慢慢来，别搬太猛闪了腰。","done":"哎哟，这下能落脚了。六块钱，水也给你留好了。周师傅那儿有活，你要有空，去 103 问问。","repeat":"屋里干净多了，真不用再收拾。去歇会儿吧。"},
	"repair":{"pending":"还有 %s 处接点没看。工具在屋里，先查接头松不松。","done":"两台都好了，接得挺牢。八块钱，余料也拿着。林护士刚找过人，你去一楼问问她。","repeat":"我试过了，没问题。料和钱都给你了，辛苦。"},
	"plants":{"pending":"窗边还剩 %s 盆。水备好了，不用去接。","done":"都浇了？谢谢。六块钱和急救用品放一起了。许店长还在理货，你顺路过去看看。","repeat":"花照顾好了，我能放心去值班。东西收好。"},
	"stock":{"pending":"还有 %s 箱没理。摆好我才好核数，麻烦你。","done":"货齐了。这是五块钱和电池。202 的小陈也问过有没有人帮忙，你上楼找他就行。","repeat":"这两箱已经入账，报酬结过了。有什么要买的再看。"},
	"tidying":{"pending":"还剩 %s 篮，我自己收着收着又乱了，麻烦你。","done":"终于能走路了。六块钱，吃的也带上。203 老何的收音机不响了，你会弄的话，帮他看看？","repeat":"收好了，孩子回来也有地方玩。谢谢啊。"},
	"radio":{"pending":"还差 %s 处？电池就在机器边上，装好再调一下频道。","done":"对，就是这个台，报时听得清。八块钱和水，拿着。小陈还有袋衣服要洗，你得空去问问。","repeat":"这会儿听得真清楚。报酬给过了，再坐会儿？"},
	"laundry":{"pending":"还有 %s 步没办完。衣服洗好取出来，直接带回给我就行。","done":"都洗好了？太谢谢了。十块钱和急救用品你拿着。寄养点的阿岚也缺人，我跟她提过你。","repeat":"衣服收到了，钱也给了。总算少惦记一件事。"},
	"feeding":{"pending":"还有 %s 个碗没添好。粮和水都备着，别急，小黑会等。","done":"看，它已经认得你了。六块钱和水收好，小黑的领养手续也办好了。以后好好照顾它。","repeat":"小黑已经交给你照顾了。有什么拿不准的，回来问我。"}
}
const CIVIC={
	"hospital":{"pending":"物资要交到药房收货台，别留在走廊。","done":"箱子收到了。八块钱和便携起搏器交给你，队友倒下时能用。","repeat":"这箱已经入柜，补给也领过了，谢谢。"},
	"diner":{"pending":"餐盒在取餐桌，搬到交接架就行，后厨门留出来。","done":"行，餐盒齐了。六块钱，面包拿一个，趁新鲜吃。","repeat":"钱结过了，面包也拿了吧？我先忙这边。"},
	"laundry":{"pending":"入口还有回收袋没进筐，帮我收一下。","done":"门口清爽了。五块钱，另给你包绷带，备着用。","repeat":"这边收好了，谢谢，别再沾一手灰。"},
	"security":{"pending":"两边都得看，一边亮着可不算。看完回来报我。","done":"两侧都亮了？好，我记上。五块钱，这组电池也拿着。","repeat":"巡查记过了，钱和电池已经给你。进出把门带上。"},
	"water":{"pending":"泵旁两个开关都查一下，我要确认两盏灯都转绿。","done":"两盏绿灯，记下了。七块钱和饮水给你，辛苦跑这一趟。","repeat":"巡检结果记好了，今天不用再查。"},
	"abandoned":{"pending":"档案箱在门里，封条别动，搬到门外桌上。","done":"封条好好的，收下了。八块钱和恢复药，你拿走吧。","repeat":"箱子交过了，报酬也给你了。门帮我带上。"},
	"park":{"pending":"长椅边两袋落叶，收到维护箱里。走步道就能过去。","done":"收干净了。五块钱，还有份吃的，带上吧。","repeat":"这块清完了，多谢。走的时候留神花坛边。"},
	"gas":{"pending":"值班台那箱滤芯还得送到仓储点，到了再来找我。","done":"备件入库了。这是七块钱，另给你份维修材料。","repeat":"这批已经收到了，报酬也结清了。"}
}

static func speaker(key: String) -> String:
	return {"phone":"社区值守台","records":"门卫老许","parcel_desk":"驿站小方","register":"接待员","medical":"陈医生","meal":"配餐员","alarm":"入口值守台","pet_keeper":"寄养员 · 阿岚"}.get(key,"")

# NPCs voice the amount they contribute. The neighbourhood covers the rest.
# Bracketed lines are shown with the receipt, never read as character dialogue.
static func offer(job: Dictionary) -> String:
	return job.brief+"\n[社区补贴] +¥%d  ·  合计 ¥%d"%[job.reward-job.tip,job.reward]

static func receipt(line: String,job: Dictionary,item: String) -> String:
	return line+"\n[到账] ¥%d（含社区补贴 ¥%d） · %s ×1"%[job.reward,job.reward-job.tip,item]

static func greeting(key: String,_view: Dictionary) -> String:
	if _view.get("stage","")=="morning":
		var facts=_view.get("evidence",{})
		var resident=preload("res://scripts/campaign/replacement.gd").label(_view)
		if key=="meal":
			if facts.has("morning_bowl"): return "碗还在这儿。录像里那只又是谁端走的？" if facts.has("morning_return") else "圈朝下放。谁来端我都能认出来。"
			if facts.has("morning_stub"): return "票上盖了退印，八点二十二。作废了，不能再领。"
			return "昨晚十二人。看，%s。第十二行，第十三行……我可没写两遍。"%resident
		if key=="alarm":
			if facts.has("morning_bowl") and facts.has("morning_log"): return "%s。八点二十二才画的圈？倒回八点二十，盯着碗底。"%resident
			if facts.has("morning_stub") and facts.has("morning_log"): return "%s。八点二十二退票？看原片，八点二十。票上那是什么？"%resident
			if not facts.has("morning_list"): return "%s 又刷了一次。去配餐口看看，领了几份？"%resident
			return "敲门的说他是陈医生？你去东边门禁上查查，他几点刷的卡。"
	if key.begins_with("neighbor_"):
		var index=int(key.trim_prefix("neighbor_"))
		if index>=0 and index<RESIDENTS.size(): return RESIDENTS[index].greet
	if key.begins_with("convoy_"): return "领队：座前有资料袋，清单副联留在你手里。有哪一项不对，现在就说。"
	return {
		"phone":"社区值守台。你要核对哪一户？先别挂，我替你接通登记的号码。",
		"records":"要查哪条？指给我看。我翻原册，不能光听来人怎么说。",
		"parcel_desk":"取件还是帮忙送件？面单在这儿，先核一下门牌。",
		"pet_keeper":"慢点靠近，让它闻闻你。我叫阿岚，平时在这儿照看它们。",
		"register":"到了就好。清单给我，我们一项项对，你留好副联。",
		"medical":"我是陈医生。先坐下，袖子卷起来。哪里疼就说，别忍着。",
		"meal":"先对一下登记号，热饭在这边。吃完把配餐单收好。",
		"alarm":"入口值守台。报一下位置，发现了什么？",
		"hospital_reception":"搬东西的先往里靠，门口得留给病人。需要帮忙吗？",
		"hospital_pharmacy":"伤口处理过没有？先说要什么，我给你拿。",
		"diner_service":"吃点什么？要是来帮忙，餐盒在取餐桌上。",
		"laundry_service":"衣服送洗，还是来帮着收袋子？门口有点挤，借过一下。",
		"civic_security":"住哪栋？哦，是你。进出有事来这儿找我。",
		"civic_water":"等一下，我把这组读数记完。你来得正好。",
		"civic_abandoned":"找我有事？门里的东西先别动。",
		"civic_park":"从步道过来吧，花坛边不好走。",
		"gas_service":"车别停通道上。来拿备件的？到值班台这儿。"
	}.get(key,"")

extends RefCounted
const STORIES=[
	[1,"社区","槐荫配送恢复日间派送","槐荫社区服务站","今日包裹已陆续到达快递站。请先在配送台核对面单，再按收件门牌送达。送达后以住户签收为准。\n\n需要补给的居民可在社区网购中查看商品、加入团队购物车并结算。配送进度以订单回执为准，重复点击不会加快派送。","messages"],
	[1,"生活","把求助留在邻里之间","槐荫生活编辑部","洗衣、整理和跑腿等社区委托已经开放。接取前请查看任务要求与报酬；接取后，任务所需物品才会出现在对应地点。\n\n手机中的邻里互助会保留进度，并可将目标转到地图。到现场确认情况，比只看一条消息更可靠。","tasks"],
	[2,"社区","登记信息需要结合当天情况核对","社区值守台","住户登记提供姓名、门牌和日常习惯，但临时换班、借用工具和外出安排都可能变化。\n\n遇到与记录不一致的情况，应通过独立来源进一步核验。保安记录、本人解释和邻里证词需要互相印证。不要只根据外貌或单一习惯做决定。","evidence"],
	[2,"生活","领养以后，记得每天照护","公园照护角","宠物需要规律喂食和陪伴。领养后，可从宠物寄养查看当天照护状态及最近的位置。\n\n抚摸、跟随、等待和喂食都需要靠近宠物完成。外出前确认它在安全位置，不要把位置记录当作实时视频。","pets"],
	[3,"公告","明日起可能停电，请准备应急物资","社区值守台","值守台提醒：明日起可能停电。请提前准备电池、饮水和急救用品，并抄下已经核实的值守号码。\n\n公共设施与家庭设备的供电情况可能不同。请在现场检查摄像头底座与备用电源，避免只根据手机图标判断设备能否工作。","shop"],
	[4,"公告","停电期间，监控依赖备用电源","社区设备组","社区已进入停电状态。已安装的摄像头依赖备用电源维持工作，需要在安装座检查或更换电池。\n\n网络服务和设备供电是两件事：手机能打开本地记录，不代表远端摄像头一定在线。请以监控应用中的设备状态和现场检查为准。","terminal"],
	[5,"公告","便利店今日最后收货，请核对储备","槐荫配送","便利店今天为最后一天收货。居民外出前请核对饮水、食物和应急物品，把需要随身带走的物资提前整理好。\n\n网络中断后，新闻只能显示此前下载的内容，无法保证有最新通知。请留意已经核实的值守渠道与现场情况。","inventory"]
]
var phone
var path=""
var cache=[]
var read_ids=[]
var bookmarks=[]
var selected=-1
var category="全部"
var query=""
var rows={}
var last_sync=-1

func sync():
	if phone.c.public.is_empty(): return
	var next="user://phone/"+str(phone.c.public.get("evidence_album",phone.c.public.get("seed",0)))
	if path!=next:
		path=next; cache=[]; read_ids=[]; bookmarks=[]; selected=-1; last_sync=-1; query=""; category="全部"
		if FileAccess.file_exists(path+"/news.json"):
			var data=JSON.parse_string(FileAccess.get_file_as_string(path+"/news.json"))
			if data is Dictionary:
				cache=valid_ids(data.get("cache",[])); read_ids=valid_ids(data.get("read",[])); bookmarks=valid_ids(data.get("bookmarks",[]))
	var day=int(phone.c.public.get("day",1))
	if phone.online() and last_sync!=day:
		for i in STORIES.size():
			if STORIES[i][0]<=day and not i in cache: cache.append(i)
		last_sync=day; save()

func valid_ids(values) -> Array:
	var result=[]
	if not values is Array: return result
	for value in values:
		if not (value is int or value is float) or not is_finite(float(value)): continue
		var id=int(value)
		if value==id and id>=0 and id<STORIES.size() and not id in result: result.append(id)
	return result

func save():
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path+"/news.json",FileAccess.WRITE)
	if file: file.store_string(JSON.stringify({"cache":cache,"read":read_ids,"bookmarks":bookmarks}))

func page():
	sync(); var ui=phone.apps
	ui.heading("槐荫日报","HUAIYIN DAILY  /  社区里的每一天")
	ui.text(phone.c.panel_body,"已同步 · 第 %s 天"%phone.c.public.day if phone.online() else "网络不可用 · 以下为已缓存报道",13,ui.ACCENT)
	if selected>=0 and selected<STORIES.size() and selected in cache:
		var story=STORIES[selected]
		if not selected in read_ids: read_ids.append(selected); save()
		ui.text(phone.c.panel_body,story[2],28); ui.text(phone.c.panel_body,"%s · 第 %s 天 08:00 · %s"%[story[3],story[0],story[1]],13,ui.MUTED)
		ui.text(phone.c.panel_body,story[4],18)
		ui.action(phone.c.panel_body,"已收藏 · 取消" if selected in bookmarks else "收藏报道",func():
			if selected in bookmarks: bookmarks.erase(selected)
			else: bookmarks.append(selected)
			save(); phone.open("news",false))
		ui.action(phone.c.panel_body,"前往"+phone.app_title(story[5]),func(): phone.open(story[5]))
		ui.action(phone.c.panel_body,"返回新闻列表",func(): selected=-1; phone.open("news",false)); return
	ui.tabs(phone.c.panel_body,["全部","公告","社区","生活","收藏"],category,func(value): category=value; phone.open("news",false))
	var search=LineEdit.new(); search.placeholder_text="搜索标题与正文"; search.text=query; search.custom_minimum_size.y=42; phone.c.panel_body.add_child(search)
	rows.clear(); var sorted=cache.duplicate(); sorted.reverse()
	var listing=ui.grid(phone.c.panel_body,410)
	for id in sorted:
		var i=int(id)
		if i<0 or i>=STORIES.size(): continue
		var story=STORIES[i]
		if category=="收藏" and not i in bookmarks or category not in ["全部","收藏",story[1]]: continue
		var card=ui.card(listing); rows[i]=card.get_parent()
		ui.text(card,"%s  /  第 %s 天  %s"%[story[1],story[0],"已读" if i in read_ids else "新报道"],13,ui.ACCENT)
		ui.text(card,story[2],22); ui.text(card,str(story[4]).split("\n")[0].left(62)+"…",15,ui.MUTED)
		ui.action(card,"阅读全文",func(): selected=i; phone.open("news",false))
	var empty=ui.text(phone.c.panel_body,"没有符合条件的报道。",16,ui.MUTED)
	var filter=func(value):
		query=value; var visible_count=0
		for i in rows:
			rows[i].visible=query.is_empty() or (str(STORIES[i][2])+str(STORIES[i][4])).contains(query)
			if rows[i].visible: visible_count+=1
		empty.visible=visible_count==0
	search.text_changed.connect(filter); filter.call(query)

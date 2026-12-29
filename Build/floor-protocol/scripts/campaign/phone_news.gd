extends RefCounted
const STORIES=[
	[1,"社区","代取的包裹，别放门口","槐荫驿站","昨天有两户来找件，门牌没错，收件人没回来，箱子没了。\n\n帮邻居带件的，麻烦问清楚放哪儿。来驿站记得带取件码。","messages"],
	[1,"生活","谁还记得 103 的老周？","槐荫生活编辑部","上回整栋断网，103 的周师傅挨家挨户修到半夜。有人不开门，他就把单子举起来，让人隔着猫眼看。\n\n他说，催什么，等人家打完电话再进。","tasks"],
	[2,"社区","值守台的老号码还能打通","槐荫社区服务站","昨晚有住户问，换班以后是不是连号码也换了。没换。陌生号码来电，挂断，照通讯录里存的号打回来。\n\n有受理号的，记得问接电话的人要后几位。","records"],
	[2,"生活","公园寄养处还开着","公园照护角","雨一直没停，笼子都搬进了里间。想接小家伙回去的，记得带上它吃惯的粮。\n\n要是先回了家，能在手机上翻到上一次照护的地点。","pets"],
	[3,"公告","护士站想借几块干净帆布","社区医院护士站","临时床位又添了一排，担架不够了。有多余的帆布，请单独装好，不要混进用过的床单。自家用得上的，先留着。\n\n来取布的人会带领条。拨总机转护士站，报编号就能查。","records"],
	[4,"公告","东门今天不开","槐荫社区服务站","昨晚最后一批人进了东门，门轨刚清出来。今天别往那边走。要出门补给的，先向值守台问路。\n\n昨夜断过电的，记得看看监控画面角上的时间还走不走。","terminal"],
	[5,"公告","街面配送暂停，请留在室内","槐荫驿站","早班车没发出去。驿站和便利店都暂停接单。收到取件提醒的也请别来，货我们替你保管。\n\n手边留好水、医疗包和能独立供电的收音机。具体哪一批走，等正式频道通知。","inventory"]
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

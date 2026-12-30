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
# Each image is a region of a printed sheet or a still already in the
# neighbourhood. Keep the subscription and the photos local to this save.
const ILLUSTRATIONS=[
	["exchange_night",.5,0.,.5,.5],
	["exchange_night",0.,0.,.5,.5],
	["exchange_night",0.,.5,.5,.5],
	["xiaoman_prints",0.,.5,.333,.5],
	["clinic_linen",.535,0.,.465,1.],
	["river_editions",0.,0.,.5,1.],
	["huaiyin_dawn",0.,0.,1.,1.]
]
var phone
var offset=0
var empty: Label
var edition=0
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

func picture(parent: Control,index: int,height: int):
	var crop=ILLUSTRATIONS[index]
	var region=AtlasTexture.new()
	region.atlas=load("res://assets/fieldwork/%s.png"%crop[0])
	var size=region.atlas.get_size()
	region.region=Rect2(Vector2(crop[1],crop[2])*size+Vector2.ONE,Vector2(crop[3],crop[4])*size-Vector2(2,2))
	region.filter_clip=true
	var image=TextureRect.new()
	image.texture=region
	image.custom_minimum_size.y=height
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)

func page():
	sync()
	var a=phone.apps
	var root=phone.c.panel_body
	rows.clear()
	edition=int(phone.c.public.get("day",1))
	# A restored checkpoint may predate the last issue on this phone.
	var available=cache.filter(func(index): return STORIES[index][0]<=edition)
	if selected in available:
		article(a,root)
		return
	selected=-1
	preload("res://scripts/campaign/broadcast_link.gd").mount(phone)
	if available.is_empty() and not phone.online():
		a.offline()
		return
	var toolbar=a.row(root)
	var index_panel=VBoxContainer.new()
	index_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	toolbar.add_child(index_panel)
	a.tabs(index_panel,["全部","公告","社区","生活","收藏"],category,choose)
	var search=LineEdit.new()
	search.name="NewsSearch"
	search.placeholder_text="搜索标题、来源与正文"
	search.text=query
	a.Glass.search(search)
	search.custom_minimum_size.x=292
	search.size_flags_horizontal=Control.SIZE_SHRINK_END
	search.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	toolbar.add_child(search)
	var listing=GridContainer.new()
	listing.columns=2
	listing.add_theme_constant_override("h_separation",20)
	listing.add_theme_constant_override("v_separation",20)
	root.add_child(listing)
	available.reverse()
	for index in available:
		var story=STORIES[index]
		if category=="收藏" and not index in bookmarks or category not in ["全部","收藏",story[1]]: continue
		var panel=PanelContainer.new()
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel",a.Glass.plate(a.Glass.SURFACE,22,16))
		listing.add_child(panel)
		rows[index]=panel
		var card=VBoxContainer.new()
		card.add_theme_constant_override("separation",14)
		panel.add_child(card)
		picture(card,index,230 if available.size()<=2 else 155)
		var byline=a.row(card)
		a.text(byline,"%s   /   %s   ·   第 %d 天"%[story[1],story[3],story[0]],16,a.MUTED)
		var status=a.text(byline,"已读" if index in read_ids else "新报道",16,a.MUTED if index in read_ids else a.Glass.GREEN)
		status.size_flags_horizontal=Control.SIZE_SHRINK_END
		status.autowrap_mode=TextServer.AUTOWRAP_OFF
		a.text(card,story[2],26)
		var lead=str(story[4]).get_slice("\n",0)
		var copy=a.text(card,lead.left(62)+"…" if lead.length()>62 else lead,18,a.MUTED)
		copy.size_flags_vertical=Control.SIZE_EXPAND_FILL
		copy.add_theme_constant_override("line_spacing",4)
		var links=a.row(card)
		var browse=a.action(links,"阅读全文",detail.bind(index),"next")
		browse.name="ReadNews_"+str(index)
		browse.theme_type_variation=&"PhonePrimary"
		browse.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		bookmark_button(links,index)
	empty=a.text(root,"",18,a.MUTED)
	empty.custom_minimum_size.y=150
	empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	search.text_changed.connect(filter)
	filter(query)

func filter(value: String):
	query=value
	var visible_count=0
	var term=value.strip_edges()
	for i in rows:
		var story=STORIES[i]
		rows[i].visible=term.is_empty() or (str(story[2])+str(story[3])+str(story[4])).containsn(term)
		if rows[i].visible: visible_count+=1
	empty.visible=visible_count==0
	empty.text="没有找到相关报道" if not term.is_empty() else "收藏后，可以在这里重读。" if category=="收藏" else "本期暂无"+category+"报道"
	phone.c.panel_body.get_parent().scroll_vertical=0

func choose(value: String):
	category=value
	offset=0
	back()

func detail(index: int):
	var scroll=phone.c.panel_body.get_parent()
	offset=scroll.scroll_vertical
	selected=index
	scroll.scroll_vertical=0
	phone.open("news",false)

func back():
	selected=-1
	phone.open("news",false)
	phone.c.panel_body.get_parent().set_deferred("scroll_vertical",offset)

func bookmark_button(parent: Control,index: int):
	var saved=index in bookmarks
	var button=phone.apps.action(parent,"已收藏 · 取消" if saved else "收藏报道",bookmark.bind(index),"bookmark")
	button.name="SaveNews_"+str(index)
	button.custom_minimum_size=Vector2(166,48)
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	if saved: button.add_theme_color_override("icon_normal_color",phone.apps.Glass.APRICOT)

func bookmark(index: int):
	if index in bookmarks: bookmarks.erase(index)
	else: bookmarks.append(index)
	save()
	phone.open("news",false)

func article(a,root: Control):
	if not selected in read_ids:
		read_ids.append(selected)
		save()
	var story=STORIES[selected]
	var layout=a.row(root)
	layout.add_theme_constant_override("separation",32)
	var photo=VBoxContainer.new()
	photo.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	photo.size_flags_stretch_ratio=.76
	photo.add_theme_constant_override("separation",14)
	layout.add_child(photo)
	picture(photo,selected,414)
	var copy=VBoxContainer.new()
	copy.add_theme_constant_override("separation",23)
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(copy)
	a.text(copy,"%s   ·   第 %s 天早报   /   %s"%[story[1],story[0],story[3]],18,a.ACCENT)
	a.text(copy,story[2],32)
	copy.add_child(HSeparator.new())
	a.text(copy,story[4],21).add_theme_constant_override("line_spacing",9)
	var links=a.row(copy)
	var title=phone.app_title(story[5])
	if story[5]=="messages": title="巨信"
	if story[5]=="pets": title="宠物寄养"
	a.action(links,"前往"+title,visit.bind(str(story[5])),"next").theme_type_variation=&"PhonePrimary"
	bookmark_button(links,selected)
	a.action(photo,"返回新闻列表",back,"back")

func visit(destination: String):
	if destination=="messages": phone.apps.contact=""
	phone.open(destination)

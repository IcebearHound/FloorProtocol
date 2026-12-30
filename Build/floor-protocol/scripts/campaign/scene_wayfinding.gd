extends "res://scripts/campaign/field_hardware.gd"
## Fixed enamel signs belong to the scene, not the player's compass. The
## glyphs use the same depth test and local transform as the original type.
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const TRANSIT=Color("174780")
const METRO=Color("0b3035")
const CLINIC=Color("143875")
const PORCELAIN=Color("f4f5f0")
const LIMESTONE=Color("efe4cb")
const BRONZE=Color("594432")
const HAZARD=Color("ffba28")
static var finishes={}
const CAPTIONS={
	"槐荫里站·北街入口":"metro","↑地铁检修通道":"metro","↑站厅·出口":"stairs","槐荫里站\n应急集合点":"bus",
	"地下检修间":"tools","备件·工具":"tools","槐荫公寓·住户入口":"apartment","槐荫驿站·收发入口":"parcel",
	"今日营业\n饮水配送/店内收银":"shop","推门·门卫值守":"door","保安值守·遇险求助":"guard","社区宠物照护/阿岚":"dog",
	"槐荫社区医院HUAIYINHOSPITAL":"medical","2F医技·保健":"medical","3F住院·护理":"bed","3F住院部":"bed","3F康复病区":"bed","楼梯STAIRS":"stairs",
	"11—12床":"bed","13—15床":"bed","16—18床":"bed","康复训练室":"medical",
	"采血·检验":"medical","201中医科":"medical","203妇幼保健":"medical","中医·理疗":"medical","心电·B超":"medical","妇幼·建档":"medical",
	"楼梯/STAIRS":"stairs","槐荫公寓\n电梯·楼梯↑":"lift","饮水点/WATER\n请节约用水":"water",
	"西寝室":"bed","东寝室":"bed","公共餐厅":"meal","接待登记":"register","医务检查":"medical",
	"07/西寝室":"bed","07/东寝室":"bed","静默更衣柜":"lock","出楼档案":"archive",
	"07/夜班接待":"register","07/来访登记":"register","收款窗口":"payment","↑便利店20m":"shop",
	"←黄线核验区":"register","登车←":"metro","登车↑":"metro","检修区/07":"tools",
	"01/接待登记":"register","02/医务检查":"medical","03/集中配餐":"meal","医务门禁/独立记录":"lock",
	"电梯前厅":"lift","员工通道":"route","夜班接待":"register","安保值守室":"guard","员工休息室":"bed","设备仓":"parcel",
	"八角观察厅":"cctv","授权档案室":"archive","身份待核验室":"person","备用配电室":"power","医务冷链室":"medical",
	"废弃办公区":"archive","隔离病区":"bed","密集档案库":"archive","循环泵房":"water","夜间来访登记":"register",
	"06医务室":"medical","07休息室":"bed","08设备间":"tools","末班车/南出口":"metro"
}
# Left and right as seen from inside the compound. Each reverse face
# identifies the entrance rather than sending the player back out.
const GATES={
	"G-N":["NORTH GATE",0.,["laundry","洗衣店","Laundry"],["metro","地铁站","Metro"]],
	"G-S":["SOUTH GATE",PI,["bus","公交站","Bus Stop"],["parcel","槐荫驿站","Parcel Station"]],
	"G-W":["WEST GATE",0.,["fuel","加油站","Filling Station"],["medical","社区医院","Hospital"]],
	"G-E":["EAST GATE",PI,["camp","房车营地","RV Park"],["park","街角公园","Park"]]
}

# A little diffuse fill on printed faces keeps dark ink legible in shadow.
# A sign must never recolour the steelwork sharing its original material.
static func finish(tint: Color) -> StandardMaterial3D:
	if not finishes.has(tint):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=tint
		mat.roughness=.51
		mat.metallic_specular=.24
		mat.emission_enabled=true
		mat.emission=tint
		mat.emission_energy_multiplier=.38
		finishes[tint]=mat
	return finishes[tint]

static func enamel(parent: Node3D,at: Vector3,size: Vector3,tint: Color) -> MeshInstance3D:
	return panel_mesh(parent,at,size,finish(tint))

static func emblem(parent: Node3D,at: Vector3,kind: String,height: float,tint: Color) -> Sprite3D:
	var mark=Sprite3D.new()
	mark.name="WayfindingIcon"
	mark.texture=Signs.icon(kind)
	mark.pixel_size=height/mark.texture.get_width()
	mark.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.modulate=tint
	mark.position=at
	mark.double_sided=false
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mark)
	return mark

static func letter(label: Label3D):
	if label.has_node("WayfindingIcon") or not label.font: return
	var text=label.text.replace(" ","").strip_edges()
	var kind=CAPTIONS.get(text,"")
	if text.ends_with("电梯/LIFT"): kind="lift"
	elif text.ends_with("/槐荫公寓") or text.begins_with("楼层索引/"): kind="apartment"
	elif text.begins_with("病房") or text.begins_with("留观室"): kind="bed"
	elif text.begins_with("诊室") or text.begins_with("检查室") or text.begins_with("换药室") or text.begins_with("处置室"): kind="medical"
	elif label.name=="Lettering" and text.length()==3 and text.is_valid_int(): kind="door"
	elif label.name=="Lettering" and ("楼梯" in text or "F→" in text or "下楼" in text): kind="stairs"
	if kind.is_empty(): return
	# Keep the overall width fixed: door numbers and the lift fascia are
	# mounted in narrow frames. Never move a physical target or its parent.
	var width=label.font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,label.font_size).x
	var side=label.font_size*1.15
	var reserved=side*1.26
	if width<=0: return
	if text=="槐荫里站·北街入口": label.pixel_size*=1.32
	elif text in ["2F医技·保健","3F住院·护理","3F住院部","3F康复病区","楼梯STAIRS"]: label.pixel_size*=1.26
	elif kind in ["medical","bed"] and label.get_parent().has_node("Backing"): label.pixel_size*=1.08
	elif text in ["西寝室","东寝室","公共餐厅","接待登记","医务检查","03/集中配餐"]: label.pixel_size*=1.12
	elif text in ["←黄线核验区","登车←","登车↑","检修区/07","07/西寝室","07/东寝室","收款窗口"]: label.pixel_size*=.97
	elif label.name=="Lettering" and text.is_valid_int():
		# The brass room-number tiles have room either side of the digits.
		label.pixel_size*=.86
	else: label.pixel_size*=width/(width+reserved)
	label.offset.x+=reserved*.5
	var mark=emblem(label,Vector3(-(width+reserved-side)*.5*label.pixel_size,0,.001),kind,side*label.pixel_size,label.modulate)
	mark.shaded=label.shaded
	mark.layers=label.layers
	mark.visibility_range_end=label.visibility_range_end

# Prepared streets and live builds use the same backing nodes. Wrap the
# lower trim around the metal, including plates mounted across the Z axis.
static func reface(label: Label3D,backing: String,base: Color,ink: Color,stripe: Color=Color.TRANSPARENT):
	var panel=label.get_parent().get_node_or_null(backing) as MeshInstance3D
	if not panel: return
	panel.material_override=finish(base)
	label.modulate=ink
	label.outline_size=0
	label.shaded=false
	if stripe.a>0:
		var size=panel.get_aabb().size
		var band=enamel(panel,Vector3(0,-size.y*.439,0),Vector3(size.x+.003,size.y*.085,size.z+.003),stripe)
		band.layers=panel.layers
		band.visibility_range_end=panel.visibility_range_end
	if backing=="StationSignPanel":
		Street.assembly(panel)
		Street.landmark(label)

static func street(map: Node3D):
	if map.has_meta("street_signs") or map.get_meta("layout_revision","")!="huaiyin-v6": return
	map.set_meta("street_signs",true)
	var hospital=map.get_node_or_null("Buildings/B01/HospitalUpper")
	for label in map.find_children("*","Label3D",true,false):
		# Hand-set plates already fit their type and pictograms to the hardware.
		if label.has_meta("fitted_enamel"): continue
		var holder=label.get_parent()
		if hospital and hospital.is_ancestor_of(label):
			reface(label,"Backing",PORCELAIN,CLINIC,Color("2868b0"))
		elif holder.name=="MetroLayoutStudy":
			if label.name=="StationName": reface(label,"StationSignPanel",METRO,Color.WHITE,GOLD)
			elif label.name in ["ServiceSign","ConcourseSign"]: reface(label,str(label.name)+"Panel",INK,Color.WHITE,GOLD)
		elif holder.name=="BoardingStop" and label.name=="StationName":
			reface(label,"StationNameplate",TRANSIT,Color.WHITE,GOLD)
		elif holder.name=="PostalEntrance":
			reface(label,"ParcelSign",LIMESTONE,Color("422811"),Color("e76418"))
		elif holder.name=="SideEntrySign":
			reface(label,"HelpSign",Color("244571"),Color.WHITE)
		elif holder.name=="EnamelSign" and label.name=="Lettering":
			reface(label,"Plate",Color("45342b"),PAPER)
		letter(label)
		if holder.name in ["PostalEntrance","SideEntrySign"]:
			Street.assembly(holder)

static func passage(parent: Node3D,at: Vector3,width: float,metro: bool) -> Node3D:
	# Two fixed lintels straddle the moving grille. Only the approach face
	# names the onward direction; from the far side this is a return sign.
	var sign=new()
	sign.name="PassageDirectory"
	parent.add_child(sign)
	sign.position=at
	if not metro: sign.rotation.y=PI
	for side in [-1,1]:
		var face=sign.mount(sign,Vector3(0,0,.29*side),PI if side<0 else 0.)
		sign.plate(face,Vector3.ZERO,Vector3(width,.095,.105),CAST)
		sign.plate(face,Vector3(0,0,.059),Vector3(2.20,.434,.072),TRIM)
		enamel(face,Vector3(0,0,.096),Vector3(2.16,.40,.012),TRANSIT if metro else HAZARD)
		var words="地铁方向 · 分隔闸" if metro else "市政方向 · 隔离栅"
		if side<0: words="地铁分隔闸" if metro else "市政隔离栅"
		var icon_x=-.78 if side>0 else -.59
		if metro:
			enamel(face,Vector3(icon_x,0,.105),Vector3(.36,.396,.006),GOLD)
		else:
			for end in [-1,1]:
				for i in 3:
					enamel(face,Vector3(end*(.982+.019*i),-.122+.122*i,.105),Vector3(.109,.063,.006),INK).rotation.z=.39
		emblem(face,Vector3(icon_x,0,.111),"metro" if metro else "gate",.292,INK)
		# Leave a clear margin on both sides of the municipal warning hatches.
		var text_x=.202 if metro else .151
		sign.print_on(face,Vector3(text_x if side>0 else .112,0,.108),words,.182 if metro else .174,Color.WHITE if metro else INK)
	return sign

static func gate(post: Node3D,key: String,side: int):
	var row=GATES[key]
	var sign=new()
	sign.name="StreetDirectory"
	post.add_child(sign)
	sign.rotation.y=row[1]
	var left=side<0 if row[1]==0. else side>0
	sign.directory(key,left,row[2] if left else row[3])
	Street.assembly(sign)

func directory(key: String,left: bool,place: Array):
	# Separate the permanent property plaque from the replaceable direction
	# blade. Both clamp to the fixed post, clear of the moving gate.
	plate(self,Vector3(0,1.54,0),Vector3(.106,2.,.106),CAST)
	for y in [.65,1.47,2.27]:
		plate(self,Vector3(0,y,0),Vector3(.142,.062,.14),TRIM)
	var plaque=mount(self,Vector3(0,2.47,0))
	plate(plaque,Vector3.ZERO,Vector3(2.04,.352,.11),TRIM)
	enamel(plaque,Vector3.ZERO,Vector3(2.014,.326,.118),BRONZE)
	for side in [-1,1]:
		plate(plaque,Vector3(.944*side,0,0),Vector3(.028,.028,.134),TRIM)
	print_on(plaque,Vector3(-.44,0,.064),"槐荫里  "+Signs.GATES[key],.169)
	print_on(plaque,Vector3(.493,0,.064),GATES[key][0],.13,Color("eac696"))
	var back=mount(plaque,Vector3(0,0,-.064),PI)
	print_on(back,Vector3.ZERO,"槐  荫  里     /     HUAIYINLI",.154)

	var blade=mount(self,Vector3(0,1.91,0))
	plate(blade,Vector3.ZERO,Vector3(2.29,.664,.11),TRIM)
	var front=mount(blade,Vector3(0,0,.059))
	var dir=-1 if left else 1
	var transit=place[0] in ["metro","bus"]
	var base=LIMESTONE
	var ink=INK
	var accent=Color("853c20")
	var cap=INK
	if transit:
		base=TRANSIT
		ink=Color.WHITE
		accent=Color.WHITE
		enamel(front,Vector3(-.255*dir,-.278,.009),Vector3(1.74,.027,.005),GOLD)
	elif place[0]=="medical":
		base=PORCELAIN
		ink=CLINIC
		accent=CLINIC
		cap=CLINIC
	elif place[0] in ["camp","park"]:
		base=Color("e6d1a8")
		accent=BRONZE
		cap=BRONZE
	enamel(front,Vector3(-.256*dir,0,0),Vector3(1.752,.634,.012),base)
	enamel(front,Vector3(.877*dir,0,0),Vector3(.51,.634,.012),cap)
	var arrow=emblem(front,Vector3(.877*dir,0,.014),"arrow",.399,GOLD)
	arrow.flip_h=left
	emblem(front,Vector3(-.847*dir,0,.014),place[0],.388,accent)
	print_on(front,Vector3(0,.082,.014),place[1],.261,ink)
	print_on(front,Vector3(0,-.167,.014),place[2],.132,ink)

	var reverse=mount(blade,Vector3(0,0,-.059),PI)
	enamel(reverse,Vector3.ZERO,Vector3(2.26,.634,.012),LIMESTONE)
	enamel(reverse,Vector3(-.261,0,.009),Vector3(.016,.421,.005),BRONZE)
	emblem(reverse,Vector3(-.64,0,.014),"gate",.41,BRONZE)
	print_on(reverse,Vector3(.331,.084,.014),Signs.GATES[key],.277,INK)
	print_on(reverse,Vector3(.331,-.173,.014),GATES[key][0],.143,BRONZE)

extends RefCounted
## The four small prints can be found in any order. Only unfolding one
## commits it to this run. A purchase or a new save format is not required.
const NAME="carbon:"
const SITES={
	"shop":[0,"排在前面的人","便利店","我在队尾。前面那人的领口也没翻好。我伸手理了理，他也动了。"],
	"diner_service":[1,"对面的座位","邻里餐馆","两碗饭，两双筷子。对面那双筷子也摆在我的右手边。"],
	"hospital_pharmacy":[2,"第二条腕带","医院药房","我把两条腕带的条码叠在灯下。每一根黑线都对上了。"],
	"gas_service":[3,"后座","加油站","出租车空着。后视镜里还有一位乘客。"]
}
const STAFF={
	"diner_service":["餐厅老板","你也要两双筷子？","还有谁要了两双？","刚才那桌。客人走了，我去收碗。对面那碗饭还在往下塌。","那双筷子怎么摆反了？","我摆正过三回。你走到桌子对面去，它又在你右手边。"],
	"hospital_pharmacy":["药师陈姐","手伸一下。怪了，刚才给你扣的腕带呢？","我今天没来过。","那你看看票背面。我给两个人打的腕带，怎么只扣了一个人的钱？","两条都是我的号？","别把第二条剪了。上次我刚下剪子，那人手腕上就多了一圈红印。"],
	"gas_service":["加油站值班员","你是来找刚才那辆车的？","什么车？","一辆空出租。司机说带你来的，还让我叫你下车。","后座那个人呢？","我拉开门，座上没人。合上门，再看镜子……他坐到我这边来了。"]
}

static func seen(view: Dictionary,key: String) -> bool:
	return view.get("evidence",{}).has(NAME+key)

static func file(s,key: String):
	var row=SITES[key]
	s.fact(NAME+key,row[1]+" · "+row[2]+"小票",row[3])

static func print_for(key: String) -> AtlasTexture:
	var sheet: Texture2D=load("res://assets/fieldwork/carbon_copy.png")
	var dim=sheet.get_size()*.5
	var i=int(SITES[key][0])
	var out=AtlasTexture.new()
	out.atlas=sheet
	out.region=Rect2(dim*Vector2(i%2,i/2),dim).grow(-2.)
	out.filter_clip=true
	return out

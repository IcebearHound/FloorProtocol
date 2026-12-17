extends RefCounted
## All settings rows use this original, consistently drawn glyph family.
const SHEET=preload("res://assets/ui/community_os/settings-icons.svg")
const SPECS={
	"槐荫居民":[0,"5856d6"],"网络与连接":[1,"0a84ff"],"Wi-Fi":[1,"0a84ff"],"House Wi-Fi":[1,"0a84ff"],
	"电池":[2,"30d158"],"显示与亮度":[3,"0a84ff"],"声音":[4,"ff375f"],"操作与辅助":[19,"5856d6"],"点按切换奔跑":[19,"ff9f0a"],"通用":[6,"636366"],
	"飞行模式":[7,"ff9f0a"],"蜂窝数据":[8,"30d158"],"低电量模式":[9,"30d158"],"勿扰模式":[10,"5856d6"],
	"屏幕亮度":[3,"0a84ff"],"游戏亮度":[11,"0a84ff"],"画质":[12,"5856d6"],"街区阴影":[13,"636366"],"恐怖画面滤镜":[13,"5856d6"],
	"播放背景音乐":[4,"ff375f"],"主音量":[14,"ff375f"],"背景音乐":[4,"ff375f"],"环境与动作":[15,"ff9f0a"],"界面音效":[17,"ff375f"],"对话与配音":[18,"5856d6"],
	"鼠标灵敏度":[5,"0a84ff"],"反转纵轴":[5,"bf5af2"],"垂直视野":[3,"32ade6"],"镜头起伏":[19,"5856d6"],"关于本机":[20,"636366"],"名称":[0,"5856d6"],"系统版本号":[22,"636366"],"游戏版本":[22,"636366"],"机型":[21,"636366"],
	"床头或餐桌无线充电":[23,"30d158"],"充电宝":[2,"30d158"]
}
static var textures={}
static func icon(title: String) -> Texture2D:
	if title in ["密码与安全","设备密码","更改密码","人脸识别","录入人脸","重新录入人脸","删除人脸"]:
		var key="face" if title.contains("人脸") else "security"
		if not textures.has(key):
			var strokes='<path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5M8 9v2M16 9v2M12 11v3h-2M8 15q4 4 8 0"/>' if key=="face" else '<rect x="5" y="10" width="14" height="11" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 15v2"/>'
			var mark=Image.new(); mark.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><g fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'+strokes+'</g></svg>')
			textures[key]=ImageTexture.create_from_image(mark)
		return textures[key]
	var index=int(SPECS.get(title,[6,"636366"])[0])
	if not textures.has(index):
		var atlas=AtlasTexture.new(); atlas.atlas=SHEET; atlas.region=Rect2(0,index*24,24,24); textures[index]=atlas
	return textures[index]
static func color(title: String) -> Color:
	if title in ["密码与安全","设备密码","更改密码","人脸识别","录入人脸","重新录入人脸","删除人脸"]: return Color("0a84ff")
	return Color(SPECS.get(title,[6,"636366"])[1])

extends RefCounted
## Front elevations of commissioned signs (source rectangles in pixels).
## Fractional UVs are set on a fresh material, never on the source atlas.
const BRAND=preload("res://assets/dealership/brand.webp")
const IDENTITY=preload("res://assets/dealership/identity.webp")
const DIRECTORY=preload("res://assets/dealership/directory.webp")
const COURT=preload("res://assets/dealership/forecourt.webp")
const WEST=preload("res://assets/dealership/west_court.webp")
const GUIDE=preload("res://assets/dealership/directions.webp")
const PRICES=[
	preload("res://assets/dealership/signature_prices.webp"),
	preload("res://assets/dealership/touring_prices.webp"),
	preload("res://assets/dealership/executive_prices.webp"),
	preload("res://assets/dealership/sport_prices.webp")
]
const EDITION={
	"elva":[0,29800],"jade":[1,29800],"motorcycle":[2,6899],
	"bwcklomp":[4,8880],"bwckoerier":[5,10680],"bwcdiligence":[6,12800],"bwc360":[7,16980],
	"bwchoogland":[8,18200],"bwccommissaris":[9,21800],"frackhearth":[10,13980],"frackhomestead":[11,18600],
	"frackstampede":[12,21980],"spagattialfresco":[13,25900],"spagattivongola":[14,32980],"spagattishu":[15,36900]
}
const SIGNS={
	"CourtLeft":[WEST,Rect2(18,28,1781,254)],"CourtRight":[WEST,Rect2(18,302,1781,252)],
	"Collection":[WEST,Rect2(18,577,1781,251)],
	"Entrance":[IDENTITY,Rect2(3,47,1530,214)],"DeskTitle":[IDENTITY,Rect2(3,285,1530,216)],
	"Nameplate":[IDENTITY,Rect2(3,524,1530,216)],"TeaBar":[IDENTITY,Rect2(3,763,1530,216)],
	"Up2":[DIRECTORY,Rect2(5,29,759,317)],"Up3":[DIRECTORY,Rect2(772,29,759,317)],
	"Return":[DIRECTORY,Rect2(5,356,759,308)],"Colour":[DIRECTORY,Rect2(772,356,759,308)],
	"Gallery2":[DIRECTORY,Rect2(5,673,759,323)],"Gallery3":[DIRECTORY,Rect2(772,673,759,323)],
	"Pickup":[GUIDE,Rect2(10,8,611,1226)],"Levels":[GUIDE,Rect2(633,8,611,1226)],
	"Tower":[COURT,Rect2(15,15,445,985)],"Bay1":[COURT,Rect2(468,18,1053,243)],
	"Bay2":[COURT,Rect2(468,267,1053,242)],"Bay3":[COURT,Rect2(468,515,1053,233)],
	"Bay4":[COURT,Rect2(468,753,1053,241)],
	"Arc":[BRAND,Rect2(0,0,1942,809)],"Wordmark":[BRAND,Rect2(193,318,1558,215)]
}

static func art(key: String) -> Array:
	if SIGNS.has(key): return SIGNS[key]
	var index=int(EDITION[key][0]) if key!="Maison" else 3
	var frame=Rect2(3+(index%2)*768,48 if index%4<2 else 528,762,430)
	return [PRICES[index/4],frame]

static func lit(key: String) -> StandardMaterial3D:
	var original=art(key)
	var span=original[0].get_size()
	var frame=original[1]
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=original[0]
	mat.uv1_scale=Vector3(frame.size.x/span.x,frame.size.y/span.y,1.)
	mat.uv1_offset=Vector3(frame.position.x/span.x,frame.position.y/span.y,0.)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("e8ece9")
	return mat

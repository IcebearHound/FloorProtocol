extends RefCounted
## +X is the rail face; the other side names the NEXT destination, never
## the room behind the reader. The small 通往 is printed only on the exit.
const PLATES={
	"elevator":["电梯前厅","lift"],"reception":["夜班接待","register"],
	"security":["安保值守室","guard"],"lounge":["员工休息室","bed"],
	"supply":["设备仓","parcel"],"hub":["八角观察厅","cctv"],
	"archive":["授权档案室","archive"],"holding":["身份待核验室","person"],
	"power":["备用配电室","power"],"medical":["医务冷链室","medical"],
	"office":["废弃办公区","archive"],"ward":["隔离病区","bed"],
	"dense":["密集档案库","archive"],"pump":["循环泵房","water"],
	"arrival":["谨防尾随","person"],"away":["通　往","route"],
}
const ONWARD={
	"entry_side":"lounge","entry":"reception","screening":"hub","reception":"hub","reception_back":"archive",
	"security":"reception","security_back":"power","supply_link":"supply","lounge":"elevator",
	"supply":"security","supply_back":"power","hub_west":"archive","hub_east":"power","hub_north":"medical",
	"archive":"hub","archive_back":"office","archive_service":"holding","holding":"archive",
	"power":"hub","power_south":"security","power_service":"supply",
	"medical":"hub","medical_east":"ward","medical_north":"pump",
	"office":"archive","office_east":"medical","office_north":"dense",
	"ward":"medical","ward_back":"pump","dense":"office","dense_back":"pump",
	"pump":"dense","pump_east":"ward","pump_south":"medical",
	"staff":"lounge","custody":"holding","sterile":"medical","dispatch":"pump"
}

static func faces(portal: Dictionary) -> Vector2:
	var ids=PLATES.keys()
	var next=ONWARD.get(str(portal.key).trim_prefix("door_"),"")
	return Vector2(ids.find(portal.zone),ids.find(next))

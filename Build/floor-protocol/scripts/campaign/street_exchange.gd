extends RefCounted
## Quotes are a function of the campaign seed and simulation clock. The host
## matches orders even when the handset is closed. Prices and costs are fen.
const Cash=preload("res://scripts/campaign/phone_accounts.gd")
const TAPE={
	"612":["六一二零售",1280,0.45],
	"207":["西环动力",3650,1.0],
	"101":["槐荫置业",843,0.72],
	"907":["深井科技",6240,1.65]
}
const INTERVAL=5
const KINDS=["市价买","市价卖","限价买","限价卖","止损卖","突破买"]
const LIMIT=12
static func tick(d: Dictionary) -> int:
	return floori(float(d.get("total_time",0))/INTERVAL)

static func price(seed_value: int,code: String,n: int) -> int:
	var stock=TAPE[code]
	var phase=float((seed_value%7919)+int(code))*0.17
	var common=sin(n*.067+seed_value%97)*.035
	var trend=sin(n*.093+phase)*.092+sin(n*.27-phase)*.038
	var ripple=sin(n*.76+phase)*.014+sin(n*2.14+phase)*.009
	return roundi(stock[1]*(1.+common+stock[2]*(trend+ripple)))

static func quote(d: Dictionary,code: String) -> int:
	return price(int(d.seed),code,tick(d))

static func position(a: Dictionary,code: String) -> Dictionary:
	return a.get("stocks",{}).get(code,{"shares":0,"cost":0})

static func shares(a: Dictionary,code: String) -> int:
	return int(position(a,code).shares)

static func fill(d: Dictionary,token: String,code: String,buy: bool,qty: int,mark: int) -> String:
	var a=Cash.ensure(d,token)
	var pos=position(a,code)
	var held=int(pos.shares)
	if qty<=0 or (not buy and qty>held): return "可卖股数不足"
	var gross=qty*mark
	var title=("买入 " if buy else "卖出 ")+TAPE[code][0]+" ×"+str(qty)+" @ "+Cash.money(mark)
	if not Cash.credit(d,token,-gross if buy else gross,title): return "可用零钱不足或钱包已满"
	if not a.has("stocks"): a.stocks={}
	var next=held+qty if buy else held-qty
	var basis=gross if buy else roundi(float(pos.cost)*qty/held)
	if not buy: a["realized"]=int(a.get("realized",0))+gross-basis
	if next==0: a.stocks.erase(code)
	else: a.stocks[code]={"shares":next,"cost":int(pos.cost)+(basis if buy else -basis)}
	return ""

static func triggered(order: Dictionary,mark: int) -> bool:
	return mark<=int(order.limit) if order.kind in ["限价买","止损卖"] else mark>=int(order.limit)

static func trade(d: Dictionary,token: String,args: PackedStringArray) -> String:
	var a=Cash.ensure(d,token)
	if not a.has("orders"): a.orders=[]
	if args.size()==2 and args[0]=="撤单":
		for row in a.orders:
			if str(int(row.id))==args[1]:
				a.orders.erase(row)
				return "已撤单"
		return "委托已结束"
	if args.size()!=4 or not TAPE.has(args[1]): return ""
	var kind=args[0]; var code=args[1]
	if not args[2].is_valid_int() or args[2].length()>6 or not args[3].is_valid_int() or args[3].length()>8: return "请检查数量和价格"
	var qty=int(args[2]); var limit=int(args[3])
	var mark=quote(d,code)
	if kind=="一键买":
		qty=mini(50000,int(a.cents))/mark
		kind="市价买"
	elif kind=="清仓":
		qty=shares(a,code)
		kind="市价卖"
	if not kind in KINDS or qty<=0 or qty>999999: return "没有可交易的股数"
	var buy=kind.ends_with("买")
	if not buy and shares(a,code)<qty: return "持仓不足"
	if not kind.begins_with("市价"):
		if limit<=0 or limit>999999: return "请输入有效触发价"
		var order={"kind":kind,"code":code,"qty":qty,"limit":limit,"id":int(a.get("ticket",0))+1}
		if not triggered(order,mark):
			if a.orders.size()>=LIMIT: return "最多同时挂 12 笔，可先撤单"
			a.ticket=order.id
			a.orders.append(order)
			return "已挂单 · 到价按市价撮合"
	var error=fill(d,token,code,buy,qty,mark)
	return error if not error.is_empty() else "%s %d 股 · 成交价 %s"%[kind,qty,Cash.money(mark)]

static func match_orders(d: Dictionary,token: String) -> String:
	var a=d.personal_wallets[token]
	var messages=[]
	for order in a.get("orders",[]).duplicate():
		var mark=quote(d,order.code)
		if not triggered(order,mark): continue
		var error=fill(d,token,order.code,order.kind.ends_with("买"),int(order.qty),mark)
		a.orders.erase(order)
		messages.append(TAPE[order.code][0]+" "+order.kind+(" · 已成交" if error.is_empty() else "已撤 · "+error))
	if messages.is_empty(): return ""
	a["last_fill"]="；".join(messages)
	return a.last_fill

static func valid(a: Dictionary) -> bool:
	if not a.get("stocks",{}) is Dictionary or not a.get("orders",[]) is Array or a.get("orders",[]).size()>LIMIT: return false
	if not Cash.integer(a.get("ticket",0)) or not Cash.integer(a.get("realized",0)) or not a.get("last_fill","") is String: return false
	for key in a.get("stocks",{}):
		var p=a.stocks[key]
		if not TAPE.has(key) or not p is Dictionary: return false
		for field in ["shares","cost"]:
			if not Cash.integer(p.get(field)) or p[field]<=0 or p[field]>10000000000: return false
	var ids=[]
	for row in a.get("orders",[]):
		if not row is Dictionary or not TAPE.has(row.get("code")) or row.get("kind") not in KINDS.slice(2): return false
		for field in ["qty","limit","id"]:
			if not Cash.integer(row.get(field)) or row[field]<=0 or row[field]>999999: return false
		if row.id in ids or row.id>a.get("ticket",0): return false
		ids.append(row.id)
	return true

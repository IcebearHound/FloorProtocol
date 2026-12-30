extends RefCounted
## Host-only. Shared collateral can be pledged once; the borrower's wallet
## carries the debt and pays one entry fee, regardless of the lien count.
const Cash=preload("res://scripts/campaign/phone_accounts.gd")
const Market=preload("res://scripts/campaign/street_exchange.gd")
const Fleet=preload("res://scripts/campaign/watch_round.gd")
const AutoSales=preload("res://scripts/campaign/arc_catalog.gd")
const LOANS={"credit":100000,"home":2000000,"board":50000,"motorcycle":420000}
const ENTRY=5000
const LIFETIME=300
var indoors={}
var generation=-1
var last_second=-1

static func principal(asset: String) -> int:
	return LOANS.get(Fleet.kind(asset),0)

static func title(asset: String) -> String:
	if asset=="credit": return "信用借款"
	if asset=="home": return "住宅抵押"
	return Fleet.label(asset)+"抵押"

static func secured(a: Dictionary) -> bool:
	for asset in a.get("loans",{}):
		if asset!="credit": return true
	return false

static func pledged(d: Dictionary) -> Array:
	var result=[]
	for wallet in d.get("personal_wallets",{}).values():
		for asset in wallet.get("loans",{}):
			if asset!="credit": result.append(asset)
	return result

static func assets(d: Dictionary,a: Dictionary) -> Array:
	var available=["credit","home"]
	for key in d.get("watch_round",{}):
		if not LOANS.has(Fleet.kind(key)) or AutoSales.owed(a,key): continue
		if not d.watch_round[key].get("private",false) or key in a.get("garage",[]): available.append(key)
	return available

static func loan(d: Dictionary,token: String,mode: String,asset: String) -> String:
	var a=Cash.ensure(d,token)
	if not a.has("loans"): a.loans={}
	if mode=="repay":
		if not a.loans.has(asset): return "这笔借款已结清"
		var due=int(a.loans[asset])
		if not Cash.credit(d,token,-due,"还清 · "+title(asset)): return "零钱不足，还需 "+Cash.money(due-int(a.cents))
		a.loans.erase(asset)
		return title(asset)+"已结清"
	if mode!="borrow" or asset not in assets(d,a): return "抵押物不可用"
	if a.loans.has(asset) or asset in pledged(d): return "已有借款，请先结清"
	var amount=principal(asset)
	if not Cash.credit(d,token,amount,title(asset)): return "未能放款"
	a.loans[asset]=amount
	return title(asset)+"到账 "+Cash.money(amount)

static func charge_entry(d: Dictionary,token: String) -> String:
	var a=Cash.ensure(d,token)
	if not secured(a): return ""
	var paid=mini(ENTRY,int(a.cents))
	if paid>0 and not Cash.credit(d,token,-paid,"抵押期间 · 回家"): return ""
	if paid<ENTRY:
		for asset in a.loans:
			if asset!="credit":
				a.loans[asset]+=ENTRY-paid
				break
		return "回家费 ¥50 · "+Cash.money(ENTRY-paid)+" 计入抵押欠款"
	return "抵押期间回家 −¥50"

static func amount(text: String) -> int:
	var parts=text.strip_edges().split(".")
	if parts.size()>2 or parts[0].length()>7 or (parts.size()==2 and parts[1].length()>2): return 0
	for piece in parts:
		if piece.is_empty() or not piece.is_valid_int() or piece.left(1) in ["+","-"]: return 0
	return int(parts[0])*100+(int((parts[1]+"00").left(2)) if parts.size()==2 else 0)

static func send(banker,id: int,target: int,total: int) -> String:
	var d=banker.c.model.data
	var sender=banker.token(id)
	var group=target==0
	var recipients=[]
	for peer in banker.c.game.players:
		var who=banker.token(peer)
		if peer==id or who==sender or who.is_empty() or who in recipients: continue
		if group or peer==target: recipients.append(who)
	if recipients.is_empty(): return "没有可领取的队友"
	if total<recipients.size() or total>100000000: return "每人至少需要 0.01 元"
	if not d.has("gifts"): d.gifts=[]
	if d.gifts.size()>=64: return "等待其他红包领取或退回后再发"
	var dest="队伍群聊" if group else banker.player_name(target)
	if not Cash.credit(d,sender,-total,"发红包 · "+dest): return "零钱不足"
	d["gift_serial"]=int(d.get("gift_serial",0))+1
	var shares={}
	var left=total
	for i in recipients.size():
		var remaining=recipients.size()-i
		var part=left if remaining==1 else randi_range(1,mini(left-remaining+1,2*left/remaining))
		shares[recipients[i]]=part
		left-=part
	d.gifts.append({"id":d.gift_serial,"from":sender,"name":banker.player_name(id),"group":group,
		"dest":dest,"total":total,"shares":shares,"expires":d.total_time+LIFETIME})
	for peer in banker.c.game.players:
		if shares.has(banker.token(peer)): banker.c.send_message(peer,banker.player_name(id)+" 发来"+("群红包" if group else "私聊红包")+"，到巨信拆开。")
	return "已发出 "+Cash.money(total)+" · "+dest

static func unpack(d: Dictionary,token: String,key: String) -> String:
	for gift in d.get("gifts",[]):
		if str(int(gift.id))!=key or gift.expires<=d.total_time: continue
		var take=int(gift.shares.get(token,0))
		if take<=0: return "没有待领取的份额"
		if not Cash.credit(d,token,take,"收到红包 · "+gift.name): return "红包未入账，请稍后再试"
		gift.shares[token]=0
		return "拆到 "+Cash.money(take)
	return "红包已退回"

static func expire(d: Dictionary) -> bool:
	var changed=false
	for gift in d.get("gifts",[]).duplicate():
		if gift.expires>d.total_time: continue
		var left=0
		for n in gift.shares.values(): left+=int(n)
		if left>0 and not Cash.credit(d,gift.from,left,"红包退回 · "+gift.dest): continue
		d.gifts.erase(gift)
		changed=true
	return changed

static func view(banker,id: int,a: Dictionary):
	var d=banker.c.model.data
	var token=banker.token(id)
	a["collateral"]=assets(d,a)
	a["pledged"]=pledged(d)
	a["packets"]=[]
	for gift in d.get("gifts",[]):
		var mine=gift.from==token
		if not mine and not gift.shares.has(token): continue
		var other=gift.shares.keys()[0] if mine else gift.from
		var peer=banker.c.member_tokens.find_key(other)
		var channel="team" if gift.group else "peer:"+str(peer) if peer!=null else "offline"
		var left=gift.shares.values().filter(func(v): return v>0).size()
		a.packets.append({"id":int(gift.id),"mine":mine,"contact":channel,"group":gift.group,
			"label":gift.dest if mine else gift.name,"amount":gift.total if mine else 0,
			"pending":not mine and gift.shares[token]>0,"remaining":left,"count":gift.shares.size()})

func step(banker):
	var c=banker.c
	var d=c.model.data
	if generation!=c.boot_generation:
		generation=c.boot_generation
		indoors.clear()
		last_second=-1
	var changed=false
	if c.map_kind=="home":
		for id in c.game.players:
			var token=banker.token(id)
			if token.is_empty(): continue
			var inside=c.residential_space.inside_home(c,c.game.players[id].global_position)
			if inside and not indoors.get(token,true):
				var fee=charge_entry(d,token)
				if not fee.is_empty():
					c.send_message(id,fee)
					changed=true
			indoors[token]=inside
	var second=int(d.total_time)
	if second!=last_second:
		if expire(d): changed=true
		if last_second/Market.INTERVAL!=second/Market.INTERVAL:
			for token in d.get("personal_wallets",{}):
				var result=Market.match_orders(d,token)
				if result.is_empty(): continue
				changed=true
				var peer=c.member_tokens.find_key(token)
				if peer!=null and c.game.players.has(peer): c.send_message(peer,result)
		last_second=second
	if changed: banker.commit()

static func valid(d: Dictionary) -> bool:
	if not d.get("watch_round",{}) is Dictionary: return false
	var used=[]
	var owned=[]
	for a in d.get("personal_wallets",{}).values():
		if not Market.valid(a) or not a.get("loans",{}) is Dictionary or not a.get("garage",[]) is Array: return false
		if not AutoSales.valid(a,d.get("watch_round",{})): return false
		for vehicle in a.get("garage",[]):
			if not vehicle is String or not d.get("watch_round",{}).get(vehicle) is Dictionary or vehicle in owned: return false
			if Fleet.is_car(vehicle) and not d.watch_round[vehicle].get("private",false): return false
			owned.append(vehicle)
		for asset in a.get("loans",{}):
			var value=a.loans[asset]
			if asset not in assets(d,a) or not Cash.integer(value) or value<principal(asset): return false
			if asset=="credit": continue
			if asset in used: return false
			used.append(asset)
	for vehicle in d.get("watch_round",{}):
		if Fleet.is_car(vehicle) and d.watch_round[vehicle].get("private",false) and vehicle not in owned: return false
	if not d.get("gifts",[]) is Array or d.get("gifts",[]).size()>64 or not Cash.integer(d.get("gift_serial",0)): return false
	var ids=[]
	for g in d.get("gifts",[]):
		if not g is Dictionary or not g.get("shares") is Dictionary or g.shares.is_empty() or g.shares.size()>7: return false
		if not g.get("name") is String or not g.get("dest") is String or not g.get("group") is bool: return false
		if not Cash.integer(g.get("id")) or g.id in ids or g.id>d.get("gift_serial",0) or not d.get("personal_wallets",{}).has(g.get("from")): return false
		if not g.get("expires") is float and not g.get("expires") is int: return false
		if not Cash.integer(g.get("total")) or g.total<=0 or g.total>100000000: return false
		ids.append(g.id)
		var left=0
		for token in g.shares:
			if not token is String or token.length()!=64 or token==g.from or not Cash.integer(g.shares[token]) or g.shares[token]<0: return false
			left+=int(g.shares[token])
		if left>g.total: return false
	return true

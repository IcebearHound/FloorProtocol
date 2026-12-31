extends RefCounted
## Integer cents, keyed by the existing reconnect identity. Only the host writes.
const INITIAL_CENTS=380000
const RECEIPT_LIMIT=100
const MAX_CENTS=100000000
const MAX_SERIAL=9223372036854775807
# The campaign keeps whole-yuan receipts oldest first. This is distinct
# from each resident's newest-first ledger in cents. The save reader
# accepts at most 100 of each, including in the retry snapshot.
static func append_receipt(data: Dictionary,row: Dictionary):
	if not data.has("wallet_log"): data.wallet_log=[]
	data.wallet_log.append(row)
	if data.wallet_log.size()>RECEIPT_LIMIT: data.wallet_log.pop_front()

static func record_yuan(data: Dictionary,delta: int,title: String,numbered:=false):
	var row={"day":data.day,"delta":delta,"balance":data.funds,"title":title}
	if numbered:
		data["wallet_serial"]=int(data.get("wallet_serial",0))+1
		row["id"]=data.wallet_serial
	append_receipt(data,row)

static func ensure(data: Dictionary,token: String,legacy_host_resume: bool=false) -> Dictionary:
	var legacy_cents=legacy_balance_cents(data) if legacy_host_resume and not token.is_empty() else -1
	if not data.has("personal_wallets"): data.personal_wallets={}
	if not data.personal_wallets.has(token):
		data.personal_wallets[token]={"cents":legacy_cents if legacy_cents>=0 else INITIAL_CENTS,"ledger":[],"friends":[],"serial":0}
		if legacy_cents>=0:
			data.funds=0
			# Retry restores this original snapshot without repeating host start.
			# Move its own old balance once; never recurse or copy current spending.
			var checkpoint=data.get("checkpoint",{})
			if checkpoint is Dictionary:
				var checkpoint_cents=legacy_balance_cents(checkpoint)
				if checkpoint_cents>=0:
					checkpoint.personal_wallets={token:{"cents":checkpoint_cents,"ledger":[],"friends":[],"serial":0}}
					checkpoint.funds=0
	return data.personal_wallets[token]
static func legacy_balance_cents(data: Dictionary) -> int:
	# Only an old five-day state with recorded progress and no wallets qualifies.
	if data.has("personal_wallets"): return -1
	var five=data.get("five_day",{})
	var funds=data.get("funds")
	if not five is Dictionary or five.get("version",0)!=2: return -1
	var history=five.get("history",[]); var done=five.get("done",{})
	if not history is Array or not done is Dictionary or (history.is_empty() and done.is_empty()): return -1
	if not integer(funds) or funds<0 or funds>1000000: return -1
	return int(funds)*100
# Preview and posting share the same balance/serial checks. A rejected
# reward must not create an account, consume an item or mark a job paid.
static func _next_serial(data: Dictionary,token: String,cents: int) -> int:
	if token.is_empty() or cents==0: return 0
	var account=data.get("personal_wallets",{}).get(token,{})
	var balance=int(account.get("cents",INITIAL_CENTS))
	if cents< -balance or cents>MAX_CENTS-balance: return 0
	# Optional legacy counters may lag behind the still-valid retained ledger.
	var serial=0; var counters=[account.get("serial",0)]
	for row in account.get("ledger",[]):
		if row is Dictionary: counters.append(row.get("id",0))
	for value in counters:
		if value is int:
			if value<=0: continue
		elif not integer(value) or value<=0: continue
		# A float at 2^63 cannot be converted to a positive signed integer.
		if value is float and value>=9223372036854775808.0: return 0
		var prior=int(value)
		if prior==MAX_SERIAL: return 0 # No larger representable transaction ID.
		serial=maxi(serial,prior)
	return serial+1

static func can_credit(data: Dictionary,token: String,cents: int) -> bool:
	return _next_serial(data,token,cents)>0

static func credit(data: Dictionary,token: String,cents: int,title: String,field_purchase:=false) -> bool:
	var serial=_next_serial(data,token,cents)
	if serial==0: return false
	var account=ensure(data,token)
	account.cents=int(account.cents)+cents; account.serial=serial
	if field_purchase and cents<0:
		account["field_cost"]=int(account.get("field_cost",0))-cents
	account.ledger.push_front({"id":account.serial,"day":int(data.get("day",1)),"delta":cents,"balance":account.cents,"title":title})
	if account.ledger.size()>100: account.ledger.pop_back()
	return true
static func money(cents: int) -> String: return "¥ %s%d.%02d"%["-" if cents<0 else "",absi(cents)/100,absi(cents)%100]

# A full story checkpoint keeps the goods, so the associated cash is final.
# An intervening paid order / motor contract copies wallets but not the
# resident's new torch, provisions or airtime. Refund just those debits
# inside that retry, not the live wallet or the already-retained order.
static func keep_field_purchases(data: Dictionary):
	for account in data.get("personal_wallets",{}).values(): account.erase("field_cost")

static func refund_field_purchases(data: Dictionary,token: String):
	var account=data.get("personal_wallets",{}).get(token,{})
	var cents=int(account.get("field_refund",0))
	if cents>0 and credit(data,token,cents,"重试退回 · 未保留的现场消费"):
		account.erase("field_refund")

static func mirror_payments(data: Dictionary):
	# Only paid assets and linked accounts travel together across a retry.
	# Keep the event, player positions and unrelated deliveries untouched.
	var checkpoint=data.get("checkpoint",{})
	if not checkpoint.has("five_day"): return
	for key in ["personal_wallets","story_rewards","watch_round","gifts","gift_serial","upgrades"]:
		if data.has(key):
			var value=data[key]
			checkpoint[key]=value.duplicate(true) if value is Array or value is Dictionary else value
	for token in checkpoint.get("personal_wallets",{}):
		var account=checkpoint.personal_wallets[token]
		if not account.has("field_cost"): continue
		account["field_refund"]=int(account.get("field_refund",0))+int(account.field_cost)
		account.erase("field_cost")
		refund_field_purchases(checkpoint,token)

static func valid(data: Dictionary) -> bool:
	var wallets=data.get("personal_wallets",{})
	if not wallets is Dictionary or wallets.size()>128: return false
	for token in wallets:
		var a=wallets[token]
		if not token is String or token.length()!=64 or not a is Dictionary: return false
		if not integer(a.get("cents")) or a.cents<0 or a.cents>MAX_CENTS: return false
		for key in ["field_cost","field_refund"]:
			if a.has(key) and (not integer(a[key]) or a[key]<=0 or a[key]>MAX_CENTS): return false
		if not a.get("ledger") is Array or a.ledger.size()>100 or not a.get("friends") is Array or a.friends.size()>128: return false
		for row in a.ledger:
			if not row is Dictionary or not row.get("title") is String or not integer(row.get("delta")) or not integer(row.get("balance")) or row.balance<0: return false
	return true
static func integer(value) -> bool: return (value is int or value is float) and is_finite(float(value)) and value==floor(value)

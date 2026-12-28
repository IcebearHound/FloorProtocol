extends "res://dev/qa_carbon_copy.gd"
## Resume D1-02 after the first data purchase and the repair payment.
## All receipts come from real credits and carrier debits.
const Book=preload("res://scripts/campaign/phone_passbook.gd")

func entry(path: String):
	return c.panel_body.find_child(path,true,false)

func touch(name: String) -> bool:
	var tile=entry(name)
	if not check(is_instance_valid(tile) and tile.is_visible_in_tree() and not tile.disabled,"available control: "+name): return false
	await click_card(tile)
	return true

func route():
	await step(90)
	var phone=c.handbook.phone
	var app=phone.juxin
	var feed=c.services.notifications
	var start=c.social.cents()
	if not check(start>=400 and c.social.own.ledger.size()>=2 and phone.online(),"real wallet and network"): return
	var count=c.social.own.ledger.size()
	var oldest=c.social.own.ledger.back()
	feed.clear_toast(); feed.pending.clear(); feed.next_toast_at=0
	c.social.request("pack","2")
	await step(25)
	if not check(feed.toast_page=="wallet" and not feed.toast_fading,"carrier opens a bank preview"): return
	var banner=feed.toast
	var before=feed.toast_sender
	var latest=c.social.own.ledger.front()
	if not check(feed.toast_sender==Book.receipt_key(latest) and feed.toast_preview.text==Book.preview(latest),"first payment linked by serial"): return
	c.social.request("pack","5")
	await step(30)
	latest=c.social.own.ledger.front()
	print("PAYMENT ",feed.toast_sender," from=",before," ledger=",latest," banner=",feed.toast_preview.text if feed.toast_preview else "-")
	if not check(feed.toast==banner and feed.toast_sender!=before and feed.toast_sender==Book.receipt_key(latest),"second charge updates the one visible slip and its destination together"): return
	if not check(feed.toast_preview.get_visible_line_count()==2 and feed.toast_preview.get_line_count()==2 and feed.toast_preview.text.ends_with(c.social.formatted()),"title and complete final amount on two lines"): return
	await capture_endpoint("coins")
	await press(KEY_TAB); await step(18)
	if not check(c.panel.visible and c.handbook.page=="juxin" and is_instance_valid(entry("PocketReceipt")) and app.book.focus==Book.receipt_key(latest),"Tab opens the correct latest receipt"): return
	var new_charges=feed.entries.filter(func(row): return row.key in [before,Book.receipt_key(latest)])
	check(new_charges.size()==2 and new_charges.front().read and not new_charges.back().read,"reading a bill clears only its own notification")
	await capture_endpoint("receipt")
	if not await touch("BackToPassbook"): return
	if not check(app.balance_label.text==c.social.formatted() and entry("PassbookRows").get_child_count()==count+2,"bill list has all entries and live balance"): return
	await capture_endpoint("book")
	if not await touch("PassbookFilter1"): return
	if not check(entry("PassbookRows").get_child_count()==1 and not is_instance_valid(entry("Receipt_"+Book.receipt_key(latest).trim_prefix("wallet:"))),"income isolates repair from expenses"): return
	await capture_endpoint("income")
	if not await touch("PassbookFilter2"): return
	var id=Book.receipt_key(oldest)
	if not await touch("Receipt_"+id.trim_prefix("wallet:")): return
	check(app.book.focus==id and is_instance_valid(entry("PocketReceipt")),"a prior payment remains addressable after new purchases")
	await capture_endpoint("past")
	var back=app.chrome.get_node("JuxinHeader/JuxinBack")
	await click_card(back)
	if not check(app.book.focus.is_empty() and app.book.mode==2 and entry("PassbookRows").get_child_count()==count+1,"back returns to the requested filter"): return
	var threads=feed.inbox().filter(func(row):return row.target.trim_suffix(".0")==id)
	if not check(threads.size()==1 and not threads[0].archive,"numeric ids restored from JSON resolve just once"): return
	feed.visit(threads[0]); await step(12)
	if not check(app.book.focus.trim_suffix(".0")==id and is_instance_valid(entry("PocketReceipt")),"history links to the exact retained bill"): return
	check(not Book.matches(latest,Book.preview(oldest)) and Book.matches(oldest,str(oldest.title)+" · "+c.social.Accounts.money(int(oldest.delta))+" · 余额 "+c.social.Accounts.money(int(oldest.balance))),"reject unrelated serial reuse and keep pre-upgrade receipts readable")
	check(c.social.cents()==start-100-int(c.social.PACKS["5"].price) and c.social.own.ledger.size()==count+2,"inspection cannot spend or duplicate")
	c.close_panel(); await step(10)
	check(app.book.focus.is_empty() and not c.game.ui_block,"pocketing the phone retires the open bill")

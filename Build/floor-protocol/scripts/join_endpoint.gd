extends RefCounted

# ENet uses UDP; tunnel providers usually assign a different public port.
static func parse(value: String,default_port: int=24572) -> Dictionary:
	var address=value.strip_edges().replace("：",":")
	if address.is_empty(): address="127.0.0.1"
	if address.to_lower().begins_with("udp://"): address=address.substr(6).trim_suffix("/")
	elif address.contains("://"):
		return {"error":"请填写 UDP 映射地址。TCP / HTTP 隧道不能直接连接本游戏。"}
	var host=""; var port_text=""
	if address.begins_with("["):
		var closing=address.find("]")
		if closing<2: return {"error":"IPv6 地址格式应为 [地址]:端口。"}
		host=address.substr(1,closing-1)
		if not host.contains(":") or not host.is_valid_ip_address(): return {"error":"IPv6 地址无效。"}
		var suffix=address.substr(closing+1)
		if not suffix.is_empty():
			if not suffix.begins_with(":"): return {"error":"IPv6 地址格式应为 [地址]:端口。"}
			port_text=suffix.substr(1)
			if port_text.is_empty(): return {"error":"请在冒号后填写外网端口。"}
	elif address.count(":")>1:
		if not address.is_valid_ip_address(): return {"error":"IPv6 指定端口时请使用 [地址]:端口。"}
		host=address
	else:
		host=address.get_slice(":",0)
		if address.contains(":"):
			port_text=address.get_slice(":",1)
			if port_text.is_empty(): return {"error":"请在冒号后填写外网端口。"}
	if not host.is_valid_ip_address():
		host=host.trim_suffix(".")
		if not valid_hostname(host): return {"error":"请填写 IP 或域名，例如 server.example:30000，不要附带网页路径。"}
	var port=default_port
	if not port_text.is_empty():
		if not port_text.is_valid_int() or port_text.begins_with("+") or port_text.length()>5:
			return {"error":"外网端口必须为 1–65535 的数字。"}
		port=int(port_text)
		if port<1 or port>65535: return {"error":"外网端口必须为 1–65535 的数字。"}
	var display=("["+host+"]" if host.contains(":") else host)+":"+str(port)
	return {"host":host,"port":port,"display":display,"error":""}

static func valid_hostname(host: String) -> bool:
	if host.is_empty() or host.length()>253: return false
	if host.contains(".") and host.replace(".","").is_valid_int(): return false
	for label in host.split("."):
		if label.is_empty() or label.length()>63 or label.begins_with("-") or label.ends_with("-"): return false
		for index in range(label.length()):
			var code=label.to_lower().unicode_at(index)
			if not (code>=97 and code<=122 or code>=48 and code<=57 or code==45): return false
	return true

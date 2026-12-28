extends RefCounted
## One save, never a queue. Only the owning campaign can start another
## writer, validate an unknown previous save or issue a success receipt.
var path: String
var full: String
var snapshot: Dictionary
var known: PackedByteArray
var previous: PackedByteArray
var incoming: PackedByteArray
var error=""
var needs_validation=false
var committed=false

func _init(slot: String,copy: Dictionary,last: PackedByteArray):
	path=slot
	full=ProjectSettings.globalize_path(slot)
	snapshot=copy
	known=last

func stage(target: String,bytes: PackedByteArray) -> bool:
	var file=FileAccess.open(target,FileAccess.WRITE)
	if not file: return false
	var complete=file.store_buffer(bytes)
	file.flush()
	complete=complete and file.get_error()==OK and file.get_position()==bytes.size()
	file.close()
	return complete

# The worker receives only an isolated dictionary of save data and the
# previous immutable bytes. No Nodes, live model, signals or game code.
func write():
	incoming=JSON.stringify(snapshot,"",true,true).to_utf8_buffer()
	snapshot={}
	if not stage(path+".tmp",incoming):
		error="无法写入战役存档。旧存档仍保留。"
		return
	var exists=FileAccess.file_exists(path)
	if exists:
		previous=FileAccess.get_file_as_bytes(path)
		if previous.is_empty() and FileAccess.get_open_error()!=OK:
			error="无法读取旧存档，本次未替换。"
			return
		# Leave a rescued backup alone until the owner has validated the
		# actual bytes we read. Never parse a campaign on a worker thread.
		if (previous.is_empty() or previous!=known) and FileAccess.file_exists(path+".bak"):
			needs_validation=true
			return
	replace(exists)

func replace(rotate: bool):
	if rotate:
		if not stage(path+".bak.tmp",previous) or DirAccess.rename_absolute(full+".bak.tmp",full+".bak")!=OK:
			error="无法备份旧存档，本次未替换。"
			return
	if DirAccess.rename_absolute(full+".tmp",full)!=OK:
		error="存档替换失败，可从备份恢复。"
		return
	committed=true

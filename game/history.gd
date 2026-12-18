extends RefCounted

const Pool = preload("res://game/pool.gd")
const LIMIT := 256
const PER_ROUND := 4
var path: String
var records := []

func _init(file := "user://armies-v1.json"):
	path = file
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Array:
		for record in data.slice(-LIMIT):
			if Pool.valid(record,true) and record.has("slots"):
				# Rebuild legacy barracks with the current level limit.
				var army := Pool.unpack_board(record)
				records.append(Pool.pack_board(army.id,army.round,army.board,army.castle,int(record.get("rewards",4*(army.round-1)))))

func remember(number: int, board: Dictionary, castle: int, rewards := 0):
	var matches := records.filter(func(entry): return entry.round == number)
	if matches.size() >= PER_ROUND:
		records.erase(matches[0])
	records.append(Pool.pack_board("local_historical",number,board,castle,rewards))
	if records.size() > LIMIT:
		records.pop_front()
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(records))
		file.close()
	else:
		push_warning("Cannot save army history, using this session only.")

func sample(number: int) -> Dictionary:
	for target in [number,number-1]:
		var options := records.filter(func(entry): return entry.round == target)
		if not options.is_empty():
			return Pool.unpack_board(options.pick_random())
	return {}

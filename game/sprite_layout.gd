extends RefCounted

const KEYS = ["swords","runners","mercs","recruits","guards","knights","pikes","champion",
	"axes","looters","band","breakers","giants","berserk","brute","bones","ghouls","wights","reaper"]
const CELL := Vector2i(128,128)
const FEET := 84
const FRAMES := 8
const RUN := 0
const ATTACK := 1
const FALL := 2

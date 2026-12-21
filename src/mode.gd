extends RefCounted
## One definition per way to play. Add a mode to MODES and read its fields in
## the simulation and menus, instead of adding another flag to both.
const BOSS := 4
const MAX_ROUNDS := 6
# After the tutorial, split the XP sets evenly around one upgrade draft.
# Quick Start skips the longer opening but still has both halves of each track.
const STANDARD_ROUTES := [[0,1,2,3,BOSS],[0,1,2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS]]
const QUICK_ROUTES := [[1,3,BOSS],[1,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS]]
# XP per set, in route order. Bosses use health instead.
const STANDARD_XP := [[8,20,24,28],[24,26,28,30],[100,101],[118,119],[138,139],[158,159]]
const QUICK_XP := [[6,24],[96,97],[116,117],[136,137],[156,157],[176,177]]
# Fields not listed keep the Standard defaults below. A base is applied first.
const MODES := {
	"standard":{},
	"classic":{"quick":true,"rounds":MAX_ROUNDS,"routes":QUICK_ROUTES,"xp_goals":QUICK_XP,
		"boss_delay":2.9,"boss_gap":2.},
	"loop2":{"base":"classic","loop_beats":2,"ranked":false},
	"loop4":{"base":"classic","loop_beats":4,"ranked":false},
	"odd":{"odd_time":true,"rounds":MAX_ROUNDS,"xp_goals":[[30]],"ranked":false},
	"rush":{"rush":true,"rounds":3,"ranked":false},
	"practice":{"base":"rush","practice":true}
}
var id := "standard"
var routes: Array = STANDARD_ROUTES
var xp_goals: Array = STANDARD_XP
var rounds := 1 # Chambers at the start. Practice lets the player choose.
var ranked := true # Can set a personal best.
var quick := false # Larger opening crowds and faster arrivals.
var rush := false # Bosses only.
var practice := false # One boss, without rewards.
var odd_time := false
var loop_beats := 0 # Zero outside the paired loop length playtests.
var boss_delay := 4.5 # Seconds before the first reinforcement in a boss fight.
var boss_gap := 2.5

func _init(key := "standard") -> void:
	id=key if key in MODES else "standard"
	var entry: Dictionary=MODES[id]
	if entry.has("base"): apply(MODES[entry.base])
	apply(entry)

func apply(entry: Dictionary) -> void:
	for field in entry:
		if field!="base": set(field,entry[field])

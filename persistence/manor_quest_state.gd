extends RefCounted

const LOCKED := "locked"
const AVAILABLE := "available"
const ACCEPTED := "accepted"
const AUTHORIZED := "authorized"
const INVESTIGATING := "investigating"
const OFFER_PENDING := "offer_pending"
const READY := "ready"
const ENCOUNTER_READY := "encounter_ready"
const REPORT := "report"
const COMPLETED := "completed"
const RESCUED := "rescued"
const DEFEATED := "defeated"
const BRIBED := "bribed"
const DIARY := "diary"
const INSCRIPTION := "inscription"
const CLUES := [DIARY, INSCRIPTION]
const BRIBE_GOLD := 8
const RESCUE_GOLD := 15
const RESCUE_POTIONS := 1
const DEFEAT_GOLD := 5
const STAGES := [
	LOCKED, AVAILABLE, ACCEPTED, AUTHORIZED, INVESTIGATING, OFFER_PENDING,
	READY, ENCOUNTER_READY, REPORT, COMPLETED,
]


static func has_permission(stage: String) -> bool:
	return STAGES.find(stage) >= STAGES.find(AUTHORIZED)


static func restore(raw_state: Variant, eligible: bool) -> Dictionary:
	var saved: Dictionary = raw_state if raw_state is Dictionary else {}
	var saved_stage: Variant = saved.get("stage", LOCKED)
	var stage: String = saved_stage if saved_stage in STAGES else LOCKED
	if stage == LOCKED or stage == AVAILABLE:
		stage = AVAILABLE if eligible else LOCKED

	var clues: Array[String] = []
	var saved_clues: Variant = saved.get("clues")
	if saved_clues is Array:
		for clue: String in CLUES:
			if clue in saved_clues:
				clues.append(clue)

	var offer: Variant = saved.get("offer", "unseen")
	var outcome: Variant = saved.get("outcome", "none")
	return {
		"stage": stage,
		"clues": clues,
		"offer": offer if offer in ["unseen", "rejected", "accepted"] else "unseen",
		"outcome": outcome if outcome in ["none", RESCUED, DEFEATED, BRIBED] else "none",
		"heir_spoken": saved.get("heir_spoken", false) == true,
		"reward_claimed": saved.get("reward_claimed", false) == true,
		"reward_pending": saved.get("reward_pending", false) == true,
	}

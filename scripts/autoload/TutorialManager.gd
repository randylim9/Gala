extends Node

## Decides WHEN tutorial chapters appear and remembers which ones were already seen.
## The on-screen presentation lives in TutorialOverlay (created by Main).

signal chapter_started(id: String)
signal chapter_finished(id: String, skipped: bool)

## Turned off by the automated test suite so dialogs never pause the tree mid-test.
var enabled: bool = true

var completed: Dictionary = {}   # chapter id -> true
var queue: Array[String] = []
var active_chapter: String = ""

func _ready() -> void:
	StageManager.stage_started.connect(_on_stage_started)
	StageManager.stage_failed.connect(_on_stage_failed)
	RebirthManager.rebirth_performed.connect(_on_rebirth_performed)
	CurrencyManager.gold_changed.connect(_on_gold_changed)
	OfflineProgressionManager.offline_earnings_ready.connect(_on_offline_earnings_ready)
	UltimateManager.ultimate_ready.connect(_on_ultimate_ready)

# ── Queue API ───────────────────────────────────────────────────────

func is_completed(id: String) -> bool:
	return completed.has(id)

## Queue a chapter if it exists, hasn't been seen, and isn't already waiting.
func request(id: String) -> bool:
	if not enabled or not TutorialData.has_chapter(id):
		return false
	if is_completed(id) or id == active_chapter or queue.has(id):
		return false
	if id == "intro":
		queue.push_front(id)  # the basics always come first
	else:
		queue.append(id)
	return true

func has_pending() -> bool:
	_drop_completed_from_queue()
	return not queue.is_empty()

func _drop_completed_from_queue() -> void:
	for i in range(queue.size() - 1, -1, -1):
		if is_completed(queue[i]):
			queue.remove_at(i)

func peek_next() -> String:
	return queue[0] if not queue.is_empty() else ""

## Called by the overlay when it actually starts showing the chapter.
func begin_next() -> String:
	_drop_completed_from_queue()
	if queue.is_empty():
		return ""
	active_chapter = queue.pop_front()
	chapter_started.emit(active_chapter)
	return active_chapter

func finish_active(skipped: bool = false) -> void:
	if active_chapter == "":
		return
	var id := active_chapter
	completed[id] = true
	active_chapter = ""
	chapter_finished.emit(id, skipped)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()

## Wipe progress so every chapter can be seen again (Settings → Replay Tutorial / Reset Data).
func reset_progress() -> void:
	completed.clear()
	queue.clear()
	active_chapter = ""

## Re-check unlocks that depend on saved progress (e.g. an older save already at 5 rebirths).
func check_progress_unlocks() -> void:
	request("intro")
	_check_rebirth_unlocks(RebirthManager.rebirth_count)
	if RebirthManager.rebirth_count == 0 and RebirthManager.can_rebirth():
		request("rebirth_ready")

# ── Hooks called by the UI ──────────────────────────────────────────

func notify_tab_opened(tab_name: String) -> void:
	match tab_name:
		"upgrade": request("upgrade_tab")
		"rebirth":
			if RebirthManager.rebirth_count == 0:
				request("rebirth_tab")

func notify_bubble_spawned() -> void:
	request("first_bubble")

# ── Save data ───────────────────────────────────────────────────────

func to_save_data() -> Dictionary:
	return {"completed": completed.keys()}

func load_save_data(data: Dictionary) -> void:
	completed.clear()
	for id in data.get("completed", []):
		completed[String(id)] = true

## Saves made before tutorials existed: skip the beginner intro for players who already progressed.
func migrate_legacy_save() -> void:
	completed.clear()
	if StageManager.highest_stage_cleared > 0 or RebirthManager.rebirth_count > 0:
		completed["intro"] = true

# ── Signal triggers ─────────────────────────────────────────────────

func _on_stage_started(_stage_num: int, is_boss: bool) -> void:
	if is_boss:
		request("first_boss")

func _on_stage_failed(_stage_num: int) -> void:
	request("first_breach")

func _on_rebirth_performed(new_count: int, _points: BigNumber) -> void:
	_check_rebirth_unlocks(new_count)

func _check_rebirth_unlocks(count: int) -> void:
	if count >= 1:
		request("first_rebirth")
	if count >= 2:
		request("speed_up_unlocked")
	if count >= BalanceConfig.BULLET_EFFECTS_MIN_REBIRTHS:
		request("bullet_effects_unlocked")

func _on_gold_changed(_amount: BigNumber) -> void:
	if is_completed("rebirth_ready") or RebirthManager.rebirth_count > 0:
		return
	if RebirthManager.can_rebirth():
		request("rebirth_ready")

func _on_offline_earnings_ready(_d: float, _g: BigNumber, _s: int, _m: String) -> void:
	request("offline")

func _on_ultimate_ready() -> void:
	request("ultimate_ready")

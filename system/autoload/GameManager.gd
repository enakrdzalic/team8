extends Node

enum GameState {
	MAIN_MENU,
	PLAYING,
	PAUSED,
	GAME_OVER
}

const KILL_REWARD := 10
const DRAG_REWARD := 50
const MEAT_CARRY_LIMIT := 3

# One free high-quality pack per night. Extra packs bought early-game are weaker.
const BASE_FLUID_SECONDS := 300.0
const LOW_QUALITY_FLUID_SECONDS := 180.0
const LOW_QUALITY_FLUID_COST := 5.0
const FLICKER_THRESHOLD_SECONDS := 30.0

signal state_changed(new_state: GameState)
signal lighter_fluid_changed(remaining: float, maximum: float)
signal lighter_fluid_depleted
signal player_home_changed(at_home: bool)
signal meat_count_changed(count: int)
signal meat_gathered(world_position: Vector2, count: int)

var current_state: GameState = GameState.MAIN_MENU
var fade_from_black := false
var meat_batches: Array[MeatData] = []
var stored_meat: Array[MeatData] = []

# Run stats. The night counters reset every night, the total carries over.
var night := 1
var monsters_killed := 0
var monsters_dragged := 0
var total_money: float = 0

# Lamp oil for the current night, plus packs bought for the next one.
var lighter_fluid_seconds: float = BASE_FLUID_SECONDS
var lighter_fluid_max_seconds: float = BASE_FLUID_SECONDS
var purchased_fluid_seconds: float = 0.0
var player_at_home := false
var lamp_blackout := false


func new_game() -> void:
	night = 1
	monsters_killed = 0
	monsters_dragged = 0
	total_money = 0
	stored_meat.clear()
	meat_batches.clear()
	purchased_fluid_seconds = 0.0
	player_at_home = false
	_refill_lighter_fluid()
	meat_count_changed.emit(0)


func record_kill() -> void:
	monsters_killed += 1


func record_drag() -> void:
	monsters_dragged += 1


func kill_earnings() -> int:
	return monsters_killed * KILL_REWARD


func drag_earnings() -> int:
	return monsters_dragged * DRAG_REWARD


func deposit_meat() -> void:
	stored_meat.append_array(meat_batches)
	meat_batches.clear()
	print("Deposited meat. Total stored: %d" % stored_meat.size())
	for batch in stored_meat:
		print("Batch quality: %d, freshness: %.2f" % [batch.quality, batch.freshness])
	meat_count_changed.emit(collected_meat_count())


func collected_meat_count() -> int:
	return meat_batches.size() + stored_meat.size()


func gather_meat(batch: MeatData, world_position: Vector2) -> void:
	meat_batches.append(batch)
	var count := collected_meat_count()
	meat_count_changed.emit(count)
	meat_gathered.emit(world_position, count)


# Banks this night's earnings. Call once, when the night ends.
func finish_night() -> void:
	var earnings: float = 0
	for batch in stored_meat:
		earnings += batch.earnings()
	total_money += earnings
	player_at_home = false
	print("Night %d finished. Earnings: %.2f, Total money: %.2f" % [night, earnings, total_money])


func start_next_night() -> void:
	night += 1
	monsters_killed = 0
	monsters_dragged = 0
	stored_meat.clear()
	meat_batches.clear()
	player_at_home = false
	_refill_lighter_fluid()
	meat_count_changed.emit(0)


func set_player_at_home(at_home: bool) -> void:
	if player_at_home == at_home:
		return
	player_at_home = at_home
	player_home_changed.emit(player_at_home)


func can_buy_low_quality_fluid() -> bool:
	return total_money >= LOW_QUALITY_FLUID_COST


func buy_low_quality_fluid() -> bool:
	if not can_buy_low_quality_fluid():
		return false
	total_money -= LOW_QUALITY_FLUID_COST
	purchased_fluid_seconds += LOW_QUALITY_FLUID_SECONDS
	return true


func next_night_fluid_seconds() -> float:
	return BASE_FLUID_SECONDS + purchased_fluid_seconds


func drain_lighter_fluid(delta: float) -> void:
	if lamp_blackout or lighter_fluid_seconds <= 0.0:
		return
	lighter_fluid_seconds = maxf(0.0, lighter_fluid_seconds - delta)
	lighter_fluid_changed.emit(lighter_fluid_seconds, lighter_fluid_max_seconds)
	if lighter_fluid_seconds <= 0.0:
		lamp_blackout = true
		lighter_fluid_depleted.emit()


func has_lighter_fluid() -> bool:
	return lighter_fluid_seconds > 0.0 and not lamp_blackout


func is_lamp_flickering() -> bool:
	return has_lighter_fluid() and lighter_fluid_seconds <= FLICKER_THRESHOLD_SECONDS


func format_fluid_time(seconds: float = -1.0) -> String:
	var value := lighter_fluid_seconds if seconds < 0.0 else seconds
	var total := int(ceil(maxf(0.0, value)))
	var minutes := total / 60
	var secs := total % 60
	return "%d:%02d" % [minutes, secs]


func set_state(new_state: GameState) -> void:
	if current_state == new_state:
		return

	current_state = new_state
	get_tree().paused = (
		new_state == GameState.PAUSED
	)
	state_changed.emit(new_state)


func _refill_lighter_fluid() -> void:
	lighter_fluid_max_seconds = BASE_FLUID_SECONDS + purchased_fluid_seconds
	lighter_fluid_seconds = lighter_fluid_max_seconds
	purchased_fluid_seconds = 0.0
	lamp_blackout = false
	lighter_fluid_changed.emit(lighter_fluid_seconds, lighter_fluid_max_seconds)

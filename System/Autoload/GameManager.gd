extends Node

enum GameState {
	MAIN_MENU,
	PLAYING,
	PAUSED,
	GAME_OVER
}

enum Upgrade { HEALTH, DAMAGE, DART, LAMP }

const HEALTH_BASE_PRICE := 1.5
const DAMAGE_BASE_PRICE := 1.0
const DART_BASE_PRICE := 2.0
const LAMP_BASE_PRICE := 1.0
const UPGRADE_BASE_PRICES := {
	Upgrade.HEALTH: HEALTH_BASE_PRICE,
	Upgrade.DAMAGE: DAMAGE_BASE_PRICE,
	Upgrade.DART: DART_BASE_PRICE,
	Upgrade.LAMP: LAMP_BASE_PRICE,
}
const UPGRADE_COST_MULTIPLIER := 2.0
const DAMAGE_PER_UPGRADE := 0.5
const LAMP_UPGRADE_SECONDS := 30.0

# One free high-quality pack per night. Extra packs bought early-game are weaker.
const BASE_FLUID_SECONDS := 120.0
const FLICKER_THRESHOLD_SECONDS := 30.0

signal state_changed(new_state: GameState)
signal lighter_fluid_changed(remaining: float, maximum: float)
signal lighter_fluid_depleted
signal player_home_changed(at_home: bool)
signal meat_count_changed(count: int)
signal meat_gathered(world_position: Vector2, count: int)
signal storage_changed(meat_count: int, monster_count: int)

var current_state: GameState = GameState.MAIN_MENU
var fade_from_black := false
var meat_batches: Array[MeatData] = []
var stored_meat: Array[MeatData] = []

# Run stats. The night counters reset every night, the total carries over.
var night := 1
var monsters_killed := 0
var monsters_dragged := 0
var total_money: float = 0
var _upgrade_levels: Dictionary[Upgrade, int] = {}
var shown_monster_hints: Dictionary[String, bool] = {}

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
	fade_from_black = false
	_upgrade_levels.clear()
	shown_monster_hints.clear()
	stored_meat.clear()
	meat_batches.clear()
	purchased_fluid_seconds = 0.0
	player_at_home = false
	_refill_lighter_fluid()
	meat_count_changed.emit(0)
	_emit_storage_changed()


func record_kill() -> void:
	monsters_killed += 1


func deposit_meat() -> void:
	if meat_batches.is_empty():
		return
	stored_meat.append_array(meat_batches)
	meat_batches.clear()
	print("Deposited meat. Total stored: %d" % stored_meat.size())
	for batch in stored_meat:
		print("Batch quality: %d, freshness: %.2f, source: %s" % [batch.quality, batch.freshness, batch.source])
	meat_count_changed.emit(collected_meat_count())
	_emit_storage_changed()


func store_dragged_monster(batch: MeatData) -> void:
	batch.source = MeatData.Source.DRAGGED
	stored_meat.append(batch)
	monsters_dragged += 1
	_emit_storage_changed()


func collected_meat_count() -> int:
	return meat_batches.size()


func stored_butchered_count() -> int:
	var n := 0
	for batch in stored_meat:
		if batch.source == MeatData.Source.BUTCHERED:
			n += 1
	return n


func stored_monster_count() -> int:
	var n := 0
	for batch in stored_meat:
		if batch.source == MeatData.Source.DRAGGED:
			n += 1
	return n


func _emit_storage_changed() -> void:
	storage_changed.emit(stored_butchered_count(), stored_monster_count())


func gather_meat(batch: MeatData, world_position: Vector2) -> void:
	batch.source = MeatData.Source.BUTCHERED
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
	_emit_storage_changed()


func set_player_at_home(at_home: bool) -> void:
	if player_at_home == at_home:
		return
	player_at_home = at_home
	player_home_changed.emit(player_at_home)


func next_night_fluid_seconds() -> float:
	return BASE_FLUID_SECONDS + purchased_fluid_seconds + upgrade_level(Upgrade.LAMP) * LAMP_UPGRADE_SECONDS


func upgrade_level(upgrade: Upgrade) -> int:
	return _upgrade_levels.get(upgrade, 0)


func upgrade_cost(upgrade: Upgrade) -> float:
	var base_price: float = UPGRADE_BASE_PRICES[upgrade]
	var cost := base_price * pow(UPGRADE_COST_MULTIPLIER, upgrade_level(upgrade))
	return roundf(cost * 100.0) / 100.0


func can_buy_upgrade(upgrade: Upgrade) -> bool:
	return total_money + 0.00000001 >= upgrade_cost(upgrade)


func buy_upgrade(upgrade: Upgrade) -> bool:
	if not can_buy_upgrade(upgrade):
		return false
	total_money = maxf(0.0, total_money - upgrade_cost(upgrade))
	_upgrade_levels[upgrade] = upgrade_level(upgrade) + 1
	return true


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
	lighter_fluid_max_seconds = next_night_fluid_seconds()
	lighter_fluid_seconds = lighter_fluid_max_seconds
	purchased_fluid_seconds = 0.0
	lamp_blackout = false
	lighter_fluid_changed.emit(lighter_fluid_seconds, lighter_fluid_max_seconds)

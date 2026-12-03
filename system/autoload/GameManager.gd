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

signal state_changed(new_state: GameState)

var current_state: GameState = GameState.MAIN_MENU
var fade_from_black := false
var meat_batches: Array[MeatData] = []
var stored_meat: Array[MeatData] = []

# Run stats. The night counters reset every night, the total carries over.
var night := 1
var monsters_killed := 0
var monsters_dragged := 0
var total_money :float= 0

func new_game() -> void:
    night = 1
    monsters_killed = 0
    monsters_dragged = 0
    total_money = 0
    stored_meat.clear()
    meat_batches.clear()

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

# Banks this night's earnings. Call once, when the night ends.
func finish_night() -> void:
    var earnings :float= 0
    for batch in stored_meat:
        earnings += batch.earnings()
    total_money += earnings
    print("Night %d finished. Earnings: %.2f, Total money: %.2f" % [night, earnings, total_money])

func start_next_night() -> void:
    night += 1
    monsters_killed = 0
    monsters_dragged = 0
    stored_meat.clear()
    meat_batches.clear()

func set_state(new_state: GameState) -> void:
    if current_state == new_state:
        return

    current_state = new_state
    get_tree().paused = (
        new_state == GameState.PAUSED
    )
    state_changed.emit(new_state)

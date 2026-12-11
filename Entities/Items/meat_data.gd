class_name MeatData
extends Resource

enum Source { BUTCHERED, DRAGGED }

@export var quality: int = 1
@export_range(0.0, 1.0) var freshness: float = 1.0
@export var source: Source = Source.BUTCHERED


func earnings() -> float:
	return float(quality) * freshness


func is_monster() -> bool:
	return source == Source.DRAGGED

class_name MeatData
extends Resource

@export var quality: int = 1
@export_range(0.0, 1.0) var freshness: float = 1.0


func earnings() -> float:
    return float(quality) * freshness
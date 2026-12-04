class_name PatrolRoute
extends Node2D

func get_patrol_points() -> Array[Vector2]:
    var points: Array[Vector2] = []

    for child in get_children():
        if child is Marker2D:
            points.append(child.global_position)

    return points
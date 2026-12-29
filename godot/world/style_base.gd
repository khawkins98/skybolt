extends RefCounted

## Contract implemented by each world visual style ("arcade_islands", "dungeons").

const Bld = preload("res://world/builder.gd")

func style_id() -> String:
	return "base"

func render_surface(_b: Bld, _s: Dictionary) -> void:
	pass

func render_ground_details(_b: Bld, _s: Dictionary, _count: int) -> void:
	pass

func render_solid(_b: Bld, _block: Dictionary, _drop: float) -> void:
	pass

func render_zone_features(_b: Bld, _chunk: Dictionary) -> void:
	pass

func render_landmarks(_b: Bld, _chunk: Dictionary) -> void:
	pass

func render_sky_block(_b: Bld, _sb: Dictionary) -> void:
	pass

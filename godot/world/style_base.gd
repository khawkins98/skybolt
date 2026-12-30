extends RefCounted

## Contract implemented by each world visual style ("arcade_islands", "dungeons").

const Bld = preload("res://world/builder.gd")

func style_id() -> String:
	return "base"

## One entry per Bld.Layer: mesh, shadow, reach (m), custom (per-instance data) and
## an optional cull margin for layers whose shader moves vertices.
func layer_specs() -> Array:
	return []

## Material defaults for a biome. Empty when a style only uses flat instance colours.
func materials(_kind: String) -> Dictionary:
	return {}

## Fog, ambient, sun and night-sky values that world.gd blends towards in each district.
func mood(_kind: String, _night: bool = false) -> Dictionary:
	return {}

func dress_lighting(_env: Environment, _sun: DirectionalLight3D) -> void:
	pass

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

## Zone-wide scenery as short build steps. world.gd spreads them over several frames.
func scenery(b: Bld, chunk: Dictionary) -> Array[Callable]:
	return [render_zone_features.bind(b, chunk), render_landmarks.bind(b, chunk)]

func render_sky_block(_b: Bld, _sb: Dictionary) -> void:
	pass

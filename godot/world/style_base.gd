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

# Append jobs in generation order. Keep random draws inside the jobs, so
# a district built over multiple frames matches one built at spawn.
func queue_features(_b: Bld, _chunk: Dictionary, _work: Array[Callable]) -> void:
	pass

## The material that opens around the player when scenery stands between them and
## an overhead camera. Null when a style has none.
func canopy() -> ShaderMaterial:
	return null

func render_sky_block(_b: Bld, _sb: Dictionary) -> void:
	pass

extends Node2D
## A light source: street lamp, table lamp, candle. Tweak per instance.
## Shadows come from LightOccluder2Ds and from tiles with occlusion
## (wall tops and big obstacles in the placeholder tileset).

@export var color := Color(1.0, 0.8, 0.55)
@export var energy := 1.0
## Approximate light radius in pixels.
@export var radius := 120.0
## 0 = steady. ~0.1 = subtle candle. ~0.5 = dying bulb that cuts out.
@export_range(0.0, 1.0) var flicker := 0.0
@export var show_post := true
@export var cast_shadows := true
## How high above this node's origin (the base) the light sits.
@export var light_height := 26.0

## The light texture is 256px wide, i.e. radius 128 at scale 1.
const TEXTURE_RADIUS := 128.0

var _time := 0.0
var _cutout := 0.0

@onready var _light: PointLight2D = $Light
@onready var _post: Node2D = $Post


func _ready() -> void:
	_light.color = color
	_light.energy = energy
	_light.texture_scale = radius / TEXTURE_RADIUS
	_light.shadow_enabled = cast_shadows
	_light.position = Vector2(0.0, -light_height)
	_post.visible = show_post
	_time = randf() * 100.0
	set_process(flicker > 0.0)


func _process(delta: float) -> void:
	_time += delta
	# Gentle wobble from two sine waves, plus occasional cut-outs for bad bulbs.
	var wobble := (sin(_time * 13.0) + sin(_time * 7.3)) * 0.5 * flicker * 0.5
	if _cutout > 0.0:
		_cutout -= delta
		_light.energy = energy * 0.08
		return
	if flicker > 0.3 and randf() < flicker * delta * 0.6:
		_cutout = randf_range(0.05, 0.25)
	_light.energy = energy * (1.0 - wobble)

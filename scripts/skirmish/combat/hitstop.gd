class_name Hitstop

const DEFAULT_DURATION := 0.12

# Entity instance id -> timer. Tracks in-flight freezes so an overlapping hit extends the freeze
static var _timers: Dictionary[int, SceneTreeTimer] = {}

static func freeze(entities: Array, duration: float = DEFAULT_DURATION) -> void:
	for entity in entities:
		_freeze_one(entity, duration)

static func _freeze_one(entity: SkirmishEntity, duration: float) -> void:
	var id := entity.get_instance_id()
	var current: SceneTreeTimer = _timers.get(id)
	if current != null and current.time_left >= duration:
		return

	entity.hitstop_scale = 0.0
	var tree := Engine.get_main_loop() as SceneTree
	var timer := tree.create_timer(duration, true, true)
	_timers[id] = timer
	timer.timeout.connect(_try_resume.bind(id, timer), CONNECT_ONE_SHOT)

static func _try_resume(id: int, timer: SceneTreeTimer) -> void:
	if _timers.get(id) != timer:
		return

	_timers.erase(id)
	var entity := instance_from_id(id) as SkirmishEntity
	if is_instance_valid(entity):
		entity.hitstop_scale = 1.0

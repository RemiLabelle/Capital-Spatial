class_name FlyingCarModes
## Switches a small or sport flying car between hover and drive mode with the two animations of its scene:
## "wheels_pivot" turns the wheels (drive_mode 0 to 1) and "road_landing" bounces the body on its springs.
## The car stays a plain MeshInstance3D. Call these from the game as often as you like, at any moment:
##   FlyingCarModes.to_drive($Car3)   the wheels turn down onto the road, then the car lands on its springs
##   FlyingCarModes.to_hover($Car3)   the wheels turn back flat and lift the car, the beams under them come back
## A call the car is already following does nothing, and a change of mind turns the wheels back from where they are.
## The car's AnimationPlayer may run at any speed_scale of 0 or more and in its own process mode. To stop a car in time,
## set its speed_scale to 0 (the wheels and springs hold; rotors and jets run on). Never call its pause() or stop():
## stop() snaps the car back to the start of what it plays, and after pause() the next call either drops the blend that
## settles the springs of a landing cut short or, on the road, leaves them sunk.
## The calls leave engine_power as it is: to lift a parked car (engine_power 0), set it to 1 too, or it hovers dark.
## Do not play the two animations yourself: play() restarts the turn from its far end, and a landing has to follow.
## The high-tech car has no animations: a call on it logs an error and changes nothing.

const TURN := &"wheels_pivot"
const LANDING := &"road_landing"
const SPRINGS_SHOW := 0.8 # from this drive_mode up, the shaders show the springs: springs_shown() in car_settings.gdshaderinc
const CANCELLED := &"flying_car_modes_cancelled" # on a look whose to_drive a to_hover took back

## Per car (its instance id), the look of its to_drive that waits for the springs to hide: a tween that looks again.
## The waiting to_drive is the look, and nothing of it goes on the car: a scene saved meanwhile stores none of it.
static var _looks := {}


## The wheels turn down onto the road, from where they are, then the car lands on its springs.
static func to_drive(car: MeshInstance3D) -> void:
	var player := _player(car)
	if player == null:
		return
	var mode := _drive_mode(car)
	if player.current_animation == LANDING or (mode >= 1.0 and not player.is_playing()):
		return # landing, or on the road
	if _lifting_off(car, player) and mode > SPRINGS_SHOW:
		# The springs of the landing cut short still show, and settle in a blend that a new play() would drop.
		# Look again once the wheels have moved on: the springs hide within the last fifth of the turn back up.
		_drive_when_the_wheels_move_on(car, player)
		return
	player.play(TURN) # on its way down already, this changes nothing: the turn goes on, with its one landing queued
	player.seek(mode * _length(player), true) # play() alone would start from drive_mode 0
	player.queue(LANDING)


## The wheels turn back flat, from where they are, and lift the car; the beams under them come back.
static func to_hover(car: MeshInstance3D) -> void:
	var player := _player(car)
	if player == null:
		return
	var look: Tween = _looks.get(car.get_instance_id())
	if look != null:
		look.set_meta(CANCELLED, true) # a change of mind cancels a to_drive that waits
	var mode := _drive_mode(car)
	if (mode <= 0.0 and not player.is_playing()) or _lifting_off(car, player):
		return # hovering, or lifting off: a new play would drop the blend that settles its springs
	player.play_backwards(TURN)
	player.seek(mode * _length(player), true) # play_backwards() alone would start from drive_mode 1


## Calls to_drive again once the AnimationPlayer has moved the wheels on (within a frame), unless to_hover comes first.
## A call makes a new look only when the car has no running one, and only the newest look of a car acts: a look the
## game paused or stopped, played again, acts only if no newer one was made meanwhile and no to_hover came.
## The look is a tween of that AnimationPlayer: it follows its speed and its pause mode, waits while the car is out of
## the scene, and goes when the car is freed.
static func _drive_when_the_wheels_move_on(car: MeshInstance3D, player: AnimationPlayer) -> void:
	var id := car.get_instance_id()
	var look: Tween = _looks.get(id)
	if look != null and look.is_valid() and look.is_running():
		look.remove_meta(CANCELLED) # to the road after all: it will look
		return
	for other in _looks.keys(): # looks that are gone: their car was freed, or the game killed them
		if not (_looks[other] as Tween).is_valid():
			_looks.erase(other)
	look = player.create_tween()
	_looks[id] = look
	look.tween_callback(func() -> void:
		if _looks.get(id) != look:
			return # a newer look took over from this one, which the game had paused or stopped
		_looks.erase(id) # first, so that a to_drive that has to wait again makes a new look
		if not look.has_meta(CANCELLED):
			to_drive(car))


## The turn back up has taken over from a landing cut short, and its springs still settle: only then do they move
## while the wheels turn. This holds at any speed of the AnimationPlayer of 0 or more.
static func _lifting_off(car: MeshInstance3D, player: AnimationPlayer) -> bool:
	if player.current_animation != TURN or not player.is_playing():
		return false
	var springs = car.get_instance_shader_parameter("suspension")
	return springs != null and springs != Vector3.ZERO


static func _player(car: MeshInstance3D) -> AnimationPlayer:
	var player := car.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player == null:
		push_error("FlyingCarModes: %s has no AnimationPlayer: only the small and sport car switch modes" % car.name)
	return player


static func _length(player: AnimationPlayer) -> float:
	return player.get_animation(TURN).length


static func _drive_mode(car: MeshInstance3D) -> float:
	var mode = car.get_instance_shader_parameter("drive_mode")
	return 0.0 if mode == null else mode # never set: the shaders use 0

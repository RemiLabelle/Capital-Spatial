@tool
extends Node3D
## The socket in the right hand of a Docker, which carries the extraction drill. docker_import.gd gives it this script.
##
## Every clip of the Docker keys drill_weight: 1 in Drill, 0 in the others. A blend from one clip to another mixes it,
## and the drill shows only once Drill weighs all but nothing less than 1, when the mitts are on its grips. The drill is a
## metre long from the right hand: shown at half weight, as a plain "visible" key would, it hangs from a hand still on its
## way, and even with a tenth of Walk left in the pose its point dips 3 cm into the ground.

## How much Drill weighs at the moment, from 0 to 1, from which the drill shows.
const SHOWN := 0.99

## How much the clips that play hold the drill, from 0 (put away) to 1 (in the hands).
@export_range(0.0, 1.0) var drill_weight := 0.0:
	set(value):
		drill_weight = value
		visible = value >= SHOWN

extends "res://tests/route_test.gd"
## Tests of the traffic at a crossing (scripts/routes): the light cycle of a TrafficSignal, followers that stop at
## its StopLine checkpoints, and FollowDistance kept behind followers of other routes in the same lane.
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --headless --path . --fixed-fps 240 -s tests/traffic_test.gd   (see route_test.gd for why)
## It uses the helpers of route_test.gd (record, place_markers, add_follower, check...): each test builds a tiny
## scene in code, lets it play sped up, and checks what a camera would see.
## Prints one line per check and quits with 1 if one fails.

const SIGNAL := "res://scripts/routes/TrafficSignal.cs"
const STOP_LINE := "res://scripts/routes/StopLine.cs"
# TrafficPhase
const NS_GREEN := 0
const NS_YELLOW := 1
const ALL_RED_AFTER_NS := 2
const EW_GREEN := 3
const EW_YELLOW := 4
const ALL_RED_AFTER_EW := 5
# TrafficGroup
const NORTH_SOUTH := 0
const EAST_WEST := 1
# LampColor, and the lamp mesh that shows each colour
const GREEN := 0
const YELLOW := 1
const RED := 2
const LAMPS := ["GoLight", "WaitLight", "StopLight"]
# What each group sees in each phase: [north-south, east-west]
const SEEN := [[GREEN, RED], [YELLOW, RED], [RED, RED], [RED, GREEN], [RED, YELLOW], [RED, RED]]
const ON_LINE := 0.01 # metres: closer than this, a follower stands on its stop line


func _initialize() -> void:
	OS.add_logger(output)
	if not await runs_at_fixed_fps():
		quit(1)
		return
	await set_speed_up(TIMING_SPEED_UP)
	await test_signal_cycles_through_its_six_phases()
	await test_signal_playing_off_freezes_it_in_its_start_phase()
	await test_signal_turned_off_mid_cycle_holds_its_start_time()
	await test_signal_without_cycle_time_stays_put()
	await test_stop_line_without_signal_is_a_plain_marker()
	await test_yellow_light_goes_through_only_within_the_stopping_distance()
	await test_follower_at_rest_waits_for_green_after_going_through_on_yellow()
	await set_speed_up(SPEED_UP)
	await test_signal_phases_shorter_than_a_frame_are_passed_in_order()
	await test_stop_line_on_a_loop_holds_each_lap()
	await test_stop_line_closing_a_loop_holds_on_red()
	await test_walkers_start_across_only_when_they_can_clear_it()
	test_lamp_and_may_go_in_each_phase()
	await test_empty_lamp_name_is_left_alone()
	await test_follower_arriving_on_red_stops_on_the_line_and_leaves_on_green()
	await test_yellow_light_too_close_goes_through_far_enough_stops()
	await test_queue_at_a_red_line_keeps_its_gaps_and_stands()
	await test_merging_routes_keep_the_follow_distance()
	await test_restart_waits_until_its_start_is_clear()
	await test_followers_meeting_in_a_shared_lane_make_nothing_in_play()
	await set_speed_up(TIMING_SPEED_UP)
	await test_followers_meeting_where_lanes_join_take_turns()
	await set_speed_up(SPEED_UP)
	await test_follower_waiting_before_a_join_does_not_hold_up_the_lane()
	await test_followers_held_before_a_join_leave_the_lane_free()
	await test_follower_standing_on_one_spot_blocks_the_lane()
	await test_followers_of_two_routes_on_one_spot_go_one_after_the_other()
	await test_follower_stops_behind_one_of_another_route_standing_in_its_lane()
	await test_follower_stops_behind_one_standing_in_a_shared_bend()
	await test_parallel_lanes_do_not_brake_for_each_other()
	await test_near_lanes_and_shallow_crossings_are_not_one_lane()
	await test_opposite_and_crossing_followers_are_ignored()
	await test_followers_keep_their_scale()
	await test_gap_keeping_work_per_follower_stays_flat()
	check(output.errors.is_empty(), "test_traffic_prints_no_error", "errors: %s" % [first_lines(output.errors)])
	Engine.time_scale = 1.0
	OS.remove_logger(output)
	quit(1 if failed else 0)


## Green 2 s and 3 s, yellow 1 s, all red 0.5 s. A light without a WaitLight and an empty slot in the lights are
## skipped (the check that nothing printed an error is at the end).
func test_signal_cycles_through_its_six_phases() -> void:
	var stage := new_stage()
	var north := traffic_light(stage, LAMPS)
	var east := traffic_light(stage, LAMPS)
	var no_wait_lamp := traffic_light(stage, ["GoLight", "StopLight"])
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 2.0, "EastWestGreenTime": 3.0, "YellowTime": 1.0,
			"AllRedTime": 0.5}, [north, null, no_wait_lamp], [east])
	var sent := []
	crossing.connect("PhaseChanged", func(phase: int): sent.append(phase))
	var frames := await record([north], 10.3, func(_node):
			return [crossing.get("Phase"), shown(north), shown(east), shown(no_wait_lamp)])
	var changes := []
	for i in range(1, frames.size()):
		if frames[i].seen[0][0] != frames[i - 1].seen[0][0]:
			changes.append([frames[i].seen[0][0], frames[i].t])
	# Each phase and how long it lasts, from one change to the next.
	var expected := [[NS_YELLOW, 1.0], [ALL_RED_AFTER_NS, 0.5], [EW_GREEN, 3.0], [EW_YELLOW, 1.0],
			[ALL_RED_AFTER_EW, 0.5], [NS_GREEN, 2.0], [NS_YELLOW, INF]]
	var phases := changes.map(func(c): return c[0])
	var lasted := []
	for k in changes.size() - 1:
		lasted.append(snappedf(changes[k + 1][1] - changes[k][1], 0.001))
	var worst := 0.0
	for k in mini(lasted.size(), expected.size()):
		worst = maxf(worst, absf(lasted[k] - expected[k][1]))
	check(frames[0].seen[0][0] == NS_GREEN and phases == expected.map(func(e): return e[0]) and worst <= 0.07,
			"test_signal_cycles_through_its_six_phases",
			"from %s through %s lasting %s s, each within %.3f s of its set time" % [frames[0].seen[0][0], phases, lasted, worst])
	check(sent == phases, "test_signal_sends_phase_changed_once_per_change", "sent %s" % [sent])
	var wrong := []
	for f in frames:
		var phase = f.seen[0][0]
		var want := [lit(SEEN[phase][0], LAMPS), lit(SEEN[phase][1], LAMPS), lit(SEEN[phase][0], ["GoLight", "StopLight"])] \
				if phase is int else []
		if [f.seen[0][1], f.seen[0][2], f.seen[0][3]] != want and wrong.is_empty():
			wrong.append("at %.2f s in phase %s: %s, expected %s" % [f.t, phase, f.seen[0].slice(1), want])
	check(wrong.is_empty(), "test_signal_shows_one_lamp_per_light",
			"%d frames, each light shows the lamp of its group's colour and its pole%s" % [frames.size(),
			"" if wrong.is_empty() else ", but " + wrong[0]])
	await free_stage(stage)


## The client films a cutscene at the crossing: not playing, the signal stands in StartPhase, StartTime into it.
func test_signal_playing_off_freezes_it_in_its_start_phase() -> void:
	var stage := new_stage()
	var north := traffic_light(stage, LAMPS)
	var east := traffic_light(stage, LAMPS)
	var crossing := add_signal(stage, {"YellowTime": 1.0, "AllRedTime": 0.5, "StartPhase": EW_YELLOW, "StartTime": 0.4,
			"Playing": false}, [north], [east])
	var sent := []
	crossing.connect("PhaseChanged", func(phase: int): sent.append(phase))
	var see := func(_node): return [crossing.get("Phase"), crossing.get("TimeLeft"), shown(north), shown(east)]
	var frozen := await record([north], 3.0, see)
	var held := unique(frozen.map(func(f): return [f.seen[0][0], f.seen[0][2], f.seen[0][3]]))
	var left := unique(frozen.map(func(f): return f.seen[0][1]))
	var time_left_ok := left.all(func(t): return t is float and absf(t - 0.6) < 0.001)
	check(held == [[EW_YELLOW, lit(RED, LAMPS), lit(YELLOW, LAMPS)]] and time_left_ok and sent.is_empty(),
			"test_signal_playing_off_freezes_it_in_its_start_phase",
			"for 3 s: phase and lamps %s, time left %s (yellow 1 s, start time 0.4 s), sent %s" % [held, left, sent])
	crossing.set("Playing", true)
	var played := await record([north], 1.5, see)
	var change := first_frame(played, func(f): return f.seen[0][0] != EW_YELLOW)
	var after: float = played[change].t if change >= 0 else INF
	check(change >= 0 and played[change].seen[0][0] == ALL_RED_AFTER_EW and absf(after - 0.6) <= 0.07,
			"test_signal_playing_again_goes_on_from_its_start_time",
			"turned %s after %.3f s (0.6 s of yellow left)" % [played[change].seen[0][0] if change >= 0 else null, after])
	await free_stage(stage)


## The client stops the cycle after it has run a while: the lights go back to StartPhase, StartTime into it, and
## carry on from there once playing again.
func test_signal_turned_off_mid_cycle_holds_its_start_time() -> void:
	var stage := new_stage()
	var north := traffic_light(stage, LAMPS)
	# East-west yellow 0.4 s in: 0.6 s of yellow, 0.5 s all red, then north-south green, which it is in at 2.7 s.
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 2.0, "EastWestGreenTime": 2.0, "YellowTime": 1.0,
			"AllRedTime": 0.5, "StartPhase": EW_YELLOW, "StartTime": 0.4}, [north])
	var see := func(_node): return [crossing.get("Phase"), snappedf(crossing.get("TimeLeft"), 0.001)]
	var ran := await record([north], 2.7, see)
	crossing.set("Playing", false)
	var frozen := await record([north], 1.0, see)
	var held := unique(frozen.slice(1).map(func(f): return f.seen[0]))
	crossing.set("Playing", true)
	var played := await record([north], 1.5, see)
	var change := first_frame(played, func(f): return f.seen[0][0] != EW_YELLOW)
	var after: float = played[change].t if change >= 0 else INF
	check(ran[-1].seen[0][0] == NS_GREEN and held == [[EW_YELLOW, 0.6]] and absf(after - 0.6) <= 0.07,
			"test_signal_turned_off_mid_cycle_holds_its_start_time",
			"turned off in phase %s, it held %s (east-west yellow, 0.6 s left), and changed %.3f s after playing again"
			% [ran[-1].seen[0][0], held, after])
	await free_stage(stage)


## Every duration 0: there is no cycle to go through. The signal stays in StartPhase and sends nothing, so a script
## that waits for a phase change is not called hundreds of times a second.
func test_signal_without_cycle_time_stays_put() -> void:
	var stage := new_stage()
	var north := traffic_light(stage, LAMPS)
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 0.0, "EastWestGreenTime": 0.0, "YellowTime": 0.0,
			"AllRedTime": 0.0, "StartPhase": EW_GREEN}, [north])
	var sent := []
	crossing.connect("PhaseChanged", func(phase: int): sent.append(phase))
	var frames := await record([north], 1.0, func(_node): return [crossing.get("Phase"), shown(north)])
	var seen := unique(frames.map(func(f): return f.seen[0]))
	check(seen == [[EW_GREEN, lit(RED, LAMPS)]] and sent.is_empty(), "test_signal_without_cycle_time_stays_put",
			"for 1 s with all durations 0: phase and lamps %s, sent %d changes" % [seen, sent.size()])
	await free_stage(stage)


## Yellow and all red shorter than a frame: each phase is still sent once, in order, and a frame never shows a
## phase that is already over (its TimeLeft would be 0).
func test_signal_phases_shorter_than_a_frame_are_passed_in_order() -> void:
	var stage := new_stage()
	var north := traffic_light(stage, LAMPS)
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 1.0, "EastWestGreenTime": 1.0, "YellowTime": 0.01,
			"AllRedTime": 0.01}, [north])
	var sent := []
	crossing.connect("PhaseChanged", func(phase: int): sent.append(phase))
	var frames := await record([north], 6.0, func(_node): return [crossing.get("Phase"), crossing.get("TimeLeft")])
	var in_order := range(1, sent.size()).all(func(k): return sent[k] == (sent[k - 1] + 1) % 6)
	var over := frames.filter(func(f): return f.seen[0][1] <= 0.0).map(func(f): return f.seen[0][0])
	var longest := 0.0
	for i in frames.size() - 1:
		longest = maxf(longest, frames[i + 1].t - frames[i].t)
	check(sent.size() >= 12 and sent[0] == NS_YELLOW and in_order and over.is_empty() and longest > 0.02,
			"test_signal_phases_shorter_than_a_frame_are_passed_in_order",
			"frames up to %.3f s long, yellow and all red 0.01 s: sent %d changes in order: %s, frames showing a phase that was over: %s"
			% [longest, sent.size(), in_order, over])
	await free_stage(stage)


## A lamp name left empty means the lights have no such lamp: the others still work, without error.
func test_empty_lamp_name_is_left_alone() -> void:
	var stage := new_stage()
	var north := traffic_light(stage, LAMPS)
	var earlier := output.errors.size()
	add_signal(stage, {"StartPhase": NS_YELLOW, "Playing": false, "WaitLightName": ""}, [north])
	await process_frame
	var errors := first_lines(output.errors.slice(earlier))
	check(shown(north) == ["Pole", "WaitLight"] and errors.is_empty(), "test_empty_lamp_name_is_left_alone",
			"on yellow with no yellow lamp name, shows %s (all lit to begin with), errors: %s" % [shown(north), errors])
	await free_stage(stage)


## Read as soon as the signals are in the scene: a signal shows its StartPhase from the start.
func test_lamp_and_may_go_in_each_phase() -> void:
	var stage := new_stage()
	var wrong := []
	for phase in SEEN.size():
		var north := traffic_light(stage, LAMPS)
		var east := traffic_light(stage, LAMPS)
		var crossing := add_signal(stage, {"StartPhase": phase, "Playing": false}, [north], [east])
		var got := [crossing.call("Lamp", NORTH_SOUTH), crossing.call("Lamp", EAST_WEST),
				crossing.call("MayGo", NORTH_SOUTH), crossing.call("MayGo", EAST_WEST), shown(north), shown(east)]
		var want := [SEEN[phase][0], SEEN[phase][1], SEEN[phase][0] == GREEN, SEEN[phase][1] == GREEN,
				lit(SEEN[phase][0], LAMPS), lit(SEEN[phase][1], LAMPS)]
		if got != want:
			wrong.append("phase %d: %s, expected %s" % [phase, got, want])
	check(wrong.is_empty(), "test_lamp_and_may_go_in_each_phase",
			"Lamp, MayGo and the lamps shown for both groups in the 6 phases%s" % ("" if wrong.is_empty() else ": " + str(wrong)))
	stage.queue_free()


## It first sees its line while the light is red: it stops on the line, waits, and sets off on green.
func test_follower_arriving_on_red_stops_on_the_line_and_leaves_on_green() -> void:
	var stage := new_stage()
	var crossing := add_signal(stage, {"StartPhase": EW_GREEN, "EastWestGreenTime": 6.0, "YellowTime": 1.0, "AllRedTime": 0.5})
	var markers := lane(stage, 0.0, 40.0, 80.0, crossing)
	var line: Vector3 = markers[1].global_position
	var braking := 4.0
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "Speed": 8.0, "Braking": braking, "StartOffset": 20.0})
	var frames := await record([car], 10.0, func(_node): return crossing.get("Phase"))
	var green := first_frame(frames, func(f): return f.seen[0] == NS_GREEN)
	var green_time: float = frames[green].t if green >= 0 else INF
	var before := frames.filter(func(f): return f.t < green_time)
	var rest: Vector3 = before[-1].pos[0]
	var crossed_on_red := before.any(func(f): return f.pos[0].x > line.x + ON_LINE)
	var stood := time_on_line(frames, 0, line)
	var left := first_frame(frames, func(f): return f.t >= green_time and f.pos[0].x > line.x + ON_LINE)
	var leave_time: float = frames[left].t - green_time if left >= 0 else INF
	var hardest := 0.0
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 0))
	check(not crossed_on_red and rest.distance_to(line) < ON_LINE and stood > 1.0 and leave_time <= 0.5,
			"test_follower_arriving_on_red_stops_on_the_line_and_leaves_on_green",
			"stood %.2f s on the line, %.4f m from it, crossed on red: %s; set off %.2f s after green (at %.2f s)"
			% [stood, rest.distance_to(line), crossed_on_red, leave_time, green_time])
	check(hardest <= braking * 1.1, "test_follower_brakes_for_a_red_line_within_its_braking",
			"hardest braking %.2f m/s² (Braking %.1f m/s²)" % [hardest, braking])
	await free_stage(stage)


## At 8 m/s braking at 5 m/s² a follower needs 6.4 m to stop. When the light turns yellow one is 3 m from its
## line: it goes on through, as drivers do. The other is 20 m from its line: it stops on it.
func test_yellow_light_too_close_goes_through_far_enough_stops() -> void:
	var stage := new_stage()
	# North-south turns yellow after 2 s, and is red from 5 s to 13 s.
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 10.0, "StartTime": 8.0, "YellowTime": 3.0,
			"AllRedTime": 1.0, "EastWestGreenTime": 3.0})
	var braking := 5.0
	var settings := {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0, "Braking": braking}
	var close_lane := lane(stage, 0.0, 60.0, 120.0, crossing)
	var far_lane := lane(stage, 10.0, 60.0, 120.0, crossing)
	var close := add_follower(stage, FOLLOWER, close_lane, settings.merged({"StartOffset": 60.0 - 16.0 - 3.0}))
	var far := add_follower(stage, FOLLOWER, far_lane, settings.merged({"StartOffset": 60.0 - 16.0 - 20.0}))
	var frames := await record([close, far], 8.0, func(_node): return crossing.get("Phase"))
	var crossing_frame := first_frame(frames, func(f): return f.pos[0].x > 60.0)
	var crossed_in: Variant = frames[crossing_frame].seen[0] if crossing_frame >= 0 else null
	var slowest := INF
	for i in range(1, maxi(crossing_frame, 1)):
		slowest = minf(slowest, measured_speed(frames, i, 0))
	check(crossing_frame >= 0 and crossed_in != NS_GREEN and slowest >= 7.5,
			"test_yellow_light_too_close_goes_through",
			"crossed its line in phase %s, never slower than %.2f m/s before it" % [crossed_in, slowest])
	var line: Vector3 = far_lane[1].global_position
	var rest: Vector3 = frames[-1].pos[1]
	var hardest := 0.0
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 1))
	check(rest.distance_to(line) < ON_LINE and time_on_line(frames, 1, line) > 1.0 and hardest <= braking * 1.1,
			"test_yellow_light_far_enough_stops_on_the_line",
			"ends %.4f m from its line after standing on it %.2f s, hardest braking %.2f m/s² (Braking %.1f m/s²)"
			% [rest.distance_to(line), time_on_line(frames, 1, line), hardest, braking])
	await free_stage(stage)


## At 8 m/s braking at 5 m/s² a follower needs 6.4 m to stop. When the light turns yellow one is 5.5 m from its
## line: it goes through. The other is 7.5 m from it: it can stop, so it does, on the line. Short frames, so a
## frame of travel (about 0.1 m) cannot carry either across 6.4 m.
func test_yellow_light_goes_through_only_within_the_stopping_distance() -> void:
	var stage := new_stage()
	# North-south turns yellow after 2 s, and is red from 5 s to 13 s.
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 10.0, "StartTime": 8.0, "YellowTime": 3.0,
			"AllRedTime": 1.0, "EastWestGreenTime": 3.0})
	var braking := 5.0
	var settings := {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0, "Braking": braking}
	var near_lane := lane(stage, 20.0, 60.0, 120.0, crossing)
	var far_lane := lane(stage, 30.0, 60.0, 120.0, crossing)
	var near := add_follower(stage, FOLLOWER, near_lane, settings.merged({"StartOffset": 60.0 - 16.0 - 5.5}))
	var far := add_follower(stage, FOLLOWER, far_lane, settings.merged({"StartOffset": 60.0 - 16.0 - 7.5}))
	var frames := await record([near, far], 7.0, func(_node): return crossing.get("Phase"))
	var crossed := first_frame(frames, func(f): return f.pos[0].x > 60.0 + ON_LINE)
	var line: Vector3 = far_lane[1].global_position
	var stood := time_on_line(frames, 1, line)
	var hardest := 0.0
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 1))
	check(crossed >= 0 and frames[crossed].seen[0] == NS_YELLOW and stood > 1.0 and hardest <= braking * 1.1,
			"test_yellow_light_goes_through_only_within_the_stopping_distance",
			"5.5 m away it crossed in phase %s; 7.5 m away it stood %.2f s on its line, braking up to %.2f m/s² (Braking %.1f)"
			% [frames[crossed].seen[0] if crossed >= 0 else null, stood, hardest, braking])
	await free_stage(stage)


## A follower too close to stop at the yellow goes through, but here it is brought to rest before its line (a
## cutscene stops it) until the crossing traffic has green. From rest it can stop: it waits on the line for green.
func test_follower_at_rest_waits_for_green_after_going_through_on_yellow() -> void:
	var stage := new_stage()
	# North-south turns yellow after 1 s; east-west green from 5 s to 7 s; north-south green again at 11 s.
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 3.0, "StartTime": 2.0, "YellowTime": 3.0, "AllRedTime": 1.0,
			"EastWestGreenTime": 2.0})
	var markers := lane(stage, 0.0, 40.0, 80.0, crossing)
	var line: Vector3 = markers[1].global_position
	# 2.4 m from its line at the yellow: it needs 6.4 m to stop, so it goes on.
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0, "Braking": 5.0,
			"StartOffset": 40.0 - 8.0 - 2.4})
	while crossing.get("Phase") != NS_YELLOW:
		await process_frame
	await process_frame
	car.set("Playing", false)
	var rested: float = car.global_position.x
	while crossing.get("Phase") != EW_GREEN:
		await process_frame
	car.set("Playing", true)
	var frames := await record([car], 8.0, func(_node): return crossing.get("Phase"))
	var crossed := first_frame(frames, func(f): return f.pos[0].x > line.x + ON_LINE)
	var crossed_in: Variant = frames[crossed].seen[0] if crossed >= 0 else null
	check(rested < line.x and crossed >= 0 and crossed_in == NS_GREEN and time_on_line(frames, 0, line) > 1.0,
			"test_follower_at_rest_waits_for_green_after_going_through_on_yellow",
			"brought to rest %.2f m before its line, then stood %.2f s on it and crossed in phase %s (north-south green %d)"
			% [line.x - rested, time_on_line(frames, 0, line), crossed_in, NS_GREEN])
	await free_stage(stage)


## A loop whose checkpoint 0 is a stop line, 80 m round at 12 m/s (6.7 s a lap), with a 12 s light cycle. At the
## first yellow it is 5 m from the line and goes through; the next two laps reach the line on red: it stops on it
## each time, and crosses on green.
func test_stop_line_on_a_loop_holds_each_lap() -> void:
	var stage := new_stage()
	# North-south: yellow at 1 s, red from 3 s, green 10 s to 14 s, yellow to 16 s, green again at 23 s.
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 4.0, "StartTime": 3.0, "YellowTime": 2.0, "AllRedTime": 1.0,
			"EastWestGreenTime": 3.0})
	var line := stop_line(stage, Vector3(10, 0, 0), crossing)
	var corners := place_markers(stage, [Vector3(20, 0, 0), Vector3(20, 0, 20), Vector3(0, 0, 20), Vector3.ZERO])
	var car := add_follower(stage, FOLLOWER, [line] + corners, {"EndMode": LOOP, "Speed": 12.0, "Acceleration": 0.0,
			"Braking": 5.0, "CornerRadius": 0.0, "CornerGrip": 0.0, "StartOffset": 80.0 - 5.0 - 12.0})
	var frames := await record([car], 25.0, func(_node): return crossing.get("Phase"))
	var crossings := []
	var stops := 0
	for i in range(1, frames.size()):
		var p: Vector3 = frames[i].pos[0]
		var before: Vector3 = frames[i - 1].pos[0]
		if absf(p.z) < ON_LINE and before.x <= 10.0 + ON_LINE and p.x > 10.0 + ON_LINE:
			crossings.append(frames[i].seen[0])
		if p.distance_to(line.global_position) < ON_LINE and before.distance_to(line.global_position) >= ON_LINE:
			stops += 1
	check(crossings.size() >= 3 and crossings[0] == NS_YELLOW and crossings.slice(1).all(func(c): return c == NS_GREEN)
			and stops >= 2, "test_stop_line_on_a_loop_holds_each_lap",
			"crossed its line in phases %s (first on the yellow it was too close to stop at, then only green %d); stopped on it %d times"
			% [crossings, NS_GREEN, stops])
	await free_stage(stage)


## A loop may close by repeating its first marker; here that last checkpoint is a stop line. On red the follower
## stands on it lap after lap, and goes on once its light is green.
func test_stop_line_closing_a_loop_holds_on_red() -> void:
	var stage := new_stage()
	var crossing := add_signal(stage, {"StartPhase": EW_GREEN, "Playing": false})
	var corners := place_markers(stage, [Vector3(0, 0, 40), Vector3(20, 0, 40), Vector3(20, 0, 60), Vector3(0, 0, 60)])
	var line := stop_line(stage, Vector3(0, 0, 40), crossing)
	var car := add_follower(stage, FOLLOWER, corners + [line], {"EndMode": LOOP, "Speed": 8.0, "Braking": 5.0,
			"CornerRadius": 0.0, "CornerGrip": 0.0, "StartOffset": 30.0})
	var red := await record([car], 14.0)
	var arrived := first_frame(red, func(f): return f.pos[0].distance_to(line.global_position) < ON_LINE)
	var left_on_red := arrived >= 0 and red.slice(arrived).any(func(f): return f.pos[0].distance_to(line.global_position) >= ON_LINE)
	var stood := time_on_line(red, 0, line.global_position)
	crossing.set("StartPhase", NS_GREEN)
	var green := await record([car], 2.0)
	var went: bool = green[-1].pos[0].distance_to(line.global_position) > 1.0
	check(arrived >= 0 and not left_on_red and stood > 4.0 and went, "test_stop_line_closing_a_loop_holds_on_red",
			"stood %.2f s on the line that closes the loop, left it on red: %s; went on once green: %s" % [stood, left_on_red, went])
	await free_stage(stage)


## People need 10.8 s to cross a 14 m road at 1.3 m/s: more than the yellow and the all red (6 s). A walker starts
## across only if it is over before the crossing traffic gets green, so those that reach the kerb late in their
## green wait for the next one. Nobody is on the road while the crossing traffic has green or yellow.
func test_walkers_start_across_only_when_they_can_clear_it() -> void:
	var stage := new_stage()
	# North-south green for 12 s, 3 s yellow, 3 s all red: east-west green and yellow from 18 s to 27 s.
	var crossing := add_signal(stage, {"NorthSouthGreenTime": 12.0, "YellowTime": 3.0, "AllRedTime": 3.0,
			"EastWestGreenTime": 6.0})
	var green_left := [9.0, 6.0, 3.0, 1.0] # when each walker reaches its kerb, 2 s after setting off
	var walkers := []
	for k in green_left.size():
		var x := k * 4.0
		var kerb := stop_line(stage, Vector3(x, 0, 0), crossing, {"CrossingLength": 14.0})
		var ends := place_markers(stage, [Vector3(x, 0, -2.6), Vector3(x, 0, 20)])
		walkers.append(add_follower(stage, NPC, [ends[0], kerb, ends[1]], {"EndMode": STOP, "Acceleration": 0.0,
				"StartDelay": 12.0 - green_left[k] - 2.0}, npc_body()))
	var frames := await record(walkers, 44.0, func(_node): return crossing.get("Phase"))
	var on_road := []
	for f in frames:
		for k in walkers.size():
			var z: float = f.pos[k].z
			if f.seen[0] in [EW_GREEN, EW_YELLOW] and z > ON_LINE and z < 14.0 - ON_LINE and on_road.size() < 4:
				on_road.append("walker %d at z = %.1f at %.1f s" % [k, z, f.t])
	var over := range(walkers.size()).all(func(k): return frames[-1].pos[k].z > 14.0)
	var before_cross_green := frames.filter(func(f): return f.t < 18.0)
	var went_at_once := range(walkers.size()).filter(func(k): return before_cross_green[-1].pos[k].z > 14.0)
	check(on_road.is_empty() and over and went_at_once == [0, 1], "test_walkers_start_across_only_when_they_can_clear_it",
			"reaching the kerb with %s s of green left: across before the crossing traffic's green: walkers %s; on the road while it could go: %s; all across in the end: %s"
			% [green_left, went_at_once, on_road, over])
	await free_stage(stage)


## Three NPCs and three cars queue at a red line. The first stands on the line, the others FollowDistance apart;
## held there, NPCs idle and cars show their stopped engine. On green they leave in order, keeping their gaps.
func test_queue_at_a_red_line_keeps_its_gaps_and_stands() -> void:
	var stage := new_stage()
	var crossing := add_signal(stage, {"StartPhase": EW_GREEN, "Playing": false})
	var walk := lane(stage, 0.0, 12.0, 20.0, crossing)
	var road := lane(stage, 20.0, 40.0, 80.0, crossing)
	var people := {"EndMode": STOP, "FollowDistance": 1.5}
	var cars := {"EndMode": STOP, "FollowDistance": 6.0, "EnginePowerMoving": 1.0, "EnginePowerStopped": 0.25,
			"HoverAmplitude": 0.0}
	var nodes := []
	for offset in [6.0, 3.0, 0.0]:
		nodes.append(add_follower(stage, NPC, walk, people.merged({"StartOffset": offset}), npc_body()))
	for offset in [20.0, 10.0, 0.0]:
		nodes.append(add_follower(stage, VEHICLE, road, cars.merged({"StartOffset": offset}), engine_car()))
	var see := func(node: Node3D):
		return see_animation(node) if node.has_node("AnimationPlayer") else [node.get_instance_shader_parameter("engine_power")]
	var red := await record(nodes, 9.0, see)
	var stands := []
	for n in nodes.size():
		stands.append(snappedf(red[-1].pos[n].x, 0.01))
	var want := [12.0, 10.5, 9.0, 40.0, 34.0, 28.0]
	var places_ok := range(nodes.size()).all(func(n): return absf(red[-1].pos[n].x - want[n]) <= (ON_LINE if n % 3 == 0 else 0.3))
	check(places_ok, "test_queue_at_a_red_line_stands_at_its_gaps",
			"stands at x = %s (line at 12 and 40, follow distance 1.5 and 6: %s)" % [stands, want])
	var looks := {}
	var still_frames := 0
	for i in range(1, red.size() - 1):
		for n in nodes.size():
			if measured_speed(red, i - 1, n) < STILL and measured_speed(red, i, n) < STILL:
				still_frames += 1
				looks["%s %s" % ["npc" if n < 3 else "car", red[i].seen[n]]] = true
	var seen := looks.keys()
	seen.sort()
	check(seen == ["car [0.25]", 'npc ["Idle", 1.0]'], "test_queue_at_a_red_line_does_not_walk_or_drive_on_the_spot",
			"standing still in the queue (%d follower frames): %s" % [still_frames, seen])
	crossing.set("StartPhase", NS_GREEN)
	var green := await record(nodes, 8.0, see)
	var closest := [INF, INF] # NPCs, cars
	for f in red + green:
		for n in [0, 1, 3, 4]:
			var kind := 0 if n < 3 else 1
			closest[kind] = minf(closest[kind], f.pos[n].distance_to(f.pos[n + 1]))
	var all_through := range(nodes.size()).all(func(n): return green[-1].pos[n].x > want[n - n % 3] + 1.0)
	check(all_through and closest[0] >= 1.5 - 0.3 and closest[1] >= 6.0 - 0.3, "test_queue_leaves_on_green_keeping_its_gaps",
			"all through the line: %s; closest NPCs %.2f m (1.5), closest cars %.2f m (6)" % [all_through, closest[0], closest[1]])
	await free_stage(stage)


## Without a signal a stop line is a checkpoint like any other: passed at speed, or a stop when it has a wait.
func test_stop_line_without_signal_is_a_plain_marker() -> void:
	var stage := new_stage()
	var through := lane(stage, 0.0, 30.0, 60.0, null)
	var stopping := lane(stage, 10.0, 30.0, 60.0, null)
	var car := add_follower(stage, FOLLOWER, through, {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0})
	var bus := add_follower(stage, FOLLOWER, stopping, {"EndMode": STOP, "Speed": 8.0, "WaitTimes": PackedFloat32Array([0.0, 1.0, 0.0])})
	var frames := await record([car, bus], 7.0)
	var line: Vector3 = through[1].global_position
	var nearest := INF
	var slowest := INF
	for i in range(1, frames.size() - 1):
		nearest = minf(nearest, distance_to_segment(line, frames[i].pos[0], frames[i + 1].pos[0]))
		if absf(frames[i].pos[0].x - line.x) < 5.0:
			slowest = minf(slowest, measured_speed(frames, i, 0))
	var stay := time_on(frames, 1, stopping[1].global_position)
	check(nearest < ON_MARKER and slowest >= 8.0 * 0.98 and absf(stay - 1.0) <= 0.15,
			"test_stop_line_without_signal_is_a_plain_marker",
			"passed %.4f m from it, never slower than %.2f m/s near it (cruise 8); one with a 1 s wait stood %.3f s on it"
			% [nearest, slowest, stay])
	await free_stage(stage)


## A ramp joins a lane behind a slower follower of another route: the faster one keeps FollowDistance behind it,
## braking smoothly, as drivers keep their distance to any car ahead in their lane.
func test_merging_routes_keep_the_follow_distance() -> void:
	var stage := new_stage()
	var gap := 8.0
	var braking := 4.0
	var main := place_markers(stage, [Vector3.ZERO, Vector3(100, 0, 0)])
	var ramp := place_markers(stage, [Vector3(0, 0, 30), Vector3(40, 0, 0), Vector3(100, 0, 0)])
	var both := {"EndMode": STOP, "FollowDistance": gap, "Braking": braking, "CornerGrip": 0.0}
	var slow := add_follower(stage, FOLLOWER, main, both.merged({"Speed": 5.0, "StartOffset": 30.0}))
	var fast := add_follower(stage, FOLLOWER, ramp, both.merged({"Speed": 10.0}))
	var frames := await record([slow, fast], 17.0)
	var closest := INF
	var hardest := 0.0
	for i in frames.size() - 2:
		closest = minf(closest, frames[i].pos[0].distance_to(frames[i].pos[1]))
		hardest = maxf(hardest, -measured_acceleration(frames, i, 1))
	var queued: float = frames[-1].pos[0].distance_to(frames[-1].pos[1])
	check(closest >= gap - 0.3 and absf(queued - gap) <= 0.3, "test_merging_routes_keep_the_follow_distance",
			"never closer than %.2f m, queued %.2f m behind (follow distance %.1f)" % [closest, queued, gap])
	check(hardest <= braking * 1.1, "test_merging_follower_brakes_smoothly",
			"hardest braking %.2f m/s² (Braking %.1f m/s²)" % [hardest, braking])
	await free_stage(stage)


## A Restart follower jumps back to its first checkpoint only once the follower standing there has gone FollowDistance
## on: it waits at the end until then, so it never lands on another.
func test_restart_waits_until_its_start_is_clear() -> void:
	var stage := new_stage()
	var gap := 8.0
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(30, 0, 0)])
	var both := {"EndMode": RESTART, "FollowDistance": gap, "Speed": 8.0}
	var standing := add_follower(stage, FOLLOWER, markers, both.merged({"StartDelay": 10.0}))
	var jumping := add_follower(stage, FOLLOWER, markers, both.merged({"StartOffset": 15.0}))
	var frames := await record([standing, jumping], 16.0)
	var start := markers[0].global_position
	var jump := first_frame(frames, func(f): return f.pos[1].distance_to(start) < ON_MARKER)
	var clear := first_frame(frames, func(f): return f.pos[0].distance_to(start) >= gap)
	var landed: float = frames[jump].pos[0].distance_to(frames[jump].pos[1]) if jump > 0 else INF
	check(jump > 0 and clear > 0 and jump >= clear and landed >= gap - 0.5, "test_restart_waits_until_its_start_is_clear",
			"the one at the end jumped back at %.2f s, %.2f m from the one that stood on the start until 10 s (%.0f m away at %.2f s)"
			% [frames[jump].t if jump > 0 else INF, landed, gap, frames[clear].t if clear > 0 else INF])
	await free_stage(stage)


## Followers of two routes in one lane, far apart at the start, meet in play: the fast one catches up and keeps the gap.
## Nothing is worked out or made while they play, so no frame is long and no garbage is left to collect: the lanes they
## share are built when they come into the scene (a lane built on first meeting cost up to 8 ms in one frame), and
## looking along a lane makes no garbage.
func test_followers_meeting_in_a_shared_lane_make_nothing_in_play() -> void:
	var stage := new_stage()
	var gap := 8.0
	var ahead := place_markers(stage, [Vector3.ZERO, Vector3(500, 0, 0)])
	var behind := place_markers(stage, [Vector3(0, 0, 0.3), Vector3(500, 0, 0.3)])
	var both := {"EndMode": STOP, "FollowDistance": gap}
	# Where each one is is read from a plain child: reading a node with a C# script from here makes garbage of its own.
	var places := [Node3D.new(), Node3D.new()]
	var slow := add_follower(stage, FOLLOWER, ahead, both.merged({"Speed": 4.0, "StartOffset": 200.0}), carrying(places[0]))
	var fast := add_follower(stage, FOLLOWER, behind, both.merged({"Speed": 12.0}), carrying(places[1]))
	await record([], 1.0)
	var meter: RefCounted = load(GARBAGE_METER).new()
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes() # what reading the meter itself makes
	var before: int = meter.AllocatedBytes()
	var frames := await record(places, 40.0)
	var made: int = meter.AllocatedBytes() - before - reading
	var gaps: Array = frames.map(func(f): return f.pos[0].distance_to(f.pos[1]))
	# Following at 4 m/s it keeps the gap plus the 1.6 m it needs to brake to a stop (Braking 5).
	check(made == 0 and gaps[0] > 150.0 and gaps.min() >= gap - 0.3 and gaps[-1] < gap + 2.5,
			"test_followers_meeting_in_a_shared_lane_make_nothing_in_play",
			"%.0f m apart at first, never under %.2f m, %.2f m at the end (FollowDistance %.0f); %d bytes made in %d frames"
			% [gaps[0], gaps.min(), gaps[-1], gap, made, frames.size()])
	await free_stage(stage)


## A body for a follower with `child` under it.
func carrying(child: Node3D) -> Node3D:
	var body := Node3D.new()
	body.add_child(child)
	return body


## Two followers of different routes reach the place where their lanes join at about the same time: a right-angle
## turn into the lane (rounded), and side roads joining at 37° and 15°. One goes first and the other fits in
## FollowDistance behind it, braking no harder than Braking; neither waits for the other for good. Before the join
## they may pass side by side, each on its own road: never nearer than 3.5 m, centre to centre.
## Run at TIMING_SPEED_UP: followers move one after the other in a frame, each seeing where the others stood when it
## moved, so frames of 0.5 s of game time or more (a busy machine at 8x) can bring them 3.48 m apart or brake one at
## 6.8 m/s². At 1x that is a frame of half a second. Braking is measured over 50 ms of game time or more.
func test_followers_meeting_where_lanes_join_take_turns() -> void:
	var offsets := [-6.0, -3.0, -1.0, 0.0, 1.0, 3.0, 6.0]
	var results := []
	var worst := {"hardest": 0.0, "closest": INF, "lane_gap": INF, "all_through": true}
	for join in [[90.0, 12.0], [37.0, 4.0], [15.0, 4.0]]:
		var run := await merge_run(join[0], join[1], offsets)
		results.append("%d°: braking up to %.2f m/s², %.2f m apart at the closest, %.2f m along the lane, all through %s"
				% [join[0], run.hardest, run.closest, run.lane_gap, run.all_through])
		worst = {"hardest": maxf(worst.hardest, run.hardest), "closest": minf(worst.closest, run.closest),
				"lane_gap": minf(worst.lane_gap, run.lane_gap), "all_through": worst.all_through and run.all_through}
	check(worst.hardest <= 4.0 * 1.1 and worst.lane_gap >= 8.0 - 0.3 and worst.closest >= 3.5 and worst.all_through,
			"test_followers_meeting_where_lanes_join_take_turns",
			"setting off %s m apart (Braking 4, FollowDistance 8): %s" % [offsets, results])


## Two followers of different routes reach where their lanes join, one pair per offset, each pair on its own lane
## far from the others: one on the lane along +X, the other on a side road joining it at `angle` degrees, rounded
## by `radius`. Both set off 60 m before the join, then the one on the lane `offset` metres on (the other one on its
## road when the offset is below 0).
func merge_run(angle: float, radius: float, offsets: Array) -> Dictionary:
	var stage := new_stage()
	var settings := {"EndMode": STOP, "Speed": 8.0, "Braking": 4.0, "FollowDistance": 8.0, "CornerRadius": radius}
	var nodes := []
	for k in offsets.size():
		var join := Vector3(60, 0, k * 300.0)
		var side_start := join + Vector3(-cos(deg_to_rad(angle)), 0, sin(deg_to_rad(angle))) * 60.0
		var lane_end := join + Vector3(100, 0, 0)
		nodes.append(add_follower(stage, FOLLOWER, place_markers(stage, [join - Vector3(60, 0, 0), lane_end]),
				settings.merged({"StartOffset": maxf(offsets[k], 0.0)})))
		nodes.append(add_follower(stage, FOLLOWER, place_markers(stage, [side_start, join, lane_end]),
				settings.merged({"StartOffset": maxf(-offsets[k], 0.0)})))
	var frames := await record(nodes, 32.0)
	var spaced := spaced_frames(frames, 0.05)
	var run := {"hardest": 0.0, "closest": INF, "lane_gap": INF, "all_through": true}
	for k in offsets.size():
		var lane_z := k * 300.0
		for i in spaced.size() - 2:
			run.hardest = maxf(run.hardest, maxf(-measured_acceleration(spaced, i, 2 * k), -measured_acceleration(spaced, i, 2 * k + 1)))
		for f in frames:
			var a: Vector3 = f.pos[2 * k]
			var b: Vector3 = f.pos[2 * k + 1]
			run.closest = minf(run.closest, a.distance_to(b))
			if absf(b.z - lane_z) < 0.05 and b.x > 60.0 + radius:
				run.lane_gap = minf(run.lane_gap, absf(a.x - b.x))
		run.all_through = run.all_through and frames[-1].pos[2 * k].x > 140.0 and frames[-1].pos[2 * k + 1].x > 140.0
	await free_stage(stage)
	return run


## The frames at least `gap` seconds of game time apart. Speeds and accelerations measured over frames of a few
## milliseconds are mostly the rounding of positions (floats, about 0.01 mm at 100 m).
func spaced_frames(frames: Array, gap: float) -> Array:
	var kept := [frames[0]]
	for f in frames:
		if f.t - kept[-1].t >= gap:
			kept.append(f)
	return kept


## A follower waits on a side road 4 m before it joins a lane (at its start, for 10 s). The lane does not wait for
## it: a car passes during its wait without slowing. When the wait ends a second car is 6 m from the join, too close
## to stop: it goes first, and the waiting one fits in FollowDistance behind it.
func test_follower_waiting_before_a_join_does_not_hold_up_the_lane() -> void:
	var stage := new_stage()
	var settings := {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0, "Braking": 4.0, "FollowDistance": 8.0}
	var lane_markers := place_markers(stage, [Vector3(-60, 0, 0), Vector3(400, 0, 0)])
	# The first car is at x = 0 at the start and passes the join (x = 41) after 5 s; the second is at x = 35 at 10 s.
	var first := add_follower(stage, FOLLOWER, lane_markers, settings.merged({"StartOffset": 60.0}))
	var second := add_follower(stage, FOLLOWER, lane_markers, settings.merged({"StartOffset": 15.0}))
	var side := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(40, 0, 4), Vector3(40, 0, 0), Vector3(400, 0, 0)]),
			settings.merged({"StartDelay": 10.0, "CornerRadius": 3.0}))
	var frames := await record([first, second, side], 30.0)
	var slowest := [slowest_speed(frames, 0), slowest_speed(frames, 1)]
	var hardest := 0.0
	var behind := INF
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 2))
	for f in frames:
		if absf(f.pos[2].z) < 0.05 and f.pos[2].x > 43.0:
			behind = minf(behind, f.pos[1].x - f.pos[2].x)
	check(slowest.all(func(s): return s >= 8.0 * 0.98) and hardest <= 4.0 * 1.1 and behind >= 8.0 - 0.3
			and frames[-1].pos[2].x > 120.0, "test_follower_waiting_before_a_join_does_not_hold_up_the_lane",
			"cars on the lane never slower than %s m/s (cruise 8); the one that waited braked up to %.2f m/s², kept %.2f m behind the second car, ended at x = %.1f"
			% [slowest.map(func(s): return snappedf(s, 0.01)), hardest, behind, frames[-1].pos[2].x])
	await free_stage(stage)


## Three side roads join a lane. On two, a follower is on its way to a red line or to a stop (3 s wait) 2 m before
## the join, nearer the join than a car on the lane when the car comes by; on the third one stands 2 m before the
## join, turned off. The car does not slow down for them. The first two join later, braking no harder than Braking.
func test_followers_held_before_a_join_leave_the_lane_free() -> void:
	var stage := new_stage()
	var crossing := add_signal(stage, {"StartPhase": EW_GREEN, "EastWestGreenTime": 8.0, "YellowTime": 1.0, "AllRedTime": 1.0})
	var settings := {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0, "Braking": 4.0, "FollowDistance": 8.0}
	# The car is at x = 0 at the start: at x = 40 after 5 s, at x = 120 after 15 s, at x = 200 after 25 s.
	var car := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(-60, 0, 0), Vector3(400, 0, 0)]),
			settings.merged({"StartOffset": 60.0}))
	var to_line := place_markers(stage, [Vector3(40, 0, 14), Vector3(40, 0, 0), Vector3(400, 0, 0)])
	to_line.insert(1, stop_line(stage, Vector3(40, 0, 2), crossing))
	var at_line := add_follower(stage, FOLLOWER, to_line, settings.merged({"StartDelay": 3.0}))
	var at_stop := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(120, 0, 14), Vector3(120, 0, 2), Vector3(120, 0, 0),
			Vector3(400, 0, 0)]), settings.merged({"StartDelay": 13.0, "WaitTimes": PackedFloat32Array([0.0, 3.0])}))
	add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(200, 0, 14), Vector3(200, 0, 0), Vector3(400, 0, 0)]),
			settings.merged({"StartOffset": 12.0, "Playing": false}))
	var frames := await record([car, at_line, at_stop], 30.0)
	var hardest := 0.0
	for i in frames.size() - 2:
		for n in 3:
			hardest = maxf(hardest, -measured_acceleration(frames, i, n))
	var ends := [frames[-1].pos[1].x, frames[-1].pos[2].x]
	check(slowest_speed(frames, 0) >= 8.0 * 0.98 and hardest <= 4.0 * 1.1 and ends.all(func(x): return x > 150.0),
			"test_followers_held_before_a_join_leave_the_lane_free",
			"the car on the lane never slower than %.2f m/s (cruise 8); braking up to %.2f m/s² (Braking 4); the others ended at x = %s"
			% [slowest_speed(frames, 0), hardest, ends])
	await free_stage(stage)


## A follower of one checkpoint stands in the lane for good, 1 m off its middle: a car of another route stops
## FollowDistance behind it. The wider LaneWidth of the two counts: the car's 2.5 m, not the 0 of the one standing.
func test_follower_standing_on_one_spot_blocks_the_lane() -> void:
	var stage := new_stage()
	var standing := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(50, 0, 1)]), {"LaneWidth": 0.0})
	var car := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3.ZERO, Vector3(100, 0, 0)]),
			{"EndMode": STOP, "Speed": 8.0, "Braking": 4.0, "FollowDistance": 6.0})
	var frames := await record([car, standing], 14.0)
	var hardest := 0.0
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 0))
	var stands: float = frames[-1].pos[0].x
	check(absf(stands - 44.0) <= 0.3 and hardest <= 4.0 * 1.1, "test_follower_standing_on_one_spot_blocks_the_lane",
			"stopped at x = %.2f behind the one standing at x = 50, 1 m off (follow distance 6), braking up to %.2f m/s² (Braking 4)"
			% [stands, hardest])
	await free_stage(stage)


## Two routes over the same places (each its own markers), a follower of each starting on the same spot: one goes
## first, the other waits until it is FollowDistance ahead, and both end in the lane, one behind the other.
func test_followers_of_two_routes_on_one_spot_go_one_after_the_other() -> void:
	var stage := new_stage()
	var settings := {"EndMode": STOP, "Speed": 8.0, "FollowDistance": 8.0}
	var points := [Vector3.ZERO, Vector3(60, 0, 0)]
	var one := add_follower(stage, FOLLOWER, place_markers(stage, points), settings)
	var other := add_follower(stage, FOLLOWER, place_markers(stage, points), settings)
	var frames := await record([one, other], 14.0)
	var ends := [snappedf(frames[-1].pos[0].x, 0.01), snappedf(frames[-1].pos[1].x, 0.01)]
	ends.sort()
	check(absf(ends[0] - 52.0) <= 0.3 and absf(ends[1] - 60.0) <= 0.01, "test_followers_of_two_routes_on_one_spot_go_one_after_the_other",
			"ended at x = %s (route end 60, follow distance 8)" % [ends])
	await free_stage(stage)


## A car at 10 m/s comes up to a follower of another route that stands in its lane (finished at the end of its
## route): it stops FollowDistance behind it, braking no harder than Braking.
func test_follower_stops_behind_one_of_another_route_standing_in_its_lane() -> void:
	var stage := new_stage()
	var parked := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(70, 0, 0), Vector3(80, 0, 0)]),
			{"EndMode": STOP, "StartCheckpoint": 1})
	var car := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3.ZERO, Vector3(150, 0, 0)]),
			{"EndMode": STOP, "Speed": 10.0, "Acceleration": 0.0, "Braking": 4.0, "FollowDistance": 8.0})
	var frames := await record([car, parked], 14.0)
	var hardest := 0.0
	var closest := INF
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 0))
	for f in frames:
		closest = minf(closest, f.pos[0].distance_to(f.pos[1]))
	check(absf(frames[-1].pos[0].x - 72.0) <= 0.3 and closest >= 8.0 - 0.3 and hardest <= 4.0 * 1.1,
			"test_follower_stops_behind_one_of_another_route_standing_in_its_lane",
			"stopped at x = %.2f, never closer than %.2f m to the one at x = 80 (follow distance 8), braking up to %.2f m/s² (Braking 4)"
			% [frames[-1].pos[0].x, closest, hardest])
	await free_stage(stage)


## Two routes share a long bend (corner radius 40). A follower of one stands in the middle of it, turned off; a
## follower of the other comes at speed and stops FollowDistance behind it along the bend, braking no harder than
## Braking.
func test_follower_stops_behind_one_standing_in_a_shared_bend() -> void:
	var stage := new_stage()
	var settings := {"EndMode": STOP, "CornerRadius": 40.0, "Braking": 4.0, "FollowDistance": 8.0}
	# The paths are one from x = 20 on: the one standing is 72 m along its path, 92 m along the other's.
	var standing := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(20, 0, 0), Vector3(100, 0, 0), Vector3(100, 0, 100)]),
			settings.merged({"StartOffset": 72.0, "Playing": false}))
	var car := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3.ZERO, Vector3(100, 0, 0), Vector3(100, 0, 100)]),
			settings.merged({"Speed": 12.0}))
	var frames := await record([car, standing], 16.0)
	var closest := INF
	var hardest := 0.0
	for i in frames.size() - 2:
		hardest = maxf(hardest, -measured_acceleration(frames, i, 0))
	for f in frames:
		closest = minf(closest, f.pos[0].distance_to(f.pos[1]))
	var behind: float = 20.0 + standing.get("DistanceAlongPath") - car.get("DistanceAlongPath")
	check(absf(behind - 8.0) <= 0.3 and closest >= 8.0 - 0.3 and hardest <= 4.0 * 1.1,
			"test_follower_stops_behind_one_standing_in_a_shared_bend",
			"stopped %.2f m behind it along the bend (follow distance 8), %.2f m in a straight line at the closest, braking up to %.2f m/s² (Braking 4)"
			% [behind, closest, hardest])
	await free_stage(stage)


## Lanes 3.5 m apart: the faster follower overtakes the slower one without either braking.
func test_parallel_lanes_do_not_brake_for_each_other() -> void:
	var stage := new_stage()
	var settings := {"EndMode": STOP, "FollowDistance": 8.0, "Acceleration": 0.0}
	var slow := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3.ZERO, Vector3(150, 0, 0)]),
			settings.merged({"Speed": 5.0, "StartOffset": 20.0}))
	var fast := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(0, 0, 3.5), Vector3(150, 0, 3.5)]),
			settings.merged({"Speed": 10.0}))
	var frames := await record([slow, fast], 8.0)
	var slowest := [slowest_speed(frames, 0), slowest_speed(frames, 1)]
	var overtook: bool = frames[-1].pos[1].x > frames[-1].pos[0].x + 10.0
	check(overtook and slowest[0] >= 5.0 * 0.98 and slowest[1] >= 10.0 * 0.98, "test_parallel_lanes_do_not_brake_for_each_other",
			"overtook: %s, slowest %.2f m/s (cruise 5) and %.2f m/s (cruise 10)" % [overtook, slowest[0], slowest[1]])
	await free_stage(stage)


## Not one lane, so nobody brakes: car lanes 2 m apart (less than LaneWidth 2.5, more than half of it), a follower
## crossing a lane at 70° just in front of another, walkers in lanes 1 m apart with LaneWidth 1.5, and a lane over
## the same places as another but 6 m above it (HeightOffset).
func test_near_lanes_and_shallow_crossings_are_not_one_lane() -> void:
	var stage := new_stage()
	var cars := {"EndMode": STOP, "FollowDistance": 8.0, "Acceleration": 0.0}
	var slow := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3.ZERO, Vector3(150, 0, 0)]),
			cars.merged({"Speed": 5.0, "StartOffset": 20.0}))
	var fast := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(0, 0, 2), Vector3(150, 0, 2)]), cars.merged({"Speed": 10.0}))
	# The crossing one passes (60, 0, 100) after 5 s, when the other is at x = 54 on its lane.
	var across := Vector3(cos(deg_to_rad(70.0)), 0, -sin(deg_to_rad(70.0)))
	var along := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(0, 0, 100), Vector3(150, 0, 100)]),
			cars.merged({"Speed": 8.0, "StartOffset": 14.0}))
	var crossing := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(60, 0, 100) - across * 40.0,
			Vector3(60, 0, 100) + across * 80.0]), cars.merged({"Speed": 8.0}))
	var walkers := {"EndMode": STOP, "FollowDistance": 1.5, "Acceleration": 0.0, "LaneWidth": 1.5}
	var stroller := add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, 200), Vector3(40, 0, 200)]),
			walkers.merged({"Speed": 1.0, "StartOffset": 3.0}), npc_body())
	var hurrier := add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, 201), Vector3(40, 0, 201)]),
			walkers.merged({"Speed": 2.0}), npc_body())
	var below := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(0, 0, 300), Vector3(150, 0, 300)]),
			cars.merged({"Speed": 5.0, "StartOffset": 20.0}))
	var above := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(0, 0, 300), Vector3(150, 0, 300)]),
			cars.merged({"Speed": 10.0, "HeightOffset": 6.0}))
	var nodes := [slow, fast, along, crossing, stroller, hurrier, below, above]
	var cruise := [5.0, 10.0, 8.0, 8.0, 1.0, 2.0, 5.0, 10.0]
	var frames := await record(nodes, 9.0)
	var slowest := []
	for n in nodes.size():
		slowest.append(snappedf(slowest_speed(frames, n) / cruise[n], 0.001))
	var overtook: bool = (frames[-1].pos[1].x > frames[-1].pos[0].x and frames[-1].pos[5].x > frames[-1].pos[4].x
			and frames[-1].pos[7].x > frames[-1].pos[6].x)
	check(overtook and slowest.all(func(s): return s >= 0.98), "test_near_lanes_and_shallow_crossings_are_not_one_lane",
			"faster ones overtook: %s; slowest speed / cruise: lanes 2 m apart %s, 70° crossing %s, walkers 1 m apart %s, 6 m above %s"
			% [overtook, slowest.slice(0, 2), slowest.slice(2, 4), slowest.slice(4, 6), slowest.slice(6, 8)])
	await free_stage(stage)


## Lanes 1 m apart going opposite ways, and a follower crossing 6 m in front of another: nobody brakes.
func test_opposite_and_crossing_followers_are_ignored() -> void:
	var stage := new_stage()
	var settings := {"EndMode": STOP, "Speed": 8.0, "Acceleration": 0.0, "FollowDistance": 8.0}
	var east := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3.ZERO, Vector3(100, 0, 0)]), settings)
	var west := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(100, 0, 1), Vector3(0, 0, 1)]),
			settings.merged({"StartOffset": 20.0}))
	# The crossing one passes x = 60 on the other's lane at 2.5 s, when the other is at x = 54.
	var along := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(0, 0, 40), Vector3(100, 0, 40)]),
			settings.merged({"StartOffset": 34.0}))
	var across := add_follower(stage, FOLLOWER, place_markers(stage, [Vector3(60, 0, 20), Vector3(60, 0, 80)]), settings)
	var frames := await record([east, west, along, across], 6.5)
	var slowest := []
	for n in 4:
		slowest.append(snappedf(slowest_speed(frames, n), 0.01))
	var met: bool = frames[-1].pos[0].x > frames[-1].pos[1].x
	check(met and slowest.all(func(s): return s >= 8.0 * 0.98), "test_opposite_and_crossing_followers_are_ignored",
			"opposite lanes passed each other: %s; slowest speeds %s m/s (cruise 8)" % [met, slowest])
	await free_stage(stage)


## PatrolCraft are scaled 1.5, some under scaled parents: a follower keeps its global scale while it moves and turns.
func test_followers_keep_their_scale() -> void:
	var stage := new_stage()
	var scaled := Node3D.new()
	scaled.scale = Vector3.ONE * 1.5
	add_follower(stage, VEHICLE, place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0), Vector3(20, 0, 20)]),
			{"EndMode": STOP, "HoverAmplitude": 0.0}, scaled)
	var parent := Node3D.new()
	parent.scale = Vector3.ONE * 2.0
	stage.add_child(parent)
	var child := add_follower(parent, FOLLOWER, place_markers(stage, [Vector3(0, 0, 40), Vector3(20, 0, 40), Vector3(20, 0, 60)]),
			{"EndMode": STOP})
	var frames := await record([scaled, child], 9.0)
	var results := []
	for n in 2:
		var expected := 1.5 if n == 0 else 2.0
		var worst := 0.0
		for f in frames:
			var basis: Basis = f.basis[n]
			for axis in [basis.x, basis.y, basis.z]:
				worst = maxf(worst, absf(axis.length() - expected))
		var turned := rad_to_deg((-frames[0].basis[n].z).angle_to(-frames[-1].basis[n].z))
		results.append([worst, turned])
	check(results.all(func(r): return r[0] <= 0.001 and r[1] >= 80.0), "test_followers_keep_their_scale",
			"scale 1.5: off by up to %.5f, turned %.0f°; under a parent scaled 2: off by up to %.5f, turned %.0f°"
			% [results[0][0], results[0][1], results[1][0], results[1][1]])
	await free_stage(stage)


## Gap keeping looks only at the followers nearby: how many followers each one looks at each frame does not grow with the
## number of followers in the city. (Counted, not timed: a time measured here moves with whatever else runs on the machine.)
func test_gap_keeping_work_per_follower_stays_flat() -> void:
	var few := await looks_per_follower(40)
	var many := await looks_per_follower(320)
	check(few > 0.0 and many <= few * 1.2, "test_gap_keeping_work_per_follower_stays_flat",
			"each follower looks at %.2f followers a frame among 40, %.2f among 320" % [few, many])


## How many followers one follower looks at each frame to keep its gap, among `count` followers: two on each small loop,
## half a lap apart, the loops 100 m apart.
func looks_per_follower(count: int) -> float:
	var stage := new_stage()
	var followers := []
	for k in count / 2:
		var corner := Vector3((k % 20) * 100.0, 0, (k / 20) * 100.0)
		var loop := place_markers(stage, [corner, corner + Vector3(30, 0, 0), corner + Vector3(0, 0, 30)])
		for offset in [0.0, 50.0]:
			followers.append(add_follower(stage, FOLLOWER, loop, {"EndMode": LOOP, "FollowDistance": 8.0, "StartOffset": offset}))
	await process_frame
	var before: int = followers.reduce(func(sum, f): return sum + f.get("GapLooks"), 0)
	var frames := 20
	for i in frames:
		await process_frame
	var looks: int = followers.reduce(func(sum, f): return sum + f.get("GapLooks"), 0) - before
	await free_stage(stage)
	return looks / float(frames * count)


## A TrafficSignal node with its lights and settings, added to the stage.
func add_signal(stage: Node3D, settings: Dictionary, north_south: Array = [], east_west: Array = []) -> Node:
	var crossing := Node.new()
	crossing.set_script(load(SIGNAL))
	crossing.set("NorthSouthLights", north_south)
	crossing.set("EastWestLights", east_west)
	for key: String in settings:
		crossing.set(key, settings[key])
	stage.add_child(crossing)
	return crossing


## A straight lane along +X at z: from x = 0, through a north-south stop line of `crossing` at line_x, to end_x.
func lane(stage: Node3D, z: float, line_x: float, end_x: float, crossing: Node) -> Array:
	var line := stop_line(stage, Vector3(line_x, 0, z), crossing)
	var ends := place_markers(stage, [Vector3(0, 0, z), Vector3(end_x, 0, z)])
	return [ends[0], line, ends[1]]


## A north-south StopLine of `crossing` (none: null) at `at`, with these settings.
func stop_line(stage: Node3D, at: Vector3, crossing: Node, settings := {}) -> Marker3D:
	var line := Marker3D.new()
	line.set_script(load(STOP_LINE))
	line.set("Signal", crossing)
	line.set("Group", NORTH_SOUTH)
	for key: String in settings:
		line.set(key, settings[key])
	stage.add_child(line)
	line.global_position = at
	return line


## Like traffic_light.glb: a pole and the lamps are meshes under the model's own root, all lit to begin with.
func traffic_light(stage: Node3D, lamps: Array) -> Node3D:
	var light := Node3D.new()
	var model := Node3D.new()
	model.name = "TrafficLight"
	light.add_child(model)
	for mesh_name: String in ["Pole"] + lamps:
		var mesh := MeshInstance3D.new()
		mesh.name = mesh_name
		model.add_child(mesh)
	stage.add_child(light)
	return light


## The names of the meshes a light shows.
func shown(light: Node3D) -> Array:
	var names := []
	for mesh: Node3D in light.find_children("*", "MeshInstance3D", true, false):
		if mesh.visible:
			names.append(String(mesh.name))
	return names


## What a light with these lamps shows for a colour: its pole, and the lamp of that colour if it has one.
func lit(color: int, lamps: Array) -> Array:
	return ["Pole", LAMPS[color]] if LAMPS[color] in lamps else ["Pole"]


## Game seconds node `node` spends standing on `line` (within ON_LINE).
func time_on_line(frames: Array, node: int, line: Vector3) -> float:
	var seconds := 0.0
	for i in frames.size() - 1:
		if frames[i].pos[node].distance_to(line) < ON_LINE:
			seconds += frames[i + 1].t - frames[i].t
	return seconds


## The slowest speed a camera measures for node `node` once it has set off: the path's first point is a stop,
## so even without an Acceleration limit it takes a moment to get up to speed there.
func slowest_speed(frames: Array, node: int) -> float:
	var slowest := INF
	for i in range(1, frames.size() - 1):
		if frames[i].t >= 0.5:
			slowest = minf(slowest, measured_speed(frames, i, node))
	return slowest

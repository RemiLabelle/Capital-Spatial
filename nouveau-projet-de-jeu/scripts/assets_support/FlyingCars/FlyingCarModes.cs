using System.Collections.Generic;
using System.Linq;
using Godot;

namespace CapitalSpatial.FlyingCars;

/// <summary>
/// Switches a small or sport flying car between hover and drive mode with the two animations of its scene:
/// "wheels_pivot" turns the wheels (drive_mode 0 to 1) and "road_landing" bounces the body on its springs.
/// The car stays a plain MeshInstance3D. Call these from the game as often as you like, at any moment:
///   FlyingCarModes.ToDrive(car)   the wheels turn down onto the road, then the car lands on its springs
///   FlyingCarModes.ToHover(car)   the wheels turn back flat and lift the car, the beams under them come back
/// A call the car is already following does nothing, and a change of mind turns the wheels back from where they are.
/// The car's AnimationPlayer may run at any speed_scale of 0 or more and in its own process mode. To stop a car in time,
/// set its speed_scale to 0 (the wheels and springs hold; rotors and jets run on). Never call its pause() or stop():
/// stop() snaps the car back to the start of what it plays, and after pause() the next call either drops the blend that
/// settles the springs of a landing cut short or, on the road, leaves them sunk.
/// The calls leave engine_power as it is: to lift a parked car (engine_power 0), set it to 1 too, or it hovers dark.
/// Do not play the two animations yourself: play() restarts the turn from its far end, and a landing has to follow.
/// The high-tech car has no animations: a call on it logs an error and changes nothing.
/// </summary>
public static class FlyingCarModes
{
    static readonly StringName Turn = "wheels_pivot";
    static readonly StringName Landing = "road_landing";
    /// <summary>From this drive_mode up, the shaders show the springs: springs_shown() in car_settings.gdshaderinc.</summary>
    public const double SpringsShow = 0.8;
    /// <summary>On a look whose ToDrive a ToHover took back.</summary>
    public static readonly StringName Cancelled = "flying_car_modes_cancelled";

    // Per car (its instance id), the look of its ToDrive that waits for the springs to hide: a tween that looks again.
    // The waiting ToDrive is the look, and nothing of it goes on the car: a scene saved meanwhile stores none of it.
    static readonly Dictionary<ulong, Tween> Looks = new();

    /// <summary>The wheels turn down onto the road, from where they are, then the car lands on its springs.</summary>
    // Made by Claude.
    public static void ToDrive(MeshInstance3D car)
    {
        var player = PlayerOf(car);
        if (player == null)
            return;
        var mode = DriveMode(car);
        if (player.CurrentAnimation == Landing || (mode >= 1.0 && !player.IsPlaying()))
            return; // landing, or on the road
        if (LiftingOff(car, player) && mode > SpringsShow)
        {
            // The springs of the landing cut short still show, and settle in a blend that a new play() would drop.
            // Look again once the wheels have moved on: the springs hide within the last fifth of the turn back up.
            DriveWhenTheWheelsMoveOn(car, player);
            return;
        }
        player.Play(Turn); // on its way down already, this changes nothing: the turn goes on, with its one landing queued
        player.Seek(mode * Length(player), true); // play() alone would start from drive_mode 0
        player.Queue(Landing);
    }

    /// <summary>The wheels turn back flat, from where they are, and lift the car; the beams under them come back.</summary>
    // Made by Claude.
    public static void ToHover(MeshInstance3D car)
    {
        var player = PlayerOf(car);
        if (player == null)
            return;
        if (Looks.TryGetValue(car.GetInstanceId(), out var look) && look != null)
            look.SetMeta(Cancelled, true); // a change of mind cancels a ToDrive that waits
        var mode = DriveMode(car);
        if ((mode <= 0.0 && !player.IsPlaying()) || LiftingOff(car, player))
            return; // hovering, or lifting off: a new play would drop the blend that settles its springs
        player.PlayBackwards(Turn);
        player.Seek(mode * Length(player), true); // play_backwards() alone would start from drive_mode 1
    }

    // Calls ToDrive again once the AnimationPlayer has moved the wheels on (within a frame), unless ToHover comes first.
    // A call makes a new look only when the car has no running one, and only the newest look of a car acts: a look the
    // game paused or stopped, played again, acts only if no newer one was made meanwhile and no ToHover came.
    // The look is a tween of that AnimationPlayer: it follows its speed and its pause mode, waits while the car is out of
    // the scene, and goes when the car is freed.
    // Made by Claude.
    static void DriveWhenTheWheelsMoveOn(MeshInstance3D car, AnimationPlayer player)
    {
        var id = car.GetInstanceId();
        if (Looks.TryGetValue(id, out var running) && running.IsValid() && running.IsRunning())
        {
            running.RemoveMeta(Cancelled); // to the road after all: it will look
            return;
        }
        foreach (var other in Looks.Where(pair => !pair.Value.IsValid()).Select(pair => pair.Key).ToList()) // looks that are gone: their car was freed, or the game killed them
            Looks.Remove(other);
        var look = player.CreateTween();
        Looks[id] = look;

        // Made by Claude.
        void LookAgain()
        {
            if (!Looks.TryGetValue(id, out var current) || current != look)
                return; // a newer look took over from this one, which the game had paused or stopped
            Looks.Remove(id); // first, so that a ToDrive that has to wait again makes a new look
            if (!look.HasMeta(Cancelled))
                ToDrive(car);
        }

        look.TweenCallback(Callable.From(LookAgain));
    }

    // The turn back up has taken over from a landing cut short, and its springs still settle: only then do they move
    // while the wheels turn. This holds at any speed of the AnimationPlayer of 0 or more.
    // Made by Claude.
    static bool LiftingOff(MeshInstance3D car, AnimationPlayer player)
    {
        if (player.CurrentAnimation != Turn || !player.IsPlaying())
            return false;
        var springs = car.GetInstanceShaderParameter("suspension");
        return springs.VariantType != Variant.Type.Nil && springs.AsVector3() != Vector3.Zero;
    }

    // Made by Claude.
    static AnimationPlayer PlayerOf(MeshInstance3D car)
    {
        var player = car.GetNodeOrNull<AnimationPlayer>("AnimationPlayer");
        if (player == null)
            GD.PushError($"FlyingCarModes: {car.Name} has no AnimationPlayer: only the small and sport car switch modes");
        return player;
    }

    // Made by Claude.
    static double Length(AnimationPlayer player)
    {
        return player.GetAnimation(Turn).Length;
    }

    // Made by Claude.
    static double DriveMode(MeshInstance3D car)
    {
        var mode = car.GetInstanceShaderParameter("drive_mode");
        return mode.VariantType == Variant.Type.Nil ? 0.0 : mode.AsDouble(); // never set: the shaders use 0
    }
}

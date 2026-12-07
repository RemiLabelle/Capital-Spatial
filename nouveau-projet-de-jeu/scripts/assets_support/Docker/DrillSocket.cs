using Godot;

namespace CapitalSpatial.Docker;

/// <summary>
/// The socket in the right hand of a Docker, which carries the extraction drill. DockerImport gives it this script.
///
/// Every clip of the Docker keys DrillWeight: 1 in Drill, 0 in the others. A blend from one clip to another mixes it,
/// and the drill shows only once Drill weighs all but nothing less than 1, when the mitts are on its grips. The drill is a
/// metre long from the right hand: shown at half weight, as a plain "visible" key would, it hangs from a hand still on its
/// way, and even with a tenth of Walk left in the pose its point dips 3 cm into the ground.
/// </summary>
[Tool]
[GlobalClass]
public partial class DrillSocket : Node3D
{
    /// <summary>How much Drill weighs at the moment, from 0 to 1, from which the drill shows.</summary>
    public const double Shown = 0.99;

    double _drillWeight;

    /// <summary>How much the clips that play hold the drill, from 0 (put away) to 1 (in the hands).</summary>
    [Export(PropertyHint.Range, "0,1,0.01")]
    public double DrillWeight
    {
        get => _drillWeight;
        set
        {
            _drillWeight = value;
            Visible = value >= Shown;
        }
    }
}

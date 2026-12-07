#if TOOLS
using Godot;
using GodotCollections = Godot.Collections;

namespace CapitalSpatial.Docker;

/// <summary>
/// Puts the body of the Docker at the top of the scene, with the skeleton under it, and gives it its colours.
///
/// Godot shows the colour settings on the node of the body. Left where Godot puts it, three levels down,
/// nobody could change the colours of a Docker placed in a level without "Editable Children".
/// </summary>
[Tool]
public partial class DockerImport : EditorScenePostImport
{
    /// <summary>Seconds of blend from any clip to Drill and back.</summary>
    const double DrillBlend = 0.1;

    const string SocketPath = "res://scripts/assets_support/Docker/DrillSocket.cs";

    // The colours each of them starts with. They have to be in the model: if not, Godot drops the colours
    // chosen in an open level when the .glb is exported again from Blender.
    // Made by Claude.
    static readonly (string Setting, Color Value)[] ManColors =
    {
        ("suit_color", new Color("f5b916")), ("skin_color", new Color("e0ac86")),
        ("hair_color", new Color("2a1b17")), ("light_color", new Color("2fdcff")),
    };

    // Made by Claude.
    static readonly (string Setting, Color Value)[] WomanColors =
    {
        ("suit_color", new Color("f5b916")), ("skin_color", new Color("8a5a3c")),
        ("hair_color", new Color("f2f0e6")), ("light_color", new Color("2fdcff")),
    };

    // Made by Claude.
    public override GodotObject _PostImport(Node scene)
    {
        var skeleton = (Skeleton3D)scene.FindChildren("*", "Skeleton3D")[0];
        // Only the body is directly under the skeleton. A tool held in a hand is one level deeper.
        var body = (MeshInstance3D)skeleton.FindChildren("*", "MeshInstance3D", false)[0];

        body.Name = scene.Name;
        body.Owner = null;
        skeleton.RemoveChild(body);
        // The rest moves as it is: every node keeps its path, so the animations still find their bones.
        foreach (var branch in scene.GetChildren())
        {
            var nodes = new GodotCollections.Array<Node> { branch };
            foreach (var found in branch.FindChildren("*"))
                nodes.Add(found);
            foreach (var node in nodes)
                node.Owner = null;
            scene.RemoveChild(branch);
            body.AddChild(branch);
            foreach (var node in nodes)
                node.Owner = body;
        }
        body.Skeleton = body.GetPathTo(skeleton);
        scene.Free();

        var colors = body.Name.ToString() == "DockerWoman" ? WomanColors : ManColors;
        foreach (var (setting, value) in colors)
            body.SetInstanceShaderParameter(setting, value);

        // The drill in the right hand shows during Drill only. Every clip keys how much it holds the drill (DrillSocket)
        // at every moment: a continuous track, because a key that only fires when the clip runs over it is missed when
        // play() starts the clip. From and to Drill the blend is shorter than the 0.25 s of the scene, so the drill is not
        // away for long while the mitts go to their grips or leave them.
        var socket = body.FindChild("DrillSocket") as Node3D;
        if (socket == null)
        {
            GD.PushError($"No DrillSocket in the right hand of {body.Name}: export it again from its .blend");
            return body;
        }
        socket.SetScript(GD.Load<Script>(SocketPath));
        socket.Visible = false;
        var player = (AnimationPlayer)body.FindChildren("*", "AnimationPlayer")[0];
        var path = new NodePath(body.GetPathTo(socket).ToString() + ":DrillWeight");
        foreach (var clip in player.GetAnimationList())
        {
            var anim = player.GetAnimation(clip);
            var track = anim.AddTrack(Animation.TrackType.Value);
            anim.TrackSetPath(track, path);
            anim.ValueTrackSetUpdateMode(track, Animation.UpdateMode.Continuous);
            anim.TrackInsertKey(track, 0.0, clip == "Drill" ? 1.0 : 0.0);
            if (clip != "Drill")
            {
                player.SetBlendTime(clip, "Drill", DrillBlend);
                player.SetBlendTime("Drill", clip, DrillBlend);
            }
        }

        return body;
    }
}
#endif

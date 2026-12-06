using System;
using System.Reflection;
using System.Runtime.CompilerServices;
using Godot;
using Godot.Bridge;

/// <summary>
/// For seated_pose_test.gd: what the editor does to a [Tool] C# node's members when it reloads the C# assembly (a
/// rebuild with the scene open). It saves the members Godot can marshal through the node's generated
/// SaveGodotObjectData, makes the node a new C# object of its script, and restores them into it through
/// RestoreGodotObjectData; members of other types start as a new object's. GDScript cannot call those methods, and
/// GodotSharp keeps them and the saved state's constructor internal, so this reaches them by reflection.
/// </summary>
public partial class ScriptReloadProbe : RefCounted
{
    const BindingFlags Hidden = BindingFlags.Instance | BindingFlags.NonPublic;

    /// <summary>
    /// Saves `from`'s members as the reload does and restores them into `to`, a new node of the same script standing
    /// for the reloaded object.
    /// </summary>
    public void CarryOver(GodotObject from, GodotObject to)
    {
        using var state = (GodotSerializationInfo)RuntimeHelpers.GetUninitializedObject(typeof(GodotSerializationInfo));
        Reach(typeof(GodotSerializationInfo).GetField("_properties", Hidden), "_properties")
            .SetValue(state, new Godot.Collections.Dictionary());
        Reach(typeof(GodotSerializationInfo).GetField("_signalEvents", Hidden), "_signalEvents")
            .SetValue(state, new Godot.Collections.Dictionary());
        if (from is ISerializationListener before) before.OnBeforeSerialize();
        Reach(typeof(GodotObject).GetMethod("SaveGodotObjectData", Hidden), "SaveGodotObjectData")
            .Invoke(from, [state]);
        Reach(typeof(GodotObject).GetMethod("RestoreGodotObjectData", Hidden), "RestoreGodotObjectData")
            .Invoke(to, [state]);
        if (to is ISerializationListener after) after.OnAfterDeserialize();
    }

    static T Reach<T>(T member, string name) where T : MemberInfo =>
        member ?? throw new InvalidOperationException($"GodotSharp has no {name} any more: no reload to redo.");
}

using System;
using System.Linq;
using System.Reflection;
using Godot;

/// <summary>
/// For tests run under coverlet (unit-tests/tools/crap.py --godot): writes the hits counted so far. Godot ends its
/// process without the exit event coverlet's tracker waits for, so without this every hit is lost. Does nothing when
/// no assembly is instrumented.
/// </summary>
public partial class CoverageFlush : RefCounted
{
    const string TrackerNamespace = "Coverlet.Core.Instrumentation.Tracker";

    /// <returns>How many instrumented modules wrote their hits.</returns>
    public int Flush()
    {
        var trackers = AppDomain.CurrentDomain.GetAssemblies().SelectMany(TypesOf)
            .Where(type => type.Namespace == TrackerNamespace).ToList();
        foreach (var tracker in trackers)
            tracker.GetMethod("UnloadModule", BindingFlags.Public | BindingFlags.Static)?.Invoke(null, new object[] { null, null });
        return trackers.Count;
    }

    static Type[] TypesOf(Assembly assembly)
    {
        try { return assembly.GetTypes(); }
        catch (ReflectionTypeLoadException partial) { return partial.Types.Where(type => type != null).ToArray(); }
    }
}

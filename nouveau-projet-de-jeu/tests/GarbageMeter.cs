using System;
using Godot;

/// <summary>
/// For tests (route_test.gd): the bytes of C# memory the main thread has asked for so far. Memory asked for frame after
/// frame becomes garbage, and C# collects garbage in one go: a long frame now and then.
/// </summary>
public partial class GarbageMeter : RefCounted
{
    public long AllocatedBytes() => GC.GetAllocatedBytesForCurrentThread();
}

#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;

namespace CapitalSpatial.Hud.Model;

public enum StepState { Done, Current, Later }

/// <param name="Count">« 2/4 » on the steps that count something; null on the two colony steps.</param>
public sealed record ObjectiveStep(string Text, string? Count, StepState State);

/// <summary>
/// The mission, step by step (GDD 5.4): colony on Ève, then on Adam, docks built (0/4), first Neon battery (0/1).
/// The current step is the first one not done; the ObjectiveCard shows all four, the space line only the current one.
/// </summary>
public sealed record Objective(bool EveFounded, bool AdamFounded, int Docks, int Batteries)
{
    public const int DocksNeeded = 4;
    public const int BatteriesNeeded = 1;

    /// <summary>A new game: nothing done, Ève's colony to found.</summary>
    public static readonly Objective Start = new(false, false, 0, 0);

    public IReadOnlyList<ObjectiveStep> Steps
    {
        get
        {
            var steps = new (string Text, string? Count, bool Done)[]
            {
                ("Colonie fondée sur Ève", null, EveFounded),
                ("Colonie fondée sur Adam", null, AdamFounded),
                ("Quais construits", Fraction(Docks, DocksNeeded), Docks >= DocksNeeded),
                ("Première batterie Neon", Fraction(Batteries, BatteriesNeeded), Batteries >= BatteriesNeeded),
            };
            int current = Array.FindIndex(steps, s => !s.Done);
            return steps.Select((s, i) => new ObjectiveStep(s.Text, s.Count, StateOf(i, current))).ToList();
        }
    }

    public ObjectiveStep? Current => Steps.FirstOrDefault(s => s.State == StepState.Current);

    // Made by Claude.
    static string Fraction(int count, int needed) => $"{Math.Min(count, needed)}/{needed}";

    // Made by Claude.
    static StepState StateOf(int index, int current) =>
        current < 0 || index < current ? StepState.Done : index == current ? StepState.Current : StepState.Later;
}

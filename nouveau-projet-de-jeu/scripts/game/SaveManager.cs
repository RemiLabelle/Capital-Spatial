#nullable enable
using System;
using System.Collections.Generic;
using System.Text.Json;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud.Model;
using CapitalSpatial.Surface;
using Godot;

namespace CapitalSpatial.Game;

/// <summary>
/// Singleton autoload (GDD 5.4 &amp; 5.7): persists game progression to <c>user://capital_spatial_save.json</c>
/// (colonies, resources, buildings, colonists, ground pickups, climate timers, objective, play time and last
/// checkpoint) and reloads it on launch. Emits Godot signals on status change or write error.
/// </summary>
public partial class SaveManager : Node
{
    public const string SavePath = "user://capital_spatial_save.json";

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
    };

    public static SaveManager Instance { get; private set; } = null!;

    [Signal]
    public delegate void SaveStatusChangedEventHandler(int status);

    [Signal]
    public delegate void SaveFailedEventHandler();

    public SaveStatus Status { get; private set; } = SaveStatus.None;

    public override void _Ready()
    {
        Instance = this;
        ProcessMode = ProcessModeEnum.Always;
        RefreshStatus();
    }

    /// <summary>Checks whether a valid save file exists on disk at <see cref="SavePath"/>.</summary>
    public SaveStatus RefreshStatus()
    {
        if (!FileAccess.FileExists(SavePath))
        {
            SetStatus(SaveStatus.None);
            return Status;
        }

        var loaded = TryRead();
        if (loaded is { Lost: true })
        {
            DeleteSave();
            return Status;
        }
        SetStatus(loaded is not null ? SaveStatus.Readable : SaveStatus.Unreadable);
        return Status;
    }

    /// <summary>Serializes and writes the current game state to <see cref="SavePath"/>.</summary>
    public bool Save(
        ColonySimulation sim,
        bool eveEntrySeen,
        Planet checkpointPlanet,
        Transform3D shipTransform,
        IReadOnlyDictionary<Planet, PlanetSession>? sessions = null)
    {
        var data = sim.ExportSave(eveEntrySeen, checkpointPlanet, shipTransform.Origin, shipTransform.Basis.GetEuler());
        if (sessions is not null)
        {
            if (sessions.TryGetValue(Planet.Eve, out var eveSession))
                eveSession.ExportPickups(data.Eve);
            if (sessions.TryGetValue(Planet.Adam, out var adamSession))
                adamSession.ExportPickups(data.Adam);
        }

        try
        {
            string json = JsonSerializer.Serialize(data, JsonOptions);
            using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Write);
            if (file is null)
            {
                GD.PushError($"SaveManager: could not open {SavePath} for writing ({FileAccess.GetOpenError()}).");
                EmitSignal(SignalName.SaveFailed);
                return false;
            }
            file.StoreString(json);
            file.Flush();
            SetStatus(SaveStatus.Readable);
            return true;
        }
        catch (Exception ex)
        {
            GD.PushError($"SaveManager: failed to save to {SavePath}: {ex.Message}");
            EmitSignal(SignalName.SaveFailed);
            return false;
        }
    }

    /// <summary>Deletes the save file from disk (e.g. on defeat) and resets status to None.</summary>
    public void DeleteSave()
    {
        if (FileAccess.FileExists(SavePath))
        {
            var err = DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath(SavePath));
            if (err != Error.Ok)
                GD.PushWarning($"SaveManager: could not delete {SavePath} ({err}).");
        }
        SetStatus(SaveStatus.None);
    }

    /// <summary>Reads and deserializes <see cref="SavePath"/>; returns null and marks Corrupt if unreadable.</summary>
    public GameSaveData? Load()
    {
        if (!FileAccess.FileExists(SavePath))
        {
            SetStatus(SaveStatus.None);
            return null;
        }

        var data = TryRead();
        if (data is null)
        {
            SetStatus(SaveStatus.Unreadable);
            return null;
        }
        if (data.Lost)
        {
            DeleteSave();
            return null;
        }

        SetStatus(SaveStatus.Readable);
        return data;
    }

    private GameSaveData? TryRead()
    {
        try
        {
            using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Read);
            if (file is null)
                return null;
            string json = file.GetAsText();
            if (string.IsNullOrWhiteSpace(json))
                return null;
            var data = JsonSerializer.Deserialize<GameSaveData>(json, JsonOptions);
            return data is { Version: >= 1, Eve: not null, Adam: not null } ? data : null;
        }
        catch (Exception ex)
        {
            GD.PushWarning($"SaveManager: save file unreadable ({ex.Message}).");
            return null;
        }
    }

    private void SetStatus(SaveStatus next)
    {
        if (Status == next) return;
        Status = next;
        EmitSignal(SignalName.SaveStatusChanged, (int)Status);
    }
}

#nullable enable
namespace CapitalSpatial.Surface;

/// <summary>Strategy pattern (slides): the player holds one tool and delegates input to it, without conditions on which.</summary>
public interface IPlayerTool
{
    /// <summary>The tool is put in hand.</summary>
    // Made by Claude.
    void Equip();

    /// <summary>The tool is put away.</summary>
    // Made by Claude.
    void Unequip();

    /// <summary>Called every physics frame while it is in hand.</summary>
    // Made by Claude.
    void Update(double delta, PlayerAim aim);

    /// <summary>A pressed action while it is in hand; true if the tool used it.</summary>
    // Made by Claude.
    bool HandleAction(string action, PlayerAim aim);
}

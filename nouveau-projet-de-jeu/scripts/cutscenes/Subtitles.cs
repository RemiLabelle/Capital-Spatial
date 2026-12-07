using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// The cutscene's subtitles: the speaker's name in small caps above the line, at the bottom centre over the picture.
/// An empty Line hides both. It draws on the canvas layer above CinemaOverlay's and clears itself when the game
/// returns to Gameplay. Keyed setters store; it applies once per frame after the timeline, and processes for a whole
/// run, for the reason CinemaOverlay gives. Sizes follow the view's height, 648 being the design height.
/// </summary>
[Tool]
[GlobalClass]
public partial class Subtitles : CanvasLayer
{
    const int CinemaLayer = 11; // CinemaOverlay.cs
    const float DesignHeight = 648f;
    const int LineFontSize = 26;
    const int SpeakerFontSize = 20;
    const int OutlineSize = 2;
    const float BottomMargin = 0.13f; // the block's bottom edge, as a share of the height above the bottom
    const float SideMargin = 0.15f; // each side, which leaves 70 % of the width for the text
    static readonly Color SpeakerColour = new("33E6FF"); // Neon cyan
    static readonly Color OutlineColour = new(0f, 0f, 0f, 0.85f);

    string _speaker = "";
    string _line = "";
    // Built in _Ready: the block is anchored to the bottom and grows upward, so its bottom edge stays put.
    VBoxContainer _block;
    Label _speakerLabel;
    Label _lineLabel;
    float _appliedScale; // the height scale the theme overrides were set for, 0 before the first

    /// <summary>Who speaks: shown in small caps above the line. Empty shows no name.</summary>
    [ExportGroup("Keyed")]
    [Export]
    public string Speaker
    {
        get => _speaker;
        set
        {
            if (value == _speaker) return;
            _speaker = value ?? "";
            Stored();
        }
    }

    /// <summary>What is said. Empty hides the speaker and the line.</summary>
    [Export(PropertyHint.MultilineText)]
    public string Line
    {
        get => _line;
        set
        {
            if (value == _line) return;
            _line = value ?? "";
            Stored();
        }
    }

    /// <summary>Empties the speaker and the line.</summary>
    // Made by Claude.
    public void Clear()
    {
        Speaker = "";
        Line = "";
    }

    // Made by Claude.
    public override void _EnterTree()
    {
        if (!Engine.IsEditorHint() && IsInstanceValid(GameManager.Instance))
            GameManager.Instance.StateChanged += OnStateChanged;
    }

    // The instance check covers the game quitting, which frees the autoloads too.
    // Made by Claude.
    public override void _ExitTree()
    {
        if (!Engine.IsEditorHint() && IsInstanceValid(GameManager.Instance))
            GameManager.Instance.StateChanged -= OnStateChanged;
    }

    // Made by Claude.
    public override void _Ready()
    {
        Layer = CinemaLayer + 1;
        ProcessPriority = CutsceneTiming.AfterTimeline;
        _block = new VBoxContainer
        {
            Name = "Block",
            MouseFilter = Control.MouseFilterEnum.Ignore,
            GrowVertical = Control.GrowDirection.Begin,
            Visible = false,
        };
        _block.SetAnchor(Side.Left, SideMargin);
        _block.SetAnchor(Side.Right, 1f - SideMargin);
        _block.SetAnchor(Side.Top, 1f - BottomMargin);
        _block.SetAnchor(Side.Bottom, 1f - BottomMargin);
        _block.AddThemeConstantOverride("separation", 0);
        AddChild(_block, false, InternalMode.Front);
        _speakerLabel = AddLabel("Speaker");
        _lineLabel = AddLabel("Line");
        _speakerLabel.AddThemeColorOverride("font_color", SpeakerColour);
        _lineLabel.AddThemeColorOverride("font_color", Colors.White);
        Apply();
    }

    // Outside a run it stops after applying: the next setter that stores a new value switches it on again.
    // Made by Claude.
    public override void _Process(double delta)
    {
        Apply();
        if (!IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != GameState.Cinematic)
            SetProcess(false);
    }

    // Made by Claude.
    void OnStateChanged(GameState previous, GameState current)
    {
        if (current == GameState.Cinematic) SetProcess(true);
        else if (previous == GameState.Cinematic) Clear();
    }

    // A setter stored a new value. The editor shows it at once, so scrubbing needs no frame; the game applies it on
    // its next pass.
    // Made by Claude.
    void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) Apply();
        else SetProcess(true);
    }

    // Made by Claude.
    Label AddLabel(string labelName)
    {
        var label = new Label
        {
            Name = labelName,
            MouseFilter = Control.MouseFilterEnum.Ignore,
            HorizontalAlignment = HorizontalAlignment.Center,
            AutowrapMode = TextServer.AutowrapMode.WordSmart,
        };
        label.AddThemeColorOverride("font_outline_color", OutlineColour);
        _block.AddChild(label);
        return label;
    }

    // Made by Claude.
    void Apply()
    {
        if (_lineLabel == null) return; // a setter before _Ready, which applies
        bool shown = _line.Length > 0;
        _block.Visible = shown;
        if (!shown) return;
        float scale = GetViewport().GetVisibleRect().Size.Y / DesignHeight;
        _speakerLabel.Visible = _speaker.Length > 0;
        _speakerLabel.Text = _speaker.ToUpperInvariant();
        _lineLabel.Text = _line;
        if (Mathf.IsEqualApprox(scale, _appliedScale)) return;
        _appliedScale = scale;
        _speakerLabel.AddThemeFontSizeOverride("font_size", Mathf.Max(1, Mathf.RoundToInt(SpeakerFontSize * scale)));
        _lineLabel.AddThemeFontSizeOverride("font_size", Mathf.Max(1, Mathf.RoundToInt(LineFontSize * scale)));
        int outline = Mathf.Max(1, Mathf.RoundToInt(OutlineSize * scale));
        _speakerLabel.AddThemeConstantOverride("outline_size", outline);
        _lineLabel.AddThemeConstantOverride("outline_size", outline);
    }
}

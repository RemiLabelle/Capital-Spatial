using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// What the cutscene draws over the picture: a flash (white or tinted), a black fade, and cinema bars that leave a
/// TargetAspect picture in any window. A layer at 0 is hidden, so it costs nothing. It draws on the canvas layer above
/// the HUD's, so the fade and the flash cover the HUD too, and it clears itself when the game returns to Gameplay.
/// Keyed setters store; it applies once per frame after the timeline, and processes for a whole run, because Godot
/// fixes a frame's process list before the pass, so switched on by a key during the timeline's step it would first
/// run on the next frame, and switched on and off per value it would apply only every other frame.
/// </summary>
[Tool]
[GlobalClass]
public partial class CinemaOverlay : CanvasLayer
{
    const int HudLayer = 10; // Hud.cs

    Color _flash;
    float _fade;
    float _letterbox;
    float _targetAspect = 2.39f;
    // Built on the first _Ready, drawn in this order.
    ColorRect _flashRect;
    ColorRect _topBar;
    ColorRect _bottomBar;
    ColorRect _black;

    /// <summary>The flash's colour, white or tinted. Its alpha is how much: 0 none, 1 all the screen.</summary>
    [ExportGroup("Keyed")]
    [Export]
    public Color Flash
    {
        get => _flash;
        set
        {
            if (value == _flash) return;
            _flash = value;
            Stored();
        }
    }

    /// <summary>The black over everything, the flash and the bars too: 0 none, 1 the screen is black.</summary>
    [Export(PropertyHint.Range, "0,1")]
    public float Fade
    {
        get => _fade;
        set
        {
            if (value == _fade) return;
            _fade = value;
            Stored();
        }
    }

    /// <summary>The bars at the top and the bottom: 0 none, 1 in, leaving a TargetAspect picture between.</summary>
    [Export(PropertyHint.Range, "0,1")]
    public float Letterbox
    {
        get => _letterbox;
        set
        {
            if (value == _letterbox) return;
            _letterbox = value;
            Stored();
        }
    }

    /// <summary>
    /// The picture's width over its height with the bars in (2.39 is 2.39:1). A window as wide or wider gets no bars.
    /// </summary>
    [ExportGroup("Frame")]
    [Export(PropertyHint.Range, "1,4,0.01")]
    public float TargetAspect
    {
        get => _targetAspect;
        set
        {
            if (value == _targetAspect) return;
            _targetAspect = value;
            Stored();
        }
    }

    /// <summary>
    /// Each bar's share of the view's height that leaves a picture targetAspect wide between the two, in a view
    /// viewAspect wide (both width over height): 0 when the view is as wide or wider.
    /// </summary>
    public static float BarShare(float viewAspect, float targetAspect) =>
        Mathf.Max(0f, (1f - viewAspect / targetAspect) / 2f);

    /// <summary>Takes every layer off: Flash's alpha, Fade and Letterbox to 0. Flash keeps its colour.</summary>
    public void Clear()
    {
        Flash = new Color(_flash, 0f);
        Fade = 0f;
        Letterbox = 0f;
    }

    // It subscribes here, as slide 25's CameraManager does: every autoload's _Ready runs before any _Ready of a main
    // scene's nodes, so GameManager.Instance is set even when the scene is run as the main scene (the preview). An
    // overlay that comes back into the tree runs _Ready again (_ExitTree asks for it); its rects are built already.
    public override void _Ready()
    {
        if (!Engine.IsEditorHint())
            GameManager.Instance.StateChanged += OnStateChanged;
        Layer = HudLayer + 1;
        ProcessPriority = CutsceneTiming.AfterTimeline;
        if (_black == null) BuildRects();
        Apply();
    }

    // Leaving the tree unsubscribes, and the request makes the next entry run _Ready again, so an overlay that comes
    // back subscribes again, once. The instance check covers the game quitting, which frees the autoloads too.
    public override void _ExitTree()
    {
        if (!Engine.IsEditorHint() && IsInstanceValid(GameManager.Instance))
        {
            GameManager.Instance.StateChanged -= OnStateChanged;
            RequestReady();
        }
    }

    // Outside a run it stops after applying: the next setter that stores a new value switches it on again.
    public override void _Process(double delta)
    {
        Apply();
        if (!IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != GameState.Cutscene)
            SetProcess(false);
    }

    void OnStateChanged(GameState previous, GameState current)
    {
        if (current == GameState.Cutscene) SetProcess(true);
        else if (current == GameState.Gameplay) Clear();
    }

    // A setter stored a new value. The editor shows it at once, so scrubbing needs no frame; the game applies it on
    // its next pass.
    void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) Apply();
        else SetProcess(true);
    }

    void BuildRects()
    {
        _flashRect = AddRect("Flash");
        _topBar = AddRect("TopBar");
        _bottomBar = AddRect("BottomBar");
        _black = AddRect("Black");
        _topBar.Color = _bottomBar.Color = Colors.Black;
    }

    ColorRect AddRect(string rectName)
    {
        var rect = new ColorRect { Name = rectName, MouseFilter = Control.MouseFilterEnum.Ignore, Visible = false };
        rect.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        AddChild(rect, false, InternalMode.Front);
        return rect;
    }

    // An amount past 0 or 1 (a curve's overshoot) counts as that end. The bars follow the view's visible rect, so a
    // window resized during a run keeps a TargetAspect picture.
    void Apply()
    {
        if (_black == null) return; // a setter before _Ready, which applies
        float flash = Mathf.Clamp(_flash.A, 0f, 1f);
        _flashRect.Color = new Color(_flash, flash);
        _flashRect.Visible = flash > 0f;
        float fade = Mathf.Clamp(_fade, 0f, 1f);
        _black.Color = new Color(0f, 0f, 0f, fade);
        _black.Visible = fade > 0f;
        Vector2 view = GetViewport().GetVisibleRect().Size;
        float bar = Mathf.Clamp(_letterbox, 0f, 1f) * BarShare(view.X / Mathf.Max(view.Y, 1f), _targetAspect);
        _topBar.SetAnchorAndOffset(Side.Bottom, bar, 0f);
        _bottomBar.SetAnchorAndOffset(Side.Top, 1f - bar, 0f);
        _topBar.Visible = _bottomBar.Visible = bar > 0f;
    }
}

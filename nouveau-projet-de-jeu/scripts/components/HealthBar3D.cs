#nullable enable
using Godot;

namespace CapitalSpatial.Components;

/// <summary>
/// Reusable world-space 3D health bar (Component + Observer patterns): attaches to any entity with a
/// <see cref="HealthComponent"/>, stays hidden at rest (zero per-frame cost), and pops up cleanly facing the
/// active camera whenever the entity takes damage (e.g., during a natural disaster or heat) or heals while visible.
/// Unsubscribes in <see cref="_ExitTree"/> and re-subscribes in <see cref="_EnterTree"/>.
/// </summary>
public partial class HealthBar3D : Node3D
{
    const float ShowAfterHitSeconds = 4.0f;
    const float ShowAfterHealSeconds = 2.5f;

    static readonly Color BgColor = new(0.06f, 0.08f, 0.11f, 0.88f);
    static readonly Color TrackColor = new(0.18f, 0.21f, 0.26f, 0.92f);
    static readonly Color FullColor = new(0.22f, 0.85f, 0.48f);
    static readonly Color MidColor = new(0.98f, 0.78f, 0.18f);
    static readonly Color LowColor = new(1.0f, 0.27f, 0.23f);

    HealthComponent? _health;
    MeshInstance3D _fill = null!;
    StandardMaterial3D _fillMat = null!;
    Label3D _label = null!;
    float _barWidth;
    float _barHeight;
    float _lastHp = -1f;
    float _hideTimer;
    bool _initialized;
    bool _listening;

    /// <summary>Configures bar dimensions, vertical offset and target <see cref="HealthComponent"/>.</summary>
    public void Bind(HealthComponent health, float heightOffset, float width = 1.4f, float height = 0.16f, int fontSize = 34)
    {
        _health = health;
        _barWidth = width;
        _barHeight = height;
        Position = new Vector3(0f, heightOffset, 0f);
        Name = "HealthBar3D";

        BuildVisuals(fontSize);
        _lastHp = health.Current;
        _initialized = true;
        HideBar();
        Attach();
    }

    public override void _EnterTree()
    {
        if (!_initialized) return;
        Attach();
        if (_health is not null && IsInstanceValid(_health))
        {
            _lastHp = _health.Current;
            UpdateVisuals(_health.Current, _health.MaxHealth);
        }
    }

    public override void _ExitTree()
    {
        Detach();
        HideBar();
    }

    void Attach()
    {
        if (_listening || _health is null || !IsInstanceValid(_health)) return;
        _health.HealthChanged += OnHealthChanged;
        _health.Died += OnDied;
        _listening = true;
    }

    void Detach()
    {
        if (!_listening) return;
        if (_health is not null && IsInstanceValid(_health))
        {
            _health.HealthChanged -= OnHealthChanged;
            _health.Died -= OnDied;
        }
        _listening = false;
    }

    void BuildVisuals(int fontSize)
    {
        float pad = _barHeight * 0.28f;

        var bg = new MeshInstance3D
        {
            Name = "Background",
            Mesh = new QuadMesh { Size = new Vector2(_barWidth + pad * 2f, _barHeight + pad * 2f) },
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            MaterialOverride = MakeMaterial(BgColor, transparent: true, renderPriority: 8),
        };
        AddChild(bg);

        var track = new MeshInstance3D
        {
            Name = "Track",
            Position = new Vector3(0f, 0f, 0.005f),
            Mesh = new QuadMesh { Size = new Vector2(_barWidth, _barHeight) },
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            MaterialOverride = MakeMaterial(TrackColor, transparent: true, renderPriority: 9),
        };
        AddChild(track);

        _fillMat = MakeMaterial(FullColor, transparent: false, renderPriority: 10);
        _fill = new MeshInstance3D
        {
            Name = "Fill",
            Position = new Vector3(0f, 0f, 0.01f),
            Mesh = new QuadMesh { Size = new Vector2(_barWidth, _barHeight) },
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            MaterialOverride = _fillMat,
        };
        AddChild(_fill);

        _label = new Label3D
        {
            Name = "HpLabel",
            Position = new Vector3(0f, _barHeight * 0.5f + pad + _barHeight * 0.65f, 0.015f),
            FontSize = fontSize,
            PixelSize = _barHeight / 40f,
            OutlineSize = 6,
            Modulate = Colors.White,
            OutlineModulate = new Color(0.05f, 0.06f, 0.09f, 0.95f),
            Shaded = false,
            NoDepthTest = false,
            RenderPriority = 11,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Bottom,
        };
        AddChild(_label);
    }

    static StandardMaterial3D MakeMaterial(Color color, bool transparent, int renderPriority) => new()
    {
        AlbedoColor = color,
        ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
        Transparency = transparent ? BaseMaterial3D.TransparencyEnum.Alpha : BaseMaterial3D.TransparencyEnum.Disabled,
        CullMode = BaseMaterial3D.CullModeEnum.Disabled,
        RenderPriority = renderPriority,
    };

    void OnHealthChanged(float current, float max)
    {
        if (!_initialized)
        {
            _lastHp = current;
            return;
        }

        bool damaged = current < _lastHp - 0.001f;
        bool healed = current > _lastHp + 0.001f;
        _lastHp = current;

        if (current <= 0f)
        {
            HideBar();
            return;
        }

        UpdateVisuals(current, max);

        if (damaged)
            ShowBar(ShowAfterHitSeconds);
        else if (healed)
            ShowBar(ShowAfterHealSeconds);
    }

    void OnDied() => HideBar();

    void UpdateVisuals(float current, float max)
    {
        float ratio = max > 0f ? Mathf.Clamp(current / max, 0f, 1f) : 0f;
        _fill.Visible = ratio > 0.001f;
        if (_fill.Visible)
        {
            _fill.Scale = new Vector3(ratio, 1f, 1f);
            _fill.Position = new Vector3(-(1f - ratio) * _barWidth * 0.5f, 0f, 0.01f);
            _fillMat.AlbedoColor = ratio > 0.6f ? FullColor : ratio > 0.3f ? MidColor : LowColor;
        }
        int shownCurrent = Mathf.CeilToInt(current);
        int shownMax = Mathf.CeilToInt(max);
        _label.Text = $"{shownCurrent} / {shownMax} PV";
    }

    void ShowBar(float duration)
    {
        _hideTimer = Mathf.Max(_hideTimer, duration);
        if (!Visible)
        {
            Visible = true;
            SetProcess(true);
            FaceCamera();
        }
    }

    void HideBar()
    {
        _hideTimer = 0f;
        Visible = false;
        SetProcess(false);
    }

    public override void _Process(double delta)
    {
        if (!Visible)
        {
            SetProcess(false);
            return;
        }

        FaceCamera();

        _hideTimer -= (float)delta;
        if (_hideTimer <= 0f)
            HideBar();
    }

    void FaceCamera()
    {
        if (!IsInsideTree()) return;
        var camera = GetViewport()?.GetCamera3D();
        if (camera is not null && IsInstanceValid(camera))
            GlobalBasis = camera.GlobalBasis;
    }
}

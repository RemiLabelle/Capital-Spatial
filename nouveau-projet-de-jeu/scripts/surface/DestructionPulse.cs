#nullable enable
using System;
using CapitalSpatial.Audio;
using CapitalSpatial.Components;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// A reusable projectile fired by <see cref="DestructionRayTool"/> and managed by <see cref="ProjectilePool"/>
/// (Object Pool pattern, GDD 5.1 &amp; 5.7). Travels toward the aimed point; terrain stops it and hitting an
/// <see cref="IDamageable"/> deals damage before the projectile returns itself to the pool.
/// </summary>
public partial class DestructionPulse : Node3D
{
    const float Speed = 48f;
    const float MaxLifetime = 0.6f;

    Vector3 _direction;
    float _damage;
    float _life;
    bool _active;
    Action<DestructionPulse>? _release;

    public bool IsActive => _active;

    public override void _Ready()
    {
        var mesh = new MeshInstance3D
        {
            Name = "Visual",
            Mesh = new CapsuleMesh { Radius = 0.08f, Height = 0.55f },
            RotationDegrees = new Vector3(90f, 0f, 0f),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            MaterialOverride = new StandardMaterial3D
            {
                AlbedoColor = new Color(0.25f, 0.92f, 1.0f),
                EmissionEnabled = true,
                Emission = new Color(0.15f, 0.85f, 1.0f),
                EmissionEnergyMultiplier = 3.2f,
                ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            },
        };
        AddChild(mesh);
        Deactivate();
    }

    /// <summary>Activates this pooled projectile without instantiating a new node.</summary>
    public void Activate(Vector3 origin, Vector3 direction, float damage, Action<DestructionPulse> onRelease)
    {
        _direction = direction.Normalized();
        _damage = damage;
        _life = MaxLifetime;
        _release = onRelease;
        _active = true;
        GlobalPosition = origin;
        if (_direction.LengthSquared() > 0.001f)
        {
            var up = Mathf.Abs(_direction.Dot(Vector3.Up)) > 0.99f ? Vector3.Right : Vector3.Up;
            LookAt(origin + _direction, up);
        }
        Visible = true;
        ProcessMode = ProcessModeEnum.Inherit;
        SetPhysicsProcess(true);
    }

    /// <summary>Deactivates this projectile and hides it until the pool reuses it.</summary>
    public void Deactivate()
    {
        _active = false;
        _release = null;
        Visible = false;
        SetPhysicsProcess(false);
        ProcessMode = ProcessModeEnum.Disabled;
    }

    public override void _PhysicsProcess(double delta)
    {
        if (!_active) return;

        float dt = (float)delta;
        _life -= dt;
        if (_life <= 0f)
        {
            ReturnToPool();
            return;
        }

        Vector3 from = GlobalPosition;
        Vector3 to = from + _direction * Speed * dt;

        var world = GetWorld3D();
        if (world is not null)
        {
            var query = PhysicsRayQueryParameters3D.Create(from, to, 1u | PlacedBuilding.RayLayer);
            var hit = world.DirectSpaceState.IntersectRay(query);
            if (hit.Count > 0)
            {
                Vector3 hitPos = (Vector3)hit["position"];
                if (hit["collider"].AsGodotObject() is Node collider
                    && collider.GetParentOrNull<IDamageable>() is { IsDead: false } target)
                {
                    target.TakeDamage(_damage);
                    AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxPulseHit, hitPos);
                }
                ReturnToPool();
                return;
            }
        }

        GlobalPosition = to;
    }

    void ReturnToPool()
    {
        var callback = _release;
        Deactivate();
        callback?.Invoke(this);
    }
}

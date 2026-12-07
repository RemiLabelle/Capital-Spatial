using Godot;

/// <summary>
/// What the current camera of a viewport sees this frame: where it stands, the six sides of its view, and how tall things
/// show on screen. Worked out once a frame per viewport and shared by all who ask, without making garbage.
/// </summary>
public sealed class CameraView
{
    static readonly CameraView Shared = new();
    readonly Plane[] _sides = new Plane[6]; // facing out of the view
    ulong _frame = ulong.MaxValue;
    Viewport _viewport;
    bool _hasCamera;
    Vector3 _forward;
    bool _orthogonal;
    float _pixelsPerMetre; // on screen: for a thing 1 m in front of the camera, or anywhere with an orthogonal camera

    /// <summary>Where the camera is.</summary>
    public Vector3 Position { get; private set; }

    /// <summary>The view of the viewport's current camera this frame, or null when it has none.</summary>
    // Made by Claude.
    public static CameraView Of(Viewport viewport)
    {
        ulong frame = Engine.GetProcessFrames();
        if (Shared._frame != frame || Shared._viewport != viewport) Shared.Look(viewport, frame);
        return Shared._hasCamera ? Shared : null;
    }

    /// <summary>Whether any part of a box (world space) is in view.</summary>
    // Made by Claude.
    public bool Sees(Aabb box)
    {
        foreach (var side in _sides)
        {
            // The corner deepest inside this side: when even that one is outside, the whole box is.
            Vector3 n = side.Normal;
            var deepest = new Vector3(n.X > 0f ? box.Position.X : box.End.X, n.Y > 0f ? box.Position.Y : box.End.Y,
                n.Z > 0f ? box.Position.Z : box.End.Z);
            if (side.DistanceTo(deepest) > 0f) return false;
        }
        return true;
    }

    /// <summary>How many pixels tall a thing <paramref name="metres"/> high at <paramref name="place"/> shows on screen.</summary>
    // Made by Claude.
    public float PixelsTall(float metres, Vector3 place)
    {
        if (_orthogonal) return metres * _pixelsPerMetre;
        float depth = (place - Position).Dot(_forward);
        return depth > 0f ? metres * _pixelsPerMetre / depth : float.PositiveInfinity;
    }

    // Made by Claude.
    void Look(Viewport viewport, ulong frame)
    {
        (_frame, _viewport) = (frame, viewport);
        var camera = viewport?.GetCamera3D();
        _hasCamera = camera != null;
        if (!_hasCamera) return;
        Transform3D eye = camera.GetCameraTransform();
        Projection lens = camera.GetCameraProjection();
        Position = eye.Origin;
        _forward = -eye.Basis.Z.Normalized();
        _orthogonal = lens.IsOrthogonal();
        _pixelsPerMetre = lens.Y.Y * ScreenHeight(viewport) / 2f;
        for (int i = 0; i < _sides.Length; i++)
            _sides[i] = eye * lens.GetProjectionPlane((Projection.Planes)i);
    }

    // Pixels of the picture the viewport draws: its window's, or the SubViewport's own.
    // Made by Claude.
    static float ScreenHeight(Viewport viewport) => viewport switch
    {
        Window window => window.Size.Y,
        SubViewport picture => picture.Size.Y,
        _ => viewport.GetVisibleRect().Size.Y,
    };
}

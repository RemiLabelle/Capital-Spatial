using System;
using Godot;

namespace CapitalSpatial.Warp;

/// <summary>
/// Shows the time warp over whatever is behind it. The warp draws into a transparent SubViewport
/// that has as many pixels as this control covers on the window, times RenderScale.
///
/// In a cut scene: instance warp_view.tscn full-screen over the game; once it is in the tree, call
/// Warp.Play() and await Warp.Finished. At run time it is opaque black with idle stars as soon as it
/// enters the tree (the editor runs no script, so there it shows transparent). Once gone it draws
/// nothing: free it after Finished, or keep it to play again. It follows its process mode: under a
/// paused tree Finished waits for the unpause, and PROCESS_MODE_ALWAYS runs it through a pause. The
/// durations are the nested WarpTunnel's timeline (Editable Children on the instance).
/// </summary>
[GlobalClass]
public partial class WarpView : Control
{
    double _renderScale = 1.0;

    [Export(PropertyHint.Range, "0.1,4.0,0.05")]
    public double RenderScale
    {
        get => _renderScale;
        set
        {
            _renderScale = value;
            // A scene that stores RenderScale sets it before the view is in the tree, and a view out of
            // the tree is not ready either (see _ExitTree): _Ready() applies it.
            if (IsNodeReady())
                Resize();
        }
    }

    WarpTunnel _warp;

    public WarpTunnel Warp => _warp ??= GetNode<WarpTunnel>("Viewport/WarpTunnel");

    /// <summary>
    /// How many pixels a picture of pictureSize covers in a view of viewSize that the window shows on
    /// windowPixels, times pixelScale; at least one, even in a minimised window.
    /// </summary>
    // Made by Claude.
    public static Vector2I RenderSize(Vector2 pictureSize, Vector2 viewSize, Vector2I windowPixels, double pixelScale)
    {
        var size = new Vector2(windowPixels.X, windowPixels.Y) * pictureSize / viewSize * (float)pixelScale;
        return new Vector2I(
            Math.Max((int)Math.Round(size.X, MidpointRounding.AwayFromZero), 1),
            Math.Max((int)Math.Round(size.Y, MidpointRounding.AwayFromZero), 1));
    }

    /// <summary>Fits the window, matches what the warp shows now, then follows it.</summary>
    // Made by Claude.
    public override void _Ready()
    {
        GetNode<TextureRect>("Picture").Texture = GetNode<SubViewport>("Viewport").GetTexture();
        Resized += Resize;
        GetWindow().SizeChanged += Resize;
        Resize();
        FollowWarp();
        Warp.VisibilityChanged += FollowWarp;
    }

    /// <summary>Out of the tree there is no window to fit: let go of it, and be made ready again on the way back.</summary>
    // Made by Claude.
    public override void _ExitTree()
    {
        Resized -= Resize;
        GetWindow().SizeChanged -= Resize;
        Warp.VisibilityChanged -= FollowWarp;
        RequestReady();
    }

    /// <summary>Advances the warp by nothing so that the picture fits the new size before any frame is processed.</summary>
    // Made by Claude.
    void Resize()
    {
        GetNode<SubViewport>("Viewport").Size = RenderSize(Size, GetViewportRect().Size, GetWindow().Size, RenderScale);
        Warp.Advance(0.0);
    }

    /// <summary>
    /// The warp hides itself once it is gone, and then nothing of the view is drawn: the viewport renders
    /// one last, clear frame and then no more, and the picture leaves the window. Play() shows both again.
    /// </summary>
    // Made by Claude.
    void FollowWarp()
    {
        GetNode<CanvasItem>("Picture").Visible = Warp.Visible;
        GetNode<SubViewport>("Viewport").RenderTargetUpdateMode = Warp.Visible
            ? SubViewport.UpdateMode.Always
            : SubViewport.UpdateMode.Once;
    }
}

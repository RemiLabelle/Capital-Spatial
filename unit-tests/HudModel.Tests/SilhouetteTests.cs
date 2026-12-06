using System.Numerics;

public class SilhouetteTests
{
    static readonly Vector3 Eye = new(3, -2, 5);

    [Theory]
    [InlineData(0f, 0f, -10f)]
    [InlineData(10f, 0f, 0f)]
    [InlineData(0f, 10f, 0f)] // looking straight up
    [InlineData(0f, -10f, 0f)] // and straight down
    [InlineData(-6f, 0f, 8f)]
    [InlineData(20f / 7, -30f / 7, 60f / 7)] // oblique: no component zero
    [InlineData(-20f / 7, 30f / 7, -60f / 7)]
    public void TheOutlineIsWhereTheSightLinesTouchTheSphere(float x, float y, float z)
    {
        var centre = Eye + new Vector3(x, y, z); // 10 from the eye
        var points = Silhouette.Of(Eye, centre, 6, 16);
        var axis = Vector3.Normalize(centre - Eye);
        Assert.Equal(16, points.Count);
        Assert.All(points, p =>
        {
            Assert.Equal(6f, Vector3.Distance(p, centre), 3);
            Assert.Equal(0f, Vector3.Dot(p - Eye, p - centre), 2);
            Assert.Equal(6.4f, Vector3.Dot(p - Eye, axis), 3); // 10 - 6² / 10 along the sight line
        });
    }

    [Fact]
    public void TheOutlineGoesEvenlyAllRound()
    {
        var centre = Eye + new Vector3(0, 0, -10);
        var points = Silhouette.Of(Eye, centre, 6, 4);
        var ring = Eye + new Vector3(0, 0, -6.4f);
        Assert.Equal(0f, Vector3.Distance(points.Aggregate(Vector3.Zero, (sum, p) => sum + p) / 4, ring), 3);
        Assert.Equal(4.8f * MathF.Sqrt(2), Vector3.Distance(points[0], points[1]), 3); // a quarter turn apart
    }

    [Theory]
    [InlineData(2f)]
    [InlineData(6f)] // on the surface
    public void FromInsideOrOnTheSphereThereIsNoOutline(float distance) =>
        Assert.Empty(Silhouette.Of(Eye, Eye + new Vector3(0, 0, -distance), 6, 16));
}

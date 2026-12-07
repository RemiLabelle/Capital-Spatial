using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// A tube of elliptic rings along +Z, for the plasma's shells and wake, with its shape in the scene so it shows in the
/// editor and its ends reach the shaders as uniforms. Ring j of Rings sits at u = (j / Rings)^1.6 of the way from TipZ
/// to EndZ, so the rings crowd toward the tip, where the shape bends most. A ring's half-width is
/// lerp(StartWidth, EndWidth, √u), its half-height that times lerp(HeightRatioFrom, HeightRatioTo, u), and its middle
/// rises from AxisYFrom at the tip to AxisYTo halfway along (a smoothstep), then stays. UV.x is the turn around the
/// tube (0 to 1, from +X toward +Y), UV.y is u; the normals point into the tube. Each ring's first and last vertex are
/// the same point, so the seam closes. The defaults are the bow shock's outer shell (the preview's
/// PlasmaMeshes.BowShock).
/// </summary>
[Tool]
[GlobalClass]
public partial class PlasmaTubeMesh : PrimitiveMesh
{
    // How the rings crowd toward the tip: ring j sits at u = (j / Rings)^RingCrowding.
    const float RingCrowding = 1.6f;

    float _tipZ = -5.95f;
    float _length = 8.6f;
    float _startWidth = 0.05f;
    float _endWidth = 7.2348f;
    float _heightRatioFrom = 0.62f;
    float _heightRatioTo = 0.62f;
    float _axisYFrom = 1.5f;
    float _axisYTo = 2.6f;
    int _sides = 48;
    int _rings = 36;

    /// <summary>Where the tube starts, its tip, on the Z axis in metres (the ship's nose is toward -Z).</summary>
    [ExportGroup("Length")]
    [Export(PropertyHint.Range, "-100,100,0.01,or_less,or_greater,suffix:m")]
    public float TipZ
    {
        get => _tipZ;
        set
        {
            _tipZ = value;
            RequestUpdate();
        }
    }

    /// <summary>How long the tube is along +Z from its tip, in metres: its open end is at EndZ.</summary>
    [Export(PropertyHint.Range, "0,2000,0.01,or_greater,suffix:m")]
    public float Length
    {
        get => _length;
        set
        {
            _length = value;
            RequestUpdate();
        }
    }

    /// <summary>The half-width of the tip's ring, in metres: more than 0 keeps the tip's normals defined.</summary>
    [ExportGroup("Section")]
    [Export(PropertyHint.Range, "0,50,0.001,or_greater,suffix:m")]
    public float StartWidth
    {
        get => _startWidth;
        set
        {
            _startWidth = value;
            RequestUpdate();
        }
    }

    /// <summary>The half-width of the open end's ring, in metres.</summary>
    [Export(PropertyHint.Range, "0,50,0.001,or_greater,suffix:m")]
    public float EndWidth
    {
        get => _endWidth;
        set
        {
            _endWidth = value;
            RequestUpdate();
        }
    }

    /// <summary>A ring's half-height over its half-width at the tip: 1 is round, less is flatter.</summary>
    [Export(PropertyHint.Range, "0,4,0.01")]
    public float HeightRatioFrom
    {
        get => _heightRatioFrom;
        set
        {
            _heightRatioFrom = value;
            RequestUpdate();
        }
    }

    /// <summary>The same at the open end; between, it follows u.</summary>
    [Export(PropertyHint.Range, "0,4,0.01")]
    public float HeightRatioTo
    {
        get => _heightRatioTo;
        set
        {
            _heightRatioTo = value;
            RequestUpdate();
        }
    }

    /// <summary>The height of the tip ring's middle, in metres.</summary>
    [Export(PropertyHint.Range, "-20,20,0.01,or_less,or_greater,suffix:m")]
    public float AxisYFrom
    {
        get => _axisYFrom;
        set
        {
            _axisYFrom = value;
            RequestUpdate();
        }
    }

    /// <summary>The height of the rings' middle from halfway along to the open end, in metres.</summary>
    [Export(PropertyHint.Range, "-20,20,0.01,or_less,or_greater,suffix:m")]
    public float AxisYTo
    {
        get => _axisYTo;
        set
        {
            _axisYTo = value;
            RequestUpdate();
        }
    }

    /// <summary>How many faces go around the tube (at least 3).</summary>
    [ExportGroup("Detail")]
    [Export(PropertyHint.Range, "3,256,1")]
    public int Sides
    {
        get => _sides;
        set
        {
            _sides = value;
            RequestUpdate();
        }
    }

    /// <summary>How many faces go along the tube (at least 1): Rings + 1 rings.</summary>
    [Export(PropertyHint.Range, "1,256,1")]
    public int Rings
    {
        get => _rings;
        set
        {
            _rings = value;
            RequestUpdate();
        }
    }

    /// <summary>Where the tube's open end is on the Z axis, in metres.</summary>
    public float EndZ => TipZ + Length;

    // Made by Claude.
    public override Godot.Collections.Array _CreateMeshArray()
    {
        int sides = Mathf.Max(_sides, 3);
        int rings = Mathf.Max(_rings, 1);
        int across = sides + 1;
        var vertices = new Vector3[across * (rings + 1)];
        var uvs = new Vector2[vertices.Length];
        for (int j = 0; j <= rings; j++)
        {
            float u = Mathf.Pow((float)j / rings, RingCrowding);
            float halfWidth = Mathf.Lerp(_startWidth, _endWidth, Mathf.Sqrt(u));
            float halfHeight = halfWidth * Mathf.Lerp(_heightRatioFrom, _heightRatioTo, u);
            float axisY = Mathf.Lerp(_axisYFrom, _axisYTo, Mathf.SmoothStep(0f, 0.5f, u));
            var middle = new Vector3(0f, axisY, _tipZ + u * _length);
            for (int i = 0; i <= sides; i++)
            {
                // The last vertex takes the first one's angle, not 2π: the same point, so the seam closes exactly.
                float angle = i % sides * Mathf.Tau / sides;
                vertices[j * across + i] =
                    middle + new Vector3(Mathf.Cos(angle) * halfWidth, Mathf.Sin(angle) * halfHeight, 0f);
                uvs[j * across + i] = new Vector2((float)i / sides, u);
            }
        }
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = vertices;
        arrays[(int)Mesh.ArrayType.Normal] = Normals(vertices, sides, rings);
        arrays[(int)Mesh.ArrayType.TexUV] = uvs;
        arrays[(int)Mesh.ArrayType.Index] = Indices(sides, rings);
        return arrays;
    }

    // Each vertex's normal, into the tube: across the differences to its neighbours around and along. The seam's two
    // vertices take the same neighbours, so they get the same normal.
    // Made by Claude.
    static Vector3[] Normals(Vector3[] vertices, int sides, int rings)
    {
        int across = sides + 1;
        var normals = new Vector3[vertices.Length];
        for (int j = 0; j <= rings; j++)
        {
            for (int i = 0; i <= sides; i++)
            {
                int before = i == 0 ? sides - 1 : i - 1;
                int after = i == sides ? 1 : i + 1;
                Vector3 around = vertices[j * across + after] - vertices[j * across + before];
                Vector3 along = vertices[Mathf.Min(j + 1, rings) * across + i]
                    - vertices[Mathf.Max(j - 1, 0) * across + i];
                Vector3 normal = along.Cross(around);
                normals[j * across + i] = Unit(normal);
            }
        }
        return normals;
    }

    // The direction of a normal, forward when it has none (a collapsed ring).
    // Made by Claude.
    static Vector3 Unit(Vector3 normal) => normal.LengthSquared() < 1e-10f ? Vector3.Forward : normal.Normalized();

    // Two triangles for each face between ring j and ring j + 1.
    // Made by Claude.
    static int[] Indices(int sides, int rings)
    {
        int across = sides + 1;
        var indices = new int[sides * rings * 6];
        int k = 0;
        for (int j = 0; j < rings; j++)
        {
            for (int i = 0; i < sides; i++)
            {
                int a = j * across + i;
                int b = a + 1;
                int c = a + across;
                int d = c + 1;
                indices[k++] = a;
                indices[k++] = b;
                indices[k++] = c;
                indices[k++] = b;
                indices[k++] = d;
                indices[k++] = c;
            }
        }
        return indices;
    }
}

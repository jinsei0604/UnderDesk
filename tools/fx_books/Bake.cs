// 使い方: Bake.exe <場面> <倍率(1=本番の細かさ)> <出す所>
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading.Tasks;

public static unsafe class Noise
{
    static float H(int x, int y, int z, int s)
    {
        unchecked
        {
            uint n = (uint)(x * 374761393 + y * 668265263 + z * 2147483647 + s * 1274126177);
            n = (n ^ (n >> 13)) * 1274126177u; n ^= n >> 16;
            return (n & 0xffffff) / 16777215f;
        }
    }
    public static float V(float x, float y, float z, int s)
    {
        int i = (int)Math.Floor(x), j = (int)Math.Floor(y), k = (int)Math.Floor(z);
        float a = x - i, b = y - j, c = z - k;
        a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b); c = c * c * (3 - 2 * c);
        float l0 = L(L(H(i, j, k, s), H(i + 1, j, k, s), a), L(H(i, j + 1, k, s), H(i + 1, j + 1, k, s), a), b);
        float l1 = L(L(H(i, j, k + 1, s), H(i + 1, j, k + 1, s), a), L(H(i, j + 1, k + 1, s), H(i + 1, j + 1, k + 1, s), a), b);
        return L(l0, l1, c);
    }
    static float L(float a, float b, float t) { return a + (b - a) * t; }
    public static float Fbm(float x, float y, float z, int o, int s)
    {
        float a = .5f, r = 0f, n = 0f;
        for (int i = 0; i < o; i++) { r += a * V(x, y, z, s + i * 17); n += a; x = x * 2.03f + 7.1f; y = y * 2.03f + 3.7f; z = z * 2.03f + 5.3f; a *= .5f; }
        return r / n;
    }
}

public static unsafe class Program
{
    public static readonly string[] FIRE = { "#4a1210", "#7c1f10", "#b43a10", "#e0601a", "#f88a28", "#ffb23e", "#ffd66a", "#fff0b0", "#fffdf0" };
    public static readonly string[] SMOKE = { "#17131a", "#241d24", "#352b30", "#4a3d3e", "#64534f", "#827067", "#a08e82" };

    static Random rnd = new Random(5);
    static float R(float a, float b) { return a + (float)rnd.NextDouble() * (b - a); }

    // 燃料の塊を置く（こぶ付きの球）。外向きの速さも入れる。
    public static void Blob(Fluid f, float cx, float cy, float cz, float r, float fuel, float temp, float soot, float push, float rough, int seed, float up = 0f, float flat = 1f)
    {
        int x0 = Math.Max(1, (int)(cx - r * 1.8f)), x1 = Math.Min(f.nx - 2, (int)(cx + r * 1.8f));
        int y0 = Math.Max(0, (int)(cy - r * 1.8f)), y1 = Math.Min(f.ny - 2, (int)(cy + r * 1.8f));
        int z0 = Math.Max(1, (int)(cz - r * 1.8f)), z1 = Math.Min(f.nz - 2, (int)(cz + r * 1.8f));
        Parallel.For(z0, z1 + 1, Fluid.Po, k =>
        {
            for (int j = y0; j <= y1; j++) for (int i = x0; i <= x1; i++)
                {
                    float dx = i + .5f - cx, dy = (j + .5f - cy) / flat, dz = k + .5f - cz;
                    float d = (float)Math.Sqrt(dx * dx + dy * dy + dz * dz);
                    float ux = dx / (d + .01f), uy = dy / (d + .01f), uz = dz / (d + .01f);
                    // 向きごとに半径を変える（こぶ）＋細かいむら
                    float n = Noise.Fbm(ux * 2.6f + 11f, uy * 2.6f + 4f, uz * 2.6f + 7f, 3, seed);
                    float m = Noise.Fbm(i * .22f, j * .22f, k * .22f, 3, seed + 50);
                    float rr = r * (1f + (n - .5f) * 2f * rough);
                    float a = 1f - d / rr;
                    if (a <= 0f) continue;
                    a = Math.Min(1f, a * 3f) * (.35f + 1.3f * m);
                    int id = f.Id(i, j, k);
                    f.F[id] += fuel * a; f.T[id] = Math.Max(f.T[id], temp * a); f.S[id] += soot * a;
                    float p = push * (.4f + 1.2f * n) * Math.Min(1f, d / r + .15f);
                    f.u[id] += ux * p; f.v[id] += uy * p + up; f.w[id] += uz * p;
                }
        });
    }

    // 決まった向きへ飛ぶ塊
    public static void Jet(Fluid f, float cx, float cy, float cz, float r, float fuel, float temp, float soot, float vx, float vy, float vz, float rough, int seed)
    {
        int x0 = Math.Max(1, (int)(cx - r * 1.8f)), x1 = Math.Min(f.nx - 2, (int)(cx + r * 1.8f));
        int y0 = Math.Max(0, (int)(cy - r * 1.8f)), y1 = Math.Min(f.ny - 2, (int)(cy + r * 1.8f));
        int z0 = Math.Max(1, (int)(cz - r * 1.8f)), z1 = Math.Min(f.nz - 2, (int)(cz + r * 1.8f));
        Parallel.For(z0, z1 + 1, Fluid.Po, k =>
        {
            for (int j = y0; j <= y1; j++) for (int i = x0; i <= x1; i++)
                {
                    float dx = i + .5f - cx, dy = j + .5f - cy, dz = k + .5f - cz;
                    float d = (float)Math.Sqrt(dx * dx + dy * dy + dz * dz);
                    float n = Noise.Fbm(i * .35f / 1f, j * .35f, k * .35f, 3, seed);
                    float a = 1f - d / (r * (1f + (n - .5f) * 2f * rough));
                    if (a <= 0f) continue;
                    a = Math.Min(1f, a * 2.5f);
                    int id = f.Id(i, j, k);
                    f.F[id] = Math.Max(f.F[id], fuel * a * (.5f + n)); f.T[id] = Math.Max(f.T[id], temp * a); f.S[id] = Math.Max(f.S[id], soot * a);
                    f.u[id] += (vx - f.u[id]) * a; f.v[id] += (vy - f.v[id]) * a; f.w[id] += (vz - f.w[id]) * a;
                }
        });
    }


    // 細かい渦を足す（丸い玉がそのまま残らないように）。燃料か熱のある所だけ
    public static void Turb(Fluid f, float amp, float wave, int seed, bool all)
    {
        float g = 1f / wave, h = .35f; float[] uu = new float[f.N], vv = new float[f.N], ww = new float[f.N];
        Parallel.For(1, f.nz - 1, Fluid.Po, k =>
        {
            for (int j = 0; j < f.ny - 1; j++) for (int i = 1; i < f.nx - 1; i++)
                {
                    int id = f.Id(i, j, k);
                    float m = all ? Math.Min(1f, f.S[id] * 2f + f.T[id]) : Math.Min(1f, f.T[id] + f.F[id]);
                    if (m < .02f) continue;
                    float x = i * g, y = j * g, z = k * g;
                    float ax1 = Noise.Fbm(x, y + h, z, 2, seed), ax0 = Noise.Fbm(x, y - h, z, 2, seed), ax3 = Noise.Fbm(x, y, z + h, 2, seed), ax2 = Noise.Fbm(x, y, z - h, 2, seed);
                    float ay1 = Noise.Fbm(x + h, y, z, 2, seed + 91), ay0 = Noise.Fbm(x - h, y, z, 2, seed + 91), ay3 = Noise.Fbm(x, y, z + h, 2, seed + 91), ay2 = Noise.Fbm(x, y, z - h, 2, seed + 91);
                    float az1 = Noise.Fbm(x + h, y, z, 2, seed + 191), az0 = Noise.Fbm(x - h, y, z, 2, seed + 191), az3 = Noise.Fbm(x, y + h, z, 2, seed + 191), az2 = Noise.Fbm(x, y - h, z, 2, seed + 191);
                    float q = amp * m / (2f * h);
                    uu[id] = q * ((az3 - az2) - (ay3 - ay2)); vv[id] = q * ((ax3 - ax2) - (az1 - az0)); ww[id] = q * ((ay1 - ay0) - (ax1 - ax0));
                }
        });
        for (int i = 0; i < f.N; i++) { f.u[i] += uu[i]; f.v[i] += vv[i]; f.w[i] += ww[i]; }
    }

    static void Main(string[] a)
    {
        System.Threading.Thread.CurrentThread.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
        Process.GetCurrentProcess().PriorityClass = ProcessPriorityClass.BelowNormal;
        string scene = a[0]; float q = float.Parse(a[1]); string outp = a[2];
        var sw = Stopwatch.StartNew();
        if (scene == "giant") { Solid.Giant(outp, a); return; }
        if (scene == "rocks") { Solid.Rocks(outp, a); return; }
        if (scene == "slabs") { Solid.Slabs(outp, a); return; }
        List<Frame> fs;
        if (scene == "splash") { fs = Splash.Run(a, out Scenes.Back, out Scenes.Front); Scenes.PrevZoom = 1; }
        else fs = Scenes.Run(scene, q, a);
        Console.WriteLine(scene + " 倍率" + q + " 枠" + fs.Count + " " + sw.Elapsed.TotalSeconds.ToString("0.0") + "秒");
        Out.Atlas(fs, Scenes.Cols, outp + ".png", Scenes.HeatGain);
        Out.Preview(fs, Scenes.PrevCols, outp + "_見本.png", Scenes.HeatGain, FIRE, SMOKE, Scenes.PrevZoom, Math.Max(1, fs.Count / 24));
        if (Scenes.Back != null)
        {
            Out.Atlas(Scenes.Back, Scenes.Cols, outp + "_back.png", Scenes.HeatGain); Out.Atlas(Scenes.Front, Scenes.Cols, outp + "_front.png", Scenes.HeatGain);
        }
    }

    public static int Even(float v, int m) { return Math.Max(m, (int)Math.Round(v / m) * m); }
}

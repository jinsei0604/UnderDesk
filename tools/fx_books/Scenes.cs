// 場面ごとの、燃料の置き方・時間・見え方
using System;
using System.Collections.Generic;
using System.Threading.Tasks;

public static unsafe class Scenes
{
    public static int Cols = 8;
    public static float HeatGain = 1.0f;
    public static int PrevCols = 6, PrevZoom = 2;
    public static List<Frame> Back = null, Front = null;

    static float Arg(string[] a, string k, float d) { foreach (var s in a) if (s.StartsWith(k + "=")) return float.Parse(s.Substring(k.Length + 1)); return d; }

    // 時間を進めて、決めた時刻に絵を取る
    static List<Frame> March(Fluid f, Renderer r, float[] times, int W, int H, float cfl, float dtMax, Action<Fluid, float, float> each)
    {
        var outp = new List<Frame>(); float t = 0f; int n = 0, steps = 0;
        while (n < times.Length)
        {
            float m = f.MaxSpeed();
            float dt = Math.Min(dtMax, cfl / Math.Max(m, 1e-3f));
            bool shot = false;
            if (t + dt >= times[n] - 1e-5f) { dt = Math.Max(times[n] - t, 1e-4f); shot = true; }
            if (each != null) each(f, t, dt);
            f.Step(dt, 2); t += dt; steps++;
            if (shot)
            {
                outp.Add(r.Render(f, W, H)); n++;
                if (r.Split)
                {
                    if (Back == null) { Back = new List<Frame>(); Front = new List<Frame>(); }
                    Back.Add(r.Render(f, W, H, -1)); Front.Add(r.Render(f, W, H, 1));
                }
            }
        }
        Console.WriteLine("手数 " + steps);
        return outp;
    }

    // 早い所を細かく取る時刻
    static float[] Times(int n, float len, float pow)
    {
        var o = new float[n];
        for (int i = 0; i < n; i++) o[i] = len * (float)Math.Pow((i + 1f) / n, pow);
        return o;
    }

    public static List<Frame> Run(string scene, float q, string[] a)
    {
        switch (scene)
        {
            case "ground": return Ground(q, a);
            case "air": return Air(q, a);
            case "column": return Column(q, a);
            case "surge": return Surge(q, a);
            case "dust": return Dust(q, a);
            case "puff": return Puff(q, a);
            case "flame": return Flame(q, a);
            case "blaze": return Blaze(q, a);
        }
        throw new Exception("知らない場面 " + scene);
    }

    // 地面での大きな爆発（火の玉がふくらみ、巻き上がり、煙になる）
    static List<Frame> Ground(float q, string[] a)
    {
        int nx = Program.Even(208 * q, 16), ny = Program.Even(144 * q, 16), nz = Program.Even(160 * q, 16);
        var f = new Fluid(nx, ny, nz);
        float s = q; // 1マスの細かさ
        f.Buoy = Arg(a, "buoy", 95f) * s; f.Weight = Arg(a, "weight", 4f) * s; f.Vort = Arg(a, "vort", 7f); f.BurnRate = Arg(a, "burn", 11f);
        f.Expand = Arg(a, "expand", 60f); f.HeatGain = 1.7f; f.SootGain = Arg(a, "soot", 1.3f); f.Cool = Arg(a, "cool", 1.1f); f.CoolLin = Arg(a, "coollin", .55f); f.SootFade = Arg(a, "fade", .35f); f.Drag = Arg(a, "drag", .9f); f.DragQ = Arg(a, "dragq", 0f) / s; float pu = Arg(a, "push", 1f), fu = Arg(a, "fuel", 1f);
        float cx = nx * .5f, cz = nz * .5f;
        var rn = new Random((int)Arg(a, "seed", 3));
        // 真ん中の火の玉＋まわりへ飛び出す大小の塊（速さがまちまちで、形が崩れる）
        Program.Blob(f, cx, 12f * s, cz, 21f * s, 1.3f * fu, 1.4f, .12f, 240f * s * pu, .6f, 7, 30f * s);
        int nb = (int)Arg(a, "n", 20);
        for (int i = 0; i < nb; i++)
        {
            double an = i * 2.39996 + rn.NextDouble() * .7, el = Math.Pow(rn.NextDouble(), 1.3) * 1.35;
            float rr = (12f + 13f * (float)rn.NextDouble()) * s, sz = (4.5f + 7.5f * (float)Math.Pow(rn.NextDouble(), 1.6)) * s;
            float ex = (float)(Math.Cos(an) * Math.Cos(el)), ey = (float)Math.Sin(el), ez = (float)(Math.Sin(an) * Math.Cos(el));
            float sp = (250f + 420f * (float)Math.Pow(rn.NextDouble(), 2)) * s * pu;
            Program.Jet(f, cx + ex * rr, 6f * s + ey * rr, cz + ez * rr, sz, 1.5f * fu, 1.4f, .1f, ex * sp, ey * sp * .9f, ez * sp, .7f, 20 + i);
        }
        float tb = Arg(a, "turb", 0f); if (tb > 0f) { Program.Turb(f, tb * s, Arg(a, "wave", 9f) * s, 77, false); Program.Turb(f, tb * .6f * s, Arg(a, "wave", 9f) * .45f * s, 177, false); }
        var r = new Renderer { Scale = s * 208f / 208f, BaseY = .84f };
        r.SootK = Arg(a, "sootk", .5f) / s; r.ShadowK = Arg(a, "shk", .22f) / s; r.EmitK = Arg(a, "emit", 1.0f) / s; r.Fire = Arg(a, "fire", .8f);
        return March(f, r, Times(48, Arg(a, "len", 1.7f), 1.35f), 208, 176, 5f, .02f, null);
    }

    static void Common(Fluid f, string[] a, float s, float buoy, float weight, float vort, float cool, float coollin, float soot, float fade, float expand, float drag, float dragq)
    {
        f.Buoy = Arg(a, "buoy", buoy) * s; f.Weight = Arg(a, "weight", weight) * s; f.Vort = Arg(a, "vort", vort); f.BurnRate = Arg(a, "burn", 11f);
        f.Expand = Arg(a, "expand", expand); f.HeatGain = 1.7f; f.SootGain = Arg(a, "soot", soot); f.Cool = Arg(a, "cool", cool); f.CoolLin = Arg(a, "coollin", coollin);
        f.SootFade = Arg(a, "fade", fade); f.Drag = Arg(a, "drag", drag); f.DragQ = Arg(a, "dragq", dragq) / s;
    }
    static Renderer Rend(string[] a, float s, float sootk, float shk, float emit, float fire)
    {
        var r = new Renderer { Scale = s };
        r.SootK = Arg(a, "sootk", sootk) / s; r.ShadowK = Arg(a, "shk", shk) / s; r.EmitK = Arg(a, "emit", emit) / s; r.Fire = Arg(a, "fire", fire);
        return r;
    }

    // 空中の爆発（丸く広がる。床なし）
    static List<Frame> Air(float q, string[] a)
    {
        int nx = Program.Even(192 * q, 16), ny = Program.Even(176 * q, 16), nz = Program.Even(160 * q, 16);
        var f = new Fluid(nx, ny, nz); f.Ground = false; float s = q;
        Common(f, a, s, 110f, -40f, 17f, .5f, .5f, 1.0f, .9f, 66f, .5f, .003f);
        float pu = Arg(a, "push", 1.3f), fu = Arg(a, "fuel", 1f), cx = nx * .5f, cy = ny * .44f, cz = nz * .5f;
        var rn = new Random((int)Arg(a, "seed", 21));
        Program.Blob(f, cx, cy, cz, 17f * s, 1.4f * fu, 1.4f, .12f, 260f * s * pu, .7f, 7);
        int nb = (int)Arg(a, "n", 20);
        for (int i = 0; i < nb; i++)
        {
            // 球の上に散らす
            double y = 1 - 2 * (i + .5) / nb, rr0 = Math.Sqrt(1 - y * y), an = i * 2.39996 + rn.NextDouble() * .8;
            float ex = (float)(Math.Cos(an) * rr0), ey = (float)y, ez = (float)(Math.Sin(an) * rr0); if (ey < -.72f) continue;
            float rr = (9f + 11f * (float)rn.NextDouble()) * s, sz = (4f + 7.5f * (float)Math.Pow(rn.NextDouble(), 1.6)) * s, sp = (240f + 460f * (float)Math.Pow(rn.NextDouble(), 2)) * s * pu;
            Program.Jet(f, cx + ex * rr, cy + ey * rr, cz + ez * rr, sz, 1.5f * fu, 1.4f, .1f, ex * sp, ey * sp, ez * sp, .8f, 20 + i);
        }
        float tb = Arg(a, "turb", 700f), wv = Arg(a, "wave", 11f); Program.Turb(f, tb * s, wv * s, 77, false); Program.Turb(f, tb * .6f * s, wv * .45f * s, 177, false);
        var r = Rend(a, s, .45f, .22f, 1.2f, .8f); r.BaseY = .5f + .44f * .947f * 176f / 192f;
        // 真ん中を絵の真ん中へ
        r.BaseY = .5f + (cy * (float)Math.Cos(r.Elev)) / (192f * s);
        return March(f, r, Times(48, Arg(a, "len", 1.5f), 1.35f), 192, 192, 5f, .02f, null);
    }

    // 噴火の柱（地面から上へ突き抜け続け、最後に崩れる）。奥と手前に分けた絵も出す
    static List<Frame> Column(float q, string[] a)
    {
        Cols = 12; PrevCols = 12; PrevZoom = 1;
        int nx = Program.Even(176 * q, 16), ny = Program.Even(208 * q, 16), nz = Program.Even(112 * q, 16);
        var f = new Fluid(nx, ny, nz); float s = q;
        Common(f, a, s, 60f, -20f, 16f, .5f, .5f, 1.2f, .7f, 26f, .35f, .0012f);
        float V = Arg(a, "speed", 900f) * s, on = Arg(a, "on", 1.15f), r0 = Arg(a, "r0", 13f) * s, len = Arg(a, "len", 2.0f), smoke = Arg(a, "ash", .55f); float cx = nx * .5f, cz = nz * .5f;
        Action<Fluid, float, float> each = (fl, t, dt) =>
        {
            float k = Math.Min(1f, t / .05f) * (t < on ? 1f : Math.Max(0f, 1f - (t - on) / .28f));
            if (k <= 0f) return;
            float rr = r0 * (.7f + .3f * Math.Min(1f, t / .12f)) * (.55f + .45f * k);
            int R = (int)(rr * 1.7f) + 2, hh = Math.Max(3, (int)(8f * s));
            for (int z = (int)cz - R; z <= (int)cz + R; z++) for (int y = 0; y < hh; y++) for (int x = (int)cx - R; x <= (int)cx + R; x++)
                    {
                        if (x < 2 || z < 2 || x > fl.nx - 3 || z > fl.nz - 3) continue;
                        float dx = x + .5f - cx, dz = z + .5f - cz; float d = (float)Math.Sqrt(dx * dx + dz * dz);
                        float n = Noise.Fbm(x * .16f / s + 3f, t * 9f + y * .05f, z * .16f / s, 3, 31), n2 = Noise.Fbm(x * .3f / s, t * 16f, z * .3f / s, 2, 57);
                        float e = 1f - d / (rr * (.75f + .6f * n)); if (e <= 0f) continue; e = Math.Min(1f, e * 3f);
                        int id = fl.Id(x, y, z); float core = Math.Max(0f, 1f - d / (rr * .8f));
                        fl.F[id] = Math.Max(fl.F[id], 1.3f * e * (.4f + n2)); fl.T[id] = Math.Max(fl.T[id], (1.0f + .5f * core) * e); fl.S[id] = Math.Max(fl.S[id], smoke * e * (1.2f - core));
                        float w = V * k * (.45f + .55f * core) * (.55f + .95f * n2);
                        fl.v[id] += (w - fl.v[id]) * e; fl.u[id] += (dx / (d + 1f) * V * .10f + (n - .5f) * V * .5f - fl.u[id]) * e * .6f; fl.w[id] += (dz / (d + 1f) * V * .10f + (n2 - .5f) * V * .5f - fl.w[id]) * e * .6f;
                    }
        };
        var r = Rend(a, s, .42f, .2f, 1.0f, .8f); r.BaseY = .925f; r.Split = true;
        int nf = (int)Arg(a, "frames", 60);
        return March(f, r, Times(nf, len, 1f), 176, 224, 5f, .016f, each);
    }

    // 地面を走る火砕流（右から左へ。熱い芯と黒い煙の壁）
    static List<Frame> Surge(float q, string[] a)
    {
        Cols = 5; PrevCols = 4; PrevZoom = 1;
        int nx = Program.Even(336 * q, 16), ny = Program.Even(152 * q, 16), nz = Program.Even(112 * q, 16);
        var f = new Fluid(nx, ny, nz); float s = q;
        Common(f, a, s, 60f, 26f, 17f, .55f, .55f, 1.25f, .55f, 30f, .35f, .0014f);
        float V = Arg(a, "speed", 640f) * s, on = Arg(a, "on", .55f), len = Arg(a, "len", 1.6f), top = Arg(a, "top", 46f) * s; float cz = nz * .5f, x0 = nx - 26f * s;
        Action<Fluid, float, float> each = (fl, t, dt) =>
        {
            float k = t < on ? 1f : Math.Max(0f, 1f - (t - on) / .3f); if (k <= 0f) return;
            int xa = (int)(x0 - 14f * s), xb = Math.Min(fl.nx - 3, (int)(x0 + 14f * s)), yb = Math.Min(fl.ny - 3, (int)(top * 1.4f));
            for (int z = 3; z < fl.nz - 3; z++) for (int y = 0; y < yb; y++) for (int x = xa; x < xb; x++)
                    {
                        float dz = (z + .5f - cz) / (nz * .40f), dy = (y + .5f) / top, dx = (x + .5f - x0) / (12f * s);
                        float n = Noise.Fbm(y * .11f / s, t * 7f, z * .11f / s, 3, 13), n2 = Noise.Fbm(y * .24f / s + 9f, t * 13f, z * .24f / s, 2, 77);
                        float d = (float)Math.Sqrt(dz * dz + dy * dy + dx * dx * .5f), e = 1f - d / (.6f + .75f * n); if (e <= 0f) continue; e = Math.Min(1f, e * 2.6f);
                        int id = fl.Id(x, y, z); float low = Math.Max(0f, 1f - dy * 1.5f);
                        fl.F[id] = Math.Max(fl.F[id], (.5f + 1.0f * low) * e * (.3f + n2)); fl.T[id] = Math.Max(fl.T[id], (.75f + .6f * low) * e); fl.S[id] = Math.Max(fl.S[id], .9f * e * (1.1f - .6f * low));
                        float vx = -V * k * (.5f + .5f * low) * (.5f + 1.0f * n2);
                        fl.u[id] += (vx - fl.u[id]) * e; fl.v[id] += ((n - .42f) * V * .8f - fl.v[id]) * e * .5f; fl.w[id] += ((n2 - .5f) * V * .7f - fl.w[id]) * e * .5f;
                    }
        };
        var r = Rend(a, s, .42f, .2f, 1.0f, .85f); r.BaseY = .85f;
        return March(f, r, Times(40, len, 1f), 336, 168, 5f, .016f, each);
    }

    // 着地・衝撃の土ぼこり（輪になって床を走り、巻き上がって消える）。奥と手前に分けた絵も出す
    static List<Frame> Dust(float q, string[] a)
    {
        Cols = 7; PrevCols = 6; PrevZoom = 1;
        int nx = Program.Even(256 * q, 16), ny = Program.Even(64 * q, 16), nz = Program.Even(208 * q, 16);
        var f = new Fluid(nx, ny, nz); float s = q;
        Common(f, a, s, 0f, -34f, 20f, 1f, 1f, 1f, 1.5f, 0f, .6f, .008f);
        float cx = nx * .5f, cz = nz * .5f, r0 = Arg(a, "r0", 22f) * s, pu = Arg(a, "push", 1f); int seed = (int)Arg(a, "seed", 4);
        Parallel.For(1, nz - 1, Fluid.Po, k =>
        {
            for (int j = 0; j < (int)(16 * s); j++) for (int i = 1; i < nx - 1; i++)
                {
                    float dx = i + .5f - cx, dz = k + .5f - cz, d = (float)Math.Sqrt(dx * dx + dz * dz); float ux = dx / (d + .01f), uz = dz / (d + .01f);
                    float n = Noise.Fbm(ux * 3.1f + 5f, uz * 3.1f + 5f, 1.7f, 4, seed), m = Noise.Fbm(i * .2f / s, j * .25f / s, k * .2f / s, 3, seed + 9);
                    float rr = r0 * (.75f + .6f * n), wd = 13f * s * (.5f + n), hh = (4f + 13f * n * m * 2f) * s;
                    float e = 1f - Math.Abs(d - rr) / wd; if (e <= 0f) continue; e = Math.Min(1f, e * 2f) * Math.Max(0f, Math.Min(1f, (hh - j) / (3f * s))); if (e <= 0f) continue;
                    int id = f.Id(i, j, k); f.S[id] = 1.5f * e * (.35f + m); float v = 760f * s * pu * (.35f + 1.1f * n * n * 1.6f);
                    f.u[id] = ux * v * e; f.w[id] = uz * v * e; f.v[id] = v * .16f * m * e;
                }
        });
        float tb = Arg(a, "turb", 520f); Program.Turb(f, tb * s, 12f * s, 77, true); Program.Turb(f, tb * .6f * s, 6f * s, 177, true);
        var r = Rend(a, s, .34f, .16f, 1.0f, 0f); r.BaseY = .60f; r.Split = true;
        return March(f, r, Times(35, Arg(a, "len", 1.25f), 1.3f), 256, 120, 5f, .02f, null);
    }

    // 小さな火の粉煙（岩の尾・細かい当たり用。64×64）
    static List<Frame> Puff(float q, string[] a)
    {
        int n0 = Program.Even(64 * q, 16); var f = new Fluid(n0, n0, n0); f.Ground = false; float s = q;
        Common(f, a, s, 70f, -20f, 12f, .5f, .9f, 1.5f, 1.4f, 40f, .8f, .01f);
        float c = n0 * .5f; Program.Blob(f, c, c * .92f, c, Arg(a, "r0", 9.5f) * s, 1.3f, 1.4f, .3f, 90f * s, .9f, (int)Arg(a, "seed", 3)); Program.Turb(f, Arg(a, "turb", 300f) * s, Arg(a, "wave", 11f) * s, 77, false);
        var r = Rend(a, s, .60f, .3f, 1.5f, .9f); r.BaseY = .5f + (c * .92f * (float)Math.Cos(r.Elev)) / (64f * s);
        return March(f, r, Times(32, Arg(a, "len", 1.0f), 1.2f), 64, 64, 5f, .02f, null);
    }

    // 体を包む炎: 床の楕円の縁から炎が立ち上り続ける（くり返せる 40 コマ。208×208。奥と手前に分けた絵も出す）
    static List<Frame> Blaze(float q, string[] a)
    {
        Cols = 8; PrevCols = 8; PrevZoom = 1;
        int nx = Program.Even(208 * q, 16), ny = Program.Even(200 * q, 16), nz = Program.Even(112 * q, 16);
        var f = new Fluid(nx, ny, nz); float s = q;
        Common(f, a, s, 230f, -10f, 18f, 1.0f, 1.3f, 1.2f, 1.0f, 26f, .5f, .0016f);
        float V = Arg(a, "speed", 300f) * s, rx = Arg(a, "rx", 62f) * s, rz = Arg(a, "rz", 27f) * s, lean = Arg(a, "lean", .20f), rate = Arg(a, "rate", 1f), wid = Arg(a, "wid", .36f), lobk = Arg(a, "lob", 1.9f), lob0 = Arg(a, "lob0", .30f), ash = Arg(a, "ash", .5f), fk = Arg(a, "fuelk", 1.25f), edge = Arg(a, "edge", .25f); float cx = nx * .5f, cz = nz * .5f;
        Action<Fluid, float, float> each = (fl, t, dt) =>
        {
            int hh = Math.Max(4, (int)(11f * s));
            for (int z = 3; z < fl.nz - 3; z++) for (int y = 0; y < hh; y++) for (int x = 3; x < fl.nx - 3; x++)
                    {
                        float dx = (x + .5f - cx) / rx, dz = (z + .5f - cz) / rz; float d = (float)Math.Sqrt(dx * dx + dz * dz); if (d > 1.5f) continue;
                        float ang = (float)Math.Atan2(dz, dx), ca = (float)Math.Cos(ang), sa = (float)Math.Sin(ang);
                        float lob = Noise.Fbm(ca * 2.3f + 5f, t * 3.4f * rate, sa * 2.3f + 2f, 3, 91);
                        float n = Noise.Fbm(x * .10f / s, t * 6f * rate, z * .10f / s, 3, 31), n2 = Noise.Fbm(x * .22f / s + 9f, t * 11f * rate, z * .22f / s, 2, 57);
                        float e = (1f - Math.Abs(d - .80f) / wid) * (lob * lobk - lob0) + (n - .5f) * .8f; e -= edge * dx * dx; if (e <= 0f) continue; e = Math.Min(1f, e * 2.4f) * (1f - .5f * y / hh);
                        int id = fl.Id(x, y, z);
                        fl.F[id] = Math.Max(fl.F[id], fk * e * (.25f + n2)); fl.T[id] = Math.Max(fl.T[id], 1.15f * e); fl.S[id] = Math.Max(fl.S[id], ash * e);
                        float w = V * (.35f + .9f * n2) * (.45f + lob);
                        fl.v[id] += (w - fl.v[id]) * e * .7f; fl.u[id] += (-ca * V * lean + (n - .5f) * V * .6f - fl.u[id]) * e * .5f; fl.w[id] += (-sa * V * lean * .6f + (n2 - .5f) * V * .5f - fl.w[id]) * e * .5f;
                    }
        };
        var r = Rend(a, s, .50f, .24f, 1.2f, .85f); r.BaseY = .90f; r.Split = true;
        int nLoop = 40, nBlend = 14; var ts = new float[nLoop + nBlend]; for (int i = 0; i < ts.Length; i++) ts[i] = Arg(a, "warm", .9f) + i * .030f;
        var fr = March(f, r, ts, 208, 208, 5f, .014f, each);
        Action<List<Frame>> blend = L =>
        {
            for (int i = 0; i < nBlend; i++)
            {
                float k = (i + 1f) / (nBlend + 1f); Frame A = L[i], B = L[i + nLoop];
                for (int j = 0; j < A.heat.Length; j++) { A.heat[j] = A.heat[j] * k + B.heat[j] * (1 - k); A.lit[j] = A.lit[j] * k + B.lit[j] * (1 - k); A.alpha[j] = A.alpha[j] * k + B.alpha[j] * (1 - k); }
            }
        };
        blend(fr); blend(Back); blend(Front); Back = Back.GetRange(0, nLoop); Front = Front.GetRange(0, nLoop);
        return fr.GetRange(0, nLoop);
    }
    // 体を包む炎ここまで
    // 飛ぶ物・落ちる物が引く炎（物から見て、風が下から上へ吹き抜ける。くり返しできる 36 コマ。96×224、元は下）
    static List<Frame> Flame(float q, string[] a)
    {
        Cols = 12; PrevCols = 12; PrevZoom = 1;
        int nx = Program.Even(128 * q, 16), ny = Program.Even(224 * q, 16), nz = Program.Even(96 * q, 16);
        var f = new Fluid(nx, ny, nz); f.Ground = false; float s = q;
        Common(f, a, s, 60f, -10f, 16f, 1.2f, 2.2f, 1.2f, 1.2f, 30f, .4f, .0012f);
        float W = Arg(a, "wind", 520f) * s, r0 = Arg(a, "r0", 14f) * s, side = Arg(a, "side", 1.6f), pul = Arg(a, "pulse", .8f); f.Stream = W; float cx = nx * .5f, cy = 24f * s, cz = nz * .5f;
        Action<Fluid, float, float> each = (fl, t, dt) =>
        {
            int R = (int)(r0 * 1.8f) + 2;
            for (int z = (int)cz - R; z <= (int)cz + R; z++) for (int y = (int)cy - R; y <= (int)cy + R; y++) for (int x = (int)cx - R; x <= (int)cx + R; x++)
                    {
                        if (x < 2 || y < 2 || z < 2 || x > fl.nx - 3 || y > fl.ny - 3 || z > fl.nz - 3) continue;
                        float dx = x + .5f - cx, dy = y + .5f - cy, dz = z + .5f - cz; float d = (float)Math.Sqrt(dx * dx + dy * dy + dz * dz);
                        float n = Noise.Fbm(x * .15f / s, y * .15f / s - t * 11f, z * .15f / s + t * 3f, 3, 31), n2 = Noise.Fbm(x * .3f / s + 9f, y * .3f / s - t * 19f, z * .3f / s, 2, 57);
                        float ang = (float)Math.Atan2(dz, dx), lob = Noise.Fbm((float)Math.Cos(ang) * 1.6f + 5f, t * 13f, (float)Math.Sin(ang) * 1.6f, 2, 91);
                        float e = 1f - d / (r0 * (.65f + .8f * n) * (1f - pul * .5f + pul * 1.1f * lob)); if (e <= 0f) continue; e = Math.Min(1f, e * 3f);
                        int id = fl.Id(x, y, z);
                        fl.F[id] = Math.Max(fl.F[id], 1.25f * e * (.35f + n2)); fl.T[id] = Math.Max(fl.T[id], 1.35f * e); fl.S[id] = Math.Max(fl.S[id], .5f * e);
                        fl.v[id] += (-W * (.9f - .7f * n2) - fl.v[id]) * e * .8f; fl.u[id] += (dx / (d + 1f) * W * .35f * (lob * 2f) + (n - .5f) * W * side - fl.u[id]) * e * .6f; fl.w[id] += (dz / (d + 1f) * W * .35f * (lob * 2f) + (n2 - .5f) * W * side - fl.w[id]) * e * .6f;
                    }
        };
        var r = Rend(a, s, .55f, .3f, 1.5f, .9f); r.Elev = 0f; r.BaseY = 1f - 0.0f;
        int nLoop = 36, nBlend = 12; var ts = new float[nLoop + nBlend]; for (int i = 0; i < ts.Length; i++) ts[i] = .55f + i * .025f;
        var fr = March(f, r, ts, 128, 224, 5f, .012f, each);
        // 終わりと始まりをなじませて、くり返せるようにする
        for (int i = 0; i < nBlend; i++)
        {
            float k = (i + 1f) / (nBlend + 1f); Frame A = fr[i], B = fr[i + nLoop];
            for (int j = 0; j < A.heat.Length; j++) { A.heat[j] = A.heat[j] * k + B.heat[j] * (1 - k); A.lit[j] = A.lit[j] * k + B.lit[j] * (1 - k); A.alpha[j] = A.alpha[j] * k + B.alpha[j] * (1 - k); }
        }
        return fr.GetRange(0, nLoop);
    }
}

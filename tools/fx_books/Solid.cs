// 岩（回る溶岩の岩）と、割れて跳ね上がる床の板。立体を計算して、光・熱・元の床の位置を絵にする
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Threading.Tasks;

public struct V3
{
    public float x, y, z;
    public V3(float a, float b, float c) { x = a; y = b; z = c; }
    public static V3 operator +(V3 a, V3 b) { return new V3(a.x + b.x, a.y + b.y, a.z + b.z); }
    public static V3 operator -(V3 a, V3 b) { return new V3(a.x - b.x, a.y - b.y, a.z - b.z); }
    public static V3 operator *(V3 a, float k) { return new V3(a.x * k, a.y * k, a.z * k); }
    public static float Dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
    public static V3 Cross(V3 a, V3 b) { return new V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }
    public float Len { get { return (float)Math.Sqrt(x * x + y * y + z * z); } }
    public V3 Unit { get { float l = Len + 1e-6f; return new V3(x / l, y / l, z / l); } }
    public V3 Rot(V3 ax, float an) { float c = (float)Math.Cos(an), s = (float)Math.Sin(an); return this * c + Cross(ax, this) * s + ax * (Dot(ax, this) * (1 - c)); }
}

public static class Solid
{
    static float Arg(string[] a, string k, float d) { foreach (var s in a) if (s.StartsWith(k + "=")) return float.Parse(s.Substring(k.Length + 1)); return d; }
    static byte B(float v) { v = v < 0f ? 0f : v > 1f ? 1f : v; return (byte)(v * 255f + .5f); }

    // 巨大隕石: 1つ 176×176、32の向き（ゆっくり1.3ラジアンだけ回る）。R=割れ目と先頭の熱 G=光の当たり B=形（.5以上）と先頭向きの面
    public static void Giant(string path, string[] a)
    {
        const int C = 176, ROT = 32, COLS = 8; int rows = ROT / COLS; float span = 1.3f;
        var rn = new Random(7); int np = 11; var pn = new V3[np]; var pd = new float[np];
        for (int i = 0; i < np; i++) { double y = 1 - 2 * (i + .5) / np, r = Math.Sqrt(1 - y * y), an = i * 2.39996; pn[i] = (new V3((float)(Math.Cos(an) * r), (float)y, (float)(Math.Sin(an) * r)) + new V3((float)rn.NextDouble() - .5f, (float)rn.NextDouble() - .5f, (float)rn.NextDouble() - .5f) * .7f).Unit; pd[i] = .74f + .24f * (float)rn.NextDouble(); }
        int nc = 9; var cc = new V3[nc]; var cr = new float[nc];
        for (int i = 0; i < nc; i++) { double y = 1 - 2 * (i + .5) / nc, r = Math.Sqrt(1 - y * y), an = i * 2.39996 + 1.1; cc[i] = new V3((float)(Math.Cos(an) * r), (float)y, (float)(Math.Sin(an) * r)) * .98f; cr[i] = .16f + .20f * (float)rn.NextDouble(); }
        V3 axis = new V3(.25f, .9f, .35f).Unit; V3 lead = new V3(-.62f, -.72f, .30f).Unit; V3 sun = new V3(-.35f, .74f, .56f).Unit;
        Func<V3, float> sdf = p =>
        {
            V3 q = new V3(p.x / 1.04f, p.y / .94f, p.z / 1.0f); float d = -9f, len = (float)Math.Sqrt(V3.Dot(q, q));
            for (int i = 0; i < np; i++) d = Math.Max(d, V3.Dot(q, pn[i]) - pd[i]);
            d = d * .62f + (len - .90f) * .38f;
            for (int i = 0; i < nc; i++) { V3 e = q - cc[i]; float cd = cr[i] - (float)Math.Sqrt(V3.Dot(e, e)); float h = Math.Max(0f, Math.Min(1f, .5f + .5f * (d - cd * -1f) / .06f)); d = Math.Max(d, cd); }
            float n1 = Noise.Fbm(q.x * 2.1f + 9f, q.y * 2.1f + 9f, q.z * 2.1f + 9f, 3, 60) - .5f;
            float n2 = Math.Abs(Noise.Fbm(q.x * 4.6f + 3f, q.y * 4.6f + 5f, q.z * 4.6f + 7f, 3, 61) - .5f);
            float n3 = Noise.Fbm(q.x * 11f + 1f, q.y * 11f, q.z * 11f, 2, 62) - .5f;
            return d + n1 * .30f + (.12f - n2) * .30f + n3 * .05f;
        };
        var R = new float[C * C * ROT]; var G = new float[C * C * ROT]; var Bm = new float[C * C * ROT];
        System.Threading.Tasks.Parallel.For(0, ROT, new System.Threading.Tasks.ParallelOptions { MaxDegreeOfParallelism = 10 }, n =>
        {
            float an = n * span / ROT;
            for (int py = 0; py < C; py++) for (int px = 0; px < C; px++)
                {
                    float X = (px + .5f - C * .5f) / (C * .385f), Y = (C * .5f - py - .5f) / (C * .385f); if (X * X + Y * Y > 1.62f) continue;
                    float z = 1.35f; bool hit = false; V3 lp = new V3();
                    for (int s = 0; s < 90 && z > -.9f; s++) { lp = new V3(X, Y, z).Rot(axis, an); float d = sdf(lp); if (d < .006f) { hit = true; break; } z -= Math.Max(.006f, d * .55f); }
                    if (!hit) continue;
                    const float e = .018f; V3 g = new V3(sdf(lp + new V3(e, 0, 0)) - sdf(lp - new V3(e, 0, 0)), sdf(lp + new V3(0, e, 0)) - sdf(lp - new V3(0, e, 0)), sdf(lp + new V3(0, 0, e)) - sdf(lp - new V3(0, 0, e))).Unit.Rot(axis, -an);
                    float occ = Math.Max(0f, Math.Min(1f, sdf(lp + new V3(g.x, g.y, g.z).Rot(axis, an) * .12f) / .12f));
                    float li = (.10f + .86f * Math.Max(0f, V3.Dot(g, sun)) + .16f * Math.Max(0f, g.z)) * (.45f + .55f * occ);
                    float fr = V3.Dot(g, lead) * .5f + .5f; V3 w = new V3(X, Y, z).Unit; float fp = V3.Dot(w, lead) * .5f + .5f; float front = Math.Max(0f, Math.Min(1f, fr * .45f + fp * .65f));
                    float c1 = Math.Abs(Noise.Fbm(lp.x * 1.7f + 20f, lp.y * 1.7f + 20f, lp.z * 1.7f + 20f, 3, 71) - .5f), c2 = Math.Abs(Noise.Fbm(lp.x * 3.6f + 40f, lp.y * 3.6f + 20f, lp.z * 3.6f + 20f, 2, 72) - .5f);
                    float f2 = Math.Max(0f, (front - .28f) / .72f);
                    float he = Math.Max(0f, 1f - c1 / (.012f + .050f * f2)) * (.55f + .6f * f2) + Math.Max(0f, 1f - c2 / (.006f + .046f * f2)) * f2 * .9f;
                    he += Math.Max(0f, (front - .70f) / .30f) * (.55f + .8f * Noise.Fbm(lp.x * 5f, lp.y * 5f, lp.z * 5f, 2, 73));
                    int o = (n * C + py) * C + px; R[o] = he; G[o] = li; Bm[o] = .55f + .45f * front;
                }
        });
        using (var bmp = new Bitmap(C * COLS, C * rows, PixelFormat.Format24bppRgb)) using (var pv = new Bitmap(C * 4 * 2, C * 2 * 2, PixelFormat.Format24bppRgb))
        {
            for (int n = 0; n < ROT; n++) for (int y = 0; y < C; y++) for (int x = 0; x < C; x++) { int o = (n * C + y) * C + x; bmp.SetPixel(n % COLS * C + x, n / COLS * C + y, Color.FromArgb(B(R[o]), B(G[o]), B(Bm[o]))); }
            for (int k = 0; k < 8; k++) for (int y = 0; y < C; y++) for (int x = 0; x < C; x++) { int o = (k * 4 * C + y) * C + x; int g8 = B(.05f + G[o] * .5f); float h = R[o]; var col = Bm[o] < .5f ? Color.FromArgb(44, 49, 72) : h > .16f ? Color.FromArgb(B(.45f + h * .8f), B(.10f + h * .75f), B(h * .55f - .12f)) : Color.FromArgb(g8, (int)(g8 * .80f), (int)(g8 * .78f)); for (int v = 0; v < 2; v++) for (int u = 0; u < 2; u++) pv.SetPixel((k % 4 * C + x) * 2 + u, (k / 4 * C + y) * 2 + v, col); }
            bmp.Save(path + ".png", ImageFormat.Png); pv.Save(path + "_見本.png", ImageFormat.Png);
        }
    }
    // 巨大隕石ここまで
    // 岩: 6種類 × 24の向き、1つ 40×40。R=熱（割れ目の光） G=光の当たり B=形
    public static void Rocks(string path, string[] a)
    {
        const int C = 40, ROT = 24, KIND = 6;
        using (var bmp = new Bitmap(C * ROT, C * KIND, PixelFormat.Format24bppRgb)) using (var pv = new Bitmap(C * 12 * 2, C * KIND * 2, PixelFormat.Format24bppRgb))
        {
            for (int k = 0; k < KIND; k++)
            {
                var rn = new Random(40 + k); int np = 13 + rn.Next(5); var pn = new V3[np]; var pd = new float[np];
                for (int i = 0; i < np; i++)
                {
                    double y = 1 - 2 * (i + .5) / np, r = Math.Sqrt(1 - y * y), an = i * 2.39996 + rn.NextDouble();
                    pn[i] = new V3((float)(Math.Cos(an) * r), (float)y, (float)(Math.Sin(an) * r)) + new V3((float)rn.NextDouble() - .5f, (float)rn.NextDouble() - .5f, (float)rn.NextDouble() - .5f) * .5f; pn[i] = pn[i].Unit; pd[i] = .62f + .3f * (float)rn.NextDouble();
                }
                V3 st = new V3(1f + .25f * (float)rn.NextDouble(), .72f + .3f * (float)rn.NextDouble(), .85f + .3f * (float)rn.NextDouble());
                V3 axis = new V3((float)rn.NextDouble() - .5f, 1.2f * ((float)rn.NextDouble() - .5f), 1f).Unit;
                Func<V3, float> sdf = p =>
                {
                    V3 q = new V3(p.x / st.x, p.y / st.y, p.z / st.z); float d = -9f;
                    for (int i = 0; i < np; i++) d = Math.Max(d, V3.Dot(q, pn[i]) - pd[i]);
                    return d + (Noise.Fbm(q.x * 3.2f + 9f, q.y * 3.2f + 9f, q.z * 3.2f + 9f, 3, 60) - .5f) * .16f;
                };
                for (int n = 0; n < ROT; n++)
                {
                    float an = n * (float)Math.PI * 2 / ROT; int kk = k, nn = n;
                    for (int py = 0; py < C; py++) for (int px = 0; px < C; px++)
                        {
                            float X = (px + .5f - C * .5f) / (C * .40f), Y = (C * .5f - py - .5f) / (C * .40f); float z = 1.6f; bool hit = false; V3 lp = new V3();
                            for (int s = 0; s < 60 && z > -1.6f; s++) { lp = new V3(X, Y, z).Rot(axis, an); float d = sdf(lp); if (d < .012f) { hit = true; break; } z -= Math.Max(.012f, d * .6f); }
                            float he = 0f, li = 0f, al = 0f;
                            if (hit)
                            {
                                const float e = .03f; V3 g = new V3(sdf(lp + new V3(e, 0, 0)) - sdf(lp - new V3(e, 0, 0)), sdf(lp + new V3(0, e, 0)) - sdf(lp - new V3(0, e, 0)), sdf(lp + new V3(0, 0, e)) - sdf(lp - new V3(0, 0, e))).Unit.Rot(axis, -an);
                                li = .20f + .80f * Math.Max(0f, V3.Dot(g, new V3(-.45f, .72f, .52f).Unit)) + .12f * Math.Max(0f, g.z);
                                // 割れ目: 細い溝だけが赤く光る
                                float c = Math.Abs(Noise.Fbm(lp.x * 1.9f + 20f, lp.y * 1.9f + 20f, lp.z * 1.9f + 20f, 2, 71 + kk) - .5f); float c2 = Noise.Fbm(lp.x * 1.3f + 3f, lp.y * 1.3f, lp.z * 1.3f, 2, 91);
                                he = Math.Max(0f, 1f - c / .040f) * Math.Min(1f, Math.Max(0f, (c2 - .38f) * 5f)); al = 1f;
                            }
                            bmp.SetPixel(nn * C + px, kk * C + py, Color.FromArgb(B(he), B(li), B(al)));
                            if (nn % 2 == 0) for (int v = 0; v < 2; v++) for (int u = 0; u < 2; u++) { int g8 = B(.08f + li * .55f); var col = al < .5f ? Color.FromArgb(44, 49, 72) : he > .35f ? Color.FromArgb(255, B(.35f + he * .5f), 40) : Color.FromArgb(g8, (int)(g8 * .82f), (int)(g8 * .76f)); pv.SetPixel((nn / 2 * C + px) * 2 + u, (kk * C + py) * 2 + v, col); }
                        }
                }
            }
            bmp.Save(path + ".png", ImageFormat.Png); pv.Save(path + "_見本.png", ImageFormat.Png);
        }
    }

    class Slab { public V3[] top; public V3 c; public float thick, delay, vy, spin, rest, restY; public V3 axis; }

    // 割れて跳ね上がる床。1枚目 R,G=元の床からのずれ B=光 A=種類(1=板の上 .6=板の横 .3=穴の底)、2枚目 = 熱
    public static void Slabs(string path, string[] a)
    {
        int W = (int)Arg(a, "W", 288), H = (int)Arg(a, "H", 144), nf = (int)Arg(a, "frames", 30), cols = 6, seed = (int)Arg(a, "seed", 5), cnt = (int)Arg(a, "n", 30);
        float R = Arg(a, "r", 112f), len = Arg(a, "len", 1.0f), baseY = Arg(a, "base", .60f), kick = Arg(a, "kick", 1f), dir = Arg(a, "dir", 1f), tilt = Arg(a, "tilt", 1f);
        var rn = new Random(seed); const float SQ = .32f; float ce = (float)Math.Sqrt(1 - SQ * SQ);
        Func<double, float> edge = an => R * (.62f + .55f * Noise.Fbm((float)Math.Cos(an) * 1.9f + 7f, (float)Math.Sin(an) * 1.9f + 7f, .5f, 3, seed));
        // 点を置く（中ほど細かく、外は大きい）
        var pts = new List<float[]>();
        for (int i = 0; i < cnt; i++) { double an = i * 2.39996 + rn.NextDouble() * .9; float rr = R * (float)Math.Pow((i + .6) / cnt, .72); pts.Add(new[] { (float)Math.Cos(an) * rr, (float)Math.Sin(an) * rr }); }
        var slabs = new List<Slab>();
        for (int i = 0; i < cnt; i++)
        {
            var poly = new List<float[]>(); for (int k = 0; k < 28; k++) { double an = k * Math.PI * 2 / 28; float e = edge(an); poly.Add(new[] { (float)Math.Cos(an) * e, (float)Math.Sin(an) * e }); }
            for (int j = 0; j < cnt && poly.Count > 2; j++)
            {
                if (j == i) continue; float mx = (pts[i][0] + pts[j][0]) * .5f, my = (pts[i][1] + pts[j][1]) * .5f, nx = pts[j][0] - pts[i][0], ny = pts[j][1] - pts[i][1];
                var o = new List<float[]>();
                for (int k = 0; k < poly.Count; k++)
                {
                    var p = poly[k]; var q = poly[(k + 1) % poly.Count]; float dp = (p[0] - mx) * nx + (p[1] - my) * ny, dq = (q[0] - mx) * nx + (q[1] - my) * ny;
                    if (dp <= 0) o.Add(p); if ((dp < 0) != (dq < 0)) { float t = dp / (dp - dq); o.Add(new[] { p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t }); }
                }
                poly = o;
            }
            if (poly.Count < 3) continue;
            float cx = 0, cy = 0; foreach (var p in poly) { cx += p[0]; cy += p[1]; } cx /= poly.Count; cy /= poly.Count;
            var s = new Slab(); float d = (float)Math.Sqrt(cx * cx + cy * cy), far = Math.Min(1f, d / R);
            s.c = new V3(cx, 0, cy); s.top = new V3[poly.Count]; for (int k = 0; k < poly.Count; k++) s.top[k] = new V3(poly[k][0] - cx, 0, poly[k][1] - cy);
            s.thick = 7f + 6f * (float)rn.NextDouble(); s.delay = d / 1500f; s.vy = kick * (190f * (1.05f - far) + 30f) * (.55f + .8f * (float)rn.NextDouble());
            V3 rad = new V3(cx, 0, cy).Unit; s.axis = (new V3(rad.z, 0, -rad.x) + new V3((float)rn.NextDouble() - .5f, 0, (float)rn.NextDouble() - .5f) * .7f).Unit;
            s.spin = dir * (1.5f - far) * (2.2f + 2.5f * (float)rn.NextDouble()); s.rest = dir * tilt * (1.15f - far) * (.22f + .34f * (float)rn.NextDouble()); s.restY = -2f - 7f * (1f - far) * (float)rn.NextDouble();
            slabs.Add(s);
        }
        using (var A = new Bitmap(W * cols, H * ((nf + cols - 1) / cols), PixelFormat.Format32bppArgb)) using (var Bm = new Bitmap(W * cols, H * ((nf + cols - 1) / cols), PixelFormat.Format24bppRgb)) using (var pv = new Bitmap(W * cols, H * ((nf + cols - 1) / cols), PixelFormat.Format24bppRgb))
        {
            for (int n = 0; n < nf; n++)
            {
                float t = len * (float)Math.Pow((n + 1f) / nf, 1.25); int m = slabs.Count; var wp = new V3[m][]; var nn = new V3[m];
                for (int i = 0; i < m; i++)
                {
                    var s = slabs[i]; float e = Math.Max(0f, t - s.delay); float g = 780f, y = s.vy * e - .5f * g * e * e; float te = 2f * s.vy / g; float an;
                    if (e < te) an = s.rest * Math.Min(1f, e / te) + s.spin * (float)Math.Sin(Math.PI * Math.Min(1f, e / te)) * .16f;
                    else { float b = e - te; y = Math.Max(0f, (float)Math.Sin(b * 16f)) * 5f * (float)Math.Exp(-b * 9f) * Math.Min(1f, s.vy / 120f) + s.restY * Math.Min(1f, b * 9f); an = s.rest + (float)Math.Sin(b * 24f) * .05f * (float)Math.Exp(-b * 10f); }
                    float outw = Math.Min(1f, e / te) * 5f * (1f - s.c.Len / R); V3 rad = s.c.Unit; V3 c = s.c + rad * outw + new V3(0, y, 0);
                    wp[i] = new V3[s.top.Length]; float shr = 1f - .035f * Math.Min(1f, e * 30f); for (int k = 0; k < s.top.Length; k++) wp[i][k] = c + s.top[k].Rot(s.axis, an) * shr; nn[i] = new V3(0, 1, 0).Rot(s.axis, an);
                }
                int ox = (n % cols) * W, oy = (n / cols) * H; var ca = new Color[W * H]; var cb = new Color[W * H]; var cv = new Color[W * H]; float glow = Math.Min(1f, t / .05f);
                V3 view = new V3(0, SQ, ce);
                Parallel.For(0, H, Fluid.Po, py =>
                {
                    for (int px = 0; px < W; px++)
                    {
                        float X = px + .5f - W * .5f, Y = H * baseY - (py + .5f); // 目の面の上の点
                        V3 o = new V3(X, Y * ce, -Y * SQ) + view * 260f; V3 dv = view * -1f; float best = 1e9f; int bi = -1, kind = 0; V3 bn = new V3(); V3 bp = new V3();
                        for (int i = 0; i < m; i++)
                        {
                            var s = slabs[i]; V3 N = nn[i]; V3[] w = wp[i]; float dn = V3.Dot(dv, N);
                            if (Math.Abs(dn) > 1e-4f) { float q = V3.Dot(w[0] - o, N) / dn; if (q > 0 && q < best) { V3 h = o + dv * q; if (In(w, h, N)) { best = q; bi = i; kind = 1; bn = N; bp = h; } } }
                            V3 dwn = N * -s.thick;
                            for (int k = 0; k < w.Length; k++)
                            {
                                V3 p0 = w[k], p1 = w[(k + 1) % w.Length]; V3 ed = p1 - p0; V3 sn = V3.Cross(ed, N).Unit; V3 mid = (p0 + p1) * .5f; V3 cc = new V3(); foreach (var v in w) cc = cc + v; cc = cc * (1f / w.Length); if (V3.Dot(sn, mid - cc) < 0) sn = sn * -1f;
                                float d2 = V3.Dot(dv, sn); if (d2 >= -1e-4f) continue; float q = V3.Dot(p0 - o, sn) / d2; if (q <= 0 || q >= best) continue;
                                V3 h = o + dv * q; float u = V3.Dot(h - p0, ed) / V3.Dot(ed, ed), vv = V3.Dot(h - p0, dwn) / V3.Dot(dwn, dwn); if (u < 0 || u > 1 || vv < 0 || vv > 1) continue;
                                best = q; bi = i; kind = 2; bn = sn; bp = h; 
                            }
                        }
                        // 床との交わり（穴の外は何もしない）
                        float fq = (0f - o.y) / dv.y; V3 fp = o + dv * fq; float fr = (float)Math.Sqrt(fp.x * fp.x + fp.z * fp.z), ed2 = edge(Math.Atan2(fp.z, fp.x)); bool hole = fr < ed2 * .985f;
                        if (bi >= 0 && kind != 0 && bp.y < 0f) { if (!hole) bi = -1; }
                        int id = px + W * py; Color A1 = Color.FromArgb(0, 128, 128, 128), B1 = Color.Black, V1 = Color.FromArgb(44, 49, 72);
                        if (bi >= 0)
                        {
                            var s = slabs[bi]; float lt = V3.Dot(bn, new V3(-.40f, .80f, .45f).Unit), heat = 0f;
                            if (kind == 1)
                            {
                                V3 lp = (bp - (wp[bi][0] - s.top[0].Rot(s.axis, Ang(s, nn[bi])))).Rot(s.axis, -Ang(s, nn[bi])); float srcX = s.c.x + lp.x, srcY = -(s.c.z + lp.z) * SQ; // 元の床の位置（絵の画素）
                                float dx = srcX - X, dy = (-srcY) - (-(Y)); dy = -(srcY - Y); float shade = .5f + (lt - .80f) * .9f;
                                float un = V3.Dot(bn, new V3(0, 1, 0)); shade += 0f * un;
                                A1 = Color.FromArgb(255, B((dx + 64f) / 128f), B((dy + 64f) / 128f), B(shade)); V1 = Color.FromArgb(B(.45f * shade * 2f), B(.42f * shade * 2f), B(.45f * shade * 2f));
                            }
                            else
                            {
                                float dep = Math.Max(0f, Math.Min(1f, V3.Dot(wp[bi][0] - bp, nn[bi]) / s.thick)); float cen = Math.Max(0f, 1f - s.c.Len / (R * .95f)); heat = (float)Math.Pow(dep, 1.4) * (.35f + .75f * cen) * glow;
                                float ro = Noise.Fbm(bp.x * .25f + 40f, bp.y * .3f, bp.z * .25f + 40f, 3, 8); float shade = .12f + .5f * Math.Max(0f, lt) + .28f * (ro - .5f);
                                A1 = Color.FromArgb(153, 128, 128, B(shade)); V1 = heat > .3f ? Color.FromArgb(255, B(heat * .7f), 20) : Color.FromArgb(B(shade * .7f), B(shade * .55f), B(shade * .5f));
                            }
                            B1 = Color.FromArgb(B(heat), B(heat), B(heat));
                        }
                        else if (hole)
                        {
                            // 穴の底（熱い溶岩が少し見える）
                            float cen = Math.Max(0f, 1f - fr / ed2); float ro = Noise.Fbm(fp.x * .09f + 11f, fp.z * .09f + 11f, t * .7f, 3, 23); float heat = Math.Min(1f, (float)Math.Pow(cen, .75) * 1.5f * (.45f + 1.0f * ro)) * glow;
                            A1 = Color.FromArgb(77, 128, 128, B(.1f + .2f * ro)); B1 = Color.FromArgb(B(heat), B(heat), B(heat)); V1 = Color.FromArgb(B(heat * 1.2f), B(heat * .55f), B(heat * .1f));
                        }
                        ca[id] = A1; cb[id] = B1; cv[id] = V1;
                    }
                });
                for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { A.SetPixel(ox + x, oy + y, ca[x + W * y]); Bm.SetPixel(ox + x, oy + y, cb[x + W * y]); pv.SetPixel(ox + x, oy + y, cv[x + W * y]); }
            }
            A.Save(path + ".png", ImageFormat.Png); Bm.Save(path + "_heat.png", ImageFormat.Png); pv.Save(path + "_見本.png", ImageFormat.Png);
        }
    }
    static float Ang(Slab s, V3 n) { V3 u = new V3(0, 1, 0); float c = V3.Dot(u, n), k = V3.Dot(V3.Cross(u, n), s.axis); return (float)Math.Atan2(k, c); }
    static bool In(V3[] w, V3 h, V3 N)
    {
        float sg = 0f; for (int k = 0; k < w.Length; k++) { V3 a = w[k], b = w[(k + 1) % w.Length]; float c = V3.Dot(V3.Cross(b - a, h - a), N); if (Math.Abs(c) < 1e-6f) continue; if (sg == 0f) sg = c; else if (sg * c < 0f) return false; }
        return true;
    }
}

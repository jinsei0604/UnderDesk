// 溶岩のしぶき（粒を飛ばして、くっつけて、液体の形にする）。熱・光・濃さの3枚で出す
using System;
using System.Collections.Generic;
using System.Threading.Tasks;

public static unsafe class Splash
{
    struct P { public float x, y, z, vx, vy, vz, r, h, born; }
    static float Arg(string[] a, string k, float d) { foreach (var s in a) if (s.StartsWith(k + "=")) return float.Parse(s.Substring(k.Length + 1)); return d; }

    // 使い方: splash 1 out/x key=value（W,H=絵の大きさ。1画素=1マス）
    public static List<Frame> Run(string[] a, out List<Frame> back, out List<Frame> front)
    {
        int W = (int)Arg(a, "W", 224), H = (int)Arg(a, "H", 192), D = (int)Arg(a, "D", 144), nf = (int)Arg(a, "frames", 40), N = (int)Arg(a, "n", 9000), seed = (int)Arg(a, "seed", 3);
        float len = Arg(a, "len", 1.25f), grav = Arg(a, "grav", 520f), sp = Arg(a, "speed", 330f), r0 = Arg(a, "r0", 10f), upK = Arg(a, "up", 1f), outK = Arg(a, "side", 1f), drag = Arg(a, "drag", .9f), emitT = Arg(a, "emit", .10f), baseY = Arg(a, "base", .86f), kern = Arg(a, "kern", 3.0f), iso = Arg(a, "iso", .5f), finger = Arg(a, "finger", 1f), centre = Arg(a, "jet", .28f), hotT = Arg(a, "cool", 1.0f);
        var rn = new Random(seed);
        var ps = new P[N];
        // どろっとした塊: 1つの塊は、先が太く、後ろに糸を引く（出る時刻をずらした粒の列）
        int globs = (int)Arg(a, "globs", 64); float tailK = Arg(a, "tail", 1f), big = Arg(a, "big", 1f); int at = 0; int gushN = (int)(N * centre);
        for (int i = 0; i < gushN; i++)
        {
            // 真ん中から噴き上がる分（うねる太い束）
            P p = new P(); float u = (float)rn.NextDouble(); double an = rn.NextDouble() * Math.PI * 2; float rr = r0 * .7f * (float)Math.Sqrt(rn.NextDouble()); p.x = (float)Math.Cos(an) * rr; p.z = (float)Math.Sin(an) * rr;
            float tb = u * emitT * 2.6f; float k = Noise.Fbm(p.x * .16f + 4f, tb * 26f, p.z * .16f + 4f, 3, seed + 5), k2 = Noise.Fbm(tb * 22f + 3f, p.x * .1f, 1f, 2, seed + 6), k3 = Noise.Fbm(tb * 22f + 9f, 5f, p.z * .1f, 2, seed + 7);
            p.vy = sp * 1.12f * upK * (1f - .55f * u) * (.62f + .75f * k); p.vx = (k2 - .5f) * sp * .62f + p.x * 2.4f; p.vz = (k3 - .5f) * sp * .62f + p.z * 2.4f; p.h = 1.15f; p.r = 1.0f + .3f * k; p.born = tb; ps[at++] = p;
        }
        int left = N - at;
        float wsum = 0f; var gs = new float[globs][];
        for (int g0 = 0; g0 < globs; g0++) { float sz = (2.0f + 5.2f * (float)Math.Pow(rn.NextDouble(), 1.9)) * big; gs[g0] = new[] { sz, (float)(g0 * 2.39996 + rn.NextDouble() * 1.2), (float)rn.NextDouble(), (float)rn.NextDouble(), (float)rn.NextDouble() }; wsum += sz * sz; }
        for (int g0 = 0; g0 < globs; g0++)
        {
            float sz = gs[g0][0]; int m = Math.Min(N - at, (int)(left * sz * sz / wsum)); float ca = (float)Math.Cos(gs[g0][1]), sa = (float)Math.Sin(gs[g0][1]);
            float el = (float)((.50 + .95 * Math.Pow(gs[g0][2], .7)) * upK); float side = (float)Math.Cos(Math.Min(1.52f, el)) * outK, up = (float)Math.Sin(Math.Min(1.52f, el));
            float v = sp * (.45f + .80f * (float)Math.Pow(gs[g0][3], 1.2)) * (1.12f - .05f * sz / big); float tail = (.035f + .10f * gs[g0][4]) * tailK, t00 = emitT * .8f * (float)rn.NextDouble();
            for (int i = 0; i < m; i++)
            {
                P p = new P(); float u = (float)Math.Pow(rn.NextDouble(), 1.7); float w = sz * (1f - .72f * u); double b = rn.NextDouble() * Math.PI * 2, c = Math.Acos(2 * rn.NextDouble() - 1); float q = w * (float)Math.Pow(rn.NextDouble(), .45);
                p.x = ca * r0 * .8f + q * (float)(Math.Sin(c) * Math.Cos(b)); p.y = q * (float)Math.Cos(c); p.z = sa * r0 * .8f + q * (float)(Math.Sin(c) * Math.Sin(b));
                float vv = v * (1f - .42f * u); float sw = (float)Math.Sin(u * 5f + g0) * .05f * v; p.vx = ca * side * vv + sw; p.vz = sa * side * vv - sw; p.vy = up * vv; p.h = 1.05f - .15f * u + .1f * sz / 7f; p.r = .95f + .1f * sz / 4f - .25f * u; p.born = t00 + u * tail; ps[at++] = p;
            }
        }
        for (; at < N; at++) ps[at].born = 99f;
        var all = new List<Frame>(); back = new List<Frame>(); front = new List<Frame>();
        int gx = W, gy = H, gz = D, sx = gx, sxy = gx * gy; float cx = gx * .5f, cz = gz * .5f;
        var g = new float[sxy * gz]; var ht = new float[sxy * gz]; var t1 = new float[sxy * gz];
        float se = .32f, ce = (float)Math.Sqrt(1 - se * se);
        for (int n = 0; n < nf; n++)
        {
            float t = len * (float)Math.Pow((n + 1f) / nf, 1.15);
            Array.Clear(g, 0, g.Length); Array.Clear(ht, 0, ht.Length);
            foreach (var p in ps)
            {
                float e = t - p.born; if (e <= 0f) continue;
                float dk = (1f - (float)Math.Exp(-drag * e)) / drag;
                float x = cx + p.x + p.vx * dk, y = p.y + p.vy * dk - .5f * grav * e * e, z = cz + p.z + p.vz * dk;
                if (y < 0f) { if (y < -9f) continue; y = 0f; }
                float r = kern * p.r * (1f - .30f * Math.Min(1f, e / len)); int R = (int)Math.Ceiling(r);
                int ix = (int)x, iy = (int)y, iz = (int)z;
                if (ix < R + 1 || iz < R + 1 || ix > gx - R - 2 || iz > gz - R - 2 || iy > gy - R - 2) continue;
                float heat = p.h * (float)Math.Exp(-e * hotT);
                for (int k = -R; k <= R; k++) for (int j = -R; j <= R; j++)
                    {
                        int yy = iy + j; if (yy < 0) continue;
                        for (int i = -R; i <= R; i++)
                        {
                            float dx = ix + i + .5f - x, dy = yy + .5f - y, dz = iz + k + .5f - z;
                            float w = 1f - (dx * dx + dy * dy + dz * dz) / (r * r); if (w <= 0f) continue; w = w * w * .55f;
                            int id = ix + i + sx * yy + sxy * (iz + k); g[id] += w; ht[id] += w * heat;
                        }
                    }
            }
            for (int id = 0; id < g.Length; id++) if (g[id] > 0f) { ht[id] /= g[id]; g[id] = 1f - (float)Math.Exp(-g[id]); }
            Box(g, t1, gx, gy, gz); Box(t1, g, gx, gy, gz);
            for (int clip = -1; clip <= 1; clip++)
            {
                var fr = new Frame(W, H); int cl = clip;
                Parallel.For(0, H, Fluid.Po, py =>
                {
                    fixed (float* G = g, T = ht)
                        for (int px = 0; px < W; px++)
                        {
                            float X = px + .5f - W * .5f, Y = H * baseY - (py + .5f);
                            float ox = cx + X, oy = Y * ce, oz = cz - Y * se; float far = gz * .5f * ce + gy * se;
                            bool hit = false; float y = 0, z = 0; float last = 0f, q = far;
                            for (; q > -gz; q -= .8f)
                            {
                                y = oy + q * se; z = oz + q * ce;
                                if (y < 0f) break; if (y >= gy - 2 || z < 1f || z >= gz - 2 || ox < 1 || ox >= gx - 2) continue;
                                if (cl != 0 && (cl < 0 ? z > cz : z <= cz)) continue;
                                float v = S3(G, ox, y, z, sx, sxy, gy, gz); if (v > iso) { hit = true; float b = (v - iso) / Math.Max(1e-4f, v - last); q += .8f * b; y = oy + q * se; z = oz + q * ce; break; }
                                last = v;
                            }
                            if (!hit) continue;
                            const float h = 1.2f;
                            float nx = S3(G, ox - h, y, z, sx, sxy, gy, gz) - S3(G, ox + h, y, z, sx, sxy, gy, gz), ny = S3(G, ox, y - h, z, sx, sxy, gy, gz) - S3(G, ox, y + h, z, sx, sxy, gy, gz), nz = S3(G, ox, y, z - h, sx, sxy, gy, gz) - S3(G, ox, y, z + h, sx, sxy, gy, gz);
                            float l = (float)Math.Sqrt(nx * nx + ny * ny + nz * nz) + 1e-5f; nx /= l; ny /= l; nz /= l;
                            float face = Math.Max(0f, ny * se + nz * ce), key = Math.Max(0f, (nx * -.42f + ny * .78f + nz * .46f));
                            // 厚み（奥へ進んで中にいる長さ）: 厚い所ほど白く光る
                            float th = 0f; for (float w = 1f; w < 9f; w += 1.5f) { float yy = y - w * se, zz = z - w * ce; if (yy < 0f || zz < 1f) break; if (S3(G, ox, yy, zz, sx, sxy, gy, gz) > iso) th += 1.5f; }
                            float tm = S3(T, ox, y - se, z - ce, sx, sxy, gy, gz); float cr = Noise.Fbm(ox * .16f, y * .16f + n * .05f, z * .16f, 3, 9);
                            int id = px + W * py;
                            float hv = tm * (.34f + .46f * face + .05f * th) - .16f * cr * Math.Min(1f, t * 1.6f);
                            fr.heat[id] = Math.Max(0f, hv); fr.lit[id] = .25f + .6f * key + (float)Math.Pow(Math.Max(0f, nx * -.3f + ny * .62f + nz * .72f), 24) * .8f; fr.alpha[id] = 1f;
                        }
                });
                if (clip == 0) all.Add(fr); else if (clip < 0) back.Add(fr); else front.Add(fr);
            }
        }
        return all;
    }
    static float S3(float* f, float x, float y, float z, int sx, int sxy, int gy, int gz)
    {
        x -= .5f; y -= .5f; z -= .5f; if (x < 0) x = 0; if (y < 0) y = 0; if (z < 0) z = 0; if (x > sx - 1.01f) x = sx - 1.01f; if (y > gy - 1.01f) y = gy - 1.01f; if (z > gz - 1.01f) z = gz - 1.01f;
        int i = (int)x, j = (int)y, k = (int)z; float a = x - i, b = y - j, c = z - k; float* p = f + i + sx * j + sxy * k, q = p + sxy;
        float u = (p[0] * (1 - a) + p[1] * a) * (1 - b) + (p[sx] * (1 - a) + p[sx + 1] * a) * b, v = (q[0] * (1 - a) + q[1] * a) * (1 - b) + (q[sx] * (1 - a) + q[sx + 1] * a) * b;
        return u * (1 - c) + v * c;
    }
    static void Box(float[] a, float[] b, int nx, int ny, int nz)
    {
        int sx = nx, sxy = nx * ny;
        Parallel.For(1, nz - 1, Fluid.Po, k =>
        {
            fixed (float* p = a, q = b)
                for (int j = 0; j < ny - 1; j++) for (int i = 1; i < nx - 1; i++)
                    {
                        int id = i + sx * j + sxy * k; int dn = j > 0 ? id - sx : id;
                        q[id] = p[id] * .4f + .1f * (p[id - 1] + p[id + 1] + p[dn] + p[id + sx] + p[id - sxy] + p[id + sxy]);
                    }
        });
    }
}

// 爆発・噴煙の立体の流体計算（演出の素材を焼く道具。ゲームには入れない）。
// 食い違い格子（MAC）、MacCormack の移流、渦の強め、燃料の燃焼（膨張・発熱・すす）、多重格子の圧力。y が上、z が手前。
using System;
using System.Threading.Tasks;

public unsafe class Fluid
{
    public readonly int nx, ny, nz, sx, sy, sz, sxy, N;
    public float[] u, v, w, T, S, F, D, P;
    float[] u1, v1, w1, a1, a2;
    float[] cx, cy, cz, cm;
    public static ParallelOptions Po = new ParallelOptions { MaxDegreeOfParallelism = 11 };

    // 動きの決まり
    public float Buoy = 26f;       // 熱の浮き上がり
    public float Weight = 2.0f;    // すすの重さ
    public float Vort = 0.55f;     // 渦の強め
    public float BurnRate = 9f;    // 燃える速さ
    public float Expand = 55f;     // 燃えた時の膨らみ
    public float HeatGain = 1.6f;
    public float SootGain = 1.0f;
    public float Cool = 1.5f;      // 冷める速さ（T^3 に比例する分）
    public float CoolLin = 0.35f;  // 冷める速さ（一定の割合）
    public float SootFade = 0.12f;
    public float Drag = 0.6f;
    public float DragQ = 0.0f;     // 速いほど強くかかる空気の抵抗
    public bool Ground = true;
    public float WindX = 0f;
    public float Stream = 0f;      // 上向きに吹き抜ける風（動く物から見た空気の流れ）

    public Fluid(int nx_, int ny_, int nz_)
    {
        nx = nx_; ny = ny_; nz = nz_;
        sx = nx + 1; sy = ny + 1; sz = nz + 1; sxy = sx * sy; N = sxy * sz;
        u = new float[N]; v = new float[N]; w = new float[N];
        T = new float[N]; S = new float[N]; F = new float[N]; D = new float[N]; P = new float[N];
        u1 = new float[N]; v1 = new float[N]; w1 = new float[N]; a1 = new float[N]; a2 = new float[N];
        cx = new float[N]; cy = new float[N]; cz = new float[N]; cm = new float[N];
        BuildLevels();
    }

    public int Id(int i, int j, int k) { return i + sx * j + sxy * k; }

    // mx,my,mz は最後の添字（含む）
    float Tri(float* f, float x, float y, float z, int mx, int my, int mz)
    {
        if (x < 0f) x = 0f; else if (x > mx) x = mx;
        if (y < 0f) y = 0f; else if (y > my) y = my;
        if (z < 0f) z = 0f; else if (z > mz) z = mz;
        int i = (int)x, j = (int)y, k = (int)z;
        if (i >= mx) i = mx - 1; if (j >= my) j = my - 1; if (k >= mz) k = mz - 1;
        float fx = x - i, fy = y - j, fz = z - k;
        float* p = f + i + sx * j + sxy * k;
        float a00 = p[0] + (p[1] - p[0]) * fx;
        float a10 = p[sx] + (p[sx + 1] - p[sx]) * fx;
        float* q = p + sxy;
        float a01 = q[0] + (q[1] - q[0]) * fx;
        float a11 = q[sx] + (q[sx + 1] - q[sx]) * fx;
        float b0 = a00 + (a10 - a00) * fy, b1 = a01 + (a11 - a01) * fy;
        return b0 + (b1 - b0) * fz;
    }

    void MinMax(float* f, float x, float y, float z, int mx, int my, int mz, out float lo, out float hi)
    {
        if (x < 0f) x = 0f; else if (x > mx) x = mx;
        if (y < 0f) y = 0f; else if (y > my) y = my;
        if (z < 0f) z = 0f; else if (z > mz) z = mz;
        int i = (int)x, j = (int)y, k = (int)z;
        if (i >= mx) i = mx - 1; if (j >= my) j = my - 1; if (k >= mz) k = mz - 1;
        float* p = f + i + sx * j + sxy * k;
        lo = hi = p[0];
        float c;
        c = p[1]; if (c < lo) lo = c; else if (c > hi) hi = c;
        c = p[sx]; if (c < lo) lo = c; else if (c > hi) hi = c;
        c = p[sx + 1]; if (c < lo) lo = c; else if (c > hi) hi = c;
        p += sxy;
        c = p[0]; if (c < lo) lo = c; else if (c > hi) hi = c;
        c = p[1]; if (c < lo) lo = c; else if (c > hi) hi = c;
        c = p[sx]; if (c < lo) lo = c; else if (c > hi) hi = c;
        c = p[sx + 1]; if (c < lo) lo = c; else if (c > hi) hi = c;
    }

    // 速さの場（位置は格子の座標）
    void Vel(float* pu, float* pv, float* pw, float x, float y, float z, out float vx, out float vy, out float vz)
    {
        vx = Tri(pu, x, y - .5f, z - .5f, nx, ny - 1, nz - 1);
        vy = Tri(pv, x - .5f, y, z - .5f, nx - 1, ny, nz - 1);
        vz = Tri(pw, x - .5f, y - .5f, z, nx - 1, ny - 1, nz);
    }

    void Trace(float* pu, float* pv, float* pw, float x, float y, float z, float dt, out float ox, out float oy, out float oz)
    {
        float a, b, c;
        Vel(pu, pv, pw, x, y, z, out a, out b, out c); b += Stream;
        float mx = x - a * dt * .5f, my = y - b * dt * .5f, mz = z - c * dt * .5f;
        Vel(pu, pv, pw, mx, my, mz, out a, out b, out c); b += Stream;
        ox = x - a * dt; oy = y - b * dt; oz = z - c * dt;
    }

    // comp: 0=u 1=v 2=w 3=セルの値
    void Advect(float[] src, float[] dst, int comp, float dt, bool mac)
    {
        int ex = comp == 0 ? nx : nx - 1, ey = comp == 1 ? ny : ny - 1, ez = comp == 2 ? nz : nz - 1;
        float ox = comp == 0 ? 0f : .5f, oy = comp == 1 ? 0f : .5f, oz = comp == 2 ? 0f : .5f;
        float[] tmp = a1;
        Parallel.For(0, ez + 1, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, ps = src, pt = tmp)
                for (int j = 0; j <= ey; j++)
                    for (int i = 0; i <= ex; i++)
                    {
                        float x, y, z;
                        Trace(pu, pv, pw, i + ox, j + oy, k + oz, dt, out x, out y, out z);
                        pt[i + sx * j + sxy * k] = Tri(ps, x - ox, y - oy, z - oz, ex, ey, ez);
                    }
        });
        if (!mac) { Buffer.BlockCopy(tmp, 0, dst, 0, N * 4); return; }
        float[] res = a2;
        Parallel.For(0, ez + 1, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, ps = src, pt = tmp, pd = res)
                for (int j = 0; j <= ey; j++)
                    for (int i = 0; i <= ex; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        float x, y, z;
                        Trace(pu, pv, pw, i + ox, j + oy, k + oz, -dt, out x, out y, out z);
                        float back = Tri(pt, x - ox, y - oy, z - oz, ex, ey, ez);
                        float val = pt[id] + .5f * (ps[id] - back);
                        Trace(pu, pv, pw, i + ox, j + oy, k + oz, dt, out x, out y, out z);
                        float lo, hi;
                        MinMax(ps, x - ox, y - oy, z - oz, ex, ey, ez, out lo, out hi);
                        if (val < lo) val = lo; else if (val > hi) val = hi;
                        pd[id] = val;
                    }
        });
        Buffer.BlockCopy(res, 0, dst, 0, N * 4);
    }

    void Confine(float dt)
    {
        if (Vort <= 0f) return;
        Parallel.For(1, nz - 1, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, qx = cx, qy = cy, qz = cz, qm = cm)
                for (int j = 1; j < ny - 1; j++)
                    for (int i = 1; i < nx - 1; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        // セルの中心での中心差分（面の値の平均）
                        float uy = (pu[id + sx] + pu[id + sx + 1] - pu[id - sx] - pu[id - sx + 1]) * .25f;
                        float uz = (pu[id + sxy] + pu[id + sxy + 1] - pu[id - sxy] - pu[id - sxy + 1]) * .25f;
                        float vx = (pv[id + 1] + pv[id + 1 + sx] - pv[id - 1] - pv[id - 1 + sx]) * .25f;
                        float vz = (pv[id + sxy] + pv[id + sxy + sx] - pv[id - sxy] - pv[id - sxy + sx]) * .25f;
                        float wx = (pw[id + 1] + pw[id + 1 + sxy] - pw[id - 1] - pw[id - 1 + sxy]) * .25f;
                        float wy = (pw[id + sx] + pw[id + sx + sxy] - pw[id - sx] - pw[id - sx + sxy]) * .25f;
                        float ax = wy - vz, ay = uz - wx, az = vx - uy;
                        qx[id] = ax; qy[id] = ay; qz[id] = az;
                        qm[id] = (float)Math.Sqrt(ax * ax + ay * ay + az * az);
                    }
        });
        float e = Vort * dt;
        Parallel.For(2, nz - 2, Po, k =>
        {
            fixed (float* pu = u1, pv = v1, pw = w1, qx = cx, qy = cy, qz = cz, qm = cm, ps = S, pt = T)
                for (int j = 0; j < ny; j++)
                    for (int i = 0; i < nx; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        pu[id] = pv[id] = pw[id] = 0f;
                        if (j < 2 || i < 2 || j >= ny - 2 || i >= nx - 2) continue;
                        float gx = (qm[id + 1] - qm[id - 1]) * .5f, gy = (qm[id + sx] - qm[id - sx]) * .5f, gz = (qm[id + sxy] - qm[id - sxy]) * .5f;
                        float l = (float)Math.Sqrt(gx * gx + gy * gy + gz * gz) + 1e-4f;
                        gx /= l; gy /= l; gz /= l;
                        float d = ps[id] + pt[id]; if (d > 1f) d = 1f; d *= e;
                        pu[id] = d * (gy * qz[id] - gz * qy[id]);
                        pv[id] = d * (gz * qx[id] - gx * qz[id]);
                        pw[id] = d * (gx * qy[id] - gy * qx[id]);
                    }
        });
        Parallel.For(3, nz - 3, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, fu = u1, fv = v1, fw = w1)
                for (int j = 3; j < ny - 3; j++)
                    for (int i = 3; i < nx - 3; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        pu[id] += .5f * (fu[id] + fu[id - 1]);
                        pv[id] += .5f * (fv[id] + fv[id - sx]);
                        pw[id] += .5f * (fw[id] + fw[id - sxy]);
                    }
        });
    }

    void Forces(float dt)
    {
        float dr = (float)Math.Exp(-Drag * dt);
        Parallel.For(0, nz, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, pt = T, ps = S)
                for (int j = 0; j < ny; j++)
                    for (int i = 0; i < nx; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        float q = 1f;
                        if (DragQ > 0f)
                        {
                            float a = pu[id], b = pv[id], c = pw[id];
                            q = 1f / (1f + DragQ * dt * (float)Math.Sqrt(a * a + b * b + c * c));
                        }
                        pu[id] *= dr * q; pw[id] *= dr * q; pv[id] *= dr * q;
                        if (WindX != 0f) pu[id] += WindX * dt;
                        if (j > 0) pv[id] += dt * .5f * (Buoy * (pt[id] + pt[id - sx]) - Weight * (ps[id] + ps[id - sx]));
                    }
        });
    }

    // ---- 圧力（多重格子） ----
    class Level { public int nx, ny, nz; public float h2; public float[] p, b, r; }
    Level[] lv;
    void BuildLevels()
    {
        var list = new System.Collections.Generic.List<Level>();
        int a = nx, b = ny, c = nz; float h = 1f;
        while (true)
        {
            var l = new Level { nx = a, ny = b, nz = c, h2 = h * h, p = new float[(a + 2) * (b + 2) * (c + 2)], b = new float[(a + 2) * (b + 2) * (c + 2)], r = new float[(a + 2) * (b + 2) * (c + 2)] };
            list.Add(l);
            if (a % 2 != 0 || b % 2 != 0 || c % 2 != 0 || Math.Min(a, Math.Min(b, c)) <= 6) break;
            a /= 2; b /= 2; c /= 2; h *= 2f;
        }
        lv = list.ToArray();
    }
    void Smooth(Level L, int it)
    {
        int X = L.nx + 2, XY = X * (L.ny + 2);
        for (int s = 0; s < it * 2; s++)
        {
            int color = s & 1;
            Parallel.For(1, L.nz + 1, Po, k =>
            {
                fixed (float* p = L.p, b = L.b)
                    for (int j = 1; j <= L.ny; j++)
                    {
                        bool floor = Ground && j == 1;
                        float inv = floor ? 1f / 5f : 1f / 6f;
                        for (int i = 1 + ((j + k + color) & 1); i <= L.nx; i += 2)
                        {
                            int id = i + X * j + XY * k;
                            float sum = p[id - 1] + p[id + 1] + p[id + X] + p[id - XY] + p[id + XY];
                            if (!floor) sum += p[id - X];
                            p[id] = (sum - L.h2 * b[id]) * inv;
                        }
                    }
            });
        }
    }
    void Residual(Level L)
    {
        int X = L.nx + 2, XY = X * (L.ny + 2);
        Parallel.For(1, L.nz + 1, Po, k =>
        {
            fixed (float* p = L.p, b = L.b, r = L.r)
                for (int j = 1; j <= L.ny; j++)
                {
                    bool floor = Ground && j == 1;
                    for (int i = 1; i <= L.nx; i++)
                    {
                        int id = i + X * j + XY * k;
                        float sum = p[id - 1] + p[id + 1] + p[id + X] + p[id - XY] + p[id + XY];
                        float dg = 5f;
                        if (!floor) { sum += p[id - X]; dg = 6f; }
                        r[id] = b[id] - (sum - dg * p[id]) / L.h2;
                    }
                }
        });
    }
    void Restrict(Level f, Level c)
    {
        int X = f.nx + 2, XY = X * (f.ny + 2), CX = c.nx + 2, CXY = CX * (c.ny + 2);
        Array.Clear(c.p, 0, c.p.Length);
        Parallel.For(1, c.nz + 1, Po, k =>
        {
            fixed (float* r = f.r, b = c.b)
                for (int j = 1; j <= c.ny; j++)
                    for (int i = 1; i <= c.nx; i++)
                    {
                        int id = (2 * i - 1) + X * (2 * j - 1) + XY * (2 * k - 1);
                        b[i + CX * j + CXY * k] = .125f * (r[id] + r[id + 1] + r[id + X] + r[id + X + 1] + r[id + XY] + r[id + XY + 1] + r[id + XY + X] + r[id + XY + X + 1]);
                    }
        });
    }
    void Prolong(Level c, Level f)
    {
        int X = f.nx + 2, XY = X * (f.ny + 2), CX = c.nx + 2, CXY = CX * (c.ny + 2);
        // 床の下は同じ値（ノイマン）
        if (Ground)
            Parallel.For(0, c.nz + 2, Po, k => { fixed (float* q = c.p) for (int i = 0; i < CX; i++) q[i + CXY * k] = q[i + CX + CXY * k]; });
        Parallel.For(1, f.nz + 1, Po, k =>
        {
            fixed (float* p = f.p, q = c.p)
                for (int j = 1; j <= f.ny; j++)
                    for (int i = 1; i <= f.nx; i++)
                    {
                        int ci = (i + 1) >> 1, cj = (j + 1) >> 1, ck = (k + 1) >> 1;
                        int di = (i & 1) == 1 ? -1 : 1, dj = ((j & 1) == 1 ? -1 : 1) * CX, dk = ((k & 1) == 1 ? -1 : 1) * CXY;
                        int id = ci + CX * cj + CXY * ck;
                        float a = q[id] * 27f + (q[id + di] + q[id + dj] + q[id + dk]) * 9f + (q[id + di + dj] + q[id + di + dk] + q[id + dj + dk]) * 3f + q[id + di + dj + dk];
                        p[i + X * j + XY * k] += a * (1f / 64f);
                    }
        });
        if (Ground)
            Parallel.For(0, c.nz + 2, Po, k => { fixed (float* q = c.p) for (int i = 0; i < CX; i++) q[i + CXY * k] = 0f; });
    }
    void Cycle(int l)
    {
        if (l == lv.Length - 1) { Smooth(lv[l], 24); return; }
        Smooth(lv[l], 2);
        Residual(lv[l]);
        Restrict(lv[l], lv[l + 1]);
        Cycle(l + 1);
        Prolong(lv[l + 1], lv[l]);
        Smooth(lv[l], 2);
    }

    public void Project(int cycles)
    {
        var L = lv[0];
        int X = L.nx + 2, XY = X * (L.ny + 2);
        if (Ground) Parallel.For(0, nz, Po, k => { fixed (float* pv = v) for (int i = 0; i < nx; i++) pv[i + sxy * k] = 0f; });
        Parallel.For(0, nz, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, pd = D, b = L.b)
                for (int j = 0; j < ny; j++)
                    for (int i = 0; i < nx; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        b[(i + 1) + X * (j + 1) + XY * (k + 1)] = pu[id + 1] - pu[id] + pv[id + sx] - pv[id] + pw[id + sxy] - pw[id] - pd[id];
                    }
        });
        for (int c = 0; c < cycles; c++) Cycle(0);
        Parallel.For(0, nz + 1, Po, k =>
        {
            fixed (float* pu = u, pv = v, pw = w, p = L.p)
                for (int j = 0; j <= ny; j++)
                    for (int i = 0; i <= nx; i++)
                    {
                        int id = i + sx * j + sxy * k, q = (i + 1) + X * (j + 1) + XY * (k + 1);
                        if (j < ny && k < nz) pu[id] -= p[q] - p[q - 1];
                        if (i < nx && k < nz) { if (j > 0 || !Ground) pv[id] -= p[q] - p[q - X]; }
                        if (i < nx && j < ny) pw[id] -= p[q] - p[q - XY];
                    }
        });
    }

    void Burn(float dt)
    {
        float br = 1f - (float)Math.Exp(-BurnRate * dt);
        float sf = (float)Math.Exp(-SootFade * dt);
        Parallel.For(0, nz, Po, k =>
        {
            fixed (float* pt = T, ps = S, pf = F, pd = D)
                for (int j = 0; j < ny; j++)
                    for (int i = 0; i < nx; i++)
                    {
                        int id = i + sx * j + sxy * k;
                        float f = pf[id], t = pt[id];
                        float burn = 0f;
                        if (f > 1e-4f) { burn = f * br * Math.Min(1f, .25f + t); pf[id] = f - burn; }
                        t += burn * HeatGain;
                        t -= dt * (Cool * t * t * t + CoolLin * t);
                        if (t < 0f) t = 0f; else if (t > 2.2f) t = 2.2f;
                        pt[id] = t;
                        ps[id] = Math.Min(4f, ps[id] * sf + burn * SootGain);
                        pd[id] = burn * Expand / Math.Max(dt, 1e-5f) * .02f;
                    }
        });
    }

    public float MaxSpeed()
    {
        float m = 0f;
        for (int id = 0; id < N; id += 7) { float a = Math.Abs(u[id]); if (a > m) m = a; a = Math.Abs(v[id]); if (a > m) m = a; a = Math.Abs(w[id]); if (a > m) m = a; }
        return m + Math.Abs(Stream);
    }

    public void Step(float dt, int cycles)
    {
        Burn(dt);
        Forces(dt);
        Confine(dt);
        Project(cycles);
        Advect(u, u1, 0, dt, true);
        Advect(v, v1, 1, dt, true);
        Advect(w, w1, 2, dt, true);
        float[] tu = u1, tv = v1, tw = w1;
        // 値の移流は、動かす前の速さで（u,v,w のまま）
        float[] n1 = cx, n2 = cy, n3 = cz;
        Advect(T, n1, 3, dt, true); Swap(ref T, ref cx);
        Advect(S, n2, 3, dt, true); Swap(ref S, ref cy);
        Advect(F, n3, 3, dt, true); Swap(ref F, ref cz);
        Swap(ref u, ref u1); Swap(ref v, ref v1); Swap(ref w, ref w1);
    }
    static void Swap(ref float[] a, ref float[] b) { var t = a; a = b; b = t; }
}

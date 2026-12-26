// 流体の体積を、戦闘画面と同じ見下ろしの角度（地面の円のつぶれ 0.32）で描く。出すのは 熱・煙の明るさ・濃さ の3枚。
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Threading.Tasks;

public class Frame
{
    public int W, H; public float[] heat, lit, alpha;
    public Frame(int w, int h) { W = w; H = h; heat = new float[w * h]; lit = new float[w * h]; alpha = new float[w * h]; }
}

public unsafe class Renderer
{
    public float Elev = (float)Math.Asin(0.32);
    public float SootK = 0.55f;     // 煙の濃さ
    public float EmitK = 0.9f;      // 炎の明るさ
    public float EmitP = 1.6f;
    public float HotLo = 0.12f;
    public float KeyX = -0.35f, KeyY = 0.85f, KeyZ = 0.40f;  // 光の来る向き
    public float Key = 0.85f, Amb = 0.22f, Fire = 0.9f;
    public float ShadowK = 0.35f;
    public float Scale = 1f;        // 1画素が何マスか
    public float Cx, Cy;            // 絵の中心に来る所（横のマス、床からの高さ方向の画素）
    public float BaseY = 0.86f;     // 床の中心が絵の縦のどこに来るか（0〜1）

    public bool Split = false; bool kept = false;
    float[] shadow, glow, tmp;

    static float Tri(float* f, float x, float y, float z, int nx, int ny, int nz, int sx, int sxy)
    {
        if (x < 0f || y < -0.5f || z < 0f || x > nx - 1 || y > ny - 1 || z > nz - 1) return 0f;
        if (y < 0f) y = 0f;
        int i = (int)x, j = (int)y, k = (int)z;
        if (i >= nx - 1) i = nx - 2; if (j >= ny - 1) j = ny - 2; if (k >= nz - 1) k = nz - 2;
        float fx = x - i, fy = y - j, fz = z - k;
        float* p = f + i + sx * j + sxy * k;
        float a00 = p[0] + (p[1] - p[0]) * fx, a10 = p[sx] + (p[sx + 1] - p[sx]) * fx;
        float* q = p + sxy;
        float a01 = q[0] + (q[1] - q[0]) * fx, a11 = q[sx] + (q[sx + 1] - q[sx]) * fx;
        float b0 = a00 + (a10 - a00) * fy, b1 = a01 + (a11 - a01) * fy;
        return b0 + (b1 - b0) * fz;
    }

    // 光の届き具合: 上から順に、光の向きへ1段上の値を見て暗くする
    void Shadows(Fluid f)
    {
        int nx = f.nx, ny = f.ny, nz = f.nz, sx = f.sx, sxy = f.sxy;
        if (shadow == null) { shadow = new float[f.N]; glow = new float[f.N]; tmp = new float[f.N]; }
        float l = (float)Math.Sqrt(KeyX * KeyX + KeyY * KeyY + KeyZ * KeyZ);
        float dx = KeyX / KeyY, dz = KeyZ / KeyY, step = l / KeyY;
        for (int j = ny - 1; j >= 0; j--)
        {
            int jj = j;
            Parallel.For(0, nz, Fluid.Po, k =>
            {
                fixed (float* sh = shadow, s = f.S)
                    for (int i = 0; i < nx; i++)
                    {
                        float up = 1f;
                        if (jj < ny - 1)
                        {
                            float x = i + dx, z = k + dz;
                            if (x >= 0 && z >= 0 && x <= nx - 1.001f && z <= nz - 1.001f)
                            {
                                int a = (int)x, c = (int)z; float fx = x - a, fz = z - c;
                                float* p = sh + a + sx * (jj + 1) + sxy * c;
                                up = (p[0] * (1 - fx) + p[1] * fx) * (1 - fz) + (p[sxy] * (1 - fx) + p[sxy + 1] * fx) * fz;
                            }
                        }
                        int id = i + sx * jj + sxy * k;
                        sh[id] = up * (float)Math.Exp(-s[id] * ShadowK * step);
                    }
            });
        }
    }

    float Emit(float t) { float e = (t - HotLo) / (1.25f - HotLo); if (e <= 0f) return 0f; return (float)Math.Pow(e, EmitP); }

    void Blur(float[] a, float[] b, int nx, int ny, int nz, int sx, int sxy, int axis, int r)
    {
        int step = axis == 0 ? 1 : axis == 1 ? sx : sxy;
        int n = axis == 0 ? nx : axis == 1 ? ny : nz;
        int o1 = axis == 0 ? ny : nx, o2 = axis == 2 ? ny : nz;
        int s1 = axis == 0 ? sx : 1, s2 = axis == 2 ? sx : sxy;
        float inv = 1f / (2 * r + 1);
        Parallel.For(0, o2, Fluid.Po, q =>
        {
            fixed (float* pa = a, pb = b)
                for (int p = 0; p < o1; p++)
                {
                    float* s = pa + p * s1 + q * s2; float* d = pb + p * s1 + q * s2;
                    float sum = 0f;
                    for (int i = -r; i <= r; i++) if (i >= 0 && i < n) sum += s[i * step];
                    for (int i = 0; i < n; i++)
                    {
                        d[i * step] = sum * inv;
                        int add = i + r + 1, sub = i - r;
                        if (add < n) sum += s[add * step];
                        if (sub >= 0) sum -= s[sub * step];
                    }
                }
        });
    }

    void Glow(Fluid f)
    {
        int nx = f.nx, ny = f.ny, nz = f.nz, sx = f.sx, sxy = f.sxy;
        Parallel.For(0, nz, Fluid.Po, k =>
        {
            fixed (float* g = glow, t = f.T)
                for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { int id = i + sx * j + sxy * k; g[id] = Emit(t[id]); }
        });
        int r = Math.Max(2, nx / 28);
        for (int it = 0; it < 2; it++)
        {
            Blur(glow, tmp, nx, ny, nz, sx, sxy, 0, r); Blur(tmp, glow, nx, ny, nz, sx, sxy, 1, r); Blur(glow, tmp, nx, ny, nz, sx, sxy, 2, r);
            var t = glow; glow = tmp; tmp = t;
        }
    }

    // clip: 0=全部 -1=真ん中より奥 1=真ん中より手前
    public Frame Render(Fluid f, int W, int H, int clip = 0)
    {
        if (clip <= 0 && !kept) { Shadows(f); Glow(f); }
        kept = clip == 0 && Split;
        var fr = new Frame(W, H);
        int nx = f.nx, ny = f.ny, nz = f.nz, sx = f.sx, sxy = f.sxy;
        float se = (float)Math.Sin(Elev), ce = (float)Math.Cos(Elev);
        float ccx = nx * .5f + Cx, ccz = nz * .5f;
        // 目へ向かう向き e=(0,se,ce)、絵の上の向き up=(0,ce,-se)
        float far = nz * .5f * ce + ny * se + 4f, near = nz * .5f * ce + 4f;
        const float ds = 0.9f;
        Parallel.For(0, H, Fluid.Po, py =>
        {
            fixed (float* S = f.S, T = f.T, sh = shadow, gl = glow)
                for (int px = 0; px < W; px++)
                {
                    float X = (px + .5f - W * .5f) * Scale, Y = (H * BaseY - (py + .5f)) * Scale;
                    // 床の中心を通る面の上の点
                    float ox = ccx + X, oy = Y * ce, oz = ccz - Y * se;
                    float tr = 1f, he = 0f, li = 0f;
                    for (float q = far; q > -near; q -= ds)
                    {
                        float y = oy + q * se, z = oz + q * ce;
                        if (y < -0.4f) break;
                        if (y > ny || z < 0f || z > nz) continue;
                        if (clip != 0 && (clip < 0 ? z > ccz : z <= ccz)) continue;
                        float gx = ox - .5f, gy = y - .5f, gz = z - .5f;
                        float s = Tri(S, gx, gy, gz, nx, ny, nz, sx, sxy);
                        float t = Tri(T, gx, gy, gz, nx, ny, nz, sx, sxy);
                        if (s < 0.004f && t < HotLo) continue;
                        float e = Emit(t);
                        float ext = s * SootK + e * .25f;
                        float a = 1f - (float)Math.Exp(-ext * ds);
                        he += tr * e * EmitK * ds * .25f;
                        if (a > 0f)
                        {
                            float g = Tri(gl, gx, gy, gz, nx, ny, nz, sx, sxy);
                            float k = Tri(sh, gx, gy, gz, nx, ny, nz, sx, sxy);
                            li += tr * a * (Amb + Key * k);
                            he += tr * a * g * Fire * (.55f + .75f * k);
                        }
                        tr *= 1f - a;
                        if (tr < .01f) break;
                    }
                    int id = px + W * py;
                    fr.heat[id] = he; fr.lit[id] = li; fr.alpha[id] = 1f - tr;
                }
        });
        return fr;
    }
}

public static class Out
{
    static byte B(float v) { v = v < 0f ? 0f : v > 1f ? 1f : v; return (byte)(v * 255f + .5f); }

    // 枠を並べた1枚（R=熱 G=煙の明るさ B=濃さ）
    public static void Atlas(System.Collections.Generic.List<Frame> fs, int cols, string path, float heatGain)
    {
        int W = fs[0].W, H = fs[0].H, rows = (fs.Count + cols - 1) / cols;
        using (var bmp = new Bitmap(W * cols, H * rows, PixelFormat.Format24bppRgb))
        {
            var d = bmp.LockBits(new Rectangle(0, 0, bmp.Width, bmp.Height), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
            var buf = new byte[d.Stride * bmp.Height];
            for (int n = 0; n < fs.Count; n++)
            {
                int ox = (n % cols) * W, oy = (n / cols) * H; var f = fs[n];
                for (int y = 0; y < H; y++) for (int x = 0; x < W; x++)
                    {
                        int id = x + W * y, o = (oy + y) * d.Stride + (ox + x) * 3;
                        buf[o + 2] = B(1f - (float)Math.Exp(-f.heat[id] * heatGain));
                        buf[o + 1] = B(f.alpha[id] > .003f ? f.lit[id] / Math.Max(f.alpha[id], .02f) : 0f);
                        buf[o] = B(f.alpha[id]);
                    }
            }
            System.Runtime.InteropServices.Marshal.Copy(buf, 0, d.Scan0, buf.Length);
            bmp.UnlockBits(d);
            bmp.Save(path, ImageFormat.Png);
        }
    }

    static int[] Hex(string[] h) { var o = new int[h.Length]; for (int i = 0; i < h.Length; i++) o[i] = Convert.ToInt32(h[i].Substring(1), 16); return o; }

    // 目で見るための一覧（色を付けて並べる。背景は暗い灰色）
    public static void Preview(System.Collections.Generic.List<Frame> fs, int cols, string path, float heatGain, string[] firePal, string[] smokePal, int zoom, int every, int bg = 0x2c3148)
    {
        var fire = Hex(firePal); var smoke = Hex(smokePal);
        int W = fs[0].W, H = fs[0].H, cnt = (fs.Count + every - 1) / every, rows = (cnt + cols - 1) / cols;
        using (var bmp = new Bitmap(W * cols * zoom, H * rows * zoom, PixelFormat.Format24bppRgb))
        {
            var d = bmp.LockBits(new Rectangle(0, 0, bmp.Width, bmp.Height), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
            var buf = new byte[d.Stride * bmp.Height];
            for (int n = 0; n < cnt; n++)
            {
                int ox = (n % cols) * W, oy = (n / cols) * H; var f = fs[n * every];
                for (int y = 0; y < H; y++) for (int x = 0; x < W; x++)
                    {
                        int id = x + W * y;
                        float he = 1f - (float)Math.Exp(-f.heat[id] * heatGain), a = f.alpha[id], li = a > .003f ? f.lit[id] / Math.Max(a, .02f) : 0f;
                        int c = bg;
                        float cover = Math.Max(a, he * 1.4f);
                        if (cover > .42f)
                        {
                            if (he > .16f) c = fire[Math.Min(fire.Length - 1, (int)((he - .16f) / .84f * fire.Length))];
                            else c = smoke[Math.Min(smoke.Length - 1, (int)(Math.Min(li, .999f) * smoke.Length))];
                        }
                        for (int zy = 0; zy < zoom; zy++) for (int zx = 0; zx < zoom; zx++)
                            {
                                int o = ((oy + y) * zoom + zy) * d.Stride + ((ox + x) * zoom + zx) * 3;
                                buf[o] = (byte)(c & 255); buf[o + 1] = (byte)((c >> 8) & 255); buf[o + 2] = (byte)((c >> 16) & 255);
                            }
                    }
            }
            System.Runtime.InteropServices.Marshal.Copy(buf, 0, d.Scan0, buf.Length);
            bmp.UnlockBits(d);
            bmp.Save(path, ImageFormat.Png);
        }
    }
}

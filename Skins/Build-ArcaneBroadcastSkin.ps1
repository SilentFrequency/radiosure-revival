# Arcane Broadcast skin for RadioSure: a wizard's cabinet in a candlelit library.
# Background is the VisionFX render (Distinct AI) of a blank Nano Banana cabinet; the Nano Banana
# original with lettering (source\arcane-broadcast-guide.jpg) is the guide for where the words go,
# how big they are and how bright. Static lettering is baked into the background; live text is laid
# over the same places. Geometry is in SOURCE px of the 1024x1024 render.
param(
    [string]$Art   = "$PSScriptRoot\source\arcane-broadcast.png",
    [string]$SkinName = 'Arcane Broadcast',               # the folder and the name RadioSure shows
    [string]$Base  = "$PSScriptRoot\Golden Aether.rsn",   # XML templates only; every image is drawn here
    [string]$Stage = "$PSScriptRoot\$SkinName.rsn",
    # ---- type sizes. Live ones are RadioSure TextSize; baked ones are px on the 1024 render ----
    [int]$StationSize = 18, [int]$SongSize = 18, [int]$ReadoutSize = 13, [int]$CountSize = 18,   # 18 fills the third slot (rows 466..496) exactly
    [int]$LabelSize = 17, [int]$HeaderSize = 14, [int]$CaptionSize = 11, [int]$LegendSize = 12,
    # ---- title plaque. Empty TitleFont keeps the original gold caps; a script face gets the engraved, glittering treatment ----
    [string]$TitleText = 'Radio Sure - Arcane Broadcast',
    [string]$TitleFont = '', [int]$TitleSize = 36, [double]$TitleWeight = 1.3,
    [ValidateSet('spark', 'rune')][string]$TitleEnds = 'spark',
    # title inlay x, y, w, h in source px: the open panel inside the plaque's gold rails (rows 103..146 on both renders;
    # the first cut at 98..128 rode up over the top rail). Lettering and end ornaments centre in it
    [int[]]$TitleBox = @(282, 104, 462, 41),
    [double]$TitleSharpen = 0.9,                             # unsharp amount on the plaque in the final window image; 0 = off
    [string]$TitleRune = [string][char]0x16DD,             # Ing, from Segoe UI Historic's runic block
    [ValidateSet('remove', 'keep', 'none')][string]$Quill = 'remove',
    # frame, in source px: top and bottom of the expanded window, bottom of the collapsed one
    [int]$CropTop = 48, [int]$CropBottom = 910, [int]$CropCBottom = 868,   # none: the art has no quill, crop tight, paint nothing
    [double]$Scale  = 0.86,   # expanded: 1:1 ran off the bottom of a 1440p screen at 175% scaling
    [double]$ScaleC = 0.6,    # collapsed: the cabinet alone, smaller
    [string]$Face  = 'Gill Sans MT',  # nearest installed match to the guide's lettering
    # ---- finishing passes, redone here after the VisionFX versions were lost: 0 / 1.0 turns each off ----
    [double]$WoodSat = 1.12,      # richer, more exotic wood (1.3 went orange: paint, not timber)
    [double]$WoodHue = -7,        # degrees: negative leans the brown toward rosewood red
    [double]$WoodContrast = 1.16,
    [double]$WoodGain = 0.9,      # deeper, darker timber; the carving highlight brings the edges back up
    [double]$Carve = 1.1,         # local contrast on the wood: lifts the raised carving
    [double]$CrystalSat = 1.5,    # colour back into the crystals
    [double]$CrystalPop = 1.18,   # facet contrast: darker shadows, brighter edges
    [double]$CrystalGlow = 0.35,  # coloured light spilling round each crystal (0.55 hazed the facets)
    # ---- window outline for Shaper.ps1 (local tool): cut away the dark wall, keep the cabinet and the desk ----
    [switch]$Shape,
    [int]$ShapeDark = 34,         # 44 leaked through dark gaps in the carving and holed the cabinet;       # wall pixels: brightest channel below this, joined to the top of the picture
    [int]$ShapeDeskY = 742,       # source px: the desk's back edge; from here down everything stays (desk and dragon)
    [string]$SaveComposite = ''   # debugging: write the finished 1024 composite here
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$HQ = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
function Col($a, $r, $g, $b) { [System.Drawing.Color]::FromArgb($a, $r, $g, $b) }
function Pt($x, $y) { New-Object System.Drawing.PointF($x, $y) }
function RRect($x, $y, $w, $h, $rad) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = 2 * $rad
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc(($x + $w - $d), $y, $d, $d, 270, 90)
    $p.AddArc(($x + $w - $d), ($y + $h - $d), $d, $d, 0, 90); $p.AddArc($x, ($y + $h - $d), $d, $d, 90, 90); $p.CloseFigure(); $p
}

# ================= finishing passes (per pixel, so in C#) =================
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class ArcaneFx {
    static float Smooth(float a, float b, float x) { float t = Math.Max(0f, Math.Min(1f, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
    static void ToHsv(float r, float g, float b, out float h, out float s, out float v) {
        float mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b)), d = mx - mn; v = mx; s = mx > 0 ? d / mx : 0;
        if (d <= 0) { h = 0; return; }
        if (mx == r) h = 60 * (((g - b) / d) % 6); else if (mx == g) h = 60 * ((b - r) / d + 2); else h = 60 * ((r - g) / d + 4);
        if (h < 0) h += 360;
    }
    static void ToRgb(float h, float s, float v, out float r, out float g, out float b) {
        h = ((h % 360) + 360) % 360; float c = v * s, x = c * (1 - Math.Abs((h / 60) % 2 - 1)), m = v - c;
        if (h < 60) { r = c; g = x; b = 0; } else if (h < 120) { r = x; g = c; b = 0; } else if (h < 180) { r = 0; g = c; b = x; }
        else if (h < 240) { r = 0; g = x; b = c; } else if (h < 300) { r = x; g = 0; b = c; } else { r = c; g = 0; b = x; }
        r += m; g += m; b += m;
    }
    // separable box blur, three passes (close to a gaussian)
    static float[] Blur(float[] a, int w, int h, int rad) {
        float[] src = (float[])a.Clone(), tmp = new float[a.Length];
        for (int pass = 0; pass < 3; pass++) {
            for (int y = 0; y < h; y++) { float acc = 0; int n = 0;
                for (int x = -rad; x < w; x++) {
                    int add = x + rad, rem = x - rad - 1;
                    if (add < w) { acc += src[y * w + add]; n++; } if (rem >= 0) { acc -= src[y * w + rem]; n--; }
                    if (x >= 0) tmp[y * w + x] = acc / n; } }
            for (int x = 0; x < w; x++) { float acc = 0; int n = 0;
                for (int y = -rad; y < h; y++) {
                    int add = y + rad, rem = y - rad - 1;
                    if (add < h) { acc += tmp[add * w + x]; n++; } if (rem >= 0) { acc -= tmp[rem * w + x]; n--; }
                    if (y >= 0) src[y * w + x] = acc / n; } }
        }
        return src;
    }
    static void Read(Bitmap bm, out float[] R, out float[] G, out float[] B, out byte[] raw, out BitmapData bd) {
        int w = bm.Width, h = bm.Height; bd = bm.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        raw = new byte[bd.Stride * h]; Marshal.Copy(bd.Scan0, raw, 0, raw.Length);
        R = new float[w * h]; G = new float[w * h]; B = new float[w * h];
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int o = y * bd.Stride + 4 * x, i = y * w + x;
            B[i] = raw[o] / 255f; G[i] = raw[o + 1] / 255f; R[i] = raw[o + 2] / 255f; }
    }
    static void Write(Bitmap bm, float[] R, float[] G, float[] B, byte[] raw, BitmapData bd) {
        int w = bm.Width, h = bm.Height;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int o = y * bd.Stride + 4 * x, i = y * w + x;
            raw[o] = (byte)Math.Round(255 * Math.Max(0f, Math.Min(1f, B[i]))); raw[o + 1] = (byte)Math.Round(255 * Math.Max(0f, Math.Min(1f, G[i])));
            raw[o + 2] = (byte)Math.Round(255 * Math.Max(0f, Math.Min(1f, R[i]))); raw[o + 3] = 255; }
        Marshal.Copy(raw, 0, bd.Scan0, raw.Length); bm.UnlockBits(bd);
    }
    // crystals: flat array of cx, cy, r.  box: cabinet x0, y0, x1, y1 (full-strength wood grade inside)
    public static void Finish(Bitmap bm, float[] crystals, float[] box, float woodSat, float woodHue, float woodContrast, float woodGain, float carve,
                              float crySat, float cryPop, float cryGlow) {
        int w = bm.Width, h = bm.Height; float[] R, G, B; byte[] raw; BitmapData bd; Read(bm, out R, out G, out B, out raw, out bd);
        float[] L = new float[w * h]; for (int i = 0; i < L.Length; i++) L[i] = 0.299f * R[i] + 0.587f * G[i] + 0.114f * B[i];
        float[] Lw = Blur(L, w, h, 4), Lc = Blur(L, w, h, 2);
        float[] cw = new float[w * h], halo = new float[w * h];
        for (int k = 0; k + 2 < crystals.Length; k += 3) {
            float cx = crystals[k], cy = crystals[k + 1], cr = crystals[k + 2];
            int x0 = Math.Max(0, (int)(cx - 2 * cr)), x1 = Math.Min(w - 1, (int)(cx + 2 * cr)), y0 = Math.Max(0, (int)(cy - 2 * cr)), y1 = Math.Min(h - 1, (int)(cy + 2 * cr));
            for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) { float d = (float)Math.Sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)); int i = y * w + x;
                cw[i] = Math.Max(cw[i], 1 - Smooth(cr * 0.8f, cr * 1.1f, d)); halo[i] = Math.Max(halo[i], 1 - Smooth(cr, cr * 2f, d)); }
        }
        float[] gr = new float[w * h], gg = new float[w * h], gb = new float[w * h];
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int i = y * w + x; float hh, s, v; ToHsv(R[i], G[i], B[i], out hh, out s, out v);
            float inBox = Math.Min(Math.Min(Smooth(box[0] - 30, box[0] + 10, x), 1 - Smooth(box[2] - 10, box[2] + 30, x)), Math.Min(Smooth(box[1] - 30, box[1] + 10, y), 1 - Smooth(box[3] - 10, box[3] + 30, y)));
            // wood: browns and oranges of middling saturation, not gold, not near-black, not crystal
            float wood = Smooth(2, 10, hh) * (1 - Smooth(34, 44, hh)) * Smooth(0.18f, 0.32f, s) * Smooth(0.06f, 0.14f, v) * (1 - Smooth(0.86f, 0.97f, v)) * (1 - cw[i]);
            wood *= 0.3f + 0.7f * inBox;
            // crystal: inside a crystal's circle, lit, and not wood-coloured
            float cool = (hh > 150 && hh < 320) ? 1f : Smooth(0.18f, 0.06f, s);
            float cry = cw[i] * Smooth(0.22f, 0.42f, v) * cool;
            float nh = hh, ns = s, nv = v;
            if (wood > 0) {
                float wh = hh + woodHue, wsat = Math.Min(0.82f, s * woodSat);
                float wv = (0.42f + (v - 0.42f) * woodContrast) * woodGain + carve * (L[i] - Lw[i]) * 1.6f;
                nh = hh + (wh - hh) * wood; ns = s + (wsat - s) * wood; nv = v + (wv - v) * wood;
            }
            if (cry > 0) {
                float csat = Math.Min(1f, s * crySat), cv = 0.5f + (v - 0.5f) * cryPop + (L[i] - Lc[i]) * 1.2f;
                ns = ns + (csat - ns) * cry; nv = nv + (cv - nv) * cry;
            }
            float r2, g2, b2; ToRgb(nh, Math.Max(0, Math.Min(1, ns)), Math.Max(0, Math.Min(1, nv)), out r2, out g2, out b2);
            R[i] = r2; G[i] = g2; B[i] = b2;
            float e = cry * Smooth(0.55f, 0.95f, nv); gr[i] = R[i] * e; gg[i] = G[i] * e; gb[i] = B[i] * e;
        }
        if (cryGlow > 0) {
            float[] br = Blur(gr, w, h, 7), bg = Blur(gg, w, h, 7), bb = Blur(gb, w, h, 7);
            for (int i = 0; i < R.Length; i++) { float k = cryGlow * 1.8f * halo[i]; if (k <= 0) continue;
                R[i] = 1 - (1 - R[i]) * (1 - Math.Min(1f, br[i] * k)); G[i] = 1 - (1 - G[i]) * (1 - Math.Min(1f, bg[i] * k)); B[i] = 1 - (1 - B[i]) * (1 - Math.Min(1f, bb[i] * k)); }
        }
        Write(bm, R, G, B, raw, bd);
    }
    // window outline: flood the dark wall from the top edge (above the desk line only), tidy it, and return
    // a white-on-black keep mask. open = remove glow wisps thinner than this; holes in the cabinet are filled
    // protect: white where the cabinet body is solid; the wall flood may not enter it (shadowed wood is as dark as the wall)
    public static Bitmap Outline(Bitmap bm, Bitmap protect, int dark, int deskY, int open) {
        int w = bm.Width, h = bm.Height; float[] R, G, B; byte[] raw; BitmapData bd; Read(bm, out R, out G, out B, out raw, out bd); bm.UnlockBits(bd);
        bool[] safe = new bool[w * h]; for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) safe[y * w + x] = protect.GetPixel(x, y).G >= 128;
        bool[] wall = new bool[w * h]; var q = new System.Collections.Generic.Queue<int>();
        Func<int, bool> isDark = i => !safe[i] && 255 * Math.Max(R[i], Math.Max(G[i], B[i])) < dark;
        for (int x = 0; x < w; x++) if (isDark(x)) { wall[x] = true; q.Enqueue(x); }
        for (int y = 0; y < deskY; y++) foreach (int x in new[] { 0, w - 1 }) { int i = y * w + x; if (!wall[i] && isDark(i)) { wall[i] = true; q.Enqueue(i); } }
        while (q.Count > 0) { int i = q.Dequeue(), x = i % w, y = i / w;
            foreach (int j in new[] { x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < deskY - 1 ? i + w : -1 })
                if (j >= 0 && !wall[j] && isDark(j)) { wall[j] = true; q.Enqueue(j); } }
        // keep = not wall. Opening (erode then dilate) drops thin glow wisps and specks of noise
        bool[] keep = new bool[w * h]; for (int i = 0; i < keep.Length; i++) keep[i] = !wall[i];
        Func<bool[], bool, bool[]> morph = (src, erode) => { bool[] o = new bool[w * h];
            for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { bool v = erode;
                for (int dy = -open; dy <= open && v == erode; dy++) for (int dx = -open; dx <= open; dx++) {
                    if (dx * dx + dy * dy > open * open) continue; int xx = x + dx, yy = y + dy;
                    bool s = (xx < 0 || yy < 0 || xx >= w || yy >= h) ? false : src[yy * w + xx];
                    if (erode && !s) { v = false; break; } if (!erode && s) { v = true; break; } }
                o[y * w + x] = v; } return o; };
        if (open > 0) keep = morph(morph(keep, true), false);
        for (int i = 0; i < keep.Length; i++) if (safe[i]) keep[i] = true;   // the opening must not nibble the body's edge either
        for (int y = deskY; y < h; y++) for (int x = 0; x < w; x++) keep[y * w + x] = true;
        // only what joins the cabinet and the desk survives: loose islands of glow are dropped
        bool[] seen = new bool[w * h]; var q2 = new System.Collections.Generic.Queue<int>();
        int seed = (h / 2) * w + w / 2; if (keep[seed]) { seen[seed] = true; q2.Enqueue(seed); }
        for (int x = 0; x < w; x++) { int i = (h - 1) * w + x; seen[i] = true; q2.Enqueue(i); }
        while (q2.Count > 0) { int i = q2.Dequeue(), x = i % w, y = i / w;
            foreach (int j in new[] { x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < h - 1 ? i + w : -1 })
                if (j >= 0 && !seen[j] && keep[j]) { seen[j] = true; q2.Enqueue(j); } }
        // and holes inside it (dark gaps in the carving the wall flood never reached) are already kept: keep = seen
        keep = seen;
        var mb = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        var md = mb.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb); byte[] mr = new byte[md.Stride * h];
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int o = y * md.Stride + 4 * x; byte v = keep[y * w + x] ? (byte)255 : (byte)0; mr[o] = v; mr[o + 1] = v; mr[o + 2] = v; mr[o + 3] = 255; }
        Marshal.Copy(mr, 0, md.Scan0, mr.Length); mb.UnlockBits(md); return mb;
    }
    // unsharp mask inside one rectangle: out = in + amount * (in - blur3x3(in))
    public static void Sharpen(Bitmap bm, Rectangle r, float amount) {
        r.Intersect(new Rectangle(1, 1, bm.Width - 2, bm.Height - 2)); if (r.Width <= 0 || r.Height <= 0) return;
        float[] R, G, B; byte[] raw; BitmapData bd; Read(bm, out R, out G, out B, out raw, out bd); int w = bm.Width;
        float[][] ch = { R, G, B }; float[][] o = { (float[])R.Clone(), (float[])G.Clone(), (float[])B.Clone() };
        for (int c = 0; c < 3; c++) for (int y = r.Top; y < r.Bottom; y++) for (int x = r.Left; x < r.Right; x++) { int i = y * w + x; float[] a = ch[c];
            float bl = (4 * a[i] + 2 * (a[i - 1] + a[i + 1] + a[i - w] + a[i + w]) + a[i - w - 1] + a[i - w + 1] + a[i + w - 1] + a[i + w + 1]) / 16f;
            o[c][i] = a[i] + amount * (a[i] - bl); }
        Write(bm, o[0], o[1], o[2], raw, bd);
    }
    // fill the masked (white) pixels from their surroundings: membrane diffusion, then grain matched to the ring around
    public static void Inpaint(Bitmap bm, Bitmap mask, int iterations, int gx, int gy, float grain) {
        int w = bm.Width, h = bm.Height; float[] R, G, B; byte[] raw; BitmapData bd; Read(bm, out R, out G, out B, out raw, out bd);
        bool[] m = new bool[w * h]; int mx0 = w, my0 = h, mx1 = 0, my1 = 0;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) if (mask.GetPixel(x, y).R > 127) { m[y * w + x] = true; mx0 = Math.Min(mx0, x); my0 = Math.Min(my0, y); mx1 = Math.Max(mx1, x); my1 = Math.Max(my1, y); }
        if (mx1 < mx0) { bm.UnlockBits(bd); return; }
        float[][] ch = { R, G, B };
        foreach (var c in ch) for (int it = 0; it < iterations; it++)
            for (int y = Math.Max(1, my0); y <= Math.Min(h - 2, my1); y++) for (int x = Math.Max(1, mx0); x <= Math.Min(w - 2, mx1); x++) { int i = y * w + x;
                if (m[i]) c[i] = 0.25f * (c[i - 1] + c[i + 1] + c[i - w] + c[i + w]); }
        // grain: the high-pass of a band just outside the mask, copied in at a fixed offset
        var rnd = new Random(7); float[] Lr = new float[w * h]; for (int i = 0; i < Lr.Length; i++) Lr[i] = 0.299f * R[i] + 0.587f * G[i] + 0.114f * B[i];
        float[] Lb = Blur(Lr, w, h, 2);
        for (int y = my0; y <= my1; y++) for (int x = mx0; x <= mx1; x++) { int i = y * w + x; if (!m[i]) continue;
            int sx = x + gx, sy = y + gy; if (sx < 0 || sy < 0 || sx >= w || sy >= h) continue; int j = sy * w + sx; if (m[j]) continue;
            float hp = (Lr[j] - Lb[j]) * grain; R[i] += hp; G[i] += hp; B[i] += hp; }
        Write(bm, R, G, B, raw, bd);
    }
}
'@

# ================= composite: render + finishing + baked lettering =================
$raw = [System.Drawing.Image]::FromFile($Art)
$comp = New-Object System.Drawing.Bitmap(1024, 1024, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($comp); $g.DrawImage($raw, 0, 0, 1024, 1024); $raw.Dispose(); $g.Dispose()
# the standing quill: what is left of it inside the crop (lower feather and nib) is painted out
if ($Quill -eq 'remove') {
    # measured on a 20px grid at 2.5x: feather 912..944 x 760..862, shaft (936,836) to the nib (884,914), its shadow on the paper
    function QuillMask($polys) {
        $qm = New-Object System.Drawing.Bitmap(1024, 1024); $mg = [System.Drawing.Graphics]::FromImage($qm); $mg.Clear([System.Drawing.Color]::Black); $mg.SmoothingMode = 'AntiAlias'
        foreach ($p in $polys) { $mg.FillPolygon([System.Drawing.Brushes]::White, $p) }; $mg.Dispose(); $qm
    }
    # over the dark desk: smooth fill, faint grain from the dark background above (not from the cabinet foot beside it)
    $qm = QuillMask @(, @((Pt 946 756), (Pt 946 868), (Pt 930 870), (Pt 914 856), (Pt 910 800), (Pt 924 766)))
    [ArcaneFx]::Inpaint($comp, $qm, 700, 0, -60, 0.5); $qm.Dispose()
    # over the parchment: shaft, nib and shadow, with the paper's own writing texture brought in from the left
    $qm = QuillMask @(@((Pt 940 832), (Pt 924 830), (Pt 879 910), (Pt 889 922)), @((Pt 884 902), (Pt 946 894), (Pt 946 910), (Pt 886 916)))
    [ArcaneFx]::Inpaint($comp, $qm, 700, -46, 4, 0.9); $qm.Dispose()
}
# crystals (centre x, y, radius in source px): corner pair, right side, lower cluster, small pair, the two on the ball, foot gems
$Crystals = [float[]]@(148,172,40, 872,170,40, 861,462,44, 826,598,52, 783,352,20, 521,357,17, 521,818,25, 727,377,10, 727,592,10, 122,828,14, 905,828,14)
[ArcaneFx]::Finish($comp, $Crystals, [float[]]@(95, 80, 932, 865), $WoodSat, $WoodHue, $WoodContrast, $WoodGain, $Carve, $CrystalSat, $CrystalPop, $CrystalGlow)
$g = [System.Drawing.Graphics]::FromImage($comp)
$g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = $HQ

# a dark inlay with a thin gold rim, as the guide's plaques have, so gold lettering reads on the wood
function Inlay($x, $y, $w, $h) {
    $p = RRect $x $y $w $h ([Math]::Min(6, $h / 3))
    $gb = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.RectangleF($x, $y, $w, $h)), (Col 240 10 9 16), (Col 240 30 22 26), 90.0)
    $g.FillPath($gb, $p); $g.DrawPath((New-Object System.Drawing.Pen((Col 220 196 146 64), 1.4)), $p)
}
# lettering: a soft dark halo so it reads on anything, an optional coloured glow, then the face
function Letter($text, $size, $cx, $cy, $rgbTop, $rgbBot, [int]$style = 1, [double]$sx = 1.0, $glow = $null) {
    $fam = New-Object System.Drawing.FontFamily($Face)
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $p.AddString($text, $fam, $style, $size, (Pt 0 0), $sf)
    $m = New-Object System.Drawing.Drawing2D.Matrix; $m.Translate($cx, $cy); $m.Scale($sx, 1.0); $p.Transform($m)
    $bb = $p.GetBounds()
    for ($k = 5; $k -ge 1; $k--) { $pen = New-Object System.Drawing.Pen((Col ([int](34 + 10 * (5 - $k))) 4 2 8), (1.3 * $k)); $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p) }
    if ($glow) { for ($k = 4; $k -ge 1; $k--) { $pen = New-Object System.Drawing.Pen((Col ([int]($glow[0] / $k)) $glow[1] $glow[2] $glow[3]), (2.2 * $k)); $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p) } }
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.RectangleF($bb.X, ($bb.Y - 1), $bb.Width, ($bb.Height + 2))), (Col 255 $rgbTop[0] $rgbTop[1] $rgbTop[2]), (Col 255 $rgbBot[0] $rgbBot[1] $rgbBot[2]), 90.0)
    $g.FillPath($br, $p); $bb
}
# a four-pointed spark, the guide's ornament either side of the title
function Spark($cx, $cy, $r, $rgb) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddPolygon(@((Pt $cx ($cy - $r)), (Pt ($cx + 0.22 * $r) ($cy - 0.22 * $r)), (Pt ($cx + $r) $cy), (Pt ($cx + 0.22 * $r) ($cy + 0.22 * $r)), (Pt $cx ($cy + $r)), (Pt ($cx - 0.22 * $r) ($cy + 0.22 * $r)), (Pt ($cx - $r) $cy), (Pt ($cx - 0.22 * $r) ($cy - 0.22 * $r))))
    for ($k = 3; $k -ge 1; $k--) { $g.DrawPath((New-Object System.Drawing.Pen((Col (40 * (4 - $k)) 255 170 60), (2 * $k))), $p) }
    $g.FillPath((New-Object System.Drawing.SolidBrush((Col 255 $rgb[0] $rgb[1] $rgb[2]))), $p)
}
$Gold = 255, 230, 160; $GoldLo = 218, 158, 74; $Cream = 240, 232, 214; $Lav = 232, 226, 246; $LavLo = 200, 192, 226

# title plaque (guide: gold caps on a dark plaque, about 22px)
# engraved script: letters cut into the plaque and filled with glittering gold, a few stars catching the light
function EngravedTitle($text, $face, $size, $cx, $cy, $weight) {
    $fam = New-Object System.Drawing.FontFamily($face)
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $p.AddString($text, $fam, 0, $size, (Pt 0 0), $sf)
    $m = New-Object System.Drawing.Drawing2D.Matrix; $m.Translate($cx, $cy); $p.Transform($m)
    $bb = $p.GetBounds()
    $thick = { param($path, $brush) $g.FillPath($brush, $path); $pen = New-Object System.Drawing.Pen($brush, $weight); $pen.LineJoin = 'Round'; $g.DrawPath($pen, $path) }
    # warm glow behind, kept tight (a wide 4-ring glow read as a smudge once Windows scaled the window up),
    # then the cut: a fine dark lip on the upper left, a fine light lip on the lower right, and a dark keyline for a crisp edge
    for ($k = 2; $k -ge 1; $k--) { $pen = New-Object System.Drawing.Pen((Col ([int](34 / $k)) 255 170 60), (1.8 * $k + $weight)); $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p) }
    $sh = $p.Clone(); $mm = New-Object System.Drawing.Drawing2D.Matrix; $mm.Translate(-0.7, -0.7); $sh.Transform($mm); & $thick $sh (New-Object System.Drawing.SolidBrush((Col 255 6 3 2)))
    $hl = $p.Clone(); $mm = New-Object System.Drawing.Drawing2D.Matrix; $mm.Translate(0.6, 0.6); $hl.Transform($mm); & $thick $hl (New-Object System.Drawing.SolidBrush((Col 170 255 236 180)))
    $kl = New-Object System.Drawing.Pen((Col 210 40 20 4), ($weight + 1.0)); $kl.LineJoin = 'Round'; $g.DrawPath($kl, $p)
    # the gold inlay: bright at the top of each letter, deeper below
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.RectangleF($bb.X, ($bb.Y - 1), $bb.Width, ($bb.Height + 2))), (Col 255 255 226 150), (Col 255 176 118 44), 90.0)
    & $thick $p $br
    # glitter: specks clipped to the letters, mostly bright, some dark for depth
    $fat = $p.Clone(); $fat.Widen((New-Object System.Drawing.Pen([System.Drawing.Color]::Black, $weight))); $g.SetClip($p); $g.SetClip($fat, 'Union')
    $rnd = New-Object System.Random(11)
    for ($i = 0; $i -lt [int]($bb.Width * $bb.Height / 11); $i++) {   # /6 was dense enough to blur the strokes into noise
        $x = $bb.X + $rnd.NextDouble() * $bb.Width; $y = $bb.Y + $rnd.NextDouble() * $bb.Height
        $c = if ($rnd.NextDouble() -lt 0.72) { Col ([int](110 + 145 * $rnd.NextDouble())) 255 248 220 } else { Col ([int](60 + 80 * $rnd.NextDouble())) 90 50 10 }
        $g.FillRectangle((New-Object System.Drawing.SolidBrush($c)), [single]$x, [single]$y, [single]0.9, [single]0.9)
    }
    $g.ResetClip()
    # twinkles: thin four-pointed stars on the strokes, with a soft halo
    $placed = 0; $tries = 0
    while ($placed -lt 7 -and $tries -lt 4000) { $tries++
        $x = $bb.X + $rnd.NextDouble() * $bb.Width; $y = $bb.Y + $rnd.NextDouble() * $bb.Height
        if (-not $p.IsVisible([single]$x, [single]$y)) { continue }
        $r = 4 + 4 * $rnd.NextDouble()
        for ($k = 3; $k -ge 1; $k--) { $g.FillEllipse((New-Object System.Drawing.SolidBrush((Col (30 * (4 - $k)) 255 240 200))), ($x - $k * 1.4), ($y - $k * 1.4), ($k * 2.8), ($k * 2.8)) }
        $star = New-Object System.Drawing.Drawing2D.GraphicsPath
        $star.AddPolygon(@((Pt $x ($y - $r)), (Pt ($x + 0.12 * $r) ($y - 0.12 * $r)), (Pt ($x + $r) $y), (Pt ($x + 0.12 * $r) ($y + 0.12 * $r)), (Pt $x ($y + $r)), (Pt ($x - 0.12 * $r) ($y + 0.12 * $r)), (Pt ($x - $r) $y), (Pt ($x - 0.12 * $r) ($y - 0.12 * $r))))
        $g.FillPath((New-Object System.Drawing.SolidBrush((Col 255 255 252 236))), $star); $placed++
    }
    $bb
}
# a rune at each end, glowing ice-blue like the cabinet's own
function RuneEnd($cx, $cy, $size) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $p.AddString($TitleRune, (New-Object System.Drawing.FontFamily('Segoe UI Historic')), 0, $size, (Pt $cx $cy), $sf)
    for ($k = 4; $k -ge 1; $k--) { $pen = New-Object System.Drawing.Pen((Col ([int](90 / $k)) 110 190 255), (2.2 * $k)); $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p) }
    $g.FillPath((New-Object System.Drawing.SolidBrush((Col 255 200 236 255))), $p)
}
Inlay $TitleBox[0] $TitleBox[1] $TitleBox[2] $TitleBox[3]
$TitleCX = $TitleBox[0] + $TitleBox[2] / 2; $TitleCY = $TitleBox[1] + $TitleBox[3] / 2
if ($TitleFont) {
    EngravedTitle $TitleText $TitleFont $TitleSize $TitleCX ($TitleCY + 1) $TitleWeight | Out-Null
} else {
    Letter 'RADIO SURE  -  ARCANE BROADCAST' 20 $TitleCX ($TitleCY + 0.5) $Gold $GoldLo 1 0.92 @(40, 255, 170, 60) | Out-Null   # glow 70 smudged once scaled
}
if ($TitleEnds -eq 'rune') { RuneEnd ($TitleBox[0] + 18) $TitleCY 22; RuneEnd ($TitleBox[0] + $TitleBox[2] - 18) $TitleCY 22 }
else { Spark ($TitleBox[0] + 16) $TitleCY 7 $Gold; Spark ($TitleBox[0] + $TitleBox[2] - 16) $TitleCY 7 $Gold }
# the sky: two labels in the guide's pale lavender, the live text goes beneath each
Letter 'Station Name:' $LabelSize 512 196 $Lav $LavLo 0 1.0 | Out-Null
Letter 'Now Playing:' $LabelSize 512 264 $Lav $LavLo 0 1.0 | Out-Null
# panel headers on the wood plaques
Inlay 172 359 192 21; Letter 'WIZARDRY CONFIG' $HeaderSize 268 369.5 $Gold $GoldLo 1 0.96 | Out-Null
Inlay 172 583 192 20; Letter 'ARCANE CHANNELS' $HeaderSize 268 593 $Gold $GoldLo 1 0.96 | Out-Null
Letter 'THE AETHER' $HeaderSize 733 414 $Gold $GoldLo 1 0.96 | Out-Null
# top slot of the config panel: a caption for the search box under it
Letter 'SCRY FOR A STATION' $CaptionSize 266 407 (214, 186, 120) (180, 140, 80) 1 0.98 | Out-Null
# transport legends (guide: small cream caps under the buttons)
foreach ($t in @(@('PREV', 661), @('PLAY', 728), @('NEXT', 795), @('REC', 852))) { Letter $t[0] $LegendSize $t[1] 741 $Cream (214, 200, 176) 1 1.0 | Out-Null }
$g.Dispose()
if ($SaveComposite) { $comp.Save($SaveComposite, [System.Drawing.Imaging.ImageFormat]::Png) }

# ================= layout (source px) =================
# button discs measured on the render at 5x: centre and the radius of the enamel inside the bezel
$Disc = [ordered]@{
    Back = 661, 703, 19;  Play = 728, 701, 24;  Next = 795, 703, 18;  Rec = 852, 703, 18
    Exit = 419, 639, 14;  Mute = 627, 640, 15;  Favorites = 418, 778, 14; Options = 627, 778, 14
    Expand = 420, 370, 15; Minimize = 823, 193, 16; OnTop = 200, 191, 16
}
$KeyPad = 1.4     # key image = disc diameter x this: room for the hover ring on the bezel
function KeyRect($d) { $r = $d[2] + 1; $s = 2 * $r * $KeyPad; @(($d[0] - $s / 2), ($d[1] - $s / 2), $s, $s) }
$Keys = [ordered]@{}; foreach ($k in $Disc.Keys) { $Keys[$k] = KeyRect $Disc[$k] }
$Text = [ordered]@{
    RotatedInfo = @(228, 211, 568, 32)    # station name, large pale gold (guide ~24px)
    SongTitle   = @(228, 279, 568, 34)    # now playing, gold
    Filter      = @(172, 434, 188, 21)    # second slot
    FoundNumber = @(172, 470, 188, 22)    # third slot
    Sources     = @(660, 438, 148, 22)    # the three bars of the round panel
    Status      = @(660, 473, 148, 22)    # +4: RadioSure sets this text high in its box; the bar runs 463..497
    BufferInfo  = @(660, 509, 148, 22)    # +8: the lowest bar is the wider strip, 498..530
    List        = @(167, 612, 205, 172)   # the big dark panel
    Spectrum    = @(444, 432, 154, 98)    # across the crystal ball
    Volume      = @(653, 637, 158, 22)    # the long slot over the transport row
}
$Knob = 521, 704, 63, 73     # the brass knob: centre, inner and outer radius of the level arc (for Knob.ps1)

$CropR = if ($Quill -eq 'keep') { 990 } else { 936 }       # right edge: just past the cabinet drops the standing quill
$Crop  = @{ X0 = 40; Y0 = $CropTop; W = ($CropR - 40); H = ($CropBottom - $CropTop) }   # expanded: cabinet, candle flame, dragon
$CropC = @{ X0 = 92; Y0 = 62; W = 842;  H = ($CropCBottom - 62) }   # collapsed: the cabinet (and, if the bottom allows, the dragon)

$Pal = @{
    Title = '255,246,226,170'; Song = '255,240,192,96'; Read = '255,196,228,255'; Dim = '255,214,182,112'
    Text = '255,234,224,204'; Hi = '255,70,46,120'; HiText = '255,255,242,206'; FilterBk = '255,14,13,20'
    BarTop = '235,255,228,150'; BarBot = '50,255,168,60'
}

# ================= build =================
if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }
New-Item -ItemType Directory -Force $Stage | Out-Null
foreach ($f in 'FilterLabel.png', 'FilterLabel-hot.png', 'FilterLabel-pressed.png') { Copy-Item "$Base\$f" $Stage }

function Render($crop, $s, $file) {
    $w = [int][Math]::Round($crop.W * $s); $h = [int][Math]::Round($crop.H * $s)
    $b = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $q = [System.Drawing.Graphics]::FromImage($b); $q.InterpolationMode = $HQ; $q.PixelOffsetMode = 'HighQuality'
    $q.DrawImage($comp, (New-Object System.Drawing.Rectangle(0, 0, $w, $h)), $crop.X0, $crop.Y0, $crop.W, $crop.H, 'Pixel'); $q.Dispose()
    # sharpen the title plaque at its final size, ahead of Windows' display scaling which softens it again
    if ($TitleSharpen -gt 0) {
        $tr = New-Object System.Drawing.Rectangle([int](($TitleBox[0] - $crop.X0) * $s), [int](($TitleBox[1] - $crop.Y0) * $s), [int]($TitleBox[2] * $s), [int]($TitleBox[3] * $s))
        [ArcaneFx]::Sharpen($b, $tr, [single]$TitleSharpen)
    }
    for ($x = 0; $x -lt $w; $x++) { foreach ($y in 0, ($h - 1)) { $c = $b.GetPixel($x, $y); $b.SetPixel($x, $y, (Col 255 $c.R $c.G $c.B)) } }
    for ($y = 0; $y -lt $h; $y++) { foreach ($x in 0, ($w - 1)) { $c = $b.GetPixel($x, $y); $b.SetPixel($x, $y, (Col 255 $c.R $c.G $c.B)) } }
    $b.Save("$Stage\$file", [System.Drawing.Imaging.ImageFormat]::Png); $b
}
$b1 = Render $Crop $Scale 'bg1.png'; $w1 = $b1.Width; $h1 = $b1.Height
$b2 = Render $CropC $ScaleC 'bg2.png'; $cw = $b2.Width; $ch = $b2.Height
$pw = 360; $ph = [int][Math]::Round($pw * $h1 / $w1)
$pv = New-Object System.Drawing.Bitmap($pw, $ph); $q = [System.Drawing.Graphics]::FromImage($pv); $q.InterpolationMode = $HQ
$q.DrawImage($b1, 0, 0, $pw, $ph); $q.Dispose(); $pv.Save("$Stage\SkinPreview.png", [System.Drawing.Imaging.ImageFormat]::Png); $pv.Dispose()
$b1.Dispose(); $b2.Dispose()
if ($Shape) {
    # the solid body of the cabinet, inside its carved rim (source px): never cut, whatever its shading
    $pm = New-Object System.Drawing.Bitmap(1024, 1024); $pg = [System.Drawing.Graphics]::FromImage($pm); $pg.Clear([System.Drawing.Color]::Black)
    $pg.FillPolygon([System.Drawing.Brushes]::White, @((Pt 135 150), (Pt 895 150), (Pt 900 840), (Pt 120 840))); $pg.Dispose()
    $om = [ArcaneFx]::Outline($comp, $pm, $ShapeDark, $ShapeDeskY, 3); $pm.Dispose()
    foreach ($m in @(@($Crop, $Scale, 'shape1.png', $w1, $h1), @($CropC, $ScaleC, 'shape2.png', $cw, $ch))) {
        $c = $m[0]; $mb = New-Object System.Drawing.Bitmap($m[3], $m[4], [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $q = [System.Drawing.Graphics]::FromImage($mb); $q.InterpolationMode = 'HighQualityBilinear'; $q.PixelOffsetMode = 'HighQuality'
        $q.DrawImage($om, (New-Object System.Drawing.Rectangle(0, 0, $m[3], $m[4])), $c.X0, $c.Y0, $c.W, $c.H, 'Pixel'); $q.Dispose()
        $mb.Save("$Stage\$($m[2])", [System.Drawing.Imaging.ImageFormat]::Png); $mb.Dispose()
    }
    $om.Dispose()
}
$comp.Dispose()

function ToWin($crop, $s, $r) {
    @([int][Math]::Round(($r[0] - $crop.X0) * $s), [int][Math]::Round(($r[1] - $crop.Y0) * $s),
      [int][Math]::Round($r[2] * $s), [int][Math]::Round($r[3] * $s))
}
# the brass knob becomes a real volume knob where Knob.ps1 runs (expanded window only)
$kc = ToWin $Crop $Scale @($Knob[0], $Knob[1], $Knob[2], $Knob[3])
[IO.File]::WriteAllText("$Stage\knob.txt", ("{0} {1} {2} {3} {4} {5}" -f $w1, $h1, $kc[0], $kc[1], [int]($Knob[2] * $Scale), [int]($Knob[3] * $Scale)))

# ================= key art (256x256, drawn) =================
# Every button sits on one of the render's enamel discs, whose painted icons do not match RadioSure's
# functions, so each key repaints its disc (opaque inside, clear outside) and draws its own glyph:
# ice-blue on the navy rune buttons, cream on the gunmetal transport, as the render has them.
function Glyph($q, $kind, $cx, $cy, $s, $brush) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    switch ($kind) {
        'play'  { $path.AddPolygon(@((Pt ($cx - 0.34 * $s) ($cy - 0.5 * $s)), (Pt ($cx + 0.5 * $s) $cy), (Pt ($cx - 0.34 * $s) ($cy + 0.5 * $s)))) }
        'stop'  { $path.AddRectangle((New-Object System.Drawing.RectangleF(($cx - 0.4 * $s), ($cy - 0.4 * $s), (0.8 * $s), (0.8 * $s)))) }
        'rec'   { $path.AddEllipse(($cx - 0.42 * $s), ($cy - 0.42 * $s), (0.84 * $s), (0.84 * $s)) }
        'back'  { $path.AddRectangle((New-Object System.Drawing.RectangleF(($cx - 0.5 * $s), ($cy - 0.45 * $s), (0.16 * $s), (0.9 * $s))))
                  $path.AddPolygon(@((Pt ($cx + 0.5 * $s) ($cy - 0.45 * $s)), (Pt ($cx - 0.3 * $s) $cy), (Pt ($cx + 0.5 * $s) ($cy + 0.45 * $s)))) }
        'next'  { $path.AddRectangle((New-Object System.Drawing.RectangleF(($cx + 0.34 * $s), ($cy - 0.45 * $s), (0.16 * $s), (0.9 * $s))))
                  $path.AddPolygon(@((Pt ($cx - 0.5 * $s) ($cy - 0.45 * $s)), (Pt ($cx + 0.3 * $s) $cy), (Pt ($cx - 0.5 * $s) ($cy + 0.45 * $s)))) }
        { $_ -in 'mute', 'muted' } {
                  $path.AddPolygon(@((Pt ($cx - 0.5 * $s) ($cy - 0.18 * $s)), (Pt ($cx - 0.25 * $s) ($cy - 0.18 * $s)), (Pt ($cx + 0.08 * $s) ($cy - 0.5 * $s)), (Pt ($cx + 0.08 * $s) ($cy + 0.5 * $s)), (Pt ($cx - 0.25 * $s) ($cy + 0.18 * $s)), (Pt ($cx - 0.5 * $s) ($cy + 0.18 * $s)))) }
        'minus' { $path.AddRectangle((New-Object System.Drawing.RectangleF(($cx - 0.45 * $s), ($cy - 0.1 * $s), (0.9 * $s), (0.2 * $s)))) }
        'pin'   { $path.AddEllipse(($cx - 0.22 * $s), ($cy - 0.5 * $s), (0.44 * $s), (0.44 * $s)); $path.AddRectangle((New-Object System.Drawing.RectangleF(($cx - 0.06 * $s), ($cy - 0.1 * $s), (0.12 * $s), (0.6 * $s)))) }
        'heart' { $path.AddArc(($cx - 0.5 * $s), ($cy - 0.45 * $s), (0.52 * $s), (0.52 * $s), 150, 210); $path.AddArc(($cx - 0.02 * $s), ($cy - 0.45 * $s), (0.52 * $s), (0.52 * $s), 180, 210); $path.AddLine(($cx + 0.46 * $s), ($cy - 0.02 * $s), $cx, ($cy + 0.5 * $s)); $path.CloseFigure() }
        'cog'   { for ($i = 0; $i -lt 8; $i++) { $mm = New-Object System.Drawing.Drawing2D.Matrix; $mm.RotateAt(45 * $i, (Pt $cx $cy))
                      $t = New-Object System.Drawing.Drawing2D.GraphicsPath; $t.AddRectangle((New-Object System.Drawing.RectangleF(($cx - 0.12 * $s), ($cy - 0.52 * $s), (0.24 * $s), (0.3 * $s)))); $t.Transform($mm); $path.AddPath($t, $false) } }
    }
    $path.FillMode = 'Winding'; $q.FillPath($brush, $path)
    if ($kind -eq 'cog') { $pen = New-Object System.Drawing.Pen($brush, (0.2 * $s)); $q.DrawEllipse($pen, ($cx - 0.28 * $s), ($cy - 0.28 * $s), (0.56 * $s), (0.56 * $s)) }
    if ($kind -in 'mute', 'muted') { $pen = New-Object System.Drawing.Pen($brush, (0.1 * $s)); $pen.StartCap = 'Round'; $pen.EndCap = 'Round' }
    if ($kind -eq 'mute') { $q.DrawArc($pen, ($cx - 0.1 * $s), ($cy - 0.3 * $s), (0.5 * $s), (0.6 * $s), -50, 100) }
    if ($kind -eq 'muted') { $pen.Width = 0.13 * $s
        $q.DrawLine($pen, ($cx + 0.22 * $s), ($cy - 0.22 * $s), ($cx + 0.52 * $s), ($cy + 0.22 * $s)); $q.DrawLine($pen, ($cx + 0.52 * $s), ($cy - 0.22 * $s), ($cx + 0.22 * $s), ($cy + 0.22 * $s)) }
    if ($kind -eq 'chev') { $pen = New-Object System.Drawing.Pen($brush, (0.16 * $s)); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'
        $q.DrawLines($pen, @((Pt ($cx - 0.4 * $s) ($cy - 0.18 * $s)), (Pt $cx ($cy + 0.22 * $s)), (Pt ($cx + 0.4 * $s) ($cy - 0.18 * $s)))) }
    if ($kind -eq 'power') { $pen = New-Object System.Drawing.Pen($brush, (0.14 * $s)); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
        $q.DrawArc($pen, ($cx - 0.4 * $s), ($cy - 0.36 * $s), (0.8 * $s), (0.8 * $s), -60, 300); $q.DrawLine($pen, $cx, ($cy - 0.5 * $s), $cx, ($cy - 0.02 * $s)) }
}
function Save256($b, $name) { $b.Save("$Stage\$name.png", [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose() }
function New256 { $b = New-Object System.Drawing.Bitmap(256, 256, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $q = [System.Drawing.Graphics]::FromImage($b); $q.SmoothingMode = 'AntiAlias'; $q.Clear([System.Drawing.Color]::Transparent); @($b, $q) }
$DR = 128 / $KeyPad   # disc radius inside the 256 image
# the enamel: radial gradient, lit from the top left, feathered at the rim into the bezel
function Enamel($q, $face, $pressed) {
    $lite = $face[0]; $dark = $face[1]
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $p.AddEllipse((128 - $DR), (128 - $DR), (2 * $DR), (2 * $DR))
    $pg = New-Object System.Drawing.Drawing2D.PathGradientBrush($p)
    $pg.CenterPoint = if ($pressed) { Pt 128 134 } else { Pt 112 106 }
    $f = if ($pressed) { 0.8 } else { 1.0 }
    $pg.CenterColor = Col 255 ([int]($lite[0] * $f)) ([int]($lite[1] * $f)) ([int]($lite[2] * $f))
    $pg.SurroundColors = @((Col 255 $dark[0] $dark[1] $dark[2])); $q.FillPath($pg, $p)
    # dark inner shadow under the bezel
    for ($i = 0; $i -lt 6; $i++) { $rr = $DR - $i; $q.DrawEllipse((New-Object System.Drawing.Pen((Col (70 - 11 * $i) 0 0 6), 1.5)), (128 - $rr), (128 - $rr), (2 * $rr), (2 * $rr)) }
    if (-not $pressed) { $q.DrawArc((New-Object System.Drawing.Pen((Col 70 255 255 255), 3)), (128 - $DR + 10), (128 - $DR + 10), (2 * $DR - 20), (2 * $DR - 20), 200, 70) }
}
function Ring($q, $rgb, $peak) {
    for ($i = 0; $i -lt 30; $i++) { $rr = $DR + 2 + $i; $t = 1 - [Math]::Abs($i - 9) / 21.0; if ($t -le 0) { continue }
        $q.DrawEllipse((New-Object System.Drawing.Pen((Col ([int]($peak * $t)) $rgb[0] $rgb[1] $rgb[2]), 1.6)), (128 - $rr), (128 - $rr), (2 * $rr), (2 * $rr)) }
}
function Lit($q, $kind, $size, $dy, $core, $glowRgb, $glowA) {
    for ($k = 4; $k -ge 1; $k--) {
        $mm = New-Object System.Drawing.Drawing2D.Matrix; $sc = 1 + 0.08 * $k; $mm.Translate(128, (128 + $dy)); $mm.Scale($sc, $sc); $mm.Translate(-128, -(128 + $dy))
        $q.Transform = $mm; Glyph $q $kind 128 (128 + $dy) $size (New-Object System.Drawing.SolidBrush((Col ([int]($glowA / (1 + $k))) $glowRgb[0] $glowRgb[1] $glowRgb[2])))
    }
    $q.ResetTransform(); Glyph $q $kind 128 (128 + $dy) $size (New-Object System.Drawing.SolidBrush($core))
}
$Navy = @(@(46, 98, 150), @(10, 26, 52)); $Gun = @(92, 100, 116), @(26, 30, 42); $PlayFace = @(44, 104, 168), @(8, 26, 56)
$Ice = 150, 214, 255; $IceCore = 210, 240, 255; $CreamG = 255, 226, 160; $Amber = 255, 170, 60; $Red = 255, 80, 60
function Key($name, $kind, $face, $glow, $core, $size, $lit) {
    $c0 = if ($lit) { Col 255 $glow[0] $glow[1] $glow[2] } else { Col 255 $core[0] $core[1] $core[2] }
    $b, $q = New256; Enamel $q $face $false; if ($lit) { Ring $q $glow 190 }; Lit $q $kind $size 0 $c0 $glow 120; $q.Dispose(); Save256 $b $name
    $b, $q = New256; Enamel $q $face $false; Ring $q $glow 255; Lit $q $kind ($size * 1.06) 0 (Col 255 255 252 240) $glow 200; $q.Dispose(); Save256 $b "$name-hot"
    $b, $q = New256; Enamel $q $face $true; Ring $q $glow 150; Lit $q $kind ($size * 0.95) 4 $c0 $glow 150; $q.Dispose(); Save256 $b "$name-pressed"
}
# transport: cream glyphs on gunmetal, Play larger on blue, as painted
Key 'Back' 'back' $Gun $Amber $CreamG 82 $false;   Key 'Next' 'next' $Gun $Amber $CreamG 82 $false
Key 'Rec' 'rec' $Gun $Red $CreamG 70 $false;       Key 'Rec-2' 'rec' $Gun $Red $CreamG 70 $true
Key 'Play' 'play' $PlayFace $Ice $IceCore 84 $false; Key 'Play-2' 'stop' $PlayFace $Ice $IceCore 72 $true
# rune buttons: ice-blue glyphs on navy
Key 'Exit' 'power' $Navy $Ice $IceCore 104 $false;  Key 'Mute' 'mute' $Navy $Ice $IceCore 96 $false
Key 'Mute-2' 'muted' $Navy $Red $IceCore 96 $true;  Key 'Favorites' 'heart' $Navy $Ice $IceCore 100 $false
Key 'Options' 'cog' $Navy $Ice $IceCore 108 $false; Key 'Expand' 'chev' $Navy $Ice $IceCore 104 $false
Key 'Minimize' 'minus' $Navy $Ice $IceCore 104 $false
Key 'OnTop' 'pin' $Navy $Ice $IceCore 100 $false;   Key 'OnTop-2' 'pin' $Navy $Ice $IceCore 100 $true

# volume: a faint lit groove in the slot, and a violet crystal for the thumb
$b = New-Object System.Drawing.Bitmap(200, 20, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$q = [System.Drawing.Graphics]::FromImage($b); $q.SmoothingMode = 'AntiAlias'; $q.Clear([System.Drawing.Color]::Transparent)
$q.FillRectangle((New-Object System.Drawing.SolidBrush((Col 200 4 6 14))), 4, 8, 192, 4)
$q.FillRectangle((New-Object System.Drawing.SolidBrush((Col 150 120 190 255))), 6, 9.5, 188, 1)
$q.Dispose(); $b.Save("$Stage\VolumeChannel.png", [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
foreach ($st in @(@('VolumeThumb', 0), @('VolumeThumbHot', 1))) {
    $b = New-Object System.Drawing.Bitmap(64, 64, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $q = [System.Drawing.Graphics]::FromImage($b); $q.SmoothingMode = 'AntiAlias'; $q.Clear([System.Drawing.Color]::Transparent)
    $gem = @((Pt 32 4), (Pt 52 24), (Pt 32 60), (Pt 12 24))
    $ga = if ($st[1]) { 140 } else { 70 }
    for ($k = 3; $k -ge 1; $k--) { $q.DrawPolygon((New-Object System.Drawing.Pen((Col ($ga / $k) 190 140 255), (3 * $k))), $gem) }
    $hi = if ($st[1]) { Col 255 236 214 255 } else { Col 255 200 170 255 }
    $gb = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(0, 0, 64, 64)), $hi, (Col 255 70 36 150), 70)
    $q.FillPolygon($gb, $gem)
    $q.FillPolygon((New-Object System.Drawing.SolidBrush((Col 110 255 255 255))), @((Pt 32 4), (Pt 52 24), (Pt 32 24)))
    $q.DrawPolygon((New-Object System.Drawing.Pen((Col 255 60 30 110), 1.5)), $gem)
    $q.Dispose(); $b.Save("$Stage\$($st[0]).png", [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}
# Sources is a button: bare at rest, a faint ice underline on hover
foreach ($st in @(@('Sources', 0), @('Sources-hot', 200), @('Sources-pressed', 130))) {
    $b = New-Object System.Drawing.Bitmap(210, 42, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $q = [System.Drawing.Graphics]::FromImage($b); $q.Clear([System.Drawing.Color]::Transparent)
    if ($st[1]) { $q.FillRectangle((New-Object System.Drawing.SolidBrush((Col $st[1] 150 214 255))), 20, 37, 170, 2) }
    $q.Dispose(); $b.Save("$Stage\$($st[0]).png", [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}

# ================= XML =================
function Set-Tag([ref]$xml, $el, $tag, $val) {
    $re = "(?s)(<$el>(?:(?!</$el>).)*?<$tag>)[^<]*(</$tag>)"
    if ([regex]::IsMatch($xml.Value, $re)) { $xml.Value = [regex]::Replace($xml.Value, $re, "`${1}$val`${2}", 1) }
    elseif ($xml.Value -match "<$el>") { $xml.Value = [regex]::Replace($xml.Value, "(<$el>)", "`${1}<$tag>$val</$tag>", 1) }
    else { throw "element $el missing" }
}
function Place([ref]$xml, $el, $r) { Set-Tag $xml $el 'x' $r[0]; Set-Tag $xml $el 'y' $r[1]; Set-Tag $xml $el 'width' $r[2]; Set-Tag $xml $el 'height' $r[3]; Set-Tag $xml $el 'visible' 1 }
$TextEls = 'RotatedInfo', 'SongTitle', 'Sources', 'Status', 'BufferInfo', 'FoundNumber'
function Style([ref]$xml) {
    Set-Tag $xml 'Window' 'text' $SkinName
    Set-Tag $xml 'Window' 'Background' 'bg1.png'
    Set-Tag $xml 'Window' 'Rounded' 0
    Set-Tag $xml 'Author' 'Name' "Claude - $SkinName, VisionFX and Nano Banana art"
    Set-Tag $xml 'RotatedInfo' 'TextColor' $Pal.Title; Set-Tag $xml 'SongTitle' 'TextColor' $Pal.Song
    foreach ($e in 'Sources', 'Status', 'BufferInfo') { Set-Tag $xml $e 'TextColor' $Pal.Read }
    Set-Tag $xml 'FoundNumber' 'TextColor' $Pal.Title   # bright gold: the format has no bold, so brightness carries the weight
    foreach ($e in $TextEls) { Set-Tag $xml $e 'BkColor' '0,0,0,0'; Set-Tag $xml $e 'GlowColor' '0,0,0,0'; Set-Tag $xml $e 'TextAlign' 0 }
    Set-Tag $xml 'Filter' 'TextColor' $Pal.Text; Set-Tag $xml 'Filter' 'BkColor' $Pal.FilterBk
    Set-Tag $xml 'List' 'TextColor' $Pal.Text; Set-Tag $xml 'List' 'HighLightColor' $Pal.Hi; Set-Tag $xml 'List' 'HighLightTextColor' $Pal.HiText
    Set-Tag $xml 'List' 'BkColor' '0,0,0,0'; Set-Tag $xml 'List' 'Transparent' 1
    Set-Tag $xml 'Spectrum' 'BarColorTop' $Pal.BarTop; Set-Tag $xml 'Spectrum' 'BarColorBottom' $Pal.BarBot
    foreach ($t in 'BkColorTop', 'BkColorBottom', 'BarLineColor') { Set-Tag $xml 'Spectrum' $t '0,0,0,0' }
    Set-Tag $xml 'Spectrum' 'Bars' 25; Set-Tag $xml 'Spectrum' 'GlassLevel' 0; Set-Tag $xml 'Spectrum' 'Frame' 0
    Set-Tag $xml 'BufferIndicator' 'visible' 0; Set-Tag $xml 'FilterLabel' 'visible' 0
}
$enc = New-Object System.Text.UTF8Encoding($false)
function Lay([ref]$xml, $crop, $s, $ts) {
    foreach ($k in $Keys.Keys) { Place $xml $k (ToWin $crop $s $Keys[$k]) }
    foreach ($k in $Text.Keys) {
        $r = ToWin $crop $s $Text[$k]
        if ($ts.ContainsKey($k)) {
            # a text box shorter than ~1.35x its size, or than 16px, renders NOTHING: grow it about its centre
            $need = [Math]::Max(16, [int][Math]::Ceiling(1.35 * $ts[$k]))
            if ($r[3] -lt $need) { $r[1] -= [int][Math]::Floor(($need - $r[3]) / 2); $r[3] = $need }
            Set-Tag $xml $k 'TextSize' $ts[$k]
        }
        if ($k -in 'Filter', 'Volume' -and $r[3] -lt 20) { $r[1] -= [int][Math]::Floor((20 - $r[3]) / 2); $r[3] = 20 }
        Place $xml $k $r
    }
}

$x1 = [IO.File]::ReadAllText("$Base\skin.rsn")
Set-Tag ([ref]$x1) 'Window' 'width' $w1; Set-Tag ([ref]$x1) 'Window' 'height' $h1
Lay ([ref]$x1) $Crop $Scale @{ RotatedInfo = $StationSize; SongTitle = $SongSize; Sources = $ReadoutSize; Status = $ReadoutSize; BufferInfo = $ReadoutSize; FoundNumber = $CountSize }
Set-Tag ([ref]$x1) 'Volume' 'ThumbSize' 18
Style ([ref]$x1)
[IO.File]::WriteAllText("$Stage\skin.rsn", $x1, $enc)

$x2 = [IO.File]::ReadAllText("$Base\skin2.rsn")
Set-Tag ([ref]$x2) 'Window' 'width' $cw; Set-Tag ([ref]$x2) 'Window' 'height' $ch
Lay ([ref]$x2) $CropC $ScaleC @{ RotatedInfo = 13; SongTitle = 13; Sources = 9; Status = 9; BufferInfo = 9; FoundNumber = 9 }
Set-Tag ([ref]$x2) 'Volume' 'ThumbSize' 14
Style ([ref]$x2)
Set-Tag ([ref]$x2) 'Window' 'Background' 'bg2.png'
foreach ($k in 'Filter', 'FoundNumber', 'List') { Set-Tag ([ref]$x2) $k 'visible' 0 }
[IO.File]::WriteAllText("$Stage\skin2.rsn", $x2, $enc)

# ---- validate: every visible element inside its window, no overlaps, no missing art, no empty tags ----
$bad = 0
foreach ($f in @(@('skin.rsn', $w1, $h1), @('skin2.rsn', $cw, $ch))) {
    [xml]$x = Get-Content "$Stage\$($f[0])" -Raw
    $els = @($x.XMLConfigSettings.ChildNodes | Where-Object { $_.visible -eq '1' -and $_.width })
    foreach ($e in $els) {
        $ex = [int]$e.x; $ey = [int]$e.y; $ew = [int]$e.width; $eh = [int]$e.height
        if ($ex -lt 0 -or $ey -lt 0 -or ($ex + $ew) -gt $f[1] -or ($ey + $eh) -gt $f[2]) { "OUT  $($f[0]) $($e.Name) $ex,$ey ${ew}x$eh"; $bad++ }
        foreach ($o in $els) {
            if ($o.Name -le $e.Name) { continue }
            $ox = [int]$o.x; $oy = [int]$o.y
            if ($ex -lt ($ox + [int]$o.width) -and $ox -lt ($ex + $ew) -and $ey -lt ($oy + [int]$o.height) -and $oy -lt ($ey + $eh)) { "OVER $($f[0]) $($e.Name) x $($o.Name)"; $bad++ }
        }
    }
    foreach ($e in $els) {
        if (-not $e.TextSize -or $e.Name -eq 'Filter') { continue }
        if ([int]$e.height -lt 15) { "SMALL $($f[0]) $($e.Name) is $($e.height)px tall: renders blank below 15"; $bad++ }
        if (-not $e.BkColor -or $e.BkColor -eq '-1') { "GREYBG $($f[0]) $($e.Name) has no BkColor"; $bad++ }
    }
    foreach ($n in $x.SelectNodes('//*[contains(text(), ".png")]')) { if (-not (Test-Path "$Stage\$($n.InnerText)")) { "MISSING $($n.InnerText)"; $bad++ } }
    foreach ($mt in [regex]::Matches((Get-Content "$Stage\$($f[0])" -Raw), '<(\w+)></\1>')) { "EMPTY $($f[0]) <$($mt.Groups[1].Value)>"; $bad++ }
    "{0}: {1} visible elements" -f $f[0], $els.Count
}
"expanded ${w1}x${h1}, collapsed ${cw}x${ch}; knob.txt: $(Get-Content "$Stage\knob.txt"); problems: $bad"

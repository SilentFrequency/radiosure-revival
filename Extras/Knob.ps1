# RadioSure Knob - turns a skin's painted volume knob into a real one.
# A skin that ships <Skin>.rsn\knob.txt gets a see-through overlay on its knob: drag round
# the knob or roll the mouse wheel over it to set the volume, and a lit arc on the ring shows
# the level, 0 at seven o'clock to 100 at five o'clock. It moves RadioSure's own volume slider
# (control 1006, range 0-100), so RadioSure stays in charge and remembers the level as usual.
# Reads RadioSure.xml; never writes anything of RadioSure's.
#
#   knob.txt, one line, in the EXPANDED window's own pixels:  width height cx cy rIn rOut
#   (the size tells the knob which state it belongs to; it hides in any other state)
#
#   Knob.ps1            launcher: start RadioSure (or attach), run the knob, exit with it
#   Knob.ps1 -Watch     watcher: wait for RadioSure however it is started. See Install-KnobWatch.ps1
#   Knob.ps1 -NoLaunch  attach to a running RadioSure only
param([switch]$Watch, [switch]$NoLaunch, [int]$SafetyMs = 5000)
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Log  = Join-Path $Root 'knob-log.txt'
function Log($m) { Add-Content -Path $Log -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $m) }
if ((Test-Path $Log) -and (Get-Item $Log).Length -gt 64KB) { Get-Content $Log -Tail 500 | Set-Content $Log -Encoding UTF8 }

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging;
using System.Runtime.InteropServices; using System.Windows.Forms;

public class KnobOverlay : Form {
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetDlgItem(IntPtr h, int id);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dstDC, ref POINT dst, ref SIZE size, IntPtr srcDC, ref POINT src, int key, ref BLEND blend, int flags);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; public POINT(int x, int y) { X = x; Y = y; } }
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int W, H; public SIZE(int w, int h) { W = w; H = h; } }
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct BLEND { public byte Op, Flags, Alpha, Format; }

    const double Start = 135, Sweep = 270;               // GDI+ degrees, clockwise from 3 o'clock: 7:30 round to 4:30
    static readonly Color Teal = Color.FromArgb(40, 200, 214);
    System.Diagnostics.Process proc; IntPtr rs = IntPtr.Zero; string root, xmlPath, log;
    string skin; DateTime xmlStamp; DateTime cfgStamp; string cfgPath;
    int cfgW, cfgH; float cx, cy, rIn, rOut; bool haveCfg;
    int vol = -1, half; bool dragging; DateTime showNumberUntil = DateTime.MinValue;
    Timer fast, slow; int lastX = int.MinValue, lastY = int.MinValue; bool lastNumber;

    public static void Run(int pid, string root, string log) {
        SetThreadDpiAwarenessContext((IntPtr)(-1));    // unaware, like RadioSure: same pixels, same DPI scaling
        var k = new KnobOverlay(); k.proc = System.Diagnostics.Process.GetProcessById(pid);
        k.root = root; k.xmlPath = System.IO.Path.Combine(root, "RadioSure.xml"); k.log = log;
        k.fast = new Timer(); k.fast.Interval = 50; k.fast.Tick += (a, b) => k.Tick(); k.fast.Start();
        k.slow = new Timer(); k.slow.Interval = 500; k.slow.Tick += (a, b) => k.ReadConfig(); k.slow.Start();
        k.ReadConfig(); k.Tick();
        Application.Run();
        k.fast.Dispose(); k.slow.Dispose(); k.proc.Dispose(); k.Dispose();
    }
    void Log(string m) { try { System.IO.File.AppendAllText(log, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + m + Environment.NewLine); } catch { } }

    protected override CreateParams CreateParams { get {
        var cp = base.CreateParams;
        cp.Style = unchecked((int)0x80000000);              // WS_POPUP
        cp.ExStyle = 0x80000 | 0x80 | 0x08000000;           // LAYERED | TOOLWINDOW | NOACTIVATE
        return cp; } }
    protected override bool ShowWithoutActivation { get { return true; } }

    // ---- which skin, and its knob ----
    void ReadConfig() {
        try {
            var st = System.IO.File.GetLastWriteTimeUtc(xmlPath);
            if (st != xmlStamp) {
                xmlStamp = st;
                var m = System.Text.RegularExpressions.Regex.Match(System.IO.File.ReadAllText(xmlPath), "<Skin>([^<]*)</Skin>");
                if (m.Success && m.Groups[1].Value != skin) { skin = m.Groups[1].Value; cfgStamp = DateTime.MinValue; Log("skin: " + skin); }
            }
        } catch { return; }
        if (skin == null) return;
        cfgPath = System.IO.Path.Combine(root, "Skins", skin + ".rsn", "knob.txt");
        if (!System.IO.File.Exists(cfgPath)) { if (haveCfg) Log("no knob for " + skin); haveCfg = false; return; }
        var cs = System.IO.File.GetLastWriteTimeUtc(cfgPath);
        if (cs == cfgStamp) return;
        cfgStamp = cs;
        try {
            var p = System.IO.File.ReadAllText(cfgPath).Trim().Split(new[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
            var ci = System.Globalization.CultureInfo.InvariantCulture;
            cfgW = int.Parse(p[0]); cfgH = int.Parse(p[1]);
            cx = float.Parse(p[2], ci); cy = float.Parse(p[3], ci); rIn = float.Parse(p[4], ci); rOut = float.Parse(p[5], ci);
            half = (int)Math.Ceiling(rOut + 14); haveCfg = true; lastX = int.MinValue;
            Log("knob for " + skin + ": " + cfgW + "x" + cfgH + " at " + cx + "," + cy + " r " + rIn + ".." + rOut);
        } catch (Exception e) { haveCfg = false; Log("bad knob.txt: " + e.Message); }
    }

    // ---- follow RadioSure ----
    // RadioSure replaces its main dialog at times (seen: a new handle after a skin re-pick), so never trust a
    // remembered handle or Process.MainWindowHandle: the skin window is the visible #32770 that owns slider 1006.
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetOwner(IntPtr h, int index, IntPtr owner);
    IntPtr FindSkinWindow() {
        IntPtr found = IntPtr.Zero; uint want = (uint)proc.Id;
        EnumWindows((h, l) => {
            uint pid; GetWindowThreadProcessId(h, out pid); if (pid != want) return true;
            var sb = new System.Text.StringBuilder(32); GetClassName(h, sb, 32);
            if (sb.ToString() == "#32770" && GetDlgItem(h, 1006) != IntPtr.Zero && IsWindowVisible(h)) { found = h; return false; }
            return true; }, IntPtr.Zero);
        return found;
    }
    DateTime lastError = DateTime.MinValue;
    void Tick() {
        try { TickCore(); }
        catch (Exception e) { if ((DateTime.Now - lastError).TotalSeconds > 30) { lastError = DateTime.Now; Log("error: " + e.ToString().Replace(Environment.NewLine, " | ")); } }
    }
    void HideRing() { if (IsHandleCreated && IsWindowVisible(Handle)) ShowWindow(Handle, 0); }
    void TickCore() {
        if (proc.HasExited) { fast.Stop(); slow.Stop(); HideRing(); Application.ExitThread(); return; }
        if (rs == IntPtr.Zero || !IsWindow(rs) || !IsWindowVisible(rs)) {
            var h = FindSkinWindow();
            if (h == IntPtr.Zero) { HideRing(); return; }
            if (h != rs) {
                rs = h; if (!IsHandleCreated) CreateHandle();
                SetOwner(Handle, -8, rs);                       // GWLP_HWNDPARENT: owned by RadioSure, so it rides just above it
                lastX = int.MinValue; Log("following RadioSure window " + rs);
            }
        }
        RECT r; GetWindowRect(rs, out r);
        bool want = haveCfg && !IsIconic(rs) && (r.R - r.L) == cfgW && (r.B - r.T) == cfgH;
        if (!want) { HideRing(); return; }
        int v = (int)SendMessage(GetDlgItem(rs, 1006), 0x400, IntPtr.Zero, IntPtr.Zero);   // TBM_GETPOS: mute, hotkeys and the stick all show here
        bool number = DateTime.Now < showNumberUntil || dragging;
        int x = r.L + (int)Math.Round(cx) - half, y = r.T + (int)Math.Round(cy) - half;
        bool visible = IsWindowVisible(Handle);
        if (v != vol || x != lastX || y != lastY || number != lastNumber || !visible) {
            vol = v; lastX = x; lastY = y; lastNumber = number;
            DrawRing(x, y, number);
            if (!visible) SetWindowPos(Handle, IntPtr.Zero, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010 | 0x0040 | 0x0004);   // NOSIZE|NOMOVE|NOACTIVATE|SHOW|NOZORDER
        }
    }

    // ---- the ring ----
    void DrawRing(int x, int y, bool number) {
        int d = 2 * half; float c = half;
        using (var b = new Bitmap(d, d, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(b)) {
                g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(Color.Transparent);
                float mid = (rIn + rOut) / 2, w = rOut - rIn;
                var box = new RectangleF(c - mid, c - mid, 2 * mid, 2 * mid);
                // the art's ring is fully lit; cover it with a dark, unlit track (a faint teal line keeps it legible)
                using (var p = new Pen(Color.FromArgb(242, 14, 18, 21), w + 3)) g.DrawEllipse(p, box);
                using (var p = new Pen(Color.FromArgb(46, Teal), 1.5f)) g.DrawArc(p, box, (float)Start, (float)Sweep);
                // the hub keeps the mouse: alpha 1 is invisible but still catches clicks and the wheel
                using (var br = new SolidBrush(Color.FromArgb(1, 0, 0, 0))) g.FillEllipse(br, c - rIn, c - rIn, 2 * rIn, 2 * rIn);
                float sw = (float)(Sweep * Math.Max(0, Math.Min(100, vol)) / 100.0);
                if (sw > 0.5f) {
                    for (int i = 4; i >= 1; i--)      // soft glow under the lit arc
                        using (var p = new Pen(Color.FromArgb(22, Teal), w + 3 * i)) { p.StartCap = p.EndCap = LineCap.Round; g.DrawArc(p, box, (float)Start, sw); }
                    using (var p = new Pen(Teal, w - 2)) { p.StartCap = p.EndCap = LineCap.Round; g.DrawArc(p, box, (float)Start, sw); }
                    using (var p = new Pen(Color.FromArgb(150, 200, 250, 255), 1.6f)) g.DrawArc(p, box, (float)Start, sw);
                }
                double a = (Start + sw) * Math.PI / 180;      // the bright tip at the level
                float tx = c + (float)(mid * Math.Cos(a)), ty = c + (float)(mid * Math.Sin(a));
                using (var br = new SolidBrush(Color.FromArgb(255, 220, 252, 255))) g.FillEllipse(br, tx - w / 2 + 1, ty - w / 2 + 1, w - 2, w - 2);
                if (number) {
                    using (var path = new GraphicsPath()) using (var f = new FontFamily("Segoe UI")) {
                        var sf = new StringFormat(); sf.Alignment = StringAlignment.Center; sf.LineAlignment = StringAlignment.Center;
                        path.AddString(vol.ToString(), f, (int)FontStyle.Bold, rIn * 0.62f, new RectangleF(0, 0, d, d), sf);
                        using (var p = new Pen(Color.FromArgb(220, 6, 10, 12), 6) { LineJoin = LineJoin.Round }) g.DrawPath(p, path);
                        using (var br = new SolidBrush(Color.FromArgb(255, 200, 250, 255))) g.FillPath(br, path);
                    }
                }
            }
            IntPtr screen = GetDC(IntPtr.Zero), mem = CreateCompatibleDC(screen);
            IntPtr hb = b.GetHbitmap(Color.FromArgb(0)), old = SelectObject(mem, hb);
            var pos = new POINT(x, y); var size = new SIZE(d, d); var src = new POINT(0, 0);
            var bl = new BLEND(); bl.Op = 0; bl.Flags = 0; bl.Alpha = 255; bl.Format = 1;   // AC_SRC_ALPHA
            UpdateLayeredWindow(Handle, screen, ref pos, ref size, mem, ref src, 0, ref bl, 2);   // ULW_ALPHA
            SelectObject(mem, old); DeleteObject(hb); DeleteDC(mem); ReleaseDC(IntPtr.Zero, screen);
        }
    }

    // ---- input ----
    void SetVolume(int v) {
        v = Math.Max(0, Math.Min(100, v)); if (v == vol) return;
        IntPtr tb = GetDlgItem(rs, 1006);
        SendMessage(tb, 0x405, (IntPtr)1, (IntPtr)v);                     // TBM_SETPOS
        SendMessage(rs, 0x114, (IntPtr)((v << 16) | 4), tb);              // WM_HSCROLL, SB_THUMBPOSITION: what a drag of the slider sends
        SendMessage(rs, 0x114, (IntPtr)8, tb);                            // SB_ENDSCROLL
        showNumberUntil = DateTime.Now.AddMilliseconds(1200); Tick();
    }
    int FromPoint(int mx, int my) {
        double dx = mx - half, dy = my - half;
        if (Math.Sqrt(dx * dx + dy * dy) < rIn * 0.3) return -1;          // too near the centre to read an angle
        double rel = (Math.Atan2(dy, dx) * 180 / Math.PI - Start + 720) % 360;
        if (rel <= Sweep) return (int)Math.Round(rel / Sweep * 100);
        return rel > (Sweep + 360) / 2 ? 0 : 100;                         // the gap at the bottom: nearest end
    }
    protected override void WndProc(ref Message m) {
        switch (m.Msg) {
            case 0x21: m.Result = (IntPtr)3; return;                      // WM_MOUSEACTIVATE: MA_NOACTIVATE, RadioSure keeps focus
            case 0x201: {                                                 // WM_LBUTTONDOWN
                dragging = true; Capture = true; int v = FromPoint((short)((long)m.LParam & 0xFFFF), (short)(((long)m.LParam >> 16) & 0xFFFF));
                if (v >= 0) SetVolume(v); else { showNumberUntil = DateTime.Now.AddMilliseconds(1200); Tick(); } return; }
            case 0x200:                                                   // WM_MOUSEMOVE
                if (dragging) { int v = FromPoint((short)((long)m.LParam & 0xFFFF), (short)(((long)m.LParam >> 16) & 0xFFFF));
                    if (v >= 0 && !(Math.Abs(v - vol) > 50)) SetVolume(v); }  // no leap across the gap from 100 to 0
                return;
            case 0x202: dragging = false; Capture = false; showNumberUntil = DateTime.Now.AddMilliseconds(900); Tick(); return;   // WM_LBUTTONUP
            case 0x20A: {                                                 // WM_MOUSEWHEEL: 2 per notch
                int delta = (short)(((long)m.WParam >> 16) & 0xFFFF); SetVolume(vol + 2 * Math.Sign(delta)); return; }
        }
        base.WndProc(ref m);
    }
}
'@

$exe = Join-Path $Root 'RadioSure.exe'
$mutex = New-Object System.Threading.Mutex($false, 'Local\RadioSureKnob')
$got = $false; try { $got = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $got = $true }
if (-not $got) {
    if (-not $Watch -and -not $NoLaunch -and -not (Get-Process RadioSure -ErrorAction SilentlyContinue)) { Start-Process -FilePath $exe -WorkingDirectory $Root | Out-Null }
    return
}
function Knob-Session($p) { [KnobOverlay]::Run($p.Id, $Root, $Log); Log 'RadioSure closed' }
try {
    if ($Watch) {
        Log 'watcher started'
        while ($true) {
            $p = Get-Process RadioSure -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $p) { Start-Sleep -Milliseconds $SafetyMs; continue }
            Log "RadioSure found (pid $($p.Id))"; Knob-Session $p
        }
    }
    $p = Get-Process RadioSure -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) {
        if ($NoLaunch) { Log 'RadioSure not running, -NoLaunch given; exiting'; return }
        $p = Start-Process -FilePath $exe -WorkingDirectory $Root -PassThru; Log "started RadioSure (pid $($p.Id))"
    } else { Log "attached to running RadioSure (pid $($p.Id))" }
    Knob-Session $p
    Log 'knob exiting'
} finally { $mutex.ReleaseMutex() }

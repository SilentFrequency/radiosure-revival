# RadioSure Shaper - gives skins a real outline.
# Keeps RadioSure's window cut to the loaded skin's mask: <Skin>.rsn\shape1.png
# for the expanded window, shape2.png for the collapsed one (white = keep,
# black = cut). A skin without masks is left alone. Reads RadioSure.xml; never
# writes anything of RadioSure's.
#
#   Shaper.ps1            launcher: start RadioSure (or attach), shape it, exit with it
#   Shaper.ps1 -Watch     watcher: wait for RadioSure however it is started, shape it,
#                         wait again. Meant to run at logon - see Install-ShaperWatch.ps1
#   Shaper.ps1 -NoLaunch  attach to a running RadioSure only
#
# Only one Shaper runs at a time; a second one just starts RadioSure (if asked) and leaves.
param([switch]$Watch, [switch]$NoLaunch, [int]$TickMs = 40, [int]$SafetyMs = 5000)
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Log  = Join-Path $Root 'shaper-log.txt'
function Log($m) { Add-Content -Path $Log -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $m) }
# a watcher runs for months: keep the log to its last 500 lines
if ((Test-Path $Log) -and (Get-Item $Log).Length -gt 64KB) { Get-Content $Log -Tail 500 | Set-Content $Log -Encoding UTF8 }

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Collections.Generic;
public static class Shaper {
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] public static extern int SetWindowRgn(IntPtr h, IntPtr rgn, bool redraw);
    [DllImport("user32.dll")] public static extern int GetWindowRgn(IntPtr h, IntPtr rgn);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("gdi32.dll")]  public static extern IntPtr CreateRectRgn(int a, int b, int c, int d);
    [DllImport("gdi32.dll")]  public static extern int CombineRgn(IntPtr dst, IntPtr a, IntPtr b, int mode);
    [DllImport("gdi32.dll")]  public static extern bool EqualRgn(IntPtr a, IntPtr b);
    [DllImport("gdi32.dll")]  public static extern bool DeleteObject(IntPtr o);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }

    // window size in the app's own (DPI-unaware) pixels, and in physical pixels
    public static int[] Sizes(IntPtr h) {
        RECT r;
        SetThreadDpiAwarenessContext((IntPtr)(-1)); GetWindowRect(h, out r); int lw = r.R - r.L, lh = r.B - r.T;
        SetThreadDpiAwarenessContext((IntPtr)(-4)); GetWindowRect(h, out r); int pw = r.R - r.L, ph = r.B - r.T;
        return new int[] { lw, lh, pw, ph };
    }
    // mask scaled to the physical window, thresholded into horizontal runs
    public static List<int[]> Runs(string maskPath, int pw, int ph) {
        var runs = new List<int[]>();
        using (var src = new Bitmap(maskPath))
        using (var b = new Bitmap(pw, ph, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(b)) {
                g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBilinear;
                g.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.HighQuality;
                g.DrawImage(src, new Rectangle(0, 0, pw, ph));
            }
            var d = b.LockBits(new Rectangle(0, 0, pw, ph), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var px = new byte[d.Stride * ph]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d);
            for (int y = 0; y < ph; y++) {
                int x = 0;
                while (x < pw) {
                    while (x < pw && px[y * d.Stride + x * 4 + 1] < 128) x++;
                    int s = x;
                    while (x < pw && px[y * d.Stride + x * 4 + 1] >= 128) x++;
                    if (x > s) runs.Add(new int[] { s, y, x, y + 1 });
                }
            }
        }
        return runs;
    }
    public static IntPtr Region(List<int[]> runs) {
        IntPtr rgn = CreateRectRgn(0, 0, 0, 0);
        foreach (var r in runs) { IntPtr t = CreateRectRgn(r[0], r[1], r[2], r[3]); CombineRgn(rgn, rgn, t, 2); DeleteObject(t); }
        return rgn;
    }
    // one built region per mask+size, kept for comparison; the window gets copies
    static Dictionary<string, IntPtr> built = new Dictionary<string, IntPtr>();
    public static IntPtr Want(string key, List<int[]> runs) {
        IntPtr r; if (!built.TryGetValue(key, out r)) { r = Region(runs); built[key] = r; } return r;
    }
    public static void Apply(IntPtr h, IntPtr want) {
        IntPtr copy = CreateRectRgn(0, 0, 0, 0); CombineRgn(copy, want, IntPtr.Zero, 5);  // RGN_COPY
        SetWindowRgn(h, copy, true);   // the system owns copy now
    }
    // Sleep until RadioSure opens a window, instead of polling the process list
    // (2.25 ms per check - four a second is ~1% of a core just waiting). Windows
    // posts a SHELLHOOK message to us for every new top-level window; we check
    // only those. A slow timer is the safety net if a notification is missed.
    public static bool IsRadioSure(IntPtr hwnd) {
        uint pid; GetWindowThreadProcessId(hwnd, out pid);
        try { using (var p = System.Diagnostics.Process.GetProcessById((int)pid)) return p.ProcessName.Equals("RadioSure", StringComparison.OrdinalIgnoreCase); }
        catch { return false; }
    }
    public static bool Running() { var ps = System.Diagnostics.Process.GetProcessesByName("RadioSure"); bool r = ps.Length > 0; foreach (var x in ps) x.Dispose(); return r; }
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool RegisterShellHookWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool DeregisterShellHookWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int RegisterWindowMessage(string s);
    class Hook : System.Windows.Forms.NativeWindow {
        int shellMsg; System.Windows.Forms.Timer safety;
        public Hook(int safetyMs) {
            CreateHandle(new System.Windows.Forms.CreateParams());
            shellMsg = RegisterWindowMessage("SHELLHOOK");
            RegisterShellHookWindow(Handle);
            safety = new System.Windows.Forms.Timer(); safety.Interval = safetyMs;
            safety.Tick += (s, e) => { if (Running()) Done(); }; safety.Start();
        }
        void Done() { safety.Stop(); DeregisterShellHookWindow(Handle); DestroyHandle(); System.Windows.Forms.Application.ExitThread(); }
        protected override void WndProc(ref System.Windows.Forms.Message m) {
            // 1 = HSHELL_WINDOWCREATED
            if (m.Msg == shellMsg && ((int)m.WParam & 0x7FFF) == 1 && IsRadioSure(m.LParam)) { Done(); return; }
            base.WndProc(ref m);
        }
    }
    public static void WaitForRadioSure(int safetyMs) {
        if (Running()) return;
        new Hook(safetyMs);
        System.Windows.Forms.Application.Run();
    }

    // true when the window's current region is not the one we want (RadioSure re-rounds on every state change)
    public static bool NeedsCut(IntPtr h, IntPtr want) {
        IntPtr cur = CreateRectRgn(0, 0, 0, 0);
        bool need = GetWindowRgn(h, cur) < 2 || !EqualRgn(cur, want);
        DeleteObject(cur);
        return need;
    }
}

// Keeps one RadioSure window shaped until the process exits. Event-driven: a
// WinEvent hook reports every move/resize of RadioSure's window, and each one is
// followed by a short burst of re-checks, because RadioSure re-rounds its window
// twice per collapse/expand and the second can land after the event. A calm
// 500 ms timer picks up skin changes and anything else. The first version polled
// from PowerShell every 40 ms and cost ~12% of a core while RadioSure was open.
public class ShapeSession {
    delegate void WinEventProc(IntPtr hook, uint ev, IntPtr hwnd, int idObject, int idChild, uint thread, uint time);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr mod, WinEventProc proc, uint pid, uint thread, uint flags);
    [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr hook);
    const uint EVENT_OBJECT_LOCATIONCHANGE = 0x800B, WINEVENT_OUTOFCONTEXT = 0;

    System.Diagnostics.Process proc; string root, xml, log;
    IntPtr hwnd = IntPtr.Zero, hook = IntPtr.Zero; WinEventProc keep;
    System.Windows.Forms.Timer slow, burst; int burstLeft;
    string skin; DateTime xmlStamp;
    Dictionary<string, List<object[]>> masks = new Dictionary<string, List<object[]>>();   // skin -> (w, h, maskPath)
    Dictionary<string, List<int[]>> runs = new Dictionary<string, List<int[]>>();
    string lastCut = "";

    public static void Run(int pid, string root, string log) {
        var s = new ShapeSession();
        s.proc = System.Diagnostics.Process.GetProcessById(pid);
        s.root = root; s.xml = System.IO.Path.Combine(root, "RadioSure.xml"); s.log = log;
        s.keep = s.OnEvent;
        s.hook = SetWinEventHook(EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE, IntPtr.Zero, s.keep, (uint)pid, 0, WINEVENT_OUTOFCONTEXT);
        s.slow = new System.Windows.Forms.Timer(); s.slow.Interval = 500; s.slow.Tick += (a, b) => s.Check(true); s.slow.Start();
        s.burst = new System.Windows.Forms.Timer(); s.burst.Interval = 60; s.burst.Tick += (a, b) => { s.Check(false); if (--s.burstLeft <= 0) s.burst.Stop(); };
        s.Check(true);
        System.Windows.Forms.Application.Run();
        UnhookWinEvent(s.hook); s.slow.Dispose(); s.burst.Dispose(); s.proc.Dispose();
    }
    void Log(string m) { try { System.IO.File.AppendAllText(log, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + m + Environment.NewLine); } catch { } }

    void OnEvent(IntPtr h, uint ev, IntPtr w, int idObject, int idChild, uint thread, uint time) {
        if (idObject != 0 || w != hwnd) return;          // OBJID_WINDOW of the main window only
        Check(false);
        burstLeft = 5; burst.Stop(); burst.Start();       // catch RadioSure's second re-round
    }

    void Check(bool full) {
        if (proc.HasExited) { slow.Stop(); burst.Stop(); System.Windows.Forms.Application.ExitThread(); return; }
        if (hwnd == IntPtr.Zero || !Shaper.IsWindow(hwnd)) { proc.Refresh(); hwnd = proc.MainWindowHandle; if (hwnd == IntPtr.Zero) return; }
        if (full || skin == null) {
            try {
                var st = System.IO.File.GetLastWriteTimeUtc(xml);
                if (st != xmlStamp) {
                    xmlStamp = st;
                    var m = System.Text.RegularExpressions.Regex.Match(System.IO.File.ReadAllText(xml), "<Skin>([^<]*)</Skin>");
                    if (m.Success && m.Groups[1].Value != skin) { skin = m.Groups[1].Value; masks.Remove(skin); Log("skin: " + skin); }
                }
            } catch { return; }   // mid-write
        }
        if (skin == null) return;
        List<object[]> list;
        if (!masks.TryGetValue(skin, out list)) {
            list = new List<object[]>(); var names = new List<string>();
            string dir = System.IO.Path.Combine(root, "Skins", skin + ".rsn");
            for (int n = 1; n <= 2; n++) {
                string f = System.IO.Path.Combine(dir, n == 1 ? "skin.rsn" : "skin2.rsn"), mk = System.IO.Path.Combine(dir, "shape" + n + ".png");
                if (!System.IO.File.Exists(f) || !System.IO.File.Exists(mk)) continue;
                var mm = System.Text.RegularExpressions.Regex.Match(System.IO.File.ReadAllText(f), "(?s)<Window>.*?<width>(\\d+)</width>.*?<height>(\\d+)</height>");
                if (mm.Success) { list.Add(new object[] { int.Parse(mm.Groups[1].Value), int.Parse(mm.Groups[2].Value), mk }); names.Add("shape" + n); }
            }
            masks[skin] = list;
            Log("masks for " + skin + ": " + (names.Count > 0 ? string.Join(", ", names) : "none - leaving it rectangular"));
        }
        if (list.Count == 0) return;
        int[] s = Shaper.Sizes(hwnd);
        object[] e = null; foreach (var x in list) if ((int)x[0] == s[0] && (int)x[1] == s[1]) e = x;
        if (e == null) return;                             // a state without a mask, or mid-resize
        string mkPath = (string)e[2];
        long stamp; try { stamp = System.IO.File.GetLastWriteTimeUtc(mkPath).Ticks; } catch { return; }
        string key = mkPath + "|" + stamp + "|" + s[2] + "|" + s[3];
        List<int[]> r; if (!runs.TryGetValue(key, out r)) { r = Shaper.Runs(mkPath, s[2], s[3]); runs[key] = r; }
        IntPtr want = Shaper.Want(key, r);
        if (!Shaper.NeedsCut(hwnd, want)) return;
        Shaper.Apply(hwnd, want);
        string what = System.IO.Path.GetFileName(mkPath) + " at " + s[2] + "x" + s[3];
        Log("cut " + skin + " " + what);
        lastCut = what;
    }
}
'@


$exe = Join-Path $Root 'RadioSure.exe'
$xml = Join-Path $Root 'RadioSure.xml'

$mutex = New-Object System.Threading.Mutex($false, 'Local\RadioSureShaper')
# a Shaper that was killed leaves the mutex abandoned - that still counts as ours
$got = $false; try { $got = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $got = $true }
if (-not $got) {
    # another Shaper (usually the watcher) already has it - just make sure RadioSure runs
    if (-not $Watch -and -not $NoLaunch -and -not (Get-Process RadioSure -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath $exe -WorkingDirectory $Root | Out-Null
    }
    return
}

function Shape-Session($p) {
    [ShapeSession]::Run($p.Id, $Root, $Log)   # event-driven, in compiled code - returns when RadioSure exits
    Log 'RadioSure closed'
}

try {
    if ($Watch) {
        Log 'watcher started'
        while ($true) {
            $p = Get-Process RadioSure -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $p) { [Shaper]::WaitForRadioSure($SafetyMs); continue }   # sleeps until RadioSure opens a window
            Log "RadioSure found (pid $($p.Id))"
            Shape-Session $p
        }
    }
    $p = Get-Process RadioSure -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) {
        if ($NoLaunch) { Log 'RadioSure not running, -NoLaunch given; exiting'; return }
        $p = Start-Process -FilePath $exe -WorkingDirectory $Root -PassThru
        Log "started RadioSure (pid $($p.Id))"
    } else { Log "attached to running RadioSure (pid $($p.Id))" }
    Shape-Session $p
    Log 'shaper exiting'
} finally { $mutex.ReleaseMutex() }

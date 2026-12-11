using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks;
using SolidWorks.Interop.swconst;

class ExplodeTool
{
    static StreamWriter log;
    static void L(string s) { log.WriteLine(s); log.Flush(); }

    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);

    static void SendEsc(int times)
    {
        try
        {
            var procs = System.Diagnostics.Process.GetProcessesByName("SLDWORKS");
            if (procs.Length > 0) SetForegroundWindow(procs[0].MainWindowHandle);
            System.Threading.Thread.Sleep(400);
            for (int i = 0; i < times; i++)
            {
                keybd_event(0x1B, 0, 0, UIntPtr.Zero);
                System.Threading.Thread.Sleep(60);
                keybd_event(0x1B, 0, 2, UIntPtr.Zero);
                System.Threading.Thread.Sleep(300);
            }
        }
        catch { }
    }

    static double GapFactor = 0.085;

    class Item
    {
        public IComponent2 Comp;
        public string Name;
        public double[] C = new double[3];
        public double[] S = new double[3];
        public bool Ok;
    }

    [STAThread]
    static void Main(string[] args)
    {
        string baseDir = AppDomain.CurrentDomain.BaseDirectory;
        Directory.CreateDirectory(baseDir);
        string logPath = Path.Combine(baseDir, "explode_log.txt");
        log = new StreamWriter(logPath, false, Encoding.UTF8);
        try { Run(args); }
        catch (Exception e) { L("FATAL " + e.GetType().Name + " :: " + e.Message); }
        finally { try { log.Close(); } catch { } }
    }

    static void Run(string[] args)
    {
        ISldWorks sw = (ISldWorks)Activator.CreateInstance(Type.GetTypeFromProgID("SldWorks.Application"));
        IModelDoc2 m = (IModelDoc2)sw.ActiveDoc;
        if (m == null) { L("no active document"); return; }
        if (m.GetType() != (int)swDocumentTypes_e.swDocASSEMBLY) { L("active document is not an assembly"); return; }
        IAssemblyDoc ad = (IAssemblyDoc)m;
        IConfiguration cfg = (IConfiguration)m.ConfigurationManager.ActiveConfiguration;
        ISelectionMgr sm = (ISelectionMgr)m.SelectionManager;

        L("doc = " + m.GetTitle() + " | config = " + cfg.Name);
        if (args != null && args.Length > 0)
        {
            double f;
            if (double.TryParse(args[0], out f) && f > 0.002 && f < 0.6) GapFactor = f;
        }
        L("gap factor = " + GapFactor.ToString("F3"));

        SendEsc(2);

        // 1. wipe previous explode steps
        int n0 = cfg.GetNumberOfExplodeSteps();
        for (int i = n0 - 1; i >= 0; i--)
        {
            try
            {
                IExplodeStep s = (IExplodeStep)cfg.GetExplodeStep(i);
                if (s == null) continue;
                cfg.DeleteExplodeStep(s.Name);
                L("removed old step '" + s.Name + "'");
            }
            catch (Exception e) { L("  remove failed: " + e.Message); }
        }

        // 2. gather components + bounding boxes
        object[] comps = (object[])ad.GetComponents(false);
        List<Item> items = new List<Item>();
        foreach (object o in comps)
        {
            IComponent2 c = o as IComponent2;
            if (c == null) continue;
            Item it = new Item { Comp = c, Name = c.Name2 };
            try
            {
                double[] box = c.GetBox(false, true) as double[];
                if (box != null && box.Length >= 6)
                {
                    for (int k = 0; k < 3; k++)
                    {
                        double a = box[k], b = box[k + 3];
                        it.C[k] = (a + b) / 2.0;
                        it.S[k] = Math.Abs(b - a);
                    }
                    it.Ok = it.S[0] > 1e-7 || it.S[1] > 1e-7 || it.S[2] > 1e-7;
                }
            }
            catch { }
            if (it.Ok) items.Add(it);
        }
        L("components = " + comps.Length.ToString() + " | measurable = " + items.Count.ToString());
        if (items.Count < 2) { L("nothing to explode"); return; }

        // 3. main axis
        double[] lo = { double.MaxValue, double.MaxValue, double.MaxValue };
        double[] hi = { -double.MaxValue, -double.MaxValue, -double.MaxValue };
        foreach (var it in items)
            for (int k = 0; k < 3; k++)
            {
                double a = it.C[k] - it.S[k] / 2, b = it.C[k] + it.S[k] / 2;
                if (a < lo[k]) lo[k] = a;
                if (b > hi[k]) hi[k] = b;
            }
        double[] len = new double[3];
        for (int k = 0; k < 3; k++) len[k] = hi[k] - lo[k];
        int axis = 0;
        if (len[1] > len[axis]) axis = 1;
        if (len[2] > len[axis]) axis = 2;
        L(string.Format("bbox  X={0:F1}  Y={1:F1}  Z={2:F1} mm  -> main axis {3}",
            len[0] * 1000, len[1] * 1000, len[2] * 1000, "XYZ"[axis]));

        double axisLen = len[axis];
        double gap = Math.Min(axisLen * GapFactor, 0.022);
        if (gap < 0.0015) gap = 0.0015;
        double tol = Math.Max(axisLen * 0.045, 0.0012);
        L(string.Format("axisLen={0:F1}mm  gap={1:F2}mm  layerTol={2:F2}mm", axisLen * 1000, gap * 1000, tol * 1000));

        // 4. cluster along axis
        var sorted = items.OrderBy(x => x.C[axis]).ToList();
        List<List<Item>> layers = new List<List<Item>>();
        List<double> pos = new List<double>();
        foreach (var it in sorted)
        {
            if (layers.Count == 0) { layers.Add(new List<Item> { it }); pos.Add(it.C[axis]); continue; }
            if (it.C[axis] - pos[pos.Count - 1] <= tol) layers[layers.Count - 1].Add(it);
            else { layers.Add(new List<Item> { it }); pos.Add(it.C[axis]); }
        }
        L("layers = " + layers.Count.ToString());

        // 5. build one step per layer, moving outward from the middle layer
        int mid = layers.Count / 2;
        int created = 0;
        int order_sign_check = 0;
        for (int li = 0; li < layers.Count; li++)
        {
            int offset = li - mid;
            if (offset == 0) continue;          // middle layer stays put
            double mag = gap * Math.Abs(offset);
            bool reverse = offset < 0;

            m.ClearSelection2(true);
            SelectData sd = sm.CreateSelectData();
            sd.Mark = 1;
            int selCount = 0;
            foreach (var it in layers[li])
            {
                try { if (it.Comp.Select4(true, sd, false)) selCount++; } catch { }
            }
            if (selCount == 0) { L("  layer " + li.ToString() + ": selection failed"); continue; }

            int err = 0;
            IExplodeStep step = null;
            try
            {
                step = (IExplodeStep)cfg.AddExplodeStep2(mag, axis, reverse, 0.0, 0, false, false, true, out err);
            }
            catch (Exception e) { L("  layer " + li.ToString() + " EX " + e.Message); continue; }

            if (step == null)
            {
                L("  layer " + li.ToString() + " FAILED err=" + err.ToString() + " (comps=" + selCount.ToString() + ")");
                continue;
            }
            created++;
            order_sign_check++;
            L(string.Format("  layer {0,-3} comps={1,-3} shift={2}{3,6:F2}mm  OK",
                li, selCount, reverse ? "-" : "+", mag * 1000));
        }

        m.ClearSelection2(true);
        L("steps created = " + created.ToString() + " / total = " + cfg.GetNumberOfExplodeSteps().ToString());

        // 6. show it
        try { ad.ShowExploded(true); } catch { }
        try { m.ShowNamedView2("*Isometric", (int)swStandardViews_e.swIsometricView); } catch { }
        try { m.ViewZoomtofit2(); } catch { }
        try { m.EditRebuild3(); } catch { }
        L("done. exploded view is showing.");
    }
}

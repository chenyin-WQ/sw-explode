using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks;
using SolidWorks.Interop.swconst;

// 用法：ExplodeTool.exe [间距系数 0.02~0.3]
// 前置：SOLIDWORKS 已打开装配体，且没有停在爆炸 PropertyManager 里
class ExplodeTool
{
    static StreamWriter log;
    static void L(string s) { log.WriteLine(s); log.Flush(); }

    static double GapFactor = 0.08;   // 层间距 = 主轴长度 × 该值

    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    // 抢前台：单纯 SetForegroundWindow 会被前台锁定挡掉，挂到目标线程上才可靠
    static void ForceForeground(IntPtr h)
    {
        try
        {
            uint tid = GetWindowThreadProcessId(h, IntPtr.Zero);
            uint mine = GetCurrentThreadId();
            AttachThreadInput(mine, tid, true);
            SetForegroundWindow(h);
            AttachThreadInput(mine, tid, false);
        }
        catch { }
    }

    // 爆炸 PropertyManager 开着时 AddExplodeStep2 会返回 err=5，先发两次 ESC 关掉
    static void CloseExplodePm()
    {
        try
        {
            var procs = System.Diagnostics.Process.GetProcessesByName("SLDWORKS");
            if (procs.Length > 0) SetForegroundWindow(procs[0].MainWindowHandle);
            System.Threading.Thread.Sleep(400);
            for (int i = 0; i < 2; i++)
            {
                keybd_event(0x1B, 0, 0, UIntPtr.Zero);
                System.Threading.Thread.Sleep(60);
                keybd_event(0x1B, 0, 2, UIntPtr.Zero);
                System.Threading.Thread.Sleep(300);
            }
        }
        catch { }
    }

    class Item
    {
        public IComponent2 Comp;
        public double[] C = new double[3];   // 包围盒中心（米）
        public double[] S = new double[3];   // 包围盒尺寸（米）
    }

    [STAThread]
    static void Main(string[] args)
    {
        string baseDir = AppDomain.CurrentDomain.BaseDirectory;
        Directory.CreateDirectory(baseDir);
        log = new StreamWriter(Path.Combine(baseDir, "explode_log.txt"), false, Encoding.UTF8);
        try { Run(args); }
        catch (Exception e) { L("FATAL " + e.GetType().Name + " :: " + e.Message); }
        finally { try { log.Close(); } catch { } }
    }

    static void Run(string[] args)
    {
        ISldWorks sw;
        try
        {
            // SolidWorks 是单实例 COM 服务器，这样拿到的是已打开的那个进程
            sw = (ISldWorks)Activator.CreateInstance(Type.GetTypeFromProgID("SldWorks.Application"));
        }
        catch (Exception e)
        {
            L("连不上 SOLIDWORKS：" + e.Message);
            L("请先启动 SOLIDWORKS 并打开装配体。");
            return;
        }

        IModelDoc2 m = (IModelDoc2)sw.ActiveDoc;
        if (m == null) { L("当前没有打开的文档。先在 SOLIDWORKS 里打开装配体。"); return; }
        if (m.GetType() != (int)swDocumentTypes_e.swDocASSEMBLY) { L("当前活动文档不是装配体。"); return; }

        IAssemblyDoc ad = (IAssemblyDoc)m;
        IConfiguration cfg = (IConfiguration)m.ConfigurationManager.ActiveConfiguration;
        ISelectionMgr sm = (ISelectionMgr)m.SelectionManager;

        if (args != null && args.Length > 0)
        {
            double f;
            if (double.TryParse(args[0], out f) && f > 0.002 && f < 0.8) GapFactor = f;
        }
        L("doc = " + m.GetTitle() + " | config = " + cfg.Name + " | gap = " + GapFactor.ToString("F3"));

        CloseExplodePm();

        // 1. 清掉旧步骤，保证可反复运行
        for (int i = cfg.GetNumberOfExplodeSteps() - 1; i >= 0; i--)
        {
            try
            {
                IExplodeStep s = (IExplodeStep)cfg.GetExplodeStep(i);
                if (s != null) cfg.DeleteExplodeStep(s.Name);
            }
            catch (Exception e) { L("  清旧步骤失败：" + e.Message); }
        }

        // 2. 收集零部件包围盒
        object[] comps = (object[])ad.GetComponents(false);
        List<Item> items = new List<Item>();
        foreach (object o in comps)
        {
            IComponent2 c = o as IComponent2;
            if (c == null) continue;
            try
            {
                double[] box = c.GetBox(false, true) as double[];
                if (box == null || box.Length < 6) continue;
                Item it = new Item { Comp = c };
                bool any = false;
                for (int k = 0; k < 3; k++)
                {
                    double a = box[k], b = box[k + 3];
                    it.C[k] = (a + b) / 2.0;
                    it.S[k] = Math.Abs(b - a);
                    if (it.S[k] > 1e-7) any = true;
                }
                if (any) items.Add(it);
            }
            catch { }
        }
        L("components = " + comps.Length.ToString() + " | measurable = " + items.Count.ToString());
        if (items.Count < 2) { L("可测量的零部件不足，放弃。"); return; }

        // 3. 取包围盒最长方向作主轴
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

        double axisLen = len[axis];
        double gap = Math.Max(Math.Min(axisLen * GapFactor, 0.03), 0.0015);
        double tol = Math.Max(axisLen * 0.018, 0.0008);   // 越小层数越多、拆得越碎
        L(string.Format("bbox X={0:F1} Y={1:F1} Z={2:F1}mm | axis {3} len={4:F1}mm | gap={5:F2}mm | layerTol={6:F2}mm",
            len[0] * 1000, len[1] * 1000, len[2] * 1000, "XYZ"[axis], axisLen * 1000, gap * 1000, tol * 1000));

        // 4. 沿主轴排序并聚类成层
        List<List<Item>> layers = new List<List<Item>>();
        List<double> pos = new List<double>();
        foreach (var it in items.OrderBy(x => x.C[axis]))
        {
            if (layers.Count > 0 && it.C[axis] - pos[pos.Count - 1] <= tol)
            {
                layers[layers.Count - 1].Add(it);
            }
            else
            {
                layers.Add(new List<Item> { it });
                pos.Add(it.C[axis]);
            }
        }
        L("layers = " + layers.Count.ToString());

        // 5. 两段式：层间按包围盒边界累积位移（保证真的分开），层内多零件再径向散开
        int created = 0;
        double clearance = Math.Max(axisLen * 0.02, 0.002);

        double[] lmin = new double[layers.Count];
        double[] lmax = new double[layers.Count];
        for (int i = 0; i < layers.Count; i++)
        {
            lmin[i] = double.MaxValue;
            lmax[i] = -double.MaxValue;
            foreach (var it in layers[i])
            {
                lmin[i] = Math.Min(lmin[i], it.C[axis] - it.S[axis] / 2);
                lmax[i] = Math.Max(lmax[i], it.C[axis] + it.S[axis] / 2);
            }
        }
        double[] shift = new double[layers.Count];
        // 统一步长：所有层等距，总展开量由 GapFactor 控制（0.08 ≈ 1.8 倍原长）
        double stepLen = Math.Max(clearance, axisLen * GapFactor * 10.0 / Math.Max(1, layers.Count - 1));
        for (int i = 1; i < layers.Count; i++) shift[i] = shift[i - 1] + stepLen;
        L(string.Format("clearance={0:F2}mm | 展开后总长 {1:F1}mm",
            clearance * 1000, (lmax[layers.Count - 1] - lmin[0] + shift[layers.Count - 1]) * 1000));

        for (int li = 0; li < layers.Count; li++)
        {
            m.ClearSelection2(true);
            SelectData sd = sm.CreateSelectData();
            sd.Mark = 1;                      // 关键：不带 mark=1 的选择集会让 AddExplodeStep2 返回 err=3
            int selCount = 0;
            foreach (var it in layers[li])
            {
                try { if (it.Comp.Select4(true, sd, false)) selCount++; } catch { }
            }
            if (selCount == 0) { L("  layer " + li.ToString() + " 选择失败"); continue; }

            double mag = shift[li];
            string note = "";

            // 轴向阶梯（第 0 层位移为 0，不必生成步骤）
            if (li > 0)
            {
                int err = 0;
                IExplodeStep step = null;
                for (int attempt = 0; attempt < 2 && step == null; attempt++)
                {
                    try { step = (IExplodeStep)cfg.AddExplodeStep2(mag, axis, false, 0.0, 0, false, false, true, out err); }
                    catch (Exception e) { L("  layer " + li.ToString() + " 异常：" + e.Message); break; }
                    if (step == null) System.Threading.Thread.Sleep(250);
                }
                if (step != null) { created++; note = string.Format("轴向 +{0:F2}mm", mag * 1000); }
                else { L("  layer " + li.ToString() + " 轴向失败（跳过）"); }
            }

            // 同一层里还有多个零件 → 再补一个径向步骤，把它们朝各自径向推开
            if (selCount > 1)
            {
                m.ClearSelection2(true);
                SelectData sd2 = sm.CreateSelectData();
                sd2.Mark = 1;
                int again = 0;
                foreach (var it in layers[li])
                {
                    try { if (it.Comp.Select4(true, sd2, false)) again++; } catch { }
                }
                if (again > 1)
                {
                    int err2 = 0;
                    IExplodeStep radial = null;
                    try { radial = (IExplodeStep)cfg.AddRadialExplodeStep(gap * 0.3, 0.0, true, out err2); }
                    catch (Exception e) { L("  layer " + li.ToString() + " 径向异常：" + e.Message); }
                    if (radial != null)
                    {
                        created++;
                        note += " + 径向(" + again.ToString() + "件)";
                    }
                    else
                    {
                        // err=4 InvalidRadialAxis：SW 找不到合适的轴线，退化成逐件沿径向主方向散开
                        double cy = 0, cz = 0;
                        foreach (var it in layers[li]) { cy += it.C[1]; cz += it.C[2]; }
                        cy /= layers[li].Count;
                        cz /= layers[li].Count;
                        int okCount = 0;
                        foreach (var it in layers[li])
                        {
                            double dy = it.C[1] - cy, dz = it.C[2] - cz;
                            int dir = Math.Abs(dy) >= Math.Abs(dz) ? 1 : 2;
                            bool rev = (dir == 1 ? dy : dz) < 0;
                            m.ClearSelection2(true);
                            SelectData sd3 = sm.CreateSelectData();
                            sd3.Mark = 1;
                            try
                            {
                                if (!it.Comp.Select4(true, sd3, false)) continue;
                                int e3 = 0;
                                IExplodeStep st3 = (IExplodeStep)cfg.AddExplodeStep2(
                                    gap * 0.2, dir, rev, 0.0, 0, false, false, true, out e3);
                                if (st3 != null) { okCount++; created++; }
                            }
                            catch { }
                        }
                        if (okCount > 0) note += " + 逐件散开(" + okCount.ToString() + ")";
                        else L("  layer " + li.ToString() + " 径向失败 err=" + err2.ToString() + "，逐件散开也没成功");
                    }
                }
            }

            if (note.Length > 0) L(string.Format("  layer {0,-3} comps={1,-3} {2}", li, selCount, note));
        }

        m.ClearSelection2(true);
        L("steps created = " + created.ToString() + " (total steps = " + cfg.GetNumberOfExplodeSteps().ToString() + ")");

        // 6. 切到爆炸显示
        try { ad.ShowExploded(true); } catch { }
        try { m.ShowNamedView2("*Isometric", (int)swStandardViews_e.swIsometricView); } catch { }

        // 视口适配：这个进程里 ViewZoomtofit2/RunCommand 都会被忽略，直接模拟用户按 F（缩放到合适大小）
        var p = System.Diagnostics.Process.GetProcessesByName("SLDWORKS");
        if (p.Length > 0) ForceForeground(p[0].MainWindowHandle);
        System.Threading.Thread.Sleep(800);
        for (int i = 0; i < 3; i++)
        {
            keybd_event(0x46, 0, 0, UIntPtr.Zero);
            System.Threading.Thread.Sleep(100);
            keybd_event(0x46, 0, 2, UIntPtr.Zero);
            System.Threading.Thread.Sleep(600);
            try { m.ViewZoomtofit2(); } catch { }
            System.Threading.Thread.Sleep(400);
        }
        L("done");
    }
}

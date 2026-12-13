Add-Type -AssemblyName System.Drawing

Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Imaging;

public class FbxNode {
    public string Name;
    public long EndOffset;
    public List<object> Props = new List<object>();
    public List<FbxNode> Children = new List<FbxNode>();
}

public static class FbxProbe {
    static byte[] Inflate(byte[] data, int count, int compLen) {
        if (compLen == 0) return new byte[0];
        if (count == 0) return new byte[0];
        byte[] raw = new byte[compLen];
        Array.Copy(data, 0, raw, 0, compLen);
        using (MemoryStream ms = new MemoryStream(raw, 2, raw.Length - 2))
        using (DeflateStream ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (MemoryStream outMs = new MemoryStream()) {
            ds.CopyTo(outMs);
            return outMs.ToArray();
        }
    }

    static object ReadProp(BinaryReader br) {
        byte t = br.ReadByte();
        switch ((char)t) {
            case 'Y': return br.ReadInt16();
            case 'C': return br.ReadByte();
            case 'I': return br.ReadInt32();
            case 'F': return br.ReadSingle();
            case 'D': return br.ReadDouble();
            case 'L': return br.ReadInt64();
            case 'S': { uint len = br.ReadUInt32(); return Encoding.UTF8.GetString(br.ReadBytes((int)len)); }
            case 'R': { uint len = br.ReadUInt32(); return br.ReadBytes((int)len); }
            case 'f': case 'd': case 'i': case 'l': case 'b': {
                uint count = br.ReadUInt32();
                uint enc = br.ReadUInt32();
                uint compLen = br.ReadUInt32();
                int elem = (t == 'f') ? 4 : (t == 'd' ? 8 : (t == 'l' ? 8 : 4));
                byte[] vals = (enc == 0) ? br.ReadBytes((int)count * elem) : Inflate(br.ReadBytes((int)compLen), (int)count, (int)compLen);
                if (t == 'f') { float[] a = new float[count]; for (int i = 0; i < count; i++) a[i] = BitConverter.ToSingle(vals, i * 4); return a; }
                if (t == 'd') { double[] a = new double[count]; for (int i = 0; i < count; i++) a[i] = BitConverter.ToDouble(vals, i * 8); return a; }
                if (t == 'l') { long[] a = new long[count]; for (int i = 0; i < count; i++) a[i] = BitConverter.ToInt64(vals, i * 8); return a; }
                int[] ai = new int[count]; for (int i = 0; i < count; i++) ai[i] = BitConverter.ToInt32(vals, i * 4); return ai;
            }
        }
        throw new Exception("Unknown fbx prop type " + (char)t);
    }

    static FbxNode ReadNode(BinaryReader br) {
        long start = br.BaseStream.Position;
        if (start + 13 > br.BaseStream.Length) return null;
        uint endOffset = br.ReadUInt32();
        uint numProps = br.ReadUInt32();
        uint propListLen = br.ReadUInt32();
        byte nameLen = br.ReadByte();
        if (endOffset == 0 && numProps == 0 && propListLen == 0 && nameLen == 0) return null;
        FbxNode n = new FbxNode();
        n.Name = Encoding.ASCII.GetString(br.ReadBytes(nameLen));
        n.EndOffset = endOffset;
        for (uint i = 0; i < numProps; i++) n.Props.Add(ReadProp(br));
        while (br.BaseStream.Position < endOffset) {
            FbxNode c = ReadNode(br);
            if (c == null) break;
            n.Children.Add(c);
        }
        br.BaseStream.Position = endOffset;
        return n;
    }

    static FbxNode Find(FbxNode n, string name) {
        foreach (FbxNode c in n.Children) if (c.Name == name) return c;
        return null;
    }

    static FbxNode FindDeep(FbxNode n, string name) {
        if (n.Name == name) return n;
        foreach (FbxNode c in n.Children) { FbxNode r = FindDeep(c, name); if (r != null) return r; }
        return null;
    }

    public static string Probe(string path, string outPng) {
        using (FileStream fs = File.OpenRead(path))
        using (BinaryReader br = new BinaryReader(fs)) {
            br.ReadBytes(23);
            uint version = br.ReadUInt32();
            FbxNode root = new FbxNode { Name = "__root" };
            while (true) {
                FbxNode top = ReadNode(br);
                if (top == null) break;
                root.Children.Add(top);
            }
            FbxNode objects = Find(root, "Objects");
            List<double> verts = new List<double>();
            List<int> polys = new List<int>();
            List<string> modelNames = new List<string>();
            List<string> matNames = new List<string>();
            if (objects != null) {
                foreach (FbxNode c in objects.Children) {
                    if (c.Name == "Geometry") {
                        FbxNode v = Find(c, "Vertices");
                        if (v != null && v.Props.Count > 0 && v.Props[0] is double[]) {
                            double[] a = (double[])v.Props[0];
                            for (int i = 0; i < a.Length; i++) verts.Add(a[i]);
                        }
                        FbxNode p = Find(c, "PolygonVertexIndex");
                        if (p != null && p.Props.Count > 0 && p.Props[0] is int[]) {
                            int[] a = (int[])p.Props[0];
                            for (int i = 0; i < a.Length; i++) polys.Add(a[i]);
                        }
                    }
                    if (c.Name == "Model" && c.Props.Count > 1) modelNames.Add(c.Props[1].ToString().Replace("\u0000\u0001Model", ""));
                    if (c.Name == "Material" && c.Props.Count > 1) matNames.Add(c.Props[1].ToString().Replace("\u0000\u0001Material", ""));
                }
            }
            int vcount = verts.Count / 3;
            List<int> fan = new List<int>();
            int polyCount = 0;
            int i0 = 0;
            for (int i = 0; i < polys.Count; i++) {
                int idx = polys[i];
                if (idx < 0) {
                    polyCount++;
                    int last = -idx - 1;
                    for (int k = i0 + 1; k < i - 1; k++) { fan.Add(polys[k]); fan.Add(polys[k + 1]); fan.Add(last); }
                    i0 = i + 1;
                }
            }
            if (vcount == 0) return path + ": no verts version=" + version;
            double minx = double.MaxValue, miny = double.MaxValue, minz = double.MaxValue;
            double maxx = double.MinValue, maxy = double.MinValue, maxz = double.MinValue;
            for (int i = 0; i < vcount; i++) {
                double x = verts[i * 3], y = verts[i * 3 + 1], z = verts[i * 3 + 2];
                if (x < minx) minx = x; if (x > maxx) maxx = x;
                if (y < miny) miny = y; if (y > maxy) maxy = y;
                if (z < minz) minz = z; if (z > maxz) maxz = z;
            }
            if (outPng != null) {
                Render(verts, fan, outPng + "_front.png", 'x', 'y', minx, maxx, miny, maxy);
                Render(verts, fan, outPng + "_side.png", 'z', 'y', minz, maxz, miny, maxy);
                Render(verts, fan, outPng + "_top.png", 'x', 'z', minx, maxx, minz, maxz);
            }
            return string.Format("{0}: version={1} v={2} polys={3} tris={4} bbox={5}x{6}x{7} models=[{8}] materials=[{9}]",
                Path.GetFileName(path), version, vcount, polyCount, fan.Count / 3,
                Math.Round(maxx - minx, 2), Math.Round(maxy - miny, 2), Math.Round(maxz - minz, 2),
                string.Join(";", modelNames.ToArray()), string.Join(";", matNames.ToArray()));
        }
    }

    static void Render(List<double> verts, List<int> fan, string file, char ax, char ay,
                       double amin, double amax, double bmin, double bmax) {
        int w = 480, h = 480, pad = 14;
        Bitmap bmp = new Bitmap(w, h);
        Graphics g = Graphics.FromImage(bmp);
        g.Clear(Color.White);
        g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.None;
        double sa = (w - 2 * pad) / Math.Max(amax - amin, 1e-9);
        double sb = (h - 2 * pad) / Math.Max(bmax - bmin, 1e-9);
        double s = Math.Min(sa, sb);
        double ox = (w - (amax - amin) * s) / 2 - amin * s;
        double oy = (h + (bmax - bmin) * s) / 2 + bmin * s;
        Pen pen = new Pen(Color.FromArgb(70, 0, 0, 0), 1);
        SolidBrush brush = new SolidBrush(Color.FromArgb(110, 90, 110, 140));
        for (int t = 0; t + 2 < fan.Count; t += 3) {
            PointF[] pts = new PointF[3];
            bool ok = true;
            for (int k = 0; k < 3; k++) {
                int vi = fan[t + k];
                if (vi < 0 || vi >= verts.Count / 3) { ok = false; break; }
                double a = ax == 'x' ? verts[vi * 3] : (ax == 'y' ? verts[vi * 3 + 1] : verts[vi * 3 + 2]);
                double b = ay == 'x' ? verts[vi * 3] : (ay == 'y' ? verts[vi * 3 + 1] : verts[vi * 3 + 2]);
                pts[k] = new PointF((float)(ox + a * s), (float)(oy - b * s));
            }
            if (!ok) continue;
            g.FillPolygon(brush, pts);
            g.DrawPolygon(pen, pts);
        }
        g.Dispose();
        bmp.Save(file, ImageFormat.Png);
        bmp.Dispose();
    }
}
"@ -ReferencedAssemblies System.Drawing, System.IO.Compression, System.Core

$dir = 'C:\Users\Woowz11\AppData\Local\Temp\opencode\woowz\meshes'
foreach ($n in @('test5.fbx', 'point.fbx', 'skysphere.fbx')) {
    $p = Join-Path $dir $n
    [FbxProbe]::Probe($p, (Join-Path $dir ($n -replace '\.fbx$', '')))
}

# AMD G.O.A.T v0.3.0: makes the model file with the most used experts of each layer in their own tensors.
# The weights are copied byte for byte, nothing is quantized again. The original files are only read.
# usage: Prepare-Model.ps1 -Source <...-00001-of-00002.gguf> -Target <...-00001-of-00002.gguf>
param([Parameter(Mandatory=$true)][string]$Source,[Parameter(Mandatory=$true)][string]$Target,[string]$Experts='',[int]$Spare=2)
$ErrorActionPreference='Stop'
if(-not $Experts){ $Experts=Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'hot-experts.txt' }
Add-Type -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Collections.Generic; using System.Linq;
public static class GoatSplit {
    class T { public string name; public ulong[] ne; public uint type; public long off; public long size; }
    class Part { public string name; public ulong[] ne; public uint type; public long size; public Action<Stream> write; }
    static string Str(BinaryReader r){ return Encoding.UTF8.GetString(r.ReadBytes(checked((int)r.ReadUInt64()))); }
    static void WStr(BinaryWriter w,string s){ var b=Encoding.UTF8.GetBytes(s); w.Write((ulong)b.Length); w.Write(b); }
    static readonly int[] W={1,1,2,2,4,4,4,1,0,0,8,8,8};
    static void Skip(BinaryReader r,uint t){
        if(t==8){ var n=(long)r.ReadUInt64(); r.BaseStream.Seek(n,SeekOrigin.Current); }
        else if(t==9){ uint e=r.ReadUInt32(); ulong n=r.ReadUInt64(); if(e==8||e==9){ for(ulong i=0;i<n;i++) Skip(r,e); } else r.BaseStream.Seek(checked((long)n*W[e]),SeekOrigin.Current); }
        else r.BaseStream.Seek(W[t],SeekOrigin.Current);
    }
    static void Copy(Stream a,long pos,long n,Stream b,byte[] buf){ a.Seek(pos,SeekOrigin.Begin); while(n>0){ int k=a.Read(buf,0,(int)Math.Min(n,buf.Length)); if(k<=0) throw new EndOfStreamException(); b.Write(buf,0,k); n-=k; } }
    static long Pad(long x,long a){ return (x+a-1)/a*a; }
    public static void Run(string src,string dst,string[] lines,int spare){
        int N=lines.Length; var hot=lines.Select(l=>l.Split(new[]{' '},StringSplitOptions.RemoveEmptyEntries).Select(int.Parse).ToArray()).ToArray();
        var buf=new byte[8<<20]; string[] parts={"gate","up","down"};
        using(var f=new FileStream(src,FileMode.Open,FileAccess.Read,FileShare.Read,1<<20)) using(var r=new BinaryReader(f)){
            if(r.ReadUInt32()!=0x46554747||r.ReadUInt32()!=3) throw new Exception("not a GGUF v3 file");
            ulong nt=r.ReadUInt64(), nk=r.ReadUInt64(); long align=32; long kv0=f.Position, cntPos=-1; uint cntType=0;
            for(ulong i=0;i<nk;i++){ string k=Str(r); uint t=r.ReadUInt32(); long p=f.Position;
                if(k=="general.alignment"){ align=r.ReadUInt32(); f.Seek(p,SeekOrigin.Begin); }
                if(k=="split.tensors.count"){ cntPos=p; cntType=t; }
                Skip(r,t); }
            long kv1=f.Position; var A=new List<T>();
            for(ulong i=0;i<nt;i++){ var t=new T{name=Str(r)}; uint d=r.ReadUInt32(); t.ne=new ulong[d]; for(uint j=0;j<d;j++) t.ne[j]=r.ReadUInt64(); t.type=r.ReadUInt32(); t.off=(long)r.ReadUInt64(); A.Add(t); }
            long data=Pad(f.Position,align); var ord=A.OrderBy(t=>t.off).ToList();
            for(int i=0;i<ord.Count;i++) ord[i].size=(i+1<ord.Count?ord[i+1].off:f.Length-data)-ord[i].off;
            if(A.Any(t=>t.name.EndsWith("_hotx.weight"))) throw new Exception("this model is already prepared");
            var P=new List<Part>(); int found=0;
            foreach(var t0 in A){ var t=t0; int il=-1; string part=null;
                if(t.name.StartsWith("blk.")){ var s=t.name.Split('.'); int x; if(s.Length==4&&int.TryParse(s[1],out x)&&x<N&&s[3]=="weight") foreach(var q in parts) if(s[2]=="ffn_"+q+"_exps"){ il=x; part=q; } }
                if(part==null){ P.Add(new Part{name=t.name,ne=t.ne,type=t.type,size=t.size,write=o=>Copy(f,data+t.off,t.size,o,buf)}); continue; }
                found++; int E=(int)t.ne[2]; long bpb=t.type==12?144:t.type==13?176:t.type==14?210:0; // Q4_K, Q5_K, Q6_K
                if(bpb==0||E!=256) throw new Exception("unexpected expert tensor "+t.name);
                long one=(long)(t.ne[0]*t.ne[1])/256*bpb; if(one*E>t.size||t.size-one*E>=align) throw new Exception("unexpected size of "+t.name);
                int[] h=hot[il], c=Enumerable.Range(0,E).Except(h).ToArray(); int[] hs=h.Concat(c.Take(spare)).ToArray();
                if(h.Distinct().Count()!=h.Length||h.Any(e=>e<0||e>=E)) throw new Exception("bad expert list");
                P.Add(new Part{name=t.name,ne=new[]{t.ne[0],t.ne[1],(ulong)c.Length},type=t.type,size=one*c.Length,write=o=>{ foreach(int e in c) Copy(f,data+t.off+e*one,one,o,buf); }});
                P.Add(new Part{name=t.name.Replace("_exps","_hotx"),ne=new[]{t.ne[0],t.ne[1],(ulong)hs.Length},type=t.type,size=one*hs.Length,write=o=>{ foreach(int e in hs) Copy(f,data+t.off+e*one,one,o,buf); }});
                if(part=="down") foreach(var m in new[]{new{n="hot",ids=h},new{n="cold",ids=c}}){ var b=new byte[E*4]; for(int e=0;e<E;e++) BitConverter.GetBytes(Array.IndexOf(m.ids,e)).CopyTo(b,e*4);
                    P.Add(new Part{name="blk."+il+".ffn_"+m.n+"_map.weight",ne=new ulong[]{1,(ulong)E},type=26,size=b.Length,write=o=>o.Write(b,0,b.Length)}); } }
            if(found!=N*3) throw new Exception("expert tensors found: "+found+", expected "+N*3);
            string tmp=dst+".part";
            using(var o=new FileStream(tmp,FileMode.Create,FileAccess.ReadWrite,FileShare.None,1<<20)) using(var w=new BinaryWriter(o)){
                w.Write(0x46554747u); w.Write(3u); w.Write((ulong)P.Count); w.Write(nk); w.Flush(); long o0=o.Position; Copy(f,kv0,kv1-kv0,o,buf);
                if(cntPos>=0){ long end=o.Position; int extra=P.Count-A.Count; f.Seek(cntPos,SeekOrigin.Begin); o.Seek(o0+cntPos-kv0,SeekOrigin.Begin);
                    if(cntType==4||cntType==5) w.Write(r.ReadInt32()+extra); else if(cntType==2||cntType==3) w.Write((ushort)(r.ReadUInt16()+extra)); else throw new Exception("split.tensors.count type "+cntType); w.Flush(); o.Seek(end,SeekOrigin.Begin); }
                long off=0; foreach(var p in P){ WStr(w,p.name); w.Write((uint)p.ne.Length); foreach(var x in p.ne) w.Write(x); w.Write(p.type); w.Write((ulong)off); off+=Pad(p.size,align); }
                w.Flush(); var z=new byte[align]; o.Write(z,0,(int)(Pad(o.Position,align)-o.Position)); int n=0;
                foreach(var p in P){ p.write(o); o.Write(z,0,(int)(Pad(p.size,align)-p.size)); if(++n%50==0) Console.WriteLine("  "+n+" / "+P.Count+" tensors"); }
            }
            if(File.Exists(dst)) throw new Exception("target exists: "+dst); File.Move(tmp,dst);
        }
    }
}
'@
if(Test-Path -LiteralPath $Target){ throw "Target exists: $Target" }
$dir=Split-Path $Target -Parent; New-Item -ItemType Directory -Force $dir | Out-Null
$free=(New-Object IO.DriveInfo ([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Target)))).AvailableFreeSpace
if($free -lt (Get-Item -LiteralPath $Source).Length+2GB){ throw 'Not enough free disk space, about 27 GB are needed.' }
Write-Host 'Preparing the model, this takes a few minutes and is done once.'
[GoatSplit]::Run([IO.Path]::GetFullPath($Source),[IO.Path]::GetFullPath($Target),@(Get-Content -LiteralPath $Experts | Where-Object { $_.Trim() }),$Spare)
$s2=$Source -replace '00001-of-00002','00002-of-00002'; $t2=$Target -replace '00001-of-00002','00002-of-00002'
if($s2 -ne $Source -and -not (Test-Path -LiteralPath $t2)){
  try{ New-Item -ItemType HardLink -Path $t2 -Target $s2 | Out-Null } catch { Copy-Item -LiteralPath $s2 $t2 } }
Write-Host 'Done.'

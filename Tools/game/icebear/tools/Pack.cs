using System;
using System.IO;
using System.IO.Compression;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Ice;

class Pack {
    static readonly uint[] gear = new uint[256];
    static readonly Manifest m=new Manifest();
    static string output;
    static FileStream dst;
    static void Finish(){
        if(dst==null)return;
        var p=new Part{name=Path.GetFileName(dst.Name),size=(int)dst.Length};
        dst.Dispose();dst=null;
        p.hash=Fmt.FileSha(Path.Combine(output,p.name));m.parts.Add(p);
        Console.WriteLine("{0} {1:N0}",p.name,p.size);
    }
    static void Emit(Entry e,byte[] buffer,int n){
        byte[] compressed;
        using(var mem=new MemoryStream()){
            using(var z=new DeflateStream(mem,CompressionLevel.Optimal,true))z.Write(buffer,0,n);
            compressed=mem.ToArray();
        }
        if(dst!=null && dst.Length+compressed.Length>96*1024*1024)Finish();
        if(dst==null)dst=new FileStream(Path.Combine(output,Fmt.PartName(m.parts.Count)),FileMode.CreateNew,FileAccess.Write);
        var b=new Block{pack=m.parts.Count,offset=(int)dst.Length,length=compressed.Length,size=n};
        using(var h=new System.Security.Cryptography.SHA256CryptoServiceProvider()) b.hash=Fmt.Hex(h.ComputeHash(buffer,0,n));
        dst.Write(compressed,0,compressed.Length);
        e.blocks.Add(b);
    }
    static void Process(string file,string path){
        Fmt.Distribution(m.game,path);
        var e=new Entry{path=path};
        byte[] buf=new byte[1024*1024],chunk=new byte[4*1024*1024];
        int n=0,r; uint rolling=0;
        using(var input=File.OpenRead(file))using(var h=new System.Security.Cryptography.SHA256CryptoServiceProvider()){
            while((r=input.Read(buf,0,buf.Length))>0){
                h.TransformBlock(buf,0,r,null,0);
                e.size+=r;
                for(int k=0;k<r;k++){
                    byte v=buf[k]; chunk[n++]=v;
                    if(n<262144)continue;
                    rolling=unchecked((rolling<<1)+gear[v]);
                    if((rolling&0xfffff)==0 || n==chunk.Length){Emit(e,chunk,n);n=0;rolling=0;}
                }
            }
            h.TransformFinalBlock(new byte[0],0,0);
            e.hash=Fmt.Hex(h.Hash);
        }
        if(n!=0)Emit(e,chunk,n);
        m.files.Add(e);
    }
    public static int Main(string[] args){
        try{
            // Apply the launcher's own layout and path checks on resumed packages too.
            if(args.Length==3 && args[0]=="--check"){
                Fmt.CheckTree(args[1]);
                Fmt.CheckTree(args[2]);
                Fmt.Parse<Manifest>(File.ReadAllText(Path.Combine(args[2],"floor.json"),Fmt.Utf8)).Check("floor");
                return 0;
            }
            if(args.Length!=5)throw new Exception("Pack.exe floor|ferry VERSION DISTRIBUTION OUTPUT NOTES.txt");
            m.game=args[0];m.version=args[1];m.entry=Fmt.Exe(m.game);
            m.notes=File.ReadAllText(args[4],Fmt.Utf8).Replace("\r\n","\n").Replace('\r','\n').Trim();
            if(!Fmt.ValidVersion(m.version)||m.notes.Length>12000)throw new Exception("Invalid version or notes");
            string root=Path.GetFullPath(args[2]).TrimEnd('\\')+"\\";
            output=Path.GetFullPath(args[3]);
            if(!File.Exists(Path.Combine(root,m.entry))||output.StartsWith(root,StringComparison.OrdinalIgnoreCase))throw new Exception("Check input and output");
            Fmt.CheckTree(root);
            Directory.CreateDirectory(output);
            if(Directory.GetFileSystemEntries(output).Length!=0)throw new Exception("Choose an empty output folder");
            uint x=37213471;
            for(int i=0;i<256;i++){x^=x<<13;x^=x>>17;x^=x<<5;gear[i]=x;}
            var files=Directory.GetFiles(root,"*",SearchOption.AllDirectories);
            Array.Sort(files,StringComparer.OrdinalIgnoreCase);
            foreach(var file in files)Fmt.Distribution(m.game,file.Substring(root.Length).Replace('\\','/'));
            foreach(var file in files)Process(file,file.Substring(root.Length).Replace('\\','/'));
            Finish();
            m.Check(m.game);
            File.WriteAllText(Path.Combine(output,m.game+".json"),Fmt.Json(m),Fmt.Utf8);
            Console.WriteLine("Verified layout: {0} files, {1:N0} -> {2:N0}",m.files.Count,m.Bytes(),m.Packed());
            return 0;
        }catch(Exception ex){Console.Error.WriteLine(ex.ToString());return 1;}
    }
}

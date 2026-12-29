using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace Ice {
 public class Block {
    public string hash;
    public int size, pack, offset, length;
 }
 public class Part {
    public string name, hash;
    public int size;
 }
 public class Entry {
    public string path, hash;
    public long size;
    public List<Block> blocks = new List<Block>();
 }
 public class Manifest {
    public int schema=1;
    public string game, version, notes, entry;
    public List<Entry> files = new List<Entry>();
    public List<Part> parts = new List<Part>();
    public long Bytes() { long n=0; foreach(var f in files)n+=f.size; return n; }
    public long Packed() { long n=0; foreach(var p in parts)n+=p.size; return n; }
    public void Check(string id) {
        if(schema!=1 || id!=game || entry!=Fmt.Exe(id) || !Fmt.ValidVersion(version) || notes==null || notes.Length>12000 ||
           parts==null || files==null || parts.Count<1 || parts.Count>2048 || files.Count>50000 || files.Count<1)
            throw new InvalidDataException("发行清单与选择的游戏不匹配。");
        var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        for(int i=0;i<parts.Count;i++){
            var p=parts[i];
            if(p.name!=Fmt.PartName(i) || !Fmt.HashOK(p.hash) || p.size<=0 || p.size>268435456)
                throw new InvalidDataException("分卷信息无效。");
        }
        int part=0, offset=0;
        foreach(var f in files){
            Fmt.Distribution(id,f.path);
            if(!names.Add(f.path) || !Fmt.HashOK(f.hash) || f.size<0 || f.blocks==null)
                throw new InvalidDataException("文件清单无效。");
            long n=0;
            foreach(var b in f.blocks){
                if(part>=parts.Count || b.pack!=part || b.offset!=offset || b.length<1 || b.length>5*1024*1024 ||
                   b.size<1 || b.size>4*1024*1024 || b.offset+b.length>parts[part].size || !Fmt.HashOK(b.hash))
                    throw new InvalidDataException("数据块不完整。");
                offset+=b.length; n+=b.size;
                if(offset==parts[part].size){part++;offset=0;}
            }
            if(n!=f.size) throw new InvalidDataException("文件长度不符。");
        }
        if(part!=parts.Count || !names.Contains(entry) || (id=="floor" && !names.Contains("FloorProtocol.pck")))
            throw new InvalidDataException("缺少游戏主程序、资源包或分卷。");
    }
 }
 public static class Fmt {
    public static readonly UTF8Encoding Utf8=new UTF8Encoding(false);
    public static string Exe(string id) {
        if(id=="floor")return "FloorProtocol.exe";
        if(id=="ferry")return "NewYearFailed.exe";
        throw new InvalidDataException("未知游戏。");
    }
    public static string PartName(int i){return "part-"+i.ToString("D4")+".ibp";}
    public static void Distribution(string id,string path){
        Safe(path);
        if(!Regex.IsMatch(path,id=="floor" ?
           @"\A(FloorProtocol\.(exe|pck)|FloorSakura\.exe|[A-Za-z0-9_.-]+\.dll|ASSET_CREDITS\.md|build-manifest\.json|licenses/.+)\z":
           @"\A(NewYearFailed\.(exe|pck)|开始游戏\.txt|素材来源\.md|许可/[^/]+\.txt)\z"))
            throw new InvalidDataException("清单中包含非发行文件 "+path);
    }
    public static bool ValidVersion(string v){
        Version number;
        return Regex.IsMatch(v??"",@"\A[0-9]{1,8}(?:\.[0-9]{1,8}){1,3}\z") && Version.TryParse(v,out number);
    }
    public static void Safe(string path){
        if(String.IsNullOrWhiteSpace(path)||path.Length>210||path.Contains("\\")||Path.IsPathRooted(path))
            throw new InvalidDataException("无效文件路径。");
        foreach(string s in path.Split('/')){
            if(s.Length==0||s.StartsWith(".")||s.Trim()!=s||s.EndsWith(".")||s.IndexOfAny(Path.GetInvalidFileNameChars())>=0||
               Regex.IsMatch(s,@"(?i)^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.|$)"))
                throw new InvalidDataException("不允许的路径 "+path);
        }
    }
    public static string Hex(byte[] b){return BitConverter.ToString(b).Replace("-","").ToLowerInvariant();}
    public static string Sha(byte[] data){using(var h=SHA256.Create())return Hex(h.ComputeHash(data));}
    public static string FileSha(string path){using(var f=File.OpenRead(path))using(var h=new SHA256CryptoServiceProvider())return Hex(h.ComputeHash(f));}
    public static bool HashOK(string s){return Regex.IsMatch(s??"",@"\A[0-9a-f]{64}\z");}
    public static string Json(object o){return new JavaScriptSerializer{MaxJsonLength=32*1024*1024}.Serialize(o);}
    public static T Parse<T>(string json){return new JavaScriptSerializer{MaxJsonLength=32*1024*1024,RecursionLimit=20}.Deserialize<T>(json);}
    public static void Plain(string p){
        if((File.GetAttributes(p)&FileAttributes.ReparsePoint)!=0)throw new IOException("为防止误操作，不能使用链接目录或链接文件。");
    }
    public static void CheckTree(string dir) {
        Plain(dir);
        foreach(string f in Directory.GetFileSystemEntries(dir)){
            Plain(f);
            if(Directory.Exists(f))CheckTree(f);
        }
    }
 }
}

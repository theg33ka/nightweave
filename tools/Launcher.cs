using System;
using System.IO;
using System.Net;
using System.Reflection;
using System.Diagnostics;
using System.Security.Cryptography;
using System.Collections.Generic;
using System.Web.Script.Serialization;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Drawing;
using System.Windows.Forms;

internal static class Launcher {
    const string Repo = "https://github.com/theg33ka/nightweave";
    const string Endpoint = "https://api.github.com/repos/theg33ka/nightweave/releases/latest";
    const long MaxPack = 512L*1024*1024;
    static readonly Assembly Assembly = Assembly.GetExecutingAssembly();
    static readonly Regex Ver = new Regex(@"^(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})$");
    static string ReadEmbedded(string name) { using(var r=new StreamReader(Assembly.GetManifestResourceStream(name))) return r.ReadToEnd().Trim(); }
    static string Hash(string path) { using(var sha=SHA256.Create()) using(var f=File.OpenRead(path)) return BitConverter.ToString(sha.ComputeHash(f)).Replace("-","").ToLowerInvariant(); }
    static void CopyEmbedded(string name,string path) {
        using(var src=Assembly.GetManifestResourceStream(name)) using(var dst=new FileStream(path,FileMode.CreateNew,FileAccess.Write,FileShare.None)){src.CopyTo(dst);dst.Flush(true);}
    }
    static bool IsPack(string path) { if(!File.Exists(path))return false; using(var f=File.OpenRead(path)){byte[] b=new byte[4];return f.Read(b,0,4)==4 && b[0]==71 && b[1]==68 && b[2]==80 && b[3]==67;} }
    static string Pack(string root,string v) { if(!Ver.IsMatch(v))throw new InvalidDataException("Invalid version"); return Path.Combine(root,"Nightweave-v"+v+"-game.pck"); }
    static string Installed(string root) { string p=Path.Combine(root,"version.txt"); if(!File.Exists(p))return "";var v=File.ReadAllText(p).Trim();return Ver.IsMatch(v)&&IsPack(Pack(root,v))?v:""; }
    static void CommitVersion(string root,string v) { string p=Path.Combine(root,"version.txt"),tmp=p+"."+Guid.NewGuid().ToString("N")+".tmp";File.WriteAllText(tmp,v);if(File.Exists(p))File.Replace(tmp,p,null);else File.Move(tmp,p); }
    static void EnsureEmbedded(string root,Action<string> progress) {
        Directory.CreateDirectory(root);
        string engine=Path.Combine(root,"Nightweave-Engine.exe");
        string v=ReadEmbedded("version");
        if(!Ver.IsMatch(v))throw new InvalidDataException("Embedded version");
        if(!File.Exists(engine)){
            progress("Устанавливаем игровой движок…");
            string tmp=engine+"."+Guid.NewGuid().ToString("N")+".tmp";
            try{CopyEmbedded("engine",tmp);if(Hash(tmp)!=ReadEmbedded("engine_sha"))throw new InvalidDataException("Engine hash");File.Move(tmp,engine);}
            finally{if(File.Exists(tmp))File.Delete(tmp);}
        }
        else if(Hash(engine)!=ReadEmbedded("engine_sha"))throw new InvalidDataException("В папке обнаружен другой игровой движок. Выберите отдельную папку.");
        if(Installed(root)==""){
            progress("Распаковываем первую версию игры…");
            string pack=Pack(root,v),tmp=pack+"."+Guid.NewGuid().ToString("N")+".tmp";
            try{if(!File.Exists(pack)){CopyEmbedded("pack",tmp);if(!IsPack(tmp)||Hash(tmp)!=ReadEmbedded("pack_sha"))throw new InvalidDataException("Pack hash");File.Move(tmp,pack);}
                if(!IsPack(pack)||Hash(pack)!=ReadEmbedded("pack_sha"))throw new InvalidDataException("Existing pack invalid");
                CommitVersion(root,v);
            }finally{if(File.Exists(tmp))File.Delete(tmp);}
        }
    }
    static HttpWebRequest Request(string url){var req=(HttpWebRequest)WebRequest.Create(url);req.UserAgent="Nightweave-Pack-Launcher/1";req.Timeout=15000;req.ReadWriteTimeout=30000;req.AllowAutoRedirect=false;return req;}
    static HttpWebResponse Open(string url,bool asset){
        for(int i=0;i<5;i++){
            var uri=new Uri(url);
            if(uri.Scheme!="https" || !(uri.Host=="api.github.com" || uri.Host=="github.com" || (asset && (uri.Host=="release-assets.githubusercontent.com" || uri.Host=="objects.githubusercontent.com"))))throw new InvalidDataException("Unexpected update host");
            var req=Request(url);var r=(HttpWebResponse)req.GetResponse();int code=(int)r.StatusCode;
            if(code>=300&&code<400){var target=r.Headers["Location"];r.Dispose();url=new Uri(uri,target).AbsoluteUri;continue;}
            if(code!=200){r.Dispose();throw new IOException("GitHub returned "+code);}
            return r;
        }
        throw new IOException("Too many redirects");
    }
    static string FetchMetadata(){using(var r=Open(Endpoint,false))using(var stream=r.GetResponseStream())using(var buf=new MemoryStream()){byte[] b=new byte[8192];int n;while((n=stream.Read(b,0,b.Length))>0){if(buf.Length+n>1024*1024)throw new IOException("Metadata too large");buf.Write(b,0,n);}return System.Text.Encoding.UTF8.GetString(buf.ToArray());}}
    static IDictionary<string,object> SelectPack(string json,string local) {
        var doc=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>(json);
        if(!object.Equals(doc["draft"],false)||!object.Equals(doc["prerelease"],false))return null;
        string tag=doc["tag_name"] as string;
        if(tag==null||!tag.StartsWith("v")||!Ver.IsMatch(tag.Substring(1)))return null;
        string v=tag.Substring(1);
        if(new Version(v)<=new Version(local))return null;
        if(!object.Equals(doc["html_url"],Repo+"/releases/tag/"+tag))throw new InvalidDataException("Unexpected release URL");
        string name="Nightweave-"+tag+"-game.pck";
        foreach(var val in (System.Collections.IEnumerable)doc["assets"]){
            var a=val as IDictionary<string,object>;
            if(a==null || !object.Equals(a["name"],name))continue;
            if(!object.Equals(a["state"],"uploaded")||!object.Equals(a["browser_download_url"],Repo+"/releases/download/"+tag+"/"+name))throw new InvalidDataException("Unexpected asset");
            object digest; if(!a.TryGetValue("digest",out digest)||digest==null||!Regex.IsMatch(digest.ToString(),@"^sha256:[0-9a-f]{64}$"))throw new InvalidDataException("No verified release SHA256");
            long len=Convert.ToInt64(a["size"]);if(len<8||len>MaxPack)throw new InvalidDataException("Pack size");
            a["version"]=v;return a;
        }
        return null;
    }
    static string Update(string root,Action<string> progress) {
        string local=Installed(root);
        progress("Проверяем обновления…");
        var a=SelectPack(FetchMetadata(),local);if(a==null)return local;
        string v=(string)a["version"],path=Pack(root,v),tmp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
        long len=Convert.ToInt64(a["size"]);string expected=((string)a["digest"]).Substring(7);
        try{
            if(!File.Exists(path)){
                using(var r=Open((string)a["browser_download_url"],true))using(var stream=r.GetResponseStream())using(var dst=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
                    byte[] b=new byte[65536];int n;long count=0;int pct=-1;
                    while((n=stream.Read(b,0,b.Length))>0){count+=n;if(count>len)throw new IOException("Unexpected size");dst.Write(b,0,n);int current=(int)(count*100/len);if(current!=pct){pct=current;progress("Скачиваем данные "+v+" · "+pct+"%");}}
                    if(count!=len)throw new IOException("Incomplete pack");dst.Flush(true);
                }
                progress("Проверяем SHA-256…");if(!IsPack(tmp)||Hash(tmp)!=expected)throw new InvalidDataException("Pack hash mismatch");File.Move(tmp,path);
            }
            if(!IsPack(path)||new FileInfo(path).Length!=len||Hash(path)!=expected)throw new InvalidDataException("Cached pack invalid");
            // Verify before changing active version; interrupted downloads cannot replace an installed pack.
            CommitVersion(root,v);return v;
        }finally{if(File.Exists(tmp))File.Delete(tmp);}
    }
    static void Activate(string root,string v) {
        string cached=Pack(root,v),active=Path.Combine(root,"Nightweave-Engine.pck");
        if(File.Exists(active)&&new FileInfo(active).Length==new FileInfo(cached).Length&&Hash(active)==Hash(cached))return;
        string tmp=active+"."+Guid.NewGuid().ToString("N")+".tmp";
        try{File.Copy(cached,tmp);if(!IsPack(tmp)||Hash(tmp)!=Hash(cached))throw new IOException("Pack copy checksum");
            if(File.Exists(active))File.Replace(tmp,active,null);else File.Move(tmp,active);
        }finally{if(File.Exists(tmp))File.Delete(tmp);}
    }
    static Process Run(string root,string v,string extra){
        // Official Godot 4.8 export templates disable --main-pack;
        // the engine discovers a same-basename .pck beside its executable.
        Activate(root,v);
        var info=new ProcessStartInfo(Path.Combine(root,"Nightweave-Engine.exe"),extra);
        info.WorkingDirectory=root;info.UseShellExecute=false;info.EnvironmentVariables["NIGHTWEAVE_PACK_LAUNCHER"]="1";
        return Process.Start(info);
    }
    static void Test(){
        string root=Path.Combine(Path.GetTempPath(),"Nightweave-launcher-test-"+Guid.NewGuid().ToString("N"));
        EnsureEmbedded(root,delegate(string s){});
        string v=Installed(root); if(v!=ReadEmbedded("version"))throw new Exception("Install test");
        var p=Run(root,v,"--headless --quit-after 5");if(!p.WaitForExit(30000)||p.ExitCode!=0)throw new Exception("Engine pack smoke");
        if(SelectPack("{\"draft\":false,\"prerelease\":false,\"tag_name\":\"v0.0.0\"}",v)!=null)throw new Exception("Downgrade");
        // Test a valid release descriptor and strict rejection of a wrong artifact.
        string sample="{\"draft\":false,\"prerelease\":false,\"tag_name\":\"v99.0.0\",\"html_url\":\""+Repo+"/releases/tag/v99.0.0\",\"assets\":[{\"name\":\"Nightweave-v99.0.0-game.pck\",\"state\":\"uploaded\",\"browser_download_url\":\""+Repo+"/releases/download/v99.0.0/Nightweave-v99.0.0-game.pck\",\"digest\":\"sha256:"+new string('a',64)+"\",\"size\":12345}]}";
        if(SelectPack(sample,v)==null)throw new Exception("Release descriptor");
        bool reject=false;try{SelectPack(sample.Replace("sha256:","md5:"),v);}catch(InvalidDataException){reject=true;}if(!reject)throw new Exception("Invalid digest accepted");
        Console.WriteLine("INSTALL/PACK/RELEASE PARSER OK");
    }
    [STAThread] public static int Main(string[] args){
        ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
        if(args.Length==1&&args[0]=="--self-test"){try{Test();return 0;}catch(Exception e){Console.Error.WriteLine(e);return 1;}}
        Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);
        var form=new Form{Text="Nightweave · Launcher",Width=560,Height=265,StartPosition=FormStartPosition.CenterScreen,BackColor=Color.FromArgb(17,21,35),ForeColor=Color.FromArgb(220,237,245),FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false};
        var header=new Label{Text="N I G H T W E A V E",Font=new Font("Segoe UI",22,FontStyle.Bold),Location=new Point(24,18),AutoSize=true,ForeColor=Color.FromArgb(158,239,215)};
        var note=new Label{Text="Выбери папку установки. Дальше обновляются только данные игры.",Location=new Point(27,65),Width=498,Height=40,Font=new Font("Segoe UI",10)};
        string here=Path.GetDirectoryName(Assembly.Location);
        bool inInstall=File.Exists(Path.Combine(here,"version.txt"))&&File.Exists(Path.Combine(here,"Nightweave-Engine.exe"));
        var path=new TextBox{Location=new Point(28,108),Width=391,Text=inInstall?here:Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Nightweave")};
        var browse=new Button{Text="Обзор…",Location=new Point(428,106),Width=95,Height=26};
        var play=new Button{Text=inInstall?"Играть":"Установить и играть",Location=new Point(28,146),Width=495,Height=39,BackColor=Color.FromArgb(158,239,215),ForeColor=Color.FromArgb(14,32,40),FlatStyle=FlatStyle.Flat,Font=new Font("Segoe UI",11,FontStyle.Bold)};
        var status=new Label{Text="Готово",Location=new Point(28,192),Width=495,Height=32,ForeColor=Color.FromArgb(175,190,213)};
        form.Controls.AddRange(new Control[]{header,note,path,browse,play,status});
        browse.Click+=delegate{using(var d=new FolderBrowserDialog()){d.Description="Выберите папку Nightweave";if(Directory.Exists(path.Text))d.SelectedPath=path.Text;if(d.ShowDialog()==DialogResult.OK)path.Text=d.SelectedPath;}};
        bool busy=false;
        form.FormClosing+=delegate(object sender,FormClosingEventArgs e){if(busy)e.Cancel=true;};
        play.Click+=async delegate{
            if(busy)return;busy=true;play.Enabled=false;path.Enabled=false;browse.Enabled=false;
            try{
                string root=Path.GetFullPath(path.Text);if(root==Path.GetPathRoot(root))throw new IOException("Выбери отдельную папку для игры.");
                Action<string> progress=delegate(string msg){if(!form.IsDisposed)form.BeginInvoke((Action)delegate{status.Text=msg;});};
                await Task.Run(delegate{
                    Directory.CreateDirectory(root);
                    // A dedicated lock protects both the install and update transaction.
                    using(var guard=new FileStream(Path.Combine(root,".nightweave.lock"),FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None)){
                        EnsureEmbedded(root,progress);
                        string launcher=Path.Combine(root,"Nightweave.exe");
                        if(!String.Equals(Assembly.Location,launcher,StringComparison.OrdinalIgnoreCase)){
                            if(!File.Exists(launcher))File.Copy(Assembly.Location,launcher);
                        }
                        string v=Installed(root);
                        try{v=Update(root,progress);}catch(Exception e){progress("Нет обновления: "+e.Message+". Запускаем установленную версию.");}
                        progress("Запускаем "+v+"…");
                        using(var game=Run(root,v,""))game.WaitForExit();
                    }
                });
                status.Text="Готово. Повторный запуск: Nightweave.exe из папки игры.";
            }catch(Exception e){status.Text="Не удалось: "+e.Message;MessageBox.Show(form,e.Message,"Nightweave",MessageBoxButtons.OK,MessageBoxIcon.Warning);}
            finally{busy=false;play.Enabled=true;path.Enabled=true;browse.Enabled=true;}
        };
        Application.Run(form);return 0;
    }
}

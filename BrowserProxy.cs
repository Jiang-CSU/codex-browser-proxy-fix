using System;
using System.Diagnostics;
using System.IO;
using System.Text.RegularExpressions;
using System.Linq;
class CodexBrowserProxy {
    static string Quote(string a) {
        return "\"" + Regex.Replace(Regex.Replace(a, @"(\\*)""", "$1$1\\\""), @"(\\+)$", "$1$1") + "\"";
    }
    static int Main(string[] args) {
        try {
            string node=Environment.GetEnvironmentVariable("NODE_REPL_NODE_PATH");
            string app=Environment.GetEnvironmentVariable("CODEX_CLI_PATH");
            string root=Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            string store=Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles)+@"\WindowsApps\OpenAI.Codex_";
            string local=root+@"\AppData\Local\OpenAI\Codex\runtimes\cua_node\";
            string exe=null;
            foreach(string path in new[]{node,app}) {
                if(String.IsNullOrWhiteSpace(path)||!Path.IsPathRooted(path))continue;
                string dir=Path.GetDirectoryName(Path.GetFullPath(path));
                if(path==app)dir=Path.Combine(dir,@"cua_node\bin");
                if(!(Regex.IsMatch(dir,"^"+Regex.Escape(store)+@"[0-9.]+_\w+__2p2nqsd0c76g0\\app\\resources\\cua_node\\bin$",RegexOptions.IgnoreCase)
                        || Regex.IsMatch(dir,"^"+Regex.Escape(local)+@"[a-f0-9]+\\bin$",RegexOptions.IgnoreCase)))continue;
                string candidate=Path.Combine(dir,"node_repl.exe");
                if(File.Exists(candidate)){exe=candidate;break;}
            }
            if(exe==null)throw new Exception("Codex runtime not found");
            bool browser=args.Contains("--require-browser-access");
            if(browser) {
                // The installer validates the port and substitutes this literal at build time.
                const string proxy = "http://127.0.0.1:__PORT__";
                foreach(string k in new[]{"HTTP_PROXY","HTTPS_PROXY","ALL_PROXY"}) Environment.SetEnvironmentVariable(k,proxy);
                Environment.SetEnvironmentVariable("NO_PROXY","localhost,127.0.0.1,::1,[::1]");
                Environment.SetEnvironmentVariable("NODE_USE_ENV_PROXY","1");
            }
            if(args.Contains("--proxy-self-test")){Console.WriteLine("browser="+browser+" localProxy="+(Environment.GetEnvironmentVariable("HTTPS_PROXY")=="http://127.0.0.1:__PORT__"));return 0;}
            var info=new ProcessStartInfo(exe,String.Join(" ",args.Select(Quote))){UseShellExecute=false};
            using(var p=Process.Start(info)){p.WaitForExit();return p.ExitCode;}
        } catch(Exception e){Console.Error.WriteLine(e.Message);return 1;}
    }
}

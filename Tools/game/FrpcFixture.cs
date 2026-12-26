// A console-only, offline stand-in for the official Windows client.
// No network primitives. Reject any command line other than the game profile.
using System;
using System.IO;
using System.Text;
using System.Threading;
public class FrpcFixture {
    public static int Main(string[] args) {
        if (args.Length != 6 || args[0] != "-c" || !File.Exists(args[1]) ||
            args[2] != "-n" || args[3] != "--disable_log_color" ||
            args[4] != "--log_level" || args[5] != "info") return 2;
        Console.OutputEncoding = new UTF8Encoding(false);
        string test = Path.GetFileNameWithoutExtension(args[1]);
        if (test == "closed") return 3;
        if (test == "busy") Console.Error.WriteLine("proxy conflict [private fixture]");
        else if (test == "offline") Console.Error.WriteLine("login to server failed [private fixture]");
        else if (test != "timeout") {
            Console.WriteLine("login to server success");
            Thread.Sleep(250);
            Console.Write("UDP \u96a7\u9053\u542f");
            Thread.Sleep(80);
            Console.WriteLine("\u52a8\u6210\u529f \u4f7f\u7528 >>edge.example:33301<<");
            if (test == "reconnect") {
                Thread.Sleep(300);
                Console.WriteLine("read from control connection EOF");
                Thread.Sleep(300);
                Console.WriteLine("Your UDP proxy is available now. Use >>second.example:33301<< to connect.");
            }
        }
        Thread.Sleep(15000);
        return 0;
    }
}

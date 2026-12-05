using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

internal static class RmbWatch
{
    [DllImport("user32.dll")]
    private static extern short GetAsyncKeyState(int vKey);

    private static void WriteFlag(string path, char value)
    {
        for (int attempt = 0; attempt < 5; attempt++)
        {
            try
            {
                using (var stream = new FileStream(path, FileMode.Create, FileAccess.Write, FileShare.ReadWrite))
                {
                    stream.WriteByte((byte)value);
                }
                return;
            }
            catch (IOException)
            {
                Thread.Sleep(2);
            }
        }
    }

    private static int Main(string[] args)
    {
        if (args.Length < 1 || string.IsNullOrEmpty(args[0]))
        {
            return 2;
        }

        bool created;
        using (var mutex = new Mutex(true, "Local\\TypeWeaponWheelRmb", out created))
        {
            if (!created)
            {
                return 0;
            }

            string dir = args[0];
            Directory.CreateDirectory(dir);
            string flag = Path.Combine(dir, "rmb.txt");
            string alive = Path.Combine(dir, "alive.txt");
            char last = '\0';
            while (true)
            {
                if (!File.Exists(alive))
                {
                    break;
                }
                if ((DateTime.UtcNow - File.GetLastWriteTimeUtc(alive)).TotalSeconds > 2.5)
                {
                    break;
                }
                bool down = (GetAsyncKeyState(0x02) & 0x8000) != 0;
                char now = down ? '1' : '0';
                if (now != last)
                {
                    WriteFlag(flag, now);
                    last = now;
                }
                Thread.Sleep(8);
            }
            WriteFlag(flag, '0');
            return 0;
        }
    }
}

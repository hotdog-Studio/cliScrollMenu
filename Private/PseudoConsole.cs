using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32.SafeHandles;

namespace CliScrollMenu
{
    // A program that runs on a pseudo console. That is a console without a window: the program
    // can not tell it from a real one, so it can ask for a key, draw a menu or move the cursor.
    // What it puts on its screen comes out of Read as text with escape codes, and what goes
    // into Write arrives as if it was typed.
    //
    // Needs Windows 10 version 1809 or later, the ones before that have no pseudo console.
    public sealed class PseudoConsole : IDisposable
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct COORD
        {
            public short X;
            public short Y;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct STARTUPINFO
        {
            public int cb;
            public string lpReserved;
            public string lpDesktop;
            public string lpTitle;
            public int dwX;
            public int dwY;
            public int dwXSize;
            public int dwYSize;
            public int dwXCountChars;
            public int dwYCountChars;
            public int dwFillAttribute;
            public int dwFlags;
            public short wShowWindow;
            public short cbReserved2;
            public IntPtr lpReserved2;
            public IntPtr hStdInput;
            public IntPtr hStdOutput;
            public IntPtr hStdError;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct STARTUPINFOEX
        {
            public STARTUPINFO StartupInfo;
            public IntPtr lpAttributeList;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct PROCESS_INFORMATION
        {
            public IntPtr hProcess;
            public IntPtr hThread;
            public int dwProcessId;
            public int dwThreadId;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct JOBOBJECT_BASIC_LIMIT_INFORMATION
        {
            public long PerProcessUserTimeLimit;
            public long PerJobUserTimeLimit;
            public uint LimitFlags;
            public UIntPtr MinimumWorkingSetSize;
            public UIntPtr MaximumWorkingSetSize;
            public uint ActiveProcessLimit;
            public UIntPtr Affinity;
            public uint PriorityClass;
            public uint SchedulingClass;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct IO_COUNTERS
        {
            public ulong ReadOperationCount;
            public ulong WriteOperationCount;
            public ulong OtherOperationCount;
            public ulong ReadTransferCount;
            public ulong WriteTransferCount;
            public ulong OtherTransferCount;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION
        {
            public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation;
            public IO_COUNTERS IoInfo;
            public UIntPtr ProcessMemoryLimit;
            public UIntPtr JobMemoryLimit;
            public UIntPtr PeakProcessMemoryUsed;
            public UIntPtr PeakJobMemoryUsed;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CreatePipe(out SafeFileHandle read, out SafeFileHandle write, IntPtr attributes, int size);

        [DllImport("kernel32.dll")]
        private static extern int CreatePseudoConsole(COORD size, SafeFileHandle input, SafeFileHandle output, uint flags, out IntPtr console);

        [DllImport("kernel32.dll")]
        private static extern int ResizePseudoConsole(IntPtr console, COORD size);

        [DllImport("kernel32.dll")]
        private static extern void ClosePseudoConsole(IntPtr console);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr previous, IntPtr returnSize);

        [DllImport("kernel32.dll")]
        private static extern void DeleteProcThreadAttributeList(IntPtr list);

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern bool CreateProcessW(string application, StringBuilder commandLine, IntPtr processAttributes, IntPtr threadAttributes, bool inheritHandles, uint flags, IntPtr environment, string directory, ref STARTUPINFOEX startup, out PROCESS_INFORMATION information);

        [DllImport("kernel32.dll")]
        private static extern uint ResumeThread(IntPtr thread);

        [DllImport("kernel32.dll")]
        private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

        [DllImport("kernel32.dll")]
        private static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);

        [DllImport("kernel32.dll")]
        private static extern bool TerminateProcess(IntPtr process, uint exitCode);

        [DllImport("kernel32.dll")]
        private static extern bool CloseHandle(IntPtr handle);

        [DllImport("kernel32.dll")]
        private static extern bool SetConsoleCtrlHandler(IntPtr handler, bool add);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr CreateJobObject(IntPtr attributes, string name);

        [DllImport("kernel32.dll")]
        private static extern bool SetInformationJobObject(IntPtr job, int kind, ref JOBOBJECT_EXTENDED_LIMIT_INFORMATION information, int size);

        [DllImport("kernel32.dll")]
        private static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);

        [DllImport("kernel32.dll")]
        private static extern bool TerminateJobObject(IntPtr job, uint exitCode);

        private const int PseudoConsoleAttribute = 0x00020016;
        private const int UseStdHandles = 0x100;
        private const uint CreateSuspended = 0x4;
        private const uint UnicodeEnvironment = 0x400;
        private const uint ExtendedStartupInfo = 0x00080000;
        private const int ExtendedLimitInformation = 9;
        private const uint KillOnJobClose = 0x2000;
        private const uint Forever = 0xFFFFFFFF;

        // what a program that had to be ended exits with, which reads as -1
        private const uint KilledExitCode = 0xFFFFFFFF;
        // how long to wait for something that should take no time at all, in milliseconds
        private const int Patience = 5000;
        // The reader stops taking output while this many characters are waiting for Read, so a
        // program that prints faster than it gets shown can not fill the memory
        private const int MaxUnread = 1000000;

        // guards the handles and what is known about the program
        private readonly object gate = new object();
        // the pseudo console, zero once it is closed
        private IntPtr console;
        private IntPtr process;
        // the job the program and everything it starts is in, zero when there is none
        private IntPtr job;
        private int processId;
        private bool exited;
        private int exitCode;
        // Kill was what ended the program
        private bool killed;
        private bool disposed;

        private FileStream input;
        // One encoder for everything that gets typed. A character outside the first 65536
        // comes from the keyboard as two halves, and the first has to wait for the second
        private readonly Encoder encoder = Encoding.UTF8.GetEncoder();
        // What was typed and has not gone to the program yet. A thread of its own hands it
        // over: Windows takes nothing while output of the program waits to be read, and Write
        // must not hang on that. Also the lock for the encoder and the field below it
        private readonly Queue<byte[]> typed = new Queue<byte[]>();
        // nothing gets handed over anymore, the program is gone or this is being closed
        private bool typingDone;
        private Thread writer;
        private FileStream output;
        private Thread reader;
        private Thread watcher;
        // What the program sent and Read has not handed out yet. Also the lock for the three
        // fields below it
        private readonly StringBuilder unread = new StringBuilder();
        // the pseudo console is closed and everything it sent has been taken
        private bool outputDone;
        // nobody reads anymore, what still comes is thrown away
        private bool discard;

        private PseudoConsole()
        {
        }

        // Starts the program on a pseudo console of that size. Throws when that does not work
        public static PseudoConsole Start(string commandLine, string workingDirectory, int columns, int rows)
        {
            if (columns < 1 || rows < 1 || columns > short.MaxValue || rows > short.MaxValue)
            {
                throw new ArgumentException("A console can not be " + columns + " columns by " + rows + " rows.");
            }

            PseudoConsole result = new PseudoConsole();
            try
            {
                result.Open(commandLine, workingDirectory, columns, rows);
            }
            catch
            {
                result.Dispose();
                throw;
            }
            return result;
        }

        public int ProcessId
        {
            get { return processId; }
        }

        // The program has ended. What it sent last can still be on its way, see OutputEnded
        public bool HasExited
        {
            get
            {
                lock (gate)
                {
                    CheckExited();
                    return exited;
                }
            }
        }

        // Only means something once the program has ended
        public int ExitCode
        {
            get
            {
                lock (gate)
                {
                    CheckExited();
                    return exitCode;
                }
            }
        }

        // The program has ended and Read has handed out everything it sent
        public bool OutputEnded
        {
            get
            {
                lock (unread)
                {
                    return outputDone && unread.Length == 0;
                }
            }
        }

        // What the program sent since the last call, at most that many characters of it.
        // Empty when nothing came, it never waits
        public string Read(int maxChars)
        {
            lock (unread)
            {
                int count = Math.Min(maxChars, unread.Length);
                if (count <= 0)
                {
                    return "";
                }

                string text = unread.ToString(0, count);
                unread.Remove(0, count);
                // the reader may be waiting for room
                Monitor.PulseAll(unread);
                return text;
            }
        }

        // Gives the program something as if it was typed
        public void Write(string text)
        {
            if (string.IsNullOrEmpty(text) || input == null)
            {
                return;
            }

            lock (typed)
            {
                if (typingDone)
                {
                    return;
                }

                char[] chars = text.ToCharArray();
                byte[] bytes = new byte[Encoding.UTF8.GetMaxByteCount(chars.Length)];
                int count = encoder.GetBytes(chars, 0, chars.Length, bytes, 0, false);
                if (count == 0)
                {
                    // half a character, the encoder keeps it until the other half comes
                    return;
                }
                Array.Resize(ref bytes, count);
                typed.Enqueue(bytes);
                Monitor.PulseAll(typed);
            }
        }

        // Tells the program its screen has another size now
        public void Resize(int columns, int rows)
        {
            if (columns < 1 || rows < 1 || columns > short.MaxValue || rows > short.MaxValue)
            {
                return;
            }

            COORD size;
            size.X = (short)columns;
            size.Y = (short)rows;
            lock (gate)
            {
                if (console != IntPtr.Zero)
                {
                    ResizePseudoConsole(console, size);
                }
            }
        }

        // Ends the program and everything it started, without asking them anything
        public void Kill()
        {
            lock (gate)
            {
                CheckExited();
                if (exited || process == IntPtr.Zero)
                {
                    return;
                }

                killed = true;
                if (job != IntPtr.Zero)
                {
                    TerminateJobObject(job, KilledExitCode);
                }
                else
                {
                    // Without a job only the program itself can be ended. What it started goes
                    // when the pseudo console gets closed, which the watcher does next
                    TerminateProcess(process, KilledExitCode);
                }
                WaitForSingleObject(process, Patience);
                CheckExited();
            }
        }

        // Ends the program if it still runs and gives everything back to Windows
        public void Dispose()
        {
            lock (gate)
            {
                if (disposed)
                {
                    return;
                }
                disposed = true;
            }

            Kill();

            // nobody is going to call Read anymore, so the reader must not wait for that
            lock (unread)
            {
                discard = true;
                Monitor.PulseAll(unread);
            }

            // and nothing more gets typed
            lock (typed)
            {
                typingDone = true;
                Monitor.PulseAll(typed);
            }

            bool threadsEnded = true;
            if (watcher != null)
            {
                // it closes the pseudo console now that the program has ended
                threadsEnded = watcher.Join(Patience);
            }
            else
            {
                CloseConsole();
            }
            if (reader != null && !reader.Join(Patience))
            {
                threadsEnded = false;
            }

            // a writer that is stuck handing something over still uses the input
            bool writerEnded = writer == null || writer.Join(Patience);
            if (input != null && writerEnded)
            {
                try
                {
                    input.Dispose();
                }
                catch (IOException)
                {
                }
            }

            lock (gate)
            {
                if (job != IntPtr.Zero)
                {
                    CloseHandle(job);
                    job = IntPtr.Zero;
                }
                // A thread that did not end still uses these two. They are left to Windows
                // then, which takes them back when PowerShell ends
                if (threadsEnded)
                {
                    if (output != null)
                    {
                        output.Dispose();
                    }
                    if (process != IntPtr.Zero)
                    {
                        CloseHandle(process);
                        process = IntPtr.Zero;
                    }
                }
            }
        }

        private void Open(string commandLine, string workingDirectory, int columns, int rows)
        {
            SafeFileHandle inputRead = null;
            SafeFileHandle inputWrite = null;
            SafeFileHandle outputRead = null;
            SafeFileHandle outputWrite = null;
            IntPtr attributes = IntPtr.Zero;
            bool attributesReady = false;
            PROCESS_INFORMATION information = new PROCESS_INFORMATION();
            bool started = false;

            try
            {
                // one pipe for what gets typed and one for what the program shows
                if (!CreatePipe(out inputRead, out inputWrite, IntPtr.Zero, 0))
                {
                    throw Failed("CreatePipe");
                }
                if (!CreatePipe(out outputRead, out outputWrite, IntPtr.Zero, 0))
                {
                    throw Failed("CreatePipe");
                }

                COORD size;
                size.X = (short)columns;
                size.Y = (short)rows;
                int result = CreatePseudoConsole(size, inputRead, outputWrite, 0, out console);
                if (result != 0)
                {
                    console = IntPtr.Zero;
                    throw new Win32Exception(result, "CreatePseudoConsole failed with 0x" + result.ToString("x8") + ".");
                }

                // the list that tells Windows which console the program gets
                IntPtr listSize = IntPtr.Zero;
                InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref listSize);
                attributes = Marshal.AllocHGlobal(listSize);
                if (!InitializeProcThreadAttributeList(attributes, 1, 0, ref listSize))
                {
                    throw Failed("InitializeProcThreadAttributeList");
                }
                attributesReady = true;
                if (!UpdateProcThreadAttribute(attributes, 0, (IntPtr)PseudoConsoleAttribute, console, (IntPtr)IntPtr.Size, IntPtr.Zero, IntPtr.Zero))
                {
                    throw Failed("UpdateProcThreadAttribute");
                }

                STARTUPINFOEX startup = new STARTUPINFOEX();
                startup.StartupInfo.cb = Marshal.SizeOf(typeof(STARTUPINFOEX));
                // Says the program gets its input and output from here, and then gives it none.
                // Without this a program that is started by a PowerShell whose own output goes
                // to a file or a pipe writes there too, and not to the pseudo console
                startup.StartupInfo.dwFlags = UseStdHandles;
                startup.lpAttributeList = attributes;

                // A PowerShell that was started to ignore ctrl+c hands that on to what it starts,
                // and the program would never see the ctrl+c that gets typed for it
                SetConsoleCtrlHandler(IntPtr.Zero, false);

                // it does not run yet, so it can be put in the job before it starts anything
                uint flags = CreateSuspended | UnicodeEnvironment | ExtendedStartupInfo;
                if (!CreateProcessW(null, new StringBuilder(commandLine), IntPtr.Zero, IntPtr.Zero, false, flags, IntPtr.Zero, workingDirectory, ref startup, out information))
                {
                    throw Failed("CreateProcess");
                }
                process = information.hProcess;
                processId = information.dwProcessId;

                AddToJob();
                ResumeThread(information.hThread);

                input = new FileStream(inputWrite, FileAccess.Write, 4096, false);
                output = new FileStream(outputRead, FileAccess.Read, 4096, false);
                started = true;
            }
            finally
            {
                if (information.hThread != IntPtr.Zero)
                {
                    CloseHandle(information.hThread);
                }
                if (attributesReady)
                {
                    DeleteProcThreadAttributeList(attributes);
                }
                if (attributes != IntPtr.Zero)
                {
                    Marshal.FreeHGlobal(attributes);
                }
                // the pseudo console has its own copies of these two
                if (inputRead != null)
                {
                    inputRead.Dispose();
                }
                if (outputWrite != null)
                {
                    outputWrite.Dispose();
                }
                if (!started)
                {
                    if (inputWrite != null)
                    {
                        inputWrite.Dispose();
                    }
                    if (outputRead != null)
                    {
                        outputRead.Dispose();
                    }
                }
            }

            reader = new Thread(ReadOutput);
            reader.IsBackground = true;
            reader.Start();
            watcher = new Thread(WatchProcess);
            watcher.IsBackground = true;
            watcher.Start();
            writer = new Thread(WriteInput);
            writer.IsBackground = true;
            writer.Start();
        }

        // Puts the program in a job that Windows ends when nobody holds it anymore. Only this
        // PowerShell does, so a program that still runs goes with everything it started when
        // PowerShell is closed or ended. It is also how Kill gets all of them. Without a job
        // it still works, only less sure
        private void AddToJob()
        {
            IntPtr handle = CreateJobObject(IntPtr.Zero, null);
            if (handle == IntPtr.Zero)
            {
                return;
            }

            JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
            limits.BasicLimitInformation.LimitFlags = KillOnJobClose;
            int size = Marshal.SizeOf(typeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION));
            if (SetInformationJobObject(handle, ExtendedLimitInformation, ref limits, size) && AssignProcessToJobObject(handle, process))
            {
                job = handle;
            }
            else
            {
                CloseHandle(handle);
            }
        }

        // Looks if the program has ended and keeps its exit code when it has. Call it with the
        // gate held
        private void CheckExited()
        {
            if (exited || process == IntPtr.Zero)
            {
                return;
            }
            if (WaitForSingleObject(process, 0) != 0)
            {
                return;
            }

            uint code;
            GetExitCodeProcess(process, out code);
            exitCode = unchecked((int)code);
            exited = true;

            if (!killed && job != IntPtr.Zero)
            {
                // It ended by itself. Something it started and left running, an editor or a
                // browser, is meant to stay, so the job no longer ends what is in it
                JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
                int size = Marshal.SizeOf(typeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION));
                SetInformationJobObject(job, ExtendedLimitInformation, ref limits, size);
                CloseHandle(job);
                job = IntPtr.Zero;
            }
        }

        private void CloseConsole()
        {
            IntPtr handle;
            lock (gate)
            {
                handle = console;
                console = IntPtr.Zero;
            }
            if (handle != IntPtr.Zero)
            {
                ClosePseudoConsole(handle);
            }
        }

        // Runs on a thread of its own. Waits for the program to end and closes the pseudo
        // console, which is what makes the output end. Windows can take as long over closing
        // as there is output that nobody took yet, so the thread that calls Read must never
        // be the one that closes
        private void WatchProcess()
        {
            try
            {
                WaitForSingleObject(process, Forever);
                lock (gate)
                {
                    CheckExited();
                }
                CloseConsole();
            }
            catch (Exception)
            {
                // nothing can be done about it here. It must not get out either, an error
                // that leaves a thread ends PowerShell
            }
        }

        // Runs on a thread of its own and hands what was typed to the program, in the order
        // it was typed
        private void WriteInput()
        {
            try
            {
                while (true)
                {
                    byte[] bytes;
                    lock (typed)
                    {
                        while (typed.Count == 0 && !typingDone)
                        {
                            Monitor.Wait(typed);
                        }
                        if (typingDone)
                        {
                            break;
                        }
                        bytes = typed.Dequeue();
                    }
                    input.Write(bytes, 0, bytes.Length);
                    input.Flush();
                }
            }
            catch (Exception)
            {
                // the program has ended and took its console with it, nobody is left to tell
            }

            lock (typed)
            {
                typingDone = true;
                typed.Clear();
            }
        }

        // Runs on a thread of its own and takes what the program shows, until the pseudo
        // console is closed
        private void ReadOutput()
        {
            // one decoder for all of it, a read can end in the middle of a character
            Decoder decoder = Encoding.UTF8.GetDecoder();
            byte[] bytes = new byte[8192];
            char[] chars = new char[Encoding.UTF8.GetMaxCharCount(bytes.Length)];

            try
            {
                while (true)
                {
                    int count = output.Read(bytes, 0, bytes.Length);
                    if (count <= 0)
                    {
                        break;
                    }

                    int length = decoder.GetChars(bytes, 0, count, chars, 0);
                    lock (unread)
                    {
                        if (!discard)
                        {
                            unread.Append(chars, 0, length);
                        }
                        while (unread.Length > MaxUnread && !discard)
                        {
                            Monitor.Wait(unread);
                        }
                    }
                }
            }
            catch (Exception)
            {
                // The other end of the pipe is gone, which is also an end. So is anything
                // else that goes wrong in here, it must not get out of the thread
            }

            lock (unread)
            {
                outputDone = true;
            }
        }

        private static Win32Exception Failed(string what)
        {
            int error = Marshal.GetLastWin32Error();
            return new Win32Exception(error, what + " failed: " + new Win32Exception(error).Message);
        }
    }
}

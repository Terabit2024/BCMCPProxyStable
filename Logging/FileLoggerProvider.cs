namespace BcMCPProxy.Logging;

using Microsoft.Extensions.Logging;

public sealed class FileLoggerProvider : ILoggerProvider
{
    private const long MaxLogBytes = 10 * 1024 * 1024;
    private readonly object sync = new();
    private readonly string logPath;

    public FileLoggerProvider()
    {
        var directory = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "BcMCPProxyStable",
            "Logs");
        Directory.CreateDirectory(directory);
        logPath = Path.Combine(directory, "proxy.log");
    }

    public ILogger CreateLogger(string categoryName) => new FileLogger(this, categoryName);

    internal void Write(string category, LogLevel level, string message, Exception? exception)
    {
        lock (sync)
        {
            if (File.Exists(logPath) && new FileInfo(logPath).Length >= MaxLogBytes)
            {
                File.Move(logPath, logPath + ".1", overwrite: true);
            }

            var line = $"{DateTimeOffset.Now:O} [{level}] {category}: {message}";
            if (exception is not null)
            {
                line += Environment.NewLine + exception;
            }

            File.AppendAllText(logPath, line + Environment.NewLine);
        }
    }

    public void Dispose() { }

    private sealed class FileLogger(FileLoggerProvider provider, string category) : ILogger
    {
        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;
        public bool IsEnabled(LogLevel logLevel) => logLevel >= LogLevel.Information;

        public void Log<TState>(
            LogLevel logLevel,
            EventId eventId,
            TState state,
            Exception? exception,
            Func<TState, Exception?, string> formatter)
        {
            if (IsEnabled(logLevel))
            {
                provider.Write(category, logLevel, formatter(state, exception), exception);
            }
        }
    }
}

using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using BcMCPProxy.Models;
using BcMCPProxy.Runtime;
using BcMCPProxy.Auth;
using BcMCPProxy.Logging;
using Microsoft.Extensions.Options;

var host = Host.CreateDefaultBuilder(args)
    .ConfigureServices((context, services) =>
    {
        services.Configure<ConfigOptions>(context.Configuration);
        services.AddSingleton<MCPServerProxy>();
        services.AddSingleton<IAuthenticationServiceFactory, AuthenticationServiceFactory>();
        services.AddSingleton<IUpstreamMcpClientManager, UpstreamMcpClientManager>();
        services.AddSingleton<IMcpServerOptionsFactory, McpServerOptionsFactory>();
    })
    .ConfigureLogging(logging =>
    {
        logging.ClearProviders();
        logging.SetMinimumLevel(LogLevel.Information);
        logging.AddProvider(new FileLoggerProvider());
    })
    .Build();

try
{
    var options = host.Services.GetRequiredService<IOptions<ConfigOptions>>().Value;
    if (options.Login)
    {
        var upstream = host.Services.GetRequiredService<IUpstreamMcpClientManager>();
        await upstream.AuthenticateAsync();
        Console.Error.WriteLine("Business Central authentication completed successfully.");
        return;
    }

    var app = host.Services.GetRequiredService<MCPServerProxy>();
    await app.RunAsync();
}
catch (Exception ex)
{
    Console.Error.WriteLine($"BcMCPProxy fatal error: {ex.Message}");
    Environment.ExitCode = 1;
}

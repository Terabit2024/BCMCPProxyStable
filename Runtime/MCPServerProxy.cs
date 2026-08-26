namespace BcMCPProxy.Runtime;

using BcMCPProxy.Models;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using ModelContextProtocol.Server;

/// <summary>
/// Main proxy server that bridges MCP clients with Business Central OData services.
/// </summary>
public class MCPServerProxy
{
    private readonly ConfigOptions configOptions;
    private readonly ILoggerFactory loggerFactory;
    private readonly ILogger<MCPServerProxy> logger;
    private readonly IMcpServerOptionsFactory mcpServerOptionsFactory;

    public MCPServerProxy(
        IOptions<ConfigOptions> options,
        ILoggerFactory loggerFactory,
        IMcpServerOptionsFactory mcpServerOptionsFactory)
    {
        configOptions = options.Value;
        this.loggerFactory = loggerFactory;
        logger = loggerFactory.CreateLogger<MCPServerProxy>();
        this.mcpServerOptionsFactory = mcpServerOptionsFactory;
    }

    public async Task RunAsync()
    {
        if (configOptions.Debug)
        {
            logger.LogInformation("Debug mode enabled, launching debugger");
            System.Diagnostics.Debugger.Launch();
        }

        try
        {
            // Start stdio immediately. Upstream authentication/connection is lazy so Claude's
            // initialize handshake is never blocked by an interactive login.
            var options = mcpServerOptionsFactory.GetMcpServerOptions(configOptions);

            logger.LogInformation("Starting MCP server {ServerName} version {ServerVersion}",
                configOptions.ServerName, configOptions.ServerVersion);

            await using McpServer server = McpServer.Create(
                new StdioServerTransport(configOptions.ServerName),
                options,
                loggerFactory);

            await server.RunAsync();
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Fatal error in MCP server proxy");
            throw;
        }
    }
}

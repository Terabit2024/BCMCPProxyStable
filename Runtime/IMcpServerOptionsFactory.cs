namespace BcMCPProxy.Runtime;

using BcMCPProxy.Models;
using ModelContextProtocol.Server;

/// <summary>
/// Factory for creating MCP server options.
/// </summary>
public interface IMcpServerOptionsFactory
{
    /// <summary>
    /// Creates MCP server options configured with reconnectable upstream handlers.
    /// </summary>
    McpServerOptions GetMcpServerOptions(ConfigOptions configOptions);
}

namespace BcMCPProxy.Runtime;

using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

public interface IUpstreamMcpClientManager : IAsyncDisposable
{
    Task AuthenticateAsync(CancellationToken cancellationToken = default);
    Task<IList<McpClientTool>> ListToolsAsync(CancellationToken cancellationToken = default);
    Task<CallToolResult> CallToolAsync(
        string toolName,
        IReadOnlyDictionary<string, object?>? arguments,
        CancellationToken cancellationToken = default);
}

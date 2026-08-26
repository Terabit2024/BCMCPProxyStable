namespace BcMCPProxy.Runtime;

using BcMCPProxy.Auth;
using BcMCPProxy.Models;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Web;

internal sealed class UpstreamMcpClientManager : IUpstreamMcpClientManager
{
    private const string ClientApplicationHeaderName = "X-Client-Application";
    private const string ClientApplicationHeaderValue = "BcMCPProxyStable";

    private readonly ConfigOptions options;
    private readonly ILoggerFactory loggerFactory;
    private readonly ILogger<UpstreamMcpClientManager> logger;
    private readonly IAuthenticationService? authenticationService;
    private readonly SemaphoreSlim connectionLock = new(1, 1);

    private HttpClient? httpClient;
    private McpClient? client;
    private bool disposed;

    public UpstreamMcpClientManager(
        IOptions<ConfigOptions> options,
        ILoggerFactory loggerFactory,
        IAuthenticationServiceFactory authenticationServiceFactory)
    {
        this.options = options.Value;
        this.loggerFactory = loggerFactory;
        logger = loggerFactory.CreateLogger<UpstreamMcpClientManager>();

        ArgumentException.ThrowIfNullOrWhiteSpace(this.options.TenantId);
        ArgumentException.ThrowIfNullOrWhiteSpace(this.options.ClientId);
        ArgumentException.ThrowIfNullOrWhiteSpace(this.options.Environment);
        ArgumentException.ThrowIfNullOrWhiteSpace(this.options.Company);
        if (this.options.ConnectionTimeoutSeconds <= 0 || this.options.ToolTimeoutSeconds <= 0)
        {
            throw new ArgumentOutOfRangeException(nameof(options), "Timeout values must be positive.");
        }

        if (string.IsNullOrWhiteSpace(this.options.CustomAuthHeader))
        {
            var cacheId = $"{Sanitize(this.options.TenantId)}_{Sanitize(this.options.Environment)}";
            authenticationService = authenticationServiceFactory.GetAuthenticationService(
                loggerFactory,
                [this.options.TokenScope],
                cacheId,
                "token-cache",
                this.options.ClientId);
        }
        else
        {
            logger.LogWarning("A static custom bearer token is configured. It cannot be refreshed automatically.");
        }
    }

    public async Task AuthenticateAsync(CancellationToken cancellationToken = default)
    {
        ThrowIfDisposed();
        if (authenticationService is null)
        {
            logger.LogInformation("Static bearer token mode does not require an interactive login.");
            return;
        }

        await authenticationService.AcquireTokenAsync();
    }

    public Task<IList<McpClientTool>> ListToolsAsync(CancellationToken cancellationToken = default) =>
        ExecuteWithReconnectAsync(
            static (mcpClient, ct) => mcpClient.ListToolsAsync(cancellationToken: ct).AsTask(),
            cancellationToken);

    public Task<CallToolResult> CallToolAsync(
        string toolName,
        IReadOnlyDictionary<string, object?>? arguments,
        CancellationToken cancellationToken = default) =>
        ExecuteWithReconnectAsync(
            (mcpClient, ct) => mcpClient.CallToolAsync(toolName, arguments, cancellationToken: ct).AsTask(),
            cancellationToken);

    private async Task<T> ExecuteWithReconnectAsync<T>(
        Func<McpClient, CancellationToken, Task<T>> operation,
        CancellationToken cancellationToken)
    {
        for (var attempt = 0; attempt < 2; attempt++)
        {
            var activeClient = await GetClientAsync(cancellationToken);
            try
            {
                return await operation(activeClient, cancellationToken);
            }
            catch (Exception ex) when (attempt == 0 && ShouldReconnect(ex, cancellationToken))
            {
                logger.LogWarning(ex, "Upstream MCP operation failed; creating a fresh Business Central session and retrying once.");
                await InvalidateAsync(activeClient);
                await Task.Delay(TimeSpan.FromSeconds(options.ReconnectDelaySeconds), cancellationToken);
            }
        }

        throw new InvalidOperationException("The reconnect retry loop exited unexpectedly.");
    }

    private async Task<McpClient> GetClientAsync(CancellationToken cancellationToken)
    {
        ThrowIfDisposed();
        var current = client;
        if (current is not null && !current.Completion.IsCompleted)
        {
            return current;
        }

        await connectionLock.WaitAsync(cancellationToken);
        try
        {
            current = client;
            if (current is not null && !current.Completion.IsCompleted)
            {
                return current;
            }

            if (current is not null)
            {
                client = null;
                await current.DisposeAsync();
            }

            httpClient ??= CreateHttpClient();
            var endpoint = BuildEndpointUri();
            var transportOptions = new HttpClientTransportOptions
            {
                Name = options.ServerName,
                Endpoint = endpoint,
                TransportMode = HttpTransportMode.StreamableHttp,
                AdditionalHeaders = BuildAdditionalHeaders(),
                ConnectionTimeout = TimeSpan.FromSeconds(options.ConnectionTimeoutSeconds),
                MaxReconnectionAttempts = options.MaxReconnectAttempts,
                DefaultReconnectionInterval = TimeSpan.FromSeconds(options.ReconnectDelaySeconds)
            };

            logger.LogInformation("Creating Business Central MCP session at {Endpoint}.", endpoint);
            var transport = new HttpClientTransport(transportOptions, httpClient, loggerFactory);
            using var connectCts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            connectCts.CancelAfter(TimeSpan.FromSeconds(options.ConnectionTimeoutSeconds));
            current = await McpClient.CreateAsync(transport, loggerFactory: loggerFactory, cancellationToken: connectCts.Token);
            client = current;
            _ = MonitorCompletionAsync(current);
            logger.LogInformation("Business Central MCP session connected.");
            return current;
        }
        finally
        {
            connectionLock.Release();
        }
    }

    private async Task MonitorCompletionAsync(McpClient observedClient)
    {
        try
        {
            var details = await observedClient.Completion;
            logger.LogWarning(
                details.Exception,
                "Business Central MCP session completed. HTTP status: {StatusCode}.",
                (details as HttpClientCompletionDetails)?.HttpStatusCode);

            await connectionLock.WaitAsync();
            try
            {
                if (ReferenceEquals(client, observedClient))
                {
                    client = null;
                }
            }
            finally
            {
                connectionLock.Release();
            }

            await observedClient.DisposeAsync();
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Error while monitoring the upstream MCP session.");
        }
    }

    private async Task InvalidateAsync(McpClient expectedClient)
    {
        McpClient? toDispose = null;
        await connectionLock.WaitAsync();
        try
        {
            if (ReferenceEquals(client, expectedClient))
            {
                toDispose = client;
                client = null;
            }
        }
        finally
        {
            connectionLock.Release();
        }

        if (toDispose is not null)
        {
            await toDispose.DisposeAsync();
        }
    }

    private HttpClient CreateHttpClient()
    {
        HttpMessageHandler innerHandler = new SocketsHttpHandler
        {
            KeepAlivePingDelay = TimeSpan.FromSeconds(30),
            KeepAlivePingTimeout = TimeSpan.FromSeconds(15),
            KeepAlivePingPolicy = HttpKeepAlivePingPolicy.Always,
            PooledConnectionLifetime = TimeSpan.FromMinutes(30),
            EnableMultipleHttp2Connections = true
        };

        if (authenticationService is not null)
        {
            innerHandler = new AuthenticationHandler(authenticationService, loggerFactory)
            {
                InnerHandler = innerHandler
            };
        }

        var result = new HttpClient(innerHandler)
        {
            Timeout = Timeout.InfiniteTimeSpan,
            DefaultRequestVersion = HttpVersion.Version20,
            DefaultVersionPolicy = HttpVersionPolicy.RequestVersionOrHigher
        };

        if (authenticationService is null)
        {
            result.DefaultRequestHeaders.Authorization =
                new AuthenticationHeaderValue("Bearer", options.CustomAuthHeader);
        }

        return result;
    }

    private Uri BuildEndpointUri()
    {
        var baseUrl = options.Url.TrimEnd('/');
        return options.UseLegacyEndpoint
            ? new Uri($"{baseUrl}/v2.0/{Uri.EscapeDataString(options.Environment)}/mcp")
            : new Uri(baseUrl);
    }

    private Dictionary<string, string> BuildAdditionalHeaders()
    {
        var headers = new Dictionary<string, string>
        {
            ["Company"] = EncodeHeaderValue(HttpUtility.UrlDecode(options.Company)),
            [ClientApplicationHeaderName] = ClientApplicationHeaderValue
        };

        if (!options.UseLegacyEndpoint)
        {
            headers["TenantId"] = options.TenantId;
            headers["EnvironmentName"] = options.Environment;
        }

        if (!string.IsNullOrWhiteSpace(options.ConfigurationName))
        {
            headers["ConfigurationName"] = EncodeHeaderValue(HttpUtility.UrlDecode(options.ConfigurationName));
        }

        return headers;
    }

    private static bool ShouldReconnect(Exception exception, CancellationToken callerToken)
    {
        if (callerToken.IsCancellationRequested)
        {
            return false;
        }

        if (exception is ClientTransportClosedException or IOException)
        {
            return true;
        }

        if (exception is HttpRequestException httpException)
        {
            return httpException.StatusCode is null
                or HttpStatusCode.Unauthorized
                or HttpStatusCode.NotFound
                or HttpStatusCode.RequestTimeout
                or HttpStatusCode.TooManyRequests
                or >= HttpStatusCode.InternalServerError;
        }

        return exception is TaskCanceledException;
    }

    public async ValueTask DisposeAsync()
    {
        if (disposed)
        {
            return;
        }

        disposed = true;
        McpClient? activeClient;
        await connectionLock.WaitAsync();
        try
        {
            activeClient = client;
            client = null;
        }
        finally
        {
            connectionLock.Release();
        }

        if (activeClient is not null)
        {
            await activeClient.DisposeAsync();
        }

        httpClient?.Dispose();
        connectionLock.Dispose();
    }

    private void ThrowIfDisposed() => ObjectDisposedException.ThrowIf(disposed, this);

    private static string Sanitize(string value) =>
        string.Concat(value.Select(ch => char.IsLetterOrDigit(ch) ? ch : '_'));

    private static string EncodeHeaderValue(string value) =>
        value.All(ch => ch <= 0x7f)
            ? value
            : $"=?base64?{Convert.ToBase64String(Encoding.UTF8.GetBytes(value))}?=";

    private sealed class AuthenticationHandler : DelegatingHandler
    {
        private readonly IAuthenticationService authenticationService;
        private readonly ILogger<AuthenticationHandler> logger;

        public AuthenticationHandler(IAuthenticationService authenticationService, ILoggerFactory loggerFactory)
        {
            this.authenticationService = authenticationService;
            logger = loggerFactory.CreateLogger<AuthenticationHandler>();
        }

        protected override async Task<HttpResponseMessage> SendAsync(
            HttpRequestMessage request,
            CancellationToken cancellationToken)
        {
            var token = await authenticationService.AcquireTokenAsync();
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
            logger.LogDebug("Added a refreshed authentication token to {RequestUri}.", request.RequestUri);
            return await base.SendAsync(request, cancellationToken);
        }
    }
}

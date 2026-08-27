namespace BcMCPProxy.Models;

/// <summary>
/// Configuration options for the BcMCPProxy application.
/// </summary>
public class ConfigOptions
{
    // Default configuration constants
    public const string DefaultServerName = "BcMCPProxy";
    public const string DefaultServerVersion = "3.2.0-stable";
    public const string DefaultTokenScope = "https://api.businesscentral.dynamics.com/user_impersonation";
    public const string DefaultUrl = "https://mcp.businesscentral.dynamics.com";
    public const string DefaultEnvironment = "Production";

    public string ServerName { get; set; } = DefaultServerName;
    public string ServerVersion { get; set; } = DefaultServerVersion;
    public required string TenantId { get; set; }
    public required string ClientId { get; set; }
    public string TokenScope { get; set; } = DefaultTokenScope;
    public string Url { get; set; } = DefaultUrl;
    public string Environment { get; set; } = DefaultEnvironment;

    public required string Company { get; set; }
    public string? ConfigurationName { get; set; }
    public string? CustomAuthHeader { get; set; }

    /// <summary>Authenticate and populate the secure token cache, then exit.</summary>
    public bool Login { get; set; }

    /// <summary>
    /// Optional temporary JSON file used by the GUI installer to receive the short-lived
    /// device code and verification URL. The installer deletes the file after login.
    /// </summary>
    public string? DeviceCodeOutputFile { get; set; }

    /// <summary>Use the historical api.businesscentral.dynamics.com/v2.0/{environment}/mcp endpoint.</summary>
    public bool UseLegacyEndpoint { get; set; }

    public int ConnectionTimeoutSeconds { get; set; } = 90;
    public int ToolTimeoutSeconds { get; set; } = 300;
    public int MaxReconnectAttempts { get; set; } = 20;
    public int ReconnectDelaySeconds { get; set; } = 2;

    public bool Debug { get; set; }
    public bool EnableHttpLogging { get; set; }
    public bool EnableMsalLogging { get; set; }
}

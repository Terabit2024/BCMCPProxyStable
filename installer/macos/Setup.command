#!/bin/bash

set -euo pipefail

REPOSITORY="Terabit2024/BCMCPProxyStable"
SERVER_NAME="bc-mcp-proxy-stable"
OLD_SERVER_NAME="bc-mcp-proxy-advennew"
CLAUDE_CONFIG="$HOME/Library/Application Support/Claude/claude_desktop_config.json"
TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/bcmcp-proxy-installer.XXXXXX")"

cleanup() {
  rm -rf "$TEMP_ROOT"
}
trap cleanup EXIT

status() {
  printf '\n==> %s\n' "$1"
}

fail() {
  printf '\nInstallation failed: %s\n' "$1" >&2
  /usr/bin/osascript - "$1" <<'APPLESCRIPT' >/dev/null 2>&1 || true
on run argv
  display alert "BC MCP Proxy Stable" message (item 1 of argv) as critical
end run
APPLESCRIPT
  exit 1
}

prompt_value() {
  local title="$1"
  local message="$2"
  local default_value="$3"
  /usr/bin/osascript - "$title" "$message" "$default_value" <<'APPLESCRIPT'
on run argv
  set dialogTitle to item 1 of argv
  set dialogMessage to item 2 of argv
  set defaultValue to item 3 of argv
  set answer to display dialog dialogMessage with title dialogTitle default answer defaultValue buttons {"Cancel", "Continue"} default button "Continue" cancel button "Cancel"
  return text returned of answer
end run
APPLESCRIPT
}

is_guid() {
  [[ "$1" =~ ^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$ ]]
}

for tool in curl shasum tar awk tr uname osascript plutil open pbcopy; do
  command -v "$tool" >/dev/null 2>&1 || fail "Required macOS tool '$tool' was not found."
done

case "$(uname -m)" in
  arm64) RUNTIME_ID="osx-arm64"; ARCH_LABEL="arm64" ;;
  x86_64) RUNTIME_ID="osx-x64"; ARCH_LABEL="x64" ;;
  *) fail "Unsupported Mac architecture: $(uname -m)." ;;
esac

TENANT_ID="$(prompt_value "BC MCP Proxy Stable" "Enter the Microsoft Entra Tenant ID (GUID)." "")"
CLIENT_ID="$(prompt_value "BC MCP Proxy Stable" "Enter the Application (Client) ID (GUID). Do not enter a client secret." "")"
ENVIRONMENT_NAME="$(prompt_value "BC MCP Proxy Stable" "Enter the exact Business Central environment name." "Production")"
COMPANY_NAME="$(prompt_value "BC MCP Proxy Stable" "Enter the exact Business Central company name." "")"
CONFIGURATION_NAME="$(prompt_value "BC MCP Proxy Stable" "Enter ConfigurationName if your MCP setup uses one, or leave this empty." "")"

is_guid "$TENANT_ID" || fail "Tenant ID must be a valid GUID."
is_guid "$CLIENT_ID" || fail "Client ID must be a valid GUID."
[[ -n "${ENVIRONMENT_NAME// }" ]] || fail "Environment cannot be empty."
[[ -n "${COMPANY_NAME// }" ]] || fail "Company name cannot be empty."

REMOVE_OLD="$(/usr/bin/osascript <<'APPLESCRIPT'
set answer to display dialog "Keep the old Python MCP while testing, or remove it after the new login succeeds?" with title "BC MCP Proxy Stable" buttons {"Remove old Python MCP", "Keep both"} default button "Keep both"
if button returned of answer is "Remove old Python MCP" then
  return "true"
else
  return "false"
end if
APPLESCRIPT
)"

status "Reading the latest GitHub release"
RELEASE_JSON="$TEMP_ROOT/release.json"
curl --fail --location --silent --show-error \
  --header "Accept: application/vnd.github+json" \
  --header "User-Agent: BCMCPProxyStable-macOS-Installer" \
  "https://api.github.com/repos/$REPOSITORY/releases/latest" \
  --output "$RELEASE_JSON"

TAG_NAME="$(/usr/bin/plutil -extract tag_name raw -o - "$RELEASE_JSON" 2>/dev/null || true)"
[[ -n "$TAG_NAME" ]] || fail "The latest release version could not be read from GitHub."
VERSION="${TAG_NAME#v}"
ASSET_NAME="BCMCPProxyStable-${VERSION}-macOS-${ARCH_LABEL}.tar.gz"
ARCHIVE_PATH="$TEMP_ROOT/$ASSET_NAME"
CHECKSUM_PATH="$TEMP_ROOT/SHA256SUMS.txt"
RELEASE_BASE="https://github.com/$REPOSITORY/releases/download/$TAG_NAME"

status "Downloading $ASSET_NAME"
curl --fail --location --silent --show-error "$RELEASE_BASE/$ASSET_NAME" --output "$ARCHIVE_PATH" || \
  fail "The latest release does not contain $ASSET_NAME."
curl --fail --location --silent --show-error "$RELEASE_BASE/SHA256SUMS.txt" --output "$CHECKSUM_PATH" || \
  fail "SHA256SUMS.txt is missing from the release."

status "Verifying the SHA-256 checksum"
EXPECTED_HASH="$(awk -v name="$ASSET_NAME" '$2 == name || $2 == "*" name { print $1; exit }' "$CHECKSUM_PATH")"
[[ "$EXPECTED_HASH" =~ ^[0-9A-Fa-f]{64}$ ]] || fail "No valid checksum was published for $ASSET_NAME."
ACTUAL_HASH="$(shasum -a 256 "$ARCHIVE_PATH" | awk '{ print $1 }')"
ACTUAL_HASH_NORMALIZED="$(printf '%s' "$ACTUAL_HASH" | tr '[:upper:]' '[:lower:]')"
EXPECTED_HASH_NORMALIZED="$(printf '%s' "$EXPECTED_HASH" | tr '[:upper:]' '[:lower:]')"
[[ "$ACTUAL_HASH_NORMALIZED" == "$EXPECTED_HASH_NORMALIZED" ]] || fail "SHA-256 verification failed. Nothing was installed."

status "Installing version $VERSION for $RUNTIME_ID"
PACKAGE_ROOT="$TEMP_ROOT/package"
mkdir -p "$PACKAGE_ROOT"
tar -xzf "$ARCHIVE_PATH" -C "$PACKAGE_ROOT"
SOURCE_EXECUTABLE="$PACKAGE_ROOT/app/BcMCPProxy"
[[ -f "$SOURCE_EXECUTABLE" ]] || fail "The downloaded package is incomplete: app/BcMCPProxy is missing."

INSTALL_ROOT="$HOME/Library/Application Support/BcMCPProxyStable/$VERSION"
mkdir -p "$INSTALL_ROOT"
cp -R "$PACKAGE_ROOT/app/." "$INSTALL_ROOT/"
chmod 755 "$INSTALL_ROOT/BcMCPProxy"
EXECUTABLE="$INSTALL_ROOT/BcMCPProxy"

SERVER_ARGS=(
  "--TenantId" "$TENANT_ID"
  "--ClientId" "$CLIENT_ID"
  "--Environment" "$ENVIRONMENT_NAME"
  "--Company" "$COMPANY_NAME"
  "--ServerName" "BcMCPProxyStable"
)
if [[ -n "${CONFIGURATION_NAME// }" ]]; then
  SERVER_ARGS+=("--ConfigurationName" "$CONFIGURATION_NAME")
fi

status "Starting Microsoft Device Login"
DEVICE_JSON="$TEMP_ROOT/device-code.json"
"$EXECUTABLE" "${SERVER_ARGS[@]}" --DeviceCodeOutputFile "$DEVICE_JSON" --Login true &
LOGIN_PID=$!

for _ in $(seq 1 450); do
  [[ -s "$DEVICE_JSON" ]] && break
  kill -0 "$LOGIN_PID" >/dev/null 2>&1 || break
  sleep 0.2
done

if [[ -s "$DEVICE_JSON" ]]; then
  DEVICE_CODE="$(/usr/bin/plutil -extract userCode raw -o - "$DEVICE_JSON" 2>/dev/null || true)"
  VERIFICATION_URL="$(/usr/bin/plutil -extract verificationUrl raw -o - "$DEVICE_JSON" 2>/dev/null || true)"
  if [[ -n "$DEVICE_CODE" ]]; then
    printf '%s' "$DEVICE_CODE" | pbcopy
    [[ -n "$VERIFICATION_URL" ]] && open "$VERIFICATION_URL" >/dev/null 2>&1 || true
    /usr/bin/osascript - "$DEVICE_CODE" "${VERIFICATION_URL:-https://microsoft.com/devicelogin}" <<'APPLESCRIPT'
on run argv
  set deviceCode to item 1 of argv
  set verificationUrl to item 2 of argv
  display dialog "The temporary code " & deviceCode & " was copied to the clipboard. Paste it at " & verificationUrl & " and complete Microsoft sign-in. The installer will wait." with title "Microsoft Device Login" buttons {"Continue"} default button "Continue"
end run
APPLESCRIPT
  fi
fi

if ! wait "$LOGIN_PID"; then
  fail "Microsoft authentication did not complete. Check the proxy log and run the installer again."
fi
rm -f "$DEVICE_JSON"

status "Backing up and updating Claude Desktop configuration"
CONFIG_DIRECTORY="$(dirname "$CLAUDE_CONFIG")"
mkdir -p "$CONFIG_DIRECTORY"
BACKUP_PATH=""
if [[ -f "$CLAUDE_CONFIG" ]]; then
  BACKUP_PATH="$CLAUDE_CONFIG.backup-$(date '+%Y%m%d-%H%M%S')"
  cp "$CLAUDE_CONFIG" "$BACKUP_PATH"
fi

/usr/bin/osascript -l JavaScript - "$CLAUDE_CONFIG" "$EXECUTABLE" "$REMOVE_OLD" "${SERVER_ARGS[@]}" <<'JAVASCRIPT'
ObjC.import('Foundation');

function run(argv) {
  const configPath = argv[0];
  const command = argv[1];
  const removeOld = argv[2] === 'true';
  const serverArgs = argv.slice(3);
  const fileManager = $.NSFileManager.defaultManager;
  let config = {};

  if (fileManager.fileExistsAtPath(configPath)) {
    const source = $.NSString.stringWithContentsOfFileEncodingError(
      configPath,
      $.NSUTF8StringEncoding,
      null
    ).js;
    config = JSON.parse(source);
  }

  if (!config || Array.isArray(config) || typeof config !== 'object') {
    throw new Error('Claude configuration must contain a JSON object.');
  }
  if (!config.mcpServers || Array.isArray(config.mcpServers) || typeof config.mcpServers !== 'object') {
    config.mcpServers = {};
  }

  config.mcpServers['bc-mcp-proxy-stable'] = {
    command: command,
    args: serverArgs
  };
  if (removeOld) {
    delete config.mcpServers['bc-mcp-proxy-advennew'];
  }

  const output = JSON.stringify(config, null, 2) + '\n';
  const written = $(output).writeToFileAtomicallyEncodingError(
    configPath,
    true,
    $.NSUTF8StringEncoding,
    null
  );
  if (!written) {
    throw new Error('Claude configuration could not be written.');
  }
}
JAVASCRIPT

status "Restarting Claude Desktop"
/usr/bin/osascript -e 'tell application "Claude" to quit' >/dev/null 2>&1 || true
sleep 2
if ! open -a "Claude" >/dev/null 2>&1; then
  printf 'Claude Desktop was configured but could not be opened automatically. Start it manually.\n'
fi

SUMMARY="Version $VERSION was installed for $RUNTIME_ID. Claude config: $CLAUDE_CONFIG"
if [[ -n "$BACKUP_PATH" ]]; then
  SUMMARY="$SUMMARY. Backup: $BACKUP_PATH"
fi
printf '\n%s\n' "$SUMMARY"
/usr/bin/osascript - "$SUMMARY" <<'APPLESCRIPT' >/dev/null 2>&1 || true
on run argv
  display dialog (item 1 of argv) with title "BC MCP Proxy Stable" buttons {"Done"} default button "Done"
end run
APPLESCRIPT

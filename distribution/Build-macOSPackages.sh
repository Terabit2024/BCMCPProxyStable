#!/bin/bash

set -euo pipefail

VERSION="${1:-3.2.0}"
REPOSITORY_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT_DIRECTORY="${2:-$REPOSITORY_ROOT/artifacts}"
DOTNET_COMMAND="${DOTNET_COMMAND:-dotnet}"

mkdir -p "$OUTPUT_DIRECTORY"

for runtime_id in osx-arm64 osx-x64; do
  architecture="${runtime_id#osx-}"
  publish_directory="$REPOSITORY_ROOT/publish/$runtime_id"
  package_directory="$REPOSITORY_ROOT/artifacts/package-$runtime_id"
  package_path="$OUTPUT_DIRECTORY/BCMCPProxyStable-$VERSION-macOS-$architecture.tar.gz"

  rm -rf "$publish_directory" "$package_directory" "$package_path"
  "$DOTNET_COMMAND" publish "$REPOSITORY_ROOT/BcMCPProxy.csproj" \
    -c Release -r "$runtime_id" --self-contained true \
    -p:PublishSingleFile=false -p:DebugType=None -p:DebugSymbols=false \
    -o "$publish_directory"

  mkdir -p "$package_directory/app"
  cp -R "$publish_directory/." "$package_directory/app/"
  chmod 755 "$package_directory/app/BcMCPProxy"
  cp "$REPOSITORY_ROOT/CHANGELOG.md" "$package_directory/"
  cp "$REPOSITORY_ROOT/SECURITY.md" "$package_directory/"
  cp "$REPOSITORY_ROOT/MACOS_INSTALLATION_TUTORIAL.md" "$package_directory/"
  tar -czf "$package_path" -C "$package_directory" .
  echo "Created $package_path"
done

installer_path="$OUTPUT_DIRECTORY/BCMCPProxyStable-macOS-Installer.zip"
rm -f "$installer_path"
chmod 755 "$REPOSITORY_ROOT/installer/macos/Setup.command"
(
  cd "$REPOSITORY_ROOT/installer/macos"
  /usr/bin/zip -X -r "$installer_path" Setup.command README.md
)
echo "Created $installer_path"

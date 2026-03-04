#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SERVICE_MODULE_DIR="$ROOT_DIR/certify-service-with-plugins"
TARGET_DIR="$SERVICE_MODULE_DIR/target"

DOCKERHUB_USER="raparna154"
IMAGE_NAME="inji-certify-with-plugins"
IMAGE_TAG="${BUILD_NUMBER:-}"

if [[ -z "$IMAGE_TAG" ]]; then
  if git -C "$ROOT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    IMAGE_TAG="$(git -C "$ROOT_DIR" rev-list --count HEAD)"
  else
    IMAGE_TAG="1"
  fi
fi

if [[ ! "$IMAGE_TAG" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
  echo "Error: build number tag must be numeric"
  exit 1
fi

FULL_IMAGE="docker.io/$DOCKERHUB_USER/$IMAGE_NAME:$IMAGE_TAG"
echo "Target image: $FULL_IMAGE"

download_file() {
  local url="$1"
  local out="$2"

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$out"
  elif command -v wget >/dev/null 2>&1; then
    wget -q "$url" -O "$out"
  else
    echo "Error: Neither curl nor wget is installed."
    exit 1
  fi
}

echo "Preparing plugin jars for Docker build..."
mkdir -p "$TARGET_DIR"

download_plugin_if_missing() {
  local jar_name="$1"
  local url="$2"
  local out="$TARGET_DIR/$jar_name"

  if [[ ! -f "$out" ]]; then
    echo "Downloading $jar_name"
    download_file "$url" "$out"
  fi
}

download_plugin_if_missing "mock-certify-plugin.jar" "https://repo1.maven.org/maven2/io/mosip/certify/mock-certify-plugin/0.5.0/mock-certify-plugin-0.5.0.jar"
download_plugin_if_missing "mosip-identity-certify-plugin.jar" "https://repo1.maven.org/maven2/io/mosip/certify/mosip-identity-certify-plugin/0.5.0/mosip-identity-certify-plugin-0.5.0.jar"
download_plugin_if_missing "postgres-dataprovider-plugin.jar" "https://repo1.maven.org/maven2/io/mosip/certify/postgres-dataprovider-plugin/0.5.0/postgres-dataprovider-plugin-0.5.0.jar"
download_plugin_if_missing "sunbird-rc-certify-integration-impl.jar" "https://repo1.maven.org/maven2/io/mosip/certify/sunbirdrc/sunbird-rc-certify-integration-impl/0.5.0/sunbird-rc-certify-integration-impl-0.5.0.jar"

echo "Building Docker image..."
docker build \
  -t "$FULL_IMAGE" \
  -f "$SERVICE_MODULE_DIR/Dockerfile" \
  "$SERVICE_MODULE_DIR"

echo "Pushing Docker image to Docker Hub..."
docker push "$FULL_IMAGE"

echo
echo "Done."
echo "Pushed image: $FULL_IMAGE"

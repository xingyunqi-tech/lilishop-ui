#!/usr/bin/env bash
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEPLOY_PATH="${DEPLOY_PATH:?}"
APPS="${APPS:?}"
NODE_IMAGE="node:22"
NPM_REGISTRY="https://registry.npmmirror.com"

for name in BUYER_API_URL MANAGER_API_URL IM_API_URL IM_WS_URL PC_URL WAP_URL SELLER_URL; do
  if [ -z "${!name:-}" ]; then
    echo "缺少 $name"
    exit 1
  fi
done

mkdir -p "$DEPLOY_PATH/.yarn-cache"

for app in $APPS; do
  case "$app" in
    buyer|seller|manager|im) ;;
    *) echo "未知工程: $app"; exit 1 ;;
  esac

  if [ "$app" != "im" ]; then
    sed -i \
      -e "s#https://buyer-api.pickmall.cn#${BUYER_API_URL}#g" \
      -e "s#https://admin-api.pickmall.cn#${MANAGER_API_URL}#g" \
      -e "s#https://pc-b2b2c.pickmall.cn#${PC_URL}#g" \
      -e "s#https://m-b2b2c.pickmall.cn#${WAP_URL}#g" \
      "$SRC_DIR/$app/public/config.js"
  fi

  echo "[$app] building"
  docker run --rm \
    -v "$SRC_DIR/$app:/app" \
    -v "$DEPLOY_PATH/.yarn-cache:/usr/local/share/.cache/yarn" \
    -w /app \
    -e VUE_APP_API_BASE_URL="$IM_API_URL" \
    -e VUE_APP_WEB_SOCKET_URL="$IM_WS_URL" \
    -e VUE_APP_BUYER="$BUYER_API_URL" \
    -e VUE_APP_SELLER="$MANAGER_API_URL" \
    -e VUE_APP_PC_URL="$PC_URL" \
    -e VUE_APP_PC_STORE="$SELLER_URL" \
    "$NODE_IMAGE" \
    sh -c "yarn install --registry $NPM_REGISTRY && yarn build"

  test -f "$SRC_DIR/$app/dist/index.html"
  mkdir -p "$DEPLOY_PATH/$app"
  rsync -a --delete "$SRC_DIR/$app/dist/" "$DEPLOY_PATH/$app/"
  echo "[$app] deployed"
done

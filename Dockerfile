# syntax=docker/dockerfile:1
# [INTRANET-ONLY] 本机 Coolify 部署用。提交的默认值都是公网地址(npm 官方源、GitHub 上的 Community 仓库)。
# 局域网镜像地址不写进本文件: scripts/check-registry-neutrality.mjs(deploy-gh-pages 工作流里的 check:registry)会拒绝 Dockerfile 里的私有镜像地址。
# 需要时在 Coolify 的构建变量里覆盖下面的 ARG: NPM_REGISTRY、COMMUNITY_REPO。HAGILIGHT_BUILD_BRANCH 可选(页脚的分支名)。SOURCE_COMMIT 由 Coolify 提供。
#
# hagitask-site 的静态站点 Dockerfile(pnpm + Node 构建,nginx 提供)。形状沿用 localcool 的 static-site 模板和 site 仓库的 Dockerfile,
# 构建顺序与 deploy-gh-pages.yml 一致: build -> stage:schemas -> verify。schemas 进入 dist/,因为线上的 $schema 引用指向 /schemas/。
# Community 内容不在 git archive 里(community-packages/ 被 gitignore),由 community 阶段按 community-packages.commit 中的精确 SHA 取出。

# ---- Community 内容: 只取 community-packages.commit 里的这一个提交。
# node 镜像的 apt 源在构建容器里不可达(deb.debian.org),所以 git 用 alpine/git 提供,固定到 digest 避免浮动标签。
FROM alpine/git@sha256:27279f417b0d0f6267fe22468fb12ecc2dd84783e6b44a6642d1c31f61e174b7 AS community
ARG COMMUNITY_REPO=https://github.com/HagiCode-org/hagitask-community-packages.git
ARG COMMUNITY_ATTEMPTS=5
ENV GIT_TERMINAL_PROMPT=0
COPY community-packages.commit /community-packages.commit
# 网络到 GitHub 时断时续,fetch 失败就等待后重试;SHA 不合法、数据目录缺失都直接失败。
RUN set -eu; \
    sha="$(tr -d '[:space:]' < /community-packages.commit)"; \
    if ! printf '%s' "$sha" | grep -Eq '^[0-9a-f]{40}$'; then \
      echo "community-packages.commit must hold one 40-character lowercase SHA, got: $sha" >&2; exit 1; \
    fi; \
    rm -rf /community && git init -q /community && cd /community; \
    git remote add origin "$COMMUNITY_REPO"; \
    i=1; \
    until git fetch -q --depth 1 origin "$sha"; do \
      if [ "$i" -ge "$COMMUNITY_ATTEMPTS" ]; then \
        echo "fetch of $sha from $COMMUNITY_REPO failed after $COMMUNITY_ATTEMPTS attempts" >&2; exit 1; \
      fi; \
      echo "community fetch attempt $i failed, retrying in 15s" >&2; i=$((i + 1)); sleep 15; \
    done; \
    git checkout -q --detach "$sha"; \
    if [ "$(git rev-parse HEAD)" != "$sha" ]; then echo "checkout is not $sha" >&2; exit 1; fi; \
    if [ ! -d data ] || [ -z "$(ls -A data)" ]; then \
      echo "data/ is missing or empty in the Community checkout at $sha" >&2; exit 1; \
    fi; \
    rm -rf /community/.git

# ---- 构建: 安装依赖,构建站点,stage schemas,校验发布内容。
FROM node:24-bookworm-slim AS build
# npm 和 pnpm 都读 npm_config_registry。锁文件里的 tarball 地址不随源变化,换源不需要改锁文件。
ARG NPM_REGISTRY=https://registry.npmjs.org/
ENV npm_config_registry=${NPM_REGISTRY}

ARG PNPM_VERSION=12.16.1
RUN npm install -g pnpm@${PNPM_VERSION}
WORKDIR /app

# 依赖层: 只复制清单文件,源码变化不会使它失效。pnpm 12 的 overrides / allowBuilds / minimumReleaseAgeExclude
# 在 pnpm-workspace.yaml 里,不复制它 --frozen-lockfile 会失败或装出另一棵树。
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile

COPY . .
COPY --from=community /community /community
ENV HAGITASK_COMMUNITY_SOURCE_DIR=/community
# 页脚的分支和提交(hagilight)读 HAGILIGHT_BUILD_BRANCH / HAGILIGHT_BUILD_COMMIT,缺省时才读 git。.dockerignore 排除了 .git,
# 所以这里从构建参数传入。SOURCE_COMMIT 是 Coolify 构建时提供的被构建提交;为空时页脚显示 unknown(不报错)。
ARG SOURCE_COMMIT=
ARG HAGILIGHT_BUILD_BRANCH=
ENV HAGILIGHT_BUILD_COMMIT=${SOURCE_COMMIT} \
    HAGILIGHT_BUILD_BRANCH=${HAGILIGHT_BUILD_BRANCH}
RUN if [ ! -d "$HAGITASK_COMMUNITY_SOURCE_DIR/data" ]; then \
      echo "Community data/ missing at $HAGITASK_COMMUNITY_SOURCE_DIR" >&2; exit 1; \
    fi

# 整轮重试(BUILD_ATTEMPTS)。构建不发外部请求,重试主要应对偶发的磁盘或网络抖动;真正的代码错误会重试同样次数后失败。
ARG BUILD_ATTEMPTS=3
RUN i=1; while [ "$i" -le "$BUILD_ATTEMPTS" ]; do \
      if pnpm run build && pnpm run stage:schemas && pnpm run verify; then exit 0; fi; \
      echo "build attempt $i of $BUILD_ATTEMPTS failed" >&2; \
      i=$((i + 1)); sleep 20; \
    done; \
    echo "build failed after $BUILD_ATTEMPTS attempts" >&2; exit 1

# ---- 运行: nginx 提供 dist/。
FROM nginx:alpine
ARG DIST_DIR=dist
COPY --from=build /app/${DIST_DIR} /usr/share/nginx/html
# 目录重定向(/tasks/x -> /tasks/x/)默认写绝对地址(http://<容器主机名>/...),经 Coolify 的 HTTPS 代理访问时地址是错的。改为相对 Location。
# 不加 try_files: 未知路径直接 404,不回退到 index.html。有 404.html 时才用它做 404 页面;本站没有,保持 nginx 默认 404。
RUN printf 'absolute_redirect off;\n' > /etc/nginx/conf.d/00-relative-redirect.conf \
 && if [ -f /usr/share/nginx/html/404.html ]; then printf 'error_page 404 /404.html;\n' > /etc/nginx/conf.d/01-not-found.conf; fi \
 && nginx -t
EXPOSE 80

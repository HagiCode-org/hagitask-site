# hagitask-site

[![last commit](https://img.shields.io/github/last-commit/HagiCode-org/hagitask-site)](https://github.com/HagiCode-org/hagitask-site/commits/main)
[![website](https://img.shields.io/website?url=https%3A%2F%2Ftasks.hagicode.com&label=website)](https://tasks.hagicode.com)

HagiTask Site is the frontend site for task and workflow management within the HagiCode ecosystem.

Visit the site: https://tasks.hagicode.com/

## What you can do

- Browse the catalog of reusable HagiCode task packages and workflow presets, in English or Simplified Chinese.
- Open a detail page for each task to read its store page and see its commands.
- Download a task package as a `.zip` file.

## HagiTask guides

- [HagiTask introduction](https://docs.hagicode.com/guides/hagitask/introduction/)
- [Installation guide](https://docs.hagicode.com/guides/hagitask/installation/)
- [Usage guide](https://docs.hagicode.com/guides/hagitask/usage/)
- [Community contribution guide](https://docs.hagicode.com/guides/hagitask/community/)

## Development

Requires Node.js 24+ and pnpm (pinned in `package.json`).

```bash
pnpm install
pnpm run dev        # dev server on port 43210 (override with PORT_WEBSITE)
pnpm run build      # static build into dist/
pnpm run stage:schemas  # copy the HagiTask schemas into dist/schemas/
pnpm run verify     # check the built output (run after build and stage:schemas)
pnpm run typecheck
pnpm test
```

`pnpm run build` reads the community content from `HAGITASK_COMMUNITY_SOURCE_DIR`, a sibling `../hagitask-community-packages/` checkout, or a local `community-packages/` checkout. See `AGENTS.md`.

## Container image

`Dockerfile` builds the static site and serves `dist/` with nginx on port 80. Health check path: `/`.

- The site has no data directory: no bind mounts and no runtime environment variables.
- The build fetches the Community content at the exact commit in `community-packages.commit` from `COMMUNITY_REPO` (default: the GitHub repository), so it needs GitHub reachable from the build host.
- Build arguments, all optional: `NPM_REGISTRY` (npm source, default public), `COMMUNITY_REPO`, `HAGILIGHT_BUILD_BRANCH` (footer branch name). `SOURCE_COMMIT` is supplied by Coolify and fills the footer commit. Four more have defaults: `COMMUNITY_ATTEMPTS` (default 8) and `BUILD_ATTEMPTS` (default 3) are retry counts, `PNPM_VERSION` (default 12.16.1) pins pnpm, and `DIST_DIR` (default `dist`) names the folder nginx serves.

## Related repositories

- Community packages source: `hagitask-community-packages` (`https://github.com/HagiCode-org/hagitask-community-packages`)
- Backend service: `hagitask` (`https://github.com/HagiCode-org/hagitask`)

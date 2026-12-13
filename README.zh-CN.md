<h1 align="center">Identity Service</h1>

<p align="center">
  <a href="https://github.com/haoyuqi/identity-service/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/haoyuqi/identity-service/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/haoyuqi/identity-service/actions/workflows/container-smoke.yml"><img alt="容器冒烟测试" src="https://github.com/haoyuqi/identity-service/actions/workflows/container-smoke.yml/badge.svg?branch=main"></a>
  <a href="https://laravel.com/docs/13.x"><img alt="Laravel 13" src="https://img.shields.io/badge/Laravel-13-FF2D20?logo=laravel&logoColor=white"></a>
  <a href="https://github.com/haoyuqi/identity-service/releases/latest"><img alt="最新版本" src="https://img.shields.io/github/release/haoyuqi/identity-service.svg"></a>
  <a href="LICENSE"><img alt="MIT 许可证" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
</p>

<p align="center">
  <a href="README.md">English</a> | 简体中文
</p>

Identity Service 是一个基于 Laravel 13 的私有管理员控制台。账号与审计数据存放在 PostgreSQL 18，会话存放在 Redis。

服务不提供公开注册、自助找回密码或令牌 API，管理员只能从受信任的终端创建。

## 环境要求

- PHP 8.4.27 或更高版本；使用 PHP 8.5 时需 8.5.12 或更高，并启用 `pdo_pgsql` 与 `redis`
- Composer 2
- 用于 Vite 资源构建的 Node.js 24 与 npm
- PostgreSQL 18
- Redis

## 快速开始

```sh
composer install
npm ci
npm run build
cp .env.example .env
php artisan key:generate
php artisan migrate
```

先在 `.env` 中填写连接信息，再由 Web 服务器提供 `public/` 目录并置于 TLS 之后。登录入口位于 `/admin/login`。

## 配置

`.env.example` 提供了可直接用于本地的取值；生产环境的凭据应放在平台的密钥管理服务中。

Vite 会把 `resources/css/auth.css` 构建为 `public/build/assets/auth-<hash>.css`，并生成 `public/build/manifest.json`；`@vite` 读取该 manifest，因此样式内容变化时带哈希的 URL 随之变化，内容不变时 URL 保持稳定。构建产物不提交到仓库。

| 变量 | 用途 |
| --- | --- |
| `APP_KEY` | 加密会话数据，部署之间保持不变。 |
| `ASSET_URL` | 可选的受信任 HTTPS 静态资源前缀，例如 `https://static.example.org/identity`。启用前需在该地址提供镜像构建产物中的 `build/assets/`（反向代理或复制均可）；`build/manifest.json` 保留在应用内，无需公开。可在运行时、Docker 构建参数或 Release 工作流公开变量中设置；留空时使用同源资源。使用 DNS 主机和不含查询或片段的简单路径。CSP 仅允许该构建目录。 |
| `ASSET_PRECONNECT` | 为从 `ASSET_URL` 解析出的有效 origin 添加 `dns-prefetch` 和 `preconnect` 提示。默认 `true`；没有有效资源 URL 时不会输出提示。设为 `false` 可关闭，并可在运行时覆盖。 |
| `ASSET_BROTLI` | 用于 Apache 协商式 Brotli 压缩 `build/assets/` 下登录样式表的 Docker 构建选项。默认 `true`；使用 `--build-arg ASSET_BROTLI=false` 可省略模块。Apache 负责协商编码，并可回退到 gzip 或无压缩响应。 |
| `APP_URL` | 反向代理后的对外访问地址。 |
| `DB_*` | PostgreSQL 18 连接。 |
| `SESSION_DRIVER`、`SESSION_CONNECTION` | Redis 会话存储。 |
| `SESSION_LIFETIME` | 会话空闲有效期，单位为分钟。 |
| `SESSION_ENCRYPT`、`SESSION_SECURE_COOKIE` | 除本机 HTTP 开发外都应保持 `true`。 |
| `REDIS_*` | Redis 地址与凭据。 |
| `CACHE_STORE`、`REDIS_CACHE_DB` | Redis 缓存，使用独立数据库。 |
| `LOG_CHANNEL` | 生产环境使用 `stderr`。 |

## 管理员命令

| 命令 | 用途 |
| --- | --- |
| `php artisan identity:admin:bootstrap` | 创建首个管理员。 |
| `php artisan identity:admin:reset-password` | 为账号设置新密码。 |

两个命令都隐藏密码输入，也不接受密码参数。每次变更与对应的审计记录在同一事务中提交。

## 访问规则

- 只有已启用的管理员能进入 `/admin`，其他访问会被引导到 `/admin/login`。
- 登录限流：同一邮箱与地址每分钟 5 次，同一地址每分钟 25 次。
- 修改密码会让已有会话失效。
- 管理员不能禁用自己的账号，也不能禁用最后一个已启用的管理员。

## 测试

| 命令 | 作用 |
| --- | --- |
| `composer validate --strict` | 校验 Composer 清单。 |
| `vendor/bin/pint --test` | 检查代码格式。 |
| `vendor/bin/phpstan analyse --no-progress` | 以 Larastan level 5 执行静态分析。 |
| `composer test:coverage` | 运行测试，并要求 `app/` 行覆盖率达到 100%。 |
| `composer audit --locked --no-interaction` | 审计锁定版本的依赖。 |
| `osv-scanner scan --lockfile composer.lock` | 使用 OSV-Scanner 扫描锁定版本的依赖；CI 在 quality 任务中于 `composer audit` 之后新增该步骤。 |

运行测试前先用 `npm ci && npm run build` 构建前端资源；`@vite` 需要读取 `public/build/manifest.json`。测试需要独立的 PostgreSQL 18 角色与数据库：

```sql
CREATE ROLE identity_service_test LOGIN CREATEDB NOSUPERUSER;
```

参考 `.env.example` 创建 `.env.testing`，填入新的 `APP_KEY`、`TEST_DB_HOST` 与 `TEST_DB_PASSWORD`。测试守卫要求端口 `5432`，数据库与角色均为 `identity_service_test`。CI 要求 `app/` 的行覆盖率恰好为 100%。

## 部署与运维

镜像、可选内置或外部 PostgreSQL/Redis、Compose 命令、升级及回滚说明见
[Docker 部署指南](docs/docker-deployment.md)。

把 `compose.env.example` 复制为被忽略的 `.env`；Compose 用它做变量替换，应用通过 `env_file` 加载（`COMPOSE_ENV_FILE` 可选择其他路径，缺失时仍可解析，便于 CI 使用导出的变量）。`COMPOSE_PROFILES` 为空表示使用外部 PostgreSQL/Redis，`database,redis` 表示内置两者。接入外部服务时设置 `POSTGRES_NETWORK_EXTERNAL`、`REDIS_NETWORK_EXTERNAL`、`INGRESS_NETWORK_EXTERNAL` 及对应的 `*_NETWORK` 名称；应用在 ingress 网络上以 `identity-upstream` 提供给反向代理。

- 以非 root 用户在 8080 端口运行并置于 TLS 之后，把 `TRUSTED_PROXIES` 设置为精确的反向代理网段，不要使用 `*`。
- 会话与缓存使用不同的 Redis 数据库；`cache:clear` 会清空所在数据库，共用会让所有管理员退出登录。
- 用 `pg_dump` 备份，`APP_KEY` 不要放进备份，恢复后应轮换密钥。
- `/up` 用于判断是否需要重启，`/ready` 用于决定是否接收流量。
- 在 `main` 上推送 `vX.Y.Z` 标签即可发布。工作流会先运行 CI、双架构容器冒烟测试并发布 GHCR 镜像，再创建 Release；手动触发只预览说明。

## 许可证

项目代码采用 [MIT 许可证](LICENSE)。

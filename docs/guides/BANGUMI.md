# AnimeLog 的 Bangumi 连接设置

本文对应 1.0.45+46 源码。已发布的 1.0.44 默认开启公共图片代理，如需仅使用官方地址，请手动关闭并保存，避免使用旧版的「恢复默认」。两端分别设置。只想搜作品时，按第一节操作即可。

## 1. 优先使用官方 API

1. 在「设置 → Bangumi 数据源」清空「镜像域名或 API 地址」，确认预览显示 `https://api.bgm.tv`。关闭「封面直连失败时使用公共图片代理兜底」。
2. 点「测试连通」。它只向当前填写的地址请求一次 `GET /v0/subjects/1` 并检查返回的 ID。它无法验证搜索、图片或服务运营方的可信度。
3. 点击「保存」。从 1.0.45 开始，也可以直接点击「恢复默认」清空地址并关闭公共代理，修改会立即保存。旧版已经保存的自定义地址会保留，升级后请核对预览。
4. 可以用一个普通作品名搜索。条目出现但封面为空时，先检查图片来源。搜索和封面是两条独立的请求。

Windows 还会读取环境变量及系统手动代理设置，可能影响包括 AI 在内的联网请求。「恢复默认」只修改应用内的 Bangumi 设置。

## 2. 先判断能否使用中转

[Bangumi 开发者平台使用协议及版权声明](https://bgm.tv/about/copyright)允许基于 API 和归档数据开发，要求在接口范围内获取必要数据，并限制向第三人提供用户数据和平台数据。对条目资料的许可不能一概套用到已有版权的封面、用户图片和评论。引用资料应标注来源并遵守对应许可。停止使用平台或被终止服务时，注意协议中删除平台数据的要求，缓存和备份也要纳入考虑。

协议没有给所有反向代理统一授权。以下示例仅用于本人设备之间、本人管理的内网，前提是当地法律、网络管理要求和平台条款均允许。若涉及他人使用、第三方托管或缓存、公开镜像、再分发、商业用途，先向站方说明数据流与用途，确认权限。对协议有疑问可从上述官方页面底部进入站务论坛。无法确认时使用第一节或离线手动录入。本文不构成法律意见。

请勿用中转绕过访问限制、封禁、身份验证或限流。不要转发账号、Cookie、令牌、AI Key 或个人记录。公共图片代理是另一项第三方服务，开启后会向 wsrv.nl 发送符合条件的封面地址，也会暴露请求 IP。下面的配置全程保持它关闭。

## 3. 已有私有服务时怎样填写

| 示例输入 | 实际请求 | 封面行为 |
| --- | --- | --- |
| 留空 | 官方 API | 使用原图地址 |
| `https://relay.example.org/bgm` | `https://relay.example.org/bgm/v0/subjects/1` | 不推导图片域名 |
| `example.org` 或 `https://api.example.org` | `https://api.example.org/v0/subjects/1` | 普通 Bangumi 封面优先尝试 `lain.example.org` |

这些域名仅作示例。推荐带路径的 HTTPS 地址，避免额外向推导的图片域名发请求。不要加末尾的 `/v0`、完整条目路径、用户名密码、查询串或片段。即使写了 https，普通域名没有路径时仍会自动补上 `api.`。以设置页预览为准。

## 4. 可选示例：仅本人设备能用的内网 Nginx

假设已有自己管理的 Linux 内网主机、Nginx 和客户端信任的有效 HTTPS 证书。示例主机为 `192.168.50.10`，唯一允许的设备为 `192.168.50.21`。请按实际地址替换，在路由器上禁用公网映射，用防火墙仅放行本人设备。共享网段、地址可能被重新分配或有其他前置代理时，单靠 IP 不足以识别本人，请先解决设备访问控制。

1. 让本人设备将自己的服务域名解析到内网主机。证书须覆盖该域名。确认服务器可合法访问官方 API，并备份现有配置。
2. 将以下片段放入 Nginx 的 `http {}` 内，例如该上下文已包含的独立配置文件。替换域名、IP、证书和 CA 文件路径。只允许搜索、数字 ID 详情和角色三个路由。应用随漫画搜索可能并发读取前五项详情，所以本地限速允许小幅突发。数值是示例，不代表站方配额。

```nginx
limit_req_zone $binary_remote_addr zone=animelog:1m rate=2r/s;

map "$request_method:$uri" $animelog_allowed {
    default 0;
    "POST:/bgm/v0/search/subjects" 1;
    ~^GET:/bgm/v0/subjects/[0-9]+(/characters)?$ 1;
}

server {
    listen 192.168.50.10:443 ssl;
    server_name relay.example.org;
    ssl_certificate     /etc/nginx/tls/fullchain.pem;
    ssl_certificate_key /etc/nginx/tls/privkey.pem;
    access_log off;
    client_max_body_size 8k;

    location /bgm/ {
        if ($animelog_allowed = 0) { return 404; }
        allow 192.168.50.21;
        deny all;
        limit_req zone=animelog burst=6 nodelay;
        limit_req_status 429;

        proxy_pass https://api.bgm.tv/;
        proxy_ssl_server_name on;
        proxy_ssl_name api.bgm.tv;
        proxy_ssl_verify on;
        proxy_ssl_trusted_certificate /etc/ssl/certs/ca-certificates.crt;
        proxy_ssl_verify_depth 4;
        proxy_pass_request_headers off;
        proxy_set_header Host api.bgm.tv;
        proxy_set_header User-Agent $http_user_agent;
        proxy_set_header Accept application/json;
        proxy_set_header Content-Type application/json;
        proxy_cache off;
        proxy_buffering off;
        proxy_next_upstream off;
        proxy_connect_timeout 3s;
        proxy_read_timeout 8s;
    }
    location / { return 404; }
}
```

3. 检查主机的其他日志、监控和备份策略，避免记录搜索词或响应内容。先用 `sudo nginx -t` 检查配置，成功后才执行 `sudo systemctl reload nginx`（适用 systemd）。不关闭证书验证。参见 [Nginx 反向代理文档](https://nginx.org/en/docs/http/ngx_http_proxy_module.html)。
4. 在 AnimeLog 填入替换后的 `https://relay.example.org/bgm`，按第一节测试再保存。确认其他设备不能访问。示例中的 `proxy_pass` 末尾斜杠负责去掉 `/bgm/` 前缀，查询参数继续传给上游。客户端按 [Bangumi UA 指引](https://github.com/bangumi/api/blob/master/docs-raw/user%20agent.md)发送项目标识。自行分发修改版时应更新开发者、项目地址和版本。
5. 停用时在两端清空地址、关闭公共图片代理并保存，撤下该配置并重新检查、加载 Nginx。确认不再保留无需保存的日志或缓存。

## 5. 排障

- **测试通过，搜索失败**　检查 POST 是否放行、请求体是否保留、路径是否出现两次 v0。1.0.45 起自定义地址只请求 [公开 v0 API](https://bangumi.github.io/api/)。
- **401、403、451 或 429**　停止尝试，检查访问权限或等待限流解除。不要切换出口重试。
- **超时或证书错误**　检查私有 DNS、证书链、设备时间和内网访问控制。无法确认时清空地址、关闭代理并保存，或手动添加。
- **封面不显示**　此示例不代理图片。保留占位图不会影响已存记录。

配置示例未经过实际部署验证。使用前请根据自己的网络环境检查访问控制和证书。

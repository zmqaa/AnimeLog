# AnimeLog 文档索引

## 按需阅读

- [安装与入门](../README.md) · [版本变化](../CHANGELOG.md)
- [备份与换机](BACKUP.md) · [页面与交互](UI.md) · [Bangumi 连接设置](guides/BANGUMI.md)
- [开发与构建](DEVELOPMENT.md) · [领域模型](DOMAIN_MODEL.md) · [AI 录入](AI_INTAKE.md) · [验收清单](ACCEPTANCE.md)

## 源码地图

从 [main.dart](../lib/main.dart) 开始查找启动、数据库打开和服务组装。以设置中修改 Bangumi 地址为例，调用路径如下。

| 目录 | 职责与入口 |
| --- | --- |
| [lib/features](../lib/features/) | 页面及交互。[设置页](../lib/features/settings/settings_page.dart) 展示目标预览和保存结果，shared 放跨页组件 |
| [lib/application](../lib/application/) | 组织用例。[数据源设置](../lib/application/bangumi_settings.dart) 处理测试、持久化和变更通知 |
| [lib/core](../lib/core/) | 领域规则与接口。[地址规则](../lib/core/api/bangumi_endpoint.dart) 负责路径、封面规范化和候选地址 |
| [lib/data/local](../lib/data/local/) | SQLite、Drift 和本机设置。[设置存储](../lib/data/local/sqlite_bangumi_settings.dart) 读写 appSettings |
| [lib/data/remote](../lib/data/remote/) | [公共请求](../lib/data/remote/bangumi_api.dart) 处理搜索、UA 和回退。bangumi_source 与 manga_source 各自映射领域数据 |
| [lib/data/platform](../lib/data/platform/) | 封面磁盘缓存、Windows 系统代理、安全存储和文件操作 |

[android](../android/) 和 [windows](../windows/) 是平台工程。[scripts](../scripts/) 存放构建准备和检查脚本。[drift_schemas](../drift_schemas/) 保留数据库版本快照。[test](../test/) 与 [integration_test](../integration_test/) 分开维护。build 与 dist 是本机构建及交付目录，不放源代码或个人记录。

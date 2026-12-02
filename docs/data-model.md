# 数据模型

这里提供的是从当前实现提取的 **DDL 字面量**，不是数据库 dump。没有原始消息、摘要、embedding、真实 ID、配置或初始化数据。

## 存储分区

| Schema | 所属存储 | 使用说明 |
| --- | --- | --- |
| `pool.sql` | 派生记忆池 | 两种 profile 的共同基础 |
| `profile-a.sql` | Profile A 派生池 | 在基础表之上增加叙事和摘要请求表 |
| `profile-b.sql` | Profile B 派生池 | 在基础表之上增加摘要失败、事项状态和 tombstone 表 |
| `semantic.sql` | 独立可选向量库 | 不与 canonical 源合库 |
| `outbox.sql` | 应用自身数据库 | 待记写入与 capsule；不是 pool 表 |
| `recall.sql` | 独立召回请求账本 | query planner 的请求状态与计划缓存 |

两份 profile 扩展是备选的现状记录，不建议随意拼为一个新部署。canonical 应用表、完整换窗表、供应商配额账本与业务索引未全部导出。

FTS 表由运行时代码创建，不在静态基础 DDL 内：

- `messages_fts(text)`
- `legacy_fts(name, content)`
- `episodes_fts(content, summary)`

实际优先使用 FTS5 `trigram`，不可用时退到 `unicode61`，并在 `pool_meta` 记录选用 tokenizer。两字中文可能走字面匹配，不能仅依赖 trigram 命中。

## 基础表

| 表 | 主要字段 / 用途 |
| --- | --- |
| `sources` | 来源种类、路径、大小、mtime 与导入时间；运行时路径本身也是敏感元数据 |
| `messages` | `source_kind`、`source_record_id`、会话/轮次、角色、正文、时间、唯一 `dedupe_key` |
| `legacy_memories` | OB `bucket_id`、正文、内容哈希、时间、重要度与标签等只读镜像 |
| `episodes` | 稳定 `episode_key`、来源、时间范围、正文、可空摘要、消息/字符数 |
| `episode_messages` | episode 到消息的有序成员关系 |
| `important_events` | 规则提取的事件卡；candidate/active/dismissed 不等于人工复核 |
| `import_runs` | 导入计数与开始/结束时间 |
| `sanitization_events` | 清洗原因、原文/保留内容哈希及删去字符数；不存被剔除正文 |

## 身份与哈希

- `messages.id`、`episodes.id` 是本地行号；episode 重建后不能默认保持。
- `source_record_id` 对应原系统身份；不同 source adapter 的 ID 语义可能不同。
- `dedupe_key` 处理导入幂等，不应擅自替代源系统删除身份。
- `episode_key` 是稳定内容/成员派生身份，连接摘要和叙事；不是永远不变的主题 ID。
- `content_hash` 校验精确内容；**哈希不能恢复正文，也不能证明内容正确**。
- `event_key` 是叙事身份；成员以 `episode_key` / `bucket_id` 挂链，而非重建行号。
- 向量表当前使用 `item_kind + ref_id`，因此重建后的行号与内容指纹必须重新核对，不能只按旧 ID 复用。

## 摘要

共同的 `episode_summary_cache`：

```text
episode_key + content_hash  ->  summary
                               provider
                               model
                               generated_at
```

Profile A 另有 `episode_summary_requests`，记录 reserved/succeeded/failed/invalidated、请求日期、完成时间、错误码和 usage。

Profile B 另有 `episode_summary_failures`，记录失败阶段、错误码及尝试时间；付费路由的 durable attempt ledger 与它分开。

摘要的结构化正文保留六个字段：`core_facts`、`emotion_state`、`decisions`、`todos`、`keywords`、`summary`。逐轮召回消费时会移除结构化摘要中的 `todos`，并明确标为历史摘要，不把过去计划自动变成今天的待办。

provider/model 只记录实际来源。旧摘要能否读取由来源有效性、内容哈希和摘要正文决定，不因更换模型自动失效。

## 叙事与事项是两套模型

### Profile A：叙事

- `narrative_events`：active/closed、正文、时间跨度、重要度、metadata。
- `narrative_event_members`：稳定键与有序证据链接。
- `narrative_event_revisions`：被替换版本的正文和理由。
- `narrative_event_audit`：创建、挂链、修改、关闭等操作审计。

成员没有指向 episode 行号的外键，避免普通重建级联删除叙事。这个设计也意味着 **删除原话不会天然抹去叙事、旧修订与审计中的敏感内容**，必须有独立的删除审查。

### Profile B：事项

- `memory_items`：JSON payload，含 kind、topic、event_at、status、detail、evidence、expires_at。
- `memory_item_sources`：事项与原话 key / 内容哈希的关联。
- `memory_state_meta`：cursor、覆盖范围与必要的 replay 起点。
- `memory_batches`：reserved/confirmed/failed 批次。
- `memory_state_audit`：变更前后 payload 哈希，不是完整原文审计。

证据必须引用允许范围内的真实 user 消息，quote 是非空连续原文子串；不能引用 assistant 的转述作为用户回答。每次更新还须带本批次的新用户证据。

## Outbox 与召回账本

`memory_outbox` 的唯一 digest 基于写入意图（内容、更新目标与旧文），不因 title/reason/quote 的表面变化产生重复。`memory_outbox_calls` 处理工具调用重放，`handoff_capsules` 保存交接内容。

`recall_requests` 以 scope 和 turn ID 派生请求 key，附输入哈希。成功的 query plan 可复用；候选证据不缓存，每次仍读取当前来源。失败/未知请求不因再次读同一 turn 而盲目重发。

这些表可能含私人 query plan、summary 或 payload，应像原话库一样保护；不得作为排障附件直接上传。

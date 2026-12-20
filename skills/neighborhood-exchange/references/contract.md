# Skill D 输入输出契约（首版）

`schema_version` 为 `1.0.0`。本契约延续 A/C 使用的 `material_card_id`、`card_version` 和批次内展示编号。应用负责核验材料卡版本、交换资格、需求时效、公开权限和真实业务状态；D 只生成草稿或匹配建议。

## 输入

共同必需字段：`intent`（`publish_draft` / `match_demand` / `message_draft`）、`material_card_id`、`card_version`、`display_id`、`card_state`、`exchange_allowed`、已核对 `material_facts`、可信 `generated_at`。应用应同时提供当前保存版本，版本不一致返回 `stale_data`。`exchange_allowed` 必须是应用核定的布尔值，不能从 A 的 `assessed` 或 B 的制作资格推断。

- 发布：用户明确给出的成色补充、数量、交换方式、有效期、同意公开的可见范围与粗粒度区域。草稿标题和描述可先写，但数量、成色或公开范围等关键字段缺失时返回 `needs_information`，不能当作可发布内容。
- 匹配：应用提供当前可见的 `Listing` **需求**快照，至少含 `record_id`、`updated_at`、`snapshot_status`、`valid_until`、所需材料与数量/状态条件、公开区域和需求状态。物品供应帖不能误当需求帖；过期、取消、已满足或权限不足的需求排除。
- 沟通：应用提供目标需求 ID 或交换会话 ID、当前会话阶段、对方已公开的信息及用户想表达的内容。没有真实目标时先问目标，不编造对方回复。尚未双方确认交接时，只能拟写站内联系或协商语句。

公开资料只传用户允许公开的社区/区县；精确住址、联系方式和原始照片元数据不进入模型输出。即使输入意外包含这些细节，也从公开草稿和匹配摘要中去除。用户明确要求对外发布或发送时，D 仍只返回待确认草稿，应用再通过独立操作完成。

## 处理规则

1. `card_state` 为 `待人工判断`、`仅允许安全去向` 或 `exchange_allowed=false` 时返回 `needs_human_review` 或 `no_match` 的具体原因，草稿不得标为可发布，匹配为空。`待确认`、`待补信息` 或资格缺失时返回 `needs_information`，只问影响交换的必要信息。
2. 卡片版本过期返回 `stale_data`。需求快照过期或 `snapshot_status` 不为 `current` 时不得用于匹配或沟通；全部过期返回 `stale_data`。匹配前应用须重新读取由 C 带来的需求 ID，不能直接复用 C 的旧说明。
3. 匹配只用可信事实：数量“多个”或尺寸估计不能满足需要精确数量/尺寸的需求；缺实测时该需求待确认，其他可匹配需求照常处理。没有匹配时返回 `no_match`，不得创造用户名或对方意愿。
4. 文案不声称“已预约”“已交换”“已送达”或“对方同意”，除非业务事件记录确实证明且当前任务仅为描述事实；本 Skill 不写入事件。价格、交接位置和时间由双方及业务系统确认，D 不自行定。

## 结果结构

顶层：`schema_version`、`skill_name="neighborhood-exchange"`、`intent`、`material_card_id`、`card_version`、`generated_at`、`result_status`、`listing_draft`、`matches`、`message_draft`、`questions`、`status_reason`、`requires_user_confirmation=true`。`generated_at` 和卡片身份从可信输入原样传递，缺失时请调用方补齐，不编造生产记录。

- `listing_draft`：`title`、`description`、`quantity_text`、`condition_text`、`exchange_method`、`public_area`、`visibility_scope`、`valid_until`、`publication_status="draft"`；未提供的字段为 null。只有真实、关键字段齐备且用户明确允许的公开范围已确定，`publish_draft` 才可 `ready`；`ready` 仍需用户在应用中确认。
- `matches[]`：每项含 `source_ref`（`record_type="Listing"`、`record_id`、`updated_at`）、`match_reason`、`conditions_to_confirm`、`public_area`、`next_action`。只放当前有效需求，通常 1–3 个；不输出对方私人资料或假定接受意愿。
- `message_draft`：`target_ref`（需求或交换会话 ID）、`text`、`conversation_stage`；只用于站内草稿。对方身份及地点仅使用当前阶段已获准公开的内容。
- `result_status`：`ready` / `needs_information` / `needs_human_review` / `no_match` / `stale_data`。`ready` 表示草稿或匹配可供**用户查看**，不是已发布、已发送或已成交。`needs_information` 要有具体问题；其他非 `ready` 状态给出 `status_reason`。

未用的模式字段设为 null 或空数组，不把发布草稿、匹配和消息混成一次隐式操作。结构校验按 [结果 Schema](exchange-result.schema.json)；语义上的资格、隐私和时效还需应用复核。

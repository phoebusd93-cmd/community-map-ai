# Skill F 事件与输出契约（首版）

`schema_version` 为 `1.0.0`。应用负责维护不可覆盖的 `JourneyEvent` 日志、核验结论、材料卡版本和分享权限；F 从应用提供的**有效事件快照**生成文字。F 不直接推断活动是否完成，也不更改日志。

## 必需输入

| 字段 | 规则 |
| --- | --- |
| `material_card_id`、`card_version`、`display_id` | 应用中的材料卡身份及当前版本；展示编号如 `001` 仅在同批次有效 |
| `material_history` | 已核对的材料名称、主要变化及对应版本；不得用 A 的参考估计冒充实测 |
| `ledger_revision`、`snapshot_status`、`generated_at` | 应用给出的事件日志版本、是否当前有效、可信时间；版本不一致返回 `stale_data` |
| `effective_events[]` | 应用应用撤回、更正后提供的有效事件；每项至少有 `event_id`、`event_type`、`occurred_at`、`verification_status`、关联材料卡 ID/版本、来源业务记录 ID、可见范围 |
| `share_consent` | 私人/社区/公开及用户允许使用的事件和照片范围；未明确授权时只生成私人摘要 |

可选输入：经用户授权的成果照片引用（`asset_id`、可见范围、用户说明）、经核验的重量或其他指标原始记录、用户偏好的文案语气。照片无法读取时不描述画面，可继续生成无照片文字。精确地址、联系方式、他人身份和照片定位元数据不应进入模型；若误入输入，也不得出现在分享文案中。

## 有效事件与成果判定

1. `verification_status=verified` 且属于当前有效快照的事件才可用于事实叙述。事件日志是追加记录；取消、撤回或更正由应用先计算有效状态，F 不根据自然语言猜测哪条记录胜出。
2. `route_selected`、`reserved`、`enrolled` 只能描述进度，不能作为成果；教程生成和步骤答疑不作为线下旅程事件。至少一条 `collection_completed`、`exchange_completed`、`repair_completed`、`workshop_completed` 或 `reuse_completed` 的已核验有效事件，才允许 `result_status=ready` 的成果卡。已取消且无完成事件时返回 `no_match` 并说明目前没有完成成果。
3. 发现同一行动有互相冲突且未由应用决断的核验事件，返回 `needs_human_review`；日志或材料卡版本过期返回 `stale_data`。缺少影响叙述的关键信息返回 `needs_information`，只问能改变当前记录的最少问题。
4. 私人旅程按 `occurred_at` 升序，时间相同时按应用记录顺序。每一段绑定 `event_id`，保留预约、取消与最终完成的不同含义。`outcome_event_id` 指向经核验的完成事件，不得用路线或预约 ID 替代。
5. 公开文案只使用用户同意公开的事件/照片字段。即使私人摘要可以显示活动地点，公开版也只给获准的社区级地点；个人交换双方的身份和门牌号一律不写。未经验证的重量、减碳量、参与人数、奖励值和徽章不进入结果。

## 结构化结果

顶层：`schema_version`、`skill_name="circular-journey"`、`material_card_id`、`card_version`、`ledger_revision`、`generated_at`、`result_status`、`outcome_event_id`、`journey_entries`、`private_story`、`share_scope`、`share_text`、`photo_caption_drafts`、`questions`、`status_reason`、`requires_user_confirmation=true`。

- `journey_entries[]`：`event_id`、`event_type`、`occurred_at`、`summary`、`source_record_id`。仅引用应用核验的有效事件；按时间排序。
- `private_story`：面向材料所有者的简明经过，不添加未发生步骤。若没有完成成果为 null。
- `share_scope`：`private` / `community` / `public`。未获分享授权时为 `private` 且 `share_text=null`；有授权时 `share_text` 仍是待用户确认的草稿，不自动发布。
- `photo_caption_drafts[]`：`asset_id`、`caption`、`requires_confirmation=true`；仅使用已授权照片且与可见内容一致。图片不可见或没有照片时为空。
- `result_status`：`ready` / `needs_information` / `needs_human_review` / `no_match` / `stale_data`。`ready` 必须有有效完成事件、非空旅程和私人摘要；其他状态不得输出成果故事。各状态与字段关系见 [结果 Schema](journey-result.schema.json)。

面向用户展示成果卡时，可显示材料编号、简短时间线、完成行动和“分享草稿待确认”。若尚无已核验完成事件，说明目前所处阶段，不能显示“已完成”或点亮地图。

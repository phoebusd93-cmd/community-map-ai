# Skill E 输入输出契约（首版）

`schema_version` 为 `1.0.0`。E 只为已报名的真实 `Course` 提供准备和课程步骤解释。应用保存课程、报名、材料卡、进度与现场规则的可信版本，E 不写回这些业务记录。

## 输入

共同必需：`mode`（`prepare` / `step_help`）、`course_id`、`course_version`、`course_updated_at`、`course_snapshot_status`、`enrollment_id`、`enrollment_status`、应用提供的 `generated_at`、课程要求的材料/工具及其来源、允许展示的课程安排和现场安全规则。`course_snapshot_status=current` 且 `enrollment_status=confirmed` 才能提供个性化学习结果。旧版本、课程取消或报名记录缺失时不能猜测。

可选：材料卡列表（每项 `material_card_id`、`card_version`、展示编号、已核对属性与课程适用状态）、用户已确认的工具、课程提供的工具、学习进度（`progress_id`、`step_id`、保存版本）、用户问题与已采取的操作。数量、尺寸和工具可用性不明确时标为待核对，不凭图估计满足硬性课程门槛。

`step_help` 还必须有课程步骤正文及稳定 `step_id`，包括本步目标、所需材料工具、课程规定的动作与完成标准、现场协助要求。用户指向其他步骤时应用读取该步骤的当前版本；E 不把口头提问当作已保存进度。`prepare` 读取课程全局要求，不要求用户先开始制作。

## 决策与安全

1. 核对课程与报名。课程或进度版本过期返回 `stale_data` 并请求应用刷新；课程不存在或已取消返回 `no_match`；报名未确认返回 `needs_information`，明确需要应用中的已确认记录，不能让用户口头授权代替。
2. 对材料和工具逐项比较课程要求与已确认事实。课程提供的物品标记为课程提供；用户拥有但未核实适用的标记待核对；缺少必需物品列缺口。允许提供有缺口的准备清单，但不能表述为“已经准备齐全”。
3. 普通步骤可用通俗语言解释课程已写的动作和完成标准。切割、加热、电器、化学品、未知材料、明显破损或课程明确要求老师操作的步骤，只转述课程允许范围并说明需现场老师处理；出现新的安全疑虑时 `needs_human_review`，不提供独立危险操作流程。
4. 用户离开后返回，以应用保存的 `step_id` 和版本继续。步骤不在当前课程中或关键正文缺失时返回 `needs_information` / `stale_data`，不能凭通用手工经验补写课程步骤。

## 结构化结果

顶层包含：`schema_version`、`skill_name="workshop-learning"`、`mode`、`course_ref`（ID、版本、更新时间）、`enrollment_id`、`generated_at`、`result_status`、`material_card_refs`、`preparation_items`、`step_answer`、`questions`、`status_reason`、`next_action`。身份和时间从可信输入沿用；缺少可信字段时先请调用方补齐，不伪造生产记录。

- `preparation_items[]`：每项含 `requirement_id`、`category`（material / tool / logistics / safety）、`requirement_level`（required / optional / info）、`item`、`availability`（confirmed / course_provided / missing / to_confirm）、`note`。不把可选装饰当成必需。
- `step_answer`：`step_id`、`explanation`、`completion_check`、`instructor_required`、`instructor_reason`；仅 `step_help` 且可解释时出现。无法可靠核对的完成标准为 null，不自行发明。若需现场判断，说明具体原因，不能仅给笼统免责声明。
- `result_status`：`ready`、`needs_information`、`needs_human_review`、`no_match`、`stale_data`。`ready` 表示可以展示准备清单或课程步骤解释，不表示已完成、已验证安全或已签到。非 `ready` 状态说明原因；确需用户/应用提供关键字段时列最少的问题。

面向用户只展示所需清单或当前步骤说明。必要时显示“需课程老师确认”的具体位置和原因；普通步骤不常规附安全段落。不得输出伪造的课程、报名、工具库存、完成事件或地图点位。

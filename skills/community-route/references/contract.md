# Skill C 输入输出契约（首版）

本契约适用于社区 2D 地图上的材料去向比较。应用负责查找点位、权限过滤、快照时效、材料卡版本及业务状态转移；C 只对可信快照进行适配解释。`schema_version` 为 `1.0.0`，后续改字段须升级版本。

## 必需输入

| 字段 | 由谁提供 | 规则 |
| --- | --- | --- |
| `material_card_id`、`card_version`、`display_id` | 应用 | 全局 ID、当前版本、批次内 `001` 等编号；不得仅靠展示编号找材料 |
| `card_state` | 应用 | `待确认` / `待补信息` / `待人工判断` / `可选路线` / `仅允许安全去向`；A 的 `assessment_status` 保留但不能代替业务状态 |
| `material_facts` | A 经用户核对后的材料卡 | 名称、材质、数量及限定、尺寸依据、完整性、必要的风险和预处理；估计尺寸不作为硬性准入值 |
| `review_decision` | 应用中的人工记录，按需 | 仅安全受限材料使用；含结论、可去向类别、适用材料卡版本与记录 ID；没有记录不得擅自放行 |
| `candidates` | 应用从业务库筛选 | 每项有 `record_type`、`record_id`、`updated_at`、`snapshot_status`、准入要求、当前业务状态、可公开地点、有效时间；可含应用内 `AppAction` 自主改造入口；`snapshot_status=current` 由应用核定 |
| `route_permissions` | 应用 | 对交换、自主制作等路线分别给出核验后的可用资格；不能只凭 `assessed` 或 `可选路线` 推断每类行动均可做 |
| `generated_at` | 应用可信时钟 | 用于输出时间与快照比对；模型不得自造当前时间 |

可选输入：城市/区县或社区范围、出行方式、用户明确偏好、应用已计算的距离或行程信息。只需粗粒度位置；不要求精确住址或自动定位。候选数据可能包括 `map_point_id`、`action_type`、`accepts_materials`、`quantity_range`、`size_requirements`、`service_status`、`opening_window`、`capacity_status`、`valid_until`、`public_location`、`distance_meters` 及其计算来源。接收范围与容量必须是业务记录，不从机构名称推断。

## 候选筛选

1. 先检查材料卡版本与状态。调用方报告的版本和当前保存版本不一致时返回 `stale_data`，不能沿用旧推荐。`待确认`、`待补信息` 对应 `needs_information`；`待人工判断` 对应 `needs_human_review`。
2. 只考虑有记录 ID、`snapshot_status=current`、在有效期内、对当前用户可见且路线权限允许的候选。过期需求、已取消任务、已满课程、永久关闭站点、接收条件不符的点位直接排除。自主改造需要应用提供当前有效的 `AppAction` 记录和与 B 一致的 `eligible` 制作资格；没有实体点位时 `map_point_id=null`。多个来源互相矛盾时不选择其中一个作事实，返回需业务方核实的缺口。
3. 若站点现在未开放但有可信下一开放时段，可以将其列为未来候选并明确时间；不能写“现在前往”。开放时间或接收范围未核实时，不宣称能到访或已接收。专业安全去向必须有明确的接收类别和人工处置依据。
4. 只有候选所需的尺寸、数量等硬性条件已由可信证据满足时，才能称其可行。A 的常识估计只可作参考；缺实测且影响匹配时，把该候选置于待确认说明，不列入可直接行动的路线。其他不依赖该条件的候选仍可继续。
5. 若无候选是因为地区未指定或某项关键材料事实缺失，返回 `needs_information` 并只问最关键的一项；若已有完整、有效范围但无匹配，返回 `no_match`；若候选快照全过期或缺少核验状态，返回 `stale_data`。不能为了凑足 2–3 条而编造记录。

## 结构化输出

```json
{
  "schema_version": "1.0.0",
  "skill_name": "community-route",
  "material_card_id": "card-123",
  "card_version": 2,
  "generated_at": "由应用提供的时间",
  "result_status": "ready",
  "routes": [
    {
      "route_type": "exchange",
      "source_ref": {"record_type": "Listing", "record_id": "listing-45", "updated_at": "来源记录更新时间"},
      "map_point_id": null,
      "public_location": "社区级区域名称",
      "eligibility_basis": "材料与该需求匹配的已核实条件",
      "reason": "为什么适合这张材料卡",
      "next_action": "查看需求详情并由用户确认",
      "time_note": null,
      "distance_note": null
    }
  ],
  "questions": [],
  "status_reason": null
}
```

`route_type` 使用 `exchange`、`donate`、`repair`、`workshop`、`creative_reuse`、`collection`、`safe_collection` 之一；具体类型必须对应候选记录的真实服务或应用内动作。`creative_reuse` 指向 B 的自主方案，`workshop` 指向真实课程和 E 的学习支持，二者不可混同。`source_ref` 可让应用重新查询记录，而不是把生成文本当作业务事实。`map_point_id` 只引用现有公开点位；无公开点位时为 null。`time_note` 与 `distance_note` 无可靠数据时为 null。`routes` 只放可直接查看并继续核对的有效候选，数量可以为 0–3。

`result_status` 取 `ready`、`needs_information`、`needs_human_review`、`no_match`、`stale_data`。`ready` 必须有至少一条路线和非空来源；其他状态的 `routes` 为空，`status_reason` 说明原因；`needs_information` 的 `questions` 至少一项，其他状态通常为空。`generated_at`、卡片 ID 和版本从可信输入原样传递，由应用核验后保存；没有可信值时请求调用方补充，不伪造生产记录。

面向用户的路线卡只显示有用的地点、时间、条件、理由和下一步；不显示 JSON 字段名、内部版本或无关免责声明。明显安全限制和必须人工核对的条件要明确显示。只有当前有效的业务数据支持时，才能使用“正在接收”“还有名额”“距离 X 米”等措辞。

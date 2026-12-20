# 端到端工作流与状态契约

合并工作流契约版本2.0。它统一规定识别初评、材料适配、资格确认、方案、教程和图片任务之间的传递；各阶段仍保留自己的 `schema_version`，避免把旧下游响应伪装成未经迁移的新协议。识别输出使用 `assessment.schema.json` 的1.1版，下游响应沿用 `response.schema.json` 的1.0.0版。先检查真实网页接口再建立适配层，不能假定界面截图就是原始响应。JSON Schema可按项目技术栈映射。

## 初评到方案的唯一适配入口

识别阶段输出 `{schema_version:"1.1", items:[]}`。网页服务端必须先按 `assessment.schema.json` 校验，再调用与 `scripts/normalize_materials.py` 等价的适配器，不能让内容模型直接猜字段。

| 初评字段 | 方案引擎字段 | 规则 |
| --- | --- | --- |
| `id` | `material_id` | 保留前导零，禁止重新编号 |
| `source_images` | `source_images` | 原样保留，用于回看证据 |
| `item_name.value` | `name` | null时使用“未识别物品”，不得编造 |
| `material.value` | `material_description` | 保留宽泛材质及不确定性 |
| `quantity.value` | `quantity.raw/min/max/kind/unit` | 仅解析明确数量；估计不变成库存下限 |
| `dimensions.value` | `dimensions_raw` | 证据范围保存在 `assessment_record`，不得推广到整批 |
| `condition.value` | `condition` | 仅转写，不据此认证安全或承重 |
| `reusable_features[].value` | `reusable_features[]` | 过滤null，保留原证据快照 |
| `preprocessing[]` | `preprocessing` | 为兼容下游显示合并成文字，原数组保留在快照 |
| `risk_notes[].value` | `risk_notes` | 为兼容下游显示合并成文字，原证据保留 |
| 完整初评item | `assessment_record` / `raw_record` | 不丢弃证据、问题、冲突和路由标记 |

适配后的新增字段 `assessment_status`、`human_review_required`、`clarification_needed` 和 `source_images` 供网页路由使用。兼容旧中文记录时这些字段可缺省；新的图片识别流程必须提供。

资格映射是单向保守的：`human_review_required=true` 立即映射为 `eligibility=needs_review`；其他初评状态映射为 `eligibility=null`，绝不自动成为 `eligible`。`needs_information` 的关键问题回答后要重新生成或修订对应初评记录。只有可信服务端的资格步骤可以将材料保存为 `eligible` 或 `excluded`。

## 请求与可信上下文

事件建议为assess_materials、recommend、select_plan、ask_step、revise_inputs、retry_image、recycling_query、enter_demo、exit_demo。路由路径服从项目结构。

请求携带session_id、mode、request_id、input_revision、event、payload。后端校验会话与参数，模式只能由定义的切换操作改变。选择方案携带plan_id和plan_version；追问携带tutorial_id、tutorial_version及可选step_id。读取后端保存的对象，不信任客户端提交的“无风险”材料、锁定方案或模型修改的资格。

request.schema.json校验请求外壳；payload按事件在项目服务端进一步校验：assess_materials接收待规范化的上游记录；recommend读取服务端已核对材料；select_plan必须有plan_id和plan_version；ask_step必须有tutorial_id、tutorial_version、question，可附step_id；revise_inputs只允许修改已定义材料信息；retry_image必须有image_id与当前tutorial_version；recycling_query接收city、district、item_category；enter_demo与exit_demo通过服务端切换独立会话。缺字段或引用过期对象时拒绝，不用默认值猜测。所有ID都要校验所属会话。

流程：图片与说明→识别初评→schema校验→规范化→资格判断→材料核对→直接推荐→已选快照→教程→图片任务。不能仅凭没有出现危险关键词就判定可用。

## 中文字段

| 上游 | 内部 | 处理 |
| --- | --- | --- |
| 材料编号 | material_id | 字符串，保留001；缺失时生成本次编号并记录 |
| 物品名称 | name | 保留名称 |
| 材料／材质 | material_description | 复合材料保留，不只取外壳 |
| 外观特点／可利用特点 | appearance / reusable_features | 观察与用途特点分开 |
| 数量 | quantity | raw、min、max、unit、kind、source；至少6是下限，max=null |
| 尺寸估计／尺寸 | dimensions_raw | 原文保留，不伪造单位或数值 |
| 尺寸适用范围 | dimensions_scope | 未单列时以原文为准，不扩大AA等子集范围 |
| 完整程度／状态 | condition | 保留不确定性 |
| 风险说明 | risk_notes | 缺失不等于无风险 |
| 基础预处理／预处理建议 | preprocessing | 待人工检查不等于检查通过 |

normalize_materials.py支持初评 `{schema_version:"1.1",items:[...]}`、单条旧中文对象、旧对象列表和含materials列表的旧包装。其他格式报错。仅解析清楚的阿拉伯数字数量；复杂或中文数量原文保留为unknown。默认来源是识别输出，不是用户确认。保留raw_record；初评输入另外保留assessment_record及来源图片。

## 材料资格与库存

eligibility为null、eligible、needs_review、excluded。null表示未评估，计划仅能使用eligible材料。资格是后端保存的评估状态，不由简单勾选绕过。电池截图的风险样例为needs_review；只有它时material_attention，混有可用材料时可只使用其他材料。

quantity.kind为exact、lower_bound、upper_bound、range、estimate、unknown。下限或估算不等于精确库存；影响方案时先确认。min/max未知用null，不是0。需求量也未知时不能判为足够。

## 响应与快照

见[response.schema.json](schemas/response.schema.json)。外层字段为schema_version、mode、session_id、request_id、input_revision、status、materials、user_profile、questions、plans、selected_plan、tutorial、image_jobs、answer、recycling、issues、error。

status：needs_info、material_attention、plans_ready、tutorial_ready、answer_ready、no_match、recycling_search_ready、error。未配置、超时、服务失败、输入无效、额度用尽用error，不伪装成没有可行方案。

不显示推荐问卷；未知工具为null，工具[]表示明确没有。plan包含material_usage、equipment、branch_id、time、source、validation、outline。equipment.role为required、conditional、optional、repair_only，needed表示该分支实际需要。needed且available不是true时先处理缺失条件。

time记录动手、等待和总历时范围及估算依据，不重复相加重叠等待。教程的材料、工具、分支、时间、source与validation复制已选快照。新生成和初稿均untested，不由模型升级成试做。

教程通过tutorial.plan_snapshot完整保存已选方案；该对象必须与selected_plan一致。教程中的步骤、预处理和使用说明在快照之外展开。首次确定文字后，每个实际主要步骤必须有一个独立image_job，未生成也以not_started记录。后台维护任务重试的request_id，不要求它等于本次响应的request_id。

step_id在教程内唯一稳定。图片绑定tutorial_id、tutorial_version、step_id、input_revision、request_id；重试产生新request_id。前端和后端同时验证会话、版本、任务编号，过期结果不得覆盖当前输入。

## 图片、地图和输出边界

图片状态not_started、generating、ready、failed、needs_review；仅ready允许非空asset_url。检查前可为needs_review，不显示未通过图片。地址是部署侧受控HTTPS或项目相对路径，不是模型伪造域名或用户电脑路径。图文检查能力不可用时不得假称已检查。

recycling记录city、district、item_category、query、search_url、verified_points=false。未选地区先needs_info。应用根据允许的官方地图域名构造、编码并验证搜索URL；未配置时URL为null，仅复制查询词。只传地区和物品查询，不传整个会话、图片或凭证。

模板占位不得作为有效教程索引。库内原稿与AI适配版本来源分开，修改关键结构后不继承实物试做结论。

## 样例性质

battery-upstream.json为用户截图转录，不是API原始响应；battery-response.json为预期分流。demo-session.json的材料数量尺寸是演示设定，包含3个方案和教程；图片任务未生成。plans-ready.json、tutorial-ready.json用于直接驱动页面测试。

内置检查器仅实现本包实际用到的schema子集及有限语义规则。项目接入还需使用标准校验库、服务端状态核验和真实交互测试，不能依赖它作完整安全鉴定。

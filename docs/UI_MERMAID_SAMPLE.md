# Mermaid 视觉验证

下图必须直接显示为流程图，而不是代码块。工具栏应提供缩小、适应宽度和放大，图表区域支持拖动平移。

```mermaid
flowchart LR
    OPEN["打开 Markdown"] --> PARSE["解析 AST"]
    PARSE --> SAFE["生成安全 HTML"]
    SAFE --> READ["专注阅读"]
    READ --> UPDATE{"文件有更新?"}
    UPDATE -->|是| PARSE
    UPDATE -->|否| READ
```

## 主表和明细

两张单据共用工序。汇报单下的明细和工时记录应当相邻，变更单靠近自己的明细。检查汇报单的上一版关系仍然可见。悬停在工序表的任意字段上，确认两条 `task_code` 和对应的明细表一起高亮。点击表头锁定，两条线应同时出现动效。点击其中一个标签，确认切换到单条关系。放大并拖动后仍能追线。点击空白处恢复全图。

```mermaid
erDiagram
    REPORT ||--o{ LINE : "report_id"
    TASK ||--o{ LINE : "task_code"
    CHANGE ||--o{ CHANGE_LINE : "change_id"
    TASK ||--o{ CHANGE_LINE : "task_code"
    REPORT ||--o{ HOURS : "report_id"
    REPORT |o--o| REPORT : "上一版"
    REPORT["汇报单"] {
        int id PK
    }
    CHANGE["变更单"] {
        int id PK
    }
    LINE["汇报明细"] {
        int report_id FK
        string task_code FK
    }
    HOURS["工时记录"] {
        int report_id FK
    }
    CHANGE_LINE["变更明细"] {
        int change_id FK
        string task_code FK
    }
    TASK["工序"] {
        string code PK
    }
```

## 并行步骤与汇合

版本准备、检查和审批从同一层开始。检查通过后进入复核，复核与审批汇合后回读。最后，版本准备和回读汇合后发布。

```mermaid
flowchart LR
    A[准备] --> B[版本准备]
    A --> C{检查}
    A --> D[审批]
    B --> Z[发布]
    C -->|通过| E[复核]
    E --> F[回读]
    D --> F
    F --> Z
```

[返回 UI Walk 样本文档](UI_WALK_SAMPLE.md)

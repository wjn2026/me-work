---
title: Zensical
---

## [Icon](https://zensical.org/docs/authoring/icons-emojis/#included-icon-sets){target="_blank"}



## [Front matter](https://zensical.org/docs/authoring/frontmatter/#page-status-zensicaltoml){target="_blank"}

*   **`title`（页面标题）**：用于覆盖该页面在导航栏以及 HTML `<title>` 标签中显示的标题。
*   **`description`（页面描述）**：为页面添加描述信息，该信息会被插入到页面的 HTML `<head>` 中的 `<meta>` 标签内。
*   **`icon`（页面图标）**：为页面指定一个在导航栏中显示的图标，图标必须来自系统包含的图标集（例如 `icon: lucide/braces`）。
*   **`status`（页面状态）**：为页面分配一个状态，该状态会显示在侧边栏导航中。系统内置了 `new`（新添加）和 `deprecated`（已弃用）两个状态标识符，你也可以在配置文件中自定义其他状态。
*   **`template`（页面模板）**：用于为特定页面指定一个自定义模板，从而替代系统默认的模板进行渲染。

```yaml
---
title: 我的页面标题
description: 这是一段页面描述信息。
icon: lucide/braces
status: new
template: custom-template.html
---

# 正文内容从这里开始...
```

---

## nav 导航配置

可以使用* 通配符

```
nav: 
    - cs*.md
    - *
```
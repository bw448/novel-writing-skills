# 长篇小说写作 skills

三个 Claude Code 技能，连起来用，就能从零写一部长篇网文：先搭大纲，再逐章规划，最后写正文。

## 三个技能怎么配合

按这个顺序用：

1. **bestseller-novel-outline** —— 定世界观、人物、全书大纲、伏笔
2. **outline-refinement** —— 把每一章拆成详细的写作提纲
3. **novel-chapter-write** —— 照着提纲写正文

## 安装

把 `skills/` 里的三个文件夹复制到 `~/.claude/skills/`：

```bash
cp -r skills/* ~/.claude/skills/
```

Windows（PowerShell）：

```powershell
Copy-Item -Recurse skills\* ~\.claude\skills\
```

## 怎么用

装好后，在 Claude Code 里直接说就行，比如：

```
用 bestseller-novel-outline 帮我策划一部玄幻小说
```

写正文前，把 `scripts/check_chapter.sh` 复制到你的小说项目根目录，它能自动检查章节格式。

## License

MIT

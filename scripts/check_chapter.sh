#!/bin/bash
# 章节正文完成后的自动检查脚本
# 用法：bash check_chapter.sh 第XXXX章.txt
#       或 bash check_chapter.sh （检查所有定稿）

TARGET_DIR="08_章节正文/定稿"

if [ -n "$1" ]; then
    FILES=("$TARGET_DIR/$1")
else
    cd "$(dirname "$0")"
    FILES=($(ls "$TARGET_DIR"/第*.txt 2>/dev/null | grep -v 旧版))
fi

echo "═══════════════════════════════════════"
echo "  章节正文自动检查"
echo "═══════════════════════════════════════"
echo ""

PASS=0
FAIL=0

for f in "${FILES[@]}"; do
    [ ! -f "$f" ] && echo "❌ 文件不存在: $f" && continue

    chap=$(echo "$(basename "$f")" | grep -oP '第\d+章')
    issues=""

    # === 基础标点 ===

    # 1a. 段尾缺标点（排除空行、标题行、合法标点结尾）
    missing=$(sed -n '/^[[:space:]]*$/b; /^第[0-9]/b; /[。？！…"—」）a-zA-Z0-9]$/b; p' "$f" | wc -l)
    [ "$missing" -gt 0 ] && issues="$issues ❌段尾缺标点($missing)"

    # 1b. 段尾逗号
    comma_end=$(grep -c '，$' "$f" 2>/dev/null)
    [ "$comma_end" -gt 0 ] && issues="$issues ❌段尾逗号($comma_end)"

    # 1c. 对话缺标点（独立成段的引号行）
    bare_dialogue=$(grep -cP '^"[^"。？！…—]{2,60}"\s*$' "$f" 2>/dev/null)
    [ "$bare_dialogue" -gt 0 ] && issues="$issues ❌对话缺标点($bare_dialogue)"

    # 1d. 行尾引号缺标点（说/问/道："XX" 或 ，"XX" 行尾无标点）
    end_quote=$(grep -cP '[：，]"[^"。？！…—]{1,60}"\s*$' "$f" 2>/dev/null)
    [ "$end_quote" -gt 0 ] && issues="$issues ❌行尾对话缺标点($end_quote)"

    # === 字数（2026-08-12 调整为番茄平台标准：1800-2600）===
    chars=$(wc -m < "$f")
    if [ "$chars" -lt 1800 ]; then
        issues="$issues ⚠️字数不足($chars)"
    elif [ "$chars" -gt 2600 ]; then
        issues="$issues ⚠️字数超限($chars)"
    fi

    # === 句逗比例 ===
    periods=$(grep -oP '。' "$f" | wc -l)
    commas=$(grep -oP '，' "$f" | wc -l)
    ratio=$(echo "scale=1; $commas/$periods" | bc 2>/dev/null)
    [ -z "$ratio" ] && ratio="N/A"
    if [ "$(echo "$ratio < 1.0" | bc 2>/dev/null)" = "1" ]; then
        issues="$issues ⚠️逗号偏少(1:$ratio)"
    fi

    # === AI结构级 ===

    # 破折号（2026-08-03 修正：上限从3降为2，目标0）
    dashes=$(grep -oP '——' "$f" 2>/dev/null | wc -l)
    [ "$dashes" -gt 2 ] && issues="$issues ❌破折号($dashes>2)"

    # "不是…是…"对比句式（2026-08-12 新增：番茄机器检测权重最高的AI指纹，每章≤2处）
    notis=$(grep -oP '不是[^。]{1,25}是' "$f" 2>/dev/null | wc -l)
    [ "$notis" -gt 2 ] && issues="$issues ❌不是…是…($notis>2)"

    # 笔记本框架
    nb=$(grep -c '翻开笔记本\|合上笔记本' "$f" 2>/dev/null)
    [ "$nb" -gt 2 ] && issues="$issues ❌笔记本框架($nb)"

    # 风险标签
    risk=$(grep -cP '风险.[低中高]' "$f" 2>/dev/null)
    [ "$risk" -gt 0 ] && issues="$issues ❌风险标签($risk)"

    # 编号列表
    numbered=$(grep -cP '[一二三四五六七八九十]、' "$f" 2>/dev/null)
    [ "$numbered" -gt 0 ] && issues="$issues ❌编号列表($numbered)"

    # 档案体
    archive=$(grep -cP '(动机|背景|能力|对策|漏洞).{0,10}：' "$f" 2>/dev/null)
    [ "$archive" -gt 0 ] && issues="$issues ❌档案体($archive)"

    # 总结性旁白
    summary=$(grep -cP '(的速度和|是唯一|不能再做|不一样了$|的标准)' "$f" 2>/dev/null)
    [ "$summary" -gt 0 ] && issues="$issues ⚠️总结旁白($summary)"

    # 多句段短句开头（2026-08-12 修正正则：只抓"段首短句+句号+段内还有句子"，不再误报单句逗号串联）
    short_open=$(grep -cP '^[\x{4E00}-\x{9FFF}]{1,12}。.*。' "$f" 2>/dev/null)
    [ "$short_open" -gt 0 ] && issues="$issues ⚠️多句段短句($short_open)"

    # 句号断句短句审计（2026-08-12新增：全文含台词，台词内部同样适用）
    # 本检查列出"候选"，人工复核判据（见记忆 short-sentence-period-rule）：
    #   短句是前面句子的"延续碎片"→合并（句号改逗号）；独立意思/动作/情绪/记录→放行
    # 脚本自动豁免：独句段/段落首句/感叹疑问句（！？）/引号整句回复/对话引导语/引导语+短回复
    short_sents=$(python3 - "$f" <<'PYEOF' 2>/dev/null
import re, sys
text = open(sys.argv[1], encoding='utf-8').read()
paras = text.split('\n\n')
flags = []
for pi, p in enumerate(paras, 1):
    if not p.strip() or p.strip().startswith('第'):
        continue
    sents = [s.strip() for s in re.split(r'(?<=[。？！])', p) if s.strip()]
    if len(sents) == 1:
        continue
    for si, s in enumerate(sents):
        if si == 0:
            continue  # 段落首句豁免（如"他走进堂屋。"）
        if s.endswith(('！', '？')):
            continue  # 感叹/疑问句豁免（如"这狗是我的！你赔钱！"）
        cn = len(re.findall(r'[一-鿿]', s))
        if not (0 < cn < 14):
            continue
        if s.startswith('"') and '"' not in s[1:-1]:
            continue
        if re.search(r'(问|说|道|重复了一遍|又说)[。]?$', s):
            continue
        if re.search(r'"[^"]{1,13}[。]$', s):
            continue  # 引导语+短回复
        flags.append('L%d:%s' % (pi, s[:18]))
print(' '.join(flags[:6]) + ('…' if len(flags) > 6 else ''))
PYEOF
)
    [ -n "$short_sents" ] && issues="$issues ⚠️句号短句($short_sents)"

    # === 输出 ===
    if [ -z "$issues" ]; then
        echo "✅ $chap — 全部通过（$chars字，逗号:句号≈1:$ratio）"
        PASS=$((PASS + 1))
    else
        echo "❌ $chap:$issues"
        FAIL=$((FAIL + 1))
    fi
done

echo ""
echo "═══════════════════════════════════════"
echo "  通过: $PASS  未通过: $FAIL"
echo "═══════════════════════════════════════"

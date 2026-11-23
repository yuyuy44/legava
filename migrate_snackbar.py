import io, os, re

# 迁移 showSnackBar(SnackBar(content: Text(EXPR))) -> AppToast.showMessage(EXPR)
# 用括号匹配解析参数，支持多行与 EXPR 内的方法调用。
# 跳过：action/duration、嵌套 Text()、无法识别的调用者前缀。

def match_paren(s, i):
    depth = 0
    in_s = in_d = esc = False
    while i < len(s):
        c = s[i]
        if in_s:
            if esc: esc = False
            elif c == '\\': esc = True
            elif c == "'": in_s = False
        elif in_d:
            if esc: esc = False
            elif c == '\\': esc = True
            elif c == '"': in_d = False
        else:
            if c == "'": in_s = True
            elif c == '"': in_d = True
            elif c == '(': depth += 1
            elif c == ')':
                depth -= 1
                if depth == 0: return i
        i += 1
    return -1

# SnackBar( content: Text( EXPR ) ) —— 用括号匹配找 EXPR
def parse_snackbar_arg(arg):
    a = arg.lstrip()
    if not a.startswith('SnackBar('):
        return None
    if 'action:' in a or 'duration:' in a or 'behavior:' in a:
        return None
    # 找 SnackBar 的内容
    sb_open = a.index('(')
    sb_close = match_paren(a, sb_open)
    if sb_close is None or sb_close != len(a.rstrip()) - 1:
        return None
    body = a[sb_open + 1:sb_close].strip()
    m = re.match(r'^content\s*:\s*Text\(', body)
    if not m:
        return None
    txt_open = body.index('(', m.start())
    txt_close = match_paren(body, txt_open)
    if txt_close is None:
        return None
    expr = body[txt_open + 1:txt_close].strip()
    tail = body[txt_close + 1:].strip().rstrip(',')
    if tail:
        return None
    if 'Text(' in expr or not expr:
        return None
    return expr

# 从 showSnackBar 起点向前找可删除的对象前缀
def find_prefix_start(text, idx):
    ls = text.rfind('\n', 0, idx) + 1
    line = text[ls:idx]
    # 行内只有 缩进 + 对象.  才可安全删除
    m = re.match(
        r'^(\s*)(?:ScaffoldMessenger\.of\([^)]*\)|ScaffoldMessenger\.maybeOf\([^)]*\)|[A-Za-z_]\w*)\.$',
        line,
    )
    if m:
        return ls, m.group(1)
    return None, None

root = 'lib'
changed_files = replaced = skipped = 0
part_files = []

for dirpath, _, files in os.walk(root):
    for name in files:
        if not name.endswith('.dart'): continue
        p = os.path.join(dirpath, name).replace('\\', '/')
        s = io.open(p, encoding='utf-8').read()
        if 'showSnackBar' not in s: continue
        pos = 0
        edits = []
        while True:
            idx = s.find('showSnackBar(', pos)
            if idx < 0: break
            open_p = idx + len('showSnackBar')
            close = match_paren(s, open_p)
            if close < 0:
                pos = idx + 1
                continue
            expr = parse_snackbar_arg(s[open_p + 1:close])
            stmt_start, indent = find_prefix_start(s, idx)
            if expr is None or stmt_start is None:
                skipped += 1
                pos = close + 1
                continue
            # close 之后必须是 ';'
            end = close + 1
            while end < len(s) and s[end] in ' \t\r\n': end += 1
            if end >= len(s) or s[end] != ';':
                skipped += 1
                pos = close + 1
                continue
            end += 1
            edits.append((stmt_start, end, f'{indent}AppToast.showMessage({expr});'))
            pos = end

        if not edits: continue
        for start, end, rep in reversed(edits):
            s = s[:start] + rep + s[end:]
        is_part = re.search(r'^\s*part of\s+', s, re.M) is not None
        if not is_part and "import 'package:legava/utils/app_toast.dart';" not in s:
            lines = s.split('\n')
            idxs = [i for i, l in enumerate(lines) if l.startswith('import ')]
            lines.insert(idxs[-1] + 1 if idxs else 0,
                         "import 'package:legava/utils/app_toast.dart';")
            s = '\n'.join(lines)
        elif is_part:
            part_files.append(p)
        io.open(p, 'w', encoding='utf-8', newline='').write(s)
        changed_files += 1
        replaced += len(edits)

print('changed files:', changed_files)
print('replaced calls:', replaced)
print('skipped calls:', skipped)
for p in part_files:
    print('PART:', p)

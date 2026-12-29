import ast
import os
import re
import sys

CODE_EXTS = {".v", ".vh", ".sv", ".p4", ".py", ".ps1", ".sh"}
EXACT_NAMES = {"Makefile", "rules_bmv2.txt"}
SKIP_DIRS = {".git", "build", "__pycache__", "runs"}


def has_c_comments(text):
    i = 0
    n = len(text)
    in_str = False
    while i < n:
        c = text[i]
        if in_str:
            if c == "\\":
                i += 2
                continue
            if c == '"':
                in_str = False
            i += 1
            continue
        if c == '"':
            in_str = True
            i += 1
            continue
        if c == "/" and i + 1 < n and text[i + 1] in ("/", "*"):
            return True, text.count("\n", 0, i) + 1
        i += 1
    return False, 0


def has_python_comments_or_docstrings(text):
    import io
    import tokenize

    try:
        for tok in tokenize.generate_tokens(io.StringIO(text).readline):
            if tok.type == tokenize.COMMENT:
                return True, tok.start[0], "hash-comment"
    except tokenize.TokenError as exc:
        return True, 1, "tokenize-error: %s" % exc
    tree = ast.parse(text)
    for node in ast.walk(tree):
        if isinstance(node, (ast.Module, ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            if node.body and isinstance(node.body[0], ast.Expr):
                val = node.body[0].value
                if isinstance(val, ast.Constant) and isinstance(val.value, str):
                    return True, node.body[0].lineno, "docstring"
        if isinstance(node, ast.Expr) and isinstance(node.value, ast.Constant) and isinstance(node.value.value, str):
            return True, node.lineno, "standalone-string-comment"
    return False, 0, ""


def has_hash_comments(text, allow_p4_directives=False):
    in_sq = False
    in_dq = False
    for lineno, line in enumerate(text.splitlines(), 1):
        i = 0
        n = len(line)
        in_sq = False
        in_dq = False
        stripped = line.lstrip()
        if allow_p4_directives and re.match(r"^#(include|define|ifdef|ifndef|endif|if|else|elif|undef|pragma)\b", stripped):
            continue
        while i < n:
            c = line[i]
            if in_sq:
                if c == "'":
                    in_sq = False
                i += 1
                continue
            if in_dq:
                if c == "`" and i + 1 < n:
                    i += 2
                    continue
                if c == '"':
                    in_dq = False
                i += 1
                continue
            if c == "'":
                in_sq = True
            elif c == '"':
                in_dq = True
            elif c == "#":
                return True, lineno
            i += 1
    return False, 0


def main():
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
    issues = []
    checked = 0
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fname in sorted(filenames):
            ext = os.path.splitext(fname)[1].lower()
            if ext not in CODE_EXTS and fname not in EXACT_NAMES:
                continue
            path = os.path.join(dirpath, fname)
            rel = os.path.relpath(path, root)
            with open(path, "r", encoding="utf-8") as f:
                text = f.read()
            checked += 1
            if ext in (".v", ".vh", ".sv"):
                bad, line = has_c_comments(text)
                if bad:
                    issues.append("%s:%d C-style comment found" % (rel, line))
            elif ext == ".p4":
                bad, line = has_c_comments(text)
                if bad:
                    issues.append("%s:%d C-style comment found" % (rel, line))
                bad_h, line_h = has_hash_comments(text, allow_p4_directives=True)
                if bad_h:
                    issues.append("%s:%d hash comment found" % (rel, line_h))
            elif ext == ".py":
                bad, line, kind = has_python_comments_or_docstrings(text)
                if bad:
                    issues.append("%s:%d %s found" % (rel, line, kind))
            else:
                bad, line = has_hash_comments(text, allow_p4_directives=False)
                if bad:
                    issues.append("%s:%d hash comment found" % (rel, line))
    print("NO-COMMENT CHECK: %d files scanned, %d violations" % (checked, len(issues)))
    for item in issues:
        print("FAIL:", item)
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env bash
set -euo pipefail
set -x

TARGET="src_B/program.py"

echo "Structure check: syntax"
python3 -m py_compile "$TARGET"

echo "Structure check: AST constraints"
python3 - <<'PY'
import ast, sys

path = "src_B/program.py"
with open(path, "r", encoding="utf-8") as f:
    tree = ast.parse(f.read(), filename=path)

# Require a main guard
has_main_guard = False
for node in ast.walk(tree):
    if isinstance(node, ast.If):
        test = node.test
        if (
            isinstance(test, ast.Compare)
            and isinstance(test.left, ast.Name)
            and test.left.id == "__name__"
        ):
            has_main_guard = True
            break

if not has_main_guard:
    print("ERROR: Missing if __name__ == '__main__' guard", file=sys.stderr)
    sys.exit(1)

print("Structure check passed")
PY


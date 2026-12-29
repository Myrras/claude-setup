#!/bin/sh
hook="$(cd "$(dirname "$0")" && pwd)/../hooks/block-main-edits.sh"
fail=0
export ORCHESTRATOR_MODE=enforce

check() { # name, expect(deny|none), input, [env]
  out=$(printf '%s' "$3" | env $4 sh "$hook"); rc=$?
  case "$2" in
    deny) printf '%s' "$out" | grep -q '"permissionDecision":"deny"' && [ $rc -eq 0 ] ;;
    none) [ -z "$out" ] && [ $rc -eq 0 ] ;;
  esac
  if [ $? -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

check "memory path passes" none "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$HOME/.claude/projects/x/memory/a.md\"}}"
check "scratchpad passes" none '{"tool_name":"Write","tool_input":{"file_path":"/tmp/claude-1/scratch/a.txt"}}'
check "main edit denied" deny '{"tool_name":"Edit","tool_input":{"file_path":"/repo/src/a.php"}}'
check "subagent passes" none '{"agent_id":"abc","tool_name":"Edit","tool_input":{"file_path":"/repo/src/a.php"}}'
check "notebook denied" deny '{"tool_name":"NotebookEdit","tool_input":{"notebook_path":"/repo/a.ipynb"}}'
check "garbage fails closed" deny 'garbage'
check "unset mode passes" none '{"tool_name":"Edit","tool_input":{"file_path":"/repo/src/a.php"}}' "-u ORCHESTRATOR_MODE"
check "on mode passes" none '{"tool_name":"Edit","tool_input":{"file_path":"/repo/src/a.php"}}' ORCHESTRATOR_MODE=on
check "off mode passes" none '{"tool_name":"Edit","tool_input":{"file_path":"/repo/src/a.php"}}' ORCHESTRATOR_MODE=off
check "unknown mode passes" none '{"tool_name":"Edit","tool_input":{"file_path":"/repo/src/a.php"}}' ORCHESTRATOR_MODE=bogus

lines() { awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) printf "%sx", (i > 1 ? "\\n" : "") }'; } # n lines, JSON-escaped
edit() { # old, new, [extra tool_input fields]
  printf '{"tool_name":"Edit","tool_input":{"file_path":"/repo/a","old_string":"%s","new_string":"%s"%s}}' "$1" "$2" "$3"
}
check "10-line edit passes" none "$(edit "$(lines 10)" "$(lines 10)")"
check "trailing newline at 10 lines passes" none "$(edit "$(lines 10)\n" "$(lines 10)\n")"
check "11-line new_string denied" deny "$(edit a "$(lines 11)")"
check "11-line old_string denied" deny "$(edit "$(lines 11)" a)"
check "replace_all denied" deny "$(edit a b ',"replace_all":true')"
check "small write denied" deny '{"tool_name":"Write","tool_input":{"file_path":"/repo/a","content":"x"}}'
check "small multiedit denied" deny '{"tool_name":"MultiEdit","tool_input":{"file_path":"/repo/a","edits":[{"old_string":"a","new_string":"b"}]}}'
check "empty input denied" deny ''

w='USERPROFILE=C:\Users\x'
check "win memory passes" none '{"tool_input":{"file_path":"C:\\Users\\x\\.claude\\projects\\p\\memory\\a.md"}}' "$w"
check "win plan passes" none '{"tool_input":{"file_path":"C:\\Users\\x\\.claude\\plans\\a.md"}}' "$w"
check "win scratchpad passes" none '{"tool_input":{"file_path":"C:\\Users\\x\\AppData\\Local\\Temp\\claude\\p\\s\\scratchpad\\a.txt"}}' "$w"
check "win project edit denied" deny '{"tool_input":{"file_path":"C:\\Users\\x\\proj\\src\\a.ts"}}' "$w"
check "trailing CR in path passes" none '{"tool_input":{"file_path":"C:\\Users\\x\\.claude\\plans\\a.md\r"}}' "$w"

# Windows jq ends lines with \r\n: fake it with a jq wrapper first on PATH
crlf=$(mktemp -d)
printf '#!/bin/sh\n"%s" "$@" | awk '\''{ printf "%%s\\r\\n", $0 }'\''\n' "$(command -v jq)" > "$crlf/jq"; chmod +x "$crlf/jq"
check "small edit passes with CRLF jq" none "$(edit a b)" "PATH=$crlf:$PATH"
rm -rf "$crlf"

# jq hidden: PATH holds only a copy of cat
sh_bin=$(command -v sh); nojq=$(mktemp -d); trap 'rm -rf "$nojq"' EXIT
src=$(command -v cat); cp "$src" "$nojq/"
[ -f "$(dirname "$src")/msys-2.0.dll" ] && cp "$(dirname "$src")/msys-2.0.dll" "$nojq/"
out=$(printf '{}' | PATH="$nojq" "$sh_bin" "$hook"); rc=$?
if printf '%s' "$out" | grep -q '"permissionDecision":"deny".*jq is not installed' && [ $rc -eq 0 ]; then echo "ok   missing jq denies with jq reason"; else echo "FAIL missing jq denies with jq reason"; fail=1; fi

out=$(printf '{}' | PATH="$nojq" ORCHESTRATOR_MODE=on "$sh_bin" "$hook"); rc=$?
if [ -z "$out" ] && [ $rc -eq 0 ]; then echo "ok   missing jq passes in mode on"; else echo "FAIL missing jq passes in mode on"; fail=1; fi

exit $fail

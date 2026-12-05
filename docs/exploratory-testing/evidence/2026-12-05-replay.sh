#!/usr/bin/env bash
# Replay for 2026-12-05 exploratory pass. Run from repo root after npm ci && npm run build.
set -u
CLI="node dist/cli.js"
ROOT="${ET_SCRATCH:-$(mktemp -d "${TMPDIR:-/tmp}/et-replay.XXXXXX")}"/replay-root
trap 'rm -rf "$ROOT"' EXIT
fail=0
check(){ desc="$1"; expected="$2"; shift 2; out=$("$@" 2>&1); code=$?; if [ "$code" = "$expected" ]; then echo "PASS ($code) $desc"; else echo "FAIL ($code != $expected) $desc: $out"; fail=1; fi; }
mkdir -p "$ROOT/src" "$ROOT/policy"
printf 'const anExtremelyLongVariableNameForThisTest = 1;\nconst x = 2;\nexport { anExtremelyLongVariableNameForThisTest, x };\n' > "$ROOT/src/a.ts"
printf 'const broken = ;\n' > "$ROOT/src/broken.js"
printf 'const ok = 1;\nexport { ok };\n' > "$ROOT/src/good.ts"
mkdir -p "$ROOT/clean"; cp "$ROOT/src/a.ts" "$ROOT/clean/"
check "naming finds, exit 2" 2 $CLI "$ROOT/clean" text naming
check "priority min 5 filters all" 0 $CLI "$ROOT/clean" text naming --minimum-priority 5
check "only LongVariable" 2 $CLI "$ROOT/clean" text naming --only LongVariable
check "only unknown rule fails" 1 $CLI "$ROOT/src" text naming --only NoSuchRule
check "bad priority fails" 1 $CLI "$ROOT/src" text naming --minimum-priority 99
check "unknown option fails" 1 $CLI "$ROOT/src" text naming --nope
check "missing path fails" 1 $CLI "$ROOT/nope" text naming
check "bad format fails" 1 $CLI "$ROOT/clean" nope naming
$CLI "$ROOT/src" json naming --reportfile "$ROOT/out.json" >/dev/null 2>&1; [ $? = 1 ] && python3 -c "import json;d=json.load(open('$ROOT/out.json'));assert len(d['errors'])==1 and len(d['findings'])>=3" && echo "PASS reportfile json has findings+error" || { echo "FAIL reportfile json"; fail=1; }
$CLI "$ROOT/src" sarif naming --reportfile "$ROOT/out.sarif" >/dev/null 2>&1; [ $? = 1 ] && python3 -c "import json;d=json.load(open('$ROOT/out.sarif'));assert d['runs'][0]['invocations'][0]['executionSuccessful'] is False" && echo "PASS sarif executionSuccessful false" || { echo "FAIL sarif"; fail=1; }
for f in xml html github gitlab checkstyle ansi; do $CLI "$ROOT/src" $f naming >"$ROOT/out.$f" 2>&1; echo "format $f exit=$?"; done
python3 -c "import xml.etree.ElementTree as ET; ET.parse('$ROOT/out.xml'); ET.parse('$ROOT/out.checkstyle'); print('PASS xml+checkstyle parse')"
cat > "$ROOT/policy/team.xml" <<'XML'
<ruleset name="team"><rule ref="naming"><exclude name="ConstantNamingConventions" /></rule><rule ref="LongVariable"><properties><property name="maximum" value="50" /></properties></rule></ruleset>
XML
check "xml exclude+max50 clean" 0 $CLI "$ROOT/clean" text "$ROOT/policy/team.xml"
cat > "$ROOT/policy/bad.xml" <<'XML'
<ruleset name="bad"><rule name="NoSuchRule" /></ruleset>
XML
check "xml unknown direct rule fails" 1 $CLI "$ROOT/clean" text "$ROOT/policy/bad.xml"
cat > "$ROOT/policy/ref.xml" <<'XML'
<ruleset name="ref"><rule ref="NoSuchRule" /></ruleset>
XML
out=$($CLI "$ROOT/src" text "$ROOT/policy/ref.xml" 2>&1); code=$?; echo "ref-unknown: exit=$code out=$out"
[ $fail = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fail

#!/bin/bash
# Runs the whole test suite at once. Most tests only wait for timers, so together they take as long as the slowest file.
#   tests/sve.sh                      everything
#   tests/sve.sh py | qml             only Python or only QML
#   tests/sve.sh tst_172 test_news    only these files
# Exit 0 only when every file really ran at least one test and none failed. Skipped tests are reported, never counted.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2

if [[ ${1:-} == --one ]]; then
  [[ -d ${OTOK_LOGS:-} ]] || exit 2
  name=$2 log=$OTOK_LOGS/$2.log
  if [[ $name == tst_* ]]; then
    QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 WAYLAND_DISPLAY= DISPLAY= \
      timeout 300 /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input "tests/$name.qml" >"$log" 2>&1
  else
    timeout 300 python3 -B -m unittest discover -s tests -p "$name.py" >"$log" 2>&1
  fi
  code=$?
  if [[ $name == tst_* ]]; then
    # Qt counts initTestCase and cleanupTestCase as passed tests.
    count=$(grep -E '^PASS ' "$log" | grep -vcE '::(init|cleanup)TestCase\(\)')
    skipped=$(grep -cE '^SKIP ' "$log")
    grep -q '^Totals: ' "$log" || count=0
  else
    ran=$(sed -nE 's/^Ran ([0-9]+) tests? in.*/\1/p' "$log" | tail -1)
    skipped=$(sed -nE 's/^OK \(.*skipped=([0-9]+).*/\1/p' "$log" | tail -1)
    count=$((${ran:-0} - ${skipped:-0}))
  fi
  [[ ${skipped:-0} == 0 ]] || echo "PRESKOČENO  $name: $skipped"
  if [[ $code == 0 && $count -gt 0 ]]; then
    echo "$count" >"$OTOK_LOGS/$name.ok"
  else
    echo "PAD  $name (izlaz $code)"
    grep -A4 -E '^(FAIL|XPASS|ERROR|QFATAL|QWARN.*(Error|error))' "$log" | head -40 || true
    grep -qE '^(FAIL|ERROR)' "$log" || tail -15 "$log"
  fi
  exit 0
fi

# test_ask.py skips itself under Orca (the hook it tests does nothing there), so leave Orca's process tree.
# The same check as the test's own; the new process gets none of our environment unless named here.
if [[ -z ${OTOK_OUTSIDE:-} ]] && (cd tests && python3 -B -c '
import os, sys
from otok import load
w = load("watch")
sys.exit(not w.in_orca(w.parents(os.getpid())))' 2>/dev/null); then
  exec systemd-run --user --pipe --wait --quiet --collect --working-directory="$PWD" \
    -E OTOK_OUTSIDE=1 -E PATH="$PATH" ${OTOK_DIR:+-E OTOK_DIR="$OTOK_DIR"} /bin/bash tests/sve.sh "$@"
fi

names=()
for want in "${@:-all}"; do
  case $want in
    all) files=(tests/test_*.py tests/tst_*.qml) ;;
    py) files=(tests/test_*.py) ;;
    qml) files=(tests/tst_*.qml) ;;
    test_*) files=("tests/$want.py") ;;
    *) files=("tests/$want.qml") ;;
  esac
  for file in "${files[@]}"; do
    [[ -f $file ]] || { echo "Nema testa: $want"; exit 2; }
    file=${file##*/}
    names+=("${file%.*}")
  done
done

OTOK_LOGS=$(mktemp -d /tmp/otok-testovi.XXXXXX) || exit 2
export OTOK_LOGS
# The tests get a session of their own, so that stopping this script stops all of them.
trap '[[ -z ${run:-} ]] || pkill -TERM -s "$run"; rm -rf "$OTOK_LOGS"; exit 130' INT TERM HUP
start=$SECONDS
printf '%s\n' "${names[@]}" | sort -u >"$OTOK_LOGS/names"
setsid xargs -P "$(nproc)" -n1 "$BASH" tests/sve.sh --one <"$OTOK_LOGS/names" &
run=$!
wait "$run"

total=$(wc -l <"$OTOK_LOGS/names")
shopt -s nullglob
passed=("$OTOK_LOGS"/*.ok)
tests=0
for file in "${passed[@]}"; do tests=$((tests + $(<"$file"))); done
echo "Datoteka: ${#passed[@]}/$total prolazi, testova u njima: $tests, $((SECONDS - start)) s"
if [[ ${#passed[@]} == "$total" ]]; then
  rm -rf "$OTOK_LOGS"
else
  echo "Cijeli ispis: $OTOK_LOGS"
  exit 1
fi

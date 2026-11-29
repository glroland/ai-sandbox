#!/usr/bin/env bash
# Run the evals directly with the Python packages already installed in the workbench image (see Containerfile).
# No venv, no pip install: it uses the interpreter on the PATH, i.e. the same one the image's `pip install` targeted
# and the notebooks' kernel uses. For a machine without the image, use `make` in cli/ instead.
#
# Usage:
#   ./run.sh                     run every benchmark (same as `make all`)
#   ./run.sh mmlu                run one: ifeval math mmlu truthfulqa reasoning multilingual
#   ./run.sh mmlu math           run several, in a row
#   ./run.sh scorecard           latest score of each benchmark for the model in .env
#   ./run.sh mmlu --limit 10     smoke test; any other eval_cli.py option works (--threshold, --max-gen-toks, --strict ...)
#
# Env vars:
#   CONCURRENT  parallel requests to the model       (default: 8)
#   PYTHON      interpreter to use                   (default: python3 from the PATH)
# Settings (model URL, name, key) come from .env - see dot_env.template.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

PYTHON="${PYTHON:-python3}"
CONCURRENT="${CONCURRENT:-8}"

command -v "$PYTHON" >/dev/null 2>&1 || { echo "error: $PYTHON not found on PATH" >&2; exit 1; }

# Fail early, and clearly, if this isn't the image the packages were installed into.
if ! "$PYTHON" -c "import lm_eval" >/dev/null 2>&1; then
  echo "error: lm_eval is not installed for $("$PYTHON" -c 'import sys; print(sys.executable)')" >&2
  echo "       run this inside the workbench image, or use 'make install' in cli/ to create a venv." >&2
  exit 1
fi

# First argument is the command/benchmark(s); default is "all". Options (--...) pass straight through.
if [[ $# -eq 0 || "$1" == -* ]]; then
  set -- all "$@"
fi

case "$1" in
  scorecard)
    shift
    exec "$PYTHON" cli/eval_cli.py scorecard "$@"
    ;;
  *)
    # Collect benchmark names until the first option, then run them in sequence.
    benchmarks=()
    while [[ $# -gt 0 && "$1" != -* ]]; do benchmarks+=("$1"); shift; done
    rc=0
    for b in "${benchmarks[@]}"; do
      "$PYTHON" cli/eval_cli.py run "$b" --concurrent "$CONCURRENT" "$@" || rc=$?
    done
    exit "$rc"
    ;;
esac

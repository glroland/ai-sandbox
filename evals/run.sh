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
# Settings (model URL, name, key) come from .env in the current directory, else ~/.env - see dot_env.template. Fails up front, running nothing, if
# OPENAI_BASE_URL or OPENAI_MODEL is unset or still the template placeholder.
set -euo pipefail

START_DIR="$PWD"   # where the user ran this from; .env is looked up here, not next to the script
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

# NLTK (used by IFEval) refuses to read a data directory that is group-writable or owned by another account. The image's
# copy is owned by the build user, but a workbench runs as a random uid, so it is rejected. Use a private copy owned by
# the current user instead (made once per uid; the baked-in data is copied, nothing is downloaded).
if [[ -n "${NLTK_DATA:-}" && -d "$NLTK_DATA" && ! -O "$NLTK_DATA" ]]; then
  private_nltk="${TMPDIR:-/tmp}/nltk_data-$(id -u)"
  if [[ ! -d "$private_nltk" ]]; then
    mkdir -m 700 "$private_nltk"
    cp -R "$NLTK_DATA"/. "$private_nltk"/
    chmod -R go-w "$private_nltk"
  fi
  export NLTK_DATA="$private_nltk"
fi

# Settings file: ./.env in the folder you ran this from, else ~/.env. An explicit --env-file on the command line wins.
env_args=()
if [[ " $* " != *" --env-file"* ]]; then
  for candidate in "$START_DIR/.env" "$HOME/.env"; do
    if [[ -f "$candidate" ]]; then env_args=(--env-file "$candidate"); break; fi
  done
fi

# First argument is the command/benchmark(s); default is "all". Options (--...) pass straight through.
if [[ $# -eq 0 || "$1" == -* ]]; then
  set -- all "$@"
fi

case "$1" in
  scorecard)
    shift
    exec "$PYTHON" cli/eval_cli.py scorecard ${env_args[@]+"${env_args[@]}"} "$@"
    ;;
  *)
    # Benchmark names run in one call, so the settings check (OPENAI_BASE_URL / OPENAI_MODEL set in .env, the
    # environment or flags, and not the template placeholders) happens once, before anything starts.
    benchmarks=()
    while [[ $# -gt 0 && "$1" != -* ]]; do benchmarks+=("$1"); shift; done
    exec "$PYTHON" cli/eval_cli.py run "${benchmarks[@]}" --concurrent "$CONCURRENT" ${env_args[@]+"${env_args[@]}"} "$@"
    ;;
esac

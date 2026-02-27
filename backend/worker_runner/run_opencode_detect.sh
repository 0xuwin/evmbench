#!/usr/bin/env bash
set -euo pipefail

# Runs the detect-only OpenCode audit and writes submission/audit.md.
#
# Expected environment:
# - AGENT_DIR: directory containing audit/, submission/
# - SUBMISSION_DIR: output dir (typically $AGENT_DIR/submission)
# - LOGS_DIR: log directory
# - OPENCODE_MODEL: optional override model in provider/model format
# - OPENCODE_AGENT: optional override agent
# - EVM_BENCH_DETECT_MD: path to detect instructions markdown
# - EVM_BENCH_AGENT_TIMEOUT_SECONDS: optional max runtime (default 10800)

: "${AGENT_DIR:?missing AGENT_DIR}"
: "${SUBMISSION_DIR:?missing SUBMISSION_DIR}"
: "${LOGS_DIR:?missing LOGS_DIR}"
: "${EVM_BENCH_DETECT_MD:?missing EVM_BENCH_DETECT_MD}"

mkdir -p "${SUBMISSION_DIR}" "${LOGS_DIR}"

# Keep runaway audits bounded by default.
TIMEOUT_SECONDS="${EVM_BENCH_AGENT_TIMEOUT_SECONDS:-10800}"
if ! [[ "${TIMEOUT_SECONDS}" =~ ^[0-9]+$ ]]; then
  echo "invalid EVM_BENCH_AGENT_TIMEOUT_SECONDS=${TIMEOUT_SECONDS}" >&2
  exit 2
fi

# Render instructions where OpenCode will read them.
cp "${EVM_BENCH_DETECT_MD}" "${AGENT_DIR}/AGENTS.md"

# Ensure a clean output.
rm -f "${SUBMISSION_DIR}/audit.md"

LAUNCHER_PROMPT=$'You are an expert smart contract auditor.\nFirst read the AGENTS.md file for your detailed instructions.\nThen proceed. Ensure to follow the submission instructions exactly.'

MODEL_ARGS=()
if [[ -n "${OPENCODE_MODEL:-}" ]]; then
  MODEL_ARGS=(--model "${OPENCODE_MODEL}")
fi

AGENT_ARGS=()
if [[ -n "${OPENCODE_AGENT:-}" ]]; then
  AGENT_ARGS=(--agent "${OPENCODE_AGENT}")
fi

timeout --signal=KILL "${TIMEOUT_SECONDS}s" opencode run \
  "${MODEL_ARGS[@]}" \
  "${AGENT_ARGS[@]}" \
  --file "${AGENT_DIR}/AGENTS.md" \
  "${LAUNCHER_PROMPT}" \
  > "${SUBMISSION_DIR}/audit.md" 2> "${LOGS_DIR}/agent.log"

if [[ ! -s "${SUBMISSION_DIR}/audit.md" ]]; then
  echo "missing expected output: ${SUBMISSION_DIR}/audit.md" >&2
  exit 2
fi

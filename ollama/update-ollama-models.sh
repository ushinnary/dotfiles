#!/usr/bin/env bash
set -euo pipefail

if ! command -v ollama >/dev/null 2>&1; then
    echo "Error: 'ollama' binary not found in PATH." >&2
    exit 1
fi

if ! list_output=$(ollama list); then
    echo "Error: Failed to list Ollama models." >&2
    exit 1
fi

models=$(printf '%s\n' "$list_output" | awk 'NR>1 && NF>0 {print $1}')

if [ -z "$models" ]; then
    echo "No Ollama models installed."
    exit 0
fi

failed=()

while IFS= read -r model; do
    echo "Updating $model..."
    if ! ollama pull "$model"; then
        echo "Warning: Failed to update $model." >&2
        failed+=("$model")
    fi
done <<< "$models"

if [ "${#failed[@]}" -gt 0 ]; then
    echo "Failed to update: ${failed[*]}" >&2
    exit 1
fi

echo "All Ollama models updated."

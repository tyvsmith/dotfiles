#!/usr/bin/env bash
# Encrypt all decrypted_* files to encrypted_*.age
# Usage: ./scripts/encrypt-secrets.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PUBLIC_KEY_FILE="$REPO_ROOT/home/.age-public-key"
WORK_KEY_FILE="$REPO_ROOT/home/.age-public-key-work"

if [[ ! -f "$PUBLIC_KEY_FILE" ]]; then
    echo "Error: Public key not found at $PUBLIC_KEY_FILE"
    exit 1
fi

# Build recipient args — always include home key, add work key if present
RECIPIENT_ARGS=(-r "$(cat "$PUBLIC_KEY_FILE")")
if [[ -f "$WORK_KEY_FILE" ]]; then
    RECIPIENT_ARGS+=(-r "$(cat "$WORK_KEY_FILE")")
fi

# Hindsight uses only the personal recipient. Never add the work key.
find "$REPO_ROOT/home" -path "$REPO_ROOT/home/private_dot_hindsight" -prune -o \
    -name "decrypted_*" -type f -print | while read -r plaintext_file; do
    dir=$(dirname "$plaintext_file")
    filename=$(basename "$plaintext_file")

    # decrypted_foo -> encrypted_foo.age
    encrypted_name="${filename/decrypted_/encrypted_}.age"
    encrypted_file="$dir/$encrypted_name"

    echo "Encrypting: $plaintext_file"
    echo "        -> $encrypted_file"

    age "${RECIPIENT_ARGS[@]}" -a "$plaintext_file" > "$encrypted_file"
done

echo "Done. Encrypted files are ready to commit."

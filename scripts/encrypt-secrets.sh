#!/usr/bin/env bash
# Encrypt all decrypted_* files to encrypted_*.age
# Usage: ./scripts/encrypt-secrets.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PUBLIC_KEY_FILE="$REPO_ROOT/home/.age-public-key"
WORK_KEY_FILE="$REPO_ROOT/home/.age-public-key-work"

personal=$(cat "$PUBLIC_KEY_FILE")
work=$(cat "$WORK_KEY_FILE")
if [[ "$personal" != age1pq1* || "$work" != age1pq1* || "$personal" == "$work" ]]; then
    echo "Expected distinct personal and work hybrid age recipients." >&2
    exit 1
fi

# Find and encrypt all decrypted_* files
find "$REPO_ROOT/home" -name "decrypted_*" -type f | while read -r plaintext_file; do
    dir=$(dirname "$plaintext_file")
    filename=$(basename "$plaintext_file")

    # decrypted_foo -> encrypted_foo.age
    encrypted_name="${filename/decrypted_/encrypted_}.age"
    encrypted_file="$dir/$encrypted_name"

    echo "Encrypting: $plaintext_file"
    echo "        -> $encrypted_file"

    tmp=$(mktemp "$encrypted_file.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    age -r "$personal" -r "$work" -a "$plaintext_file" > "$tmp"
    mv "$tmp" "$encrypted_file"
    trap - EXIT
done

echo "Done. Encrypted files are ready to commit."

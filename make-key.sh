#!/bin/bash
# make-key.sh: makes the key that signs this repository, and gives it to GitHub's environment `apt`. Run it yourself, in a
# terminal of your own: gpg asks for a passphrase itself, and gh asks for the same one at the end. The secret key
# stays in your gpg keyring and in the environment's secrets, and this prints neither. key.asc is the public half.
set -euo pipefail
cd "$(dirname "$0")"
REPO=punnerud/rattle-apt NAME="Rattle MPE apt repository"
export GPG_TTY=$(tty || true)
[ ! -e key.asc ] || { echo "key.asc is there already: users trust that key, so no new one is made" >&2; exit 1; }
gh auth status > /dev/null
fingerprint() { gpg --batch --with-colons --list-secret-keys "=$NAME" 2> /dev/null | awk -F: '$1 == "fpr" && !n++ { print $10 }' || true; }
key=$(fingerprint)
if [ -z "$key" ]; then
  echo "gpg now asks you to choose a passphrase:"
  gpg --quick-generate-key "$NAME" ed25519 sign 2y
  key=$(fingerprint)
fi
[ -n "$key" ] || { echo "no key was made" >&2; exit 1; }
secret=$(gpg --armor --export-secret-keys "$key")
[ -n "$secret" ] || { echo "the key couldn't be read" >&2; exit 1; }
gh secret set APT_SIGNING_KEY --env apt --repo "$REPO" <<< "$secret"
unset secret
echo "Now the same passphrase once more, for GitHub:"
gh secret set APT_SIGNING_PASSPHRASE --env apt --repo "$REPO"
gpg --armor --export "$key" > key.asc
echo "Done. The key is $key, and key.asc its public half."
echo "Keep a copy of the key somewhere else too: gpg --armor --export-secret-keys $key"

#!/bin/bash
# make-key.sh: makes the key that signs this repository, and gives it to GitHub's environment `apt`. Run it yourself, in a
# terminal of your own. It asks for a passphrase twice, with no time limit, and shows nothing of it. The secret key stays in
# your gpg keyring and in the environment's secrets; this prints neither. key.asc is the public half. It can be run again
# if it was stopped on the way: a key that was made is used, and the passphrase is then the one you chose.
set -euo pipefail
cd "$(dirname "$0")"
REPO=punnerud/rattle-apt NAME="Rattle MPE apt repository"
[ ! -e key.asc ] || { echo "key.asc is there already: users trust that key, so no new one is made" >&2; exit 1; }
gh auth status > /dev/null 2>&1 || { echo "gh isn't logged in: gh auth login" >&2; exit 1; }
fingerprint() { gpg --batch --with-colons --list-secret-keys "=$NAME" 2> /dev/null | awk -F: '$1 == "fpr" && !n++ { print $10 }' || true; }
# gpg reads the passphrase from file descriptor 3, so it is in no command line and no file
with_passphrase() { gpg --batch --yes --pinentry-mode loopback --passphrase-fd 3 "$@" 3<<< "$passphrase"; }
key=$(fingerprint)
if [ -z "$key" ]; then
  echo "Choose a passphrase for the new key. Nothing shows while you type."
  read -rsp "Passphrase: " passphrase; echo
  read -rsp "The same once more: " again; echo
  [ -n "$passphrase" ] || { echo "it was empty: nothing was made. Run this again" >&2; exit 1; }
  [ "$passphrase" = "$again" ] || { echo "the two differ: nothing was made. Run this again" >&2; exit 1; }
  unset again
  with_passphrase --quick-generate-key "$NAME" ed25519 sign 2y
  key=$(fingerprint)
else
  echo "The key was made in an earlier run."
  read -rsp "Its passphrase: " passphrase; echo
fi
[ -n "$key" ] || { echo "no key was made" >&2; exit 1; }
secret=$(with_passphrase --armor --export-secret-keys "$key") || true
[ -n "$secret" ] || { echo "the key couldn't be read: was it another passphrase? Run this again" >&2; exit 1; }
gh secret set APT_SIGNING_KEY --env apt --repo "$REPO" <<< "$secret"
printf %s "$passphrase" | gh secret set APT_SIGNING_PASSPHRASE --env apt --repo "$REPO"
unset secret passphrase
gpg --armor --export "$key" > key.asc
echo "Done. The key is $key, and key.asc its public half."
echo "Keep a copy of the key somewhere else too: gpg --armor --export-secret-keys $key"

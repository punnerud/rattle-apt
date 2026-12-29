#!/bin/bash
# try-repo.sh OUT PACKAGE: installs PACKAGE from the repository in OUT with this machine's apt, and removes it again.
# If the repository has rattle-mpe-proofs, `apt install rattle-mpe` has to bring it, --no-install-recommends has to leave
# it out, and removing rattle-mpe has to remove it. A changed index has to be refused.
set -euo pipefail
out=$(cd "$1" && pwd) package=$2
sudo install -D -m 644 "$out/key.asc" /etc/apt/keyrings/rattle-mpe-try.asc
list=/etc/apt/sources.list.d/rattle-mpe-try.list
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/rattle-mpe-try.asc] file://$out stable main" | sudo tee "$list" > /dev/null
only=(-o Dir::Etc::sourcelist="$list" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 -o APT::Update::Error-Mode=any)
chmod -R a+rX "$out"
sudo apt-get update "${only[@]}"
apt-cache policy "$package"
installed() { dpkg-query -W -f '${db:Status-Status}' "$1" 2> /dev/null | grep -qx installed; }
proofs=
[ "$package" != rattle-mpe ] || ! grep -qx 'Package: rattle-mpe-proofs' "$out/dists/stable/main/binary-amd64/Packages" || proofs=yes
if [ "$proofs" ]; then
  sudo apt-get install -y --no-install-recommends "$package"
  if installed rattle-mpe-proofs; then echo "--no-install-recommends installed rattle-mpe-proofs" >&2; exit 1; fi
  sudo apt-get remove -y "$package"
fi
sudo apt-get install -y "$package"
dpkg --status "$package" | grep '^Status: install ok installed'
[ -z "$proofs" ] || installed rattle-mpe-proofs || { echo "apt install $package left out rattle-mpe-proofs" >&2; exit 1; }
sudo apt-get remove -y "$package"
if installed "$package" || installed rattle-mpe-proofs; then echo "not all was removed" >&2; exit 1; fi
bad=$(mktemp -d); chmod 755 "$bad"; cp -R "$out/." "$bad"; sed -i 's/^Label: .*/Label: Something else/' "$bad/dists/stable/InRelease"
sudo sed -i "s#file://$out#file://$bad#" "$list"
if sudo apt-get update "${only[@]}"; then echo "a changed index was accepted" >&2; exit 1; fi
sudo rm "$list" /etc/apt/keyrings/rattle-mpe-try.asc
echo "installed, removed, and a changed index refused"

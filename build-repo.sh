#!/bin/bash
# build-repo.sh OUT KEY DEB...: an apt repository in OUT with these packages, signed with the key KEY of gpg's keyring.
# The other packages depend on those of their own version, so those have to be among them: rattle-mpe-proofs and
# rattle-mpe-fast on rattle-mpe, and rattle-mpe-fast-proofs on rattle-mpe-fast and rattle-mpe-proofs.
# GPG_PASSPHRASE is the key's passphrase, if it has one.
set -euo pipefail
[ $# -ge 3 ] || { echo "usage: build-repo.sh OUT KEY DEB..." >&2; exit 2; }
out=$1 key=$2; shift 2
have=$(for deb in "$@"; do echo "$(dpkg-deb --field "$deb" Package) $(dpkg-deb --field "$deb" Version)"; done)
for deb in "$@"; do
  case $(dpkg-deb --field "$deb" Package) in
    rattle-mpe-proofs | rattle-mpe-fast) needs=rattle-mpe ;;
    rattle-mpe-fast-proofs) needs="rattle-mpe-fast rattle-mpe-proofs" ;;
    *) continue ;;
  esac
  want=$(dpkg-deb --field "$deb" Version)
  for need in $needs; do
    grep -qxF "$need $want" <<< "$have" || { echo "$deb: no $need $want goes with it" >&2; exit 1; }
  done
done
rm -rf "$out"; mkdir -p "$out/dists/stable/main/binary-amd64"
for deb in "$@"; do
  name=$(dpkg-deb --field "$deb" Package); architecture=$(dpkg-deb --field "$deb" Architecture)
  case $name in rattle-mpe | rattle-mpe-proofs | rattle-mpe-fast | rattle-mpe-fast-proofs) ;; *) echo "$deb: a package named $name doesn't belong here" >&2; exit 1 ;; esac
  case $architecture in amd64 | all) ;; *) echo "$deb: $architecture" >&2; exit 1 ;; esac
  mkdir -p "$out/pool/main/r/$name"; cp "$deb" "$out/pool/main/r/$name/${name}_$(dpkg-deb --field "$deb" Version)_$architecture.deb"
done
cd "$out"
apt-ftparchive packages pool > dists/stable/main/binary-amd64/Packages
gzip -9nk dists/stable/main/binary-amd64/Packages
apt-ftparchive -o APT::FTPArchive::Release::Origin="Rattle MPE" -o APT::FTPArchive::Release::Label="Rattle MPE" \
  -o APT::FTPArchive::Release::Suite=stable -o APT::FTPArchive::Release::Codename=stable \
  -o APT::FTPArchive::Release::Architectures=amd64 -o APT::FTPArchive::Release::Components=main release dists/stable > Release
mv Release dists/stable/Release
sign() { gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 --local-user "$key" "$@" <<< "${GPG_PASSPHRASE:-}"; }
sign --clearsign --output dists/stable/InRelease dists/stable/Release
sign --armor --detach-sign --output dists/stable/Release.gpg dists/stable/Release
gpg --armor --export "$key" > key.asc
touch .nojekyll
du -sm . | awk '$1 > 950 { print "the site has " $1 " MB, and GitHub Pages takes 1 GB"; exit 1 }'

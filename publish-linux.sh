#!/bin/bash
# publish-linux.sh RUN [--go] [--no-apt]: publishes what the run RUN of rattle-mpe's workflow linux-deb made, for both ways to install:
# the release with its files, install.sh on the web page, and the apt repository. Without --go it only checks, and says what
# it would do. With --no-apt the apt repository is left for later: the release and install.sh need no key.
# $NOTES is a file with the release's text; without it the text is two lines. The order matters: install.sh names the release's archive, so the release comes first.
set -euo pipefail
run=${1:?usage: publish-linux.sh RUN [--go] [--no-apt]} go= apt=yes; shift
for word; do case $word in --go) go=--go ;; --no-apt) apt= ;; *) echo "stopped: $word?" >&2; exit 1 ;; esac; done
[ -z "${NOTES:-}" ] || NOTES=$(cd "$(dirname "$NOTES")" && pwd)/$(basename "$NOTES")
MPE=punnerud/rattle-mpe SITE=punnerud/punnerud.github.io APT=punnerud/rattle-apt
here=$(cd "$(dirname "$0")" && pwd)
stop() { echo "stopped: $*" >&2; exit 1; }
sum() { shasum -a 256 "$1" | cut -d ' ' -f 1; }
[ -z "${NOTES:-}" ] || [ -s "$NOTES" ] || stop "no file $NOTES"

read -r name result commit < <(gh run view "$run" -R $MPE --json name,conclusion,headSha --jq '"\(.name) \(if .conclusion == "" then "unfinished" else .conclusion end) \(.headSha)"')
[ "$name" = linux-deb ] || stop "run $run is of $name"
[ "$result" = success ] || stop "run $run isn't green: $result"
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
gh run download "$run" -R $MPE -n rattle-mpe-linux -D "$out/files"
cd "$out/files"
field() { sed -n "s/^$1 //p" BUILDINFO | head -1; }
tag=$(field release) version=$(field version)
[ -n "$tag" ] && [ -n "$version" ] || stop "BUILDINFO names no release"
[ "$(field from_nothing)" = yes ] || stop "run $run took results from earlier runs. A release is built with from_nothing"
for f in *.sha256; do shasum -a 256 -c "$f"; done
archive=rattle-mpe-$version-x86_64-linux.tar.gz
proofs_archive=rattle-mpe-proofs-$version-x86_64-linux.tar.gz
for f in "$archive" "$proofs_archive" "rattle-mpe_${version}_amd64.deb" "rattle-mpe-proofs_${version}_amd64.deb"; do
  [ -s "$f" ] && [ -s "$f.sha256" ] || stop "run $run made no $f with its sha256"
done
# The compiler built at -O3 and its proof results: a run has all of their files or none.
line="tag=$tag sha256=$(sum "$archive") proofs_sha256=$(sum "$proofs_archive")"
fast_archive=rattle-mpe-fast-$version-x86_64-linux.tar.gz
fast_proofs_archive=rattle-mpe-fast-proofs-$version-x86_64-linux.tar.gz
if compgen -G 'rattle-mpe-fast*' > /dev/null; then
  for f in "$fast_archive" "$fast_proofs_archive" "rattle-mpe-fast_${version}_amd64.deb" "rattle-mpe-fast-proofs_${version}_amd64.deb"; do
    [ -s "$f" ] && [ -s "$f.sha256" ] || stop "run $run made no $f with its sha256"
  done
  line="$line fast_sha256=$(sum "$fast_archive") fast_proofs_sha256=$(sum "$fast_proofs_archive")"
fi
grep -qF "$line ;;" install.sh || stop "install.sh doesn't name these archives"
[ "$(gh api "repos/$MPE/compare/main...$commit" --jq .ahead_by)" = 0 ] || stop "commit $commit isn't in main"
debs=$(for f in *.deb; do sum "$f"; done | tr '\n' ' ')
if [ -n "$apt" ]; then
  [ -s "$here/key.asc" ] || stop "there is no key yet: ./make-key.sh"
  [ "$(gh secret list --env apt -R $APT --json name --jq length)" -ge 2 ] || stop "GitHub lacks the key: ./make-key.sh"
  gh api "repos/$APT/contents/key.asc" --jq .content | base64 --decode | cmp -s - "$here/key.asc" || stop "key.asc isn't pushed to $APT"
fi
echo "$tag, version $version, from $commit:"; ls -l | awk 'NR > 1 { print "  " $5, $9 }'
[ "$go" = --go ] || { echo "All is ready. With --go this publishes the release, install.sh${apt:+ and the apt repository}."; exit 0; }

{ echo "Rattle MPE for x86-64 Linux with AVX2, a research preview. [How to install and use it](https://github.com/$MPE/blob/main/rattle/tools/release/LINUX.md)."
  echo; echo "Built from nothing in [this run](https://github.com/$MPE/actions/runs/$run)."; } > "$out/notes.md"
[ -z "${NOTES:-}" ] || cp "$NOTES" "$out/notes.md"
gh release create "$tag" -R $MPE --target "$commit" --title "Rattle MPE $version for Linux" --notes-file "$out/notes.md" --prerelease --latest=false ./*
gh repo clone $SITE "$out/site" -- --quiet --depth 1
cp install.sh "$out/site/rattle-mpe/install.sh"
git -C "$out/site" add rattle-mpe/install.sh
git -C "$out/site" commit --quiet -m "rattle-mpe: install.sh for Linux, version $version"
git -C "$out/site" push --quiet
[ -n "$apt" ] || { echo "The release and install.sh are out. The apt repository is left for later."; exit 0; }
gh workflow run publish.yml -R $APT -f release="$tag" -f sha256="$debs"
echo "The release and install.sh are out. The apt repository waits for your approval: https://github.com/$APT/actions"

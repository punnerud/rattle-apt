# apt packages of Rattle MPE

The package repository for [Rattle MPE](https://github.com/punnerud/rattle-mpe) on Ubuntu and Debian, for x86-64 with AVX2.
[Tried](.github/workflows/try-published.yml) every Monday on Ubuntu 22.04 and 24.04 and Debian 12.

```sh
sudo install -d /etc/apt/keyrings
curl -fsSL https://punnerud.github.io/rattle-apt/key.asc | sudo tee /etc/apt/keyrings/rattle-mpe.asc > /dev/null
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/rattle-mpe.asc] https://punnerud.github.io/rattle-apt stable main" | sudo tee /etc/apt/sources.list.d/rattle-mpe.list
sudo apt update && sudo apt install rattle-mpe
```

That brings two packages: `rattle-mpe` (about 0.3 GB on disk) and `rattle-mpe-proofs` (about 3 GB), the finished proofs of the
standard library. With `--no-install-recommends` you get only the first. Everything works without the second, but the first proof
on your machine then also proves the library, which takes most of an hour.

The key signs this repository only. Rattle MPE is experimental and isn't meant for production.

## How a package gets here

The packages are built in public by the workflow `linux-deb` of rattle-mpe. [`publish`](.github/workflows/publish.yml) fetches
them from a release, compares their sha256 with the sums that it's given, signs the index and installs the package once from the
result. The signing key is a secret of the environment `apt`, and its owner approves each run.
[`test`](.github/workflows/test.yml) tries the same scripts with an empty package and a key of its own.

[`make-key.sh`](make-key.sh) made the key, and [`publish-linux.sh`](publish-linux.sh) starts all of this from a green run.

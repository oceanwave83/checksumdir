# checksumdir

A small command-line tool that generates and verifies SHA-256 (or other)
checksum manifests for directories. Useful for detecting changed, missing,
or unexpected files in a tree.

## Installation

Requires Ruby 2.7+.

```sh
git clone <repo>
cd checksumdir
chmod +x bin/checksumdir
# optionally symlink onto PATH
ln -s "$PWD/bin/checksumdir" /usr/local/bin/checksumdir
```

No external gems are required.

## Usage

Generate a manifest for the current directory:

```sh
checksumdir gen . > MANIFEST
```

Generate with ignores and write to a file:

```sh
checksumdir gen ./src --ignore "*.log" --ignore "tmp/*" -o MANIFEST
```

Verify files against a manifest:

```sh
checksumdir verify MANIFEST .
```

Strict mode also reports files present on disk but absent from the manifest:

```sh
checksumdir verify MANIFEST . --strict
```

## Manifest format

One line per file:

```
<hash>  <relative/path>
```

Compatible with the output of `sha256sum`.

## Exit codes

- `0` success (all files match, or manifest generated)
- `1` verification failure (mismatch, missing, or extra file)
- `2` usage error

## Development

Run the test suite:

```sh
ruby -Ilib -Itest test/test_hasher.rb test/test_manifest.rb test/test_cli.rb
```

## License

MIT

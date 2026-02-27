## mc-respack (GitHub Pages)

This folder is intended to be your GitHub Pages content for:

- `https://levos-ig1075.github.io/mc-respack/`

`AcademyPack-<hash>.zip` files are published from this folder on branch `gh-pages`.

## Regenerate a new pack release

From this folder:

```bash
cd /mnt/c/Users/Acelis/Documents/somalands/packhost
./release_pack.sh
```

What the script does:

1. Downloads base pack from `http://135.148.120.176/AcademyPack.zip`
2. Injects all `assets/ftbessentials/lang/*.json` files from:
   - `../mods/ftb-essentials-fabric-2101.1.9.jar`
3. Removes previous `AcademyPack-*.zip` files in this folder
4. Creates `AcademyPack-<hash>.zip` where `<hash>` is derived from the ZIP SHA1
5. Computes SHA1 and generates UUID
6. Writes `server.properties.snippet.txt` with values to paste
Note: releases now merge `Invisible Armor Model*.zip` and make worn armor layers (including Academy custom sets) invisible.

If your FTB Essentials jar path changes:

```bash
FTBE_JAR=/path/to/ftb-essentials-fabric-xxxx.jar ./release_pack.sh
```

To change hash length in the filename (default `12` chars):

```bash
HASH_LEN=16 ./release_pack.sh
```

## Publish to GitHub Pages

From this folder (repo already configured on `gh-pages`):

```bash
git add AcademyPack-*.zip server.properties.snippet.txt .nojekyll README.md release_pack.sh
git commit -m "Release AcademyPack-<hash>"
git push origin gh-pages
```

## Update server.properties

After running `./release_pack.sh`, open `server.properties.snippet.txt` and copy the values into your server's `server.properties`.

The key lines are:

- `require-resource-pack=true`
- `resource-pack=https://levos-ig1075.github.io/mc-respack/AcademyPack-<hash>.zip`
- `resource-pack-id=<generated-uuid>`
- `resource-pack-sha1=<generated-sha1>`

Restart the server after updating those values.

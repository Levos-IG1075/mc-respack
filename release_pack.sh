#!/usr/bin/env bash
set -euo pipefail

# Rebuilds a versioned Academy resource pack, injects FTB Essentials and Daycare+
# lang files, and prints server.properties lines for GitHub Pages hosting.
#
# Hardcoded GitHub Pages URL (requested):
#   https://levos-ig1075.github.io/mc-respack

BASE_PACK_URL="${BASE_PACK_URL:-http://135.148.120.176/AcademyPack.zip}"
PAGES_BASE_URL="https://levos-ig1075.github.io/mc-respack"
FTBE_JAR="${FTBE_JAR:-../mods/ftb-essentials-fabric-2101.1.9.jar}"
DAYCARE_JAR="${DAYCARE_JAR:-../mods/daycareplus-1.3.3+1.21.1.jar}"
HASH_LEN="${HASH_LEN:-12}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMP_ZIP_PATH="${SCRIPT_DIR}/AcademyPack-staging.zip"
SNIPPET_PATH="${SCRIPT_DIR}/server.properties.snippet.txt"

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

gen_uuid() {
  if command -v uuidgen >/dev/null 2>&1; then
    uuidgen | tr '[:upper:]' '[:lower:]'
  elif [[ -r /proc/sys/kernel/random/uuid ]]; then
    tr '[:upper:]' '[:lower:]' < /proc/sys/kernel/random/uuid
  else
    echo "Unable to generate UUID (need uuidgen or /proc/sys/kernel/random/uuid)" >&2
    exit 1
  fi
}

require_cmd curl
require_cmd unzip
require_cmd zip
require_cmd sha1sum
require_cmd sort

if ! [[ "${HASH_LEN}" =~ ^[0-9]+$ ]] || [[ "${HASH_LEN}" -lt 6 ]] || [[ "${HASH_LEN}" -gt 40 ]]; then
  echo "HASH_LEN must be an integer between 6 and 40 (current: ${HASH_LEN})" >&2
  exit 1
fi

if [[ ! -f "${FTBE_JAR}" ]]; then
  echo "FTB Essentials jar not found: ${FTBE_JAR}" >&2
  echo "Set FTBE_JAR=/path/to/ftb-essentials.jar and rerun." >&2
  exit 1
fi

if [[ ! -f "${DAYCARE_JAR}" ]]; then
  echo "Daycare+ jar not found: ${DAYCARE_JAR}" >&2
  echo "Set DAYCARE_JAR=/path/to/daycareplus.jar and rerun." >&2
  exit 1
fi

INVISIBLE_ARMOR_CANDIDATES=()
shopt -s nullglob
INVISIBLE_ARMOR_CANDIDATES=("${SCRIPT_DIR}"/Invisible\ Armor\ Model*.zip)
shopt -u nullglob

if [[ "${#INVISIBLE_ARMOR_CANDIDATES[@]}" -eq 0 ]]; then
  echo "Invisible Armor zip not found in ${SCRIPT_DIR} (expected: Invisible Armor Model*.zip)" >&2
  exit 1
fi

if [[ "${#INVISIBLE_ARMOR_CANDIDATES[@]}" -eq 1 ]]; then
  INVISIBLE_ARMOR_ZIP="${INVISIBLE_ARMOR_CANDIDATES[0]}"
else
  INVISIBLE_ARMOR_ZIP="$(printf '%s\n' "${INVISIBLE_ARMOR_CANDIDATES[@]}" | sort -V | tail -n 1)"
  echo "Found multiple Invisible Armor zips; using latest by version sort:"
  echo "  ${INVISIBLE_ARMOR_ZIP}"
fi

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

echo "==> Downloading base pack: ${BASE_PACK_URL}"
curl -fsSL -o "${TMP_DIR}/AcademyPack.zip" "${BASE_PACK_URL}"

echo "==> Extracting base pack"
mkdir -p "${TMP_DIR}/stage"
unzip -q "${TMP_DIR}/AcademyPack.zip" -d "${TMP_DIR}/stage"

echo "==> Injecting FTB Essentials language files from: ${FTBE_JAR}"
unzip -oq "${FTBE_JAR}" "assets/ftbessentials/lang/*" -d "${TMP_DIR}/stage"

echo "==> Injecting Daycare+ language files from: ${DAYCARE_JAR}"
unzip -oq "${DAYCARE_JAR}" "assets/daycareplus/lang/*" -d "${TMP_DIR}/stage"

echo "==> Injecting custom Daycare+ French translation"
mkdir -p "${TMP_DIR}/stage/assets/daycareplus/lang"
cp -f "${SCRIPT_DIR}/lang/daycareplus/fr_fr.json" "${TMP_DIR}/stage/assets/daycareplus/lang/fr_fr.json"

echo "==> Merging invisible armor overlay from: ${INVISIBLE_ARMOR_ZIP}"
unzip -oq "${INVISIBLE_ARMOR_ZIP}" -d "${TMP_DIR}/stage"

echo "==> Forcing all armor model layers to transparent textures"
ARMOR_DIR="${TMP_DIR}/stage/assets/minecraft/textures/models/armor"
if [[ ! -d "${ARMOR_DIR}" ]]; then
  echo "Armor texture directory not found in staging area: ${ARMOR_DIR}" >&2
  exit 1
fi

LAYER1_TEMPLATE_SRC="${ARMOR_DIR}/diamond_layer_1.png"
LAYER2_TEMPLATE_SRC="${ARMOR_DIR}/diamond_layer_2.png"
if [[ ! -f "${LAYER1_TEMPLATE_SRC}" || ! -f "${LAYER2_TEMPLATE_SRC}" ]]; then
  echo "Missing transparent armor template files in overlay (diamond_layer_1/2)." >&2
  exit 1
fi

LAYER1_TEMPLATE="${TMP_DIR}/transparent_layer_1.png"
LAYER2_TEMPLATE="${TMP_DIR}/transparent_layer_2.png"
cp -f "${LAYER1_TEMPLATE_SRC}" "${LAYER1_TEMPLATE}"
cp -f "${LAYER2_TEMPLATE_SRC}" "${LAYER2_TEMPLATE}"

mapfile -t LAYER1_FILES < <(find "${ARMOR_DIR}" -maxdepth 1 -type f -name '*_layer_1.png' | sort)
mapfile -t LAYER2_FILES < <(find "${ARMOR_DIR}" -maxdepth 1 -type f -name '*_layer_2.png' | sort)

if [[ "${#LAYER1_FILES[@]}" -eq 0 || "${#LAYER2_FILES[@]}" -eq 0 ]]; then
  echo "No armor layer textures found to overwrite in: ${ARMOR_DIR}" >&2
  exit 1
fi

for armor_layer in "${LAYER1_FILES[@]}"; do
  cp -f "${LAYER1_TEMPLATE}" "${armor_layer}"
done

for armor_layer in "${LAYER2_FILES[@]}"; do
  cp -f "${LAYER2_TEMPLATE}" "${armor_layer}"
done

echo "==> Removing previous AcademyPack-*.zip files"
find "${SCRIPT_DIR}" -maxdepth 1 -type f -name "AcademyPack-*.zip" -delete
rm -f "${TEMP_ZIP_PATH}"

echo "==> Creating staging archive"
(
  cd "${TMP_DIR}/stage"
  zip -qr "${TEMP_ZIP_PATH}" .
)

PACK_SHA1="$(sha1sum "${TEMP_ZIP_PATH}" | awk '{print $1}')"
PACK_HASH_SUFFIX="${PACK_SHA1:0:${HASH_LEN}}"
PACK_NAME="AcademyPack-${PACK_HASH_SUFFIX}.zip"
OUT_PATH="${SCRIPT_DIR}/${PACK_NAME}"
mv -f "${TEMP_ZIP_PATH}" "${OUT_PATH}"

PACK_UUID="$(gen_uuid)"

cat > "${SNIPPET_PATH}" <<EOF
# Paste these values into server.properties
require-resource-pack=true
resource-pack=${PAGES_BASE_URL}/${PACK_NAME}
resource-pack-id=${PACK_UUID}
resource-pack-sha1=${PACK_SHA1}
EOF

echo
echo "Release created:"
echo "  ${OUT_PATH}"
echo
echo "SHA1: ${PACK_SHA1}"
echo "UUID: ${PACK_UUID}"
echo
echo "server.properties snippet saved to:"
echo "  ${SNIPPET_PATH}"
echo
cat "${SNIPPET_PATH}"
echo
echo "Next commands (from packhost/):"
echo "  git add ${PACK_NAME} server.properties.snippet.txt .nojekyll README.md release_pack.sh"
echo "  git commit -m \"Release ${PACK_HASH_SUFFIX}\""
echo "  git push origin gh-pages"
echo
echo "Then update your server's server.properties with the snippet above and restart the server."

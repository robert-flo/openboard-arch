#!/usr/bin/env bash

# Contrato de empaquetado de openboard-arch:
# 1. Valida metadatos de PKGBUILD y consistencia contra .SRCINFO (offline, en CI).
# 2. Verifica que PKGBUILD no fija rutas ni variables de estación de trabajo.
# 3. Comprueba compatibilidad real con scripts/update_package.sh en copia temporal.
# 4. Ejecuta package() en un árbol fixture para validar el layout a nivel sistema.
# 5. Cuando existe un artefacto .pkg.tar.zst (PKG_FILE o ./openboard-*.pkg.tar.zst),
#    verifica su contenido real: binario, .desktop, ícono 256x256 y licencias.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
PACKAGE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly PACKAGE_DIR

readonly PKGBUILD="$PACKAGE_DIR/PKGBUILD"
readonly SRCINFO="$PACKAGE_DIR/.SRCINFO"

die() {
  printf 'FAIL: %s\n' "$1"
  exit 1
}

read_pkgver() {
  awk -F= '/^pkgver=/{print $2; exit}' "$1"
}

assert_srcinfo_entry() {
  local key="$1"
  local expected="$2"
  grep -qxF $'\t'"${key} = ${expected}" "$SRCINFO" \
    || die ".SRCINFO no declara '${key} = ${expected}'"
}

assert_installed_layout() {
  local root="$1"
  local ctx="$2"
  local desktop_file="$root/usr/share/applications/io.github.igorsyrbu.OpenBoard.desktop"

  [[ -x "$root/usr/bin/openboard" ]] \
    || die "${ctx}: falta /usr/bin/openboard ejecutable"
  [[ -f "$desktop_file" ]] \
    || die "${ctx}: falta /usr/share/applications/io.github.igorsyrbu.OpenBoard.desktop"
  grep -qxF "Exec=/usr/bin/openboard" "$desktop_file" \
    || die "${ctx}: .desktop sin Exec=/usr/bin/openboard"
  grep -qxF "Icon=io.github.igorsyrbu.OpenBoard" "$desktop_file" \
    || die "${ctx}: .desktop sin Icon=io.github.igorsyrbu.OpenBoard"
  grep -qxF "StartupWMClass=io.github.igorsyrbu.OpenBoard" "$desktop_file" \
    || die "${ctx}: .desktop sin StartupWMClass=io.github.igorsyrbu.OpenBoard"
  grep -qxF "Name=OpenBoard" "$desktop_file" \
    || die "${ctx}: .desktop sin Name=OpenBoard"
  if grep -qF '/home/' "$desktop_file"; then
    die "${ctx}: .desktop contiene ruta de /home/"
  fi
  [[ -s "$root/usr/share/icons/hicolor/256x256/apps/io.github.igorsyrbu.OpenBoard.png" ]] \
    || die "${ctx}: falta ícono 256x256"
  [[ -f "$root/usr/share/licenses/openboard/LICENSE" ]] \
    || die "${ctx}: falta licencia MIT en /usr/share/licenses/openboard/LICENSE"
  [[ -f "$root/usr/share/licenses/openboard/Inter-LICENSE.txt" ]] \
    || die "${ctx}: falta licencia Inter OFL en /usr/share/licenses/openboard/Inter-LICENSE.txt"
}

test_metadata_and_srcinfo_contract() {
  local pinned declared pkgver

  [[ -f "$PKGBUILD" ]] || die "falta PKGBUILD"
  [[ -f "$SRCINFO" ]] || die "falta .SRCINFO"

  grep -qxF "pkgname=openboard" "$PKGBUILD" \
    || die "PKGBUILD debe declarar pkgname=openboard"
  grep -qxF "arch=('x86_64')" "$PKGBUILD" \
    || die "PKGBUILD debe declarar arch=('x86_64')"
  grep -qxF "url='https://github.com/robert-flo/kaku-fo_openboard'" "$PKGBUILD" \
    || die "PKGBUILD no apunta a robert-flo/kaku-fo_openboard"
  grep -qxF 'source=("${pkgname}-${pkgver}.tar.gz::${url}/archive/refs/tags/v${pkgver}.tar.gz")' "$PKGBUILD" \
    || die "PKGBUILD no ancla la fuente al tarball del tag estable v\${pkgver}"
  grep -qF "cargo build --release --locked" "$PKGBUILD" \
    || die "build() debe compilar con cargo build --release --locked"
  grep -qF '_srcdir_name="kaku-fo_openboard-${pkgver}"' "$PKGBUILD" \
    || die "PKGBUILD debe definir _srcdir_name con el dir real del tarball (kaku-fo_openboard-\${pkgver}, no \${pkgname}; hallazgo del run 48832774760)"
  grep -qF '${srcdir}/${_srcdir_name}/linux' "$PKGBUILD" \
    || die "build() debe entrar a linux/ via _srcdir_name"

  pkgver="$(read_pkgver "$PKGBUILD")"
  [[ $pkgver =~ ^[0-9]+([.][0-9]+)*$ ]] \
    || die "pkgver inválido en PKGBUILD: ${pkgver:-<vacío>}"

  if grep -qF 'SKIP' "$PKGBUILD"; then
    die "PKGBUILD no puede usar sha256sums=('SKIP')"
  fi

  pinned="$(awk -F "'" '
    /^sha256sums=\(/ { in_sums = 1; next }
    in_sums && /^\)/ { exit }
    in_sums && /^[[:space:]]*'\''[0-9a-f]{64}'\''[[:space:]]*$/ { print $2; exit }
  ' "$PKGBUILD")"
  [[ $pinned =~ ^[0-9a-f]{64}$ ]] \
    || die "PKGBUILD debe fijar sha256sums en formato multilínea de 64 hex"

  declared="$(awk '/^\tsha256sums = /{print $3; exit}' "$SRCINFO")"
  [[ $declared == "$pinned" ]] \
    || die "sha256sums en .SRCINFO ($declared) difiere del PKGBUILD ($pinned)"

  assert_srcinfo_entry "pkgver" "$pkgver"
  assert_srcinfo_entry "arch" "x86_64"
  assert_srcinfo_entry "depends" "gtk4"
  assert_srcinfo_entry "makedepends" "rust"
  assert_srcinfo_entry "makedepends" "cargo"
  assert_srcinfo_entry "makedepends" "gtk4"
  assert_srcinfo_entry "makedepends" "pkgconf"
  assert_srcinfo_entry "license" "MIT"
  assert_srcinfo_entry "license" "OFL-1.1"
  assert_srcinfo_entry "options" "!debug"
  assert_srcinfo_entry "options" "!lto"
}

test_no_workstation_hardcoding() {
  if grep -En '/home/|OPENBOARD_DB|/var/lib/openboard|/srv/' "$PKGBUILD" "$SRCINFO"; then
    die "PKGBUILD/.SRCINFO no deben fijar rutas de estación de trabajo ni de base de datos"
  fi
}

test_update_package_compatibility() {
  local tmp_dir updated_ver updated_sha new_sha
  local update_script="$PACKAGE_DIR/scripts/update_package.sh"
  [[ -f "$update_script" ]] || die "falta scripts/update_package.sh"

  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/openboard-arch-update.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  cp "$PKGBUILD" "$tmp_dir/PKGBUILD"
  new_sha="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

  PKGBUILD_PATH="$tmp_dir/PKGBUILD" \
  UPSTREAM_VERSION="9.9.9" \
  ARCHIVE_SHA256="$new_sha" \
    bash "$update_script" >/dev/null

  updated_ver="$(read_pkgver "$tmp_dir/PKGBUILD")"
  updated_sha="$(grep -oE '[0-9a-f]{64}' "$tmp_dir/PKGBUILD" | head -n 1)"
  [[ $updated_ver == "9.9.9" ]] || die "update_package.sh no actualizó pkgver (obtenido: $updated_ver)"
  [[ $updated_sha == "$new_sha" ]] || die "update_package.sh no actualizó sha256sums"
}

test_package_function_staging() {
  local tmp_dir pkgver src_root pkg_root
  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/openboard-arch-stage.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  pkgver="$(read_pkgver "$PKGBUILD")"
  src_root="$tmp_dir/src/kaku-fo_openboard-${pkgver}"
  pkg_root="$tmp_dir/pkg"
  mkdir -p "$src_root/linux/target/release" "$src_root/linux/fonts" \
    "$src_root/site/shared/icons" "$pkg_root"

  printf 'MIT License\n' > "$src_root/LICENSE"
  printf 'SIL OPEN FONT LICENSE Version 1.1\n' > "$src_root/linux/fonts/Inter-LICENSE.txt"
  printf '#!/bin/sh\nexit 0\n' > "$src_root/linux/target/release/openboard"
  chmod 755 "$src_root/linux/target/release/openboard"
  printf 'png256' > "$src_root/site/shared/icons/columns-dark.png"

  (
    # shellcheck disable=SC1090
    source "$PKGBUILD"
    export srcdir="$tmp_dir/src"
    export pkgdir="$pkg_root"
    package
  )

  assert_installed_layout "$pkg_root" "package()"
}

verify_built_pkg_artifact() {
  local pkg_file="$1"
  local tmp_dir icon256

  [[ -f "$pkg_file" ]] || die "artefacto no encontrado: $pkg_file"
  command -v bsdtar >/dev/null 2>&1 || die "bsdtar es requerido para inspeccionar $pkg_file"

  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/openboard-arch-pkg.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  bsdtar -xf "$pkg_file" -C "$tmp_dir"

  assert_installed_layout "$tmp_dir" "artefacto"
  [[ -s "$tmp_dir/usr/bin/openboard" ]] || die "artefacto: /usr/bin/openboard está vacío"

  icon256="$tmp_dir/usr/share/icons/hicolor/256x256/apps/io.github.igorsyrbu.OpenBoard.png"

  if command -v file >/dev/null 2>&1; then
    grep -q 'PNG image data, 256 x 256' < <(file "$icon256") \
      || die "ícono 256x256 no es un PNG de 256x256: $(file "$icon256")"
  fi

  grep -q 'MIT License' "$tmp_dir/usr/share/licenses/openboard/LICENSE" \
    || die "artefacto sin licencia MIT válida"
  grep -q 'SIL OPEN FONT LICENSE' "$tmp_dir/usr/share/licenses/openboard/Inter-LICENSE.txt" \
    || die "artefacto sin licencia Inter OFL válida"

  printf 'PASS: artefacto verificado (%s)\n' "$(basename "$pkg_file")"
}

resolve_pkg_file() {
  if [[ -n "${PKG_FILE:-}" ]]; then
    printf '%s\n' "$PKG_FILE"
    return 0
  fi
  shopt -s nullglob
  local pkgs=("$PACKAGE_DIR"/openboard-*.pkg.tar.zst)
  shopt -u nullglob
  if (( ${#pkgs[@]} > 1 )); then
    die "se encontraron múltiples paquetes .pkg.tar.zst (${pkgs[*]}): debe producirse exactamente uno"
  elif (( ${#pkgs[@]} == 1 )); then
    printf '%s\n' "${pkgs[0]}"
  fi
}

main() {
  test_metadata_and_srcinfo_contract
  test_no_workstation_hardcoding
  test_update_package_compatibility
  test_package_function_staging

  local pkg_file
  pkg_file="$(resolve_pkg_file)"
  if [[ -n "$pkg_file" ]]; then
    verify_built_pkg_artifact "$pkg_file"
  fi

  printf 'PASS: contrato de empaquetado openboard\n'
}

main "$@"

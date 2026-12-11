# Maintainer: Roberto Flores <25asab015@ujmd.edu.sv>

pkgname=openboard
pkgver=0.2.0
pkgrel=2
pkgdesc='Tablero de carriles OpenBoard (GTK 4 y núcleo Rust, GUI y CLI)'
arch=('x86_64')
url='https://github.com/robert-flo/kaku-fo_openboard'
license=('MIT' 'OFL-1.1')
# !debug evita un paquete -debug extra; !lto evita inyectar -flto=auto de gcc en libsqlite3-sys (incompatible con ld.lld de Rust).
options=('!debug' '!lto')
depends=('gtk4')
makedepends=('rust' 'cargo' 'gtk4' 'pkgconf')
source=("${pkgname}-${pkgver}.tar.gz::${url}/archive/refs/tags/v${pkgver}.tar.gz")
sha256sums=(
  'ccdcab44c6849602985f7e2adce8caec219983ed1a11539b870818012ec13e34'
)

# El tarball de GitHub extrae como kaku-fo_openboard-<ver> (el nombre del repo fuente), no
# ${pkgname}-${pkgver}: hallazgo del run 48832774760, cd hacia ${pkgname}-${pkgver} no existe.
_srcdir_name="kaku-fo_openboard-${pkgver}"

build() {
  cd "${srcdir}/${_srcdir_name}/linux"
  CARGO_TARGET_DIR=target cargo build --release --locked
}

package() {
  local source_dir="${srcdir}/${_srcdir_name}"

  # install.sh de upstream es solo para usuario (XDG, sin DESTDIR ni PREFIX): el
  # paquete replica sus mismas rutas y entradas, instalando a nivel sistema.
  install -Dm755 "${source_dir}/linux/target/release/openboard" \
    "${pkgdir}/usr/bin/openboard"

  local id='io.github.igorsyrbu.OpenBoard'
  install -Dm644 "${source_dir}/site/shared/icons/columns-dark.png" \
    "${pkgdir}/usr/share/icons/hicolor/256x256/apps/${id}.png"

  install -d "${pkgdir}/usr/share/applications"
  cat > "${pkgdir}/usr/share/applications/${id}.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=OpenBoard
Comment=Plan. Organize. Execute.
Exec=/usr/bin/openboard
Icon=${id}
Categories=Office;ProjectManagement;
StartupWMClass=${id}
DESKTOP

  install -Dm644 "${source_dir}/LICENSE" \
    "${pkgdir}/usr/share/licenses/${pkgname}/LICENSE"
  install -Dm644 "${source_dir}/linux/fonts/Inter-LICENSE.txt" \
    "${pkgdir}/usr/share/licenses/${pkgname}/Inter-LICENSE.txt"
}

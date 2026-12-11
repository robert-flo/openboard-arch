# openboard-arch

Paquete Arch de [OpenBoard](https://github.com/robert-flo/kaku-fo_openboard) vainilla (port
Linux GTK 4 del upstream de igorsyrbu): compila desde el tarball inmutable de cada tag estable
de `kaku-fo_openboard` y lo instala a nivel de sistema. Sirve de referencia de comparación
junto a KakuBoard (`kaku-board`, el shadow fork): conviven sin pisarse (binario `openboard` vs
`kaku-board`, identidad `io.github.igorsyrbu.OpenBoard` vs `io.github.kaku.Board`) y comparten
el mismo store de datos por decisión de diseño: la prueba contra datos reales es el punto.

## Qué instala

- Binario GUI/CLI: `/usr/bin/openboard`
- Entrada de escritorio: `/usr/share/applications/io.github.igorsyrbu.OpenBoard.desktop`
  (`Exec=/usr/bin/openboard`, `Icon=io.github.igorsyrbu.OpenBoard`, `StartupWMClass=io.github.igorsyrbu.OpenBoard`)
- Ícono hicolor: `/usr/share/icons/hicolor/256x256/apps/io.github.igorsyrbu.OpenBoard.png`
- Licencias:
  - `/usr/share/licenses/openboard/LICENSE` (MIT)
  - `/usr/share/licenses/openboard/Inter-LICENSE.txt` (SIL Open Font License 1.1)

El paquete se mantiene genérico y no fija rutas de base de datos ni variables específicas de una
estación de trabajo.

## Desviación del estándar del hijo

`linux/install.sh` de upstream es solo para usuario (rutas XDG, sin `DESTDIR` ni `PREFIX`), así
que `package()` no lo invoca: instala directo con las mismas rutas y entradas que el script
escribe en `~/.local`, elevadas a `/usr`. El resto del contrato (release `--locked`,
`sha256sums` verificado, licencias bajo `/usr/share/licenses/`) se cumple igual.

## Dependencias

- Runtime (`depends`): `gtk4`
- Compilación (`makedepends`): `rust`, `cargo`, `gtk4`, `pkgconf`

## Fuente y actualización automática

Este repo es un hijo en modo dependencia de
[`robert-flo/pj-template-arch`](https://github.com/robert-flo/pj-template-arch) (`paquete.yml`
apunta a `robert-flo/kaku-fo_openboard`, canal `stable`):

1. `PKGBUILD` descarga el tarball del tag estable
   (`https://github.com/robert-flo/kaku-fo_openboard/archive/refs/tags/v${pkgver}.tar.gz`) y
   verifica su `sha256sums`.
2. El cron diario de `.github/workflows/update-upstream.yml` compara el último tag estable contra
   `PKGBUILD`, actualiza `pkgver`/`sha256sums`, regenera `.SRCINFO`, instala `makedepends`,
   compila, prueba la instalación y, si hubo cambio, publica el paquete firmado en el canal
   `stable` de `[omarchy-personal]`.
3. En local: `make update-upstream` corre la comprobación y el bump sin compilar ni commitear.

## Compilar e instalar en local

```bash
makepkg --cleanbuild --force
```

Para instalar desde el paquete construido en local:

```bash
makepkg -si
```

## Validar

```bash
./pa check
bash tests/test-contrato-empaquetado.sh
```

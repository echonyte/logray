import gzip
import io
import math
import os
import sys
import tarfile

def read_version():
    with open("VERSION", "r", encoding="utf-8") as f:
        return f.read().strip()


VERSION = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("LOGRAY_VERSION", read_version())
MAINTAINER = os.environ.get("LOGRAY_MAINTAINER", "echonyte (echotry) <https://github.com/echonyte>")
BUILD_EPOCH = int(os.environ.get("SOURCE_DATE_EPOCH", "1767139200"))
BIN_PATH = os.path.join("build", "logray")
OUT_PATH = os.path.join("build", f"logray_{VERSION}_amd64.deb")

MAN_PAGE = (
    f'.TH LOGRAY 1 "2026-12-30" "logray {VERSION}" "User Commands"\n'
    ".SH NAME\n"
    "logray \\- console log viewer and editor\n"
    ".SH SYNOPSIS\n"
    ".B logray\n"
    "[\\fIfile\\fR]\n"
    ".br\n"
    ".B logray\n"
    "[\\fB\\-h\\fR|\\fB\\-\\-help\\fR|\\fB\\-v\\fR|\\fB\\-V\\fR|\\fB\\-\\-version\\fR]\n"
    ".SH DESCRIPTION\n"
    "logray is a fast x86-64 TUI log viewer with a built-in editor and no runtime dependencies.\n"
    "Files open read-only until edit mode (F4 or Ctrl+E) is entered and saved.\n"
    "Piped stdin is spooled to a temporary file (up to 2 GB) and deleted on close.\n"
    ".SH OPTIONS\n"
    ".TP\n"
    ".BR \\-h \", \" \\-\\-help\n"
    "Print usage and exit.\n"
    ".TP\n"
    ".BR \\-v \", \" \\-V \", \" \\-\\-version\n"
    "Print version and exit.\n"
    ".SH KEYS\n"
    "q / Ctrl+Q quit; / or Ctrl+F search; Tab All/Filter; F4 or Ctrl+E edit; "
    "Ctrl+C copy; x export; i inspector; f tail.\n"
    ".SH AUTHOR\n"
    "echonyte (echotry)\n"
).encode("utf-8")


def make_tar_gz(entries, dirs=()):
    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf, mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode="w", format=tarfile.GNU_FORMAT) as tf:
            for d in dirs:
                ti = tarfile.TarInfo(name=d)
                ti.type = tarfile.DIRTYPE
                ti.mode = 0o755
                ti.uid = 0
                ti.gid = 0
                ti.uname = "root"
                ti.gname = "root"
                ti.mtime = BUILD_EPOCH
                tf.addfile(ti)
            for name, data, mode in entries:
                ti = tarfile.TarInfo(name=name)
                ti.size = len(data)
                ti.mode = mode
                ti.uid = 0
                ti.gid = 0
                ti.uname = "root"
                ti.gname = "root"
                ti.mtime = BUILD_EPOCH
                tf.addfile(ti, io.BytesIO(data))
    return buf.getvalue()


def ar_member(name, data):
    header = (
        f"{name:<16}"
        f"{BUILD_EPOCH:<12}"
        f"{0:<6}"
        f"{0:<6}"
        f"{'100644':<8}"
        f"{len(data):<10}"
        "`\n"
    ).encode("ascii")
    assert len(header) == 60
    pad = b"\n" if (len(data) & 1) else b""
    return header + data + pad


def main():
    with open(BIN_PATH, "rb") as f:
        logray_bin = f.read()
    with open("LICENSE.txt", "rb") as f:
        lic_data = f.read()
    man_gz = gzip.compress(MAN_PAGE, mtime=0)

    installed_kb = max(1, math.ceil((len(logray_bin) + len(lic_data) + len(man_gz)) / 1024))
    control = (
        "Package: logray\n"
        f"Version: {VERSION}\n"
        "Section: utils\n"
        "Priority: optional\n"
        "Architecture: amd64\n"
        f"Installed-Size: {installed_kb}\n"
        f"Maintainer: {MAINTAINER}\n"
        "Description: Fast x86-64 TUI log viewer with built-in editor (zero runtime deps)\n"
    ).encode("utf-8")

    debian_binary = b"2.0\n"
    control_tgz = make_tar_gz(
        [("./control", control, 0o644)],
        dirs=("./",),
    )
    data_tgz = make_tar_gz(
        [
            ("./usr/bin/logray", logray_bin, 0o755),
            ("./usr/share/doc/logray/copyright", lic_data, 0o644),
            ("./usr/share/man/man1/logray.1.gz", man_gz, 0o644),
        ],
        dirs=(
            "./",
            "./usr/",
            "./usr/bin/",
            "./usr/share/",
            "./usr/share/doc/",
            "./usr/share/doc/logray/",
            "./usr/share/man/",
            "./usr/share/man/man1/",
        ),
    )

    ar_data = (
        b"!<arch>\n"
        + ar_member("debian-binary", debian_binary)
        + ar_member("control.tar.gz", control_tgz)
        + ar_member("data.tar.gz", data_tgz)
    )

    with open(OUT_PATH, "wb") as f:
        f.write(ar_data)

    print(f"OK: {OUT_PATH} ({len(ar_data)} bytes, bin={len(logray_bin)} bytes)")


if __name__ == "__main__":
    main()

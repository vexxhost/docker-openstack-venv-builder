# SPDX-FileCopyrightText: © 2025 VEXXHOST, Inc.
# SPDX-License-Identifier: GPL-3.0-or-later

ARG FROM

FROM ${FROM} AS upper-constraints
COPY --from=requirements upper-constraints.txt /upper-constraints.txt
RUN <<EOF sh -xe
sed -i '/glance-store/d' /upper-constraints.txt
sed -i '/horizon/d' /upper-constraints.txt
sed -i 's/^keystonemiddleware===.*/keystonemiddleware===10.8.0/' /upper-constraints.txt
sed -i 's/^PasteDeploy===.*/PasteDeploy===3.0.1/' /upper-constraints.txt
echo 'setuptools<82' >> /upper-constraints.txt
sed -i 's/^XStatic-Angular-Bootstrap===.*/XStatic-Angular-Bootstrap===2.5.0.1/' /upper-constraints.txt
sed -i 's/^XStatic-Angular-FileUpload===.*/XStatic-Angular-FileUpload===12.2.13.2/' /upper-constraints.txt
sed -i 's/^XStatic-Angular-Gettext===.*/XStatic-Angular-Gettext===2.4.1.1/' /upper-constraints.txt
sed -i 's/^XStatic-Angular-lrdragndrop===.*/XStatic-Angular-lrdragndrop===1.0.2.7/' /upper-constraints.txt
sed -i 's/^XStatic-Angular-Schema-Form===.*/XStatic-Angular-Schema-Form===0.8.13.1/' /upper-constraints.txt
sed -i 's/^XStatic-Angular-UUID===.*/XStatic-Angular-UUID===0.0.4.1/' /upper-constraints.txt
sed -i 's/^XStatic-Angular-Vis===.*/XStatic-Angular-Vis===4.16.0.1/' /upper-constraints.txt
sed -i 's/^XStatic-Angular===.*/XStatic-Angular===1.8.2.3/' /upper-constraints.txt
sed -i 's/^XStatic-Bootstrap-Datepicker===.*/XStatic-Bootstrap-Datepicker===1.4.0.1/' /upper-constraints.txt
sed -i 's/^XStatic-Bootstrap-SCSS===.*/XStatic-Bootstrap-SCSS===3.4.1.1/' /upper-constraints.txt
sed -i 's/^XStatic-bootswatch===.*/XStatic-bootswatch===3.3.7.1/' /upper-constraints.txt
sed -i 's/^XStatic-D3===.*/XStatic-D3===3.5.17.1/' /upper-constraints.txt
sed -i 's/^XStatic-FileSaver===.*/XStatic-FileSaver===1.3.2.1/' /upper-constraints.txt
sed -i 's/^XStatic-Hogan===.*/XStatic-Hogan===2.0.0.5/' /upper-constraints.txt
sed -i 's/^XStatic-Jasmine===.*/XStatic-Jasmine===2.4.1.3/' /upper-constraints.txt
sed -i 's/^XStatic-JQuery.quicksearch===.*/XStatic-JQuery.quicksearch===2.0.3.3/' /upper-constraints.txt
sed -i 's/^XStatic-JQuery.TableSorter===.*/XStatic-JQuery.TableSorter===2.14.5.3/' /upper-constraints.txt
sed -i 's/^XStatic-JS-Yaml===.*/XStatic-JS-Yaml===3.13.1.2/' /upper-constraints.txt
sed -i 's/^XStatic-JSEncrypt===.*/XStatic-JSEncrypt===2.3.1.2/' /upper-constraints.txt
sed -i 's/^XStatic-Json2yaml===.*/XStatic-Json2yaml===0.1.1.1/' /upper-constraints.txt
sed -i 's/^XStatic-mdi===.*/XStatic-mdi===1.6.50.3/' /upper-constraints.txt
sed -i 's/^XStatic-objectpath===.*/XStatic-objectpath===1.2.1.1/' /upper-constraints.txt
sed -i 's/^XStatic-Rickshaw===.*/XStatic-Rickshaw===1.5.1.3/' /upper-constraints.txt
sed -i 's/^XStatic-roboto-fontface===.*/XStatic-roboto-fontface===0.8.0.1/' /upper-constraints.txt
sed -i 's/^XStatic-smart-table===.*/XStatic-smart-table===1.4.13.3/' /upper-constraints.txt
sed -i 's/^XStatic-term.js===.*/XStatic-term.js===0.0.7.1/' /upper-constraints.txt
sed -i 's/^XStatic-tv4===.*/XStatic-tv4===1.2.7.1/' /upper-constraints.txt
EOF

FROM ${FROM}
RUN --mount=type=bind,source=bindep.txt,target=/bindep.txt \
    --mount=type=bind,from=ghcr.io/vexxhost/build-utils:latest@sha256:269ad7ec5a1d8417be1f6602bea255c8a6eaacd14db9344aed2f9ec6fa88abb0,source=/bin,target=/build \
    /build/install-bindep-packages
COPY --from=ghcr.io/astral-sh/uv:latest@sha256:63f073253f2826c7776cfd6072c08003422c4ada0ed87c7edc734ad2358f2c7f /uv /uvx /bin/
COPY --from=ghcr.io/vexxhost/wheelhouse:zed@sha256:ed07d23ffe516b548930725a70d5e26f4c650df940ff9b4aebe17d3c350559c9 --link /wheels /wheels
ENV UV_INDEX="https://packages.vexxhost.com/pypi/openstack/simple/ file:///wheels/simple/"
COPY --from=upper-constraints --link /upper-constraints.txt /upper-constraints.txt
RUN <<EOF bash -xe
uv venv --system-site-packages /var/lib/openstack
# Drop setuptools==84.2.1 from the wheelhouse so uv falls back to PyPI for setuptools<82.
rm -rf /wheels/simple/setuptools /wheels/packages/setuptools-*.whl
# Prune wheels built for another Python ABI or incompatible Requires-Python so uv
# falls back to PyPI on Debian/Rocky/Alma while keeping strict first-index priority
# for compatible wheels (including patched oslo.messaging and sushy).
python3 - <<'PY'
import pathlib, re, shutil, sys, zipfile
py_tag = f"cp{sys.version_info.major}{sys.version_info.minor}"
py_ver = sys.version_info[:2]
simple = pathlib.Path("/wheels/simple")
for whl in sorted(pathlib.Path("/wheels/packages").glob("*.whl")):
    parts = whl.stem.split("-")
    tag, abi = parts[-3], parts[-2]
    drop = bool(re.fullmatch(r"cp\d+", tag) and abi != "abi3" and tag != py_tag)
    if not drop:
        with zipfile.ZipFile(whl) as zf:
            meta = [n for n in zf.namelist() if n.endswith(".dist-info/METADATA")][0]
            for line in zf.read(meta).decode("utf-8", "replace").splitlines():
                if line.lower().startswith("requires-python:"):
                    req = line.split(":", 1)[1]
                    for m in re.finditer(r">=\s*(\d+)\.(\d+)", req):
                        if py_ver < (int(m.group(1)), int(m.group(2))):
                            drop = True
                    break
    if drop:
        pkg = re.sub(r"[-_.]+", "-", parts[0]).lower()
        print(f"Pruning incompatible wheel {whl.name} ({pkg})")
        whl.unlink()
        shutil.rmtree(simple / pkg, ignore_errors=True)
PY
uv pip install \
    --constraint /upper-constraints.txt \
        cryptography \
        pymysql \
        python-binary-memcached \
        python-memcached \
        setuptools \
        uwsgi
EOF

#!/bin/bash
#
# Build pljs and run its regression tests inside a Debian container, for
# architectures GitHub has no runner for (s390x, under QEMU).  Run from the
# root of a checkout bind-mounted into the container:
#
#   docker run --rm --platform linux/s390x -v "$PWD:/src" -w /src \
#     debian:trixie .github/scripts/emulated-test.sh 17
#
# PostgreSQL comes from Debian's own packages, since building it from source
# under emulation takes far longer than the tests.  The QuickJS submodule is
# left to the Makefile, which applies patches/ when it initializes it.

set -euxo pipefail

PG_VERSION="${1:-17}"

export DEBIAN_FRONTEND=noninteractive
# A cluster created with no locale set would be SQL_ASCII.
export LANG=C.UTF-8 LC_ALL=C.UTF-8

apt-get update -qq
apt-get install -y -qq --no-install-recommends \
  build-essential ca-certificates git \
  "postgresql-${PG_VERSION}" "postgresql-server-dev-${PG_VERSION}"

uname -m
# Not lscpu: under qemu-user it reports the host's byte order.
if [ "$(printf '\1\0' | od -An -tu2 | tr -d ' ')" = 256 ]; then
  echo "byte order: big-endian"
else
  echo "byte order: little-endian"
fi

# The checkout is owned by the runner's user, not root.
git config --global --add safe.directory '*'

export PG_CONFIG="/usr/lib/postgresql/${PG_VERSION}/bin/pg_config"
make -j"$(nproc)"
make install

# pg_virtualenv creates a throwaway cluster, starts it, runs the command
# against it, and removes it again.
pg_virtualenv -v "${PG_VERSION}" make installcheck

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

RAW_VERSION="${1:-}"
if [ -z "${RAW_VERSION}" ]; then
    RAW_VERSION="$(sed -nE 's/^project\(future-island VERSION ([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' "${REPO_ROOT}/CMakeLists.txt" | head -n1)"
fi
VERSION="${RAW_VERSION#v}"
VERSION="${VERSION:-0.1.0}"

DIST_TAG="${2:-}"
OUT_DIR="${3:-dist}"
if [[ "${OUT_DIR}" != /* ]]; then
    OUT_DIR="${REPO_ROOT}/${OUT_DIR}"
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

TOPDIR="${WORK_DIR}/rpmbuild"
mkdir -p "${TOPDIR}"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "${OUT_DIR}"

TARBALL="${TOPDIR}/SOURCES/future-island-${VERSION}.tar.gz"
tar -C "${REPO_ROOT}" \
    --exclude='.git' \
    --exclude='./build' \
    --exclude='./dist' \
    --exclude='./rpmbuild' \
    --exclude='./*.rpm' \
    --exclude='./compile_commands.json' \
    --exclude='./.cache' \
    --transform "s,^\.,future-island-${VERSION}," \
    -czf "${TARBALL}" .

cp "${SCRIPT_DIR}/future-island.spec" "${TOPDIR}/SPECS/future-island.spec"

RPMBUILD_ARGS=(
    -bb
    --define "_topdir ${TOPDIR}"
    --define "pkg_version ${VERSION}"
)
if [ -n "${DIST_TAG}" ]; then
    RPMBUILD_ARGS+=(--define "dist_tag ${DIST_TAG}")
fi

rpmbuild "${RPMBUILD_ARGS[@]}" "${TOPDIR}/SPECS/future-island.spec"

mapfile -t BUILT_RPMS < <(find "${TOPDIR}/RPMS" -type f -name '*.rpm' | sort)
if [ "${#BUILT_RPMS[@]}" -eq 0 ]; then
    echo "Error: no RPM files were generated." >&2
    exit 1
fi

for rpm_path in "${BUILT_RPMS[@]}"; do
    rpm_name="$(basename "${rpm_path}")"
    dest_path="${OUT_DIR}/${rpm_name}"
    cp -f "${rpm_path}" "${dest_path}"
    echo "=== Package Info: ${rpm_name} ==="
    rpm -qip "${dest_path}"
    echo "=== Package Files: ${rpm_name} ==="
    rpm -qlp "${dest_path}"
    echo "=== Package Requires: ${rpm_name} ==="
    rpm -qpR "${dest_path}"
    (cd "${OUT_DIR}" && sha256sum "${rpm_name}" > "${rpm_name}.sha256")
done

echo "RPM build complete -> ${OUT_DIR}"

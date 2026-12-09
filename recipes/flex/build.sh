PKG_CODE="SSTflex"
VERSION="2.6.4"
URL="https://github.com/westes/flex/releases/download/v2.6.4/flex-2.6.4.tar.gz"
SHA256="e87aae032bf07c26f85ac0ed3250998c37621d95f8bd748b31f15b33c45ee995"

build_flex() {
    banner "Building: flex ${VERSION}"
    local dest="${STAGING}/flex"
    rm -rf "$dest" "${WORK}/flex-${VERSION}"

    download "${URL}" "${SOURCES}/flex-${VERSION}.tar.gz"
    verify_sha256 "${SOURCES}/flex-${VERSION}.tar.gz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/flex-${VERSION}.tar.gz"

    # flex does a 2-phase build: stage1flex (host bootstrap) then flex (target).
    # The Makefile appends $(LIBS) to BOTH link rules, but stage1flex uses the
    # host gcc — Solaris-only libs don't exist on Linux.  Configure normally,
    # then patch out $(LIBS) from only the stage1flex link rule.
    local flex_build_dir="${WORK}/flex-build"
    rm -rf "${flex_build_dir}"
    mkdir -p "${flex_build_dir}"
    cd "${flex_build_dir}"

    # Load shared SST cross-compile cache (provides ac_cv_func_malloc_0_nonnull
    # and the rest of the libsolcompat-backed POSIX probes).
    source_sst_cache

    log "  Configuring flex..."
    "${WORK}/flex-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --with-sysroot="${SYSROOT}" \
        --disable-nls \
        CC="${CC}" \
        CXX="${CXX}" \
        AR="${AR}" \
        AS="${AS}" \
        LD="${LD}" \
        RANLIB="${RANLIB}" \
        STRIP="${STRIP}" \
        NM="${NM}" \
        CPPFLAGS="${COMMON_CPPFLAGS}" \
        CFLAGS="${COMMON_CFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LIBS="${COMMON_LIBS}" \
        > "${LOGS}/flex-configure.log" 2>&1 \
    || { log "  Configure FAILED. Last 50 lines:"; tail -50 "${LOGS}/flex-configure.log"; return 1; }

    # Patch the stage1flex link rule to drop $(LIBS) — stage1flex runs on the
    # host and only needs -lm; the cross-compiled flex link keeps $(LIBS).
    sed -i '/stage1flex_LINK/s|\$(LIBS)|-lm|' src/Makefile 2>/dev/null || true

    log "  Building flex..."
    logged_make "${LOGS}/flex-make.log" -j"${NPROC}"

    log "  Installing flex to staging..."
    logged_make "${LOGS}/flex-install.log" install DESTDIR="${dest}"

    # Create lex compatibility symlink
    if [ -f "${dest}${PREFIX}/bin/flex" ]; then
        ln -sf flex "${dest}${PREFIX}/bin/lex"
    fi

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/flex"
}

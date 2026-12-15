# Blender's own Linux build environment (Rocky 8, glibc 2.28), from its setup
# script at the tag being built. The wheel then installs on any distro with
# glibc >= 2.28.
FROM rockylinux/rockylinux:8

ARG BLENDER_TAG
# From the tag's buildbot config, e.g. 12.9.1.
ARG CUDA_VERSION
# Other CUDA toolkits the tag's buildbot installs (5.3+), e.g. 12.9.1.
ARG CUDA_EXTRA_VERSIONS

# dbus-devel: 5.3 reads desktop settings over D-Bus and needs its headers;
# the setup script does not install them.
# The setup script pins its own CUDA; buildbot compiles with the one
# its config names, so install that one instead.
RUN curl -fsSL -o /tmp/setup.sh \
        "https://raw.githubusercontent.com/blender/blender/${BLENDER_TAG}/build_files/build_environment/linux/linux_rocky8_setup.sh" \
    && CUDA_DASH="$(echo "${CUDA_VERSION}" | cut -d. -f1,2 | tr . -)" \
    && sed -i -E "s/(cuda-\*-|cuda-toolkit-)[0-9]+-[0-9]+/\1${CUDA_DASH}/g" /tmp/setup.sh \
    && bash /tmp/setup.sh \
    && for v in ${CUDA_EXTRA_VERSIONS}; do \
           dnf -y install "cuda-toolkit-$(echo "$v" | cut -d. -f1,2 | tr . -)" || exit 1; \
       done \
    && dnf -y install dbus-devel \
    && dnf clean all && rm -rf /var/cache/dnf /tmp/setup.sh

# Rocky 8's ninja (1.8) rejects 5.3's multi-output rules with depfiles,
# which need 1.10; buildbot builds with Ninja too, so install a current one.
ARG NINJA_VERSION=1.13.2
RUN curl -fsSL -o /tmp/ninja.zip \
        "https://github.com/ninja-build/ninja/releases/download/v${NINJA_VERSION}/ninja-linux-aarch64.zip" \
    && python3 -m zipfile -e /tmp/ninja.zip /usr/local/bin \
    && chmod +x /usr/local/bin/ninja && rm /tmp/ninja.zip \
    && ninja --version

COPY scripts/build-wheel.sh /usr/local/bin/build-wheel.sh
COPY cmake/linux_aarch64.cmake /opt/bpy/linux_aarch64.cmake
COPY patches/ /opt/bpy/patches/

WORKDIR /work
ENTRYPOINT ["scl", "enable", "gcc-toolset-14", "--", "/usr/local/bin/build-wheel.sh"]

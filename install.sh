#!/bin/bash -e

#********************************************************************************
# Copyright (c) 2020-2024, Intel Corporation. All rights reserved.              #
#                                                                               #
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception.                      #
#                                                                               #
#********************************************************************************

#################################################################################
# This bash script downloads and builds Protobuf, Clang/LLVM, GDB (optional),   #
# builds and installs ICSC, runs ICSCS examples.                                #
# To build GDB with Python3 compatible with SystemC pretty printers use:        #
# ./install.sh gdb                                                              #
#################################################################################

BUILD_TYPE="Release"
BUILD_DIR="build_icsc_rel"
DEBUG_POSTFIX_ARG=""

if [ "$#" -gt 1 ]; then
    echo "Usage: $0 [--debug|-d]"
    exit 1
fi

if [ "$#" -eq 1 ]; then
    case "$1" in
        --debug|-d)
            BUILD_TYPE="Debug"
            BUILD_DIR="build_icsc_dbg"
            DEBUG_POSTFIX_ARG="-DCMAKE_DEBUG_POSTFIX=d"
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--debug|-d]"
            exit 1
            ;;
    esac
fi

test -z $ICSC_HOME && { echo "ICSC_HOME is not configured"; exit 1; }
echo "Using ICSC_HOME = $ICSC_HOME"

export CMAKE_PREFIX_PATH=$ICSC_HOME:$CMAKE_PREFIX_PATH
export GCC_INSTALL_PREFIX="$(realpath "$(dirname $(which g++))"/..)"
echo "GCC folder = $GCC_INSTALL_PREFIX"
export CWD_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
echo "Source folder = $CWD_DIR"
echo "Build mode = $BUILD_TYPE"

WGET="wget --timeout=60 --tries=10 --connect-timeout=30 --no-check-certificate --no-clobber"

echo "Downloading and building Protobuf/LLVM at $ICSC_HOME/build_deps..."
cd $ICSC_HOME
mkdir -p build_deps

# ################################################################################
# Download, unpack, build, install Protobuf
cd $ICSC_HOME/build_deps
${WGET} https://github.com/protocolbuffers/protobuf/archive/v3.19.4.tar.gz
tar -xkf v3.19.4.tar.gz
(
    mkdir -p protobuf_build
    cmake -S protobuf-3.19.4/cmake/ -B protobuf_build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$ICSC_HOME \
                    -DBUILD_SHARED_LIBS=ON -Dprotobuf_BUILD_TESTS=OFF -DCMAKE_CXX_STANDARD=20 -DCMAKE_POLICY_VERSION_MINIMUM=3.5
    make -C protobuf_build -j12
    make -C protobuf_build install
)

# ################################################################################
# Download, unpack, build, install Clang and LLVM
cd $ICSC_HOME/build_deps
${WGET} https://github.com/llvm/llvm-project/releases/download/llvmorg-18.1.8/cmake-18.1.8.src.tar.xz
${WGET} https://github.com/llvm/llvm-project/releases/download/llvmorg-18.1.8/clang-18.1.8.src.tar.xz
${WGET} https://github.com/llvm/llvm-project/releases/download/llvmorg-18.1.8/llvm-18.1.8.src.tar.xz
${WGET} https://raw.githubusercontent.com/macports/macports-ports/3e8ffa3fc0a854820d1917bffacc29624ff66a85/lang/llvm-18/files/0140-llvm-no-cmp-spec.patch
${WGET} https://raw.githubusercontent.com/macports/macports-ports/3e8ffa3fc0a854820d1917bffacc29624ff66a85/lang/llvm-18/files/0141-infinity_nan.patch
${WGET} https://github.com/llvm/llvm-project/commit/477a65a051ce151895193f8dede1262fdc251132.patch?full_index=1 -O 477a65a051ce151895193f8dede1262fdc251132.patch || true
${WGET} https://raw.githubusercontent.com/Homebrew/homebrew-core/427d557f522fcb9f745e5e4cf412ea5113f6a9b9/Patches/llvm/18.x-arm64e.x1-support.patch
if ! test -d llvm-18.1.8.src; then
    tar -xf cmake-18.1.8.src.tar.xz
    tar -xf clang-18.1.8.src.tar.xz
    tar -xf llvm-18.1.8.src.tar.xz
    ln -sfn `realpath cmake-18.1.8.src` cmake
    ln -sfn `realpath clang-18.1.8.src` clang
    ln -sfn `realpath llvm-18.1.8.src` llvm
    patch -i 0140-llvm-no-cmp-spec.patch
    patch -f -i 0141-infinity_nan.patch || true
    patch -i 477a65a051ce151895193f8dede1262fdc251132.patch
    patch -i 18.x-arm64e.x1-support.patch
fi
(
    mkdir -p llvm-build
    cmake -S llvm -B llvm-build -DLLVM_ENABLE_ASSERTIONS=ON -DLLVM_TARGETS_TO_BUILD="AArch64;X86" \
              -DLLVM_ENABLE_PROJECTS=clang -DCMAKE_BUILD_TYPE=Release -G "Unix Makefiles" \
              -DCMAKE_INSTALL_PREFIX=$ICSC_HOME -DGCC_INSTALL_PREFIX=$GCC_INSTALL_PREFIX \
              -DCMAKE_CXX_STANDARD=20 -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_TESTS=OFF \
              -DLLVM_BUILD_LLVM_DYLIB=ON -DLLVM_LINK_LLVM_DYLIB=ON -DCLANG_LINK_CLANG_DYLIB=ON
    make -C llvm-build -j12
    make -C llvm-build install
)

# ################################################################################
# Download, unpack, build, install GDB with Python3
if [[ $1 == gdb ]]
then
    cd $ICSC_HOME/build_deps
    ${WGET} https://sourceware.org/pub/gdb/releases/gdb-13.2.tar.gz
    tar -xf gdb-13.2.tar.gz
    (
        cd gdb-13.2
        ./configure --prefix="$ICSC_HOME" --with-python=/usr/bin/python3
        make -j12
        make install
    )
fi

# ################################################################################
# Build and install ISCC
cd $CWD_DIR
(
    if test -f "systemc/PostInstall.cmake"
    then
    cp systemc/PostInstall.cmake PostInstall.cmake
    fi

    mkdir -p "$BUILD_DIR"
    cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=$BUILD_TYPE -DCMAKE_INSTALL_PREFIX=$ICSC_HOME -DCMAKE_CXX_STANDARD=20 -DENABLE_PTHREADS=$PTHREADS $DEBUG_POSTFIX_ARG
    make -C "$BUILD_DIR" -j12
    make -C "$BUILD_DIR" install
)

echo "*** ISCC Build and Installation Complete! ***"


# ################################################################################
# Build and run examples
echo "*** Building Examples ***"
cd $ICSC_HOME
(
    ln -sf $ICSC_HOME/icsc/components/common $ICSC_HOME/designs/single_source/common
    source setenv.sh
    mkdir -p build && cd build
    cmake ../ -DCMAKE_BUILD_TYPE=$BUILD_TYPE  # prepare Makefiles
    cd designs/examples                # run examples only
    ctest -j12                         # compile and run Verilog generation
                                       # use "-jN" key to run in "N" processes
)

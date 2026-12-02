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

echo "Downloading and building Protobuf at $ICSC_HOME/build_deps..."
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
# Clang and LLVM: use an existing LLVM 20+ install (Homebrew llvm@23 by default)
# Override with LLVM_PREFIX=/path/to/llvm (the prefix containing lib/cmake/llvm)
if [ -z "$LLVM_PREFIX" ]; then
    LLVM_PREFIX="$(brew --prefix llvm@23 2>/dev/null)" || true
fi
if ! test -f "$LLVM_PREFIX/lib/cmake/llvm/LLVMConfig.cmake"; then
    echo "LLVM not found at '$LLVM_PREFIX'. Run 'brew install llvm@23' or set LLVM_PREFIX"
    exit 1
fi
echo "LLVM folder = $LLVM_PREFIX"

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
    cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=$BUILD_TYPE -DCMAKE_INSTALL_PREFIX=$ICSC_HOME -DCMAKE_CXX_STANDARD=20 -DENABLE_PTHREADS=$PTHREADS $DEBUG_POSTFIX_ARG \
          -DLLVM_DIR="$LLVM_PREFIX/lib/cmake/llvm" -DClang_DIR="$LLVM_PREFIX/lib/cmake/clang"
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

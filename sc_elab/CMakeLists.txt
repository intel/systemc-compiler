#******************************************************************************
# Copyright (c) 2020, Intel Corporation. All rights reserved.
#
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception.
#
# *****************************************************************************

# Use installed Protobuf if found, otherwise build it as part of the project,
# it is installed to $ICSC_HOME, set FETCHCONTENT_TRY_FIND_PACKAGE_MODE=NEVER 
# to always build it
include(FetchContent)
FetchContent_Declare(Protobuf
        URL https://github.com/protocolbuffers/protobuf/archive/v36.2.tar.gz
        URL_HASH SHA256=7e7eaf580ec77f1a392ff1ab1013c13d3b04a6716f002f697f67f3c1113f0530
        FIND_PACKAGE_ARGS
        )
set(protobuf_BUILD_TESTS OFF CACHE BOOL "" FORCE)
# Prefer Protobuf CMake config, use FindProtobuf if there is none (Debian/Ubuntu)
set(CMAKE_FIND_PACKAGE_PREFER_CONFIG TRUE)
FetchContent_MakeAvailable(Protobuf)
# Installed Protobuf provides @protobuf_generate
if (NOT COMMAND protobuf_generate)
    include(${protobuf_SOURCE_DIR}/cmake/protobuf-generate.cmake)
endif()

# Generate C++ API for protobuf DB
add_library(sc_elab_proto sc_elab.proto)
protobuf_generate(TARGET sc_elab_proto)
# Protobuf is not exported, designs using SCTool do not need it to build
target_link_libraries(sc_elab_proto PUBLIC $<BUILD_INTERFACE:protobuf::libprotobuf>)

target_include_directories(sc_elab_proto PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}>
        $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>
        )

target_compile_definitions(sc_elab_proto PUBLIC GOOGLE_PROTOBUF_NO_RTTI)

install(TARGETS sc_elab_proto EXPORT SVCTargets DESTINATION lib)

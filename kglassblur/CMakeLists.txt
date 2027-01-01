cmake_minimum_required(VERSION 3.16)
project(kglassblur LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(KF6WindowSystem REQUIRED)

set(BLUR_OUT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../contents/ui/blur")

add_library(kglassblur MODULE
    kglassblur.h
    kglassblur.cpp
)

target_link_libraries(kglassblur PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    KF6::WindowSystem
)

set_target_properties(kglassblur PROPERTIES
    PREFIX "lib"
    OUTPUT_NAME "kglassblur"
    LIBRARY_OUTPUT_DIRECTORY "${BLUR_OUT_DIR}"
)

add_custom_command(TARGET kglassblur POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
        "${CMAKE_CURRENT_SOURCE_DIR}/qmldir"
        "${BLUR_OUT_DIR}/qmldir"
)

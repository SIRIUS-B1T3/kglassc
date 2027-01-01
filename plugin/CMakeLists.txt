cmake_minimum_required(VERSION 3.20)
project(kglasscblurplugin LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(KF6WindowSystem REQUIRED)

set(PLUGIN_OUT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../contents/ui/kglasscblur")

add_library(kglasscblurplugin MODULE
    kglasscblurplugin.h
    kglasscblurplugin.cpp
)

target_link_libraries(kglasscblurplugin PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    KF6::WindowSystem
)

set_target_properties(kglasscblurplugin PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${PLUGIN_OUT_DIR}"
    PREFIX "lib"
)

add_custom_command(TARGET kglasscblurplugin POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
        "${CMAKE_CURRENT_SOURCE_DIR}/qmldir"
        "${PLUGIN_OUT_DIR}/qmldir"
)

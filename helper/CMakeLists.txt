cmake_minimum_required(VERSION 3.16)
project(lyrioncontrol-mpris VERSION 1.2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

include(GNUInstallDirs)
find_package(Qt6 REQUIRED COMPONENTS Core Network DBus)

add_executable(lyrioncontrol-mpris
    main.cpp
    LmsClient.cpp
    LmsClient.h
    LmsTypes.h
    MprisService.cpp
    MprisService.h
)

target_link_libraries(lyrioncontrol-mpris PRIVATE Qt6::Core Qt6::Network Qt6::DBus)

install(TARGETS lyrioncontrol-mpris RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})

include(CTest)
if(BUILD_TESTING)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    find_program(DBUS_RUN_SESSION_EXECUTABLE dbus-run-session REQUIRED)

    add_executable(tst-mpris-integration tests/MprisIntegration.cpp)
    target_link_libraries(tst-mpris-integration PRIVATE Qt6::Core Qt6::Network Qt6::DBus Qt6::Test)

    add_test(NAME mpris-integration
             COMMAND ${DBUS_RUN_SESSION_EXECUTABLE} -- $<TARGET_FILE:tst-mpris-integration>)
    set_tests_properties(mpris-integration PROPERTIES
        ENVIRONMENT "LYRIONCONTROL_MPRIS_HELPER=$<TARGET_FILE:lyrioncontrol-mpris>"
        TIMEOUT 30
    )
endif()

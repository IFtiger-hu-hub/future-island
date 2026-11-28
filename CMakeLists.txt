cmake_minimum_required(VERSION 3.22)

project(future-island VERSION 0.1.0 LANGUAGES CXX)

include(GNUInstallDirs)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS
    Core
    Gui
    Qml
    Quick
    QuickControls2
    DBus
    Network
)

find_package(LayerShellQt REQUIRED)
find_package(KF6WindowSystem QUIET)

qt_standard_project_setup(REQUIRES 6.8)

# --- IslandKit: AOT-compiled design system QML module ---
set(ISLANDKIT_QML_FILES
    qml/components/Theme.qml
    qml/components/SpringValue.qml
    qml/components/IslandCard.qml
    qml/components/RingGauge.qml
    qml/components/GlassButton.qml
    qml/components/TopUtilityBar.qml
    qml/components/BottomDockBar.qml
    qml/components/ToastBanner.qml
    qml/components/PopoverPanel.qml
)
foreach(qml_file IN LISTS ISLANDKIT_QML_FILES)
    get_filename_component(qml_name "${qml_file}" NAME)
    set_source_files_properties("${qml_file}" PROPERTIES QT_RESOURCE_ALIAS "${qml_name}")
endforeach()
set_source_files_properties(qml/components/Theme.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
    QT_RESOURCE_ALIAS Theme.qml
)

qt_add_qml_module(islandkit
    STATIC
    URI IslandKit
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        ${ISLANDKIT_QML_FILES}
)

target_link_libraries(islandkit PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
)

# --- Main future-island host executable ---
qt_add_executable(future-island
    src/main.cpp
    src/shell/BlurHelper.h
    src/shell/BlurHelper.cpp
    src/shell/ShellController.h
    src/shell/ShellController.cpp
    src/widgets/WidgetRegistry.h
    src/widgets/WidgetRegistry.cpp
    src/services/StoreService.h
    src/services/StoreService.cpp
    src/services/SystemService.h
    src/services/SystemService.cpp
    src/services/MediaService.h
    src/services/MediaService.cpp
    src/services/AppService.h
    src/services/AppService.cpp
    src/services/ThemeIconProvider.h
    src/services/ThemeIconProvider.cpp
    src/ipc/IpcServer.h
    src/ipc/IpcServer.cpp
)

set_source_files_properties(qml/Main.qml PROPERTIES
    QT_RESOURCE_ALIAS Main.qml
)

qt_add_qml_module(future-island
    URI FutureIsland
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/Main.qml
)

target_include_directories(future-island PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
)

target_compile_definitions(future-island PRIVATE
    FUTURE_ISLAND_DEFAULT_WIDGETS_DIR="${CMAKE_CURRENT_SOURCE_DIR}/widgets"
    FUTURE_ISLAND_INSTALL_WIDGETS_DIR="${CMAKE_INSTALL_FULL_DATADIR}/future-island/widgets"
)

target_link_libraries(future-island PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::DBus
    Qt6::Network
    LayerShellQt::Interface
    islandkit
    islandkitplugin
)

if(KF6WindowSystem_FOUND)
    target_compile_definitions(future-island PRIVATE HAVE_KF6_WINDOWSYSTEM=1)
    target_link_libraries(future-island PRIVATE KF6::WindowSystem)
endif()

# Copy built-in widgets next to binary for standalone deployment as well
add_custom_command(TARGET future-island POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory
        "${CMAKE_CURRENT_SOURCE_DIR}/widgets"
        "$<TARGET_FILE_DIR:future-island>/widgets"
    COMMENT "Syncing built-in widgets directory next to binary"
)

# --- Tiny standalone CLI tool: islandctl ---
qt_add_executable(islandctl
    src/ctl/main.cpp
)

target_link_libraries(islandctl PRIVATE
    Qt6::Core
    Qt6::Network
)

install(TARGETS future-island islandctl
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
install(DIRECTORY widgets/
    DESTINATION ${CMAKE_INSTALL_DATADIR}/future-island/widgets
)
install(FILES data/future-island.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications
)
install(FILES data/future-island.svg
    DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps
)
install(FILES data/future-island.service
    DESTINATION lib/systemd/user
)

cmake_minimum_required(VERSION 3.22)

# Run from a scratch directory with cmake -P to keep the generated files separate.
include("${CMAKE_CURRENT_LIST_DIR}/GeneratePkgConfigFile.cmake")

set(CMAKE_INSTALL_PREFIX "${CMAKE_CURRENT_BINARY_DIR}/prefix")
set(PROJECT_VERSION "1.2.3")

function(check_layout layout libdir includedir expected_libdir expected_includedir)
  set(PROJECT_NAME "pkg-config-${layout}")
  set(CMAKE_INSTALL_LIBDIR "${libdir}")
  set(CMAKE_INSTALL_INCLUDEDIR "${includedir}")
  generate_pkg_config_file("${CMAKE_CURRENT_LIST_DIR}/../libsecp256k1.pc.in")

  file(STRINGS "${CMAKE_CURRENT_BINARY_DIR}/${PROJECT_NAME}.pc" actual
    ENCODING UTF-8
    REGEX "^(prefix|exec_prefix|libdir|includedir)=|^(Cflags|Libs):"
  )
  set(expected
    "prefix=${CMAKE_INSTALL_PREFIX}"
    "exec_prefix=\${prefix}"
    "libdir=${expected_libdir}"
    "includedir=${expected_includedir}"
    "Cflags: -I\"\${includedir}\""
    "Libs: -L\"\${libdir}\" -lsecp256k1"
  )
  list(SORT actual)
  list(SORT expected)
  if(NOT "${actual}" STREQUAL "${expected}")
    message(FATAL_ERROR
      "Incorrect pkg-config variables for ${layout} layout.\n"
      "Expected '${expected}'\n"
      "Got '${actual}'"
    )
  endif()
endfunction()

set(absolute_libdir "${CMAKE_CURRENT_BINARY_DIR}/absolute/lib")
set(absolute_includedir "${CMAKE_CURRENT_BINARY_DIR}/absolute/include")

check_layout(relative lib64 include
  "\${exec_prefix}/lib64" "\${prefix}/include"
)
check_layout(absolute "${absolute_libdir}" "${absolute_includedir}"
  "${absolute_libdir}" "${absolute_includedir}"
)
check_layout(mixed-lib "${absolute_libdir}" include
  "${absolute_libdir}" "\${prefix}/include"
)
check_layout(mixed-include lib64 "${absolute_includedir}"
  "\${exec_prefix}/lib64" "${absolute_includedir}"
)

# Verify that a consumer gets one argument per path, even with spaces.
if(CMAKE_HOST_UNIX)
  find_program(pkg_config NAMES pkg-config pkgconf)
  if(pkg_config)
    set(test_prefix "/opt/secp256k1 test")
    execute_process(
      COMMAND "${CMAKE_COMMAND}" -E env --unset=PKG_CONFIG_PATH --unset=PKG_CONFIG_SYSROOT_DIR
        "PKG_CONFIG_LIBDIR=${CMAKE_CURRENT_BINARY_DIR}"
        "${pkg_config}" "--define-variable=prefix=${test_prefix}" --cflags --libs pkg-config-relative
      OUTPUT_VARIABLE flags
      COMMAND_ERROR_IS_FATAL ANY
    )
    separate_arguments(args UNIX_COMMAND "${flags}")
    foreach(flag IN ITEMS "-I${test_prefix}/include" "-L${test_prefix}/lib64" "-lsecp256k1")
      if(NOT flag IN_LIST args)
        message(FATAL_ERROR "Missing '${flag}' in pkg-config output '${flags}'")
      endif()
    endforeach()
  endif()
endif()

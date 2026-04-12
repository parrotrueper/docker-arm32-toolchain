cmake_minimum_required(VERSION 3.22)

set(PROJECT_NAME unit_tests)
set(MODULE_NAME "common_module")

project(${PROJECT_NAME} LANGUAGES C CXX)

find_program(BASH bash HINTS /usr/bin)

# firmware repo path NOTE!!! normalize leaves trailing '/'
cmake_path(SET FIRMWARE_ROOT_PATH NORMALIZE "${CMAKE_CURRENT_SOURCE_DIR}/../../..")

# specify the C standard
set(CMAKE_C_STANDARD 17)
# specify the C++ standard
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED True)

set(BASE_FLAGS "--coverage -MMD -pedantic -pedantic-errors -Wall -Wextra -Wshadow -Wconversion -Werror -Wdouble-promotion -Wunused -Wformat-truncation -g")
set(CMAKE_C_FLAGS "${BASE_FLAGS} -Wstrict-prototypes -Wmissing-braces -fanalyzer")
set(CMAKE_CXX_FLAGS "${BASE_FLAGS}")

enable_testing()

# path to module sources dir
set(THIS_APP_PATH "${FIRMWARE_ROOT_PATH}modules/common")
# report location
set(REPORT_PATH "${FIRMWARE_ROOT_PATH}reports/${MODULE_NAME}")
# unit tests for this module
set(UTSRC_DIR ${THIS_APP_PATH}/test)
# test support for this module
set(UTSUP_DIR ${THIS_APP_PATH}/test_support)
# path where gtest is built
set(TEST_FRAME_BUILD "/tmp/build-gtest")

# use the googletest library
set(GTEST_LOCATION /opt/googletest)
add_subdirectory(${GTEST_LOCATION} ${TEST_FRAME_BUILD})

add_compile_definitions(
    DD_TRACE_EN=0
    DD_UNIT_TESTING=1
    USING_GOOGLE_TEST
)
# ------ Headers ------
# headers for the module we are testing
set(THESE_INCLUDES
    ${THIS_APP_PATH}/api
)
# common library headers
set(COMMON_INCLUDES
#	${FIRMWARE_ROOT_PATH}hardware_api/test_support
#    ${FIRMWARE_ROOT_PATH}modules/threads/test_support
)
# ----- ALL INCLUDE PATHS -----
include_directories(
   # test and test support
   ${UTSRC_DIR}
   ${UTSUP_DIR}
   # module specific and common libraries
   ${THESE_INCLUDES}
   ${COMMON_INCLUDES}
)
# ------ Sources ------
# module specific
set(THESE_SOURCES
	${THIS_APP_PATH}/src/m_string.c
	${THIS_APP_PATH}/src/utilDevDebug.c
)

# -------- ALL SOURCE FILES --------
set(SOURCES
    # test files
    ${UTSRC_DIR}/test_m_string.cpp
    ${UTSRC_DIR}/test_utilDevDebug.cpp
	${UTSUP_DIR}/util_UTWrapper.cpp
    # test support common -- NA
    # module specific
    ${THESE_SOURCES}
)
# --- build ---
add_executable(${PROJECT_NAME} ${SOURCES})

target_link_libraries(
    ${PROJECT_NAME}
    GTest::gtest_main
)

# ---- run tests and analysis tools ---
set(REPORT_OUT "${REPORT_PATH}/CCM.html")
set(COVERAGE_OUT "${REPORT_PATH}/coverage/coverage.html")
set(TEST_REPORT "${REPORT_PATH}/TestResults.json")
set(COV_EXCLUDE_REGEX ".*\.cpp")
file(MAKE_DIRECTORY "${REPORT_PATH}/coverage")
add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
    COMMAND ${PROJECT_NAME} --gtest_color=yes --gtest_output=json --output-on-failure
    COMMAND cat test_detail.json > ${TEST_REPORT}
    COMMAND lizard ${THESE_SOURCES} -Emccabe --CCN 7 --length 40
    COMMAND lizard ${THESE_SOURCES} -Emccabe --CCN 7 --length 40 --output_file report.html
    COMMAND cat report.html >> ${REPORT_OUT}
    COMMAND clang-format -style=file:${FIRMWARE_ROOT_PATH}/.clang-format --dry-run --Werror ${THESE_SOURCES} ${COMMON_SOURCES}
    COMMAND gcovr --html-details -o ${COVERAGE_OUT} -r ${THIS_APP_PATH} -e ${COV_EXCLUDE_REGEX}
)

# pc lint helper function
include(${FIRMWARE_ROOT_PATH}linter/pcLint.cmake)
set(LINT_REPORT "${REPORT_PATH}/lint.html")
set(LINT_SOURCES ${THESE_SOURCES})
set(LINT_INCLUDES ${THESE_INCLUDES})
set(NO_LINT_INCLUDES ${COMMON_INCLUDES} ${UTSUP_DIR})
set(LINT_DEFINES
    -DDD_TRACE_EN=0
    -DDD_UNIT_TESTING=1
)
# generates file.lnt
add_pc_lint("host" "${LINT_SOURCES}" "${LINT_INCLUDES}" "${LINT_DEFINES}" "${NO_LINT_INCLUDES}" "${LINT_REPORT}" "no")

#note: if the above bombs out then inspect build/lint_results.xml

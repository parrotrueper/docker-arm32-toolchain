#!/usr/bin/env bash
# Exit on error
set -euo pipefail

# shellcheck source=/dev/null
. ci/functions.sh
# Error handling
trap 'printf "\n\nERROR at $0 line $LINENO. Exiting.\n\n"' ERR

# shellcheck source=/dev/null
. unit-tests/linter/have-license.sh

# environment variables for gtest
# shellcheck source=/dev/null
. unit-tests/.testenv

# directory locations
#--------------------
prjdir="unit-tests"
report_dir="unit-tests/reports"

build_all="yes"
tst_template=0
tst_common=0

# Help function
#--------------
# shellcheck disable=SC2317  # Don't warn about unreachable commands in this function
function usage(){
   cat <<Endofmessage

    Run off target tests

    Use: $0  [-h] [-t <test_code>] [-v]

    optional arguments:

        -h display this help and exit

        -t select the test to run, given a test code
               test codes           description

             template,               runs the template tests
             common,                 runs the common tests

             more than one test can be specified, for example:

             $0 -s template -s common

        -v verbose output (default is off)

Endofmessage
}

# parse input arguments
#----------------------
function funcParseArgs(){
    while [[ $# -gt 0 ]]; do
        arg="$1"
        case ${arg} in
            -t) build_all="no"
                case $2 in
                    template)
                     tst_template=1
                     ;;
                    common)
                     tst_common=1
                     ;;
                    *)
                usage
                echo "unknown ${arg}"
                exit 1
                ;;
                esac
                shift 2
                ;;
            -h) usage
                exit 0
                ;;
            -*) usage
                echo "unknown ${arg}"
                exit 1
                ;;
            *)  usage
                echo "unknown ${arg}"
                exit 1
                ;;
        esac
    done
}

function funcSetSwitches(){

    if [[ "${build_all}" == "yes" ]]; then
        # disable individual tests here
        #------------------------------
        tst_template=1
        tst_common=1
    fi
}

# the test runner
#----------------
function funcNinja(){
    tst_path=$1
    tst_switch=$2

    run mkdir -p "${report_dir}"
    if [[ "${build_all}" == "yes" ]]; then
        tst_switch=1
    fi
    if [[ ${tst_switch} -eq 1 ]]; then
        run cd "${prjdir}/${tst_path}"
        header "${PWD#'/workspace/'}"
        run rm -rf ./build
        run mkdir ./build
        run pushd ./build
            make_cmd="cmake -G Ninja -DCMAKE_C_COMPILER=${cc_ver:?}"
            make_cmd+=" -DCMAKE_CXX_COMPILER=${cppc_ver:?}"
            make_cmd+=" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON ../"
            run eval "${make_cmd}"
            run ninja
            run ctest --output-on-failure
            run mkdir -p "${report_dir}/${tst_path}/coverage"
            run cat test_detail.json > "${report_dir}/${tst_path}/TestResults.json"
            run gcovr --html-details -o "${report_dir}/${tst_path}/coverage/coverage.html" -r "${report_dir}/${tst_path}/../" -e ".*\.cpp"
            # skip pclint if license file not found
            #shellcheck disable=SC2312
            if [[ $(have_pclint_license) = "yes" ]]; then
                run ninja lint
            fi
        run popd
        # clean up
        run rm -rf ./build
    else
        if [[ "${build_all}" == "yes" ]]; then
            warn "TEST DID NOT RUN ${tst_path}"
        fi
    fi
}


function funcRunOffTgtTests(){
  funcNinja "modules/template/test" "${tst_template}"
  funcNinja "modules/common/test" "${tst_common}"
}

# script starts here
#===================
function main(){
    funcParseArgs "$@"
    funcSetSwitches
    run mkdir -p "${report_dir}"
    funcRunOffTgtTests
}

main "$@"

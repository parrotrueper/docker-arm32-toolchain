#!/usr/bin/env bash
# Exit on error
set -e

# Error handling
trap 'printf "\n\nERROR at $0 line $LINENO. Exiting.\n\n"' ERR

# shellcheck source=/dev/null
. ci/functions.sh

# directory locations
#--------------------
target=""
is_local=0
do_clean="no"
on_pipeline=$(is_ci)


# Help function
#--------------
# shellcheck disable=SC2317  # Don't warn about unreachable commands in this function
function usage(){
   cat <<Endofmessage

    Run headless build of a target

    Use: $0  [-h] [-f] [-t <target>] [-c]

    optional arguments:

        -h display this help and exit

        -t target name, valid target names are:
            - blinky

        -c clean up after build (don't use if you want to debug)

        -f fake pipeline, local run

Endofmessage
}

# parse input arguments
#----------------------
function funcParseArgs(){
    while [[ $# -gt 0 ]]; do
        arg="$1"
        case ${arg} in
            -t) target=$2 ;  shift 2;;
            -f) is_local=1 ;
				;;
            -h) usage ; exit 0 ;    ;;
            -c) do_clean="yes" ;;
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

function funcNinja(){

    banner_msg=$1
    cmakelist_dir=$2
    build_type=$3

	# shellcheck source=/dev/null
	. unit-tests/.testenv
    compiler_path="${ST_ARM_NONE_EABI_PATH:?}"

    pushd "${cmakelist_dir}"
        export PATH=${PATH}:${compiler_path}
        printf "=================================================================\n"
        printf "\t%s\n" "${banner_msg}"
        printf "=================================================================\n"

        if [[ ${is_local} -eq 1 ]]; then rm -rf ./pc-lint-report.txt ; fi

        rm -rf ./build
        mkdir ./build
        mkdir -p "reports/${build_type}"
        pushd ./build
            cmake -G Ninja -DCMAKE_BUILD_TYPE="${build_type}" ../
            ninja -k 1
        popd
        # clean up, if flag is set
        if [[ "${do_clean}" = "yes"  ]]; then rm -rf ./build ; fi
    popd +0

}

function funcCheckTarget(){

    case "${target}" in
        ("blinky")
            msg_to_show="Docker container unit test blinky"
            funcNinja "${msg_to_show}" "unit-tests/blinky" BLINKY_APP
            ;;
        (*) usage ; echo "ERROR, unknown elf ${target}" ; exit 1 ;;
    esac

}

# script starts here
#===================
function main(){
    funcParseArgs "$@"

    # this will stomp on the -c flag if we are running in a pipeline
    if [[ "${on_pipeline}" = "yes" ]]; then
        do_clean="yes"
        info "Running in a pipeline"
    else
        info "Running local"
    fi

    funcCheckTarget
}

main "$@"

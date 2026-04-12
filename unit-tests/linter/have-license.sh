#!/usr/bin/env bash
# Exit on error
set -euo pipefail

# NOTE: PCLint requires a valid license file.
# check for a valid license file,
# the license file is expected to be in /opt/pclp/pclp-subscription.lic
have_pclint_license(){
    if [[ -f /opt/pclint/pclp-subscription.lic ]]; then
        if grep -q "This is a demo license, replace with a valid one." /opt/pclint/pclp-subscription.lic; then
            echo "no"
        else
            echo "yes"
        fi
    else
        echo "no"
    fi
}


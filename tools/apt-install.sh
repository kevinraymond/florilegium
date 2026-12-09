#!/bin/sh
# Installs Ubuntu packages in CI: tools/apt-install.sh [apt-get install options] packages...
#
# A mirror sometimes stops answering partway through, and apt-get then waits without a word
# until the job's timeout cancels it. That happened to the l3build and zip jobs on the v2.1.0
# tag, even with apt-get's own retries and timeout (Acquire::Retries, Acquire::http::Timeout).
# So here each try gets a time limit, and a try that runs out of time or fails is made again,
# three times at most. apt-get's progress goes to the log, so the next stall shows where it
# stopped; the one on the tag went to /dev/null.
#
# APT_UPDATE_LIMIT and APT_INSTALL_LIMIT set the time limits in seconds, for testing.
set -u
update_limit=${APT_UPDATE_LIMIT:-90}
install_limit=${APT_INSTALL_LIMIT:-300}
sudo=sudo
[ "$(id -u)" -eq 0 ] && sudo=
apt="apt-get -q -o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Dpkg::Use-Pty=0"

try=1
while :; do
  # shellcheck disable=SC2086 # $sudo and $apt are split on purpose
  if timeout "$update_limit" $sudo $apt update &&
     timeout "$install_limit" $sudo env DEBIAN_FRONTEND=noninteractive $apt install -y "$@"; then
    exit 0
  fi
  if [ "$try" -ge 3 ]; then
    echo "apt-get didn't finish in three tries" >&2
    exit 1
  fi
  echo "apt-get stopped or failed on try $try, trying again" >&2
  # an install stopped partway can leave packages unpacked but not set up
  $sudo dpkg --configure -a || true
  try=$((try + 1))
  sleep 10
done

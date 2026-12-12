#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case $(uname -s) in
  Linux)  bash "${SCRIPT_DIR}/install_linux.sh";;
  Darwin) echo Darwin;;
  *)      echo other;;
esac

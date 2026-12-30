# source scr/lib/env.sh [variant]
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  MMU_LIB=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
  # shellcheck source=lib.sh
  source "$MMU_LIB/lib.sh"
  help_env
  exit 1
fi

MMU_LIB=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib.sh
source "$MMU_LIB/lib.sh"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) help_env; return 0 ;;
    -Vivado) MMU_VIVADO_ARG=$2; shift 2 ;;
    *) set_variant "$1" || return 1; shift ;;
  esac
done
activate_env

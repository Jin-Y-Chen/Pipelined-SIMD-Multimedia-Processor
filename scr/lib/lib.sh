# Shared helpers. Do not run this file.

: "${MMU_LIB:=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
: "${MMU_SCR:=$(cd "$MMU_LIB/.." && pwd)}"
: "${MMU_REPO:=$(cd "$MMU_SCR/.." && pwd)}"
: "${MMU_BIN:=$MMU_SCR/bin}"
: "${MMU_SCRIPTS:=$MMU_BIN}"
MMU_BUILD=$MMU_REPO/vivado
MMU_SIM=$MMU_REPO/sim
MMU_SYN=$MMU_REPO/syn
MMU_VERIFY=$MMU_REPO/verify
MMU_DEBUG=$MMU_REPO/embedded/debug
: "${MMU_VARIANT:=v1_mmu_core}"
: "${MMU_TIME:=1ms}"
: "${MMU_PART:=xc7a35tcpg236-1}"
declare -A ALIAS_FILES=() ALIAS_DUT=() ALIAS_TB=()
declare -a ALIAS_ORDER=()

help_env() {
  cat <<'EOF'
source scr/lib/env.sh [variant]
  call <Vivado>\settings64.bat
  PATH=scr/bin:$PATH   work=vivado/   sim=sim/
  variants: v1_mmu_core | v2_mmu_USART | v3_mmu_branch
  files: config/<variant>.toml
EOF
}

help_elab() {
  cat <<'EOF'
elab pc
  xvhdl --relax -prj vivado/sources.prj
  xelab --debug all --snapshot pc_tb_behav work.pc_tb
  files: config/<variant>.toml  ([pc] files = [ pc.vhd, pc_tb.vhd, … ])
EOF
}

help_sim() {
  cat <<'EOF'
sim pc            # headless
sim pc -gui       # waveform
  xsim pc_tb_behav -tclbatch run.tcl
  xsim pc_tb_behav -gui -tclbatch run.tcl -onfinish stop
  files: config/<variant>.toml   work: vivado/  (XSim writes vivado/xsim.dir/)
  out:     sim/logs/  sim/waveforms/  sim/results/
  program: embedded/build/data_hazard.txt
  dump:    embedded/debug/register_file.txt
EOF
}

help_syn() {
  cat <<'EOF'
syn pc
  vivado -mode batch -source vivado/synth.tcl
  files: config/<variant>.toml   work: vivado/
  out:   syn/logs/  syn/reports/  syn/results/
  reports: area (util)  timing  power  clock
EOF
}

help_regress() {
  cat <<'EOF'
regress           # sim every alias that has a tb
regress -List
EOF
}

stem() {
  local n
  n=$(basename "${1%$'\r'}")
  n=${n%.vhdl}; n=${n%.vhd}; n=${n%.VHDL}; n=${n%.VHD}
  printf '%s' "$n"
}

_trim() {
  local s=$1
  s=${s#"${s%%[![:space:]]*}"}; s=${s%"${s##*[![:space:]]}"}
  printf '%s' "$s"
}

_quoted() {
  local s=$1
  while [[ $s =~ \"([^\"]+)\" ]]; do
    printf '%s\n' "${BASH_REMATCH[1]}"
    s=${s#*\"${BASH_REMATCH[1]}\"}
  done
}

_add_file() {
  local alias=$1 rel=$2
  ALIAS_FILES[$alias]="${ALIAS_FILES[$alias]:+${ALIAS_FILES[$alias]} }$rel"
  if [[ "${rel,,}" == *_tb.vhd ]]; then
    ALIAS_TB[$alias]=$rel
  elif [[ -z "${ALIAS_DUT[$alias]:-}" ]]; then
    ALIAS_DUT[$alias]=$rel
  fi
}

load_alias_map() {
  local file=$MMU_REPO/config/${MMU_VARIANT}.toml alias="" key="" val="" in_files=0 line q
  ALIAS_FILES=(); ALIAS_DUT=(); ALIAS_TB=(); ALIAS_ORDER=()
  MMU_VERIFY_DIR=$MMU_VERIFY/directed/$MMU_VARIANT
  [[ -f "$file" ]] || return 0
  while IFS= read -r line || [[ -n "$line" ]]; do
    line=${line%$'\r'}
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    line=${line%%#*}
    line=$(_trim "$line")
    [[ -z "$line" ]] && continue
    if [[ "$line" =~ ^\[(.+)\]$ ]]; then
      in_files=0
      alias=${BASH_REMATCH[1]}
      ALIAS_ORDER+=("$alias")
      continue
    fi
    if [[ "$in_files" == 1 ]]; then
      while IFS= read -r q; do
        [[ -n "$q" ]] && _add_file "$alias" "$q"
      done < <(_quoted "$line")
      [[ "$line" == *"]"* ]] && in_files=0
      continue
    fi
    [[ "$line" == *=* ]] || continue
    key=$(_trim "${line%%=*}"); val=$(_trim "${line#*=}")
    val=${val#\"}; val=${val%\"}
    if [[ -z "$alias" ]]; then
      [[ "$key" == verify && -n "$val" ]] && MMU_VERIFY_DIR=$MMU_REPO/$val
      continue
    fi
    if [[ "$key" == files ]]; then
      in_files=1
      while IFS= read -r q; do
        [[ -n "$q" ]] && _add_file "$alias" "$q"
      done < <(_quoted "$line")
      [[ "$val" == *"]"* ]] && in_files=0
    fi
  done < "$file"
}

# Command name is the [alias] heading in config/<variant>.toml.
resolve_alias() {
  local n
  n=$(stem "$1")
  [[ "$n" == *_tb ]] && n=${n%_tb}
  printf '%s' "$n"
}

set_variant() {
  MMU_VARIANT=$(basename "${1%/}")
  [[ -d "$MMU_REPO/rtl/$MMU_VARIANT" ]] || return 1
  load_alias_map
}

require_env() { [[ "${MMU_ENV:-}" == 1 ]]; }

to_win() {
  [[ "$1" =~ ^[A-Za-z]: ]] && { printf '%s' "$1"; return; }
  command -v wslpath >/dev/null && wslpath -w "$1" || printf '%s' "$1"
}

tcl_path() { local p; p=$(to_win "$1"); printf '%s' "${p//\\//}"; }

is_win() { [[ "${MMU_XVHDL:-}" == *.bat || "${MMU_XVHDL:-}" == /mnt/[a-zA-Z]/* ]]; }

compile_rank() {
  local n p
  n=$(basename "$1"); n=${n,,}; p=${1,,}
  if [[ "$n" == *_tb.vhd ]]; then printf 5
  elif [[ "$n" == numeric_var.vhd ]]; then printf 0
  elif [[ "$p" == */pkg/arithmetic/* ]]; then printf 1
  elif [[ "$p" == */pkg/* ]]; then printf 2
  elif [[ "$n" == multimedia_processor_unit.vhd || "$n" == processor_controller.vhd ]]; then printf 4
  else printf 3
  fi
}

tb_entity() {
  local line
  while IFS= read -r line || [[ -n "$line" ]]; do
    line=${line%$'\r'}; line=${line%%--*}
    if [[ "$line" =~ [Ee][Nn][Tt][Ii][Tt][Yy][[:space:]]+([A-Za-z0-9_]+)[[:space:]]+[Ii][Ss] ]]; then
      printf '%s' "${BASH_REMATCH[1]}"; return
    fi
  done < "$1"
  stem "$1"
}

tb_instances() {
  local line
  while IFS= read -r line || [[ -n "$line" ]]; do
    line=${line%$'\r'}; line=${line%%--*}
    if [[ "$line" =~ ([A-Za-z][A-Za-z0-9_]*)[[:space:]]*:[[:space:]]*[Ee][Nn][Tt][Ii][Tt][Yy][[:space:]]+[Ww][Oo][Rr][Kk]\. ]]; then
      printf '%s\n' "${BASH_REMATCH[1]}"
    fi
  done < "$1"
}

stage_sim_files() {
  mkdir -p "$MMU_DEBUG"
  rm -f "$MMU_BUILD/instruction_file.txt"
}

# Wait until xelab has released xsimk.exe and Windows has finished scanning it.
ready_xsimk() {
  local snap=$1 exe win i size_a size_b
  exe=$MMU_BUILD/xsim.dir/$snap/xsimk.exe
  for i in $(seq 1 40); do
    [[ -f "$exe" ]] && break
    sleep 0.25
  done
  [[ -f "$exe" ]] || return 1

  size_a=$(stat -c%s "$exe" 2>/dev/null || echo 0)
  sleep 0.4
  size_b=$(stat -c%s "$exe" 2>/dev/null || echo 0)
  [[ "$size_a" == "$size_b" && "$size_a" != 0 ]] || sleep 1

  if is_win; then
    win=$(to_win "$exe")
    for i in $(seq 1 16); do
      if powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(to_win "$MMU_LIB/ready_xsimk.ps1")" -Exe "$win" >/dev/null 2>&1; then
        sleep 0.4
        return 0
      fi
      sleep 0.5
    done
    return 1
  fi
  return 0
}

# Drop leftover XSim (xsimk.exe lock) and last snapshot so elab can relink.
clear_prev_run() {
  if is_win; then
    cmd.exe /c "taskkill /IM xsimk.exe /F /T >nul 2>&1 & taskkill /IM xsim.exe /F /T >nul 2>&1 & exit 0" >/dev/null 2>&1 || true
    sleep 1
  else
    pkill -9 -x xsimk >/dev/null 2>&1 || true
    pkill -9 -x xsim >/dev/null 2>&1 || true
  fi
  rm -rf "$MMU_BUILD/xsim.dir" "$MMU_BUILD/.Xil"
  rm -f "$MMU_BUILD/xsim.log" "$MMU_BUILD/xvhdl.log" "$MMU_BUILD/xelab.log" \
        "$MMU_BUILD/xilinx_stdout.log" "$MMU_BUILD"/*.wdb \
        "$MMU_DEBUG/register_file.txt" \
        "$MMU_BUILD/instruction_file.txt" "$MMU_BUILD/instruction_file2.txt" \
        "$MMU_BUILD/main.txt" "$MMU_BUILD/data_hazard.txt" "$MMU_BUILD/control_hazard.txt"
}

# Files from config/<variant>.toml, packages first. with_tb=0 skips *_tb.vhd (syn).
collect_sources() {
  local dut with_tb=${2:-1} f rel
  local -a queue=()
  load_alias_map
  dut=$(resolve_alias "$1")
  [[ -n "${ALIAS_FILES[$dut]:-}" ]] || return 1
  MMU_DUT=$dut
  MMU_DUT_FILE=""; MMU_TB_FILE=""; MMU_TB_TOP=""; MMU_SNAP=""
  for rel in ${ALIAS_FILES[$dut]}; do
    [[ "$with_tb" != 1 && "${rel,,}" == *_tb.vhd ]] && continue
    f=$MMU_REPO/$rel
    queue+=("$f")
    if [[ "${rel,,}" == *_tb.vhd ]]; then
      MMU_TB_FILE=$f
    elif [[ -z "$MMU_DUT_FILE" ]]; then
      MMU_DUT_FILE=$f
    fi
  done
  if [[ "$with_tb" == 1 ]]; then
    [[ -n "$MMU_TB_FILE" ]] || return 1
    MMU_TB_TOP=$(tb_entity "$MMU_TB_FILE")
    MMU_SNAP=${MMU_TB_TOP}_behav
  fi
  MMU_SRC_FILES=()
  while IFS=$'\t' read -r _ f; do
    [[ -n "$f" ]] && MMU_SRC_FILES+=("$f")
  done < <(for f in "${queue[@]}"; do printf '%s\t%s\n' "$(compile_rank "$f")" "$f"; done | sort -n -k1,1)
}

write_prj() {
  local f
  mkdir -p "$MMU_BUILD"
  {
    for f in "${MMU_SRC_FILES[@]}"; do
      printf 'vhdl work "%s"\n' "$(tcl_path "$f")"
    done
  } > "$1"
}

find_license() {
  local c unix
  for c in "$MMU_LICENSE_ARG" /mnt/c/Xilinx/Xilinx.lic /mnt/c/Xilinx/licenses/Xilinx.lic \
           /mnt/c/Users/*/AppData/Roaming/XilinxLicense/Xilinx.lic "$HOME/.Xilinx/Xilinx.lic"; do
    [[ -z "$c" || "$c" == *@* ]] && continue
    unix=$c; [[ "$c" =~ ^[A-Za-z]: ]] && unix=$(wslpath -u "$c")
    if [[ -f "$unix" ]]; then MMU_LICENSE_FILE=$unix; return; fi
  done
  MMU_LICENSE_FILE=""
}

find_vivado() {
  local c
  if [[ -n "${MMU_VIVADO_ARG:-}" ]]; then
    [[ -d "$MMU_VIVADO_ARG/bin" ]] && MMU_VIVADO_ROOT=$MMU_VIVADO_ARG || MMU_VIVADO_ROOT=$(cd "$(dirname "$MMU_VIVADO_ARG")/.." && pwd)
  elif [[ -z "${MMU_VIVADO_ROOT:-}" || ! -d "$MMU_VIVADO_ROOT/bin" ]]; then
    MMU_VIVADO_ROOT=""
    for c in /mnt/c/Xilinx/*/Vivado/settings64.bat /mnt/c/Xilinx/Vivado/*/settings64.bat \
             /opt/Xilinx/Vivado/*/settings64.sh; do
      [[ -f "$c" ]] || continue
      MMU_VIVADO_ROOT=$(cd "$(dirname "$c")" && pwd)
      break
    done
  fi
  [[ -d "${MMU_VIVADO_ROOT:-}/bin" ]] || return 1
  MMU_VIVADO_BIN=$MMU_VIVADO_ROOT/bin
  if [[ "$MMU_VIVADO_ROOT" == /mnt/[a-zA-Z]/* ]]; then
    MMU_VIVADO_SETTINGS=$MMU_VIVADO_ROOT/settings64.bat
    MMU_XVHDL=$MMU_VIVADO_BIN/xvhdl.bat
    MMU_XELAB=$MMU_VIVADO_BIN/xelab.bat
    MMU_XSIM=$MMU_VIVADO_BIN/xsim.bat
    MMU_VIVADO=$MMU_VIVADO_BIN/vivado.bat
  else
    MMU_VIVADO_SETTINGS=$MMU_VIVADO_ROOT/settings64.sh
    MMU_XVHDL=$MMU_VIVADO_BIN/xvhdl
    MMU_XELAB=$MMU_VIVADO_BIN/xelab
    MMU_XSIM=$MMU_VIVADO_BIN/xsim
    MMU_VIVADO=$MMU_VIVADO_BIN/vivado
  fi
  find_license
}

log_fail() {
  [[ -f "$1" ]] || return 1
  grep -E "ERROR:|Unexpected option|Simtcl 6-50" "$1" | grep -viq "Wavedata 42-471"
}

# Run a Vivado tool in vivado/. Quiet on the terminal.
xilinx() {
  local log=$1 rc=0 capture=$MMU_BUILD/xilinx_stdout.log
  shift
  mkdir -p "$MMU_BUILD" "$(dirname "$log")"
  if is_win; then
    {
      printf '@echo off\r\nsetlocal\r\n'
      [[ -f "${MMU_VIVADO_SETTINGS:-}" ]] && printf 'call "%s"\r\n' "$(to_win "$MMU_VIVADO_SETTINGS")"
      [[ -n "${MMU_LICENSE_FILE:-}" ]] && printf 'set "XILINXD_LICENSE_FILE=%s"\r\n' "$(to_win "$MMU_LICENSE_FILE")"
      printf 'cd /d "%s"\r\n' "$(to_win "$MMU_BUILD")"
      printf 'call %s\r\nexit /b %%ERRORLEVEL%%\r\n' "$*"
    } > "$MMU_BUILD/run_xilinx.cmd"
    cmd.exe /c "$(to_win "$MMU_BUILD/run_xilinx.cmd")" > "$capture" 2>&1
    rc=$?
  else
    [[ -n "${MMU_LICENSE_FILE:-}" ]] && export XILINXD_LICENSE_FILE=$MMU_LICENSE_FILE
    (cd "$MMU_BUILD" && "$@" > "$capture" 2>&1); rc=$?
  fi
  case "$*" in
    *xsim*)
      [[ -f "$MMU_BUILD/xsim.log" ]] && cp -f "$MMU_BUILD/xsim.log" "$log"
      ;;
    *vivado*|*synth_vivado.log*)
      # Vivado writes synth_vivado.log; always refresh the published synth.log.
      [[ -f "$MMU_BUILD/synth_vivado.log" ]] && cp -f "$MMU_BUILD/synth_vivado.log" "$log"
      ;;
    *)
      [[ -s "$log" ]] || cp -f "$capture" "$log"
      ;;
  esac
  if [[ $rc != 0 ]] || log_fail "$log"; then
    [[ "${XILINX_QUIET:-}" == 1 ]] || echo "FAIL  $(basename "$log")" >&2
    return 1
  fi
  return 0
}

activate_env() {
  set_variant "${MMU_VARIANT:-v1_mmu_core}" || return 1
  find_vivado || return 1
  if [[ "${MMU_VIVADO_SETTINGS:-}" == *.sh && "$MMU_VIVADO_ROOT" != /mnt/[a-zA-Z]/* ]]; then
    # shellcheck disable=SC1090
    source "$MMU_VIVADO_SETTINGS"
  fi
  mkdir -p "$MMU_BUILD" "$MMU_DEBUG" \
           "$MMU_SIM/logs" "$MMU_SIM/waveforms" "$MMU_SIM/results" \
           "$MMU_SYN/logs" "$MMU_SYN/reports" "$MMU_SYN/results"
  export MMU_LIB MMU_SCR MMU_BIN MMU_SCRIPTS MMU_REPO MMU_BUILD MMU_SIM MMU_SYN MMU_VERIFY MMU_DEBUG
  export MMU_VARIANT MMU_TIME MMU_PART
  export MMU_VIVADO_ROOT MMU_VIVADO_BIN MMU_VIVADO_SETTINGS
  export MMU_XVHDL MMU_XELAB MMU_XSIM MMU_VIVADO MMU_LICENSE_FILE MMU_ENV=1
  export PATH="$MMU_BIN:$PATH"
  echo "env  $MMU_VARIANT  work=vivado/"
}

repo_rel() {
  case "$1" in "$MMU_REPO"/*) printf '%s' "${1#"$MMU_REPO/"}" ;; *) printf '%s' "$1" ;; esac
}

publish_sim() {
  local snap log dest wdb note name
  snap=$1
  log=$2
  dest=$MMU_SIM/logs/${snap}.log
  mkdir -p "$MMU_SIM/logs" "$MMU_SIM/waveforms" "$MMU_SIM/results"
  if [[ -f "$log" && "$log" != "$dest" ]]; then cp -f "$log" "$dest"; fi
  wdb=$(find "$MMU_BUILD" -name "${snap}.wdb" 2>/dev/null | head -n1 || true)
  [[ -n "${wdb:-}" ]] && cp -f "$wdb" "$MMU_SIM/waveforms/$(basename "$wdb")"
  for name in register_file.txt buffer_file.txt tsb_buffer.txt out_buffer.txt; do
    [[ -f "$MMU_BUILD/$name" ]] && mv -f "$MMU_BUILD/$name" "$MMU_SIM/results/$name"
  done
  if [[ ! -s "$dest" ]] || log_fail "$dest"; then echo "FAIL  $snap"; return 1; fi
  echo "PASS  $snap"
  note=$(grep -E '^Note: ' "$dest" | sed 's/\r$//;s/^Note: //' | head -n1 || true)
  [[ -n "${note:-}" ]] && echo "      $note"
  return 0
}

# Copy synth artifacts out of vivado/ (work dir) into syn/, same idea as publish_sim.
publish_syn() {
  local dut=$1 log=$2 dest f
  dest=$MMU_SYN/logs/${dut}.log
  mkdir -p "$MMU_SYN/logs" "$MMU_SYN/reports" "$MMU_SYN/results"
  [[ -f "$log" ]] && cp -f "$log" "$dest"
  shopt -s nullglob
  for f in "$MMU_BUILD/${dut}_"*.rpt; do
    cp -f "$f" "$MMU_SYN/reports/"
  done
  shopt -u nullglob
  [[ -f "$MMU_BUILD/${dut}.dcp" ]] && cp -f "$MMU_BUILD/${dut}.dcp" "$MMU_SYN/results/"
  if [[ ! -s "$dest" ]] || log_fail "$dest"; then echo "FAIL  $dut"; return 1; fi
  echo "PASS  $dut"
  echo "      syn/results/${dut}.dcp"
  echo "      syn/reports/${dut}_{util,timing,power,clock}.rpt"
}

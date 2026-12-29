#!/usr/bin/env bash
# Local tests only. No Docker daemon, network, certificates or sudo required.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/bootstrap-tls.sh

if [[ $# == 0 ]]; then
  sandbox=$(mktemp -d)
  trap 'rm -rf "$sandbox"' EXIT
  run() { bash tests/tls.sh "$sandbox" "$@"; }
  reject() {
    if run "$@"; then echo "Unexpected success: $*" >&2; exit 1; fi
  }
  reject mismatch check_ip
  reject busy issue_once
  run idle issue_once
  run idle issue_once
  [[ $(grep -c '^certonly' "$sandbox/log") == 1 ]]
  run idle renew
  grep -q '^renew' "$sandbox/log"
  reject busy renew
  reject broken_route renew
  reject failed_switch renew
  grep -q standalone "$sandbox/config"
  run healthy renew
  grep -q webroot "$sandbox/config"
  reject idle renew
  reject bad_config renew
  [[ -f "$sandbox/reload-pending" ]]
  run retry renew
  [[ ! -f "$sandbox/reload-pending" ]]
  [[ $(grep -c '^reload' "$sandbox/log") == 1 ]]
  [[ $(grep -c '^test' "$sandbox/log") == 2 ]]
  echo "TLS lifecycle tests passed"
  exit 0
fi

state=$1
scenario=$2
config=$state/config
webroot=$state/webroot
live=$state/live
certbot=mock_certbot
ip=192.0.2.1
mkdir -p "$webroot/.well-known/acme-challenge"

ss() { if [[ $scenario == busy ]]; then echo LISTEN; fi; }
openssl() { echo "    IP Address:$ip"; }
curl() {
  if [[ $scenario == mismatch ]]; then echo 192.0.2.2
  elif [[ $scenario == broken_route ]]; then echo 404
  else cat "$webroot/.well-known/acme-challenge/$(basename "${!#}")"
  fi
}
docker() {
  case "$*" in
    inspect*) if [[ $scenario != idle && $scenario != busy ]]; then echo true; fi ;;
    *'nginx -t') echo test >> "$state/log"; [[ $scenario != bad_config ]] ;;
    *'nginx -s reload') echo reload >> "$state/log" ;;
    *) exit 2 ;;
  esac
}
mock_certbot() {
  echo "$*" >> "$state/log"
  case "$1" in
    certonly)
      mkdir "$live"
      echo fixture > "$live/fullchain.pem"
      echo fixture > "$live/privkey.pem"
      echo 'server = https://acme-v02.api.letsencrypt.org/directory' > "$config"
      echo 'authenticator = standalone' >> "$config" ;;
    reconfigure)
      [[ $scenario != failed_switch ]] || return 1
      sed 's/standalone/webroot/' "$config" > "$config.new"
      mv "$config.new" "$config" ;;
    renew)
      if [[ $scenario == bad_config ]]; then
        [[ "$*" == *"--deploy-hook touch $state/reload-pending" ]]
        touch "$state/reload-pending"
      fi ;;
    *) exit 2 ;;
  esac
}
"$3"

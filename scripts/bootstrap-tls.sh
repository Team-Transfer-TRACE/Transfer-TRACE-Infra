#!/usr/bin/env bash
set -euo pipefail

state=/var/lib/trace-tls
webroot=/var/www/acme
live=/etc/letsencrypt/live/trace
config=/etc/letsencrypt/renewal/trace.conf
certbot=/opt/trace-certbot/bin/certbot
runner=/usr/local/sbin/trace-tls
nginx=trace-nginx-1

fail() { echo "trace-tls: $*" >&2; exit 1; }

check_ip() {
  local actual
  actual=$(curl --noproxy '*' -fsS --max-time 5 -H 'Metadata-Flavor: Google' \
    'http://169.254.169.254/computeMetadata/v1/instance/network-interfaces/0/access-configs/0/external-ip')
  [[ -n "$ip" && "$actual" == "$ip" ]] || fail "VM external IP mismatch"
}

install_certbot() {
  if [[ ! -x "$certbot" ]]; then
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y python3-venv
    python3 -m venv /opt/trace-certbot
    /opt/trace-certbot/bin/pip install 'certbot>=5.4'
  fi
  local version
  version=$("$certbot" --version)
  dpkg --compare-versions "${version##* }" ge 5.4 || fail "Upgrade Certbot to 5.4 or newer"
}

check_lineage() {
  [[ -s "$config" && -s "$live/fullchain.pem" && -s "$live/privkey.pem" ]] ||
    fail "Incomplete trace lineage. Inspect Certbot before issuing again"
  local san
  san=$(openssl x509 -in "$live/fullchain.pem" -noout -ext subjectAltName)
  [[ "${san##*$'\n'}" =~ ^[[:space:]]*"IP Address:$ip"$ ]] || fail "Unexpected trace certificate SAN"
  grep -Eq '^server *= *https://acme-v02\.api\.letsencrypt\.org/directory *$' "$config" ||
    fail "Unexpected ACME server"
  if ! openssl x509 -in "$live/fullchain.pem" -noout -checkend 172800 >/dev/null; then
    echo "WARNING: trace certificate expires within 48 hours or is expired" >&2
  fi
}

port_free() {
  local listeners
  listeners=$(ss -H -ltn 'sport = :80') || fail "Cannot check port 80"
  [[ -z "$listeners" ]]
}

issue_once() {
  if [[ -e "$config" || -e "$live" || -e /etc/letsencrypt/archive/trace ]]; then
    check_lineage
    return
  fi
  port_free || fail "Port 80 must be free for initial standalone issuance"
  "$certbot" certonly --standalone --required-profile shortlived --ip-address "$ip" \
    --cert-name trace --non-interactive --agree-tos --register-unsafely-without-email
  check_lineage
}

running() {
  [[ "$(docker inspect --format '{{.State.Running}}' "$nginx" 2>/dev/null)" == true ]]
}

probe_webroot() (
  local file token
  file=$(mktemp "$webroot/.well-known/acme-challenge/trace-XXXXXXXX")
  trap 'rm -f "$file"' EXIT
  token=${file##*/}
  printf '%s' "$token" > "$file"
  chmod 0644 "$file"
  [[ "$(curl --noproxy '*' -fsS --max-time 5 -H "Host: $ip" \
    "http://127.0.0.1/.well-known/acme-challenge/$token")" == "$token" ]] ||
    fail "Nginx ACME challenge probe failed"
)

renew() {
  check_lineage
  if grep -Eq '^authenticator *= *standalone *$' "$config"; then
    if running; then
      probe_webroot
      # Certbot saves the new authenticator only after successful staging validation.
      "$certbot" reconfigure --cert-name trace --non-interactive \
        --webroot -w "$webroot" --required-profile shortlived
      grep -Eq '^authenticator *= *webroot *$' "$config" || fail "Webroot transition failed"
    else
      port_free || fail "Port 80 busy and trace Nginx unavailable"
    fi
  elif grep -Eq '^authenticator *= *webroot *$' "$config"; then
    running || fail "Restore Nginx for webroot renewal"
    probe_webroot
  else
    fail "Unknown trace authenticator"
  fi

  # Persist the reload request even if Nginx is down or its configuration is invalid.
  "$certbot" renew --cert-name trace --non-interactive --required-profile shortlived \
    --deploy-hook "touch $state/reload-pending"
  if [[ -f "$state/reload-pending" ]] && running; then
    docker exec "$nginx" nginx -t
    docker exec "$nginx" nginx -s reload
    rm -f "$state/reload-pending"
  fi
}

install_timer() {
  install -m 0755 "$0" "$runner"
  printf '%s\n' "$ip" > "$state/ip"
  cat > /etc/systemd/system/trace-tls.service <<'EOF'
[Unit]
Description=Renew Trace IP certificate and reload Nginx
Wants=network-online.target
After=network-online.target docker.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/trace-tls renew
EOF
  cat > /etc/systemd/system/trace-tls.timer <<'EOF'
[Unit]
Description=Check Trace TLS every six hours

[Timer]
OnCalendar=*-*-* 00,06,12,18:00:00
RandomizedDelaySec=10min
Persistent=true

[Install]
WantedBy=timers.target
EOF
  systemctl daemon-reload
  systemctl enable --now trace-tls.timer
}

main() {
  [[ $EUID == 0 ]] || fail "Run with sudo"
  exec 9>/run/trace-tls.lock
  flock -n 9 || fail "Another TLS operation is active"
  case "${1:-}" in
    bootstrap)
      ip=${2:?Supply Terraform vm_external_ip}
      check_ip
      for unit in certbot.timer snap.certbot.renew.timer; do
        if systemctl is-enabled --quiet "$unit" || systemctl is-active --quiet "$unit"; then
          fail "Resolve conflicting timer $unit before bootstrap"
        fi
      done
      install -d -m 0700 "$state"
      install -d -m 0755 "$webroot/.well-known/acme-challenge"
      install_certbot
      issue_once
      install_timer
      ;;
    renew)
      ip=$(cat "$state/ip")
      check_ip
      renew
      ;;
    *) fail "Usage: $0 bootstrap VM_IP | renew" ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi

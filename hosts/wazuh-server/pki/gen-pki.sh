#!/usr/bin/env bash
# Generate the Wazuh PKI, passwords and bcrypt hashes for wazuh-server, and
# encrypt every secret with agenix. Run once, from the repo root, after the
# wazuh-server host key is in secrets/secrets.nix:
#
#   nix shell nixpkgs#openssl nixpkgs#apacheHttpd github:ryantm/agenix \
#     -c hosts/wazuh-server/pki/gen-pki.sh [CA_DIR]
#
# Writes:
#   hosts/wazuh-server/pki/{ca,node,admin,filebeat}.crt  public, commit these
#     (.crt, not .pem: .gitignore drops *.pem, and the flake only sees tracked files)
#   secrets/wazuh-*.age                                  encrypted, commit these
#   CA_DIR/ca.key  (default ~/wazuh-ca)                  keep OFFLINE, never commit
#
# The Tailscale auth key is separate: agenix -e secrets/wazuh-server-tskey.age
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
pki="$repo/hosts/wazuh-server/pki"
ca_dir="${1:-$HOME/wazuh-ca}"
agenix="${AGENIX:-agenix}"
# Name the rules file explicitly: newer agenix deprecates discovering
# secrets.nix in the current directory. Secret names resolve relative to it.
export AGENIX_RULES="$repo/secrets/secrets.nix"

if [ -e "$pki/node.crt" ]; then
  echo "$pki/node.crt exists; refusing to overwrite. Remove the pki/*.crt files to regenerate." >&2
  exit 1
fi
for cmd in openssl htpasswd "$agenix"; do
  command -v "$cmd" >/dev/null || { echo "missing $cmd (see the nix shell line at the top)" >&2; exit 1; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$ca_dir"

# ---- CA ----------------------------------------------------------------------
if [ ! -e "$ca_dir/ca.key" ]; then
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out "$ca_dir/ca.key"
  openssl req -x509 -new -key "$ca_dir/ca.key" -sha256 -days 3650 \
    -subj "/O=Tryon/CN=Tryon Wazuh CA" -out "$ca_dir/ca.pem"
fi
cp "$ca_dir/ca.pem" "$pki/ca.crt"

# ---- leaf certificates -------------------------------------------------------
# Keys are PKCS#8 and unencrypted, as the indexer requires. Subjects are written
# O then CN so RFC2253 renders them "CN=...,O=Tryon" (wazuh-indexer.nix).
issue() { # name CN extendedKeyUsage [subjectAltName]
  local name=$1 cn=$2 eku=$3 san=${4:-}
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$work/$name-key.pem"
  openssl req -new -key "$work/$name-key.pem" -subj "/O=Tryon/CN=$cn" -out "$work/$name.csr"
  {
    echo "basicConstraints=CA:FALSE"
    echo "keyUsage=digitalSignature,keyEncipherment"
    echo "extendedKeyUsage=$eku"
    if [ -n "$san" ]; then echo "subjectAltName=$san"; fi
  } > "$work/$name.ext"
  openssl x509 -req -in "$work/$name.csr" -CA "$ca_dir/ca.pem" -CAkey "$ca_dir/ca.key" \
    -CAcreateserial -sha256 -days 825 -extfile "$work/$name.ext" -out "$pki/$name.crt"
}

# One node identity for the indexer, the API, authd and the dashboard.
issue node wazuh-server serverAuth,clientAuth \
  "DNS:wazuh-server,DNS:wazuh-server.tail21a653.ts.net,DNS:localhost,IP:127.0.0.1,IP:127.0.0.2"
# Separate identities, as the indexer requires for admin.
issue admin admin clientAuth
issue filebeat filebeat clientAuth

# ---- passwords and hashes ----------------------------------------------------
# The manager API wants 8-64 chars with upper, lower, digit and symbol. The
# suffix guarantees all four; no quotes or backslashes, so the values are safe
# in single-line credential files and curl -K configs.
genpw() { printf '%sAa1!' "$(openssl rand -base64 30 | tr -dc 'A-Za-z0-9' | cut -c1-28)"; }
bcrypt() { htpasswd -niBC 12 user < "$1" | head -n1 | cut -d: -f2 | tr -d '\n'; } # raw hash only

for name in admin kibanaserver api-wazuh api-wui enroll; do
  genpw > "$work/$name-password"
done
bcrypt "$work/admin-password" > "$work/admin-hash"
bcrypt "$work/kibanaserver-password" > "$work/kibanaserver-hash"

# ---- encrypt -----------------------------------------------------------------
# agenix reads the cleartext from stdin when stdin is not a terminal; older
# versions open $EDITOR on the cleartext path instead, and cp fills it.
encrypt() { # secret-name source-file
  (cd "$repo/secrets" && EDITOR="cp $2" "$agenix" -e "$1.age" < "$2")
  # Fail loudly rather than commit an empty secret.
  [ -n "$(cd "$repo/secrets" && "$agenix" -d "$1.age" 2>/dev/null)" ] \
    || echo "WARNING: secrets/$1.age decrypts empty for you (fine if your key is not a recipient; otherwise re-run)" >&2
  echo "encrypted secrets/$1.age"
}
encrypt wazuh-node-key "$work/node-key.pem"
encrypt wazuh-admin-key "$work/admin-key.pem"
encrypt wazuh-filebeat-key "$work/filebeat-key.pem"
encrypt wazuh-admin-hash "$work/admin-hash"
encrypt wazuh-admin-password "$work/admin-password"
encrypt wazuh-kibanaserver-hash "$work/kibanaserver-hash"
encrypt wazuh-kibanaserver-password "$work/kibanaserver-password"
encrypt wazuh-api-wazuh-password "$work/api-wazuh-password"
encrypt wazuh-api-wui-password "$work/api-wui-password"
encrypt wazuh-enroll-password "$work/enroll-password"

chmod 0644 "$pki"/*.crt
cat <<EOF

Done.
  Commit:  hosts/wazuh-server/pki/*.crt and secrets/wazuh-*.age
  Offline: $ca_dir (CA key; needed only to reissue certificates)
  Next:    agenix -e secrets/wazuh-server-tskey.age   (from secrets/)
The dashboard login is the indexer user "admin". Read its password with:
  (cd secrets && agenix -d wazuh-admin-password.age)
EOF

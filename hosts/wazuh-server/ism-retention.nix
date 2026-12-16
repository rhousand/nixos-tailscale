{
  config,
  pkgs,
  ...
}: let
  ca = "${./pki}/ca.crt";
  passwordFile = config.age.secrets.wazuh-admin-password.path;

  # Delete wazuh-alerts-* indices 90 days after creation. ism_template attaches
  # the policy to every new matching index (one per day).
  policy = pkgs.writeText "wazuh-alerts-retention.json" (builtins.toJSON {
    policy = {
      description = "Delete wazuh-alerts indices after 90 days";
      default_state = "hot";
      states = [
        {
          name = "hot";
          actions = [];
          transitions = [
            {
              state_name = "delete";
              conditions.min_index_age = "90d";
            }
          ];
        }
        {
          name = "delete";
          actions = [{delete = {};}];
          transitions = [];
        }
      ];
      ism_template = [
        {
          index_patterns = ["wazuh-alerts-*"];
          priority = 100;
        }
      ];
    };
  });
in {
  # Without a retention policy the indexer grows until it hits the OpenSearch
  # disk watermarks and stops writing.
  systemd.services.wazuh-alerts-retention = {
    description = "Install the 90-day wazuh-alerts ISM retention policy";
    after = ["wazuh-indexer-security.service"];
    wants = ["wazuh-indexer-security.service"];
    wantedBy = ["multi-user.target"];
    path = [pkgs.curl];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      PrivateTmp = true;
      # The indexer can take several minutes to become security-ready.
      Restart = "on-failure";
      RestartSec = "60s";
    };
    # Credentials go to curl on stdin (-K -), never on the command line.
    # The response body goes to a file, not /dev/stderr: under systemd stderr
    # is the journal socket, which /dev/stderr cannot reopen, so curl fails
    # writing the body (exit 23) even when the PUT succeeds.
    script = ''
      body=$(mktemp)
      status=$(printf 'user = "admin:%s"\n' "$(cat ${passwordFile})" \
        | curl -K - --silent --show-error --output "$body" --write-out '%{http_code}' \
            --cacert ${ca} -X PUT -H 'Content-Type: application/json' \
            --data @${policy} \
            https://wazuh-server:9200/_plugins/_ism/policies/wazuh-alerts-retention) || true
      case "$status" in
        200|201) echo "retention policy installed" ;;
        409) echo "retention policy already present" ;;
        *) echo "retention policy install failed: HTTP ''${status:-none}: $(head -c 2000 "$body")" >&2; exit 1 ;;
      esac
    '';
  };
}

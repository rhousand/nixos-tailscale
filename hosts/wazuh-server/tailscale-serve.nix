{pkgs, ...}: {
  # Terminate TLS with Tailscale: https://wazuh-server.tail21a653.ts.net/ ->
  # https://127.0.0.1:5601. Same pattern as Grafana on ts-mon1
  # (services/monitoring/grafana-sso.nix); see the ordering notes there.
  #
  # https+insecure: the dashboard serves its own private-CA certificate, which
  # tailscale serve would not trust. The hop is loopback-only; browsers see only
  # the Tailscale certificate.
  systemd.services.tailscale-serve-wazuh = {
    description = "Expose the Wazuh dashboard over Tailscale HTTPS";
    after = ["tailscaled-autoconnect.service" "wazuh-dashboard.service"];
    wants = ["tailscaled-autoconnect.service" "wazuh-dashboard.service"];
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # autoconnect returning does not mean the backend is Running yet.
      ExecStartPre = pkgs.writeShellScript "wait-for-tailscale-running" ''
        for _ in $(seq 1 60); do
          state=$(${pkgs.unstable.tailscale}/bin/tailscale status --json 2>/dev/null \
            | ${pkgs.jq}/bin/jq -r '.BackendState // empty')
          [ "$state" = "Running" ] && exit 0
          sleep 2
        done
        echo "tailscale backend not Running after 120s (last state: ''${state:-unknown})" >&2
        exit 1
      '';
      ExecStart = "${pkgs.unstable.tailscale}/bin/tailscale serve --bg --https=443 https+insecure://127.0.0.1:5601";
      ExecStop = "${pkgs.unstable.tailscale}/bin/tailscale serve --https=443 off";
      Restart = "on-failure";
    };
  };
}

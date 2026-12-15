let
  rhousand = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILEwR5cCd9w3xIcdVfOrISCnsdeIW1tPlPAv1bE/z/On";
  root-ts-sn = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHlqxg6xLWiuR4w+sZ0+6vPulQq0GBKExjZnTvnxkTcM";
  users = [rhousand root-ts-sn];

  rhlaptop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEMuMvlwiXCgccwm+VTQlMSbL0vEvPtMrKpc022AKYf3";
  ts-sn-test11 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOWGAHke7NflnNCYXQKXe8wE9rDJrCV3BV7AWia2PqFZ";
  ts-sn-test12 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILGaoMvul1XuY+OWaGTYEAb6sXztxtja3lvQ7tfCF7qy";
  ts-sn-stage1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPd9yN8U+r1+A+EeCJiYjAmWa2Dt3MnXJSyuToZwQNwK";
  ts-sn-stage11 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICgGGmuU+CzdM1J1mo5Ic34GpxvHYn49MV6I9OIMR2pP";
  ts-sn-stage12 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINrngVwTQyrfBQJ1Uzv3Rc+SeoFitw1ckPR9NRbE3Xyk";
  ts-sn-stage13 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGMiVLh794XT1gsywlOozFAIa2nETkdYH391XNO0PInp";
  systems = [rhlaptop ts-sn-test11 ts-sn-test12 ts-sn-stage1 ts-sn-stage11 ts-sn-stage12 ts-sn-stage13 ];

  # Monitor host (ts-mon1). Own recipient set so the subnet-router tskeys above
  # are not rekeyed to include it.
  ts-mon1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICQc55TnzBPLT5XCfB6sNq3D53UF7ohOO4pIVog3skaG";

  # Build server (nixos-builder-x84-64-linux) recipient set for ts-buildserver.age.
  # Kept distinct so the tskey secrets above are not rekeyed. host-buildserver is
  # the builder's SSH host key (decrypts at runtime).
  root-buildserver = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICf4tBiDpwvK1ZIR/+ny+VTg90aEnkoFUQo/BFvxs1aQ";
  joe = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINjxGNI3O5tBMSuYQteJLbtm8IxguAlXPBjwnELH4JMO";
  host-buildserver = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICPSSb7lk/gg1U+TtU6XsADbMPue8xMrIEySaZp7z6s9";
  joelaptop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL/bYGbi5MZNcgX05OKvfGuC2nqrTziDaLMacJfNCu91";
  buildserverUsers = [rhousand root-buildserver joe];
  buildserverSystems = [rhlaptop host-buildserver joelaptop];

  # Wazuh server host key (cat /etc/ssh/ssh_host_ed25519_key.pub on the new
  # instance). Placeholder until the instance exists: agenix cannot encrypt the
  # wazuh-* secrets below, and `agenix --rekey` fails, until it is replaced.
  wazuh-server = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPMDOOXobVQt4FiPZrqjau4PPAgAbOG/ywEt2Dhpw3Bn";
  wazuhServer = users ++ [wazuh-server];
  # The enrollment password is shared by the manager and every agent host.
  wazuhAgents = [ts-mon1 host-buildserver ts-sn-stage11 ts-sn-stage12 ts-sn-stage13];
in {
  "ts-sn-test11-tskey.age".publicKeys = users ++ systems;
  "ts-sn-test12-tskey.age".publicKeys = users ++ systems;
  "ts-sn-stage11-tskey.age".publicKeys = users ++ systems;
  "ts-sn-stage12-tskey.age".publicKeys = users ++ systems;
  "ts-sn-stage13-tskey.age".publicKeys = users ++ systems;
  "ts-sn-stage1-tskey.age".publicKeys = users ++ systems;
  "ts-buildserver.age".publicKeys = buildserverUsers ++ buildserverSystems;
  "ts-mon1-tskey.age".publicKeys = users ++ [ ts-mon1 ];
  "grafana-oauth-env.age".publicKeys = users ++ [ ts-mon1 ];
  "slack-webhook-url.age".publicKeys = users ++ [ ts-mon1 ];
  "ts-mon1-snowflake-key.age".publicKeys = users ++ [ ts-mon1 ];
  "ts-mon1-tailscale-env.age".publicKeys = users ++ [ ts-mon1 ];
  "grafana-secret-key.age".publicKeys = users ++ [ ts-mon1 ];

  # Wazuh (hosts/wazuh-server/pki/gen-pki.sh creates all but the tskey).
  "wazuh-server-tskey.age".publicKeys = wazuhServer;
  "wazuh-node-key.age".publicKeys = wazuhServer;
  "wazuh-admin-key.age".publicKeys = wazuhServer;
  "wazuh-filebeat-key.age".publicKeys = wazuhServer;
  "wazuh-admin-hash.age".publicKeys = wazuhServer;
  "wazuh-admin-password.age".publicKeys = wazuhServer;
  "wazuh-kibanaserver-hash.age".publicKeys = wazuhServer;
  "wazuh-kibanaserver-password.age".publicKeys = wazuhServer;
  "wazuh-api-wazuh-password.age".publicKeys = wazuhServer;
  "wazuh-api-wui-password.age".publicKeys = wazuhServer;
  "wazuh-enroll-password.age".publicKeys = wazuhServer ++ wazuhAgents;
}

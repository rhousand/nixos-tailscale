{
  config,
  pkgs,
  inputs,
  ...
}: let
  secrets = config.age.secrets;
  pki = ./pki;
in {
  imports = [inputs.wazuh.nixosModules.wazuh-dashboard];

  services.wazuh-dashboard = {
    enable = true;
    package = inputs.wazuh.packages.x86_64-linux.wazuh-dashboard;

    # listenAddress stays at the 127.0.0.1 default and port at 5601;
    # tailscale-serve.nix publishes it on 443 of the tailnet name.
    tls = {
      certificate = "${pki}/node.crt";
      key = secrets.wazuh-node-key.path;
    };

    indexer = {
      hosts = ["https://wazuh-server:9200"];
      ca = "${pki}/ca.crt";
      usernameFile = "${pkgs.writeText "wazuh-dashboard-indexer-username" "kibanaserver"}";
      passwordFile = secrets.wazuh-kibanaserver-password.path;
    };

    # Origin without port; the port is separate.
    managers = [
      {
        url = "https://wazuh-server";
        port = 55000;
        ca = "${pki}/ca.crt";
        usernameFile = "${pkgs.writeText "wazuh-dashboard-manager-username" "wazuh-wui"}";
        passwordFile = secrets.wazuh-api-wui-password.path;
      }
    ];
  };
}

{
  config,
  pkgs,
  inputs,
  ...
}: let
  secrets = config.age.secrets;
  pki = ./pki;
  wazuhPkgs = inputs.wazuh.packages.x86_64-linux;
in {
  imports = [inputs.wazuh.nixosModules.wazuh-server];

  services.wazuh-server = {
    enable = true;
    package = wazuhPkgs.wazuh-server;

    # Enrollment (authd, 1515). Agents verify this cert against pki/ca.crt and
    # authenticate with the shared password.
    auth = {
      passwordFile = secrets.wazuh-enroll-password.path;
      tls = {
        certificate = "${pki}/node.crt";
        key = secrets.wazuh-node-key.path;
      };
    };

    api = {
      # Only the dashboard and wazuh-api-users.service use the API, both
      # locally. 127.0.0.2 is where the hostname resolves (api.serverName
      # defaults to it, and the node cert carries it).
      listenAddresses = ["127.0.0.1" "127.0.0.2"];
      tls = {
        certificate = "${pki}/node.crt";
        key = secrets.wazuh-node-key.path;
      };
      # Replace the upstream default passwords (the user names) on first start.
      users = {
        wazuh.passwordFile = secrets.wazuh-api-wazuh-password.path;
        wazuh-wui.passwordFile = secrets.wazuh-api-wui-password.path;
      };
    };

    # Alerts -> filebeat -> local indexer, plus the vulnerability-detection
    # inventory connector.
    indexer = {
      hosts = ["https://wazuh-server:9200"];
      tls = {
        ca = "${pki}/ca.crt";
        certificate = "${pki}/filebeat.crt";
        key = secrets.wazuh-filebeat-key.path;
      };
      # The user name is not secret; the password is.
      usernameFile = "${pkgs.writeText "wazuh-indexer-username" "admin"}";
      passwordFile = secrets.wazuh-admin-password.path;
    };

    filebeat.package = wazuhPkgs.filebeat-oss;
  };
}

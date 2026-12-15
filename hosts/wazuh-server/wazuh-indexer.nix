{
  config,
  inputs,
  ...
}: let
  secrets = config.age.secrets;
  pki = ./pki;
in {
  imports = [inputs.wazuh.nixosModules.wazuh-indexer];

  services.wazuh-indexer = {
    enable = true;
    # The flake's own build, so the store path matches wazuh.cachix.org.
    package = inputs.wazuh.packages.x86_64-linux.wazuh-indexer;

    # listenAddress stays at the loopback default (127.0.0.1 + 127.0.0.2);
    # only local services talk to the indexer.
    nodeName = "wazuh-server";
    # Half of 16 GiB is the OpenSearch rule of thumb, but the manager, API,
    # dashboard and nixos-rebuild share this host. 4g leaves them room.
    heapSize = "4g";

    # RFC2253 subjects, matching gen-pki.sh.
    nodeDistinguishedNames = ["CN=wazuh-server,O=Tryon"];
    tls = {
      ca = "${pki}/ca.crt";
      certificate = "${pki}/node.crt";
      key = secrets.wazuh-node-key.path;
    };
    admin = {
      certificate = "${pki}/admin.crt";
      key = secrets.wazuh-admin-key.path;
      distinguishedNames = ["CN=admin,O=Tryon"];
    };

    users = {
      # Also the account the manager ships alerts with (wazuh-server.nix).
      admin = {
        passwordHashFile = secrets.wazuh-admin-hash.path;
        backendRoles = ["admin"];
      };
      # Dashboard service account; upstream maps it to the dashboard role.
      kibanaserver.passwordHashFile = secrets.wazuh-kibanaserver-hash.path;
    };
  };

  # agenix decrypts in activation, before any unit starts, so the credential
  # files exist when LoadCredential reads them.
}

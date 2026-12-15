{inputs, ...}: let
  # Every Wazuh secret is read by PID 1 through LoadCredential, so root-only
  # files are enough; no service user needs access to the originals.
  rootSecret = file: {
    inherit file;
    owner = "root";
    group = "root";
    mode = "0400";
  };
in {
  imports = [inputs.agenix.nixosModules.default];

  age.identityPaths = ["/etc/ssh/ssh_host_ed25519_key"];

  # Created by hosts/wazuh-server/pki/gen-pki.sh; recipients in secrets/secrets.nix.
  age.secrets = {
    tsKey = rootSecret ../../secrets/wazuh-server-tskey.age;

    # Private keys (PKCS#8, unencrypted). Public certs live in ./pki.
    wazuh-node-key = rootSecret ../../secrets/wazuh-node-key.age;
    wazuh-admin-key = rootSecret ../../secrets/wazuh-admin-key.age;
    wazuh-filebeat-key = rootSecret ../../secrets/wazuh-filebeat-key.age;

    # Indexer internal users: bcrypt hashes for the indexer, plaintext for clients.
    wazuh-admin-hash = rootSecret ../../secrets/wazuh-admin-hash.age;
    wazuh-admin-password = rootSecret ../../secrets/wazuh-admin-password.age;
    wazuh-kibanaserver-hash = rootSecret ../../secrets/wazuh-kibanaserver-hash.age;
    wazuh-kibanaserver-password = rootSecret ../../secrets/wazuh-kibanaserver-password.age;

    # Manager API users.
    wazuh-api-wazuh-password = rootSecret ../../secrets/wazuh-api-wazuh-password.age;
    wazuh-api-wui-password = rootSecret ../../secrets/wazuh-api-wui-password.age;

    # authd enrollment password, shared with every agent (services/wazuh/agent.nix).
    wazuh-enroll-password = rootSecret ../../secrets/wazuh-enroll-password.age;
  };
}

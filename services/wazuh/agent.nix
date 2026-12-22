{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.tryon.wazuhAgent;
in {
  # Wazuh agent for fleet hosts. Imported everywhere it may run, enabled per
  # host so the rollout is one line each (documentation/DeployWazuh.md 2.4).
  # Never import on wazuh-server: the agent and manager both own /var/ossec.
  imports = [inputs.wazuh.nixosModules.wazuh-agent];

  options.tryon.wazuhAgent.enable = lib.mkEnableOption "the Wazuh agent, enrolled with wazuh-server";

  config = lib.mkIf cfg.enable {
    # Shared authd enrollment password; recipients in secrets/secrets.nix. Each
    # host's existing age.identityPaths decrypts it.
    age.secrets.wazuh-enroll-password = {
      file = ../../secrets/wazuh-enroll-password.age;
      owner = "root";
      group = "root";
      mode = "0400";
    };

    services.wazuh-agent = {
      enable = true;
      # The flake's own build, so the store path matches wazuh.cachix.org
      # (cached for x86_64 and aarch64).
      package = inputs.wazuh.packages.${pkgs.stdenv.hostPlatform.system}.wazuh-agent;
      manager.host = "wazuh-server.tail21a653.ts.net";
      registration.caFile = "${../../hosts/wazuh-server/pki/ca.crt}";
      agentAuthPasswordFile = config.age.secrets.wazuh-enroll-password.path;
      # No SCA. Wazuh has no NixOS policy, so agents fall back to the generic
      # CIS Distribution Independent Linux benchmark, whose checks assume FHS
      # paths and a conventional /etc and mostly false-fail here. Host
      # hardening is declared in Nix instead. A NixOS-specific SCA policy is
      # the way back (documentation/DeployWazuh.md).
      sca.enable = false;
      # No rootcheck port probe. It counts a port as in use when bind() fails
      # for any reason, then looks for it in `netstat -an`. syscheckd runs as
      # `wazuh` with no capabilities, so every port below 1024 fails with
      # EACCES, and there is no netstat to cross-check: every privileged port
      # alerts as "hidden" (rule 510). The other rootcheck checks stay on, and
      # syscollector still inventories the ports that really listen.
      extraConfig = ''
        <ossec_config>
          <rootcheck>
            <check_ports>no</check_ports>
          </rootcheck>
        </ossec_config>
      '';
    };

    nix.settings = {
      substituters = ["https://wazuh.cachix.org"];
      trusted-public-keys = ["wazuh.cachix.org-1:NflEnqc62gXNPSzRtdOmuzDyfGK7yrTc6C2znraX3B8="];
    };
  };
}

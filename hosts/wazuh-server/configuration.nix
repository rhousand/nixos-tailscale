{
  lib,
  pkgs,
  modulesPath,
  ...
}: {
  # All-in-one Wazuh host: indexer + manager + dashboard (t3.xlarge, x86_64).
  # x86_64 because wazuh.cachix.org only carries the server stack for it.
  imports = ["${modulesPath}/virtualisation/amazon-image.nix"];

  # Legacy BIOS boot, unlike the Graviton hosts (always UEFI, hence ec2.efi in
  # ../../configuration.nix). The x86_64 NixOS AMI has a BIOS boot partition
  # and no ESP, so GRUB must install to the disk, not to an EFI /boot.
  ec2.efi = false;
  boot.loader.grub.configurationLimit = 2;

  # Must equal the nixosConfigurations attribute: autoUpgrade builds
  # `#${networking.hostName}`. The indexer, API and dashboard certificates also
  # carry this name; NixOS maps it to 127.0.0.2.
  networking.hostName = "wazuh-server";

  # Upgrade the manager before the agents (fleet runs 02:00-02:45). The manager
  # must be the same Wazuh version as its agents or newer.
  system.autoUpgrade = {
    dates = lib.mkForce "22:00";
    randomizedDelaySec = lib.mkForce "0";
  };

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    substituters = ["https://wazuh.cachix.org"];
    trusted-public-keys = ["wazuh.cachix.org-1:NflEnqc62gXNPSzRtdOmuzDyfGK7yrTc6C2znraX3B8="];
  };

  environment.systemPackages = with pkgs; [
    vim-full
    unstable.tailscale
    git
    openssl
    jq
  ];

  system.stateVersion = "26.05";
}

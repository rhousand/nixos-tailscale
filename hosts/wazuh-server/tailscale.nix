{
  pkgs,
  config,
  ...
}: {
  # Plain tailnet node, same shape as services/tailscale/monitor.nix. authKeyFile
  # is what creates tailscaled-autoconnect.service, which tailscale-serve.nix
  # orders after.
  services.tailscale = {
    enable = true;
    package = pkgs.unstable.tailscale;
    useRoutingFeatures = "none";
    authKeyFile = config.age.secrets.tsKey.path;
    extraUpFlags = ["--ssh" "--advertise-tags=tag:wazuh"];
  };

  # Agents reach authd (1515) and remoted (1514) over tailscale0, which is
  # trusted; the ACL limits who that is. Nothing Wazuh is open publicly, so the
  # Wazuh modules keep openFirewall = false.
  networking.firewall = {
    enable = true;
    trustedInterfaces = ["tailscale0"];
    allowedUDPPorts = [config.services.tailscale.port];
    allowedTCPPorts = [22];
  };
}

{ config, pkgs, ... }:

let
  upstreamHelper = builtins.readFile /home/lumentae/Downloads/custom-resolution-panel/helper/custom-resolution-panel-helper;
  resolutionHelper = pkgs.writeTextFile {
    name = "custom-resolution-panel-helper";
    destination = "/libexec/custom-resolution-panel-helper";
    executable = true;
    text =
      assert builtins.hashString "sha256" upstreamHelper == "b36703610cc06d95c8fc70b709d728d2f6c2ccc1524b3c2a3f852c3832e62452";
      "#!${pkgs.python3}/bin/python3 -I\n"
      + builtins.substring (builtins.stringLength "#!/usr/bin/python3 -I\n") (-1) upstreamHelper;
  };
in
{
  security.polkit.enable = true;
  security.polkit.enablePkexecWrapper = true;
  environment.systemPackages = [ resolutionHelper ];
  environment.pathsToLink = [ "/libexec" ];

  networking.hostName = "lumentae-desktop";
  networking.networkmanager.enable = true;
}

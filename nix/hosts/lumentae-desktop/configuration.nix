{ config, pkgs, ... }:

{
  security.polkit.enable = true;

  networking.hostName = "lumentae-desktop";
  networking.networkmanager.enable = true;
}

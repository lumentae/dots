{ config, pkgs, ... }:

{
  boot.kernelParams = [
    "preempt=full"
    "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
    "nvidia_drm.modeset=1"
  ];
  boot.kernelModules = [ "ntsync" ];

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.latest;
  };

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };

  environment.systemPackages = with pkgs; [
    cifs-utils
    ntfs3g
    acl
    ethtool
  ];

  networking.firewall.allowedTCPPorts = [ 51325 51326 ];
  networking.firewall.allowedUDPPorts = [ 51320 51324 51325 51326 51327 51328 51329 51330 51331 ];

  virtualisation.docker.enable = true;

  fileSystems."/mnt/Other\ Disk" = {
    device = "/dev/disk/by-uuid/602E14E72E14B84C";
    fsType = "ntfs-3g";
    options = [ "uid=1000" "gid=1000" "rw" "umask=022" "nofail" ];
  };

  fileSystems."/mnt/server/root" = {
    device = "//192.168.2.2/root";
    fsType = "cifs";
    options = let
      automount_opts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s,_netdev,nofail";
    in [ "${automount_opts},credentials=/etc/smb-secrets" ];
  };

  fileSystems."/mnt/server/lvm" = {
    device = "//192.168.2.2/lvm";
    fsType = "cifs";
    options = let
      automount_opts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s,_netdev,nofail";
    in [ "${automount_opts},credentials=/etc/smb-secrets" ];
  };

  home-manager.users.lumentae = {
    dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";
    gtk = {
      enable = true;
      theme = {
        name = "Adwaita-dark";
        package = pkgs.gnome-themes-extra;
      };
      # KDE's GTK settings sync rewrites ~/.gtkrc-2.0 as a plain file, which
      # made home-manager activation fail at boot
      gtk2.force = true;
      gtk4.theme = {
        name = "Adwaita-dark";
        package = pkgs.gnome-themes-extra;
      };
    };

    xdg.configFile."kdeglobals".source = pkgs.runCommand "kdeglobals-dark" { } ''
      {
        echo '[KDE]'
        echo 'ColorScheme=BreezeDark'
        echo
        cat ${pkgs.kdePackages.breeze}/share/color-schemes/BreezeDark.colors
      } > $out
    '';

    home.packages = with pkgs; [
      jetbrains.clion
      jetbrains.idea
      mangohud
    ];
  };

  networking.interfaces.enp6s0.wakeOnLan.enable = true;

  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;

  networking.hosts = {
    "0.0.0.0" = [
      "paradise-s1.battleye.com"
      "test-s1.battleye.com"
      "paradiseenhanced-s1.battleye.com"
    ];
  };
}

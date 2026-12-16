{ config, pkgs, lib, ... }:

{
  boot.kernelParams = [
    "preempt=full"
    "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
    "nvidia_drm.modeset=1"
  ];
  boot.kernelModules = [ "ntsync" "it87" ];
  boot.kernel.sysctl."vm.max_map_count" = 1048576;

  boot.extraModulePackages = [
    (config.boot.kernelPackages.it87.overrideAttrs (old: {
      makeFlags = map
        (f: if lib.hasPrefix "INSTALL_MOD_DIR=" f then "INSTALL_MOD_DIR=updates" else f)
        old.makeFlags;
    }))
  ];
  boot.extraModprobeConfig = ''
    options it87 ignore_resource_conflict=1
  '';

  programs.coolercontrol.enable = true;

  services.xserver.videoDrivers = [ "nvidia" ];
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{bDeviceClass}!="09", GROUP="kvm", MODE="0660", TAG+="uaccess"
  '';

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
    package = pkgs.steam.override {
      extraEnv.PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES = "1";
    };
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };

  # Wireless PC VR streaming to a standalone headset (Quest, Pico, ...).
  # Virtual Desktop has no Linux streamer, so WiVRn takes its place: install
  # the WiVRn app on the headset and pick this PC from its server list.
  # Its package bundles xrizer/OpenComposite, so SteamVR (OpenVR) games run on
  # WiVRn's OpenXR runtime without SteamVR itself.
  services.wivrn = {
    enable = true;
    openFirewall = true;
    autoStart = true;
    highPriority = true;
    # NVENC hardware encoding on the RTX 4060
    package = pkgs.wivrn.override { cudaSupport = true; };
    steam = {
      package = config.programs.steam.package;
      importOXRRuntimes = true;
    };
    # Desktop in VR: WiVRn launches WayVR (WlxOverlay-S) when the headset
    # connects, showing the Hyprland monitors, a keyboard and a dashboard
    config = {
      enable = true;
      json.application = [ pkgs.wayvr ];
    };
  };

  programs.obs-studio = {
    enable = true;

    # optional Nvidia hardware acceleration
    package = (
      pkgs.obs-studio.override {
        cudaSupport = true;
      }
    );

    plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      obs-backgroundremoval
      obs-pipewire-audio-capture
      obs-gstreamer
      obs-vkcapture
    ];
  };

  environment.systemPackages = with pkgs; [
    cifs-utils
    ntfs3g
    acl
    ethtool
    lm_sensors
  ];

  networking.firewall.allowedTCPPorts = [ 51325 51326 8000 ];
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

  home-manager.users.lumentae = { lib, ... }: {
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

    # Dolphin and other Qt/KDE apps, styled after end-4/dots-hyprland: Darkly
    # widgets, a Material You colour scheme and SF Pro. matugen rewrites
    # ~/.config/kdeglobals from templates/kde/kdeglobals on every wallpaper
    # change, so it stays a plain file; this only seeds it on a fresh setup.
    home.activation.kdeglobals = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      f="$HOME/.config/kdeglobals"
      template="$HOME/.config/matugen/templates/kde/kdeglobals"
      if { [ ! -e "$f" ] || [ -L "$f" ]; } && [ -e "$template" ]; then
        tmp=$(mktemp -d)
        printf '[config]\nversion_check = false\n[templates.k]\ninput_path = "%s"\noutput_path = "%s"\n' \
          "$template" "$tmp/kdeglobals" > "$tmp/cfg.toml"
        if ${pkgs.matugen}/bin/matugen -c "$tmp/cfg.toml" color hex '#cdb9fb' -t scheme-tonal-spot >/dev/null; then
          run rm -f "$f"
          run install -m644 "$tmp/kdeglobals" "$f"
        fi
        rm -rf "$tmp"
      fi
    '';

    home.activation.kded5rc = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kded5rc --group Module-gtkconfig --key autoload false
    '';

    # end-4's dolphinrc keys. Dolphin keeps writing window state to this file,
    # so the keys are set in place instead of linking a read-only copy.
    home.activation.dolphinrc = lib.hm.dag.entryAfter [ "writeBoundary" ] (
      let
        set = group: key: value:
          "run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file dolphinrc --group ${lib.escapeShellArg group} --key ${lib.escapeShellArg key} ${lib.escapeShellArg value}";
      in
      lib.concatStringsSep "\n" [
        (set "General" "GlobalViewProps" "false")
        (set "General" "ShowFullPath" "true")
        (set "General" "ShowStatusBar" "FullWidth")
        (set "DetailsMode" "PreviewSize" "32")
        (set "MainWindow" "MenuBar" "Disabled")
        (set "KFileDialog Settings" "Places Icons Auto-resize" "false")
        (set "KFileDialog Settings" "Places Icons Static Size" "22")
        (set "PreviewSettings" "Plugins" (lib.concatStringsSep "," [
          "ffmpegthumbs" "appimagethumbnail" "audiothumbnail" "avif" "blenderthumbnail"
          "comicbookthumbnail" "cursorthumbnail" "djvuthumbnail" "ebookthumbnail"
          "exrthumbnail" "directorythumbnail" "fontthumbnail" "heif" "imagethumbnail"
          "jpegthumbnail" "jxl" "kraorathumbnail" "windowsexethumbnail"
          "windowsimagethumbnail" "mobithumbnail" "opendocumentthumbnail" "gsthumbnail"
          "rawthumbnail" "svgthumbnail"
        ]))
      ]
    );

    # "Open Kitty here" in Dolphin's right-click menu, on folders and on the
    # empty space of the current folder. KIO only loads executable service menus.
    xdg.dataFile."kio/servicemenus/kitty-open-here.desktop" = {
      executable = true;
      text = ''
        [Desktop Entry]
        Type=Service
        MimeType=inode/directory;
        X-KDE-ServiceTypes=KonqPopupMenu/Plugin
        X-KDE-Protocols=file
        X-KDE-Priority=TopLevel
        Actions=openKittyHere;

        [Desktop Action openKittyHere]
        Name=Open Kitty here
        Icon=kitty
        Exec=${pkgs.kitty}/bin/kitty --directory %f
      '';
    };

    home.packages = with pkgs; [
      jetbrains.idea
      mangohud
      # Dolphin look and thumbnails (see the activation steps above)
      darkly
      kdePackages.ffmpegthumbs
      kdePackages.kdegraphics-thumbnailers
      kdePackages.kimageformats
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

  # Ensure Vulkan ICDs in /run/opengl-driver are always discoverable by non-Nix Vulkan loaders
  environment.sessionVariables = {
    PATH = [ "$HOME/.cargo/bin" ];
    VK_ADD_DRIVER_FILES = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.x86_64.json:/run/opengl-driver/share/vulkan/icd.d/radeon_icd.x86_64.json:/run/opengl-driver/share/vulkan/icd.d/intel_icd.x86_64.json";
  };
}

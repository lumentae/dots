{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    inputs.nix-flatpak.nixosModules.nix-flatpak
  ];

  nix.settings = {
    download-buffer-size = 524288000;
    experimental-features = [ "nix-command" "flakes" ];
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  time.timeZone = "Europe/Berlin";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_DE.UTF-8";
    LC_IDENTIFICATION = "de_DE.UTF-8";
    LC_MEASUREMENT = "de_DE.UTF-8";
    LC_MONETARY = "de_DE.UTF-8";
    LC_NAME = "de_DE.UTF-8";
    LC_NUMERIC = "de_DE.UTF-8";
    LC_PAPER = "de_DE.UTF-8";
    LC_TELEPHONE = "de_DE.UTF-8";
    LC_TIME = "de_DE.UTF-8";
  };

  services.xserver.xkb = {
    layout = "de";
    variant = "";
  };
  console.keyMap = "de";

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
  ];

  nixpkgs.config.allowUnfree = true;

  environment.sessionVariables = {
    QT_QPA_PLATFORM = "wayland";
  };

  environment.systemPackages = with pkgs; [
    btop
    curl
    fastfetch
    gcc
    jq
    killall
    neovim
    pulseaudio
    starship
    unzip
    wget
    usbutils
  ];

  xdg.portal.extraPortals = [ pkgs.kdePackages.xdg-desktop-portal-kde ];

  programs.fish.enable = true;
  programs.hyprland.enable = true;
  programs.appimage =
    let
      appimage-run = pkgs.appimage-run.override {
        extraPkgs = pkgs: [
          pkgs.zstd
          pkgs.libffi
          pkgs.pipewire
          pkgs.pipewire.jack
        ];
      };
    in
    {
      enable = true;
      package = pkgs.runCommand "appimage-run-wrapped" {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        meta = appimage-run.meta // { mainProgram = "appimage-run"; };
      } ''
        mkdir -p $out/bin
        makeWrapper ${appimage-run}/bin/appimage-run $out/bin/appimage-run \
          --set QT_STYLE_OVERRIDE Fusion
      '';
    };

  programs.bash = {
    interactiveShellInit = ''
      if [[ $(${pkgs.procps}/bin/ps --no-header --pid=$PPID --format=comm) != "fish" && -z ''${BASH_EXECUTION_STRING} ]]
      then
        shopt -q login_shell && LOGIN_OPTION='--login' || LOGIN_OPTION=""
        exec ${pkgs.fish}/bin/fish $LOGIN_OPTION
      fi
    '';
  };

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    brotli
    unixodbc
    zstd
    glib
    gcc
    libxkbcommon
    vulkan-loader
    libGL
    libdrm
    wayland
    libxkbcommon
    xorg.libX11
  ];

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  services.openssh.enable = true;
  services.udev.packages = with pkgs; [
    arduino
  ];

  system.activationScripts.rebootNeeded = {
    supportsDryActivation = false;
    text = ''
      changes=()
      kernel_new=${config.boot.kernelPackages.kernel.modDirVersion}
      kernel_loaded=$(${pkgs.coreutils}/bin/uname -r)
      if [ "$kernel_loaded" != "$kernel_new" ]; then
        changes+=("Kernel: $kernel_loaded -> $kernel_new")
      fi
    '' + lib.optionalString (lib.elem "nvidia" config.services.xserver.videoDrivers) ''
      nvidia_new=${config.hardware.nvidia.package.version}
      if [ -r /sys/module/nvidia/version ]; then
        nvidia_loaded=$(cat /sys/module/nvidia/version)
        if [ "$nvidia_loaded" != "$nvidia_new" ]; then
          changes+=("NVIDIA driver: $nvidia_loaded -> $nvidia_new (apps started before rebooting run without the GPU)")
        fi
      fi
    '' + ''
      if [ ''${#changes[@]} -gt 0 ]; then
        echo "Reboot needed:"
        printf '  %s\n' "''${changes[@]}"
        body=$(printf '%s\n' "''${changes[@]}")
        for bus in /run/user/*/bus; do
          [ -S "$bus" ] || continue
          user=$(stat -c %U "$bus")
          ${pkgs.coreutils}/bin/timeout 5 ${pkgs.util-linux}/bin/runuser -u "$user" -- \
            env DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" \
            ${pkgs.libnotify}/bin/notify-send -u critical -a NixOS -i system-reboot \
              "Reboot needed" "$body" \
            || true
        done
      fi
    '';
  };

  services.flatpak.enable = true;

  systemd.services.flatpak-nvidia-gl = {
    description = "Install Flatpak's NVIDIA GL extension for the running driver";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ pkgs.flatpak ];
    restartIfChanged = false;
    serviceConfig.Type = "oneshot";
    script = ''
      [ -r /sys/module/nvidia/version ] || exit 0
      ext="org.freedesktop.Platform.GL.nvidia-$(tr . - < /sys/module/nvidia/version)"
      if flatpak info --system "$ext" >/dev/null 2>&1; then
        echo "$ext already installed"
      else
        flatpak install --system --noninteractive -y flathub "$ext"
      fi
    '';
  };

  services.flatpak.packages = [
    # Cable isn't on Flathub, so install the bundle from its GitHub release
    rec {
      appId = "com.github.magillos.cable";
      sha256 = "sha256-5j4dAkG2wZkZhy4pOkENAcT2jFUQ88MjtwTDSwj3/T8=";
      bundle = "${pkgs.fetchurl {
        url = "https://github.com/magillos/Cable/releases/download/0.10.14/Cable-0.10.14.flatpak";
        inherit sha256;
      }}";
    }
    "re.fossplant.songrec"
    # Bambu Lab's own build; newer than nixpkgs and not compiled locally
    "com.bambulab.BambuStudio"
  ];

  services.blueman.enable = true;

  services.displayManager.ly.enable = true;
  services.displayManager.autoLogin = {
    enable = true;
    user = "lumentae";
  };

  security.rtkit.enable = true;

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  hardware.bluetooth.settings.General.Experimental = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  system.stateVersion = "25.11";
}

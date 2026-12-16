{ config, pkgs, inputs, ... }:

let
  hyprcapture = pkgs.callPackage "${inputs.hyprcapture}/nix/package.nix" {
    src = inputs.hyprcapture;
  };

  ghidra = pkgs.symlinkJoin {
    name = "ghidra-bin-${pkgs.ghidra-bin.version}";
    paths = [ pkgs.ghidra-bin ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for f in ghidra ghidra-analyzeHeadless; do
        rm "$out/bin/$f"
        makeWrapper "${pkgs.ghidra-bin}/bin/$f" "$out/bin/$f" \
          --set GHIDRA_MCP_ALLOW_SCRIPTS 1
      done
    '';
  };
in
{
  nixpkgs.config.allowUnfree = true;

  home.username = "lumentae";
  home.homeDirectory = "/home/lumentae";

  home.stateVersion = "25.11";

  imports = [
    inputs.zen-browser.homeModules.twilight
    inputs.spicetify-nix.homeManagerModules.default
    inputs.nixcord.homeModules.nixcord
    ./ardia
  ];

  programs.nixcord = {
    enable = true;
    discord.equicord.enable = true;
    equicordConfig = builtins.fromJSON (builtins.readFile ./equicord-settings.json);
  };

  programs.zen-browser = {
    enable = true;
    setAsDefaultBrowser = true;
  };

  programs.nh = {
    enable = true;
    clean.enable = true;
  };

  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "lumentae";
        email = "me@lumentae.dev";
      };
    };
  };

  programs.spicetify =
    let
      spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      enable = true;
      spotifyPackage = pkgs.spotify.overrideAttrs (old: {
        postFixup = (old.postFixup or "") + ''
          wrapProgramShell $out/share/spotify/spotify \
            --add-flags "--disable-accelerated-video-decode"
        '';
      });
      enabledExtensions = with spicePkgs.extensions; [
        hidePodcasts
        shuffle
        spicy-lyrics
        {
          # Imaged Folders v2: local build of the maintained imaged-folders fork
          src = ./spicetify;
          name = "imaged-folders.js";
        }
      ];
    };

  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gtk
    ];
    config = {
      hyprland = {
        default = [ "hyprland" "gtk" ];
      };
    };
  };

  # Without user-dirs.dirs, Flatpak's xdg-download permission resolves to
  # nothing, so sandboxed apps (Ardia) have no Downloads folder to save to.
  # Only folders that exist; the rest stay unset rather than get created.
  xdg.userDirs = {
    enable = true;
    createDirectories = false;
    setSessionVariables = false;
    desktop = "${config.home.homeDirectory}/Desktop";
    documents = "${config.home.homeDirectory}/Documents";
    download = "${config.home.homeDirectory}/Downloads";
    music = "${config.home.homeDirectory}/Music";
    pictures = "${config.home.homeDirectory}/Pictures";
    publicShare = null;
    templates = null;
    videos = null;
  };
  # Written by hand first, so the fix applied before the next rebuild
  xdg.configFile."user-dirs.dirs".force = true;

  programs.home-manager.enable = true;

  home.packages = with pkgs; [
    hyprcapture # hyprcapture-shot for scripts
    bibata-cursors
    cascadia-code
    (code-cursor.override { commandLineArgs = "--ozone-platform=wayland --disable-features=WaylandFractionalScaleV1 --classic"; })
    claude-code
    (callPackage ../../pkgs/claude-desktop/package.nix { })
    (callPackage ../../pkgs/sf-pro/package.nix { })
    cava
    cliphist
    eza
    easyeffects
    fastfetch
    hyprpicker
    hyprlock
    kitty
    iperf
    libnotify
    mako
    neovim
    playerctl
    pnpm
    starship
    unzip
    uv
    wayland
    wayland-utils
    wl-clipboard
    vicinae
    vlc
    quickshell
    zip
    material-symbols
    quickshell
    zenity
    kdePackages.gwenview
    python3
    awww
    matugen
    pavucontrol
    alsa-utils
    nodejs
    ghidra # ghidra-bin with GHIDRA_MCP_ALLOW_SCRIPTS=1, see the let block
    openjdk25
    moonlight-qt
    gamescope
    qbittorrent
    ffmpeg
    yt-dlp
    bs-manager
    pinta
  ];

  # Loaded by .config/hypr/hyprland/plugins.lua. HyprCapture (screenshots,
  # see binds.lua) is built from its own nix/package.nix but against this
  # Hyprland, so the two always match.
  xdg.dataFile."hyprland/plugins/libhyprcapture.so".source =
    "${hyprcapture}/lib/libhyprcapture.so";

  # Loaded by .config/hypr/hyprland/plugins.lua; a fixed path so the Lua
  # config doesn't need the store path
  xdg.dataFile."hyprland/plugins/libno-suspend.so".source =
    "${pkgs.callPackage ../../pkgs/hyprland-no-suspend/package.nix { }}/lib/libno-suspend.so";

  fonts.fontconfig.enable = true;

  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Classic";
    size = 22;
    package = pkgs.bibata-cursors;
    gtk.enable = true;
    x11.enable = true;
  };

  home.file = builtins.listToAttrs (
    builtins.map (name: {
      name = ".config/${name}";
      value = {
        source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dots/.config/${name}";
        force = true;
      };
    }) [
      "aconfmgr"
      "cava"
      "fastfetch"
      "fish"
      "hypr"
      "kitty"
      "mako"
      "matugen"
      "nvim"
      "quickshell"
    ]
  );
}

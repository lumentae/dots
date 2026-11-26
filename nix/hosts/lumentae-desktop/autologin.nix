{ ... }:

{
  # Skip the ly login prompt and start Hyprland straight away on boot.
  services.displayManager.autoLogin = {
    enable = true;
    user = "lumentae";
  };
  services.displayManager.defaultSession = "hyprland";
}

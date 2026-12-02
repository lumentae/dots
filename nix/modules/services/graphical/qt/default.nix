{ config, pkgs, ... }:

{
  qt = {
    enable = true;
    platformTheme = "kde";
    # No QT_STYLE_OVERRIDE: the KDE platform theme then takes the widget style
    # from kdeglobals (Darkly, set by the matugen template)
    style = null;
  };
}
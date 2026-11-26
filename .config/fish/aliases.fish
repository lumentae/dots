alias ls 'eza --icons -lag'
alias clear "printf '\033[2J\033[3J\033[1;1H'"
alias nr 'sudo nixos-rebuild switch --flake path:/home/lumentae/dots/nix#lumentae-desktop --impure && nohup vicinae server --replace > /dev/null 2>&1 &; echo'
alias rw "sudo bootctl set-oneshot auto-windows && reboot"

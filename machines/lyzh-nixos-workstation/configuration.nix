# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, lib, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.auto-optimise-store = true;
  # MirrorZ 302 聚合源优先，NixOS 会自动在末尾追加 https://cache.nixos.org/ 兜底
  nix.settings.substituters = [
    "https://mirrors.cernet.edu.cn/nix-channels/store"
  ];
  nix.settings.trusted-substituters = [
    "https://mirrors.cernet.edu.cn/nix-channels/store"
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.kernelPackages = pkgs.linuxPackages_6_18;
  boot.supportedFilesystems = [ "btrfs" ];
  boot.kernelModules = [ "tun" "tcp_bbr" ];
  boot.blacklistedKernelModules = [ "nouveau" ];
  boot.kernelParams = [
    "intel_pstate=active"
    "threadirqs"
    "usbcore.autosuspend=-1"
    "nvidia-drm.modeset=1"
    "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
  ];
  boot.kernel.sysctl = {
    "net.core.default_qdisc" = "fq"; # Match BBR pacing (cake conflicts with BBR).
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.core.rmem_max" = 16777216;
    "net.core.wmem_max" = 16777216;
    "net.ipv4.tcp_rmem" = "4096 131072 33554432";
    "net.ipv4.tcp_wmem" = "4096 131072 16777216";
    "net.ipv4.tcp_mtu_probing" = 1;
  };

  networking.hostName = "lyzh-nixos-workstation"; # Define your hostname.
  #networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;
  networking.wireguard.enable = true;

  # Set your time zone.
  time.timeZone = "Asia/Shanghai";

  # Select internationalisation properties.
  i18n.defaultLocale = "zh_CN.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "zh_CN.UTF-8";
    LC_IDENTIFICATION = "zh_CN.UTF-8";
    LC_MEASUREMENT = "zh_CN.UTF-8";
    LC_MONETARY = "zh_CN.UTF-8";
    LC_NAME = "zh_CN.UTF-8";
    LC_NUMERIC = "zh_CN.UTF-8";
    LC_PAPER = "zh_CN.UTF-8";
    LC_TELEPHONE = "zh_CN.UTF-8";
    LC_TIME = "zh_CN.UTF-8";
  };
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.addons = with pkgs; [
      fcitx5-rime
      qt6Packages.fcitx5-chinese-addons
      qt6Packages.fcitx5-configtool
      fcitx5-gtk
    ];
  };

  powerManagement.enable = true;
  # powerManagement.powertop.enable = true;

  hardware.nvidia.open = true;
  hardware.nvidia.modesetting.enable = true;
  hardware.nvidia.nvidiaSettings = true;
  hardware.nvidia.powerManagement.enable = true;
  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.stable;
  hardware.graphics.enable = true;
  hardware.graphics.enable32Bit = true;
  hardware.graphics.extraPackages = with pkgs; [ intel-media-driver libva-vdpau-driver libvdpau-va-gl intel-compute-runtime];
  hardware.enableAllFirmware = true;
  hardware.enableRedistributableFirmware = true;
  hardware.bluetooth.enable = true;
  hardware.xpadneo.enable = true;
  #hardware.steam-hardware.enable = true;

  services.scx.enable = true;
  services.scx.scheduler = "scx_lavd";
  services.scx.extraArgs = [ "--autopower" ];
  # services.scx.scheduler = "scx_rusty";
  services.power-profiles-daemon.enable = true;
  # services.auto-cpufreq.enable = true;
  # services.auto-cpufreq.settings = {
  #   battery = { governor = "powersave"; energy_performance_preference = "power"; turbo = "never"; };
  #   charger = { governor = "performance"; energy_performance_preference = "performance"; turbo = "always"; };
  # };

  services.fwupd.enable = true;

  # Enable the X11 windowing system.
  # You can disable this if you're only using the Wayland session.
  services.xserver.enable = true;
  services.xserver.videoDrivers = [ "nvidia" "modesetting" ];
  # Enable the KDE Plasma Desktop Environment.
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "cn";
    variant = "";
  };

  services.xrdp.enable = true;
  services.xrdp.port = 3390; # Keep xrdp as fallback; reserve 3389 for Plasma 6 native KRdp.
  services.xrdp.defaultWindowManager = "startplasma-x11";

  # Moonlight/Sunshine host for low-latency remote desktop streaming.
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = false; # Restrict Sunshine to LAN/Tailscale via networking.firewall.
  };

  # Independent TigerVNC + XFCE fallback session on :10 (TCP 5900), isolated from Plasma 6 Wayland.
  # Requires /home/lyzh/.vnc/passwd (created manually with vncpasswd; never committed to Git).
  systemd.services.tigervnc-fallback = let
    xfcePackages = with pkgs; [
      xfce4-session
      xfwm4
      xfce4-panel
      xfce4-appfinder
      garcon # Provides etc/xdg/menus/xfce-applications.menu.
      xfdesktop
      xfce4-terminal
      xfconf
      xfce4-settings
      thunar
    ];
    xfceDataDirs = lib.makeSearchPath "share" (xfcePackages ++ [ pkgs.dbus ]);
    xfceConfigDirs = lib.makeSearchPath "etc/xdg" xfcePackages;
    startScript = pkgs.writeShellScript "tigervnc-fallback-start" ''
      set -euo pipefail

      unset WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS XDG_SESSION_ID SESSION_MANAGER XAUTHORITY

      runtime_dir="$(mktemp -d /tmp/tigervnc-fallback-runtime.XXXXXX)"
      chmod 0700 "$runtime_dir"

      xvnc_pid=""
      xfce_pid=""
      cleanup() {
        if [ -n "$xfce_pid" ] && kill -0 "$xfce_pid" 2>/dev/null; then
          kill "$xfce_pid" 2>/dev/null || true
        fi
        if [ -n "$xvnc_pid" ] && kill -0 "$xvnc_pid" 2>/dev/null; then
          kill "$xvnc_pid" 2>/dev/null || true
        fi
        wait 2>/dev/null || true
        rm -rf "$runtime_dir"
      }
      trap cleanup EXIT INT TERM

      Xvnc :10 \
        -geometry 1920x1080 \
        -depth 24 \
        -rfbport 5900 \
        -localhost no \
        -SecurityTypes VncAuth \
        -PasswordFile /home/lyzh/.vnc/passwd \
        -AcceptSetDesktopSize=1 \
        -AlwaysShared \
        -desktop "lyzh-nixos-workstation-fallback" &
      xvnc_pid=$!

      for _ in $(seq 1 50); do
        if [ -S /tmp/.X11-unix/X10 ]; then
          break
        fi
        if ! kill -0 "$xvnc_pid" 2>/dev/null; then
          echo "Xvnc exited before display :10 became ready" >&2
          exit 1
        fi
        sleep 0.2
      done

      if [ ! -S /tmp/.X11-unix/X10 ]; then
        echo "Timed out waiting for /tmp/.X11-unix/X10" >&2
        exit 1
      fi

      export HOME=/home/lyzh
      export USER=lyzh
      export LOGNAME=lyzh
      export DISPLAY=:10
      export XDG_RUNTIME_DIR="$runtime_dir"
      export XDG_SESSION_TYPE=x11
      export XDG_CURRENT_DESKTOP=XFCE
      export DESKTOP_SESSION=xfce
      export XDG_DATA_DIRS="/home/lyzh/.local/share:/home/lyzh/.nix-profile/share:/etc/profiles/per-user/lyzh/share:/nix/var/nix/profiles/default/share:/run/current-system/sw/share:${xfceDataDirs}"
      export XDG_CONFIG_DIRS="/etc/xdg:/run/current-system/sw/etc/xdg:${xfceConfigDirs}"
      export PATH="/home/lyzh/.local/bin:/home/lyzh/.nix-profile/bin:/etc/profiles/per-user/lyzh/bin:/run/wrappers/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:$PATH"

      dbus-run-session -- startxfce4 &
      xfce_pid=$!

      wait -n "$xvnc_pid" "$xfce_pid"
    '';
  in {
    description = "TigerVNC Fallback Desktop (XFCE on :10, port 5900)";
    after = [ "network-online.target" "tailscaled.service" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    unitConfig = {
      ConditionPathExists = "/home/lyzh/.vnc/passwd";
    };
    path = (with pkgs; [
      tigervnc
      dbus
      coreutils
      xauth
      xrdb
      xsetroot
    ]) ++ xfcePackages;
    serviceConfig = {
      Type = "simple";
      User = "lyzh";
      Group = "users";
      ExecStart = startScript;
      Restart = "on-failure";
      RestartSec = 5;
      KillMode = "control-group";
      TimeoutStopSec = 15;
    };
  };

  # RustDesk host daemon for live-screen remote assistance (supports direct Tailscale IP access).
  systemd.services.rustdesk = {
    description = "RustDesk Remote Desktop Service";
    after = [ "network-online.target" "systemd-user-sessions.service" "display-manager.service" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    path = with pkgs; [
      rustdesk-flutter
      coreutils
      procps
      systemd
      shadow
      xhost
      which
      bash
      "/run/wrappers"
    ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.rustdesk-flutter}/bin/rustdesk --service";
      Restart = "always";
      RestartSec = 5;
      KillMode = "mixed";
      TimeoutStopSec = 30;
      User = "root";
      LimitNOFILE = 100000;
    };
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;
  security.sudo-rs.enable = true;

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    wqy_zenhei
    wqy_microhei
    corefonts
    sarasa-gothic  #更纱黑体
    source-code-pro
    hack-font
    fira-code
    nerd-fonts.fira-code
    jetbrains-mono
  ];

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.lyzh = {
    isNormalUser = true;
    description = "lyzh";
    extraGroups = [ "networkmanager" "wheel" ];
    shell = pkgs.zsh;
    # packages = with pkgs; [];
  };

  users.users.liuchun = {
    isNormalUser = true;
    description = "Liu Chun (Oilfield CAx)";
    extraGroups = [ "networkmanager" "video" "render" ];
    shell = pkgs.zsh;
    autoSubUidGidRange = true;
    initialHashedPassword = "$6$rounds=656000$TTDStREa1TUgYe.F$CDT1.M9j9ROqtRXA87X1l.6TsNnJGFp6ihYgMx9C8GnsB0lSDNr//A192FLB5OEAa66ILwBWrqm7OXmsIgRSX0";
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    btrfs-progs
    powertop

    intel-gpu-tools

    vim
    nano
    wget
    curl
    git
    zsh
    nodejs
    vscode
    #code-server

    tailscale
    #v2raya
    firefox

    tigervnc
    rustdesk-flutter
    samba

    lutris
    dxvk
    vkd3d-proton
  ];

  environment.sessionVariables.NIXOS_OZONE_WL = "1";
  environment.sessionVariables = {
    GTK_IM_MODULE = "fcitx";
    QT_IM_MODULE = "fcitx";
    XMODIFIERS = "@im=fcitx"; # 兼容 XWayland 应用
    INPUT_METHOD = "fcitx";
    SDL_IM_MODULE = "fcitx"; # 兼容 SDL 应用 (比如一些游戏)
  };
  environment.variables = {
  #  TERMINAL = "kitty";
    RUSTUP_HOME = "\${HOME}/.rustup";
    CARGO_HOME = "\${HOME}/.cargo";
    CC = "clang";
    CXX = "clang++";

    GTK_IM_MODULE = "fcitx";
    QT_IM_MODULE = "fcitx";
    XMODIFIERS = "@im=fcitx";
    INPUT_METHOD = "fcitx";
    SDL_IM_MODULE = "fcitx";
    GLFW_IM_MODULE = "ibus";
  };

  # services.blueman.enable = true;
  # services.cloudflare-warp.enable = true;
  services.tailscale.enable = true;
  services.tailscale.openFirewall = true;
  services.v2raya.enable = true;
  services.mihomo = {
    enable = true;
    tunMode = true;
    configFile = "/etc/mihomo/config.yaml";
    webui = pkgs.metacubexd;
  };
  systemd.services.mihomo.serviceConfig.DeviceAllow = lib.mkForce [ "/dev/net/tun rw" ];

  programs.clash-verge = {
    enable = true;
    serviceMode = true;
    tunMode = true;
    package = pkgs.clash-verge-rev;
  };

  programs.zsh.enable = true;
  programs.partition-manager.enable = true;
  programs.kdeconnect.enable = true;
  programs.thunar.enable = true;
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = false; # Restrict Steam Remote Play to LAN/Tailscale.
    dedicatedServer.openFirewall = false; # Avoid exposing 27015 on public IPv6.
    gamescopeSession.enable = true;
  };
  programs.gamemode.enable = true;
  programs.nix-ld.enable = true;

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  services.openssh.enable = true;
  services.openssh.openFirewall = false; # Allow SSH only on LAN/Tailscale.

  services.nix-serve = {
    enable = true;
    openFirewall = false; # Allow nix-serve only on LAN/Tailscale.
    secretKeyFile = "/etc/nix/cache-keys/secret.key";
    # port = 5000;
  };

  services.samba = {
    enable = true;
    nmbd.enable = true;
    settings = {
      public = {
        browseable = "yes";
        comment = "Public samba share.";
        path = "/home/lyzh/Documents";
        "guest ok" = "yes";
        "read only" = "yes";
      };
    };
  };


  # Non-destructive automount for the idle 2TB Btrfs drive.
  fileSystems."/srv/anna" = {
    device = "/dev/disk/by-uuid/5bca1420-0c55-406d-81cb-9dbce23ce34b";
    fsType = "btrfs";
    options = [ "noatime" "nofail" "x-systemd.device-timeout=5s" ];
  };

  # PeerBanHelper handles anti-leech filtering for the seeding service.
  services.qbittorrent = {
    enable = true;
    package = pkgs.qbittorrent-nox;
    user = "lyzh";
    group = "users";
    webuiPort = 8080;
    torrentingPort = 51413;
    openFirewall = false;
    extraArgs = [ "--confirm-legal-notice" ];
    serverConfig = {
      Application.MemoryWorkingSetLimit = 2048; # MiB
      LegalNotice.Accepted = true;
      Preferences.WebUI = {
        Address = "0.0.0.0";
        Port = 8080;
      };
      BitTorrent.Session = {
        Interface = "";
        InterfaceName = "";
        Port = 51413;
        DefaultSavePath = "/srv/anna/anna-torrents";
        TempPath = "/srv/anna/anna-torrents/.incomplete";
        TempPathEnabled = true;
        DHTEnabled = true;
        PeXEnabled = true;
        LSDEnabled = true;
        Encryption = 0; # 0 = Prefer encryption, 1 = Force, 2 = Disable
        DiskIOType = "Posix";
        DiskIOReadMode = "EnableOSCache";
        DiskIOWriteMode = "EnableOSCache";
        AsyncIOThreadsCount = 4;
        FilePoolSize = 100;
        CheckingMemUsageSize = 64; # MiB
        QueueingSystemEnabled = false;
        MaxConnections = 1200;
        MaxConnectionsPerTorrent = 25;
        MaxUploads = 40;
        MaxUploadsPerTorrent = 8;
        Preallocation = false;
        GlobalMaxRatio = -1;
        GlobalMaxSeedingMinutes = -1;
        GlobalMaxInactiveSeedingMinutes = -1;
        GlobalUPSpeedLimit = 2048; # KiB/s
        GlobalDLSpeedLimit = 0; # 0 = unlimited
        uTPRateLimited = true;
      };
    };
  };

  # Guard against writing to rootfs if /srv/anna is unmounted, and merge serverConfig
  # non-destructively so WebUI password changes persist across restarts.
  systemd.services.qbittorrent = let
    cfg = config.services.qbittorrent;
    confPath = "${lib.removeSuffix "/" (toString cfg.profileDir)}/qBittorrent/config/qBittorrent.conf";
    flattenIni = sections: lib.concatLists (
      lib.mapAttrsToList (
        section: attrs:
        let
          formatVal = v:
            if builtins.isBool v then (if v then "true" else "false")
            else lib.replaceStrings [ "\n" ] [ "\\n" ] (toString v);
          entries = lib.collect (x: x ? key) (
            lib.mapAttrsRecursive (
              path: value: {
                inherit section;
                key = lib.concatStringsSep "\\" path;
                value = formatVal value;
              }
            ) attrs
          );
        in
        entries
      ) sections
    );
    desiredJson = pkgs.writeText "qbittorrent-declarative-keys.json" (builtins.toJSON (flattenIni cfg.serverConfig));
    prepareAnnaDirs = pkgs.writeShellScript "qbittorrent-prepare-anna" ''
      set -euo pipefail
      ${pkgs.util-linux}/bin/mountpoint -q /srv/anna
      ${pkgs.coreutils}/bin/mkdir -p /srv/anna/anna-torrents /srv/anna/anna-torrents/.incomplete
      ${pkgs.e2fsprogs}/bin/chattr +C /srv/anna/anna-torrents /srv/anna/anna-torrents/.incomplete || true
      ${pkgs.coreutils}/bin/chown lyzh:users /srv/anna/anna-torrents /srv/anna/anna-torrents/.incomplete
    '';
    mergeConfig = pkgs.writeShellScript "qbittorrent-merge-config" ''
      set -euo pipefail
      ${pkgs.python3}/bin/python3 - "${desiredJson}" "${confPath}" <<'PY'
      import json
      import os
      import sys
      import tempfile

      desired_path, conf_path = sys.argv[1], sys.argv[2]
      with open(desired_path, "r", encoding="utf-8") as f:
          desired_items = json.load(f)

      desired = {}
      for item in desired_items:
          desired.setdefault(item["section"], {})[item["key"]] = item["value"]

      os.makedirs(os.path.dirname(conf_path), exist_ok=True)
      lines = []
      if os.path.exists(conf_path):
          with open(conf_path, "r", encoding="utf-8") as f:
              lines = f.read().splitlines()

      sections_order = []
      sections_lines = {}
      preamble = []
      current = None

      for line in lines:
          stripped = line.strip()
          if stripped.startswith("[") and stripped.endswith("]") and len(stripped) > 2:
              current = stripped[1:-1]
              if current not in sections_lines:
                  sections_order.append(current)
                  sections_lines[current] = []
          elif current is None:
              preamble.append(line)
          else:
              sections_lines[current].append(line)

      for section, kv in desired.items():
          if section not in sections_lines:
              sections_order.append(section)
              sections_lines[section] = []
          existing = sections_lines[section]
          remaining = dict(kv)
          updated = []
          for line in existing:
              if "=" in line and not line.lstrip().startswith(("#", ";")):
                  k = line.split("=", 1)[0]
                  if k in remaining:
                      updated.append(f"{k}={remaining.pop(k)}")
                      continue
              updated.append(line)
          for k, v in remaining.items():
              updated.append(f"{k}={v}")
          sections_lines[section] = updated

      out = []
      if preamble:
          out.extend(preamble)
      for section in sections_order:
          if out and out[-1] != "":
              out.append("")
          out.append(f"[{section}]")
          out.extend(sections_lines[section])
      content = "\n".join(out).rstrip("\n") + "\n"

      fd, tmp_path = tempfile.mkstemp(prefix=".qBittorrent.conf.", dir=os.path.dirname(conf_path))
      try:
          with os.fdopen(fd, "w", encoding="utf-8") as f:
              f.write(content)
          os.chmod(tmp_path, 0o600)
          os.replace(tmp_path, conf_path)
      except Exception:
          if os.path.exists(tmp_path):
              os.unlink(tmp_path)
          raise
      PY
    '';
  in {
    unitConfig.RequiresMountsFor = [ "/srv/anna" ];
    after = [ "network-online.target" ];
    environment.MALLOC_ARENA_MAX = "2";
    serviceConfig.TimeoutStopSec = lib.mkForce "30s";
    serviceConfig.Restart = lib.mkForce "on-failure";
    serviceConfig.RestartSec = "5s";
    serviceConfig.ExecStartPre = lib.mkForce [
      "+${prepareAnnaDirs}"
      "${mergeConfig}"
    ];
  };

  virtualisation.oci-containers = {
    backend = "podman";
    containers.peerbanhelper = {
      image = "ghcr.io/pbh-btn/peerbanhelper:latest";
      autoStart = true;
      volumes = [ "/var/lib/peerbanhelper:/app/data" ];
      extraOptions = [ "--network=host" ];
      environment = {
        TZ = "Asia/Shanghai";
        # The image invokes java directly without expanding JAVA_OPTS.
        JAVA_TOOL_OPTIONS = "-Xmx512m";
      };
    };
  };
  systemd.tmpfiles.rules = [ "d /var/lib/peerbanhelper 0750 root root -" ];
  systemd.services.podman-peerbanhelper = {
    after = [ "network-online.target" "qbittorrent.service" ];
    wants = [ "network-online.target" ];
  };

  # Firewall hardening: minimal public exposure (BT only) + full Tailscale + LAN allowlist.
  # Keep default iptables backend (compatible with podman0/Tailscale/WireGuard).
  networking.firewall = let
    lanSubnets = [ "192.168.31.0/24" "192.168.1.0/24" ];
    lanTcpGroups = [
      "22,139,445,1714:1764,3389,3390,5000,5900,8080,9898" # SSH, Samba, KDE Connect, KRdp/xrdp, nix-serve, VNC, qBittorrent and PBH WebUIs
      "21118,21119,27036:27037,47984,47989,47990,48010" # RustDesk, Steam Remote Play, Sunshine
    ];
    lanUdpPorts = "137:138,1714:1764,21119,27031:27036,47998:48000,48002,48010"; # Samba, KDE Connect, RustDesk, Steam, Sunshine
    mkLanRules = action: cidr:
      let
        tcpRules = map (g: "iptables ${action} nixos-fw -s ${cidr} -p tcp -m multiport --dports ${g} -j nixos-fw-accept${lib.optionalString (action == "-D") " 2>/dev/null || true"}") lanTcpGroups;
        udpRule = "iptables ${action} nixos-fw -s ${cidr} -p udp -m multiport --dports ${lanUdpPorts} -j nixos-fw-accept${lib.optionalString (action == "-D") " 2>/dev/null || true"}";
      in
      lib.concatStringsSep "\n" (tcpRules ++ [ udpRule ]);
  in {
    enable = true;
    checkReversePath = "loose"; # Required for Tailscale.
    trustedInterfaces = [ "tailscale0" ];
    allowedTCPPorts = [ 51413 ];
    allowedUDPPorts = [ 51413 ];
    # Restrict KDE Connect to the LAN rules and trusted tailscale0.
    allowedTCPPortRanges = lib.mkForce [ ];
    allowedUDPPortRanges = lib.mkForce [ ];
    extraCommands = lib.concatMapStringsSep "\n" (mkLanRules "-A") lanSubnets;
    extraStopCommands = lib.concatMapStringsSep "\n" (mkLanRules "-D") lanSubnets;
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.11"; # Did you read the comment?

  home-manager.backupFileExtension = "backup";
}

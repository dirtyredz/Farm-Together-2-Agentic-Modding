# The build-host rig contract: one place for every host/account/path/task name the rig scripts share.
# build-host-side scripts read it via rig.ps1 (Import-Rig); deploy.ps1 copies it next to the build-host-side
# scripts, which read the same file with Import-PowerShellDataFile. Data only - no code.
@{
  HostName      = 'build-host'              # ssh alias of build-host
  HostAddress   = 'localhost'    # LAN address (RDP target, cmdkey)
  ComputerName  = 'build-host'              # Windows computer name (build-host\maintainer)
  RemoteRoot    = 'G:\farm-together-2-ci'   # deploy target on build-host (flat; scripts find each other via $PSScriptRoot)
  GameDir       = 'G:\SteamLibrary\steamapps\common\Farm Together 2'
  DavidUser     = 'maintainer'            # owner/test account that takes the console
  CiUser        = 'cd-ci'            # GitHub runner CI account (protected; only ever tscon'd / tsdiscon'd)
  Tasks         = @{
    Handback    = 'FT2 Console Handback'   # event 24: maintainer disconnected -> console back to cd-ci
    ToDavid     = 'FT2 Console To maintainer'
    ToCdCi      = 'FT2 Console To CdCi'
    PrepRdp     = 'FT2 Console Prep RDP'   # event 261: RDP arrived -> disconnect cd-ci
    RdpWatcher  = 'FT2 RDP Watcher'        # boot-time SYSTEM loop
    GameSession = 'FT2 Game Session'       # the transient FT2 operation task (game test OR Vortex install); registered per run by console-session.ps1, one at a time
  }
}

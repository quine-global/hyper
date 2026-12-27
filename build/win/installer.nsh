!macro customInstall
  WriteRegStr HKCU "Software\Classes\Directory\Background\shell\Chatty" "" "Open &Chatty here"
  WriteRegStr HKCU "Software\Classes\Directory\Background\shell\Chatty" "Icon" `"$appExe"`
  WriteRegStr HKCU "Software\Classes\Directory\Background\shell\Chatty\command" "" `"$appExe" "%V"`

  WriteRegStr HKCU "Software\Classes\Directory\shell\Chatty" "" "Open &Chatty here"
  WriteRegStr HKCU "Software\Classes\Directory\shell\Chatty" "Icon" `"$appExe"`
  WriteRegStr HKCU "Software\Classes\Directory\shell\Chatty\command" "" `"$appExe" "%V"`

  WriteRegStr HKCU "Software\Classes\Drive\shell\Chatty" "" "Open &Chatty here"
  WriteRegStr HKCU "Software\Classes\Drive\shell\Chatty" "Icon" `"$appExe"`
  WriteRegStr HKCU "Software\Classes\Drive\shell\Chatty\command" "" `"$appExe" "%V"`
!macroend

!macro customUnInstall
  DeleteRegKey HKCU "Software\Classes\Directory\Background\shell\Chatty"
  DeleteRegKey HKCU "Software\Classes\Directory\shell\Chatty"
  DeleteRegKey HKCU "Software\Classes\Drive\shell\Chatty"
!macroend

!macro customInstallMode
  StrCpy $isForceCurrentInstall "1"
!macroend

!macro customInit
  ; electron-builder's ARM64-only installer silently installs nothing on non-ARM64 machines
  !ifdef APP_ARM64
    !ifndef APP_64
      ${IfNot} ${IsNativeARM64}
        MessageBox MB_OK|MB_ICONSTOP "This installer is for ARM64 versions of Windows only. Please download the standard Chatty installer instead." /SD IDOK
        SetErrorLevel 1
        Quit
      ${EndIf}
    !endif
  !endif

!macroend

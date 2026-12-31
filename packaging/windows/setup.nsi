Unicode true
RequestExecutionLevel user
!include "MUI2.nsh"
!include "x64.nsh"
Name "Layercake"
OutFile "Layercake-${VERSION}-x64-setup.exe"
InstallDir "$LOCALAPPDATA\Programs\Layercake"
SetCompressor /SOLID lzma
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ing.ovenl.layercake"
!define MUI_ICON "icon.ico"
!define MUI_UNICON "icon.ico"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "installer-license.txt"
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "$(DesktopLabel)"
!define MUI_FINISHPAGE_RUN_FUNCTION AddDesktopShortcut
!insertmacro MUI_PAGE_FINISH
!define MUI_UNCONFIRMPAGE
UninstPage custom un.ConfirmRemoval un.ReadRemoval
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Russian"
LangString DesktopLabel ${LANG_ENGLISH} "Add a shortcut to the desktop"
LangString DesktopLabel ${LANG_RUSSIAN} "Добавить ярлык на рабочий стол"

LangString DeleteDataWarning ${LANG_ENGLISH} "This deletes Layercake’s cached assets, fonts and audio analysis. Projects, source files and exports saved elsewhere are kept."
LangString DeleteDataWarning ${LANG_RUSSIAN} "Будут удалены кешированные ресурсы, шрифты и результаты анализа звука. Проекты, исходные файлы и экспортированные видео в других папках сохранятся."
!macro AppDataFolders
  ; The cache parent is shared. Never follow a redirected directory here.
  StrCmp $LOCALAPPDATA "" failed
  StrCpy $0 "$LOCALAPPDATA\cache"
  System::Call 'kernel32::GetFileAttributesW(w r0) i.r1'
  ${If} $1 != -1
  ${AndIf} $1 & 0x400
    Goto failed
  ${EndIf}
  !insertmacro DeleteAppFolder "$LOCALAPPDATA" "cache\ing.ovenl.layercake"
!macroend
!include "uninstall-data.nsh"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "Layercake requires 64-bit Windows." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

!macro RemoveDesktopShortcut
  ${If} ${FileExists} "$DESKTOP\Layercake.lnk"
    ReadRegStr $2 HKCU "${UNINSTALL_KEY}" "DesktopShortcutTime"
    GetFileTime "$DESKTOP\Layercake.lnk" $0 $1
    ${If} $2 == "$0.$1"
      Delete "$DESKTOP\Layercake.lnk"
    ${EndIf}
  ${EndIf}
!macroend

# The distribution with a separate shader compiler and resource archive
# included a file-by-file removal list in its uninstaller. Only invoke that
# uninstaller for a registered in-place upgrade of the same application.
# Its silent mode leaves application data and user-created files intact.
Function UpgradeRuntime
  ReadRegStr $0 HKCU "${UNINSTALL_KEY}" "InstallLocation"
  ${If} $0 != "$INSTDIR"
  ${OrIfNot} ${FileExists} "$INSTDIR\layercake.rcc"
  ${OrIfNot} ${FileExists} "$INSTDIR\qsb.exe"
  ${OrIfNot} ${FileExists} "$INSTDIR\layercake-render-worker.exe"
    Return
  ${EndIf}
  ReadRegStr $0 HKCU "${UNINSTALL_KEY}" "Publisher"
  ReadRegStr $1 HKCU "${UNINSTALL_KEY}" "DisplayName"
  ReadRegStr $2 HKCU "${UNINSTALL_KEY}" "UninstallString"
  ${If} $0 != "Ovenling"
  ${OrIf} $1 != "Layercake"
  ${OrIf} $2 != '"$INSTDIR\Uninstall.exe"'
  ${OrIfNot} ${FileExists} "$INSTDIR\Uninstall.exe"
    Goto checkUpgrade
  ${EndIf}
  System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR") i.r0'
  System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR\Uninstall.exe") i.r1'
  ${If} $0 & 0x400
  ${OrIf} $1 & 0x400
    Goto checkUpgrade
  ${EndIf}
  ClearErrors
  ExecWait '"$INSTDIR\Uninstall.exe" /S _?=$INSTDIR' $0
  IfErrors checkUpgrade
  ${If} $0 == 0
  ${AndIfNot} ${FileExists} "$INSTDIR\layercake.rcc"
  ${AndIfNot} ${FileExists} "$INSTDIR\qsb.exe"
    Return
  ${EndIf}
  checkUpgrade:
  MessageBox MB_ICONSTOP "Close Layercake and uninstall the previous version before installing this update." /SD IDOK
  SetErrorLevel 1
  Abort
FunctionEnd

Section "Layercake"
  SetShellVarContext current
  SetRegView 64
  Call UpgradeRuntime
  SetOutPath "$INSTDIR"
  # Retire the previous CLI bundle only on an in-place upgrade. Never sweep
  # a custom destination or remove files by wildcard.
  ReadRegStr $0 HKCU "${UNINSTALL_KEY}" "InstallLocation"
  # Older installers owned this exact archive. Do not follow a redirected
  # licenses directory or remove other source downloads on upgrade.
  ${If} $0 == "$INSTDIR"
  ${AndIf} ${FileExists} "$INSTDIR\Uninstall.exe"
  ${AndIf} ${FileExists} "$INSTDIR\licenses\FFmpeg-NOTICE.txt"
    System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR\licenses") i.r1'
    ${IfNot} $1 & 0x400
      System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR\licenses\ffmpeg") i.r1'
      ${IfNot} $1 & 0x400
        Delete "$INSTDIR\licenses\ffmpeg\ffmpeg-9.0.1.tar.xz"
      ${EndIf}
    ${EndIf}
  ${EndIf}
  ${If} $0 == "$INSTDIR"
  ${AndIf} ${FileExists} "$INSTDIR\Uninstall.exe"
  ${AndIf} ${FileExists} "$INSTDIR\ffmpeg.exe"
  ${AndIf} ${FileExists} "$INSTDIR\ffprobe.exe"
  ${AndIf} ${FileExists} "$INSTDIR\avdevice-63.dll"
    Delete "$INSTDIR\ffmpeg.exe"
    Delete "$INSTDIR\ffprobe.exe"
    Delete "$INSTDIR\avdevice-63.dll"
    Delete "$INSTDIR\libcaca-0.dll"
    Delete "$INSTDIR\libopenal-1.dll"
  ${EndIf}
  # The old Preview shipped its own playback and style plugins. Only remove
  # these known files from a registered installation of that client.
  ${If} $0 == "$INSTDIR"
  ${AndIf} ${FileExists} "$INSTDIR\Uninstall.exe"
  ${AndIf} ${FileExists} "$INSTDIR\layercake-preview.exe"
  ${AndIfNot} ${FileExists} "$INSTDIR\layercake-render-worker.exe"
  ${AndIf} ${FileExists} "$INSTDIR\Qt6Widgets.dll"
  ${AndIf} ${FileExists} "$INSTDIR\Qt6Multimedia.dll"
    Delete "$INSTDIR\Qt6Widgets.dll"
    Delete "$INSTDIR\Qt6Multimedia.dll"
    # Skip redirected plugin folders. RMDir only removes empty directories.
    System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR\plugins") i.r1'
    ${IfNot} $1 & 0x400
      System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR\plugins\multimedia") i.r1'
      ${IfNot} $1 & 0x400
        Delete "$INSTDIR\plugins\multimedia\ffmpegmediaplugin.dll"
        RMDir "$INSTDIR\plugins\multimedia"
      ${EndIf}
      System::Call 'kernel32::GetFileAttributesW(w "$INSTDIR\plugins\styles") i.r1'
      ${IfNot} $1 & 0x400
        Delete "$INSTDIR\plugins\styles\qmodernwindowsstyle.dll"
        RMDir "$INSTDIR\plugins\styles"
      ${EndIf}
    ${EndIf}
  ${EndIf}
  File /r "Layercake\*"
  File "icon.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Layercake.lnk" "$INSTDIR\layercake-preview.exe" "--choose-composition" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "Layercake"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "Ovenling"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
  !insertmacro RemoveDesktopShortcut
  ${If} ${Silent}
    Call AddDesktopShortcut
  ${EndIf}
SectionEnd

Function AddDesktopShortcut
  ${IfNot} ${FileExists} "$DESKTOP\Layercake.lnk"
    ClearErrors
    CreateShortcut "$DESKTOP\Layercake.lnk" "$INSTDIR\layercake-preview.exe" "--choose-composition" "$INSTDIR\icon.ico"
    ${IfNot} ${Errors}
      GetFileTime "$DESKTOP\Layercake.lnk" $0 $1
      WriteRegStr HKCU "${UNINSTALL_KEY}" "DesktopShortcutTime" "$0.$1"
    ${EndIf}
  ${EndIf}
FunctionEnd

Section "Uninstall"
  SetShellVarContext current
  SetRegView 64
  Call un.RemoveAppData
  Delete "$SMPROGRAMS\Layercake.lnk"
  !insertmacro RemoveDesktopShortcut
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
  !include "remove.nsh"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd

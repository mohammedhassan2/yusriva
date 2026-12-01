Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "WinVer.nsh"
!include "x64.nsh"

Name "Yusriva"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\Yusriva"
RequestExecutionLevel user
SetCompressor /SOLID lzma
VIProductVersion "${FILE_VERSION}"
VIAddVersionKey "ProductName" "Yusriva"
VIAddVersionKey "FileDescription" "Yusriva Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Yusriva contributors"

!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_FINISHPAGE_RUN "$INSTDIR\yusriva.exe"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Function .onInit
  SetShellVarContext current
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_OK|MB_ICONSTOP "Yusriva requires 64-bit Windows 10 or later."
    Abort
  ${EndIf}
  FindWindow $0 "FLUTTER_RUNNER_WIN32_WINDOW" "Yusriva"
  ${If} $0 != 0
    MessageBox MB_OK|MB_ICONEXCLAMATION "Close Yusriva before running setup."
    Abort
  ${EndIf}
FunctionEnd

Section "Yusriva (required)"
  SectionIn RO
  SetOutPath "$INSTDIR"
  File /r "${PAYLOAD}\*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\Yusriva"
  CreateShortCut "$SMPROGRAMS\Yusriva\Yusriva.lnk" "$INSTDIR\yusriva.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "DisplayName" "Yusriva"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "Publisher" "Yusriva contributors"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "DisplayIcon" "$INSTDIR\yusriva.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva" "NoRepair" 1
SectionEnd

Section /o "Desktop shortcut"
  CreateShortCut "$DESKTOP\Yusriva.lnk" "$INSTDIR\yusriva.exe"
SectionEnd

Function un.onInit
  SetShellVarContext current
  StrCmp "$INSTDIR" "$LOCALAPPDATA\Programs\Yusriva" safe
    MessageBox MB_OK|MB_ICONSTOP "Run Uninstall from the installed Yusriva folder."
    Abort
  safe:
FunctionEnd

Section "Uninstall"
  Delete "$DESKTOP\Yusriva.lnk"
  Delete "$SMPROGRAMS\Yusriva\Yusriva.lnk"
  RMDir "$SMPROGRAMS\Yusriva"
  !include "${REMOVALS}"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Yusriva"
SectionEnd


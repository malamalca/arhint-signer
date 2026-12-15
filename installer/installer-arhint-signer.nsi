; ArhintSigner Web Service Installer
; NSIS Script (build: makensis installer\installer-arhint-signer.nsi)

Unicode true

!define APP_NAME "ArhintSigner Web Service"
!define APP_SHORT_NAME "ArhintSignerWS"   ; also the Run value name used by src/include/autostart.h
!define APP_EXE "arhint-signer.exe"
!define APP_VERSION "1.0.0"
!define PUBLISHER "Arhint"
!define SERVICE_PORT "8082"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_SHORT_NAME}"
!define RUN_KEY "Software\Microsoft\Windows\CurrentVersion\Run"

; Include Modern UI
!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"

; General Settings
Name "${APP_NAME}"
OutFile "ArhintSigner-Setup.exe"
InstallDir "$PROGRAMFILES64\${APP_SHORT_NAME}"
InstallDirRegKey HKLM "Software\${APP_SHORT_NAME}" "Install_Dir"
RequestExecutionLevel admin
ManifestDPIAware true

; Interface Settings
!define MUI_ABORTWARNING
!define MUI_ICON "..\resources\icon\app-icon-48.ico"
!define MUI_UNICON "..\resources\icon\app-icon-48.ico"

; Component page description
!define MUI_COMPONENTSPAGE_TEXT_TOP "Choose installation options for ${APP_NAME}."

; Finish page: offer to start the service right away
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Start ${APP_NAME} now"
!define MUI_FINISHPAGE_RUN_FUNCTION LaunchApp

; Pages
!insertmacro MUI_PAGE_LICENSE "..\LICENSE.txt"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH

; Languages
!insertmacro MUI_LANGUAGE "English"

; Version Information
VIProductVersion "${APP_VERSION}.0"
VIAddVersionKey "ProductName" "${APP_NAME}"
VIAddVersionKey "CompanyName" "${PUBLISHER}"
VIAddVersionKey "FileDescription" "${APP_NAME} Installer"
VIAddVersionKey "FileVersion" "${APP_VERSION}"
VIAddVersionKey "LegalCopyright" "Copyright (C) 2025 ${PUBLISHER}"

;--------------------------------
; Helper Functions

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "${APP_NAME} requires 64-bit Windows."
    Abort
  ${EndIf}
  SetRegView 64
  Call CheckExistingInstall
FunctionEnd

; Offers to uninstall or update when the application is already installed.
; Older installers were 32-bit and wrote to the 32-bit registry view, so both views are checked.
Function CheckExistingInstall
  IfSilent done
  ReadRegStr $R0 HKLM "Software\${APP_SHORT_NAME}" "Install_Dir"
  ${If} $R0 == ""
    SetRegView 32
    ReadRegStr $R0 HKLM "Software\${APP_SHORT_NAME}" "Install_Dir"
    SetRegView 64
  ${EndIf}
  ${If} $R0 == ""
  ${OrIfNot} ${FileExists} "$R0\Uninstall.exe"
    Goto done
  ${EndIf}

  MessageBox MB_YESNOCANCEL|MB_ICONQUESTION "${APP_NAME} is already installed in:$\n$R0$\n$\n\
Yes$\tUninstall it$\n\
No$\tUpdate / reinstall it$\n\
Cancel$\tExit setup" IDYES uninstall IDNO update
  Abort

  update:
    StrCpy $INSTDIR $R0
    Goto done

  uninstall:
    ; _?= runs the uninstaller in place and waits for it; it then cannot delete itself, so do that here
    ExecWait '"$R0\Uninstall.exe" _?=$R0' $R1
    ${If} $R1 != 0
      MessageBox MB_OK|MB_ICONEXCLAMATION "Uninstall was cancelled or did not finish. Setup will exit."
      Abort
    ${EndIf}
    Delete "$R0\Uninstall.exe"
    RMDir "$R0"
    MessageBox MB_YESNO|MB_ICONQUESTION "${APP_NAME} has been uninstalled.$\n$\nDo you want to install it again?" IDYES done
    Quit

  done:
FunctionEnd

Function un.onInit
  SetRegView 64
FunctionEnd

; Starts the app through Explorer so it does not inherit the installer's admin rights
Function LaunchApp
  Exec '"$WINDIR\explorer.exe" "$INSTDIR\${APP_EXE}"'
FunctionEnd

; Stops a running instance so its executable can be replaced or removed
!macro StopRunningApp
  nsExec::Exec 'taskkill /F /IM ${APP_EXE}'
  Pop $0
  Sleep 500
!macroend

;--------------------------------
; Installer Sections

Section "Program Files" SecProgram
  SectionIn RO  ; Read-only, always installed

  !insertmacro StopRunningApp

  SetOutPath "$INSTDIR"

  ; Remove the URL reservation made by older versions of this installer. The service listens on
  ; http://localhost:PORT/ and needs none; a leftover http://+:PORT/ reservation made it unresponsive in CI.
  ; The command simply fails when there is no reservation.
  nsExec::ExecToLog 'netsh http delete urlacl url=http://+:${SERVICE_PORT}/'
  Pop $0

  ; Copy main executable
  File "..\release\${APP_EXE}"

  ; Copy icon files
  File "..\resources\icon\app-icon-16.ico"
  File "..\resources\icon\app-icon-32.ico"
  File "..\resources\icon\app-icon-48.ico"
  File "..\resources\icon\app-icon-64.ico"
  File "..\resources\icon\app-icon-128.ico"
  File "..\resources\icon\app-icon-256.ico"

  ; Copy example HTML file
  File "..\examples\example-arhint-signer.html"

  ; Copy README
  File "..\README.md"

  ; Write uninstaller
  WriteUninstaller "$INSTDIR\Uninstall.exe"

  ; Start Menu shortcuts (for all users)
  SetShellVarContext all
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortcut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}" "" "$INSTDIR\app-icon-48.ico"
  CreateShortcut "$SMPROGRAMS\${APP_NAME}\Uninstall.lnk" "$INSTDIR\Uninstall.exe"
  SetShellVarContext current

  ; Write registry keys for Add/Remove Programs
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKLM "${UNINST_KEY}" "UninstallString" "$\"$INSTDIR\Uninstall.exe$\""
  WriteRegStr HKLM "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\app-icon-48.ico"
  WriteRegStr HKLM "${UNINST_KEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayVersion" "${APP_VERSION}"
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoRepair" 1

  ; Get installed size
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKLM "${UNINST_KEY}" "EstimatedSize" "$0"

  ; Store installation directory
  WriteRegStr HKLM "Software\${APP_SHORT_NAME}" "Install_Dir" "$INSTDIR"
  WriteRegStr HKLM "Software\${APP_SHORT_NAME}" "Version" "${APP_VERSION}"
SectionEnd

Section "Start with Windows" SecAutoStart
  ; Per-user Run entry: the same one the app toggles from its tray menu ("Start with Windows").
  ; Remove a machine-wide entry left by older installers so the two do not conflict.
  DeleteRegValue HKLM "${RUN_KEY}" "${APP_SHORT_NAME}"
  WriteRegStr HKCU "${RUN_KEY}" "${APP_SHORT_NAME}" "$\"$INSTDIR\${APP_EXE}$\" --autostart"
SectionEnd

;--------------------------------
; Section Descriptions

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecProgram} "Install the ${APP_NAME} executable and related files."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecAutoStart} "Start the web service automatically when you sign in to Windows. Can be changed later in the tray icon menu."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

;--------------------------------
; Uninstaller Section

Section "Uninstall"

  !insertmacro StopRunningApp

  ; The service listens on http://localhost:PORT/ and needs no URL reservation. Older versions of the installer
  ; made one for http://+:PORT/; remove it if it exists (the command simply fails when there is none).
  nsExec::ExecToLog 'netsh http delete urlacl url=http://+:${SERVICE_PORT}/'

  ; Remove auto-start registry entries (per-user and legacy machine-wide)
  DeleteRegValue HKCU "${RUN_KEY}" "${APP_SHORT_NAME}"
  DeleteRegValue HKLM "${RUN_KEY}" "${APP_SHORT_NAME}"

  ; Remove files
  Delete "$INSTDIR\${APP_EXE}"
  Delete "$INSTDIR\app-icon-16.ico"
  Delete "$INSTDIR\app-icon-32.ico"
  Delete "$INSTDIR\app-icon-48.ico"
  Delete "$INSTDIR\app-icon-64.ico"
  Delete "$INSTDIR\app-icon-128.ico"
  Delete "$INSTDIR\app-icon-256.ico"
  Delete "$INSTDIR\example-arhint-signer.html"
  Delete "$INSTDIR\README.md"
  Delete "$INSTDIR\Uninstall.exe"

  ; Remove directories
  RMDir "$INSTDIR"

  ; Remove Start Menu shortcuts
  SetShellVarContext all
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  Delete "$SMPROGRAMS\${APP_NAME}\Uninstall.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"
  SetShellVarContext current

  ; Remove registry keys
  DeleteRegKey HKLM "${UNINST_KEY}"
  DeleteRegKey HKLM "Software\${APP_SHORT_NAME}"

SectionEnd

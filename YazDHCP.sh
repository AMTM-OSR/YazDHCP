#!/bin/sh

##########################################################
##                                                      ##
##  __     __          _____   _    _   _____  _____    ##
##  \ \   / /         |  __ \ | |  | | / ____||  __ \   ##
##   \ \_/ /__ _  ____| |  | || |__| || |     | |__) |  ##
##    \   // _` ||_  /| |  | ||  __  || |     |  ___/   ##
##     | || (_| | / / | |__| || |  | || |____ | |       ##
##     |_| \__,_|/___||_____/ |_|  |_| \_____||_|       ##
##                                                      ##
##         https://github.com/AMTM-OSR/YazDHCP/         ##
##    Forked from https://github.com/jackyaz/YazDHCP    ##
##                                                      ##
##########################################################
# Last Modified: 2026-Dec-02
#---------------------------------------------------------

#############################################
# shellcheck disable=SC2012
# shellcheck disable=SC2016
# shellcheck disable=SC2018
# shellcheck disable=SC2019
# shellcheck disable=SC2045
# shellcheck disable=SC2059
# shellcheck disable=SC2155
# shellcheck disable=SC3018
# shellcheck disable=SC3043
# shellcheck disable=SC3045
#############################################

### Start of script variables ###
readonly SCRIPT_NAME="YazDHCP"
readonly SCRIPT_VERSION="v1.3.0"
readonly SCRIPT_VERSTAG="26120214"
SCRIPT_BRANCH="develop"
SCRIPT_REPO="https://raw.githubusercontent.com/AMTM-OSR/${SCRIPT_NAME}/$SCRIPT_BRANCH"

readonly TEMP_DIR="/tmp/var/tmp"
readonly JFFS_ADDONS="/jffs/addons"
readonly JFFS_SCRIPTS="/jffs/scripts"
readonly SCRIPT_DIR="${JFFS_ADDONS}/${SCRIPT_NAME}.d"
readonly DHCP_Clients_LIST="${SCRIPT_DIR}/DHCP_clients"
readonly SCRIPT_FPATH="${JFFS_SCRIPTS}/$SCRIPT_NAME"
readonly SCRIPT_WEBPAGE_DIR="$(readlink -f /www/user)"
readonly SCRIPT_WEB_DIR="${SCRIPT_WEBPAGE_DIR}/$SCRIPT_NAME"
readonly SHARED_DIR="${JFFS_ADDONS}/shared-jy"
readonly SHARED_LIBS_DIR="${JFFS_ADDONS}/shared-libs"
readonly SHARED_REPO="https://raw.githubusercontent.com/AMTM-OSR/shared-jy/${SCRIPT_BRANCH}"
readonly SHARED_WEB_DIR="${SCRIPT_WEBPAGE_DIR}/shared-jy"
readonly SHARED_CUSTOM_CONFIG_NAME="custom_settings.txt"
readonly SHARED_CUSTOM_CONFIG_FILE="${JFFS_ADDONS}/$SHARED_CUSTOM_CONFIG_NAME"
readonly SHARED_CUSTOM_CONFIG_BACKUP="${SCRIPT_DIR}/${SHARED_CUSTOM_CONFIG_NAME}.BAKUP"

# To handle stuck 'nvram' and 'wl' commands #
readonly StuckCmdsCONFIG="${SCRIPT_DIR}/StuckCmds.conf"
readonly CRU_Cmd_SH="${SHARED_LIBS_DIR}/CRU_Cmd.sh"
readonly CRU_CmdHandlerSH="${SHARED_LIBS_DIR}/CRU_CmdHandler.sh"
readonly WL_CmdHandlerLIB="${SHARED_LIBS_DIR}/WL_CmdHandler.lib.sh"
readonly NVRAM_CmdHandlerLIB="${SHARED_LIBS_DIR}/NVRAM_CmdHandler.lib.sh"

### End of script variables ###

### Start of output format variables ###
readonly CRIT="\e[41m"
readonly ERR="\e[31m"
readonly WARN="\e[33m"
readonly PASS="\e[32m"
readonly BOLD="\e[1m"
readonly CLEARct="\e[0m"
readonly CLRct="\e[0m"
readonly BOLDtext="\e[1m"
readonly LREDct="\e[1;31m"
readonly LGRNct="\e[1;32m"
readonly MGNTct="\e[1;35m"
readonly CYANct="\e[1;36m"
readonly GRAYct="\e[0;37m"
readonly GRAYEDct="\e[0;30;47m"
readonly REDct="${LREDct}${BOLDtext}"
readonly GRNct="${LGRNct}${BOLDtext}"
readonly WarnBYLWct="\e[30;103m"
readonly theExitStr="${GRNct}e${CLRct}=Exit"
### End of output format variables ###

# To support automatic script updates from AMTM #
doScriptUpdateFromAMTM=true

# Workaround for Entware ELF binaries compiled with RUNPATH #
unset LD_LIBRARY_PATH

# Give higher priority to built-in binaries #
export PATH="/bin:/usr/bin:/sbin:/usr/sbin:$PATH"

if [ -t 0 ] && ! tty | grep -qwi "NOT"
then readonly isInteractive=true
else readonly isInteractive=false
fi

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
# For Guest Network Virtual Interfaces #
readonly guestNetIFaces0RegExp="(wl[0-3][.][1-3]|br[1-9][0-9]?)"
readonly guestNetIFaces1RegExp="${guestNetIFaces0RegExp}[[:blank:]]* Link encap:"
readonly guestNetIFaces2RegExp="dev[[:blank:]]* ${guestNetIFaces0RegExp}[[:blank:]]* proto kernel"

# MAC addresses #
readonly MACaddr_RegEx="([a-fA-F0-9]{2}([:][a-fA-F0-9]{2}){5})"

# IPv4 addresses #
readonly IPv4octet_RegEx="([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|25[0-5])"
readonly IPv4addrs_RegEx="${IPv4octet_RegEx}([.]$IPv4octet_RegEx){3}"
readonly IPv4privt1_RegEx="10([.]$IPv4octet_RegEx){3}"
readonly IPv4privt2_RegEx="192[.]168([.]$IPv4octet_RegEx){2}"
readonly IPv4privt3_RegEx="172[.](1[6-9]|2[0-9]|3[01])([.]$IPv4octet_RegEx){2}"
readonly IPv4privtx_RegEx="($IPv4privt1_RegEx|$IPv4privt2_RegEx|$IPv4privt3_RegEx)"

# NVRAM IP Address Reservations #
readonly NVRAM_3004_DHCPvar_RegExp="dhcp_staticlist=[<]?${MACaddr_RegEx}>.+"
readonly NVRAM_3006_DHCPvar_RegExp0="dhcpres[1-9][0-9]?_rl="
readonly NVRAM_3006_DHCPvar_RegExp1="${NVRAM_3006_DHCPvar_RegExp0}<${MACaddr_RegEx}>.+"

readonly guestNetInfoJSfileName="GuestNetworkSubnetInfo.js"
readonly guestNetInfoJSfilePath="${SCRIPT_DIR}/$guestNetInfoJSfileName"
readonly dhcpGuestNetAllowVarKey="allowGuestNet_IPaddr_Reservations"
readonly dhcpGuestNetConfigFName="DHCP_GuestNetInfo.conf"
readonly dhcpGuestNetConfigFPath="${SCRIPT_DIR}/$dhcpGuestNetConfigFName"
readonly guestNetCheckJSfileName="GuestNetCheckStatus.js"
readonly guestNetCheckJSfilePath="${SCRIPT_WEB_DIR}/$guestNetCheckJSfileName"

##----------------------------------------------##
## Added/modified by Martinski W. [2023-May-28] ##
##----------------------------------------------##
# DHCP Lease Time: Min & Max Values in seconds.
# 2 minutes=120 to 90 days=7776000 (inclusive).
# Single '0' or 'I' indicates "infinite" value.
# For NVRAM the "infinite" value (in secs.) is
# 1092 days (i.e. 156 weeks, or ~=3 years).
#------------------------------------------------#
readonly MinDHCPLeaseTime=120
readonly MaxDHCPLeaseTime=7776000
readonly InfiniteLeaseTimeTag="I"
readonly InfiniteLeaseTimeSecs=94348800
readonly YazDHCP_LEASEtag="DHCP_LEASE"
readonly DHCP_LEASE_KEYN="dhcp_lease"
readonly DHCP_LEASE_FILE="DHCP_Lease"
readonly SCRIPT_DHCP_LEASE_CONF="${SCRIPT_DIR}/$DHCP_LEASE_FILE"

readonly MENU_TREE_JS_FILE="/www/require/modules/menuTree.js"
readonly LAN_DHCP_SERVER_WEBPAGE="Advanced_DHCP_Content.asp"
readonly ORIGN_LAN_DHCP_SERVER_PAGE="/www/$LAN_DHCP_SERVER_WEBPAGE"
readonly MOUNT_LAN_DHCP_SERVER_PAGE="${SCRIPT_DIR}/$LAN_DHCP_SERVER_WEBPAGE"
readonly NETWORKMAP_JS_NAME="${SCRIPT_NAME}_networkmap.js"
readonly NETWORKMAP_JS_PATH="${SCRIPT_WEB_DIR}/$NETWORKMAP_JS_NAME"
readonly NETWORKMAP_PAGES="index.asp device-map/clients.asp"
readonly webPageLineTabStr="{url: \"${LAN_DHCP_SERVER_WEBPAGE}\", tabName: "

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-16] ##
##----------------------------------------------##
## Start of script variables for the "Save Custom User Icons" feature ##
##--------------------------------------------------------------------##
readonly JFFS_Dir="/jffs"
readonly JFFS_Configs_Dir="/jffs/configs"
readonly userIconsDIRname="usericon"
readonly userIconsDIRpath="${JFFS_Dir}/$userIconsDIRname"
readonly userIconsSavedFLEextn="tar.gzip"
readonly userIconsSavedFLEname="CustomUserIcons"
readonly userIconsSavedDIRname="SavedUserIcons"
readonly userIconsSavedCFGname="CustomUserIconsConfig"
readonly userIconsSavedSTAname="CustomUserIconsStatus"
readonly defUserIconsBackupDir="/opt/var/$userIconsSavedDIRname"
readonly altUserIconsBackupDir="${JFFS_Configs_Dir}/$userIconsSavedDIRname"
readonly userIconsVarPrefix="Icons_"
readonly savedFileDateTimeStr="%Y-%m-%d_%H-%M-%S"
readonly NVRAM_Folder="${JFFS_Dir}/nvram"
readonly NVRAM_ClientsKeyName="custom_clientlist"
readonly NVRAM_ClientsKeyVARsaved="${userIconsDIRpath}/NVRAMvar_${NVRAM_ClientsKeyName}.TMP"
readonly NVRAM_ClientsKeyFLEsaved="${userIconsDIRpath}/NVRAMfile_${NVRAM_ClientsKeyName}.TMP"
readonly SCRIPT_USER_ICONS_STATUS="/tmp/$userIconsSavedSTAname"
readonly SCRIPT_USER_ICONS_CONFIG="${SCRIPT_DIR}/$userIconsSavedCFGname"
readonly userIconsCFGCommentLine="## DO *NOT* EDIT THIS FILE BELOW THIS LINE. IT'S DYNAMICALLY UPDATED ##"

readonly curlHTTPstatusStr="HTTP_Status_Code"
readonly curlTmpLogFile="${TEMP_DIR}/tmpCurl_${SCRIPT_NAME}_$$.TMP.LOG"
readonly curlErrLogFile="${TEMP_DIR}/tmpCurl_${SCRIPT_NAME}_$$.ERR.LOG"

readonly userIconsBKPListHeader="From directory:"
readonly userIconsSavedBKPList="CustomUserIconsBackupList"
readonly SCRIPT_USER_ICONS_BKPLST="/tmp/$userIconsSavedBKPList"

readonly theHighWaterMarkThreshold=5
readonly theMinUserIconsBackupFiles=5
readonly theMaxUserIconsBackupFiles=50
readonly defMaxUserIconsBackupFiles=20

readonly MaxBckupsOpt="mx"
readonly BackupDirOpt="dp"
readonly BkupIconsOpt="bk"
readonly RestIconsOpt="rt"
readonly DeltIconsOpt="de"
readonly ListIconsOpt="ls"

iconsFound=false
backupsFound=false
waitToConfirm=false
wifiRestarted=false
inStartupMode=false
gnCheckAttemptNum=0
isInteractiveMenuMode=false
maxUserIconsBackupFiles="$defMaxUserIconsBackupFiles"
theUserIconsBackupDir="$defUserIconsBackupDir"
prefUserIconsBackupDir="$theUserIconsBackupDir"
userIconsBackupFPath="${theUserIconsBackupDir}/$userIconsSavedFLEname"
theBackupFilesMatch="${userIconsBackupFPath}_*.$userIconsSavedFLEextn"
##------------------------------------------------------------------##
## End of script variables for the "Save Custom User Icons" feature ##
##==================================================================##

##-------------------------------------##
## Added by Martinski W. [2026-Sep-06] ##
##-------------------------------------##
_PrintMsg_()
{ "$isInteractive" && printf "$1" ; }

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
# Remove all "color escape sequences" from the system log file entries #
_RemoveColorEscapeSequences_()
{
    if [ $# -eq 0 ] || [ -z "$1" ] ; then echo ; return 0 ; fi
    echo "$1" | sed 's/\\e\[[0-1]m//g; s/\\e\[[3-4][0-9]m//g; s/\\e\[[0-1];[3-4][0-9]m//g; s/\\e\[30;10[1-9]m//g; s/\\n/ /g'
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
# $1 = print to syslog, $2 = message to print, $3 = log level
Print_Output()
{
	local prioStr  prioNum  logMsg
	if [ $# -gt 2 ] && [ -n "$3" ]
	then prioStr="$3"
	else prioStr="NOTICE"
	fi
	if [ "$1" = "true" ] || [ "$1" = "LogOnly" ]
	then
		case "$prioStr" in
		    "$CRIT") prioNum=2 ;;
		     "$ERR") prioNum=3 ;;
		    "$WARN") prioNum=4 ;;
		    "$PASS") prioNum=6 ;; #INFO#
		          *) prioNum=5 ;; #NOTICE#
		esac
		logMsg="$(_RemoveColorEscapeSequences_ "$2")"
		printf "$logMsg" | logger -t "${SCRIPT_NAME}_[$$]" -p $prioNum
	fi
	if "$isInteractive" && [ "$1" != "LogOnly" ]
	then
		printf "${BOLD}${3}${2}${CLRct}\n"
		if [ $# -lt 4 ] || [ "$4" != "oneline" ]
		then echo ; fi
	fi
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-24] ##
##-------------------------------------##
_Use_WL_CmdHandlerLib_()
{
	[ ! -s "$WL_CmdHandlerLIB" ] && return 1
	[ ! -s "$StuckCmdsCONFIG" ] && return 0
	if ! grep -q '^USE_WL_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG" || \
	   grep -q '^USE_WL_CMD_HANDLR_LIB=true$' "$StuckCmdsCONFIG"
	then return 0
	else return 1
	fi
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-24] ##
##-------------------------------------##
_Use_NVRAM_CmdHandlerLib_()
{
    [ ! -s "$NVRAM_CmdHandlerLIB" ] && return 1
    [ ! -s "$StuckCmdsCONFIG" ] && return 0
	if ! grep -q '^USE_NVRAM_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG" || \
	   grep -q '^USE_NVRAM_CMD_HANDLR_LIB=true$' "$StuckCmdsCONFIG"
	then return 0
	else return 1
	fi
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-25] ##
##-------------------------------------##
_MoveToSharedLibsDir_()
{
    if [ ! -d "$SHARED_DIR" ]
	then return 1
	fi
	if [ ! -d "$SHARED_LIBS_DIR" ]
	then mkdir -p "$SHARED_LIBS_DIR"
	fi
	local scriptList='CRU_Cmd.sh CRU_CmdHandler.sh WL_CmdHandler.lib.sh NVRAM_CmdHandler.lib.sh'

	for thescript in $scriptList
	do
		[ ! -s "${SHARED_DIR}/$thescript" ] && continue
		if [ ! -s "${SHARED_LIBS_DIR}/$thescript" ] || \
           ! cmp -s "${SHARED_DIR}/$thescript" "${SHARED_LIBS_DIR}/$thescript"
		then
            mv -f "${SHARED_DIR}/$thescript" "$SHARED_LIBS_DIR"
            chmod 755 "${SHARED_LIBS_DIR}/$thescript"
		fi
	done
}

_MoveToSharedLibsDir_

if _Use_WL_CmdHandlerLib_
then . "$WL_CmdHandlerLIB"
else WL_Cmd="$(which wl | head -n1)"
fi

if _Use_NVRAM_CmdHandlerLib_
then . "$NVRAM_CmdHandlerLIB"
else NVRAM_Cmd="$(which nvram | head -n1)"
fi

##----------------------------------------##
## Modified by Martinski W. [2024-Jun-27] ##
##----------------------------------------##
[ -z "$($NVRAM_Cmd get odmpid)" ] && ROUTER_MODEL="$($NVRAM_Cmd get productid)" || ROUTER_MODEL="$($NVRAM_Cmd get odmpid)"
ROUTER_MODEL="$(echo "$ROUTER_MODEL" | tr 'a-z' 'A-Z')"

##----------------------------------------##
## Modified by Martinski W. [2025-Mar-16] ##
##----------------------------------------##
readonly fwInstalledBaseVers="$($NVRAM_Cmd get firmver | sed 's/\.//g')"
readonly fwInstalledBuildVers="$($NVRAM_Cmd get buildno)"
readonly fwInstalledBranchVer="${fwInstalledBaseVers}.${fwInstalledBuildVers}"
readonly scriptVersRegExp="v[0-9]{1,2}([.][0-9]{1,2})([.][0-9]{1,2})"
readonly branchxStr_TAG="[Branch: $SCRIPT_BRANCH]"
readonly versionDev_TAG="${SCRIPT_VERSION}_${SCRIPT_VERSTAG}"
readonly versionMod_TAG="$SCRIPT_VERSION on $ROUTER_MODEL"

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
readonly LAN_DomainName="$($NVRAM_Cmd get lan_domain)"
readonly wifiIFnameList="$($NVRAM_Cmd get wl_ifnames)"
readonly mainLAN_IFname="$($NVRAM_Cmd get lan_ifname)"
readonly mainLAN_IPaddr="$($NVRAM_Cmd get lan_ipaddr)"
readonly mainNET_IPmask="$($NVRAM_Cmd get lan_netmask)"
readonly mainNET_CIDR="$(ip route show | grep -E "dev[[:blank:]]* ${mainLAN_IFname}[[:blank:]]* proto kernel" | awk -F' ' '{print $1}')"

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-06] ##
##----------------------------------------##
Firmware_Version_Check()
{
	if $NVRAM_Cmd get rc_support | grep -qF 'am_addons'
	then return 0
	fi
	Print_Output true "Unsupported firmware version detected" "$ERR"
	Print_Output true "WebUI is supported only on firmware versions with add-on support" "$ERR"
	return 1
}

### Code for this function courtesy of https://github.com/decoderman- credit to @thelonelycoder ###
FirmwareVersionNum()
{ echo "$1" | awk -F. '{ printf("%d%03d%03d%02d\n", $1,$2,$3,$4); }' ; }

### Code for these functions inspired by https://github.com/Adamm00 - credit to @Adamm ###
##----------------------------------------##
## Modified by Martinski W. [2026-Oct-24] ##
##----------------------------------------##
Check_Lock()
{
	local doExit=false

	if [ -f "/tmp/${SCRIPT_NAME}.lock" ]
	then
		ageOfLock="$(($(date +'%s') - $(date +'%s' -r "/tmp/${SCRIPT_NAME}.lock")))"
		if [ "$ageOfLock" -gt 600 ]  #10 minutes#
		then
			Print_Output true "Stale lock file found (>600 seconds old) - purging lock" "$ERR"
			kill "$(sed -n '1p' "/tmp/${SCRIPT_NAME}.lock")" >/dev/null 2>&1
			Clear_Lock
			echo "$$" > "/tmp/${SCRIPT_NAME}.lock"
			return 0
		else
			if [ $# -eq 0 ] || [ -z "$1" ]
			then
				doExit=true
			else
				if [ "$1" = "webui" ]
				then
					doExit=true
					_Update_GuestNetCheck_Status_ LOCKED
				fi
			fi
			if "$doExit"
			then
				Print_Output true "Lock file found (age: $ageOfLock seconds) - stopping to prevent duplicate runs" "$ERR"
				exit 1
			fi
			Print_Output true "Lock file found (age: $ageOfLock seconds)" "$WARN"
			return 1
		fi
	else
		echo "$$" > "/tmp/${SCRIPT_NAME}.lock"
		return 0
	fi
}

Clear_Lock()
{
	rm -f "/tmp/${SCRIPT_NAME}.lock" 2>/dev/null
	return 0
}

##-------------------------------------##
## Added by Martinski W. [2025-Oct-20] ##
##-------------------------------------##
_EscapeChars_()
{ printf "%s" "$1" | sed 's/[][\/$.*^&-]/\\&/g' ; }

##-------------------------------------##
## Added by Martinski W. [2025-Sep-07] ##
##-------------------------------------##
_GetFileSizeBytes_()
{
    if [ $# -eq 0 ] || [ -z "$1" ] || [ ! -s "$1" ]
    then echo 0 ; return 0
    fi
    ls -1l "$1" | awk -F ' ' '{print $3}'
}

##----------------------------------------------##
## Added/modified by Martinski W. [2023-Jan-30] ##
##----------------------------------------------##
# The DHCP Lease Time values can be given in:
# seconds, minutes, hours, days, or weeks.
# Single '0' or 'I' indicates "infinite" value.
#------------------------------------------------#
DHCP_LeaseValueToSeconds()
{
   if [ $# -eq 0 ] || [ -z "$1" ]
   then echo "-1" ; return 1 ; fi

   timeUnits="X"  timeFactor=1  timeNumber="$1"

   if [ "$1" = "0" ] || [ "$1" = "$InfiniteLeaseTimeTag" ]
   then echo "$InfiniteLeaseTimeSecs" ; return 0 ; fi

   if echo "$1" | grep -q "^0.*"
   then echo "-1" ; return 1 ; fi

   if echo "$1" | grep -q "^[0-9]\{1,7\}$"
   then
		timeUnits="s"
		timeNumber="$1"
   elif echo "$1" | grep -q "^[0-9]\{1,6\}[smhdw]\{1\}$"
   then
		timeUnits="$(echo "$1" | awk '{print substr($0,length($0),1)}')"
		timeNumber="$(echo "$1" | awk '{print substr($0,0,length($0)-1)}')"
   fi

   case "$timeUnits" in
		s) timeFactor=1 ;;
		m) timeFactor=60 ;;
		h) timeFactor=3600 ;;
		d) timeFactor=86400 ;;
		w) timeFactor=604800 ;;
   esac

   if ! echo "$timeNumber" | grep -q "^[0-9]\{1,7\}$"
   then echo "-1" ; return 1 ; fi

   timeValue="$((timeNumber * timeFactor))"
   echo "$timeValue"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-May-28] ##
##----------------------------------------------##
Check_DHCP_LeaseTime()
{
   NVRAM_LeaseTime="$($NVRAM_Cmd get "$DHCP_LEASE_KEYN")"

   if [ ! -f "$SCRIPT_DHCP_LEASE_CONF" ]
   then
      echo "## DO *NOT* EDIT THIS FILE. IT'S DYNAMICALLY UPDATED ##" > "$SCRIPT_DHCP_LEASE_CONF"
      echo "DHCP_LEASE=$NVRAM_LeaseTime" >> "$SCRIPT_DHCP_LEASE_CONF"
      return 1
   fi

   if ! grep -q "^DHCP_LEASE=" "$SCRIPT_DHCP_LEASE_CONF"
   then
      echo "DHCP_LEASE=$NVRAM_LeaseTime" >> "$SCRIPT_DHCP_LEASE_CONF"
      return 1
   fi

   LeaseValue="$(grep "^DHCP_LEASE=" "$SCRIPT_DHCP_LEASE_CONF" | awk -F '=' '{print $2}')"
   if [ -z "$LeaseValue" ]
   then
      sed -i "s/DHCP_LEASE=.*/DHCP_LEASE=$NVRAM_LeaseTime/" "$SCRIPT_DHCP_LEASE_CONF"
      return 1
   fi

   LeaseTime="$(DHCP_LeaseValueToSeconds "$LeaseValue")"

   if [ "$LeaseTime" = "$InfiniteLeaseTimeSecs" ] && \
      [ "$LeaseTime" != "$NVRAM_LeaseTime" ]
   then
      nvram set ${DHCP_LEASE_KEYN}="$LeaseTime"
      DO_NVRAM_COMMIT=true
      RESTART_DNSMASQ=true
      return 0
   fi

   if [ "$LeaseTime" = "-1" ] || \
      [ "$LeaseTime" -lt "$MinDHCPLeaseTime" ] || \
      [ "$LeaseTime" -gt "$MaxDHCPLeaseTime" ] || \
      [ "$LeaseTime" -eq "$NVRAM_LeaseTime" ]
   then return 1 ; fi

   nvram set ${DHCP_LEASE_KEYN}="$LeaseTime"
   DO_NVRAM_COMMIT=true
   RESTART_DNSMASQ=true
   return 0
}

##-------------------------------------##
## Added by Martinski W. [2023-Apr-01] ##
##-------------------------------------##
GetFromCustomUserIconsConfig()
{
   keyName="${userIconsVarPrefix}$1"
   if [ $# -eq 0 ] || [ -z "$1" ] || \
      [ ! -f "$SCRIPT_USER_ICONS_CONFIG" ] || \
      ! grep -q "^${keyName}=" "$SCRIPT_USER_ICONS_CONFIG"
   then echo "" ; return 1 ; fi

   keyValue="$(grep "^${keyName}=" "$SCRIPT_USER_ICONS_CONFIG" | awk -F '=' '{print $2}')"
   echo "$keyValue" ; return 0
}

FixCustomUserIconsConfig()
{
   if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ] ; then return 1; fi

   keyName="${userIconsVarPrefix}$1"
   if ! grep -q "^${keyName}=" "$SCRIPT_USER_ICONS_CONFIG"
   then
       echo "${keyName}=$2" >> "$SCRIPT_USER_ICONS_CONFIG"
       return 0
   fi

   keyValue="$(grep "^${keyName}=" "$SCRIPT_USER_ICONS_CONFIG" | awk -F '=' '{print $2}')"
   if [ -z "$keyValue" ]
   then
       fixedVal="$(echo "$2" | sed 's/[\/.*-]/\\&/g')"
       sed -i "s/${keyName}=.*/${keyName}=${fixedVal}/" "$SCRIPT_USER_ICONS_CONFIG"
   fi
}

ClearCustomUserIconsStatus()
{ rm -f "$SCRIPT_USER_ICONS_STATUS" ; }

UpdateCustomUserIconsStatus()
{
   if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ] ; then return 1; fi

   if [ "$2" = "NONE" ] || [ ! -f "$2" ]
   then
       echo "${userIconsVarPrefix}${1}=NONE" > "$SCRIPT_USER_ICONS_STATUS"
   else
       echo "${userIconsVarPrefix}DIRP=${2%/*}"   > "$SCRIPT_USER_ICONS_STATUS"
       echo "${userIconsVarPrefix}FILE=${2##*/}" >> "$SCRIPT_USER_ICONS_STATUS"
       echo "${userIconsVarPrefix}${1}=OK"       >> "$SCRIPT_USER_ICONS_STATUS"
   fi
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-14] ##
##----------------------------------------------##
UpdateCustomUserIconsConfig()
{
   if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ] ; then return 1; fi

   if [ "$1" = "SAVED_DIR" ]
   then
       theUserIconsBackupDir="$2"
       userIconsBackupFPath="${2}/$userIconsSavedFLEname"
       theBackupFilesMatch="${userIconsBackupFPath}_*.$userIconsSavedFLEextn"
   fi
   if [ "$1" = "PREFS_DIR" ]
   then prefUserIconsBackupDir="$2"
   fi

   if [ $# -eq 3 ] && [ "$3" = "STATUSupdate" ] && \
      { [ "$1" = "SAVED" ] || [ "$1" = "RESTD" ] ; } && \
      { [ "$2" = "NONE" ] || [ -f "$2" ] ; }
   then UpdateCustomUserIconsStatus "$1" "$2" ; fi

   keyName="${userIconsVarPrefix}$1"
   if ! grep -q "^${keyName}=" "$SCRIPT_USER_ICONS_CONFIG"
   then
       echo "${keyName}=$2" >> "$SCRIPT_USER_ICONS_CONFIG"
       return 0
   fi

   keyValue="$(grep "^${keyName}=" "$SCRIPT_USER_ICONS_CONFIG" | awk -F '=' '{print $2}')"
   if [ -z "$keyValue" ] || [ "$keyValue" != "$2" ]
   then
       fixedVal="$(echo "$2" | sed 's/[\/.*-]/\\&/g')"
       sed -i "s/${keyName}=.*/${keyName}=${fixedVal}/" "$SCRIPT_USER_ICONS_CONFIG"
   fi
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-14] ##
##----------------------------------------------##
InitCustomUserIconsConfig()
{
   thePrefix="$userIconsVarPrefix"
   if [ ! -f "$SCRIPT_USER_ICONS_CONFIG" ]
   then
       {
        echo "$userIconsCFGCommentLine"
        echo "${thePrefix}SAVED_MAX=20"
        echo "${thePrefix}SAVED_DIR=NONE"
        echo "${thePrefix}PREFS_DIR=NONE"
        echo "${thePrefix}FOUND=FALSE"
        echo "${thePrefix}SAVED=NONE"
        echo "${thePrefix}RESTD=NONE"
       } > "$SCRIPT_USER_ICONS_CONFIG"
       return 0
   fi

   commentStr="$(echo "$userIconsCFGCommentLine" | sed 's/[.*-]/\\&/g')"
   nFoundStr="$(grep -n "^${commentStr}" "$SCRIPT_USER_ICONS_CONFIG")"
   if [ -z "$nFoundStr" ] || \
      [ "$(echo "$nFoundStr" | awk -F ':' '{print $1}')" -ne 1 ]
   then
       sed -i "\\~${commentStr}~d" "$SCRIPT_USER_ICONS_CONFIG"
       sed -i "1 i ${userIconsCFGCommentLine}" "$SCRIPT_USER_ICONS_CONFIG"
   fi
   if ! grep -q "^${thePrefix}SAVED_DIR=" "$SCRIPT_USER_ICONS_CONFIG"
   then sed -i "2 i ${thePrefix}SAVED_DIR=NONE" "$SCRIPT_USER_ICONS_CONFIG"
   fi
   if ! grep -q "^${thePrefix}SAVED_MAX=" "$SCRIPT_USER_ICONS_CONFIG"
   then sed -i "2 i ${thePrefix}SAVED_MAX=20" "$SCRIPT_USER_ICONS_CONFIG"
   fi
   if ! grep -q "^${thePrefix}PREFS_DIR=" "$SCRIPT_USER_ICONS_CONFIG"
   then sed -i "4 i ${thePrefix}PREFS_DIR=NONE" "$SCRIPT_USER_ICONS_CONFIG"
   fi
   return 1
}

##-------------------------------------##
## Added by Martinski W. [2024-Jan-08] ##
##-------------------------------------##
_GetDefaultUSBMountPoint_()
{
   local mountPointPath  retCode=0
   local mountPointRegExp="^/dev/sd.* /tmp/mnt/.*"

   mountPointPath="$(grep -m1 "$mountPointRegExp" /proc/mounts | awk -F ' ' '{print $2}')"
   [ -z "$mountPointPath" ] && retCode=1
   echo "$mountPointPath" ; return "$retCode"
}

##----------------------------------------##
## Modified by Martinski W. [2024-Jan-08] ##
##----------------------------------------##
ValidateUserIconsBackupDirectory()
{
   if [ $# -eq 0 ] || [ -z "$1" ] ; then return 1; fi

   [ ! -d "$theUserIconsBackupDir" ] && \
   mkdir -m 755 "$theUserIconsBackupDir" 2>/dev/null
   [ -d "$theUserIconsBackupDir" ] && return 0

   local LogTag
   if [ -z "$defaultUSBMountPoint" ] && \
      echo "$theUserIconsBackupDir" | grep -qE "^(/tmp/mnt/|/tmp/opt/|/mnt/|/opt/)"
   then LogTag="*INFO*: "
   else LogTag="**ERROR**: "
   fi

   if CheckForUserIconFilesFound || \
      [ "$(GetFromCustomUserIconsConfig SAVED)" != "NONE" ]
   then
       Print_Output true "$LogTag Backup directory [$theUserIconsBackupDir] *NOT* found." "$ERR"
       Print_Output true "Trying again with directory [$1]" "$PASS"
   fi

   theUserIconsBackupDir="$1"
   switchBackupDir=true
   return 1
}

##----------------------------------------##
## Modified by Martinski W. [2024-Jan-08] ##
##----------------------------------------##
GetUserIconsSavedVars()
{
   switchBackupDir=false
   defaultUSBMountPoint="$(_GetDefaultUSBMountPoint_)"
   savdUserIconsBackupDir="$(GetFromCustomUserIconsConfig "SAVED_DIR")"
   prefUserIconsBackupDir="$(GetFromCustomUserIconsConfig "PREFS_DIR")"

   if [ -z "$savdUserIconsBackupDir" ] || [ "$savdUserIconsBackupDir" = "NONE" ]
   then savdUserIconsBackupDir="$defUserIconsBackupDir" ; fi

   if [ -z "$prefUserIconsBackupDir" ] || [ "$prefUserIconsBackupDir" = "NONE" ]
   then
       prefUserIconsBackupDir="$savdUserIconsBackupDir"
       UpdateCustomUserIconsConfig PREFS_DIR "$prefUserIconsBackupDir"
   fi

   theUserIconsBackupDir="$prefUserIconsBackupDir"
   for nextBKdir in "$savdUserIconsBackupDir" "$defUserIconsBackupDir" "$altUserIconsBackupDir"
   do ValidateUserIconsBackupDirectory "$nextBKdir" && break ; done

   mkdir -m 755 "$theUserIconsBackupDir" 2>/dev/null
   if [ ! -d "$theUserIconsBackupDir" ]
   then
       Print_Output true "**ERROR**: Backup directory [$theUserIconsBackupDir] *NOT* found." "$ERR"
       return 1
   fi

   if "$switchBackupDir" && \
      { CheckForUserIconFilesFound || \
        [ "$(GetFromCustomUserIconsConfig SAVED)" != "NONE" ] ; }
   then
       if "$inStartupMode"
       then LogMsg="*INFO*: Temporary Backup directory [$theUserIconsBackupDir]"
       else LogMsg="*WARNING*: Alternative Backup directory [$theUserIconsBackupDir]"
       fi
       Print_Output true "$LogMsg" "$WARN"
       _WaitForEnterKey_
   fi
   ! "$inStartupMode" && UpdateCustomUserIconsConfig SAVED_DIR "$theUserIconsBackupDir"

   maxUserIconsBackupFiles="$(GetFromCustomUserIconsConfig "SAVED_MAX")"
   if [ -z "$maxUserIconsBackupFiles" ] || \
      ! echo "$maxUserIconsBackupFiles" | grep -qE "^[0-9]{1,}$"
   then maxUserIconsBackupFiles="$defMaxUserIconsBackupFiles" ; fi

   if [ "$maxUserIconsBackupFiles" -lt "$theMinUserIconsBackupFiles" ]
   then maxUserIconsBackupFiles="$theMinUserIconsBackupFiles" ; fi

   if [ "$maxUserIconsBackupFiles" -gt "$theMaxUserIconsBackupFiles" ]
   then maxUserIconsBackupFiles="$theMaxUserIconsBackupFiles" ; fi

   UpdateCustomUserIconsConfig SAVED_MAX "$maxUserIconsBackupFiles"
   return 0
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-14] ##
##----------------------------------------------##
Check_CustomUserIconsConfig()
{
   if ! InitCustomUserIconsConfig
   then
       FixCustomUserIconsConfig FOUND FALSE
       FixCustomUserIconsConfig SAVED NONE
       FixCustomUserIconsConfig RESTD NONE
       FixCustomUserIconsConfig SAVED_MAX "$defMaxUserIconsBackupFiles"
       FixCustomUserIconsConfig SAVED_DIR "$defUserIconsBackupDir"
       FixCustomUserIconsConfig PREFS_DIR "$defUserIconsBackupDir"
   fi
   GetUserIconsSavedVars
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
BackUpConfigSettings()
{
	if [ -f "$SHARED_CUSTOM_CONFIG_FILE" ] && \
	   ! grep -qE "^yazdhcp_clients " "$SHARED_CUSTOM_CONFIG_FILE"
	then
		cp -fp "$SHARED_CUSTOM_CONFIG_FILE" "$SHARED_CUSTOM_CONFIG_BACKUP"
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Oct-18] ##
##----------------------------------------##
Conf_FromSettings()
{
	SETTINGSFILE="$SHARED_CUSTOM_CONFIG_FILE"
	TEMP_FILE="/tmp/yazdhcp_clients.tmp"
	PARSED_FILE="/tmp/yazdhcp_clients_parsed.tmp"

	if [ -f "$SETTINGSFILE" ]
	then
		if [ "$(grep -cE "^(yazdhcp_client|$YazDHCP_LEASEtag)" $SETTINGSFILE)" -gt 0 ]
		then
			Print_Output true "Updated DHCP information from WebUI found, merging into $DHCP_Clients_LIST" "$PASS"
			cp -a "$DHCP_Clients_LIST" "${DHCP_Clients_LIST}.bak"
			grep -E "^(yazdhcp_client|$YazDHCP_LEASEtag)" "$SETTINGSFILE" > "$TEMP_FILE"
			sed -i "s/^yazdhcp_//g;s/ /=/g" "$TEMP_FILE"
			DHCPCLIENTS=""
			while IFS='' read -r line || [ -n "$line" ]
			do
				if echo "$line" | grep -q "^${YazDHCP_LEASEtag}="
				then
					LEASE_VALUE="$(echo "$line" | cut -d'=' -f2)"
					sed -i "s/DHCP_LEASE=.*/DHCP_LEASE=$LEASE_VALUE/" "$SCRIPT_DHCP_LEASE_CONF"
					continue
				fi
				DHCPCLIENTS="${DHCPCLIENTS}$(echo "$line" | cut -d'=' -f2)"
			done < "$TEMP_FILE"

			echo "$DHCPCLIENTS" | sed 's/|/:/g;s/></\n/g;s/>$//g;s/>/ /g;s/<//g' > "$PARSED_FILE"

			grep -E '^yazdhcp_Vers[LS]' "$SETTINGSFILE" > "$TEMP_FILE"
			sed -i "\\~yazdhcp_~d" "$SETTINGSFILE"
			sed -i "\\~${YazDHCP_LEASEtag}~d" "$SETTINGSFILE"
			mv -f "$SETTINGSFILE" "${SETTINGSFILE}.bak"
			cat "${SETTINGSFILE}.bak" "$TEMP_FILE" > "$SETTINGSFILE"
			rm -f "${SETTINGSFILE}.bak" "$TEMP_FILE"

			LAN_SUBNET="$(echo "$mainLAN_IPaddr" | cut -d'.' -f1-3)"
			RESTART_DNSMASQ=false
			DO_NVRAM_COMMIT=false

			echo "MAC,IP,HOSTNAME,DNS" > "$DHCP_Clients_LIST"

			while IFS='' read -r theLine || [ -n "$theLine" ]
			do
				theLine="$(Check_IPv4_AddressValue "$theLine")"
				if ! CheckAgainstNVRAMvar "$theLine"
				then DO_NVRAM_COMMIT=true
				fi
				if [ "$(echo "$theLine" | wc -w)" -eq 4 ]
				then
					echo "$theLine" | awk -F' ' '{ print ""$1","$2","$3","$4""; }' >> "$DHCP_Clients_LIST"
				elif [ "$(echo "$theLine" | wc -w)" -gt 1 ]
				then
					if [ "$(echo "$theLine" | cut -d " " -f3 | wc -L)" -eq 0 ]
					then
						echo "$theLine" | awk -F' ' '{ print ""$1","$2","","$3""; }' >> "$DHCP_Clients_LIST"
					else
						printf "%s,\n" "$(echo "$theLine" | sed 's/ /,/g')" >> "$DHCP_Clients_LIST"
					fi
				fi
			done < "$PARSED_FILE"

			cp -fp "$DHCP_Clients_LIST" "${DHCP_Clients_LIST}.tmp"
			sort -t . -k 3,3n -k 4,4n "${DHCP_Clients_LIST}.tmp" > "$DHCP_Clients_LIST"
			rm -f "${DHCP_Clients_LIST}.tmp" "$PARSED_FILE"

			if [ -s "${DHCP_Clients_LIST}.bak" ] && \
			   ! diff -q "$DHCP_Clients_LIST" "${DHCP_Clients_LIST}.bak" >/dev/null 2>&1
			then RESTART_DNSMASQ=true
			else RESTART_DNSMASQ="$DO_NVRAM_COMMIT"
			fi

			Check_DHCP_LeaseTime
			if "$DO_NVRAM_COMMIT" ; then nvram commit ; fi
			Process_DHCP_Clients

			Print_Output true "Merge of updated DHCP client information from WebUI completed successfully" "$PASS"

			if "$RESTART_DNSMASQ"
			then
				Print_Output true "Restarting dnsmasq for new DHCP settings to take effect." "$WARN"
				## Restart dnsmasq with a delay to allow any previous call to finish ##
				(sleep 3 ; service restart_dnsmasq >/dev/null 2>&1) &
			fi
		else
			Print_Output false "No updated DHCP information from WebUI found, no merge into $DHCP_Clients_LIST necessary" "$PASS"
		fi
		if [ -s "$SHARED_CUSTOM_CONFIG_BACKUP" ]
		then
			mv -f "$SHARED_CUSTOM_CONFIG_BACKUP" "$SHARED_CUSTOM_CONFIG_FILE"
		fi
		rm -f "$SHARED_CUSTOM_CONFIG_BACKUP"
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Set_Version_Custom_Settings()
{
	SETTINGSFILE="$SHARED_CUSTOM_CONFIG_FILE"
	case "$1" in
		local)
			if [ -s "$SETTINGSFILE" ]
			then
				if [ "$(grep -c "^yazdhcp_version_local" "$SETTINGSFILE")" -gt 0 ]
				then
					sed -i "s/^yazdhcp_version_local/yazdhcp_VersLocal/" "$SETTINGSFILE"
				fi
				if [ "$(grep -c "^yazdhcp_version_server" "$SETTINGSFILE")" -gt 0 ]
				then
					sed -i "s/^yazdhcp_version_server/yazdhcp_VersServer/" "$SETTINGSFILE"
				fi
				if [ "$(grep -c "^yazdhcp_VersLocal" "$SETTINGSFILE")" -gt 0 ]
				then
					if [ "$SCRIPT_VERSION" != "$(grep "^yazdhcp_VersLocal" "$SETTINGSFILE" | cut -d' ' -f2)" ]
					then
						sed -i "s/^yazdhcp_VersLocal.*/yazdhcp_VersLocal $SCRIPT_VERSION/" "$SETTINGSFILE"
					fi
				else
					echo "yazdhcp_VersLocal $SCRIPT_VERSION" >> "$SETTINGSFILE"
				fi
			else
				echo "yazdhcp_VersLocal $SCRIPT_VERSION" >> "$SETTINGSFILE"
			fi
		;;
		server)
			if [ -s "$SETTINGSFILE" ]
			then
				if [ "$(grep -c "^yazdhcp_version_server" "$SETTINGSFILE")" -gt 0 ]
				then
					sed -i "s/^yazdhcp_version_server/yazdhcp_VersServer/" "$SETTINGSFILE"
				fi
				if [ "$(grep -c "^yazdhcp_VersServer" "$SETTINGSFILE")" -gt 0 ]
				then
					if [ "$2" != "$(grep "^yazdhcp_VersServer" "$SETTINGSFILE" | cut -d' ' -f2)" ]
					then
						sed -i "s/^yazdhcp_VersServer.*/yazdhcp_VersServer $2/" "$SETTINGSFILE"
					fi
				else
					echo "yazdhcp_VersServer $2" >> "$SETTINGSFILE"
				fi
			else
				echo "yazdhcp_VersServer $2" >> "$SETTINGSFILE"
			fi
		;;
		delete)
			if [ -s "$SETTINGSFILE" ]
			then
				sed -i '/yazdhcp_VersLocal/d' "$SETTINGSFILE"
				sed -i '/yazdhcp_VersServer/d' "$SETTINGSFILE"
			fi
		;;
	esac
}

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-06] ##
##----------------------------------------##
Download_File()
{
   if [ $# -lt 3 ] || [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ]
   then return 1
   fi

   local srcFilePathURL="${1}/$2"
   local tempFilePathDL="${TEMP_DIR}/${2}.DL.$$.TMP"
   local theDestFName="$2"  theDestFPath="$3"
   local theMsgStr  logMsgStr
   local curlRetCode  returnCODE  statusSTRx  httpStatusSTR

   rm -f "$tempFilePathDL"
   printf '' > "$curlErrLogFile"
   printf '' > "$curlTmpLogFile"

   curl -LSs --retry 3 --retry-delay 5 --retry-connrefused \
   --connect-timeout 30 --max-time 60 \
   -w "${curlHTTPstatusStr}: %{http_code}\n" --stderr "$curlErrLogFile" \
   "$srcFilePathURL" --output "$tempFilePathDL" >> "$curlTmpLogFile"
   curlRetCode="$?"

   returnCODE="$curlRetCode"
   statusSTRx="Curl Status Code: $curlRetCode"
   httpStatusSTR="$(grep -oE "${curlHTTPstatusStr}: [4-5][0-9]{2,}" "$curlTmpLogFile")"

   if [ "$curlRetCode" -eq 0 ] && \
      [ -z "$httpStatusSTR" ] && [ -s "$tempFilePathDL" ]
   then
       mv -f "$tempFilePathDL" "$theDestFPath"
       [ "${theDestFName##*.}" != 'gz' ] && dos2unix "$theDestFPath"
       chmod 644 "$theDestFPath"
   else
       if [ "$curlRetCode" -eq 0 ] && [ -n "$httpStatusSTR" ]
       then
           returnCODE="$(echo "$httpStatusSTR" | awk -F' ' '{print $2}')"
           statusSTRx="HTTP Status Code: $returnCODE"
       fi
       if [ -s "$curlErrLogFile" ] && "$isInteractive"
       then echo ; cat "$curlErrLogFile"
       fi
       logMsgStr="**ERROR**: Unable to download the file [$theDestFName] [${statusSTRx}]"
       theMsgStr="\n${REDct}**ERROR**${CLRct}: Unable to download the file ${REDct}${theDestFName}${CLRct} [${MGNTct}${statusSTRx}${CLRct}]\n"

       _PrintMsg_ "$theMsgStr"
       Print_Output LogOnly "$logMsgStr" "$ERR"
       rm -f "$tempFilePathDL"
   fi

   rm -f "$curlErrLogFile" "$curlTmpLogFile"
   return "$returnCODE"
}

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-07] ##
##----------------------------------------##
Update_Check()
{
	echo 'var updatestatus = "InProgress";' > "${SCRIPT_WEB_DIR}/detect_update.js"
	tempFPathSHx="${TEMP_DIR}/${SCRIPT_NAME}.TMP.SH" ; rm -f "$tempFPathSHx"
	if ! Download_File "$SCRIPT_REPO" "${SCRIPT_NAME}.sh" "$tempFPathSHx"
	then
		Print_Output true "$SCRIPT_NAME script was NOT updated. Download failed." "$ERR"
		echo 'var updatestatus = "None";' > "${SCRIPT_WEB_DIR}/detect_update.js"
		echo "false,$SCRIPT_VERSION,$SCRIPT_VERSION"
		return 1
	fi

	getUpdate="false"
	localVers="$(grep '^readonly SCRIPT_VERSION=' "$SCRIPT_FPATH" | grep -m1 -oE "$scriptVersRegExp")"
	serverVer="$(grep '^readonly SCRIPT_VERSION=' "$tempFPathSHx" | grep -m1 -oE "$scriptVersRegExp")"
	if [ "$localVers" != "$serverVer" ]
	then
		getUpdate="version"
		Set_Version_Custom_Settings server "$serverVer"
		echo 'var updatestatus = "'"$serverVer"'";'  > "${SCRIPT_WEB_DIR}/detect_update.js"
	else
		localxMD5="$(md5sum "$SCRIPT_FPATH" | awk '{print $1}')"
		remoteMD5="$(md5sum "$tempFPathSHx" | awk '{print $1}')"
		if [ "$localxMD5" != "$remoteMD5" ]
		then
			getUpdate="md5"
			Set_Version_Custom_Settings server "${serverVer}-hotfix"
			echo 'var updatestatus = "'"${serverVer}-hotfix"'";'  > "${SCRIPT_WEB_DIR}/detect_update.js"
		fi
	fi
	if [ "$getUpdate" = "false" ]
	then
		echo 'var updatestatus = "None";' > "${SCRIPT_WEB_DIR}/detect_update.js"
	fi
	rm -f "$tempFPathSHx"
	echo "$getUpdate,$localVers,$serverVer"
	return 0
}

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-07] ##
##----------------------------------------##
Update_Version()
{
	if [ $# -eq 0 ] || [ -z "$1" ] || [ "$1" = "unattended" ]
	then
		updateCheckResult="$(Update_Check)"
		getUpdate="$(echo "$updateCheckResult" | cut -d',' -f1)"
		localVers="$(echo "$updateCheckResult" | cut -d',' -f2)"
		serverVer="$(echo "$updateCheckResult" | cut -d',' -f3)"

		if [ "$getUpdate" = "version" ]
		then
			Print_Output true "New version of $SCRIPT_NAME available - updating to $serverVer" "$PASS"
		elif [ "$getUpdate" = "md5" ]
		then
			Print_Output true "MD5 hash of $SCRIPT_NAME does NOT match - downloading updated $serverVer" "$PASS"
		fi

		if [ "$getUpdate" != "false" ]
		then
			if ! Download_File "$SCRIPT_REPO" "${SCRIPT_NAME}.sh" "$SCRIPT_FPATH"
			then
				Print_Output true "$SCRIPT_NAME script file was NOT updated. Download failed." "$ERR"
				Clear_Lock ; return 1
			fi
			chmod 755 "$SCRIPT_FPATH"

			Update_File shared-jy.tar.gz
			Update_File "$LAN_DHCP_SERVER_WEBPAGE"
			_PromptForMountingModifiedCRU_

			Print_Output true "$SCRIPT_NAME was successfully updated" "$PASS"
			Set_Version_Custom_Settings local "$serverVer"
			Set_Version_Custom_Settings server "$serverVer"
			Clear_Lock
			if [ $# -eq 0 ] || [ -z "$1" ]
			then
				exec "$0" postupdate
			elif [ "$1" = "unattended" ]
			then
				exec "$0" postupdate unattended
			fi
			exit 0
		else
			Print_Output true "No new version - latest is $localVers" "$WARN"
			Clear_Lock
		fi
	fi

	if [ "$1" = "force" ]
	then
		if ! Download_File "$SCRIPT_REPO" "${SCRIPT_NAME}.sh" "$SCRIPT_FPATH"
		then
			Print_Output true "$SCRIPT_NAME script was NOT updated. Download failed." "$ERR"
			Clear_Lock ; return 1
		fi
		chmod 755 "$SCRIPT_FPATH"
		serverVer="$(grep '^readonly SCRIPT_VERSION=' "$SCRIPT_FPATH" | grep -m1 -oE "$scriptVersRegExp")"
		Print_Output true "Downloaded the latest version ($serverVer) of $SCRIPT_NAME" "$PASS"

		Update_File shared-jy.tar.gz
		Update_File "$LAN_DHCP_SERVER_WEBPAGE"
		_PromptForMountingModifiedCRU_

		Print_Output true "$SCRIPT_NAME was successfully updated" "$PASS"
		Set_Version_Custom_Settings local "$serverVer"
		Set_Version_Custom_Settings server "$serverVer"
		Clear_Lock
		if [ $# -lt 2 ] || [ -z "$2" ]
		then
			PressEnter
			exec "$0" postupdate
		elif [ "$2" = "unattended" ]
		then
			exec "$0" postupdate unattended
		fi
		exit 0
	fi
}

##-------------------------------------##
## Added by Martinski W. [2026-Feb-18] ##
##-------------------------------------##
ScriptUpdateFromAMTM()
{
    if ! "$doScriptUpdateFromAMTM"
    then
        printf "Automatic script updates via AMTM are currently disabled.\n\n"
        return 1
    fi
    if [ $# -gt 0 ] && [ "$1" = "check" ]
    then return 0
    fi
    Update_Version force unattended
    return "$?"
}

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-06] ##
##----------------------------------------##
Update_File()
{
	if [ "$1" = "$LAN_DHCP_SERVER_WEBPAGE" ]
	then
		webUIupdateOK=false
		tempFileASP="${TEMP_DIR}/${1}.TMP.ASP" ; rm -f "$tempFileASP"
		if [ -s "${SCRIPT_DIR}/$1" ]
		then
			if ! Download_File "$SCRIPT_REPO" "$1" "$tempFileASP"
			then
				Print_Output true "The WebUI file [$1] was NOT updated. Download failed." "$ERR"
				return 1
			fi
			if ! diff -q "$tempFileASP" "${SCRIPT_DIR}/$1" >/dev/null 2>&1
			then
				mv -f "$tempFileASP" "${SCRIPT_DIR}/$1"
				chmod 644 "${SCRIPT_DIR}/$1"
				Print_Output true "New version of $1 was downloaded" "$PASS"
				Mount_WebUI
			fi
			webUIupdateOK=true
			rm -f "$tempFileASP"
		else
			if ! Download_File "$SCRIPT_REPO" "$1" "${SCRIPT_DIR}/$1"
			then
				Print_Output true "The WebUI file [$1] was NOT updated. Download failed." "$ERR"
				return 1
			fi
			webUIupdateOK=true
			Print_Output true "New version of $1 was downloaded" "$PASS"
			Mount_WebUI
		fi
	elif [ "$1" = "shared-jy.tar.gz" ]
	then
		tempFileMD5="${TEMP_DIR}/${1}.TMP.MD5" ; rm -f "$tempFileMD5"
		if ! Download_File "$SHARED_REPO" "${1}.md5" "$tempFileMD5"
		then
			Print_Output true "Download failed for shared archive file [$1]" "$ERR"
			return 1
		fi
		if [ ! -s "${SHARED_DIR}/${1}.md5" ] || \
		   [ "$(cat "${SHARED_DIR}/${1}.md5")" != "$(cat "$tempFileMD5")" ]
		then
			if ! Download_File "$SHARED_REPO" "$1" "${SHARED_DIR}/$1"
			then
				rm -f "$tempFileMD5"
				Print_Output true "Download failed for shared archive file [$1]" "$ERR"
				return 1
			fi
			if tar -xzf "${SHARED_DIR}/$1" -C "$SHARED_DIR"
			then
				mv -f "$tempFileMD5" "${SHARED_DIR}/${1}.md5"
				chmod 644 "${SHARED_DIR}/${1}.md5"
			else
				rm -f "$tempFileMD5" "${SHARED_DIR}/$1"
				Print_Output true "Download failed for shared archive file [$1]" "$ERR"
				return 1
			fi
			rm -f "${SHARED_DIR}/$1"
			_MoveToSharedLibsDir_
			_CheckStuckCmdsConfig_
			Print_Output true "New version of $1 was downloaded" "$PASS"
		else
			_MoveToSharedLibsDir_
			_CheckStuckCmdsConfig_
			rm -f "$tempFileMD5"
		fi
	else
		return 1
	fi
}

Create_Dirs()
{
	if [ ! -d "$SCRIPT_DIR" ]; then
		mkdir -p "$SCRIPT_DIR"
	fi

	if [ ! -d "$SHARED_DIR" ]; then
		mkdir -p "$SHARED_DIR"
	fi

	if [ ! -d "$SHARED_LIBS_DIR" ]; then
		mkdir -p "$SHARED_LIBS_DIR"
	fi

	if [ ! -d "$SCRIPT_WEBPAGE_DIR" ]; then
		mkdir -p "$SCRIPT_WEBPAGE_DIR"
	fi

	if [ ! -d "$SCRIPT_WEB_DIR" ]; then
		mkdir -p "$SCRIPT_WEB_DIR"
	fi
}

##-------------------------------------##
## Added by Martinski W. [2026-Aug-20] ##
##-------------------------------------##
_DOStoUNIX_()
{
    if [ $# -eq 0 ] || [ -z "$1" ] || [ ! -s "$1" ]
    then return 1 ; fi
    if grep -q "$(printf '\r\n')" "$1" 2>/dev/null
    then dos2unix "$1" ; fi
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-24] ##
##-------------------------------------##
_CheckStuckCmdsConfig_()
{
	if [ ! -s "$WL_CmdHandlerLIB" ] || [ ! -s "$NVRAM_CmdHandlerLIB" ]
	then return 1
	fi
    [ ! -f "$StuckCmdsCONFIG" ] && printf '' > "$StuckCmdsCONFIG"

	if [ -s "$StuckCmdsCONFIG" ]
	then
		chmod 644 "$StuckCmdsCONFIG"
		_DOStoUNIX_ "$StuckCmdsCONFIG"

		if ! grep -q '^USE_WL_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG"
		then
			{
			   echo "# To handle stuck 'wl' commands #"
			   printf "USE_WL_CMD_HANDLR_LIB=true\n\n"
			} >> "$StuckCmdsCONFIG"
		fi
		if ! grep -qE '^USE_WL_CMD_HANDLR_LIB=(true|false)$' "$StuckCmdsCONFIG"
		then
			sed -i 's/^USE_WL_CMD_HANDLR_LIB=.*/USE_WL_CMD_HANDLR_LIB=true/' "$StuckCmdsCONFIG"
		fi

		if ! grep -q '^USE_NVRAM_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG"
		then
			{
			   echo "# To handle stuck 'nvram' commands #"
			   printf "USE_NVRAM_CMD_HANDLR_LIB=true\n\n"
			} >> "$StuckCmdsCONFIG"
		fi
		if ! grep -qE '^USE_NVRAM_CMD_HANDLR_LIB=(true|false)$' "$StuckCmdsCONFIG"
		then
			sed -i 's/^USE_NVRAM_CMD_HANDLR_LIB=.*/USE_NVRAM_CMD_HANDLR_LIB=true/' "$StuckCmdsCONFIG"
		fi
	else
		{
		   echo "# To handle stuck 'wl' commands #"
		   printf "USE_WL_CMD_HANDLR_LIB=true\n\n"
		   echo "# To handle stuck 'nvram' commands #"
		   printf "USE_NVRAM_CMD_HANDLR_LIB=true\n\n"
		} > "$StuckCmdsCONFIG"
		chmod 644 "$StuckCmdsCONFIG"
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_CheckForWirelessRadioEnabled_()
{
    local wifiRadioEnabled=false
    local wifiIFname  wifiRadioStatus

    if [ -z "$wifiIFnameList" ]
    then
        Print_Output true "Wireless Interface List *NOT* found." "$ERR"
        return 1
    fi
    for wifiIFname in $wifiIFnameList
    do
        wifiRadioStatus="$($WL_Cmd -i "$wifiIFname" bss 2>/dev/null)"
        if [ "$wifiRadioStatus" = "up" ]
        then
            wifiRadioEnabled=true
            break
        fi
    done
    "$wifiRadioEnabled" && return 0

    ! "$isInteractiveMenuMode" && \
    Print_Output true "Wireless Radios are *NOT* enabled." "$WARN"
    return 1
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Get_ActiveGuestNetwork_VirtualInterfaces_()
{
    local gnInfoStr1  gnInfoStr2  gnInfoNum1  gnInfoNum2
    gnListOfIFaces=""

    gnInfoStr1="$(ifconfig | grep -E "^$guestNetIFaces1RegExp")"
    gnInfoStr2="$(ip route show | grep -E "$guestNetIFaces2RegExp")"

    if ! _CheckForWirelessRadioEnabled_ && \
       [ "${#gnInfoStr1}" -eq 0 ] && [ "${#gnInfoStr2}" -eq 0 ]
    then
        ! "$isInteractiveMenuMode" && \
        Print_Output true "Guest Network Interfaces *NOT* found." "$WARN"
        return 1
    fi

    gnInfoNum1="$(echo "$gnInfoStr1" | wc -l)"
    gnInfoNum2="$(echo "$gnInfoStr2" | wc -l)"

    if [ "${#gnInfoStr1}" -gt 0 ] && \
       [ "${#gnInfoStr2}" -gt 0 ] && \
       [ "$gnInfoNum1" -eq "$gnInfoNum2" ]
    then
        gnListOfIFaces="$(echo "$gnInfoStr1" | awk -F' ' '{print $1}')"
    else
        gnListOfIFaces="$(echo "$gnInfoStr2" | awk -F' ' '{print $3}')"
    fi
    [ -n "$gnListOfIFaces" ] && return 0

    Print_Output LogOnly "List of Guest Network Interfaces is EMPTY." "$ERR"
    return 1
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Init_GuestNetworkAllow_VarsConfig_()
{
    {
       echo "LAN_Domain='TBD'"
       echo "${dhcpGuestNetAllowVarKey}=false"
    } > "$dhcpGuestNetConfigFPath"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Init_GuestNetCheck_Status_()
{
   echo "var guestNetCheckStatus = 'INIT';" > "$guestNetCheckJSfilePath"
}

##-------------------------------------##
## Added by Martinski W. [2025-Aug-30] ##
##-------------------------------------##
gnCheckCallLevel=0
gnCheckLastStatusID="INIT"

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Update_GuestNetCheck_Status_()
{
    if [ $# -eq 0 ] || [ -z "$1" ]
    then return 1
    fi
    if [ ! -s "$guestNetCheckJSfilePath" ]
    then
        _Init_GuestNetCheck_Status_
    fi

    case "$1" in
        DONE)
            [ "$gnCheckCallLevel" -gt 0 ] && \
            gnCheckCallLevel="$((gnCheckCallLevel - 1))"
            ;;
        InProgress)
            gnCheckCallLevel="$((gnCheckCallLevel + 1))"
            ;;
    esac

    if { [ "$1" = "DONE" ] && [ "$gnCheckCallLevel" -gt 0 ] ; } || \
       grep -qE "guestNetCheckStatus = '$1';" "$guestNetCheckJSfilePath" || \
       { [ "$1" = "INIT" ] && [ "$gnCheckLastStatusID" = "InProgress" ] ; }
    then return 0
    fi
    gnCheckLastStatusID="$1"
    echo "var guestNetCheckStatus = '$1';" > "$guestNetCheckJSfilePath"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Init_ActiveGuestNetwork_SubnetInfo_()
{
   {
      echo 'var foundActiveGuestNetworks = false;'
      echo 'var allowGuestNet_IP_Reservation = false;'
      echo 'var guestNetwork_SubnetInfoArray = [];' 
   } > "$guestNetInfoJSfilePath"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-06] ##
##-------------------------------------##
_Is_DHCP_Static_IPs_Enabled_()
{
   if [ "$($NVRAM_Cmd get dhcp_static_x)" = "1" ]
   then
       echo "true" ; return 0
   else
       echo "false" ; return 1
   fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Set_FoundActiveGuestNetworks_()
{
   if [ $# -eq 0 ] || [ -z "$1" ] || \
      ! echo "$1" | grep -qE '^(true|false)$' || \
      [ ! -s "$guestNetInfoJSfilePath" ]
   then
       _Init_ActiveGuestNetwork_SubnetInfo_
       return 1
   fi

   if ! grep -qE '^var foundActiveGuestNetworks =' "$guestNetInfoJSfilePath"
   then
       sed -i "1 i var foundActiveGuestNetworks = ${1};" "$guestNetInfoJSfilePath"
   else
       sed -i "s/^var foundActiveGuestNetworks =.*/var foundActiveGuestNetworks = ${1};/" "$guestNetInfoJSfilePath"
   fi
   return 0
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Set_AllowGuestNetwork_IP_Reservations_()
{
    if [ $# -eq 0 ] || [ -z "$1" ] || \
       ! echo "$1" | grep -qE '^(true|false)$' || \
       [ ! -s "$guestNetInfoJSfilePath" ]
    then
        _Init_ActiveGuestNetwork_SubnetInfo_
        return 1
    fi

    if ! grep -qE '^var allowGuestNet_IP_Reservation =' "$guestNetInfoJSfilePath"
    then
        sed -i "2 i var allowGuestNet_IP_Reservation = ${1};" "$guestNetInfoJSfilePath"
    else
        sed -i "s/^var allowGuestNet_IP_Reservation =.*/var allowGuestNet_IP_Reservation = ${1};/" "$guestNetInfoJSfilePath"
    fi

    if "$1"
    then _Check_ActiveGuestNetwork_SubnetInfo_
    fi
    return 0
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_AllowGuestNetwork_IP_Reservations_()
{
    if [ $# -eq 0 ] || [ -z "$1" ]
    then return 1
    fi
    local setVerboseMode=true  prevStatusFlag="NONE"  stateFlag=""

    [ "$1" != "check" ] && _Update_GuestNetCheck_Status_ INIT

    if [ $# -gt 1 ] && [ -n "$2" ] && \
       echo "$2" | grep -qE "^(true|false)$"
    then setVerboseMode="$2"
    fi

    if [ ! -s "$dhcpGuestNetConfigFPath" ] || \
       ! grep -qE "^${dhcpGuestNetAllowVarKey}=(true|false)$" "$dhcpGuestNetConfigFPath"
    then
        _Init_GuestNetworkAllow_VarsConfig_
    elif [ "$1" != "check" ]
    then
        prevStatusFlag="$(_AllowGuestNetwork_IP_Reservations_ check)"
    fi

    case "$1" in
        check)
            stateFlag="$(grep -E "^${dhcpGuestNetAllowVarKey}=.*" "$dhcpGuestNetConfigFPath" | cut -d'=' -f2)"
            ;;
        reset)
            echo "${dhcpGuestNetAllowVarKey}=false" > "$dhcpGuestNetConfigFPath"
            _Update_GuestNetCheck_Status_ InProgress
            _Set_AllowGuestNetwork_IP_Reservations_ false
            if [ "$prevStatusFlag" != "false" ] || \
               ! "$(_Is_DHCP_Static_IPs_Enabled_)"
            then Process_DHCP_Clients true
            fi
            _Update_GuestNetCheck_Status_ DONE
            ;;
        enable)
            sed -i "s/^${dhcpGuestNetAllowVarKey}=.*/${dhcpGuestNetAllowVarKey}=true/" "$dhcpGuestNetConfigFPath"
            _Update_GuestNetCheck_Status_ InProgress
            _Set_AllowGuestNetwork_IP_Reservations_ true
            if [ "$prevStatusFlag" != "true" ]
            then Process_DHCP_Clients true
            fi
            _Update_GuestNetCheck_Status_ DONE
            ;;
        disable)
            sed -i "s/^${dhcpGuestNetAllowVarKey}=.*/${dhcpGuestNetAllowVarKey}=false/" "$dhcpGuestNetConfigFPath"
            _Update_GuestNetCheck_Status_ InProgress
            _Set_AllowGuestNetwork_IP_Reservations_ false
            if [ "$prevStatusFlag" != "false" ] || \
               ! "$(_Is_DHCP_Static_IPs_Enabled_)"
            then Process_DHCP_Clients true
            fi
            _Update_GuestNetCheck_Status_ DONE
            ;;
    esac

    [ "$1" = "check" ] && echo "$stateFlag"
    return 0
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Get_DHCP_NetworkTagStr_()
{
    if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ]
    then return 1
    fi
    local dnsmasqFileStr="/etc/dnsmasq.conf"
    local dhcpOptionStr1  dhcpOptionStr2  dhcpRangeStr1  dhcpRangeStr2
    local theIPaddr3  ipAddr3str  ipAddr4str  ifaceNameStr  dhcpNoIFaceID

    if [ "$fwInstalledBaseVers" -ge 3006 ] && [ "$2" != "MainLAN" ]
    then dnsmasqFileStr="/etc/dnsmasq*.conf"
    fi
    dnsmasqIndxNum=""
    dhcpNetwkTagID=""

    ipAddr4str="$(_EscapeChars_ "$1")"
    theIPaddr3="$(echo "$1" | cut -d'.' -f1-3)"
    ipAddr3str="$(_EscapeChars_ "$theIPaddr3")"

    if [ "$2" = "MainLAN" ]
    then ifaceNameStr="lan"
    else ifaceNameStr="$(_EscapeChars_ "$2")"
    fi

    for dnsmasqFile in $(ls -1 $dnsmasqFileStr 2>/dev/null)
    do
        dhcpNoIFaceID="$(grep -E "^no-dhcp-interface=${ifaceNameStr}\b" "$dnsmasqFile")"
        dhcpRangeStr1="$(grep -E "^dhcp-range=.*,${ipAddr3str}[.].*," "$dnsmasqFile")"
        dhcpRangeStr2="$(grep -E "^dhcp-range=(set:)?${ifaceNameStr},${ipAddr3str}[.].*," "$dnsmasqFile")"
        dhcpOptionStr1="$(grep -E "^dhcp-option=.*,(3|option:router),${ipAddr4str}([,].*)?$" "$dnsmasqFile")"
        dhcpOptionStr2="$(grep -E "^dhcp-option=(tag:)?${ifaceNameStr},(3|option:router),${ipAddr4str}([,].*)?$" "$dnsmasqFile")"

        if [ -z "$dhcpNoIFaceID" ] && \
           [ -z "$dhcpOptionStr1" ] && [ -z "$dhcpRangeStr1" ] && \
           [ -z "$dhcpOptionStr2" ] && [ -z "$dhcpRangeStr2" ]
        then continue
        fi
        if [ -n "$dhcpOptionStr2" ]
        then
            dhcpNetwkTagID="$(echo "$dhcpOptionStr2" | cut -d'=' -f2 | cut -d',' -f1)"
            if echo "$dhcpNetwkTagID" | grep -qE "^tag:.*"
            then
                dhcpNetwkTagID="$(echo "$dhcpNetwkTagID" | cut -d':' -f2)"
            fi
        fi
        if [ -z "$dhcpNetwkTagID" ] && [ -n "$dhcpOptionStr1" ]
        then
            dhcpNetwkTagID="$(echo "$dhcpOptionStr1" | cut -d'=' -f2 | cut -d',' -f1)"
            if echo "$dhcpNetwkTagID" | grep -qE "^tag:.*"
            then
                dhcpNetwkTagID="$(echo "$dhcpNetwkTagID" | cut -d':' -f2)"
            fi
        fi
        if [ -z "$dhcpNetwkTagID" ] && [ -n "$dhcpRangeStr2" ]
        then
            dhcpNetwkTagID="$(echo "$dhcpRangeStr2" | cut -d'=' -f2 | cut -d',' -f1)"
            if echo "$dhcpNetwkTagID" | grep -qE "^set:.*"
            then
                dhcpNetwkTagID="$(echo "$dhcpNetwkTagID" | cut -d':' -f2)"
            fi
        fi
        if [ -z "$dhcpNetwkTagID" ] && [ -n "$dhcpRangeStr1" ]
        then
            dhcpNetwkTagID="$(echo "$dhcpRangeStr1" | cut -d'=' -f2 | cut -d',' -f1)"
            if echo "$dhcpNetwkTagID" | grep -qE "^set:.*"
            then
                dhcpNetwkTagID="$(echo "$dhcpNetwkTagID" | cut -d':' -f2)"
            fi
        fi
        if [ -n "$dhcpNetwkTagID" ] && \
           echo "$dnsmasqFile" | grep -qE '/etc/dnsmasq-[1-9][0-9]?[.]conf'
        then
            dnsmasqIndxNum="$(echo "$dnsmasqFile" | cut -d'-' -f2 | cut -d'.' -f1)"
        fi
        if [ -z "$dhcpNetwkTagID" ] && [ -n "$dhcpNoIFaceID" ]
        then
            [ "$fwInstalledBaseVers" -ge 3006 ] && \
            dhcpNetwkTagID="$(echo "$dhcpNoIFaceID" | cut -d'=' -f2)"
            ##OFF## dnsmasqIndxNum=ZERO  #*WITHOUT* DHCP Server??#
        fi
    done

    [ -z "$dhcpNetwkTagID" ] && dhcpNetwkTagID=NONE
    [ -z "$dnsmasqIndxNum" ] && dnsmasqIndxNum=ZERO
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Add_GuestNetwork_SubnetInfo_()
{
    local gnIFaceVarDef="GNIFACE_${gnIFaceName}"
    local gnIFaceInfoDef  dhcpNetwkTagID=NONE  dnsmasqIndxNum=ZERO
    local gnIFaceVarDefStr  gnIFaceInfoDefStr

    _Get_DHCP_NetworkTagStr_ "$gnStartIPadd" "$gnIFaceName"
    gnIFaceInfoDef="${gnIFaceVarDef}=${gnStartIPadd},${gnSubnetMask},${gnSubnetCIDR},${dhcpNetwkTagID},${dnsmasqIndxNum}"

    gnIFaceVarDefStr="$(_EscapeChars_ "gnIFaceVarDef")"
    gnIFaceInfoDefStr="$(_EscapeChars_ "gnIFaceInfoDef")"

    if [ "$dhcpNetwkTagID" = "NONE" ] || \
       { [ "$fwInstalledBaseVers" -ge 3006 ] && [ "$dnsmasqIndxNum" = "ZERO" ] ; }
    then
        if grep -qE "^${gnIFaceVarDefStr}=.*" "$dhcpGuestNetConfigFPath" 
        then
            sed -i "/^${gnIFaceVarDefStr}=.*/d" "$dhcpGuestNetConfigFPath"
        fi
        return 1
    fi
    if grep -qE "^${gnIFaceInfoDefStr}$" "$dhcpGuestNetConfigFPath"
    then return 0
    fi
    if ! grep -qE "^${gnIFaceVarDefStr}=.*" "$dhcpGuestNetConfigFPath" 
    then
        echo "$gnIFaceInfoDef" >> "$dhcpGuestNetConfigFPath"
    else
        sed -i "s~^${gnIFaceVarDefStr}=.*~${gnIFaceInfoDef}~" "$dhcpGuestNetConfigFPath"
    fi
    return 0
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-06] ##
##-------------------------------------##
_Reset_GuestNetwork_SubnetInfo_()
{
    if [ ! -s "$dhcpGuestNetConfigFPath" ] || \
       ! grep -qE "^GNIFACE_${guestNetIFaces0RegExp}=" "$dhcpGuestNetConfigFPath"
    then return 0
    fi
    sed -i '/^GNIFACE_.*=.*/d' "$dhcpGuestNetConfigFPath"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Get_GuestNetwork_SubnetInfo_()
{
    if [ ! -s "$dhcpGuestNetConfigFPath" ] || \
       ! grep -qE "^GNIFACE_${guestNetIFaces0RegExp}=.+" "$dhcpGuestNetConfigFPath"
    then echo ; return 1
    fi
    grep -E "^GNIFACE_${guestNetIFaces0RegExp}=.+" "$dhcpGuestNetConfigFPath"
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-10] ##
##-------------------------------------##
_GetNetwork_LAN_DomainInfo_()
{
    if [ ! -s "$dhcpGuestNetConfigFPath" ] || \
       ! grep -qE '^LAN_Domain=.+' "$dhcpGuestNetConfigFPath"
    then echo ; return 1
    fi
    grep -E '^LAN_Domain=.+' "$dhcpGuestNetConfigFPath" | cut -d'=' -f2- | sed "s/['\"]//g"
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-10] ##
##-------------------------------------##
_SetNetwork_LAN_DomainInfo_()
{
    if [ ! -s "$dhcpGuestNetConfigFPath" ]
    then
        echo "LAN_Domain='${LAN_DomainName}'" > "$dhcpGuestNetConfigFPath"
    elif ! grep -qE '^LAN_Domain=.*' "$dhcpGuestNetConfigFPath"
    then
        sed -i "1 i LAN_Domain='${LAN_DomainName}'" "$dhcpGuestNetConfigFPath"
    else
        sed -i "s/^LAN_Domain=.*/LAN_Domain='${LAN_DomainName}'/" "$dhcpGuestNetConfigFPath"
    fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
Create_DHCP_GuestNetworkConfig()
{
    if [ ! -s "$dhcpGuestNetConfigFPath" ] || \
       ! grep -qE "^${dhcpGuestNetAllowVarKey}=(true|false)$" "$dhcpGuestNetConfigFPath"
    then
        _Init_GuestNetworkAllow_VarsConfig_
    fi
    if [ ! -s "$guestNetInfoJSfilePath" ]
    then
        _Init_ActiveGuestNetwork_SubnetInfo_
    fi
    if [ ! -s "$guestNetCheckJSfilePath" ]
    then
        _Init_GuestNetCheck_Status_
    fi
    ln -sf "$guestNetInfoJSfilePath" "${SCRIPT_WEB_DIR}/$guestNetInfoJSfileName" 2>/dev/null
}

##----------------------------------------##
## Modified by Martinski W. [2023-May-28] ##
##----------------------------------------##
Create_DHCP_LeaseConfig()
{
    Check_DHCP_LeaseTime && nvram commit
    ln -sf "$SCRIPT_DHCP_LEASE_CONF" "${SCRIPT_WEB_DIR}/${DHCP_LEASE_FILE}.htm" 2>/dev/null
}

##----------------------------------------##
## Modified by Martinski W. [2023-Apr-16] ##
##----------------------------------------##
Create_CustomUserIconsConfig()
{
    Check_CustomUserIconsConfig
    ln -sf "$SCRIPT_USER_ICONS_CONFIG" "${SCRIPT_WEB_DIR}/${userIconsSavedCFGname}.htm" 2>/dev/null
    ln -sf "$SCRIPT_USER_ICONS_STATUS" "${SCRIPT_WEB_DIR}/${userIconsSavedSTAname}.htm" 2>/dev/null
    ln -sf "$SCRIPT_USER_ICONS_BKPLST" "${SCRIPT_WEB_DIR}/${userIconsSavedBKPList}.htm" 2>/dev/null
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Create_Symlinks()
{
	rm -rf "${SCRIPT_WEB_DIR:?}/"* 2>/dev/null

	ln -sf "$DHCP_Clients_LIST" "${SCRIPT_WEB_DIR}/DHCP_clients.htm" 2>/dev/null
	Create_DHCP_LeaseConfig
	Create_CustomUserIconsConfig
	Create_DHCP_GuestNetworkConfig

	[ ! -L "$SHARED_WEB_DIR" ] && \
	ln -snf "$SHARED_DIR" "$SHARED_WEB_DIR" 2>/dev/null
}

##----------------------------------------##
## Modified by Martinski W. [2025-Aug-23] ##
##----------------------------------------##
Auto_ServiceEvent()
{
	local theScriptFilePath="$SCRIPT_FPATH"
	case "$1" in
		create)
			if [ -s "${JFFS_SCRIPTS}/service-event" ]
			then
				STARTUPLINECOUNT="$(grep -c '# '"$SCRIPT_NAME" "${JFFS_SCRIPTS}/service-event")"
				STARTUPLINECOUNTEX="$(grep -cx 'if echo "$2" | /bin/grep -q "'"$SCRIPT_NAME"'" || { \[ "$1" = "restart" \] && \[ "$2" = "wireless" \]; }; then { '"$theScriptFilePath"' service_event "$@" & }; fi # '"$SCRIPT_NAME" "${JFFS_SCRIPTS}/service-event")"

				if [ "$STARTUPLINECOUNT" -gt 1 ] || { [ "$STARTUPLINECOUNTEX" -eq 0 ] && [ "$STARTUPLINECOUNT" -gt 0 ]; }
				then
					sed -i -e '/# '"$SCRIPT_NAME"'/d' "${JFFS_SCRIPTS}/service-event"
				fi
				if [ "$STARTUPLINECOUNTEX" -eq 0 ]
				then
					{
					   echo 'if echo "$2" | /bin/grep -q "'"$SCRIPT_NAME"'" || { [ "$1" = "restart" ] && [ "$2" = "wireless" ]; }; then { '"$theScriptFilePath"' service_event "$@" & }; fi # '"$SCRIPT_NAME"
					} >> "${JFFS_SCRIPTS}/service-event"
				fi
			else
				{
				   echo "#!/bin/sh" ; echo
				   echo 'if echo "$2" | /bin/grep -q "'"$SCRIPT_NAME"'" || { [ "$1" = "restart" ] && [ "$2" = "wireless" ]; }; then { '"$theScriptFilePath"' service_event "$@" & }; fi # '"$SCRIPT_NAME"
				   echo
				} > "${JFFS_SCRIPTS}/service-event"
			fi
			chmod 755 "${JFFS_SCRIPTS}/service-event"
		;;
		delete)
			if [ -s "${JFFS_SCRIPTS}/service-event" ]
			then
				STARTUPLINECOUNT="$(grep -c '# '"$SCRIPT_NAME" "${JFFS_SCRIPTS}/service-event")"
				if [ "$STARTUPLINECOUNT" -gt 0 ]
				then
					sed -i -e '/# '"$SCRIPT_NAME"'/d' "${JFFS_SCRIPTS}/service-event"
				fi
			fi
		;;
	esac
}

##----------------------------------------##
## Modified by Martinski W. [2026-Apr-15] ##
##----------------------------------------##
Auto_Startup()
{
	case $1 in
		create)
			if [ -s "${JFFS_SCRIPTS}/services-start" ]
			then
				STARTUPLINECOUNT="$(grep -c '# '"$SCRIPT_NAME" "${JFFS_SCRIPTS}/services-start")"
				STARTUPLINECOUNTEX="$(grep -cx "$SCRIPT_FPATH startup"' "$@" & # '"$SCRIPT_NAME" "${JFFS_SCRIPTS}/services-start")"

				if [ "$STARTUPLINECOUNT" -gt 1 ] || { [ "$STARTUPLINECOUNTEX" -eq 0 ] && [ "$STARTUPLINECOUNT" -gt 0 ]; }
				then
					sed -i -e '/# '"$SCRIPT_NAME"'/d' "${JFFS_SCRIPTS}/services-start"
				fi
				if [ "$STARTUPLINECOUNTEX" -eq 0 ]; then
					echo "$SCRIPT_FPATH startup"' "$@" & # '"$SCRIPT_NAME" >> "${JFFS_SCRIPTS}/services-start"
				fi
			else
				{
				   echo "#!/bin/sh" ; echo
				   echo "$SCRIPT_FPATH startup"' "$@" & # '"$SCRIPT_NAME"
				   echo
				} > "${JFFS_SCRIPTS}/services-start"
			fi
			chmod 755 "${JFFS_SCRIPTS}/services-start"
		;;
		delete)
			if [ -s "${JFFS_SCRIPTS}/services-start" ]
			then
				STARTUPLINECOUNT="$(grep -c '# '"$SCRIPT_NAME" "${JFFS_SCRIPTS}/services-start")"
				if [ "$STARTUPLINECOUNT" -gt 0 ]
				then
					sed -i -e '/# '"$SCRIPT_NAME"'/d' "${JFFS_SCRIPTS}/services-start"
				fi
			fi
		;;
	esac
}

##------------------------------------------##
## Modified by ExtremeFiretop [2026-Dec-02] ##
##------------------------------------------##
# Ensure an existing DNSMasq configuration ends with a newline.
_Ensure_DNSMasqConfigNewline_()
{
    [ -s "$1" ] || return 0
    local lineCOUNT  recordCOUNT
    lineCOUNT="$(wc -l < "$1")" || return 1
    recordCOUNT="$(grep -c '^' "$1")" || return 1
    # wc counts newlines; grep also counts an unterminated last line.
    if [ "$lineCOUNT" -lt "$recordCOUNT" ]
    then
        printf '\n' >> "$1" || return 1
        dnsmasqConfigCHANGED=true
    fi
    return 0
}

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-12] ##
##----------------------------------------##
Auto_DNSMASQ_Handler()
{
	if [ $# -eq 0 ] || [ -z "$1" ]
	then return 1
	fi
	local theCommenTagStr  configAddFilePREV
	local configAddFileORIG="${configAddFilePath}.ORIG.BKUP"
    local configAddFileTEMP="${configAddFilePath}.TEMP.$$.BKUP"

	case $1 in
		create)
			configAddFilePREV="${configAddFilePath}.PREV.BKUP"

			if [ -s "$configAddFileORIG" ]
			then
				cp -fp "$configAddFileORIG" "$configAddFilePREV"
				#---------------------------------------------------------------------------#
				theCommenTagStr="# $ADDN_HostsComntTag"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
				fi
				theCommenTagStr="#${ADDN_HostsComntTag}#"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				directiveCOUNT="$(grep -cx "^$ADDN_HostsDirctive" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 1 ] || \
				   { [ "$directiveCOUNT" -eq 0 ] && [ "$commentCOUNT" -gt 0 ] ; } || \
				   { [ ! -s "$ADDN_HostsFilePath" ] && [ "$commentCOUNT" -gt 0 ] ; } || \
				   { [ ! -s "$ADDN_HostsFilePath" ] && [ "$directiveCOUNT" -gt 0 ] ; }
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					sed -i -e "\\~^${ADDN_HostsDirctive}.*~d" "$configAddFileORIG"
				fi

				directiveCOUNT="$(grep -cx "^$ADDN_HostsDirctive" "$configAddFileORIG")"
				if [ -s "$ADDN_HostsFilePath" ]
				then
					if [ "$directiveCOUNT" -eq 0 ]
					then
						cp -fp "$configAddFileORIG" "$configAddFileTEMP"
						{
						   echo "$theCommenTagStr"
						   if [ -n "$addDomainNameDirective" ] && \
						      ! grep -q "^${addDomainNameDirective}$" "$configAddFileTEMP"
						   then echo "$addDomainNameDirective"
						   fi
						   if [ -n "$addLocalDomainDirctive" ] && \
						      ! grep -q "^${addLocalDomainDirctive}$" "$configAddFileTEMP"
						   then echo "$addLocalDomainDirctive"
						   fi
						   if [ -n "$addExpandHostsDirctive" ] && \
						      ! grep -wq "^$addExpandHostsDirctive" "$configAddFileTEMP"
						   then echo "$addExpandHostsDirctive"
						   fi
						   if [ -n "$addLocalizeQueries" ] && \
						      ! grep -wq "^$addLocalizeQueries" "$configAddFileTEMP"
						   then echo "$addLocalizeQueries"
						   fi
						   echo "$ADDN_HostsDirctive"
						} >> "$configAddFileORIG"
						rm -f "$configAddFileTEMP"
						dnsmasqConfigCHANGED=true
					elif grep -q "^$theCommenTagStr" "$configAddFileORIG"
                    then
						if [ -n "$addDomainNameDirective" ] && \
						   ! grep -q "^${addDomainNameDirective}$" "$configAddFileORIG"
						then
							dnsmasqConfigCHANGED=true
							sed -i "/^${theCommenTagStr}/a $addDomainNameDirective" "$configAddFileORIG"
						fi
						if [ -n "$addLocalDomainDirctive" ] && \
						   ! grep -q "^${addLocalDomainDirctive}$" "$configAddFileORIG"
						then
							dnsmasqConfigCHANGED=true
							sed -i "/^${theCommenTagStr}/a $addLocalDomainDirctive" "$configAddFileORIG"
						fi
						if [ -n "$addExpandHostsDirctive" ] && \
						   ! grep -wq "^$addExpandHostsDirctive" "$configAddFileORIG"
						then
							dnsmasqConfigCHANGED=true
							sed -i "/^${theCommenTagStr}/a $addExpandHostsDirctive" "$configAddFileORIG"
						fi
						if [ -n "$addLocalizeQueries" ] && \
						   ! grep -wq "^$addLocalizeQueries" "$configAddFileORIG"
						then
							dnsmasqConfigCHANGED=true
							sed -i "/^${theCommenTagStr}/a $addLocalizeQueries" "$configAddFileORIG"
						fi
					fi
				fi

				#---------------------------------------------------------------------------#
				theCommenTagStr="# $DHCP_HostsComntTag"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
				fi
				theCommenTagStr="#${DHCP_HostsComntTag}#"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				directiveCOUNT="$(grep -cx "^$DHCP_HostsDirctive" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 1 ] || \
				   { [ "$directiveCOUNT" -eq 0 ] && [ "$commentCOUNT" -gt 0 ] ; } || \
				   { [ ! -s "$DHCP_HostsFilePath" ] && [ "$commentCOUNT" -gt 0 ] ; } || \
                   { [ ! -s "$DHCP_HostsFilePath" ] && [ "$directiveCOUNT" -gt 0 ] ; }
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					sed -i -e "\\~^${DHCP_HostsDirctive}.*~d" "$configAddFileORIG"
				fi

				directiveCOUNT="$(grep -cx "^$DHCP_HostsDirctive" "$configAddFileORIG")"
				if [ "$directiveCOUNT" -eq 0 ] && [ -s "$DHCP_HostsFilePath" ]
				then
					{
					   echo "#${DHCP_HostsComntTag}#"
					   echo "$DHCP_HostsDirctive" 
					} >> "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				#---------------------------------------------------------------------------#
				theCommenTagStr="# $DHCP_OptnsComntTag"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
				fi
				theCommenTagStr="#${DHCP_OptnsComntTag}#"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				directiveCOUNT="$(grep -cx "^$DHCP_OptnsDirctive" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 1 ] || \
				   { [ "$directiveCOUNT" -eq 0 ] && [ "$commentCOUNT" -gt 0 ] ; } || \
				   { [ ! -s "$DHCP_OptnsFilePath" ] && [ "$commentCOUNT" -gt 0 ] ; } || \
				   { [ ! -s "$DHCP_OptnsFilePath" ] && [ "$directiveCOUNT" -gt 0 ] ; }
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					sed -i -e "\\~^${DHCP_OptnsDirctive}.*~d" "$configAddFileORIG"
				fi

				directiveCOUNT="$(grep -cx "^$DHCP_OptnsDirctive" "$configAddFileORIG")"
				if [ "$directiveCOUNT" -eq 0 ] && [ -s "$DHCP_OptnsFilePath" ]
				then
					{
					   echo "#${DHCP_OptnsComntTag}#"
					   echo "$DHCP_OptnsDirctive" 
					} >> "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi
				#---------------------------------------------------------------------------#
				if [ ! -s "$configAddFileORIG" ] || \
				   ! diff -q "$configAddFilePREV" "$configAddFileORIG" >/dev/null 2>&1
				then
					dnsmasqConfigCHANGED=true
				fi
				[ -s "$configAddFileORIG" ] && \
				mv -f "$configAddFileORIG" "$configAddFilePath" 2>/dev/null
				rm -f "$configAddFilePREV" "$configAddFileORIG"
			else
				{
				   if [ -s "$ADDN_HostsFilePath" ]
				   then
				       echo "#${ADDN_HostsComntTag}#"
					   if [ -n "$addDomainNameDirective" ]
					   then echo "$addDomainNameDirective"
					   fi
					   if [ -n "$addLocalDomainDirctive" ]
					   then echo "$addLocalDomainDirctive"
					   fi
					   if [ -n "$addExpandHostsDirctive" ]
					   then echo "$addExpandHostsDirctive"
					   fi
					   if [ -n "$addLocalizeQueries" ]
					   then echo "$addLocalizeQueries"
					   fi
				       echo "$ADDN_HostsDirctive"
				   fi
				   if [ -s "$DHCP_HostsFilePath" ]
				   then
				       echo "#${DHCP_HostsComntTag}#"
				       echo "$DHCP_HostsDirctive"
				   fi
				   if [ -s "$DHCP_OptnsFilePath" ]
				   then
				       echo "#${DHCP_OptnsComntTag}#"
				       echo "$DHCP_OptnsDirctive"
				   fi
				} > "$configAddFilePath"
				if [ -s "$configAddFilePath" ]
				then 
					dnsmasqConfigCHANGED=true
					chmod 0644 "$configAddFilePath"
				fi
			fi
			[ ! -s "$configAddFilePath" ] && rm -f "$configAddFilePath"
		;;
		delete)
			if [ -s "$configAddFileORIG" ]
			then
				theCommenTagStr="#${ADDN_HostsComntTag}#"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi
				theCommenTagStr="# $ADDN_HostsComntTag"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				directiveCOUNT="$(grep -c "^$ADDN_HostsDirctive" "$configAddFileORIG")"
				if [ "$directiveCOUNT" -gt 0 ]
				then
					sed -i -e "\\~^${ADDN_HostsDirctive}.*~d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				#-------------------------------------------------------------------------#
				theCommenTagStr="#${DHCP_HostsComntTag}#"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi
				theCommenTagStr="# $DHCP_HostsComntTag"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				directiveCOUNT="$(grep -c "^$DHCP_HostsDirctive" "$configAddFileORIG")"
				if [ "$directiveCOUNT" -gt 0 ]
				then
					sed -i -e "\\~^${DHCP_HostsDirctive}.*~d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				#-------------------------------------------------------------------------#
				theCommenTagStr="#${DHCP_OptnsComntTag}#"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi
				theCommenTagStr="# $DHCP_OptnsComntTag"
				commentCOUNT="$(grep -c "$theCommenTagStr" "$configAddFileORIG")"
				if [ "$commentCOUNT" -gt 0 ]
				then
					sed -i -e "/${theCommenTagStr}/d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				directiveCOUNT="$(grep -c "^$DHCP_OptnsDirctive" "$configAddFileORIG")"
				if [ "$directiveCOUNT" -gt 0 ]
				then
					sed -i -e "\\~^${DHCP_OptnsDirctive}.*~d" "$configAddFileORIG"
					dnsmasqConfigCHANGED=true
				fi

				#-------------------------------------------------------------------------#
				[ -s "$configAddFileORIG" ] && \
				mv -f "$configAddFileORIG" "$configAddFilePath" 2>/dev/null
				rm -f "$configAddFileORIG"
			fi
			[ ! -s "$configAddFilePath" ] && rm -f "$configAddFilePath"
		;;
	esac
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-13] ##
##-------------------------------------##
_SetUp_DNSMasqConfigAddFiles_()
{
    if [ "$fwInstalledBaseVers" -lt 3006 ]
    then return
    fi
    local configAddRegExp  configAddFPath  configFName
    local hostsnAddRegExp="addn-hosts=${SCRIPT_DIR}/.hostnames_"
    local domainOptRegExp=""  localxDomainOpt=""

    if [ -n "$LAN_DomainName" ]
    then
        localxDomainOpt="local=/${LAN_DomainName}/"
        domainOptRegExp="domain=${LAN_DomainName}[[:blank:]]*"
    fi

    configAddRegExp="${JFFS_Configs_Dir}/dnsmasq-*.conf.add"
    for configAddFPath in $(ls -1 $configAddRegExp 2>/dev/null)
    do
        configFName="$(basename "$configAddFPath")"
        if [ ! -s "$configAddFPath" ] || \
           ! echo "$configFName" | grep -qE '^dnsmasq-[1-9][0-9]?[.]conf[.]add'
        then continue
        fi
        _Ensure_DNSMasqConfigNewline_ "$configAddFPath" || return 1

        if grep -qE "^domain=.+" "$configAddFPath" && \
           { [ -z "$LAN_DomainName" ] || \
             ! grep -qE "^$domainOptRegExp" "$configAddFPath"
           }
        then sed -i "/^domain=.*/d" "$configAddFPath"
        fi

        if grep -qE "^local=/.+" "$configAddFPath" && \
           { [ -z "$LAN_DomainName" ] || \
             ! grep -qE "^$localxDomainOpt" "$configAddFPath"
           }
        then sed -i "/^local=.*/d" "$configAddFPath"
        fi

        if grep -qw "^expand-hosts" "$configAddFPath" && \
           { [ -z "$LAN_DomainName" ] || \
             ! grep -qE "^${hostsnAddRegExp}.+" "$configAddFPath"
           }
        then sed -i "/^expand-hosts/d" "$configAddFPath"
        fi

        if grep -qw "^localise-queries" "$configAddFPath" && \
           ! grep -qE "^${hostsnAddRegExp}.+" "$configAddFPath"
        then sed -i "/^localise-queries/d" "$configAddFPath"
        fi

        [ -s "$configAddFPath" ] && \
        mv -f "$configAddFPath" "${configAddFPath}.ORIG.BKUP"
    done
    return 0
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-14] ##
##-------------------------------------##
_CleanUp_DNSMasqConfigFiles_()
{
    if [ "$fwInstalledBaseVers" -lt 3006 ]
    then return
    fi
    local gnInfoStr  gnListOfIFaces=""  gnIFaceName
    local staticAddRegExp  optionAddRegExp  hostsnAddRegExp
    local confAddFBKUP  configFName  configAddFile  configAddPrefix
    local domainOptRegExp=""  localxDomainOpt=""

    if [ -n "$LAN_DomainName" ]
    then
        localxDomainOpt="local=/${LAN_DomainName}/"
        domainOptRegExp="domain=${LAN_DomainName}[[:blank:]]*"
    fi

    configAddPrefix="${JFFS_Configs_Dir}/dnsmasq-"
    hostsnAddRegExp="addn-hosts=${SCRIPT_DIR}/.hostnames_"
    staticAddRegExp="dhcp-hostsfile=${SCRIPT_DIR}/.staticlist_"
    optionAddRegExp="dhcp-optsfile=${SCRIPT_DIR}/.optionslist_"

    _MoveOrDeleteFile_()
    {
        if [ -n "$configAddFile" ] && \
           [ "$(_GetFileSizeBytes_ "$1")" -ge 3 ]
        then
            mv -f "$1" "$configAddFile"
            return 0
        fi
        rm -f "$1"
    }

    ## Remove unused YazDHCP custom directives ##
    _RemoveUnusedDirectives_()
    {
        [ ! -s "$1" ] && return 0
        sed -i "\\~^${hostsnAddRegExp}.*~d" "$1"
        sed -i "\\~^${staticAddRegExp}.*~d" "$1"
        sed -i "\\~^${optionAddRegExp}.*~d" "$1"
        sed -i "/#${SCRIPT_NAME}_hostnames_.*#/d" "$1"
        sed -i "/#${SCRIPT_NAME}_staticlist_.*#/d" "$1"
        sed -i "/#${SCRIPT_NAME}_optionslist_.*#/d" "$1"

        if grep -qE "^domain=.+" "$1" && \
           { [ -z "$LAN_DomainName" ] || \
             ! grep -qE "^$domainOptRegExp" "$1"
           }
        then sed -i "/^domain=.*/d" "$1"
        fi

        if grep -qE "^local=/.+" "$1" && \
           { [ -z "$LAN_DomainName" ] || \
             ! grep -qE "^$localxDomainOpt" "$1"
           }
        then sed -i "/^local=.*/d" "$1"
        fi

        if grep -qw "^expand-hosts" "$1" && \
           { [ -z "$LAN_DomainName" ] || \
             ! grep -qE "^${hostsnAddRegExp}.+" "$1"
           }
        then sed -i "/^expand-hosts/d" "$1"
        fi

        if grep -qw "^localise-queries" "$1" && \
           ! grep -qE "^${hostsnAddRegExp}.+" "$1"
        then sed -i "/^localise-queries/d" "$1"
        fi
    }

    for confAddFBKUP in $(ls -1 ${configAddPrefix}*.conf.add.ORIG.BKUP 2>/dev/null)
    do
        configFName="$(basename "$confAddFBKUP")"
        if ! echo "$configFName" | grep -qE '^dnsmasq-[1-9][0-9]?[.]conf[.]add[.]ORIG[.]BKUP'
        then continue
        fi
        configAddFile="$(echo "$confAddFBKUP" | grep -oE "${configAddPrefix}.+[.]conf[.]add")"
        if ! grep -qE "^($hostsnAddRegExp|$staticAddRegExp|$optionAddRegExp).+" "$confAddFBKUP"
        then
            _MoveOrDeleteFile_ "$confAddFBKUP"
            continue
        fi
        _RemoveUnusedDirectives_ "$confAddFBKUP"
        _MoveOrDeleteFile_ "$confAddFBKUP"
        dnsmasqConfigCHANGED=true
    done

    gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
    if [ "${#gnInfoStr}" -gt 0 ]
    then
        gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
    fi

    for configFPATH in $(ls -1 /etc/dnsmasq-*.conf 2>/dev/null)
    do
        configFName="$(basename "$configFPATH")"
        if ! echo "$configFName" | grep -qE '^dnsmasq-[1-9][0-9]?[.]conf'
        then continue
        fi
        configAddFile="${JFFS_Configs_Dir}/${configFName}.add"
        if [ ! -s "$configAddFile" ] || \
           ! grep -qE "^($hostsnAddRegExp|$staticAddRegExp|$optionAddRegExp).+" "$configAddFile"
        then
            _RemoveUnusedDirectives_ "$configFPATH"
            continue
        fi

        isConfigAddFileOK=false
        if [ -n "$gnListOfIFaces" ]
        then
            for gnIFaceName in $gnListOfIFaces
            do
                if grep -qE "^($hostsnAddRegExp|$staticAddRegExp|$optionAddRegExp)${gnIFaceName}$" "$configAddFile"
                then
                    isConfigAddFileOK=true ; break
                fi
            done
        fi
        "$isConfigAddFileOK" && continue
        _RemoveUnusedDirectives_ "$configFPATH"
        dnsmasqConfigCHANGED=true
    done
}

##----------------------------------------##
## Modified by Martinski W. [2026-Sep-12] ##
##----------------------------------------##
Auto_DNSMASQ()
{
	if [ $# -eq 0 ] || [ -z "$1" ]
	then return 1
	fi
	local doIFaceAction  doIFaceDel
	local gnInfoStr  gnListOfIFaces  gnIFaceVarStr
	local gnIFaceName  gnNetwrkTagID  gnNetIndexNum
	local theConfigFilePath  configAddFilePath
    local dnsmasqConfigCHANGED  dnsmasqRESTART
	local ADDN_HostsComntTag  ADDN_HostsFilePath  ADDN_HostsDirctive
	local DHCP_HostsComntTag  DHCP_HostsFilePath  DHCP_HostsDirctive
	local DHCP_OptnsComntTag  DHCP_OptnsFilePath  DHCP_OptnsDirctive
    local localDomainDirctive  domainNameDirective  expandHostsDirctive
    local addLocalDomainDirctive  addDomainNameDirective  addExpandHostsDirctive
    local localizeQueriesOptn  addLocalizeQueries

	if [ $# -gt 1 ] && [ "$2" = "true" ]
	then dnsmasqRESTART=true
	else dnsmasqRESTART=false
	fi
	doIFaceAction="$1"
	dnsmasqConfigCHANGED=false

	_Restart_DNSMASQ_()
	{
		if "$dnsmasqConfigCHANGED" || "$dnsmasqRESTART"
		then
			Print_Output true "Restarting dnsmasq for new DHCP settings to take effect." "$WARN"
			service restart_dnsmasq >/dev/null 2>&1
			RESTART_DNSMASQ=false
		fi
	}

	if ! "$(_Is_DHCP_Static_IPs_Enabled_)"
	then doIFaceDel=true
	else doIFaceDel=false
	fi

	if [ "$1" = "create" ] && "$doIFaceDel"
	then doIFaceAction=delete
	fi

    #-----------------------#
    # DomainName Directives #
    #-----------------------#
    localizeQueriesOptn="" ; addLocalizeQueries=""
    expandHostsDirctive="" ; addExpandHostsDirctive=""
    domainNameDirective="" ; addDomainNameDirective=""
    localDomainDirctive="" ; addLocalDomainDirctive=""

	#----------#
	# Main LAN #
	#----------#
    theConfigFilePath="/etc/dnsmasq.conf"
	configAddFilePath="${JFFS_Configs_Dir}/dnsmasq.conf.add"
	_Ensure_DNSMasqConfigNewline_ "$configAddFilePath" || return 1
    ADDN_HostsFilePath="$SCRIPT_DIR/.hostnames"
    DHCP_HostsFilePath="$SCRIPT_DIR/.staticlist"
    DHCP_OptnsFilePath="$SCRIPT_DIR/.optionslist"

    #-----------------------#
    # DomainName Directives #
    #-----------------------#
    if [ -s "$ADDN_HostsFilePath" ]
    then localizeQueriesOptn="localise-queries"
    fi
    if [ -n "$localizeQueriesOptn" ] && \
       {
          { [ -s "$theConfigFilePath" ] && \
            grep -wq "^$localizeQueriesOptn" "$theConfigFilePath"
          } || \
          { [ -s "$configAddFilePath" ] && \
            grep -wq "^$localizeQueriesOptn" "$configAddFilePath"
          }
       }
    then addLocalizeQueries=""
    else addLocalizeQueries="$localizeQueriesOptn"
    fi

	#----------------#
	# DHCP Hostnames #
	#----------------#
	ADDN_HostsComntTag="${SCRIPT_NAME}_hostnames"
	ADDN_HostsDirctive="addn-hosts=$ADDN_HostsFilePath"
	if "$doIFaceDel"
	then rm -f "$ADDN_HostsFilePath"
	fi

	#-----------------------------------------#
	# DHCP Hosts with IP Address Reservations #
	#-----------------------------------------#
	DHCP_HostsComntTag="${SCRIPT_NAME}_staticlist"
	DHCP_HostsDirctive="dhcp-hostsfile=$DHCP_HostsFilePath"
	if "$doIFaceDel"
	then rm -f "$DHCP_HostsFilePath"
	fi

	#--------------#
	# DHCP Options #
	#--------------#
	DHCP_OptnsComntTag="${SCRIPT_NAME}_optionslist"
	DHCP_OptnsDirctive="dhcp-optsfile=$DHCP_OptnsFilePath"
	if "$doIFaceDel"
	then rm -f "$DHCP_OptnsFilePath"
	fi

	[ -s "$configAddFilePath" ] && \
	mv -f "$configAddFilePath" "${configAddFilePath}.ORIG.BKUP"
	rm -f "$configAddFilePath"

	Auto_DNSMASQ_Handler "$doIFaceAction"

	if [ "$fwInstalledBaseVers" -lt 3006 ]
	then
		_Restart_DNSMASQ_
		return 0
	fi

    #-----------------------#
    # DomainName Directives #
    #-----------------------#
    if [ -z "$LAN_DomainName" ]
    then
        expandHostsDirctive=""
        domainNameDirective=""
        localDomainDirctive=""
    else
        expandHostsDirctive="expand-hosts"
        domainNameDirective="domain=$LAN_DomainName"
        localDomainDirctive="local=/${LAN_DomainName}/"
    fi
    localizeQueriesOptn=""

	_SetUp_DNSMasqConfigAddFiles_ || return 1

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -eq 0 ]
	then
		_CleanUp_DNSMasqConfigFiles_
		_Restart_DNSMASQ_
		return 0
	fi
	gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	if [ -z "$gnListOfIFaces" ]
	then
		_CleanUp_DNSMasqConfigFiles_
		_Restart_DNSMASQ_
		return 0
	fi

	if ! "$(_Is_DHCP_Static_IPs_Enabled_)" || \
	   ! "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then doIFaceDel=true
	else doIFaceDel=false
	fi
	if [ "$1" = "create" ] && "$doIFaceDel"
	then doIFaceAction=delete
	fi

	#----------------#
	# Guest Networks #
	#----------------#
	for gnIFaceName in $gnListOfIFaces
	do
		ADDN_HostsFilePath="$SCRIPT_DIR/.hostnames_$gnIFaceName"
		DHCP_HostsFilePath="$SCRIPT_DIR/.staticlist_$gnIFaceName"
		DHCP_OptnsFilePath="$SCRIPT_DIR/.optionslist_$gnIFaceName"

		# Get dnsmasq instance number #
		gnIFaceVarStr="GNIFACE_${gnIFaceName}="
		gnNetwrkTagID="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f4)"
		gnNetIndexNum="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f5)"
		if [ -z "$gnNetIndexNum" ] || [ "$gnNetIndexNum" = "ZERO" ]
		then
			rm -f "$ADDN_HostsFilePath" "$DHCP_HostsFilePath" "$DHCP_OptnsFilePath"
			continue
		fi
        theConfigFilePath="/etc/dnsmasq-${gnNetIndexNum}.conf"
		configAddFilePath="${JFFS_Configs_Dir}/dnsmasq-${gnNetIndexNum}.conf.add"

        #-----------------------#
        # DomainName Directives #
        #-----------------------#
        if [ -s "$ADDN_HostsFilePath" ]
        then localizeQueriesOptn="localise-queries"
        fi

        if [ -n "$localDomainDirctive" ] && \
           {
              { [ -s "$theConfigFilePath" ] && \
                grep -q "^$localDomainDirctive" "$theConfigFilePath" 
              } || \
              { [ -s "$configAddFilePath" ] && \
                grep -q "^$localDomainDirctive" "$configAddFilePath"
              }
           }
        then addLocalDomainDirctive=""
        else addLocalDomainDirctive="$localDomainDirctive"
        fi

        if [ -n "$domainNameDirective" ] && \
           {
              { [ -s "$theConfigFilePath" ] && \
                grep -q "^$domainNameDirective" "$theConfigFilePath"
              } || \
              { [ -s "$configAddFilePath" ] && \
                grep -q "^$domainNameDirective" "$configAddFilePath"
              }
           }
        then addDomainNameDirective=""
        else addDomainNameDirective="$domainNameDirective"
        fi

        if [ -n "$expandHostsDirctive" ] && \
           {
              { [ -s "$theConfigFilePath" ] && \
                grep -wq "^$expandHostsDirctive" "$theConfigFilePath"
              } || \
              { [ -s "$configAddFilePath" ] && \
                grep -wq "^$expandHostsDirctive" "$configAddFilePath"
              }
           }
        then addExpandHostsDirctive=""
        else addExpandHostsDirctive="$expandHostsDirctive"
        fi

        if [ -n "$localizeQueriesOptn" ] && \
           {
              { [ -s "$theConfigFilePath" ] && \
                grep -wq "^$localizeQueriesOptn" "$theConfigFilePath"
              } || \
              { [ -s "$configAddFilePath" ] && \
                grep -wq "^$localizeQueriesOptn" "$configAddFilePath"
              }
           }
        then addLocalizeQueries=""
        else addLocalizeQueries="$localizeQueriesOptn"
        fi

		#----------------#
		# DHCP Hostnames #
		#----------------#
		ADDN_HostsComntTag="${SCRIPT_NAME}_hostnames_$gnIFaceName"
		ADDN_HostsDirctive="addn-hosts=$ADDN_HostsFilePath"
		if "$doIFaceDel"
		then rm -f "$ADDN_HostsFilePath"
		fi

		#-----------------------------------------#
		# DHCP Hosts with IP Address Reservations #
		#-----------------------------------------#
		DHCP_HostsComntTag="${SCRIPT_NAME}_staticlist_$gnIFaceName"
		DHCP_HostsDirctive="dhcp-hostsfile=$DHCP_HostsFilePath"
		if "$doIFaceDel"
		then rm -f "$DHCP_HostsFilePath"
		fi

		#--------------#
		# DHCP Options #
		#--------------#
		DHCP_OptnsComntTag="${SCRIPT_NAME}_optionslist_$gnIFaceName"
		DHCP_OptnsDirctive="dhcp-optsfile=$DHCP_OptnsFilePath"
		if "$doIFaceDel"
		then rm -f "$DHCP_OptnsFilePath"
		fi

        [ -s "${configAddFilePath}.ORIG.BKUP" ] && \
        rm -f "$configAddFilePath"

		Auto_DNSMASQ_Handler "$doIFaceAction"
	done

	_CleanUp_DNSMasqConfigFiles_
	_Restart_DNSMASQ_
}

##----------------------------------------##
## Modified by Martinski W. [2026-Jul-24] ##
##----------------------------------------##
Mount_WebUI()
{
	Print_Output true "Mounting WebUI page for ${SCRIPT_NAME}..." "$PASS"
	if [ -s "$ORIGN_LAN_DHCP_SERVER_PAGE" ]
	then
		umount "$ORIGN_LAN_DHCP_SERVER_PAGE" 2>/dev/null
	else
		webUIupdateOK=false
		Print_Output true "**ERROR**: WebUI file [$ORIGN_LAN_DHCP_SERVER_PAGE] is NOT found." "$CRIT"
		return 1
	fi
	if [ -s "$MOUNT_LAN_DHCP_SERVER_PAGE" ]
	then
		mount -o bind "$MOUNT_LAN_DHCP_SERVER_PAGE" "$ORIGN_LAN_DHCP_SERVER_PAGE"
		sleep 1
		if [ "$(grep -c "$SCRIPT_NAME" "$ORIGN_LAN_DHCP_SERVER_PAGE")" -ge 8 ]
		then
			webUIupdateOK=true
			Print_Output true "WebUI tab for $SCRIPT_NAME was mounted successfully." "$PASS"
			Mount_NetworkMap_Label
			return 0
		else
			webUIupdateOK=false
            Print_Output true "**ERROR** Unable to mount $SCRIPT_NAME WebUI page." "$CRIT"
			return 1
		fi
	else
		webUIupdateOK=false
		Print_Output true "**ERROR**: WebUI file for $SCRIPT_NAME is NOT found." "$CRIT"
		return 1
	fi
}

# Labels clients with a DHCP reservation as "Manual" in the Network Map #
Mount_NetworkMap_Label()
{
	local page mountedPage
	local scriptTag="<script src=\"/ext/${SCRIPT_NAME}/${NETWORKMAP_JS_NAME}\"></script>"

	cat > "$NETWORKMAP_JS_PATH" <<'EOF'
(function() {
	var gen = window.genClientList;
	if (!gen) return;

	var reserved = {};
	fetch("/ext/YazDHCP/DHCP_clients.htm", { cache: "no-store" })
		.then(function(response) { return response.text(); })
		.then(function(text) {
			text.split("\n").slice(1).forEach(function(line) {
				var mac = line.split(",")[0].trim();
				if (mac) reserved[mac.toUpperCase()] = true;
			});
		});

	window.genClientList = function() {
		gen.apply(this, arguments);
		for (var i = 0; i < clientList.length; i++) {
			var client = clientList[clientList[i]];
			if (client && client.ipMethod == "DHCP" && reserved[clientList[i].toUpperCase()])
				client.ipMethod = "Manual";
		}
	};
})();
EOF
	chmod 644 "$NETWORKMAP_JS_PATH"

	for page in $NETWORKMAP_PAGES
	do
		grep -qF "$scriptTag" "/www/$page" && continue
		mountedPage="/tmp/${SCRIPT_NAME}_$(basename "$page")"
		sed "s~</head>~${scriptTag}&~" "/www/$page" > "$mountedPage"
		mount -o bind "$mountedPage" "/www/$page"
	done
}

Unmount_NetworkMap_Label()
{
	local page mountedPage

	for page in $NETWORKMAP_PAGES
	do
		mountedPage="/tmp/${SCRIPT_NAME}_$(basename "$page")"
		cmp -s "/www/$page" "$mountedPage" && umount "/www/$page" 2>/dev/null
		rm -f "$mountedPage"
	done
	rm -f "$NETWORKMAP_JS_PATH"
}

##-------------------------------------##
## Added by Martinski W. [2025-Mar-17] ##
##-------------------------------------##
_CheckFor_WebGUI_Page_()
{
	if [ "$(grep -c "$SCRIPT_NAME" "$ORIGN_LAN_DHCP_SERVER_PAGE")" -ge 8 ]
	then return 0
	fi
	Mount_WebUI
	return "$?"
}

Shortcut_Script()
{
	case $1 in
		create)
			if [ -d /opt/bin ] && \
			   [ -s "$SCRIPT_FPATH" ] && \
			   [ ! -f "/opt/bin/$SCRIPT_NAME" ]
			then
				ln -s "$SCRIPT_FPATH" /opt/bin
				chmod 755 "/opt/bin/$SCRIPT_NAME"
			fi
		;;
		delete)
			if [ -f "/opt/bin/$SCRIPT_NAME" ]
			then
				rm -f "/opt/bin/$SCRIPT_NAME"
			fi
		;;
	esac
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-25] ##
##-------------------------------------##
_PromptForMountingModifiedCRU_()
{
    if [ ! -s "$CRU_Cmd_SH" ] || \
       [ ! -s "$CRU_CmdHandlerSH" ]
    then return 1   #No Files#
    fi
    if ! $CRU_CmdHandlerSH -checkEnable >/dev/null
    then return 1   #Mounting is DISABLED#
    fi
    if $CRU_CmdHandlerSH -check >/dev/null
    then return 0   #Already Mounted#
    fi

    if $CRU_CmdHandlerSH -status >/dev/null && \
       $CRU_CmdHandlerSH -mount >/dev/null
    then
        Print_Output true "The modified CRU script [$CRU_Cmd_SH] was remounted." "$WARN"
        return 0
    fi

    local retCode=1

    printf "\n${BOLD} Would you like to mount a modified CRU script to handle"
    printf "\n stuck 'nvram' commands that can happen when running the"
    printf "\n original built-in 'cru' command? [Y/N]${CLRct} "
    if ! _PromptYESorNO_
    then return 1
    fi

    $CRU_CmdHandlerSH -enable >/dev/null
    if $CRU_CmdHandlerSH -mount >/dev/null
    then
        retCode=0
        Print_Output true "The modified CRU script [$CRU_Cmd_SH] is now MOUNTED." "$WARN"
        Print_Output false "An entry was also added to the 'init-start' script to automatically mount the modified CRU script during every reboot." "$WARN"
    else
        retCode=1
        Print_Output true "Unable to mount the modified CRU script [$CRU_Cmd_SH]." "$WARN"
    fi

    return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-25] ##
##-------------------------------------##
_WL_CmdLibHandler_()
{
	if [ ! -s "$WL_CmdHandlerLIB" ]
    then
        Print_Output false "Library script [$WL_CmdHandlerLIB] is NOT found." "$PASS"
        return 1
    fi
    local retCode=1

    case "$1" in
        ENABLE)
            if [ ! -s "$StuckCmdsCONFIG" ] || \
               ! grep -q '^USE_WL_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG"
		    then
                {
                   echo "# To handle stuck 'wl' commands #"
                   printf "USE_WL_CMD_HANDLR_LIB=true\n\n"
                } >> "$StuckCmdsCONFIG"
            fi
            if ! grep -qE '^USE_WL_CMD_HANDLR_LIB=true$' "$StuckCmdsCONFIG"
            then
                sed -i 's/^USE_WL_CMD_HANDLR_LIB=.*/USE_WL_CMD_HANDLR_LIB=true/' "$StuckCmdsCONFIG"
		    fi
            if grep -qE '^USE_WL_CMD_HANDLR_LIB=true$' "$StuckCmdsCONFIG"
            then
                retCode=0
                Print_Output false "Library script [$WL_CmdHandlerLIB] is now ENABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Library script [$WL_CmdHandlerLIB] is NOT enabled." "$PASS"
            fi
            ;;
        DISABLE)
            if [ ! -s "$StuckCmdsCONFIG" ] || \
               ! grep -q '^USE_WL_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG"
		    then
                {
                   echo "# To handle stuck 'wl' commands #"
                   printf "USE_WL_CMD_HANDLR_LIB=false\n\n"
                } >> "$StuckCmdsCONFIG"
            fi
            if ! grep -qE '^USE_WL_CMD_HANDLR_LIB=false$' "$StuckCmdsCONFIG"
            then
                sed -i 's/^USE_WL_CMD_HANDLR_LIB=.*/USE_WL_CMD_HANDLR_LIB=false/' "$StuckCmdsCONFIG"
		    fi
            if grep -qE '^USE_WL_CMD_HANDLR_LIB=false$' "$StuckCmdsCONFIG"
            then
                retCode=0
                Print_Output false "Library script [$WL_CmdHandlerLIB] is now DISABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Library script [$WL_CmdHandlerLIB] is NOT disabled." "$PASS"
            fi
            ;;
        STATUS)
            if _Use_WL_CmdHandlerLib_
            then
                retCode=0
                Print_Output false "Library script [$WL_CmdHandlerLIB] is currently ENABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Library script [$WL_CmdHandlerLIB] is currently DISABLED." "$PASS"
            fi
            ;;
    esac

    return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-25] ##
##-------------------------------------##
_NVRAM_CmdLibHandler_()
{
	if [ ! -s "$NVRAM_CmdHandlerLIB" ]
    then
        Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is NOT found." "$PASS"
        return 1
    fi
    local retCode=1

    case "$1" in
        ENABLE)
            if [ ! -s "$StuckCmdsCONFIG" ] || \
               ! grep -q '^USE_NVRAM_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG"
		    then
                {
                   echo "# To handle stuck 'nvram' commands #"
                   printf "USE_NVRAM_CMD_HANDLR_LIB=true\n\n"
                } >> "$StuckCmdsCONFIG"
            fi
            if ! grep -qE '^USE_NVRAM_CMD_HANDLR_LIB=true$' "$StuckCmdsCONFIG"
            then
                sed -i 's/^USE_NVRAM_CMD_HANDLR_LIB=.*/USE_NVRAM_CMD_HANDLR_LIB=true/' "$StuckCmdsCONFIG"
		    fi
            if grep -qE '^USE_NVRAM_CMD_HANDLR_LIB=true$' "$StuckCmdsCONFIG"
            then
                retCode=0
                Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is now ENABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is NOT enabled." "$PASS"
            fi
            ;;
        DISABLE)
            if [ ! -s "$StuckCmdsCONFIG" ] || \
               ! grep -q '^USE_NVRAM_CMD_HANDLR_LIB=' "$StuckCmdsCONFIG"
		    then
                {
                   echo "# To handle stuck 'nvram' commands #"
                   printf "USE_NVRAM_CMD_HANDLR_LIB=false\n\n"
                } >> "$StuckCmdsCONFIG"
            fi
            if ! grep -qE '^USE_NVRAM_CMD_HANDLR_LIB=false$' "$StuckCmdsCONFIG"
            then
                sed -i 's/^USE_NVRAM_CMD_HANDLR_LIB=.*/USE_NVRAM_CMD_HANDLR_LIB=false/' "$StuckCmdsCONFIG"
		    fi
            if grep -qE '^USE_NVRAM_CMD_HANDLR_LIB=false$' "$StuckCmdsCONFIG"
            then
                retCode=0
                Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is now DISABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is NOT disabled." "$PASS"
            fi
            ;;
        STATUS)
            if _Use_NVRAM_CmdHandlerLib_
            then
                retCode=0
                Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is currently ENABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Library script [$NVRAM_CmdHandlerLIB] is currently DISABLED." "$PASS"
            fi
            ;;
    esac

    return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-25] ##
##-------------------------------------##
_CRU_CmdHandler_()
{
    if [ ! -s "$CRU_Cmd_SH" ] || [ ! -s "$CRU_CmdHandlerSH" ]
    then
        Print_Output false "The modified CRU script [$CRU_Cmd_SH] is NOT found." "$PASS"
        return 1
    fi
    local retCode=1

    case "$1" in
        ENABLE)
            if $CRU_CmdHandlerSH -enable >/dev/null
            then
                retCode=0
                Print_Output false "Mounting the modified CRU script [$CRU_Cmd_SH] is now ENABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Could NOT enable mounting the modified CRU script [$CRU_Cmd_SH]." "$PASS"
            fi
            ;;
        DISABLE)
            if $CRU_CmdHandlerSH -disable >/dev/null
            then
                retCode=0
                Print_Output false "Mounting the modified CRU script [$CRU_Cmd_SH] is now DISABLED." "$PASS"
            else
                retCode=1
                Print_Output false "Could NOT disable mounting the modified CRU script [$CRU_Cmd_SH]." "$PASS"
            fi
            ;;
        MOUNT)
            if ! $CRU_CmdHandlerSH -checkEnable >/dev/null
            then
                Print_Output false "Mounting the modified CRU script [$CRU_Cmd_SH] is currently DISABLED." "$PASS"
                return 1
            fi
            if $CRU_CmdHandlerSH -mount >/dev/null
            then
                retCode=0
                Print_Output false "The modified CRU script [$CRU_Cmd_SH] is now MOUNTED." "$PASS"
            else
                retCode=1
                Print_Output false "Could NOT mount the modified CRU script [$CRU_Cmd_SH]." "$PASS"
            fi
            ;;
        UNMOUNT)
            if $CRU_CmdHandlerSH -unmount >/dev/null
            then
                retCode=0
                Print_Output false "The modified CRU script [$CRU_Cmd_SH] is now UNMOUNTED." "$PASS"
            else
                retCode=1
                Print_Output false "Could NOT unmount the modified CRU script [$CRU_Cmd_SH]." "$PASS"
            fi
            ;;
        STATUS)
            if $CRU_CmdHandlerSH -checkEnable >/dev/null
            then
                Print_Output false "Mounting the modified CRU script [$CRU_Cmd_SH] is currently ENABLED." "$PASS"
            else
                Print_Output false "Mounting the modified CRU script [$CRU_Cmd_SH] is currently DISABLED." "$PASS"
            fi
            if $CRU_CmdHandlerSH -status >/dev/null
            then
                retCode=0
                Print_Output false "The modified CRU script [$CRU_Cmd_SH] is currently MOUNTED." "$PASS"
            else
                retCode=1
                Print_Output false "The modified CRU script [$CRU_Cmd_SH] is currently UNMOUNTED." "$PASS"
            fi
            ;;
    esac

    return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2026-Oct-25] ##
##-------------------------------------##
_PromptYESorNO_()
{
	local yesORno  retCode=1  promptStr=""

    ! "$isInteractive" && return 1

	if [ $# -gt 0 ] && [ -n "$1" ]
	then promptStr="$1"
	fi

	while true
	do
		printf "$promptStr "
		read -r yesORno
		case "$yesORno" in
			[Nn]|No|no) yesORno=No
				retCode=1
				break
				;;
			[Yy]|Yes|yes) yesORno=Yes
				retCode=0
				break
				;;
			 *) printf " Please answer Y or N"
				if [ -z "$promptStr" ]
				then printf ":"
				else printf ".\n"
				fi
				;;
		esac
	done
	echo "$yesORno"
	return "$retCode"
}

##----------------------------------------##
## Modified by Martinski W. [2023-Nov-20] ##
##----------------------------------------##
PressEnter()
{
   ! "$isInteractive" && return 0
   printf "Press <Enter> key to continue..."
   read -rs theKey ; echo
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-16] ##
##----------------------------------------------##
#-------------------------------------------------------#
# NOTE for disabling shellcheck 2086 [Martinski W.]
# The first parameter [$1] MUST be UNQUOTED because it
# can be a file path argument that contains a wildcard 
# char [*] which when quoted is taken as a _literal_ 
# asterisk, and that leads to a failed execution.
# GOOD call example:
# mv -f /PATH/TO/DIR/FileName_*.tar "/PATH/TO/NEW/DIR"
#-------------------------------------------------------#
# shellcheck disable=SC2086
_movef_()
{
   if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ]
   then return 1 ; fi
   local prevIFS="$IFS"
   IFS="$(printf '\n\t')"
   mv -f $1 "$2" ; retcode="$?"
   IFS="$prevIFS"
   return "$retcode"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-16] ##
##----------------------------------------------##
#-------------------------------------------------------#
# NOTE for disabling shellcheck 2086 [Martinski W.]
# The single parameter [$1] MUST be UNQUOTED because it
# can be a file path argument that contains a wildcard 
# char [*] which when quoted is taken as a _literal_ 
# asterisk, and that leads to a failed execution.
# GOOD call example:
# rm -f /PATH/TO/DIR/FileName_*.tar
#-------------------------------------------------------#
# shellcheck disable=SC2086
_remf_()
{
   if [ $# -lt 1 ] || [ -z "$1" ] || [ "$1" = "*" ]
   then return 1 ; fi
   local prevIFS="$IFS"
   IFS="$(printf '\n\t')"
   rm -f $1 ; retcode="$?"
   IFS="$prevIFS"
   return "$retcode"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-16] ##
##----------------------------------------------##
#-------------------------------------------------------#
# NOTE for disabling shellcheck 2086 [Martinski W.]
# Both parameters [$1 $2] MUST be UNQUOTED because the
# 1st one can consist of some optional arguments for
# the 'ls' command (e.g. "ls -lt ..."), and 2nd param
# can be a file path argument that contains a wildcard
# char [*] which when quoted is taken as a _literal_
# asterisk, and that leads to a failed execution.
# GOOD call example:
# ls -lt /PATH/TO/DIR/FileName_*.tar
#-------------------------------------------------------#
# shellcheck disable=SC2086
_list2_()
{
   if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ]
   then return 1 ; fi
   local prevIFS="$IFS"
   IFS="$(printf '\n\t')"
   ls $1 $2 ; retcode="$?"
   IFS="$prevIFS"
   return "$retcode"
}

##-------------------------------------##
## Added by Martinski W. [2023-Apr-01] ##
##-------------------------------------##
_WaitForEnterKey_()
{
   ! "$waitToConfirm" && return 0
   echo ; read -rsp "Press <Enter> key to continue..." ; echo
}

_WaitForConfirmation_()
{
   ! "$waitToConfirm" && return 0
   read -rn 3 -p "$1 [yY|nN] N? " YESorNO ; echo
   if echo "$YESorNO" | grep -qE '^(Y|y|yes)$'
   then return 0 ; else return 1 ; fi
}

_NVRAM_IconsCleanupFiles_()
{ rm -f "$NVRAM_ClientsKeyVARsaved" "$NVRAM_ClientsKeyFLEsaved" ; }

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-10] ##
##----------------------------------------------##
_NVRAM_IconsSaveKeyValue_()
{
   NVRAM_SavedOK=false

   if [ -s "${NVRAM_Folder}/$NVRAM_ClientsKeyName" ]
   then
       if cp -fp "${NVRAM_Folder}/$NVRAM_ClientsKeyName" "$NVRAM_ClientsKeyFLEsaved"
       then NVRAM_SavedOK=true ; fi
   fi

   theKeyValue="$($NVRAM_Cmd get "$NVRAM_ClientsKeyName")"
   if [ -n "$theKeyValue" ]
   then
       if ! echo "$theKeyValue" | grep -qE "^<.*"
       then theKeyValue="<$theKeyValue" ; fi
       echo "$theKeyValue" > "$NVRAM_ClientsKeyVARsaved"
       NVRAM_SavedOK=true
   fi

   "$NVRAM_SavedOK" && return 0

   Print_Output true "*WARNING*: NVRAM variable \"${NVRAM_ClientsKeyName}\" is EMPTY or NOT FOUND." "$WARN"
   return 1
}

_NVRAM_IconsRestoreKeyValue_()
{
   NVRAM_RestoredOK=false

   if [ -d "$NVRAM_Folder" ] && [ -f "$NVRAM_ClientsKeyFLEsaved" ] && \
      [ "$(ls -1 "$NVRAM_Folder" 2>/dev/null | wc -l)" -gt 0 ]
   then
       mv -f "$NVRAM_ClientsKeyFLEsaved" "${NVRAM_Folder}/$NVRAM_ClientsKeyName"
       nvram set ${NVRAM_ClientsKeyName}="$(cat "${NVRAM_Folder}/$NVRAM_ClientsKeyName")"
       NVRAM_RestoredOK=true
   fi

   if [ -f "$NVRAM_ClientsKeyVARsaved" ]
   then
      theKeyValueSaved="$(cat "$NVRAM_ClientsKeyVARsaved")"
      if [ "$($NVRAM_Cmd get "$NVRAM_ClientsKeyName")" != "$theKeyValueSaved" ]
      then
          nvram set ${NVRAM_ClientsKeyName}="$theKeyValueSaved"
          NVRAM_RestoredOK=true
      fi
   fi

   _NVRAM_IconsCleanupFiles_
   "$NVRAM_RestoredOK" && nvram commit && return 0

   Print_Output true "*WARNING*: NVRAM variable \"${NVRAM_ClientsKeyName}\" was NOT restored." "$WARN"
   return 1
}

##-------------------------------------##
## Added by Martinski W. [2025-Oct-31] ##
##-------------------------------------##
CheckForUserIconFilesFound()
{
   if [ -d "$userIconsDIRpath" ] && \
      [ "$(ls -1 ${userIconsDIRpath}/*.log 2>/dev/null | wc -l)" -gt 0 ]
   then return 0
   else return 1
   fi
}

##----------------------------------------##
## Modified by Martinski W. [2023-Oct-31] ##
##----------------------------------------##
CheckForCustomIconFiles()
{
   if CheckForUserIconFilesFound
   then
       iconsFound=true
       UpdateCustomUserIconsConfig FOUND TRUE
       return 0
   else
       iconsFound=false
       UpdateCustomUserIconsConfig FOUND FALSE
       return 1
   fi
}

##----------------------------------------##
## Modified by Martinski W. [2023-Jun-04] ##
##----------------------------------------##
CheckForSavedIconFiles()
{
   theFileCount="$(_list2_ -1 "$theBackupFilesMatch" 2>/dev/null | wc -l)"
   if [ ! -d "$theUserIconsBackupDir" ] || [ "$theFileCount" -eq 0 ]
   then
       backupsFound=false
       UpdateCustomUserIconsConfig SAVED NONE
       UpdateCustomUserIconsConfig RESTD NONE
       return 1
   fi
   backupsFound=true  theBackupFile=""

   if [ $# -gt 0 ] && [ -n "$1" ] && "$1"
   then   ## Update to the MOST recent backup file ##
       while IFS="$(printf '\n\t')" read -r FILE
       do theBackupFile="$FILE" ; break
       done <<EOT
$(_list2_ -1t "$theBackupFilesMatch" 2>/dev/null)
EOT
       UpdateCustomUserIconsConfig SAVED "$theBackupFile"
       UpdateCustomUserIconsConfig RESTD "$theBackupFile"
   fi
   return 0
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Sep-04] ##
##----------------------------------------------##
CheckForMaxIconsSavedFiles()
{
   if ! CheckForSavedIconFiles "$@" || \
      [ "$theFileCount" -le "$maxUserIconsBackupFiles" ]
   then return 0 ; fi

   if [ "$maxUserIconsBackupFiles" -ge "$defMaxUserIconsBackupFiles" ]
   then highWaterMark="$maxUserIconsBackupFiles"
   else highWaterMark="$((maxUserIconsBackupFiles + theHighWaterMarkThreshold))"
   fi

   if [ "$highWaterMark" -gt "$theMaxUserIconsBackupFiles" ]
   then highWaterMark="$theMaxUserIconsBackupFiles" ; fi

   if [ $# -gt 0 ] && [ -n "$1" ] && "$1" && \
      [ "$theFileCount" -gt "$highWaterMark" ]
   then   ## Remove the OLDEST backup file ##
       while IFS="$(printf '\n\t')" read -r FILE
       do
           _remf_ "$FILE" && theFileCount="$((theFileCount - 1))"
           break
       done <<EOT
$(_list2_ -1tr "$theBackupFilesMatch" 2>/dev/null)
EOT
       if [ "$theFileCount" -le "$maxUserIconsBackupFiles" ]
       then return 0 ; fi
   fi

   ! "$waitToConfirm" && return 1

   printf "\n\n${WarnBYLWct}**WARNING**${CLRct}\n"
   printf "The number of backup files [${REDct}${theFileCount}${CLRct}] exceeds the maximum [${GRNct}${maxUserIconsBackupFiles}${CLRct}].\n"
   printf "It's highly recommended that you either delete old backup files,\n"
   printf "or move them from the current directory to a different location.\n"
   _WaitForEnterKey_
   return 1
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-03] ##
##----------------------------------------------##
BackupCustomUserIcons()
{
   local retCode

   if ! CheckForCustomIconFiles
   then
       UpdateCustomUserIconsConfig SAVED NONE STATUSupdate
       Print_Output true "**ERROR**: Directory [$userIconsDIRpath] is EMPTY or NOT FOUND." "$ERR"
       return 1
   fi
   UpdateCustomUserIconsConfig SAVED WAIT
   _NVRAM_IconsSaveKeyValue_

   theFilePath="${userIconsBackupFPath}_$(date +"$savedFileDateTimeStr").$userIconsSavedFLEextn"
   if ! tar -czf "$theFilePath" -C "$JFFS_Dir" "./$userIconsDIRname"
   then
       retCode=1
       UpdateCustomUserIconsConfig SAVED NONE STATUSupdate
       Print_Output true "**ERROR**: Could NOT save icon files." "$ERR"
   else
       retCode=0
       chmod 664 "$theFilePath"
       UpdateCustomUserIconsConfig SAVED "$theFilePath" STATUSupdate
       printf "All icon files were successfully saved in:\n[${GRNct}${theFilePath}${CLRct}]\n"
   fi
   _NVRAM_IconsCleanupFiles_
   CheckForMaxIconsSavedFiles true && _WaitForEnterKey_
   return "$retCode"
}

##----------------------------------------------##
## Added/modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
_GetFileSelectionIndex_()
{
   if [ $# -eq 0 ] || [ -z "$1" ] ; then return 1 ; fi

   local selectStr  promptStr  numRegEx  indexNum  indexList
   local multiIndexListOK  theAllStr="${GRNct}all${CLRct}"

   if [ "$1" -eq 1 ]
   then selectStr="${GRNct}1${CLRct}"
   else selectStr="${GRNct}1${CLRct}-${GRNct}${1}${CLRct}"
   fi

   if [ $# -lt 2 ] || [ "$2" != "-MULTIOK" ]
   then
       multiIndexListOK=false
       promptStr="Enter selection [${selectStr}] [${theExitStr}]?"
   else
       multiIndexListOK=true
       promptStr="Enter selection [${selectStr} | ${theAllStr}] [${theExitStr}]?"
   fi
   fileIndex=0  multiIndex=false
   numRegEx="([1-9]|[1-9][0-9])"

   while true
   do
       printf "${promptStr}  " ; read -r userInput

       if [ -z "$userInput" ] || \
          echo "$userInput" | grep -qE "^(e|exit|Exit)$"
       then fileIndex="NONE" ; break ; fi

       if "$multiIndexListOK" && \
          echo "$userInput" | grep -qE "^(all|All)$"
       then fileIndex="ALL" ; break ; fi

       if echo "$userInput" | grep -qE "^${numRegEx}$" && \
          [ "$userInput" -gt 0 ] && [ "$userInput" -le "$1" ]
       then fileIndex="$userInput" ; break ; fi

       if "$multiIndexListOK" && \
          echo "$userInput" | grep -qE "^${numRegEx}\-${numRegEx}[ ]*$"
       then ## Index Range ##
           index1st="$(echo "$userInput" | awk -F '-' '{print $1}')"
           indexMax="$(echo "$userInput" | awk -F '-' '{print $2}')"
           if [ "$index1st" -lt "$indexMax" ]  && \
              [ "$index1st" -gt 0 ] && [ "$index1st" -le "$1" ] && \
              [ "$indexMax" -gt 0 ] && [ "$indexMax" -le "$1" ]
           then
               indexNum="$index1st"
               indexList="$indexNum"
               while [ "$indexNum" -lt "$indexMax" ]
               do
                   indexNum="$((indexNum+1))"
                   indexList="${indexList},${indexNum}"
               done
               userInput="$indexList"
           fi
       fi

       if "$multiIndexListOK" && \
          echo "$userInput" | grep -qE "^${numRegEx}(,[ ]*${numRegEx}[ ]*)+$"
       then ## Index List ##
           indecesOK=true
           indexList="$(echo "$userInput" | sed 's/ //g' | sed 's/,/ /g')"
           for theIndex in $indexList
           do
              if [ "$theIndex" -eq 0 ] || [ "$theIndex" -gt "$1" ]
              then indecesOK=false ; break ; fi
           done
           "$indecesOK" && fileIndex="$indexList" && multiIndex=true && break
       fi

       printf "${REDct}INVALID selection.${CLRct}\n"
   done
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-04] ##
##----------------------------------------------##
_GetFileSelection_()
{
   if [ $# -eq 0 ] || [ -z "$1" ] ; then return 1 ; fi

   if [ $# -lt 2 ] || [ "$2" != "-MULTIOK" ]
   then indexType="" ; else indexType="$2" ; fi

   theFilePath=""  theFileName=""  fileTemp=""
   fileCount=0  fileIndex=0  multiIndex=false
   printf "\n${1}\n[Directory: ${GRNct}${theUserIconsBackupDir}${CLRct}]\n\n"

   while IFS="$(printf '\n\t')" read -r backupFilePath
   do
       fileCount=$((fileCount+1))
       fileVar="file_${fileCount}_Name"
       eval file_${fileCount}_Name="${backupFilePath##*/}"
       printf "${GRNct}%3d${CLRct}. " "$fileCount"
       eval echo "\$${fileVar}"
   done <<EOT
$(_list2_ -1t "$theBackupFilesMatch" 2>/dev/null)
EOT

   echo
   _GetFileSelectionIndex_ "$fileCount" "$indexType"

   if [ "$fileIndex" = "ALL" ] || [ "$fileIndex" = "NONE" ]
   then theFilePath="$fileIndex" ; return 0 ; fi

   if [ "$indexType" = "-MULTIOK" ] && "$multiIndex"
   then
       for index in $fileIndex
       do
           fileVar="file_${index}_Name"
           eval fileTemp="\$${fileVar}"
           if [ -z "$theFilePath" ]
           then theFilePath="${theUserIconsBackupDir}/$fileTemp"
           else theFilePath="${theFilePath}|${theUserIconsBackupDir}/$fileTemp"
           fi
       done
   else
       fileVar="file_${fileIndex}_Name"
       eval theFileName="\$${fileVar}"
       theFilePath="${theUserIconsBackupDir}/$theFileName"
   fi
   return 0
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-04] ##
##----------------------------------------------##
GetSavedBackupFilesList()
{
   GetUserIconsSavedVars
   rm -f "$SCRIPT_USER_ICONS_BKPLST"
   if ! CheckForSavedIconFiles
   then
       echo "NONE" > "$SCRIPT_USER_ICONS_BKPLST"
       return 1
   fi

   echo "## [$(date +"$savedFileDateTimeStr")] ##" > "$SCRIPT_USER_ICONS_BKPLST"
   echo "$userIconsBKPListHeader $theUserIconsBackupDir" >> "$SCRIPT_USER_ICONS_BKPLST"

   fileCount=0  fileName=""
   while IFS="$(printf '\n\t')" read -r backupFilePath
   do
       fileCount=$((fileCount+1))
       fileName="${backupFilePath##*/}"
       printf "%3d. ${fileName}\n" "$fileCount" >> "$SCRIPT_USER_ICONS_BKPLST"
   done <<EOT
$(_list2_ -1t "$theBackupFilesMatch" 2>/dev/null)
EOT
   return 0
}

##----------------------------------------------##
## Added/modified by Martinski W. [2023-Apr-24] ##
##----------------------------------------------##
RestoreUserIconFilesReq()
{
   GetUserIconsSavedVars
   if ! CheckForSavedIconFiles || [ ! -f "$SCRIPT_USER_ICONS_BKPLST" ]
   then
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: Backup file(s) [$theBackupFilesMatch] NOT found." "$ERR"
       return 1
   fi
   if [ $# -eq 0 ] || [ -z "$1" ] || \
      ! echo "$1" | grep -qE "^${SCRIPT_NAME}restoreIcons_reqNum_[1-9]+"
   then
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: INVALID index to backup file path was provided." "$ERR"
       return 1
   fi
   UpdateCustomUserIconsConfig RESTD WAIT

   local retCode
   fileCount=0  theFilePath=""
   fileIndex="$(echo "$1" | awk -F '_' '{print $3}')"

   while read -r theFileName
   do
       if echo "$theFileName" | grep -qE "^##" || \
          echo "$theFileName" | grep -qE "^$userIconsBKPListHeader"
       then continue ; fi

       fileCount=$((fileCount+1))
       if [ "$fileCount" -eq "$fileIndex" ]
       then
           theFilePath="${theUserIconsBackupDir}/${theFileName#* }"
           break
       fi
   done < "$SCRIPT_USER_ICONS_BKPLST"
   rm -f "$SCRIPT_USER_ICONS_BKPLST"

   if [ "$fileIndex" -gt "$fileCount" ]
   then
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: Archive file index [$fileIndex] is INVALID." "$ERR"
       return 1
   fi

   if [ -z "$theFilePath" ] || [ ! -f "$theFilePath" ]
   then
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: Archive file [$theFilePath] NOT FOUND." "$ERR"
       return 1
   fi
   Print_Output true "Restoring icon files from: [${fileIndex}. $theFilePath]" "$PASS"

   if ! tar -xzf "$theFilePath" -C "$JFFS_Dir"
   then
       retCode=1
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: Could NOT restore icon files from [$theFilePath]." "$ERR"
   else
       retCode=0
       _NVRAM_IconsRestoreKeyValue_
       UpdateCustomUserIconsConfig RESTD "$theFilePath" STATUSupdate
       Print_Output true "All icon files were restored successfully." "$PASS"
   fi
   return "$retCode"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
RestoreCustomUserIcons()
{
   local retCode
   theFilePath=""  theFileCount=0

   if ! CheckForSavedIconFiles
   then
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: Backup file(s) [$theBackupFilesMatch] NOT FOUND." "$ERR"
       return 1
   fi
   UpdateCustomUserIconsConfig RESTD WAIT

   if [ $# -gt 0 ] && [ -n "$1" ] && "$1"
   then  ## Restore from the MOST recent backup file ##
       while IFS="$(printf '\n\t')" read -r FILE
       do theFilePath="$FILE" ; break
       done <<EOT
$(_list2_ -1t "$theBackupFilesMatch" 2>/dev/null)
EOT
   else
       _GetFileSelection_ "Select a backup file to restore the icon files from:"
   fi

   if [ "$theFilePath" = "NONE" ] || [ ! -f "$theFilePath" ]
   then
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       return 1
   fi

   printf "Restoring icon files from:\n[${GRNct}$theFilePath${CLRct}]\n"
   if ! _WaitForConfirmation_ "Please confirm selection"
   then
       printf "Icon file(s) ${REDct}NOT${CLRct} restored.\n"
       _WaitForEnterKey_
       return 99
   fi

   if ! tar -xzf "$theFilePath" -C "$JFFS_Dir"
   then
       retCode=99
       UpdateCustomUserIconsConfig RESTD NONE STATUSupdate
       Print_Output true "**ERROR**: Could NOT restore icon files." "$ERR"
   else
       retCode=0
       _NVRAM_IconsRestoreKeyValue_
       UpdateCustomUserIconsConfig RESTD "$theFilePath" STATUSupdate
       printf "All icon files were restored ${GRNct}successfully${CLRct}.\n\n"
       ls -AlF "$userIconsDIRpath"
   fi
   _WaitForEnterKey_
   return "$retCode"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
ListContentsOfSavedIconsFile()
{
   local retCode
   theFilePath=""  theFileCount=0

   if ! CheckForSavedIconFiles
   then
       Print_Output true "**ERROR**: Backup file(s) [$theBackupFilesMatch] NOT FOUND." "$ERR"
       return 1
   fi
   _GetFileSelection_ "Select a backup file to list contents of:"

   if [ "$theFilePath" = "NONE" ] || [ ! -f "$theFilePath" ]
   then return 1 ; fi

   printf "Listing contents of backup file:\n[${GRNct}${theFilePath}${CLRct}]\n\n"
   if tar -tzf "$theFilePath" -C "$JFFS_Dir"
   then
       retCode=0
       printf "\nContents were listed ${GRNct}successfully${CLRct}.\n"
   else
       retCode=99
       printf "\n${REDct}**ERROR**:${CLRct} Could NOT list contents.\n"
   fi
   _WaitForEnterKey_
   return "$retCode"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
DeleteSavedIconsFile()
{
   local retCode
   theFilePath=""  fileIndex=0  multiIndex=false

   if ! CheckForSavedIconFiles
   then
       Print_Output true "**ERROR**: Backup file(s) [$theBackupFilesMatch] NOT FOUND." "$ERR"
       return 1
   fi
   _GetFileSelection_ "Select a backup file to delete:" -MULTIOK

   if [ "$theFilePath" = "NONE" ] ; then return 1 ; fi
   if [ "$theFilePath" != "ALL" ] && ! "$multiIndex" && [ ! -f "$theFilePath" ]
   then return 1 ; fi

   if [ "$theFilePath" != "ALL" ]
   then
       fileToDelete="$theFilePath"
       delMsg="Deleting backup file(s):"
   else
       fileToDelete="$theBackupFilesMatch"
       delMsg="Deleting ${REDct}ALL${CLRct} backup(s):"
   fi
   if ! "$multiIndex"
   then theFileList="$fileToDelete"
   else
       theFileList="$(echo "$fileToDelete" | sed 's/|/\n/g')"
       fileToDelete="$theFileList"
   fi

   printf "${delMsg}\n${GRNct}${theFileList}${CLRct}\n"
   if ! _WaitForConfirmation_ "Please confirm deletion"
   then
       printf "File(s) ${REDct}NOT${CLRct} deleted.\n"
       _WaitForEnterKey_
       return 99
   fi

   fileDelOK=true
   local prevIFS="$IFS"
   IFS="$(printf '\n\t')"
   for thisFile in $fileToDelete
   do if ! _remf_ "$thisFile" ; then fileDelOK=false ; fi ; done
   IFS="$prevIFS"

   if "$fileDelOK"
   then
       retCode=0
       printf "File deletion completed ${GRNct}successfully${CLRct}.\n"
   else
       retCode=99
       printf "\n${REDct}**ERROR**:${CLRct} Could NOT delete file(s).\n"
   fi
   _WaitForEnterKey_
   return "$retCode"
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
SetMaxNumberOfBackupFiles()
{
   local numRegEx="([1-9]|[1-9][0-9])"  newMaxNumOfBackups="DEFAULT"
   echo
   while true
   do
       printf "Enter the maximum number of backups of user icons to keep.\n"
       printf "[${GRNct}${theMinUserIconsBackupFiles}${CLRct}-${GRNct}${theMaxUserIconsBackupFiles}${CLRct}] | [DEFAULT: ${GRNct}${maxUserIconsBackupFiles}${CLRct}] [${theExitStr}]?  "
       read -r userInput

       if [ -z "$userInput" ] || \
          echo "$userInput" | grep -qE "^(e|exit|Exit)$"
       then newMaxNumOfBackups="DEFAULT" ; break ; fi

       if echo "$userInput" | grep -qE "^${numRegEx}$" && \
          [ "$userInput" -ge "$theMinUserIconsBackupFiles" ] && \
          [ "$userInput" -le "$theMaxUserIconsBackupFiles" ]
       then newMaxNumOfBackups="$userInput" ; break ; fi

       printf "${REDct}INVALID input.${CLRct}\n"
   done

   if [ "$newMaxNumOfBackups" != "DEFAULT" ]
   then
       maxUserIconsBackupFiles="$newMaxNumOfBackups"
       UpdateCustomUserIconsConfig SAVED_MAX "$maxUserIconsBackupFiles"
   fi
   return 0
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
SetCustomUserIconsBackupDirectory()
{
   local newBackupDirPath="DEFAULT"
   echo
   while true
   do
       printf "Enter the directory path where the backups subdirectory [${GRNct}${userIconsSavedDIRname}${CLRct}] will be stored.\n"
       printf "[DEFAULT: ${GRNct}${theUserIconsBackupDir%/*}${CLRct}] [${theExitStr}]?  "
       read -r userInput

       if [ -z "$userInput" ] || \
          echo "$userInput" | grep -qE "^(e|exit|Exit)$"
       then newBackupDirPath="DEFAULT" ; break ; fi

       if echo "$userInput" | grep -q '/$'
       then userInput="${userInput%/*}" ; fi

       if echo "$userInput" | grep -q '//'   || \
          echo "$userInput" | grep -q '/$'   || \
          ! echo "$userInput" | grep -q '^/' || \
          [ "${#userInput}" -lt 4 ]          || \
          [ "$(echo "$userInput" | awk -F '/' '{print NF-1}')" -lt 2 ]
       then
           printf "${REDct}INVALID input.${CLRct}\n"
           continue
       fi

       if [ -d "$userInput" ]
       then newBackupDirPath="$userInput" ; break ; fi

       rootDir="${userInput%/*}"
       if [ ! -d "$rootDir" ]
       then
           printf "${REDct}**ERROR**:${CLRct} Root directory path [$rootDir] does NOT exist.\n"
           printf "${REDct}INVALID input.${CLRct}\n"
           continue
       fi

       printf "The directory path '${REDct}${userInput}${CLRct}' does NOT exist.\n"
       if ! _WaitForConfirmation_ "Do you want to create it now"
       then
           printf "Directory was ${REDct}NOT${CLRct} created.\n\n"
       else
           mkdir -m 755 "$userInput" 2>/dev/null
           if [ -d "$userInput" ]
           then newBackupDirPath="$userInput" ; break
           else printf "\n${REDct}**ERROR**: Could NOT create directory [$userInput]${CLRct}.\n\n"
           fi
       fi
   done

   if [ "$newBackupDirPath" != "DEFAULT" ] && [ -d "$newBackupDirPath" ]
   then
       if  [ "${newBackupDirPath##*/}" != "$userIconsSavedDIRname" ]
       then newBackupDirPath="${newBackupDirPath}/$userIconsSavedDIRname" ; fi
       mkdir -m 755 "$newBackupDirPath" 2>/dev/null
       if [ ! -d "$newBackupDirPath" ]
       then
           printf "\n${REDct}**ERROR**${CLRct}: Could NOT create directory [${REDct}${newBackupDirPath}${CLRct}].\n"
           _WaitForEnterKey_ ; return 1
       fi
       if CheckForSavedIconFiles && [ "$newBackupDirPath" != "$theUserIconsBackupDir" ]
       then
           printf "\nMoving existing backup files to directory:\n[${GRNct}$newBackupDirPath${CLRct}]\n"
           if _movef_ "$theBackupFilesMatch" "$newBackupDirPath" && \
              ! CheckForSavedIconFiles
           then rmdir "$theUserIconsBackupDir" 2>/dev/null ; fi
       fi
       UpdateCustomUserIconsConfig SAVED_DIR "$newBackupDirPath"
       UpdateCustomUserIconsConfig PREFS_DIR "$newBackupDirPath"
       CheckForSavedIconFiles true
   fi
   return 0
}

##----------------------------------------------##
## Added/modified by Martinski W. [2023-Apr-15] ##
##----------------------------------------------##
ShowIconsMenuOptions()
{
   SEPstr="--------------------------------------------------------------------"
   printf "\n${SEPstr}\n"
   CheckForCustomIconFiles ; CheckForSavedIconFiles

   if ! "$iconsFound" && ! "$backupsFound"
   then
       printf "\nNo custom user icon files and no previously saved backup files were found.\n"
       printf "${REDct}Exiting to main menu...${CLRct}\n"
       _WaitForEnterKey_
       printf "\n${SEPstr}\n"
       return 1
   fi

   printf "\n ${GRNct}${MaxBckupsOpt}${CLRct}.  Maximum number of backups of icon files to keep."
   printf "\n      [Current Max: ${GRNct}${maxUserIconsBackupFiles}${CLRct}]\n"

   printf "\n ${GRNct}${BackupDirOpt}${CLRct}.  Directory path where backups of icon files are stored."
   printf "\n      [Current Path: ${GRNct}${theUserIconsBackupDir}${CLRct}]\n"

   if "$iconsFound" && [ -d "$theUserIconsBackupDir" ]
   then
       printf "\n ${GRNct}${BkupIconsOpt}${CLRct}.  Back up the icon files found in the ${GRNct}${userIconsDIRpath}${CLRct} directory.\n"
   fi

   if "$backupsFound"
   then
       printf "\n ${GRNct}${RestIconsOpt}${CLRct}.  Restore the icon files into the ${GRNct}${userIconsDIRpath}${CLRct} directory.\n"
       printf "\n ${GRNct}${DeltIconsOpt}${CLRct}.  Delete a previously saved backup of icon files.\n"
       printf "\n ${GRNct}${ListIconsOpt}${CLRct}.  List contents of a previously saved backup of icon files.\n"
   fi

   printf "\n  ${GRNct}e${CLRct}.  Exit to main menu.\n"
   printf "\n${SEPstr}\n"
   return 0
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Nov-17] ##
##----------------------------------------------##
IconsMenuSelectionHandler()
{
   local exitMenu=false  retCode

   until ! ShowIconsMenuOptions
   do
      while true
      do
          printf "Choose an option:  " ; read -r userOption
          if [ -z "$userOption" ] ; then echo ; continue ; fi

          if echo "$userOption" | grep -qE "^(e|exit|Exit)$"
          then exitMenu=true ; break ; fi

          if [ "$userOption" = "$MaxBckupsOpt" ]
          then SetMaxNumberOfBackupFiles; break ; fi

          if [ "$userOption" = "$BackupDirOpt" ]
          then SetCustomUserIconsBackupDirectory ; break ; fi

          if [ "$userOption" = "$BkupIconsOpt" ] && \
             "$iconsFound" && [ -d "$theUserIconsBackupDir" ]
          then BackupCustomUserIcons ; break ; fi

          if [ "$userOption" = "$RestIconsOpt" ] && "$backupsFound"
          then
              while true
              do
                  RestoreCustomUserIcons ; retCode="$?"
                  if [ "$retCode" -eq 99 ]
                  then continue ; else break ; fi
              done
              break
          fi

          if [ "$userOption" = "$DeltIconsOpt" ] && "$backupsFound"
          then
              while true
              do
                  DeleteSavedIconsFile ; retCode="$?"
                  if [ "$retCode" -eq 99 ]
                  then continue ; else break ; fi
              done
              break
          fi

          if [ "$userOption" = "$ListIconsOpt" ] && "$backupsFound"
          then
              while true
              do
                  ListContentsOfSavedIconsFile ; retCode="$?"
                  if [ "$retCode" -eq 99 ] || [ "$retCode" -eq 0 ]
                  then continue ; else break ; fi
              done
              break
          fi

          printf "${REDct}INVALID option.${CLRct}\n"
      done
      "$exitMenu" && break
   done
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-14] ##
##----------------------------------------------##
Menu_CustomUserIconsOps()
{
   waitToConfirm=true
   if GetUserIconsSavedVars
   then
       CheckForMaxIconsSavedFiles
       IconsMenuSelectionHandler
       CheckForMaxIconsSavedFiles
   fi
   Clear_Lock
}

##----------------------------------------------##
## Added/Modified by Martinski W. [2023-Jun-14] ##
##----------------------------------------------##
CheckUserIconFiles()
{
   waitToConfirm=false
   GetUserIconsSavedVars
   CheckForCustomIconFiles
   CheckForSavedIconFiles true
}

BackUpUserIconFiles()
{
   waitToConfirm=false
   ClearCustomUserIconsStatus
   GetUserIconsSavedVars
   BackupCustomUserIcons
   CheckForSavedIconFiles
}

RestoreUserIconFiles()
{
   waitToConfirm=false
   ClearCustomUserIconsStatus
   GetUserIconsSavedVars
   RestoreCustomUserIcons "$1"
   CheckForCustomIconFiles
}

##----------------------------------------------------##
## Added by Martinski W. [2025-Sep-05]
##----------------------------------------------------##
## ARG #1 "$line" has the following format:
## "{MAC_address} {IP_address} {Hostname} {DNS_IP}"
## "$line" comes from new DHCP Clients config file
## so we'll check if the IP address has the octets.
## If only one add prepend rest from LAN IP address.
##------------------------------------------------------
Check_IPv4_AddressValue()
{
    if [ $# -eq 0 ] || [ -z "$1" ]
    then echo ; return 1
    fi
    local MACx_Addrs  IPv4_Addrs  theRestStr

    MACx_Addrs="$(echo "$1" | cut -d' ' -f1)"
    IPv4_Addrs="$(echo "$1" | cut -d' ' -f2)"
    theRestStr="$(echo "$1" | cut -d' ' -f3-4)"

    if [ "$(echo "$IPv4_Addrs" | awk -F'.' '{print NF-1}')" -eq 0 ]
    then
        IPv4_Addrs="${LAN_SUBNET}.$IPv4_Addrs"
    fi
    echo "$MACx_Addrs $IPv4_Addrs $theRestStr"
}

##----------------------------------------------------##
## Modified by Martinski W. [2025-Sep-05]
##----------------------------------------------------##
## ARG #1 "$line" has the following format:
## "{MAC_address} {IP_address} {Hostname} {DNS_IP}"
## "$line" comes from new DHCP Clients config file
## so we'll check for NVRAM variable conflicts.
## If conflicts are found, NVRAM var is modified.
## NVRAM variable entry has the following format:
## "<{MAC_address}>{IP_address}>{DNS_IP}>{Hostname}[<]?"
##------------------------------------------------------
CheckAgainstNVRAMvar()
{
    if [ $# -eq 0 ] || [ -z "$1" ]
    then return 0
    fi
    local theKeyVal  keyEntry  retCode
    local IPv4_Addrs  theRegExp1
    local MACx_Addrs  theRegExp2

    if [ ! -s /jffs/nvram/dhcp_staticlist ]
    then theKeyVal="$($NVRAM_Cmd get dhcp_staticlist)"
    else theKeyVal="$(cat /jffs/nvram/dhcp_staticlist)"
    fi
    if [ -z "$theKeyVal" ]
    then return 0
    fi
    if ! echo "$theKeyVal" | grep -qE "^<.*"
    then theKeyVal="<$theKeyVal"
    fi

    retCode=0
    MACx_Addrs="$(echo "$1" | awk -F ' ' '{print $1}')"
    IPv4_Addrs="$(echo "$1" | awk -F ' ' '{print $2}')"
    theRegExp1="<${MACaddr_RegEx}>${IPv4_Addrs}>[^<]*"
    theRegExp2="<${MACx_Addrs}>${IPv4privtx_RegEx}>[^<]*"
    keyEntry=""

    if echo "$theKeyVal" | grep -qE "$theRegExp1"
    then
        keyEntry="$(echo "$theKeyVal" | grep -oE "$theRegExp1")"
    elif echo "$theKeyVal" | grep -qiE "$theRegExp2"
    then
        keyEntry="$(echo "$theKeyVal" | grep -oiE "$theRegExp2")"
    fi
    if [ -n "$keyEntry" ]
    then
        tempFile="/tmp/yazdhcp_nvramStr.tmp"
        echo "$theKeyVal" | sed "s/${keyEntry}//g" | sed '/^$/d' > "$tempFile"
        nvram set dhcp_staticlist="$(cat "$tempFile")"
        rm -f "$tempFile"
        retCode=1
    fi
    return "$retCode"
}

##------------------------------------------------##
## Modified by Martinski W. [2025-Sep-05]
##------------------------------------------------##
## ARG #1 "$line" has the following format:
## "{MAC_address}|{IP_address}|{DNS_IP}|{Hostname}"
## "$line" comes from exported NVRAM variable so
## we'll check for possible duplicate entries.
## If duplicates found, NVRAM entry is ignored.
##--------------------------------------------------
Validate_NVRAM_IPaddr_Reservation()
{
    if [ $# -eq 0 ] || [ -z "$1" ] || \
       ! echo "$1" | grep -q "|"
    then return 1
    fi
    local MACx_Addrs  dupInfoMsg=""  retCode=0
    local IPv4_Addr4  IPv4_Addr3  theClientX  theClientY

    MACx_Addrs="$(echo "$1" | awk -F '|' '{print $1}')"
    IPv4_Addr4="$(echo "$1" | awk -F '|' '{print $2}')"
    IPv4_Addr3="$(echo "$IPv4_Addr4" | cut -d'.' -f1-3)"
    theClientX="${MACx_Addrs},${IPv4_Addr4}"
    theClientY="${MACx_Addrs},${IPv4_Addr3}"
    theClientZ="${MACaddr_RegEx},${IPv4_Addr4}"

    if grep -qi "^${theClientX}," "$DHCP_Clients_LIST"
    then
        dupInfoMsg="Client IP address reservation [${REDct}${theClientX}${WARN}] is already assigned"
    elif grep -qiE "^${theClientY}[.]${IPv4octet_RegEx}," "$DHCP_Clients_LIST"
    then
        dupInfoMsg="Client IP address reservation [${REDct}${theClientY}.*${WARN}] within the same subnet already assigned"
    elif grep -qE "^${theClientZ}," "$DHCP_Clients_LIST"
    then
        dupInfoMsg="Client IP address reservation [${REDct}${IPv4_Addr4}${WARN}] has already been assigned to another client"
    fi

    if [ -n "$dupInfoMsg" ]
    then
        Print_Output true "$dupInfoMsg in $SCRIPT_NAME clients file" "$WARN" oneline
        Print_Output true "The NVRAM entry will be skipped/ignored." "$WARN"
        retCode=1
    fi
    return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_CheckFor_NVRAM_DHCP_Assignments_3004_()
{
	if [ -s /jffs/nvram/dhcp_staticlist ] || \
	   $NVRAM_Cmd show 2>/dev/null | grep -qE "^$NVRAM_3004_DHCPvar_RegExp"
	then return 0
	else return 1
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-06] ##
##-------------------------------------##
_CheckFor_NVRAM_DHCP_Assignments_3006_()
{
	if [ "$fwInstalledBaseVers" -ge 3006 ] && \
	   $NVRAM_Cmd show 2>/dev/null | grep -qE "^$NVRAM_3006_DHCPvar_RegExp1"
	then return 0
	else return 1
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_CheckForSaved_NVRAM_DHCP_Assignments_3004_()
{
	if [ -f "${SCRIPT_DIR}/.nvram_dhcp_staticlist" ] || \
	   [ -f "${SCRIPT_DIR}/.nvram_jffs_dhcp_staticlist" ]
	then return 0
	else return 1
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Restore_NVRAM_DHCP_Assignments_3004_()
{
	if [ -f "${SCRIPT_DIR}/.nvram_jffs_dhcp_staticlist" ]
	then
		nvram set dhcp_staticlist="$(cat "${SCRIPT_DIR}/.nvram_jffs_dhcp_staticlist")"
		doCommitNVRAM=true ; restoredOK=true
	fi
	if [ -f "${SCRIPT_DIR}/.nvram_dhcp_staticlist" ]
	then
		nvram set dhcp_staticlist="$(cat "${SCRIPT_DIR}/.nvram_dhcp_staticlist")"
		doCommitNVRAM=true ; restoredOK=true
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Export_NVRAM_DHCP_Assignments_3004_()
{
	if [ $# -eq 0 ] || [ -z "$1" ] || [ ! -f "$1" ]
	then return 1
	fi
	local nvramKeyVal

	if [ -s /jffs/nvram/dhcp_staticlist ]
	then
		cp -f /jffs/nvram/dhcp_staticlist "${SCRIPT_DIR}/.nvram_jffs_dhcp_staticlist"
		sed 's/</\n/g;s/>/|/g;s/<//g' /jffs/nvram/dhcp_staticlist | sed '/^$/d' > "$1"
		echo >> "$1"
	fi

	nvramKeyVal="$($NVRAM_Cmd get dhcp_staticlist)"
	if [ -n "$nvramKeyVal" ]
	then
		echo "$nvramKeyVal" | sed 's/</\n/g;s/>/|/g;s/<//g' | sed '/^$/d' > "$1"
		# Make sure key value has the initial angle bracket #
		if ! echo "$nvramKeyVal" | grep -qE "^<.*"
		then nvramKeyVal="<$nvramKeyVal"
		fi
		echo "$nvramKeyVal" > "${SCRIPT_DIR}/.nvram_dhcp_staticlist"
		nvram unset dhcp_staticlist
		doCommitNVRAM=true
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-06] ##
##-------------------------------------##
_CheckForSaved_NVRAM_DHCP_Assignments_3006_()
{
	if [ "$fwInstalledBaseVers" -lt 3006 ]
	then return 1
	fi
	local nvramSavedFiles  theSavedFile

	nvramSavedFiles="$(ls -1 "${SCRIPT_DIR}"/.nvram_dhcp_dhcpres* 2>/dev/null)"
	if [ "${#nvramSavedFiles}" -eq 0 ]
	then return 1
	else return 0
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-06] ##
##-------------------------------------##
_Restore_NVRAM_DHCP_Assignments_3006_()
{
	if [ "$fwInstalledBaseVers" -lt 3006 ]
	then return 1
	fi
	local nvramSavedFiles  theSavedFile  nvramKeyName

	nvramSavedFiles="$(ls -1 "${SCRIPT_DIR}"/.nvram_dhcp_dhcpres* 2>/dev/null)"
	if [ "${#nvramSavedFiles}" -eq 0 ]
	then return 1
	fi
	for theSavedFile in $nvramSavedFiles
	do
		if echo "$theSavedFile" | grep -qE "^${SCRIPT_DIR}/.nvram_dhcp_dhcpres[1-9][0-9]?_rl$"
		then
			nvramKeyName="$(basename "$theSavedFile" | cut -d'_' -f3-)"
			if [ -n "$nvramKeyName" ]
			then
				nvram set ${nvramKeyName}="$(cat "$theSavedFile")"
				doCommitNVRAM=true ; restoredOK=true
			fi
		fi
	done
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-06] ##
##-------------------------------------##
_Export_NVRAM_DHCP_Assignments_3006_()
{
	if [ "$fwInstalledBaseVers" -lt 3006 ] || \
	   [ $# -eq 0 ] || [ -z "$1" ] || [ ! -f "$1" ]
	then return 1
	fi
	local dhcpNVRAMvarKeyList  nvramVarKeyStr  nvramVarKey  nvramKeyVal

	dhcpNVRAMvarKeyList="$($NVRAM_Cmd show 2>/dev/null | grep -oE "^$NVRAM_3006_DHCPvar_RegExp0" | sort -u)"
	if [ "${#dhcpNVRAMvarKeyList}" -eq 0 ]
	then return 1
	fi
	for nvramVarKeyStr in $dhcpNVRAMvarKeyList
	do
		nvramVarKey="$(echo "$nvramVarKeyStr" | cut -d'=' -f1)"
		nvramKeyVal="$($NVRAM_Cmd get "$nvramVarKey")"
		if [ -n "$nvramKeyVal" ]
		then
			echo "$nvramKeyVal" > "$SCRIPT_DIR/.nvram_dhcp_$nvramVarKey"
			echo "$nvramKeyVal" | sed 's/</\n/g;s/>/|/g;s/<//g' | sed '/^$/d' >> "$1"
			nvram unset "$nvramVarKey"
			doCommitNVRAM=true
		fi
	done
}

##----------------------------------------------##
## OLDER F/W < "3004.386.4" NO LONGER SUPPORTED
## [3004.386.4 F/W was released on 2022-Jan-01]
##----------------------------------------------##
## Modified by Martinski W. [2025-Sep-05]
##----------------------------------------------##
_Export_DHCP_NVRAM_OLD_FW_Versions_()
{
	if false   ##[ "$(FirmwareVersionNum "3004.386.4")" ]##
	then
		if [ -f /jffs/nvram/dhcp_hostnames ]
		then
			if [ "$(wc -m < /jffs/nvram/dhcp_hostnames)" -le 1 ]
			then
				Print_Output true "DHCP hostnames NOT exported from NVRAM, no data found" "$PASS"
				Clear_Lock
				return 1
			fi
		elif [ "$($NVRAM_Cmd get dhcp_hostnames | wc -m)" -le 1 ]
		then
			Print_Output true "DHCP hostnames NOT exported from NVRAM, no data found" "$PASS"
			Clear_Lock
			return 1
		fi

		if [ -f /jffs/nvram/dhcp_staticlist ]
		then
			sed 's/</\n/g;s/>/ /g;s/<//g' /jffs/nvram/dhcp_staticlist | sed '/^$/d' > /tmp/yazdhcp-ips.tmp
		else
			$NVRAM_Cmd get dhcp_staticlist | sed 's/</\n/g;s/>/ /g;s/<//g'| sed '/^$/d' > /tmp/yazdhcp-ips.tmp
		fi

		if [ -f /jffs/nvram/dhcp_hostnames ]; then
			HOSTNAME_LIST=$(sed 's/>undefined//' /jffs/nvram/dhcp_hostnames)
		else
			HOSTNAME_LIST=$($NVRAM_Cmd get dhcp_hostnames | sed 's/>undefined//')
		fi

		OLDIFS=$IFS
		IFS="<"

		for HOST in $HOSTNAME_LIST
		do
			if [ "$HOST" = "" ]; then
				continue
			fi
			MAC=$(echo "$HOST" | cut -d ">" -f1)
			HOSTNAME=$(echo "$HOST" | cut -d ">" -f2)
			echo "$MAC $HOSTNAME" >> /tmp/yazdhcp-hosts.tmp
		done

		IFS=$OLDIFS

		sed -i 's/ $//' /tmp/yazdhcp-ips.tmp
		sed -i 's/ $//' /tmp/yazdhcp-hosts.tmp

		awk 'NR==FNR { k[$1]=$2; next } { print $0, k[$1] }' /tmp/yazdhcp-hosts.tmp /tmp/yazdhcp-ips.tmp > /tmp/yazdhcp.tmp

		echo "MAC,IP,HOSTNAME,DNS" > "$DHCP_Clients_LIST"
		sort -t . -k 3,3n -k 4,4n /tmp/yazdhcp.tmp > /tmp/yazdhcp_sorted.tmp

		while IFS='' read -r line || [ -n "$line" ]
		do
			if [ "$(echo "$line" | wc -w)" -eq 4 ]; then
				echo "$line" | awk '{ print ""$1","$2","$4","$3""; }' >> "$DHCP_Clients_LIST"
			else
				if ! Validate_IP "$(echo "$line" | cut -d " " -f3)" >/dev/null 2>&1; then
					printf "%s,\\n" "$(echo "$line" | sed 's/ /,/g')" >> "$DHCP_Clients_LIST"
				else
					echo "$line" | awk '{ print ""$1","$2","","$3""; }' >> "$DHCP_Clients_LIST"
				fi
			fi
		done < /tmp/yazdhcp_sorted.tmp

		rm -f /tmp/yazdhcp*.tmp

		if [ -f /jffs/nvram/dhcp_hostnames ]
		then
			cp -f /jffs/nvram/dhcp_hostnames "$SCRIPT_DIR/.nvram_jffs_dhcp_hostnames"
			rm -f /jffs/nvram/dhcp_hostnames
		fi
		$NVRAM_Cmd get dhcp_hostnames > "$SCRIPT_DIR/.nvram_dhcp_hostnames"
		nvram unset dhcp_hostnames
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Oct-10] ##
##-------------------------------------##
_CheckFor_UserCustom_IPaddr_Reservations_()
{
    local retCode=1  configAddRegExp  configAddFPath

    configAddRegExp="${JFFS_Configs_Dir}/dnsmasq*.conf.add"
    for configAddFPath in $(ls -1 $configAddRegExp 2>/dev/null)
    do
        if [ -s "$configAddFPath" ] && \
           grep -qE "^dhcp-host=.*${IPv4privtx_RegEx}" "$configAddFPath"
        then retCode=0 ; break
        fi
    done
    return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2025-Oct-10] ##
##-------------------------------------##
_NoticeFor_UserCustom_IPaddr_Reservations_()
{
	if _CheckFor_UserCustom_IPaddr_Reservations_
	then
		printf "\n${WarnBYLWct}*NOTE*:${CLRct}\n"
		printf "${BOLD}YazDHCP will *NOT* transfer any IP address reservations found in\n"
		printf "user-supplied custom files (e.g. ${WARN}/jffs/configs/dnsmasq*.conf.add${CLRct}).\n"
		printf "If you have such files, you will need to manually transfer all the\n"
		printf "IP address reservations to YazDHCP and then remove the entries from\n"
		printf "your custom files to prevent dnsmasq from getting duplicates.${CLRct}\n"
		if [ $# -gt 0 ] && [ "$1" = "true" ]
		then echo ; PressEnter ; echo ; fi
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Oct-10] ##
##----------------------------------------##
Export_FW_DHCP_NVRAM_JFFS()
{
	printf "\n${BOLD}Do you want to export DHCP IP address assignments and hostnames"
	printf "\nfrom NVRAM to %s internal client files?\n" "$SCRIPT_NAME"
	printf "\n%s will make backups of all the existing NVRAM DHCP data" "$SCRIPT_NAME"
	printf "\nas part of this export process.${CLRct}\n"

	_NoticeFor_UserCustom_IPaddr_Reservations_

	printf "\n${BOLD}Confirm export from NVRAM? (y|n):${CLEARct}  "
	read -r confirm
	case "$confirm" in
		y|Y)
			:
		;;
		*)
			Clear_Lock
			return 1
		;;
	esac
	echo

	if ! _CheckFor_NVRAM_DHCP_Assignments_3004_ && \
	   ! _CheckFor_NVRAM_DHCP_Assignments_3006_
	then
		Print_Output true "DHCP IP address assignments NOT exported from NVRAM. No NVRAM settings found." "$PASS"
		Clear_Lock
		return 1
	fi

	local doCommitNVRAM  retStatus=false
	local yazdhcpExportFile="/tmp/yazdhcp_EXPORT.tmp"

	doCommitNVRAM=false
	touch "$yazdhcpExportFile"
	if _CheckFor_NVRAM_DHCP_Assignments_3004_
	then
		_Export_NVRAM_DHCP_Assignments_3004_  "$yazdhcpExportFile"
	fi
	if _CheckFor_NVRAM_DHCP_Assignments_3006_
	then
		_Export_NVRAM_DHCP_Assignments_3006_  "$yazdhcpExportFile"
	fi
	"$doCommitNVRAM" && nvram commit

	if [ ! -s "$DHCP_Clients_LIST" ]
	then echo "MAC,IP,HOSTNAME,DNS" > "$DHCP_Clients_LIST"
	fi
	sort -t . -k 3,3n -k 4,4n "$yazdhcpExportFile" > /tmp/yazdhcp_SORTED.tmp

	while IFS='' read -r line || [ -n "$line" ]
	do
		if ! Validate_NVRAM_IPaddr_Reservation "$line"
		then continue
		fi
		echo "$line" | awk 'FS="|" { print ""$1","$2","$4","$3""; }' >> "$DHCP_Clients_LIST"
	done < /tmp/yazdhcp_SORTED.tmp

	if [ -s "$yazdhcpExportFile" ]
	then
		retStatus=true
		Print_Output true "DHCP settings were successfully exported from NVRAM" "$PASS"
	fi
	rm -f "$yazdhcpExportFile" /tmp/yazdhcp_SORTED.tmp

	"$retStatus" && _Check_ActiveGuestNetwork_SubnetInfo_

	if ! Process_DHCP_Clients && "$retStatus"
	then
		Print_Output true "Restarting dnsmasq for exported DHCP settings to take effect." "$PASS"
		service restart_dnsmasq >/dev/null 2>&1
	fi

	Clear_Lock
	"$retStatus" && return 0 || return 1
}

##----------------------------------------##
## Modified by Martinski W. [2025-Oct-18] ##
##----------------------------------------##
_CIDR_IPaddrBlockContainsIPaddr_()
{
   if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ] || \
      ! echo "$1" | grep -qE "^$IPv4privtx_RegEx" || \
      ! echo "$2" | grep -qE "^$IPv4privtx_RegEx"
   then return 1 ; fi

   local cidrNetIPaddr="${1%/*}"
   local subnetIPaddrs="$2"

   ## If FIRST octet does NOT match, the IP address is NOT included ##
   if [ "${subnetIPaddrs%%.*}" -ne "${cidrNetIPaddr%%.*}" ]
   then return 1
   fi

   awk -v aCIDR="$1" -v theIP="$2" '
      function ip2int(ipa, oct)
      { split(ipa,oct,".")
        return oct[1]*16777216 + oct[2]*65536 + oct[3]*256 + oct[4] }
      BEGIN{
         split(aCIDR,array,"/"); netIP=array[1]; bits=array[2]+0
         mask = bits==0 ? 0 : and(0xffffffff, lshift(0xffffffff,32-bits))
         exit and(ip2int(theIP),mask)==and(ip2int(netIP),mask) ? 0 : 1
      }'
}

##----------------------------------------##
## Modified by Martinski W. [2025-Oct-19] ##
##----------------------------------------##
Update_Hostnames_MainLAN()
{
	local theMACaddr  theIPaddr4  theHostName  theDNSaddr
	local theMACaddrTag  theIPaddr3  sameSubnet
	local LAN_IPaddr3="$(echo "$mainLAN_IPaddr" | cut -d'.' -f1-3)"

	while IFS=',' read -r theMACaddr theIPaddr4 theHostName theDNSaddr
	do
		if [ "$theMACaddr" = "MAC" ] || [ -z "$theHostName" ] || \
		   [ -z "$theMACaddr" ] || [ -z "$theIPaddr4" ] || \
		   ! echo "$theMACaddr" | grep -qE "^${MACaddr_RegEx}$" || \
		   ! echo "$theIPaddr4" | grep -qE "^${IPv4privtx_RegEx}$"
		then continue
		fi
		theMACaddrTag="#${theMACaddr}#"
		theIPaddr3="$(echo "$theIPaddr4" | cut -d'.' -f1-3)"

		if [ "$theIPaddr3" = "$LAN_IPaddr3" ] || \
		   _CIDR_IPaddrBlockContainsIPaddr_ "$mainNET_CIDR" "$theIPaddr4"
		then sameSubnet=true
		else sameSubnet=false
		fi
		[ "$sameSubnet" = "false" ] && continue

		## Check for duplicate "MAC" or "Hostname" in MAIN LAN subnet ##
		if [ -s "$hostNamesFileUPDT" ] && \
		   { grep -iq "$theMACaddrTag" "$hostNamesFileUPDT" || \
		     grep -iqE "^$IPv4privtx_RegEx ${theHostName}[[:blank:]]+" "$hostNamesFileUPDT"
		   }
		then continue  #Avoid duplicates in MAIN LAN subnet#
		fi

		echo "$theIPaddr4 $theHostName  $theMACaddrTag" >> "$hostNamesFileUPDT"
	done < "$DHCP_Clients_LIST"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
Update_Hostnames_GuestNet()
{
	local gnExistingMD5  gnUpdatedMD5  theIPaddr3
	local gnInfoStr  gnIFaceVarStr  gnListOfIFaces=""  sameSubnet
	local gnIFaceName  gnStartIPaddr4  gnStartIPaddr3  gnSubnet_CIDR
	local theMACaddr  theIPaddr4  theHostName  theDNSaddr  gnIFaceDelEntry
	local hostNamesFileGNETP  hostNamesFileGNAME  hostNamesFileGBKUP
	local hostNamesFileGUPDT  theMACaddrTag  retCode
	DUPL_HOST_CHECK=false  ##**TBD**##

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -gt 0 ]
	then
		gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	fi
	if [ -z "$gnListOfIFaces" ]
	then
		CleanUp_Hostnames_GuestNet
		return 1
	fi

	if ! "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then gnIFaceDelEntry=true
	else gnIFaceDelEntry=false
	fi
	retCode=1

	for gnIFaceName in $gnListOfIFaces
	do
		gnExistingMD5=""  gnUpdatedMD5=""
		hostNamesFileGNETP="${hostNamesFilePATH}_$gnIFaceName"
		hostNamesFileGNAME="${hostNamesFileNAME}_$gnIFaceName"
		hostNamesFileGBKUP="${TEMP_DIR}/${SCRIPT_NAME}_${hostNamesFileGNAME}.BKUP.$$"
		hostNamesFileGUPDT="${TEMP_DIR}/${SCRIPT_NAME}_${hostNamesFileGNAME}.UPDT.$$"

		if "$gnIFaceDelEntry"
		then
			if [ -s "$hostNamesFileGNETP" ]
			then
				retCode=0
				Print_Output true "DHCP hostname list for Guest Network [$gnIFaceName] was removed" "$WARN" oneline
				if [ "$fwInstalledBaseVers" -ge 3006 ]
				then RESTART_DNSMASQ=true
				fi
			fi
			rm -f "$hostNamesFileGNETP" "$hostNamesFileGBKUP" "$hostNamesFileGUPDT"
			continue
		fi

		if [ -s "$hostNamesFileGNETP" ]
		then
			gnExistingMD5="$(md5sum "$hostNamesFileGNETP" | awk '{print $1}')"
			cp -fp "$hostNamesFileGNETP" "$hostNamesFileGBKUP"
		fi
		printf '' > "$hostNamesFileGUPDT"

		gnIFaceVarStr="GNIFACE_${gnIFaceName}="
		gnStartIPaddr4="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f1)"
		gnStartIPaddr3="$(echo "$gnStartIPaddr4" | cut -d'.' -f1-3)"
		gnSubnet_CIDR="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f3)"

		while IFS=',' read -r theMACaddr theIPaddr4 theHostName theDNSaddr
		do
			if [ "$theMACaddr" = "MAC" ] || [ -z "$theHostName" ] || \
			   [ -z "$theMACaddr" ] || [ -z "$theIPaddr4" ]       || \
			   ! echo "$theMACaddr" | grep -qE "^${MACaddr_RegEx}$" || \
			   ! echo "$theIPaddr4" | grep -qE "^${IPv4privtx_RegEx}$"
			then continue
			fi
			theMACaddrTag="#${theMACaddr}#"
			theIPaddr3="$(echo "$theIPaddr4" | cut -d'.' -f1-3)"

			if [ "$theIPaddr3" = "$gnStartIPaddr3" ] || \
			   _CIDR_IPaddrBlockContainsIPaddr_ "$gnSubnet_CIDR" "$theIPaddr4"
			then sameSubnet=true
			else sameSubnet=false
			fi
			[ "$sameSubnet" = "false" ] && continue

			## Check for duplicate "MAC" or "Hostname" in MAIN LAN subnet ##
			if [ "$fwInstalledBaseVers" -lt 3006 ] && \
			   "$DUPL_HOST_CHECK" && [ -s "$hostNamesFilePATH" ] && \
			   { grep -iq "$theMACaddrTag" "$hostNamesFilePATH" && \
			     grep -iqE "^$IPv4privtx_RegEx ${theHostName}[[:blank:]]+" "$hostNamesFilePATH"
			   }
			then continue  #Avoid duplicates in MAIN LAN subnet#
			fi

			## Check for duplicate "MAC" or "Hostname" in GUEST subnet ##
			if [ -s "$hostNamesFileGUPDT" ] && \
			   { grep -iq "$theMACaddrTag" "$hostNamesFileGUPDT" || \
			     grep -iq "\b${theHostName}\b" "$hostNamesFileGUPDT"
			   }
			then continue  #Avoid duplicates in GUEST subnet#
			fi

			echo "$theIPaddr4 $theHostName  $theMACaddrTag" >> "$hostNamesFileGUPDT"
		done < "$DHCP_Clients_LIST"

		if [ "$(_GetFileSizeBytes_ "$hostNamesFileGUPDT")" -ge 3 ]
		then
			gnUpdatedMD5="$(md5sum "$hostNamesFileGUPDT" | awk '{print $1}')"
		fi
		if [ -n "$gnUpdatedMD5" ] && [ "$gnExistingMD5" != "$gnUpdatedMD5" ]
		then
			retCode=0
			mv -f "$hostNamesFileGUPDT" "$hostNamesFileGNETP"
			Print_Output true "DHCP hostname list for Guest Network [$gnIFaceName] updated successfully" "$PASS" oneline
			if [ "$fwInstalledBaseVers" -ge 3006 ]
			then RESTART_DNSMASQ=true
			fi
		elif [ -z "$gnUpdatedMD5" ]  #NO Entries#
		then
			printf '' > "$hostNamesFileGNETP"
			if [ -s "$hostNamesFileGBKUP" ]
			then
				retCode=0
				Print_Output true "DHCP hostname list for Guest Network [$gnIFaceName] was removed." "$WARN" oneline
				if [ "$fwInstalledBaseVers" -ge 3006 ]
				then RESTART_DNSMASQ=true
				fi
			fi
		else   #NO Changes#
			if [ "$(_GetFileSizeBytes_ "$hostNamesFileGBKUP")" -ge 3 ]
			then cp -fp "$hostNamesFileGBKUP" "$hostNamesFileGNETP"
			fi
			Print_Output true "DHCP hostname list for Guest Network [$gnIFaceName] remains unchanged" "$PASS" oneline
		fi
		if [ -s "$hostNamesFileGNETP" ] && \
		   [ "$fwInstalledBaseVers" -lt 3006 ]
		then
			cat "$hostNamesFileGNETP" >> "$hostNamesFileUPDT"
		fi
		rm -f "$hostNamesFileGUPDT"
		"$delBkupCopy" && rm -f "$hostNamesFileGBKUP"
		if [ "$(_GetFileSizeBytes_ "$hostNamesFileGNETP")" -lt 3 ]
		then rm -f "$hostNamesFileGNETP"
		fi
	done

	CleanUp_Hostnames_GuestNet
	return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-13] ##
##-------------------------------------##
CleanUp_Hostnames_GuestNet()
{
	local gnInfoStr  gnIFaceName  gnListOfIFaces=""
	local hostNamesRegExp  hostNamesFPath

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -gt 0 ]
	then
		gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	fi

	hostNamesRegExp="${SCRIPT_DIR}/.hostnames_*"
	for hostNamesFPath in $(ls -1 $hostNamesRegExp 2>/dev/null)
	do
		gnIFaceName="$(basename "$hostNamesFPath" | cut -d'_' -f2)"
		if ! echo "$gnIFaceName" | grep -qE "^${guestNetIFaces0RegExp}$" || \
		   echo "${gnListOfIFaces:=NONE}" | grep -qw "$gnIFaceName"
		then continue
		fi
		rm -f "$hostNamesFPath"
	done
}

##----------------------------------------##
## Modified by Martinski W. [2025-Oct-19] ##
##----------------------------------------##
Update_StaticList_MainLAN()
{
	local theMACaddr  theIPaddr4  theHostName  theDNSaddr
	local hostNameEntry  dhcpNetwkTagID  dhcpNetTagStr  theIPaddr3
	local LAN_IPaddr3="$(echo "$mainLAN_IPaddr" | cut -d'.' -f1-3)"

	_Get_DHCP_NetworkTagStr_ "$mainLAN_IPaddr" "MainLAN"

	while IFS=',' read -r theMACaddr theIPaddr4 theHostName theDNSaddr
	do
		if [ "$theMACaddr" = "MAC" ] || \
		   [ -z "$theMACaddr" ] || [ -z "$theIPaddr4" ] || \
		   ! echo "$theMACaddr" | grep -qE "^${MACaddr_RegEx}$" || \
		   ! echo "$theIPaddr4" | grep -qE "^${IPv4privtx_RegEx}$"
		then continue
		fi
		if [ -z "$theHostName" ]
		then hostNameEntry=""
		else hostNameEntry=",$theHostName"
		fi
		if [ -z "$dhcpNetwkTagID" ] || [ "$dhcpNetwkTagID" = "NONE" ]
		then dhcpNetTagStr=""
		else dhcpNetTagStr="set:${dhcpNetwkTagID},"
		fi

		## Check for duplicate IPv4 address in MAIN LAN subnet ##
		if [ -s "$staticListFileUPDT" ] && \
		   grep -q "\b${theIPaddr4}\b" "$staticListFileUPDT"
		then continue  #Avoid duplicates in MAIN LAN subnet#
		fi

		theIPaddr3="$(echo "$theIPaddr4" | cut -d'.' -f1-3)"
		if [ "$theIPaddr3" = "$LAN_IPaddr3" ] || \
		   _CIDR_IPaddrBlockContainsIPaddr_ "$mainNET_CIDR" "$theIPaddr4"
		then
			{
			   echo "${dhcpNetTagStr}${theMACaddr},set:${theMACaddr},${theIPaddr4}${hostNameEntry}"
			} >> "$staticListFileUPDT"
		fi
	done < "$DHCP_Clients_LIST"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
Update_StaticList_GuestNet()
{
	local gnExistingMD5  gnUpdatedMD5  theIPaddr3
	local gnInfoStr  gnIFaceVarStr  gnListOfIFaces=""
	local gnIFaceName  gnStartIPaddr4  gnStartIPaddr3  gnSubnet_CIDR
	local theMACaddr  theIPaddr4  theHostName  theDNSaddr
	local hostNameEntry  dhcpNetwkTagID  dhcpNetTagStr  retCode
	local staticListFileGNETP  staticListFileGNAME  staticListFileGBKUP
	local staticListFileGUPDT  gnIFaceDelEntry

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -gt 0 ]
	then
		gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	fi
	if [ -z "$gnListOfIFaces" ]
	then
		CleanUp_StaticList_GuestNet
		return 1
	fi

	if ! "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then gnIFaceDelEntry=true
	else gnIFaceDelEntry=false
	fi
	retCode=1

	for gnIFaceName in $gnListOfIFaces
	do
		gnExistingMD5=""  gnUpdatedMD5=""
		staticListFileGNETP="${staticListFilePATH}_$gnIFaceName"
		staticListFileGNAME="${staticListFileNAME}_$gnIFaceName"
		staticListFileGBKUP="${TEMP_DIR}/${SCRIPT_NAME}_${staticListFileGNAME}.BKUP.$$"
		staticListFileGUPDT="${TEMP_DIR}/${SCRIPT_NAME}_${staticListFileGNAME}.UPDT.$$"

		if "$gnIFaceDelEntry"
		then
			if [ -s "$staticListFileGNETP" ]
			then
				retCode=0
				Print_Output true "DHCP IP address reservation list for Guest Network [$gnIFaceName] was removed" "$WARN" oneline
				if [ "$fwInstalledBaseVers" -ge 3006 ]
				then RESTART_DNSMASQ=true
				fi
			fi
			rm -f "$staticListFileGNETP" "$staticListFileGBKUP" "$staticListFileGUPDT"
			continue
		fi
		if [ -s "$staticListFileGNETP" ]
		then
			gnExistingMD5="$(md5sum "$staticListFileGNETP" | awk '{print $1}')"
			cp -fp "$staticListFileGNETP" "$staticListFileGBKUP"
		fi
		printf '' > "$staticListFileGUPDT"

		gnIFaceVarStr="GNIFACE_${gnIFaceName}="
		gnStartIPaddr4="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f1)"
		gnStartIPaddr3="$(echo "$gnStartIPaddr4" | cut -d'.' -f1-3)"
		gnSubnet_CIDR="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f3)"
		dhcpNetwkTagID="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f4)"

		while IFS=',' read -r theMACaddr theIPaddr4 theHostName theDNSaddr
		do
			if [ "$theMACaddr" = "MAC" ] || \
			   [ -z "$theMACaddr" ] || [ -z "$theIPaddr4" ] || \
			   ! echo "$theMACaddr" | grep -qE "^${MACaddr_RegEx}$" || \
			   ! echo "$theIPaddr4" | grep -qE "^${IPv4privtx_RegEx}$"
			then continue
			fi
			if [ -z "$theHostName" ]
			then hostNameEntry=""
			else hostNameEntry=",$theHostName"
			fi
			if [ -z "$dhcpNetwkTagID" ] || [ "$dhcpNetwkTagID" = "NONE" ]
			then dhcpNetTagStr=""
			else dhcpNetTagStr="set:${dhcpNetwkTagID},"
			fi

			theIPaddr3="$(echo "$theIPaddr4" | cut -d'.' -f1-3)"
			if [ "$theIPaddr3" = "$gnStartIPaddr3" ] || \
			   _CIDR_IPaddrBlockContainsIPaddr_ "$gnSubnet_CIDR" "$theIPaddr4"
			then
				{
				    echo "${dhcpNetTagStr}${theMACaddr},set:${theMACaddr},${theIPaddr4}${hostNameEntry}" 
				} >> "$staticListFileGUPDT"
			fi
		done < "$DHCP_Clients_LIST"

		if [ "$(_GetFileSizeBytes_ "$staticListFileGUPDT")" -ge 3 ]
		then
			gnUpdatedMD5="$(md5sum "$staticListFileGUPDT" | awk '{print $1}')"
		fi
		if [ -n "$gnUpdatedMD5" ] && [ "$gnExistingMD5" != "$gnUpdatedMD5" ]
		then
			retCode=0
			mv -f "$staticListFileGUPDT" "$staticListFileGNETP"
			Print_Output true "DHCP IP address reservation list for Guest Network [$gnIFaceName] updated successfully" "$PASS" oneline
			if [ "$fwInstalledBaseVers" -ge 3006 ]
			then RESTART_DNSMASQ=true
			fi
		elif [ -z "$gnUpdatedMD5" ]  #NO Entries#
		then
			printf '' > "$staticListFileGNETP"
			if [ -s "$staticListFileGBKUP" ]
			then
				retCode=0
				Print_Output true "DHCP IP address reservation list for Guest Network [$gnIFaceName] was removed." "$WARN" oneline
				if [ "$fwInstalledBaseVers" -ge 3006 ]
				then RESTART_DNSMASQ=true
				fi
			fi
		else   #NO Changes#
			if [ "$(_GetFileSizeBytes_ "$staticListFileGBKUP")" -ge 3 ]
			then cp -fp "$staticListFileGBKUP" "$staticListFileGNETP"
			fi
			Print_Output true "DHCP IP address reservation list for Guest Network [$gnIFaceName] remains unchanged" "$PASS" oneline
		fi
		if [ -s "$staticListFileGNETP" ] && \
		   [ "$fwInstalledBaseVers" -lt 3006 ]
		then
			cat "$staticListFileGNETP" >> "$staticListFileUPDT"
		fi
		rm -f "$staticListFileGUPDT"
		"$delBkupCopy" && rm -f "$staticListFileGBKUP"
		if [ "$(_GetFileSizeBytes_ "$staticListFileGNETP")" -lt 3 ]
		then rm -f "$staticListFileGNETP"
		fi
	done

	CleanUp_StaticList_GuestNet
	return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-13] ##
##-------------------------------------##
CleanUp_StaticList_GuestNet()
{
	local gnInfoStr  gnIFaceName  gnListOfIFaces=""
	local staticListRegExp  staticListFPath

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -gt 0 ]
	then
		gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	fi

	staticListRegExp="${SCRIPT_DIR}/.staticlist_*"
	for staticListFPath in $(ls -1 $staticListRegExp 2>/dev/null)
	do
		gnIFaceName="$(basename "$staticListFPath" | cut -d'_' -f2)"
		if ! echo "$gnIFaceName" | grep -qE "^${guestNetIFaces0RegExp}$" || \
		   echo "${gnListOfIFaces:=NONE}" | grep -qw "$gnIFaceName"
		then continue
		fi
		rm -f "$staticListFPath"
	done
}

##----------------------------------------##
## Modified by Martinski W. [2025-Oct-19] ##
##----------------------------------------##
Update_OptionsList_MainLAN()
{
	local theMACaddr  theIPaddr4  theHostName  theDNSaddr
	local dhcpNetwkTagID  dhcpNetTagStr  theIPaddr3
	local LAN_IPaddr3="$(echo "$mainLAN_IPaddr" | cut -d'.' -f1-3)"

	_Get_DHCP_NetworkTagStr_ "$mainLAN_IPaddr" "MainLAN"

	while IFS=',' read -r theMACaddr theIPaddr4 theHostName theDNSaddr
	do
		if [ "$theMACaddr" = "MAC" ] || [ -z "$theDNSaddr" ] || \
		   [ -z "$theMACaddr" ] || [ -z "$theIPaddr4" ]      || \
		   ! echo "$theMACaddr" | grep -qE "^${MACaddr_RegEx}$" || \
		   ! echo "$theIPaddr4" | grep -qE "^${IPv4privtx_RegEx}$"
		then continue
		fi
		if [ -z "$dhcpNetwkTagID" ] || [ "$dhcpNetwkTagID" = "NONE" ]
		then dhcpNetTagStr=""
		else dhcpNetTagStr="tag:${dhcpNetwkTagID},"
		fi

		theIPaddr3="$(echo "$theIPaddr4" | cut -d'.' -f1-3)"
		if [ "$theIPaddr3" = "$LAN_IPaddr3" ] || \
		   _CIDR_IPaddrBlockContainsIPaddr_ "$mainNET_CIDR" "$theIPaddr4"
		then
			{
			   echo "${dhcpNetTagStr}tag:${theMACaddr},6,$theDNSaddr"
			} >> "$optionsListFileUPDT"
		fi
	done < "$DHCP_Clients_LIST"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
Update_OptionsList_GuestNet()
{
	local gnExistingMD5  gnUpdatedMD5  theIPaddr3
	local gnInfoStr  gnIFaceVarStr  gnListOfIFaces=""
	local gnIFaceName  gnStartIPaddr4  gnStartIPaddr3  gnSubnet_CIDR
	local theMACaddr  theIPaddr4  theHostName  theDNSaddr
	local dhcpNetwkTagID  dhcpNetTagStr  gnIFaceDelEntry
	local optionsListFileGNETP  optionsListFileGNAME  optionsListFileGBKUP
	local optionsListFileGUPDT  retCode

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -gt 0 ]
	then
		gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	fi
	if [ -z "$gnListOfIFaces" ]
	then
		CleanUp_OptionsList_GuestNet
		return 1
	fi

	if ! "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then gnIFaceDelEntry=true
	else gnIFaceDelEntry=false
	fi
	retCode=1

	for gnIFaceName in $gnListOfIFaces
	do
		gnExistingMD5=""  gnUpdatedMD5=""
		optionsListFileGNETP="${optionsListFilePATH}_$gnIFaceName"
		optionsListFileGNAME="${optionsListFileNAME}_$gnIFaceName"
		optionsListFileGBKUP="${TEMP_DIR}/${SCRIPT_NAME}_${optionsListFileGNAME}.BKUP.$$"
		optionsListFileGUPDT="${TEMP_DIR}/${SCRIPT_NAME}_${optionsListFileGNAME}.UPDT.$$"

		if "$gnIFaceDelEntry"
		then
			if [ -s "$optionsListFileGNETP" ]
			then
				retCode=0
				Print_Output true "DHCP options list for Guest Network [$gnIFaceName] was removed" "$WARN" oneline
				if [ "$fwInstalledBaseVers" -ge 3006 ]
				then RESTART_DNSMASQ=true
				fi
			fi
			rm -f "$optionsListFileGNETP" "$optionsListFileGBKUP" "$optionsListFileGUPDT"
			continue
		fi
		if [ -s "$optionsListFileGNETP" ]
		then
			gnExistingMD5="$(md5sum "$optionsListFileGNETP" | awk '{print $1}')"
			cp -fp "$optionsListFileGNETP" "$optionsListFileGBKUP"
		fi
		printf '' > "$optionsListFileGUPDT"

		gnIFaceVarStr="GNIFACE_${gnIFaceName}="
		gnStartIPaddr4="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f1)"
		gnStartIPaddr3="$(echo "$gnStartIPaddr4" | cut -d'.' -f1-3)"
		gnSubnet_CIDR="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f3)"
		dhcpNetwkTagID="$(echo "$gnInfoStr" | grep -E "^${gnIFaceVarStr}.*" | cut -d'=' -f2 | cut -d',' -f4)"

		while IFS=',' read -r theMACaddr theIPaddr4 theHostName theDNSaddr
		do
			if [ "$theMACaddr" = "MAC" ] || [ -z "$theDNSaddr" ] || \
			   [ -z "$theMACaddr" ] || [ -z "$theIPaddr4" ]      || \
			   ! echo "$theMACaddr" | grep -qE "^${MACaddr_RegEx}$" || \
			   ! echo "$theIPaddr4" | grep -qE "^${IPv4privtx_RegEx}$"
			then continue
			fi
			if [ -z "$dhcpNetwkTagID" ] || [ "$dhcpNetwkTagID" = "NONE" ]
			then dhcpNetTagStr=""
			else dhcpNetTagStr="tag:${dhcpNetwkTagID},"
			fi

			theIPaddr3="$(echo "$theIPaddr4" | cut -d'.' -f1-3)"
			if [ "$theIPaddr3" = "$gnStartIPaddr3" ] || \
			   _CIDR_IPaddrBlockContainsIPaddr_ "$gnSubnet_CIDR" "$theIPaddr4"
			then
				{
				    echo "${dhcpNetTagStr}tag:${theMACaddr},6,$theDNSaddr" 
				} >> "$optionsListFileGUPDT"
			fi
		done < "$DHCP_Clients_LIST"

		if [ "$(_GetFileSizeBytes_ "$optionsListFileGUPDT")" -ge 3 ]
		then
			gnUpdatedMD5="$(md5sum "$optionsListFileGUPDT" | awk '{print $1}')"
		fi
		if [ -n "$gnUpdatedMD5" ] && [ "$gnExistingMD5" != "$gnUpdatedMD5" ]
		then
			retCode=0
			mv -f "$optionsListFileGUPDT" "$optionsListFileGNETP"
			Print_Output true "DHCP options list for Guest Network [$gnIFaceName] updated successfully" "$PASS" oneline
			if [ "$fwInstalledBaseVers" -ge 3006 ]
			then RESTART_DNSMASQ=true
			fi
		elif [ -z "$gnUpdatedMD5" ]  #NO Entries#
		then
			printf '' > "$optionsListFileGNETP"
			if [ -s "$optionsListFileGBKUP" ]
			then
				retCode=0
				Print_Output true "DHCP options list for Guest Network [$gnIFaceName] was removed." "$WARN" oneline
				if [ "$fwInstalledBaseVers" -ge 3006 ]
				then RESTART_DNSMASQ=true
				fi
			fi
		else   #NO Changes#
			if [ "$(_GetFileSizeBytes_ "$optionsListFileGBKUP")" -ge 3 ]
			then cp -fp "$optionsListFileGBKUP" "$optionsListFileGNETP"
			fi
			Print_Output true "DHCP options list for Guest Network [$gnIFaceName] remains unchanged" "$PASS" oneline
		fi
		if [ -s "$optionsListFileGNETP" ] && \
		   [ "$fwInstalledBaseVers" -lt 3006 ]
		then
			cat "$optionsListFileGNETP" >> "$optionsListFileUPDT"
		fi
		rm -f "$optionsListFileGUPDT"
		"$delBkupCopy" && rm -f "$optionsListFileGBKUP"
		if [ "$(_GetFileSizeBytes_ "$optionsListFileGNETP")" -lt 3 ]
		then rm -f "$optionsListFileGNETP"
		fi
	done

	CleanUp_OptionsList_GuestNet
	return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-13] ##
##-------------------------------------##
CleanUp_OptionsList_GuestNet()
{
	local gnInfoStr  gnIFaceName  gnListOfIFaces=""
	local optionsListRegExp  optionsListFPath

	gnInfoStr="$(_Get_GuestNetwork_SubnetInfo_)"
	if [ "${#gnInfoStr}" -gt 0 ]
	then
		gnListOfIFaces="$(echo "$gnInfoStr" | cut -d'=' -f1 | cut -d'_' -f2)"
	fi

	optionsListRegExp="${SCRIPT_DIR}/.optionslist_*"
	for optionsListFPath in $(ls -1 $optionsListRegExp 2>/dev/null)
	do
		gnIFaceName="$(basename "$optionsListFPath" | cut -d'_' -f2)"
		if ! echo "$gnIFaceName" | grep -qE "^${guestNetIFaces0RegExp}$" || \
		   echo "${gnListOfIFaces:=NONE}" | grep -qw "$gnIFaceName"
		then continue
		fi
		rm -f "$optionsListFPath"
	done
}

##----------------------------------------##
## Modified by Martinski W. [2025-Nov-14] ##
##----------------------------------------##
Update_Hostnames()
{
	local lanExistingMD5=""  lanUpdatedMD5=""  msgTagStr=""
	local hostNamesFileBKUP="${TEMP_DIR}/${SCRIPT_NAME}_${hostNamesFileNAME}.BKUP.$$"
	local hostNamesFileUPDT="${TEMP_DIR}/${SCRIPT_NAME}_${hostNamesFileNAME}.UPDT.$$"

	if [ -s "$hostNamesFilePATH" ]
	then
		lanExistingMD5="$(md5sum "$hostNamesFilePATH" | awk '{print $1}')"
		cp -fp "$hostNamesFilePATH" "$hostNamesFileBKUP"
	fi
	printf '' > "$hostNamesFileUPDT"

	Update_Hostnames_MainLAN
	Update_Hostnames_GuestNet

	if [ $? -eq 0 ] || "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then msgTagStr="for main LAN [$mainLAN_IFname] "
	fi

	if [ "$(_GetFileSizeBytes_ "$hostNamesFileUPDT")" -ge 3 ]
	then
		lanUpdatedMD5="$(md5sum "$hostNamesFileUPDT" | awk '{print $1}')"
	fi
	if [ -n "$lanUpdatedMD5" ] && [ "$lanExistingMD5" != "$lanUpdatedMD5" ]
	then
		mv -f "$hostNamesFileUPDT" "$hostNamesFilePATH"
		Print_Output true "DHCP hostname list ${msgTagStr}updated successfully" "$PASS" oneline
		RESTART_DNSMASQ=true
	elif [ -n "$lanUpdatedMD5" ]  #NO Changes#
	then
		if [ "$(_GetFileSizeBytes_ "$hostNamesFileBKUP")" -ge 3 ]
		then cp -fp "$hostNamesFileBKUP" "$hostNamesFilePATH"
		fi
		"$verboseMode" && \
		Print_Output true "DHCP hostname list ${msgTagStr}remains unchanged" "$PASS" oneline
	fi

	rm -f "$hostNamesFileUPDT"
	"$delBkupCopy" && rm -f "$hostNamesFileBKUP"
	if [ "$(_GetFileSizeBytes_ "$hostNamesFilePATH")" -lt 3 ]
	then rm -f "$hostNamesFilePATH"
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Update_StaticList()
{
	local lanExistingMD5=""  lanUpdatedMD5=""  msgTagStr=""
	local staticListFileBKUP="${TEMP_DIR}/${SCRIPT_NAME}_${staticListFileNAME}.BKUP.$$"
	local staticListFileUPDT="${TEMP_DIR}/${SCRIPT_NAME}_${staticListFileNAME}.UPDT.$$"

	if [ -s "$staticListFilePATH" ]
	then
		lanExistingMD5="$(md5sum "$staticListFilePATH" | awk '{print $1}')"
		cp -fp "$staticListFilePATH" "$staticListFileBKUP"
	fi
	printf '' > "$staticListFileUPDT"

	Update_StaticList_MainLAN
	Update_StaticList_GuestNet

	if [ $? -eq 0 ] || "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then msgTagStr="for main LAN [$mainLAN_IFname] "
	fi

	if [ "$(_GetFileSizeBytes_ "$staticListFileUPDT")" -ge 3 ]
	then
		lanUpdatedMD5="$(md5sum "$staticListFileUPDT" | awk '{print $1}')"
	fi
	if [ -n "$lanUpdatedMD5" ] && [ "$lanExistingMD5" != "$lanUpdatedMD5" ]
	then
		mv -f "$staticListFileUPDT" "$staticListFilePATH"
		Print_Output true "DHCP IP address reservation list ${msgTagStr}updated successfully" "$PASS" oneline
		RESTART_DNSMASQ=true
	elif [ -n "$lanUpdatedMD5" ]  #NO Changes#
	then
		if [ "$(_GetFileSizeBytes_ "$staticListFileBKUP")" -ge 3 ]
		then cp -fp "$staticListFileBKUP" "$staticListFilePATH"
		fi
		"$verboseMode" && \
		Print_Output true "DHCP IP address reservation list ${msgTagStr}remains unchanged" "$PASS" oneline
	fi

	rm -f "$staticListFileUPDT"
	"$delBkupCopy" && rm -f "$staticListFileBKUP"
	if [ "$(_GetFileSizeBytes_ "$staticListFilePATH")" -lt 3 ]
	then rm -f "$staticListFilePATH"
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Update_OptionsList()
{
	local lanExistingMD5=""  lanUpdatedMD5=""  msgTagStr=""
	local optionsListFileBKUP="${TEMP_DIR}/${SCRIPT_NAME}_${optionsListFileNAME}.BKUP.$$"
	local optionsListFileUPDT="${TEMP_DIR}/${SCRIPT_NAME}_${optionsListFileNAME}.UPDT.$$"

	if [ -s "$optionsListFilePATH" ]
	then
		lanExistingMD5="$(md5sum "$optionsListFilePATH" | awk '{print $1}')"
		cp -fp "$optionsListFilePATH" "$optionsListFileBKUP"
	fi
	printf '' > "$optionsListFileUPDT"

	Update_OptionsList_MainLAN
	Update_OptionsList_GuestNet

	if [ $? -eq 0 ] || "$(_AllowGuestNetwork_IP_Reservations_ check)"
	then msgTagStr="for main LAN [$mainLAN_IFname] "
	fi

	if [ "$(_GetFileSizeBytes_ "$optionsListFileUPDT")" -ge 3 ]
	then
		lanUpdatedMD5="$(md5sum "$optionsListFileUPDT" | awk '{print $1}')"
	fi
	if [ -n "$lanUpdatedMD5" ] && [ "$lanExistingMD5" != "$lanUpdatedMD5" ]
	then
		mv -f "$optionsListFileUPDT" "$optionsListFilePATH"
		Print_Output true "DHCP options list ${msgTagStr}updated successfully" "$PASS" oneline
		RESTART_DNSMASQ=true
	elif [ -n "$lanUpdatedMD5" ]  #NO Changes#
	then
		if [ "$(_GetFileSizeBytes_ "$optionsListFileBKUP")" -ge 3 ]
		then cp -fp "$optionsListFileBKUP" "$optionsListFilePATH"
		fi
		"$verboseMode" && \
		Print_Output true "DHCP options list ${msgTagStr}remains unchanged" "$PASS" oneline
	fi

	rm -f "$optionsListFileUPDT"
	"$delBkupCopy" && rm -f "$optionsListFileBKUP"
	if [ "$(_GetFileSizeBytes_ "$optionsListFilePATH")" -lt 3 ]
	then rm -f "$optionsListFilePATH"
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Process_DHCP_Clients()
{
	local retCode=1  lanDomainStr
	local delBkupCopy=true  verboseMode
	local hostNamesFileNAME='hostnames'
	local hostNamesFilePATH="${SCRIPT_DIR}/.$hostNamesFileNAME"
	local staticListFileNAME='staticlist'
	local staticListFilePATH="${SCRIPT_DIR}/.$staticListFileNAME"
	local optionsListFileNAME='optionslist'
	local optionsListFilePATH="${SCRIPT_DIR}/.$optionsListFileNAME"

	if [ $# -gt 0 ] && { [ "$1" = "true" ] || [ "$1" = "false" ] ; }
	then RESTART_DNSMASQ="$1"
	else RESTART_DNSMASQ=false
	fi

	if [ ! -s "$DHCP_Clients_LIST" ] || \
	   ! grep -qv "MAC,IP,HOSTNAME,DNS" "$DHCP_Clients_LIST"
	then
		printf '' > "$hostNamesFilePATH"
		printf '' > "$staticListFilePATH"
		printf '' > "$optionsListFilePATH"
		Print_Output true "No DHCP client IP address assignments were found." "$WARN"
		return 1
	fi

	lanDomainStr="$(_GetNetwork_LAN_DomainInfo_)"
	if [ "$lanDomainStr" != "$LAN_DomainName" ]
	then
		RESTART_DNSMASQ=true
		_SetNetwork_LAN_DomainInfo_
		Print_Output true "The router's LAN Domain Name has changed." "$WARN" oneline
	fi

	verboseMode="${setVerboseMode:=true}"
	Update_Hostnames
	Update_StaticList
	Update_OptionsList

	if "$RESTART_DNSMASQ"
	then
		retCode=0
		Auto_DNSMASQ create true
	fi
	return "$retCode"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_CenterTextStr_()
{
    if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ] || \
       ! echo "$2" | grep -qE "^[1-9][0-9]+$"
    then echo ; return 1
    fi
    local stringLen="${#1}"
    local space1Len="$((($2 - stringLen)/2))"
    local space2Len="$space1Len"
    local totalLen="$((space1Len + stringLen + space2Len))"

    if [ "$totalLen" -lt "$2" ]
    then space2Len="$((space2Len + 1))"
    elif [ "$totalLen" -gt "$2" ]
    then space1Len="$((space1Len - 1))"
    fi
    if [ "$space1Len" -gt 0 ] && [ "$space2Len" -gt 0 ]
    then printf "%*s%s%*s" "$space1Len" '' "$1" "$space2Len" ''
    else printf "%s" "$1"
    fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-06] ##
##----------------------------------------##
ScriptHeader()
{
	clear
	local spaceLen=52  colorCT
	[ "$SCRIPT_BRANCH" = "master" ] && colorCT="$GRNct" || colorCT="$MGNTct"
	echo
	printf "${BOLD}##########################################################${CLEARct}\n"
	printf "${BOLD}##                                                      ##${CLEARct}\n"
	printf "${BOLD}##  __     __          _____   _    _   _____  _____    ##${CLEARct}\n"
	printf "${BOLD}##  \ \   / /         |  __ \ | |  | | / ____||  __ \   ##${CLEARct}\n"
	printf "${BOLD}##   \ \_/ /__ _  ____| |  | || |__| || |     | |__) |  ##${CLEARct}\n"
	printf "${BOLD}##    \   // _  ||_  /| |  | ||  __  || |     |  ___/   ##${CLEARct}\n"
	printf "${BOLD}##     | || (_| | / / | |__| || |  | || |____ | |       ##${CLEARct}\n"
	printf "${BOLD}##     |_| \__,_|/___||_____/ |_|  |_| \_____||_|       ##${CLEARct}\n"
	printf "${BOLD}##                                                      ##${CLEARct}\n"
	printf "${BOLD}## ${GRNct}%s${CLRct}${BOLD} ##${CLRct}\n" "$(_CenterTextStr_ "$versionMod_TAG" "$spaceLen")"
	printf "${BOLD}## ${colorCT}%s${CLRct}${BOLD} ##${CLRct}\n" "$(_CenterTextStr_ "$branchxStr_TAG" "$spaceLen")"
	printf "${BOLD}##                                                      ##${CLEARct}\n"
	printf "${BOLD}##         https://github.com/AMTM-OSR/YazDHCP          ##${CLEARct}\n"
	printf "${BOLD}##    Forked from https://github.com/jackyaz/YazDHCP    ##${CLEARct}\n"
	printf "${BOLD}##                                                      ##${CLEARct}\n"
	printf "${BOLD}##########################################################${CLEARct}\n\n"
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
_Check_ActiveGuestNetwork_SubnetInfo_()
{
   local gnListOfIFaces=""  gnIFaceName  gnInfoStr1  gnInfoStr2
   local gnSubnetCIDR  gnSubnetMask  gnStartIPadd  gnIFaceCount
   local sleepSecs=20

   _Update_GuestNetCheck_Status_ InProgress

   _Get_ActiveGuestNetwork_VirtualInterfaces_
   if [ -z "$gnListOfIFaces" ]
   then
       _Init_ActiveGuestNetwork_SubnetInfo_
       if "$inStartupMode" || "$wifiRestarted"
       then  ## Try again after some timeout ##
           if [ -s "${JFFS_SCRIPTS}/YazFi" ]
           then sleepSecs=60
           elif [ "$fwInstalledBaseVers" -lt 3006 ]
           then sleepSecs=30
           fi
           gnCheckAttemptNum="$((gnCheckAttemptNum + 1))"
           if [ "$gnCheckAttemptNum" -ge 2 ]
           then inStartupMode=false ; wifiRestarted=false
           fi
           Print_Output true "Trying again. Check for available Guest Networks in $sleepSecs sec." "$PASS"
           ( sleep "$sleepSecs" ; _Check_ActiveGuestNetwork_SubnetInfo_ ) &
       else
           _AllowGuestNetwork_IP_Reservations_ reset false
       fi
       _Update_GuestNetCheck_Status_ DONE
       return 1
   fi

   {
      echo 'var foundActiveGuestNetworks = true;'
      echo 'var allowGuestNet_IP_Reservation = true;'
      printf 'var guestNetwork_SubnetInfoArray ='
   } > "$guestNetInfoJSfilePath"

   _Reset_GuestNetwork_SubnetInfo_

   gnIFaceCount=0
   gnListOfIFaces="$(echo "$gnListOfIFaces" | sort -i)"

   for gnIFaceName in $gnListOfIFaces
   do
       gnInfoStr1="$(ifconfig "$gnIFaceName" | grep -E -A1 "^$guestNetIFaces1RegExp")"
       gnInfoStr2="$(ip route show | grep -E "dev[[:blank:]]* ${gnIFaceName}[[:blank:]]* proto kernel")"
       if [ "${#gnInfoStr1}" -eq 0 ] || [ "${#gnInfoStr2}" -eq 0 ]
       then
           Print_Output true "Guest Network Interface [$gnIFaceName] was *NOT* found." "$ERR"
           continue
       fi
       gnSubnetCIDR="$(echo "$gnInfoStr2" | awk -F' ' '{print $1}')"
       gnSubnetMask="$(echo "$gnInfoStr1" | grep -oE " Mask:${IPv4addrs_RegEx}" | awk -F':' '{print $2}')"
       gnStartIPadd="$(echo "$gnInfoStr1" | grep -oE " inet addr:${IPv4privtx_RegEx}" | awk -F':' '{print $2}')"

       if [ -z "$gnSubnetCIDR" ] || [ -z "$gnSubnetMask" ] || [ -z "$gnStartIPadd" ]
       then
           Print_Output true "Guest Network Interface [$gnIFaceName] info *NOT* found." "$ERR"
           continue
       fi
       if ! _Add_GuestNetwork_SubnetInfo_
       then continue
       fi
       if [ "$gnIFaceCount" -gt 0 ]
       then printf ',\n'   >> "$guestNetInfoJSfilePath"
       else printf '\n[\n' >> "$guestNetInfoJSfilePath"
       fi
       {
           printf "   { GN_IFACE: '${gnIFaceName}',\n"
           printf "     START_IP: '${gnStartIPadd}',\n"
           printf "     NET_MASK: '${gnSubnetMask}',\n"
           printf "     NET_CIDR: '${gnSubnetCIDR}'\n"
           printf '   }'
       } >> "$guestNetInfoJSfilePath"
       gnIFaceCount="$((gnIFaceCount + 1))"
   done

   if [ "$gnIFaceCount" -eq 0 ]
   then
       printf ' [];\n' >> "$guestNetInfoJSfilePath"
       _Set_FoundActiveGuestNetworks_ false
       _AllowGuestNetwork_IP_Reservations_ reset false
       Print_Output LogOnly "Active Guest Network Interfaces *NOT* found." "$ERR"
   else
       printf '\n];\n' >> "$guestNetInfoJSfilePath"
       if ! "$(_Is_DHCP_Static_IPs_Enabled_)" || \
          ! "$(_AllowGuestNetwork_IP_Reservations_ check)"
       then
           _AllowGuestNetwork_IP_Reservations_ disable false
          Print_Output LogOnly "Guest Network IP Address Reservations *NOT* allowed." "$ERR"
       fi
   fi
   _Update_GuestNetCheck_Status_ DONE
}

##----------------------------------------##
## Modified by Martinski W. [2025-Aug-23] ##
##----------------------------------------##
MainMenu()
{
	local showexport  menuOption  srMenuOptStr  gnMenuOptStr  dhcpStaticIPsOK
	local allowGuestNetIPaddrReservations  gnAllowReservationsMenuSetting
	isInteractiveMenuMode=true

	_HandleInvalidOption_()
	{
		[ -n "$menuOption" ] && \
		printf "\n${REDct}INVALID input [$menuOption]${CLRct}"
		printf "\nPlease choose a valid option.\n\n"
		PressEnter
	}

	printf "  ${GRNct}1${CLRct}.  Process ${GRNct}${DHCP_Clients_LIST}${CLRct}\n\n"

	srMenuOptStr="Save/Restore custom user icons"
	if CheckForCustomIconFiles || CheckForSavedIconFiles
	then
		printf "  ${GRNct}2${CLRct}.  ${srMenuOptStr} found in the ${GRNct}${userIconsDIRpath}${CLRct} directory\n\n"
	else
		printf "  ${GRAYEDct}2${CLRct}.  ${GRAYct}${srMenuOptStr}${CLRct}\n"
		printf "      ${GRAYct}[Currently: ${GRAYEDct} UNAVAILABLE ${CLRct}${GRAYct}]${CLRct}\n\n"
	fi

	dhcpStaticIPsOK="$(_Is_DHCP_Static_IPs_Enabled_)"
	allowGuestNetIPaddrReservations="$(_AllowGuestNetwork_IP_Reservations_ check)"
	if "$dhcpStaticIPsOK" && "$allowGuestNetIPaddrReservations"
	then gnAllowReservationsMenuSetting="${GRNct}ENABLED${CLRct}"
	else gnAllowReservationsMenuSetting="${MGNTct}DISABLED${CLRct}"
	fi

	gnMenuOptStr="Allow Guest Network Client DHCP IP Address Reservations"
	if "$dhcpStaticIPsOK" && _Get_ActiveGuestNetwork_VirtualInterfaces_
	then
		printf " ${GRNct}gn${CLRct}.  ${gnMenuOptStr}\n"
		printf "      [Currently: $gnAllowReservationsMenuSetting]\n\n"
	else
		printf " ${GRAYEDct}gn${CLRct}.  ${GRAYct}${gnMenuOptStr}${CLRct}\n"
		printf "      ${GRAYct}[Currently: ${GRAYEDct} UNAVAILABLE ${CLRct}${GRAYct}]${CLRct}\n\n"
	fi

	if _CheckFor_NVRAM_DHCP_Assignments_3004_ || \
	   _CheckFor_NVRAM_DHCP_Assignments_3006_
	then showexport=true
	else showexport=false
	fi
	if "$showexport"
	then
		printf "  ${GRNct}x${CLRct}.  Export DHCP IP address assignments from NVRAM to %s\n\n" "$SCRIPT_NAME"
	fi
	printf "  ${GRNct}u${CLRct}.  Check for updates\n"
	printf " ${GRNct}uf${CLRct}.  Update %s with latest version (force update)\n\n" "$SCRIPT_NAME"
	printf "  ${GRNct}e${CLRct}.  Exit %s\n\n" "$SCRIPT_NAME"
	printf "  ${GRNct}z${CLRct}.  Uninstall %s\n\n" "$SCRIPT_NAME"
	printf "${BOLD}##########################################################${CLEARct}\n\n"

	while true
	do
		printf "Choose an option:  "
		read -r menuOption
		case "$menuOption" in
			1)
				printf "\n"
				if Check_Lock menu; then
					Menu_ProcessDHCPClients
				fi
				PressEnter
				break
			;;
			2)
				if "$iconsFound" || "$backupsFound"
				then
					printf "\n"
					if Check_Lock menu; then
						Menu_CustomUserIconsOps
					else
						PressEnter
					fi
				else
					_HandleInvalidOption_
				fi
				break
			;;
			x)
				if "$showexport"
				then
					printf "\n"
					if Check_Lock menu
					then
						if ! Export_FW_DHCP_NVRAM_JFFS
						then
							_Check_ActiveGuestNetwork_SubnetInfo_
						fi
					fi
					PressEnter
				else
					_HandleInvalidOption_
				fi
				break
			;;
			u)
				printf "\n"
				if Check_Lock menu; then
					Menu_Update
				fi
				PressEnter
				break
			;;
			uf)
				printf "\n"
				if Check_Lock menu; then
					Menu_ForceUpdate
				fi
				PressEnter
				break
			;;
			gn)
				printf "\nPlease wait...\n"
				if "$dhcpStaticIPsOK" && _Get_ActiveGuestNetwork_VirtualInterfaces_
				then
					if ! "$allowGuestNetIPaddrReservations"
					then
						_NoticeFor_UserCustom_IPaddr_Reservations_ true
						_AllowGuestNetwork_IP_Reservations_ enable
					else
						_AllowGuestNetwork_IP_Reservations_ disable
					fi
					echo
				elif "$dhcpStaticIPsOK"
				then
					printf "\n${WARN}No available Guest Network with a subnet range separate from the main LAN subnet was found.${CLEARct}\n\n"
				else
					printf "\n${WARN}The feature to manually assigned DHCP IP address reservations is NOT enabled on the webUI page.${CLEARct}\n\n"
				fi
				PressEnter
				break
			;;
			e)
				ScriptHeader
				printf "\n${BOLD}Thanks for using %s!${CLEARct}\n\n\n" "$SCRIPT_NAME"
				exit 0
			;;
			z)
				while true
				do
					printf "\n${BOLD}Are you sure you want to uninstall %s? (y/n)${CLEARct}\n" "$SCRIPT_NAME"
					read -r confirm
					case "$confirm" in
						y|Y)
							Menu_Uninstall
							exit 0
						;;
						*)
							break
						;;
					esac
				done
				break
			;;
			*)
				_HandleInvalidOption_
				break
			;;
		esac
	done

	ScriptHeader
	MainMenu
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Menu_Install()
{
	ScriptHeader
	Print_Output true "Welcome to $SCRIPT_NAME $SCRIPT_VERSION, a script by JackYaz" "$PASS"
	sleep 1

	Print_Output true "Checking if your router meets the requirements for $SCRIPT_NAME" "$PASS"

	if ! Check_Requirements
	then
		Print_Output true "Requirements for $SCRIPT_NAME not met, please see above for the reason(s)" "$CRIT"
		PressEnter
		Clear_Lock
		rm -f "$SCRIPT_FPATH"
		exit 1
	fi

	Create_Dirs
	Set_Version_Custom_Settings local
	Set_Version_Custom_Settings server "$SCRIPT_VERSION"
	Create_Symlinks

	httpStr="https"
	portStr=":$($NVRAM_Cmd get https_lanport)"

	if [ "$($NVRAM_Cmd get http_enable)" -eq 0 ]
	then
		httpStr="http"
		portStr=""
	fi
	printf "%s will back up DHCP IP address assignments from NVRAM during installation," "$SCRIPT_NAME"
	printf "\nbut first you may wish to take screenshots of the following WebUI page:"
	printf "\n\n${GRNct}%s://%s%s/${LAN_DHCP_SERVER_WEBPAGE}${CLEARct}\n" "$httpStr" "$mainLAN_IPaddr" "$portStr"
	printf "\n${BOLD}If you wish to take screenshots, please do so now before the WebUI page\nis updated by %s${CLEARct}.\n" "$SCRIPT_NAME"
	printf "\n${BOLD}Press the <Enter> key when you are ready to continue...${CLEARct}\n"
	while true
	do
		read -rs key
		case "$key" in
			*) break ;;
		esac
	done

	Update_File shared-jy.tar.gz
	Update_File "$LAN_DHCP_SERVER_WEBPAGE"
	_PromptForMountingModifiedCRU_

	Auto_Startup create 2>/dev/null
	Auto_ServiceEvent create 2>/dev/null
	Shortcut_Script create

	echo "MAC,IP,HOSTNAME,DNS" > "$DHCP_Clients_LIST"
	if ! Export_FW_DHCP_NVRAM_JFFS
	then
		_Check_ActiveGuestNetwork_SubnetInfo_
	fi
	Auto_DNSMASQ create

	if "$webUIupdateOK"
	then
		Print_Output true "$SCRIPT_NAME was installed successfully!" "$PASS"
	else
		Print_Output true "A problem was found when installing $SCRIPT_NAME!" "$ERR"
	fi
	Clear_Lock
}

##----------------------------------------##
## Modified by Martinski W. [2024-Feb-26] ##
##----------------------------------------##
Menu_ProcessDHCPClients()
{
	printf "\nPlease wait...\n"
	if ! Process_DHCP_Clients
	then
		Print_Output true "Restarting dnsmasq for new DHCP settings to take effect." "$WARN"
		service restart_dnsmasq >/dev/null 2>&1
		echo
	fi
	Clear_Lock
}

##-------------------------------------##
## Added by Martinski W. [2025-Sep-05] ##
##-------------------------------------##
NTP_Ready()
{
	local theSleepDelay=15  ntpMaxWaitSecs=600  ntpWaitSecs

	[ "$($NVRAM_Cmd get ntp_ready)" -eq 1 ] && return 0

	Check_Lock
	ntpWaitSecs=0
	Print_Output true "Waiting for NTP to sync..." "$WARN"

	while [ "$($NVRAM_Cmd get ntp_ready)" -eq 0 ] && \
	      [ "$ntpWaitSecs" -lt "$ntpMaxWaitSecs" ]
	do
		sleep "$theSleepDelay"
		ntpWaitSecs="$((ntpWaitSecs + theSleepDelay))"
		if [ "$((ntpWaitSecs % 30))" -eq 0 ]
		then
			Print_Output true "Waiting for NTP to sync [$ntpWaitSecs secs]..." "$WARN"
		fi
	done

	if [ "$($NVRAM_Cmd get ntp_ready)" -eq 1 ]
	then
		Print_Output true "NTP has synced [$ntpWaitSecs secs]. $SCRIPT_NAME will now continue." "$PASS"
	else
		Print_Output true "NTP failed to sync after 10 minutes. $SCRIPT_NAME will continue anyway." "$WARN"
	fi
	Clear_Lock
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Menu_Startup()
{
	Print_Output true "$SCRIPT_NAME $SCRIPT_VERSION starting up" "$PASS"
	NTP_Ready
	Check_Lock

	if [ $# -eq 0 ] || [ "$1" != "force" ]
	then sleep 15
	fi
	inStartupMode=true
	Create_Dirs
	_CheckStuckCmdsConfig_
	Set_Version_Custom_Settings local
	Create_Symlinks 2>/dev/null
	Auto_Startup create 2>/dev/null
	Auto_ServiceEvent create 2>/dev/null
	_Update_GuestNetCheck_Status_ INIT
	_Check_ActiveGuestNetwork_SubnetInfo_
	Auto_DNSMASQ create 2>/dev/null
	Shortcut_Script create
	Mount_WebUI
	Clear_Lock
}

Menu_Update()
{
	Update_Version
	Clear_Lock
}

Menu_ForceUpdate()
{
	Update_Version force
	Clear_Lock
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
_Restore_NVRAM_DHCP_IP_Assignments_()
{
	if ! _CheckForSaved_NVRAM_DHCP_Assignments_3004_ && \
	   ! _CheckForSaved_NVRAM_DHCP_Assignments_3006_
	then return 0
	fi
	local restoredOK=false

	printf "\n${BOLD}Do you want to restore the original NVRAM DHCP assignments from before %s was installed? (y/n):${CLEARct}  " "$SCRIPT_NAME"
	read -r confirm
	case "$confirm" in
		y|Y)
			_Restore_NVRAM_DHCP_Assignments_3004_
			_Restore_NVRAM_DHCP_Assignments_3006_
		;;
	esac

	if "$doCommitNVRAM"
	then nvram commit
	fi
	if "$doCommitNVRAM" && "$restoredOK"
	then Print_Output true "The original NVRAM DHCP assignments were restored." "$PASS"
	else Print_Output true "The original NVRAM DHCP assignments were NOT restored." "$WARN"
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2025-Sep-05] ##
##----------------------------------------##
Menu_Uninstall()
{
	Print_Output true "Removing $SCRIPT_NAME..." "$PASS"
	Auto_Startup delete 2>/dev/null
	Auto_ServiceEvent delete 2>/dev/null
	Auto_DNSMASQ delete
	Shortcut_Script delete
	umount "$ORIGN_LAN_DHCP_SERVER_PAGE" 2>/dev/null
	rm -f "$MOUNT_LAN_DHCP_SERVER_PAGE"
	Unmount_NetworkMap_Label
	rm -f "$guestNetInfoJSfilePath" "$dhcpGuestNetConfigFPath"

	# Maximum LEASE time in secs to store in NVRAM #
	local max7daySecs=604800
	local doCommitNVRAM=false

	if [ "$($NVRAM_Cmd get "$DHCP_LEASE_KEYN")" -gt "$max7daySecs" ]
	then
		nvram set ${DHCP_LEASE_KEYN}="$max7daySecs"
		doCommitNVRAM=true
	fi

	_Restore_NVRAM_DHCP_IP_Assignments_

	printf "\n${BOLD}Do you want to delete %s DHCP clients and NVRAM backup files? (y/n):${CLEARct}  " "$SCRIPT_NAME"
	read -r confirm
	case "$confirm" in
		y|Y)
			rm -rf "$SCRIPT_DIR" 2>/dev/null
		;;
		*)
			:
		;;
	esac

	Set_Version_Custom_Settings delete
	rm -fr "$SCRIPT_WEB_DIR" 2>/dev/null
	rm -f "$SCRIPT_FPATH"
	Clear_Lock
	Print_Output true "Uninstall completed" "$PASS"

	if "$doCommitNVRAM"
	then
		Print_Output true "Restarting dnsmasq to restore DHCP settings." "$PASS"
		service restart_dnsmasq >/dev/null 2>&1
	fi
}

##----------------------------------------##
## Modified by Martinski W. [2026-Jul-24] ##
##----------------------------------------##
Check_Requirements()
{
	local CHECKSFAILED=false

	if [ "$($NVRAM_Cmd get jffs2_scripts)" -ne 1 ]
	then
		nvram set jffs2_scripts=1
		nvram commit
		Print_Output true "Custom JFFS Scripts enabled" "$WARN"
	fi

	if ! Firmware_Version_Check
	then CHECKSFAILED=true
	fi

	if [ "$(FirmwareVersionNum "$fwInstalledBranchVer")" -lt "$(FirmwareVersionNum '3004.386.4')" ]
	then
		CHECKSFAILED=true
		Print_Output true "Unsupported firmware version detected" "$ERR"
		Print_Output true "$SCRIPT_NAME requires Merlin F/W 3004.386.4 version (or later)" "$ERR"
	fi

	if [ ! -s "$ORIGN_LAN_DHCP_SERVER_PAGE" ] || \
	   ! grep -q "$webPageLineTabStr" "$MENU_TREE_JS_FILE"
	then
		CHECKSFAILED=true
		Print_Output true "**ERROR**: WebUI file [$ORIGN_LAN_DHCP_SERVER_PAGE] is NOT found." "$CRIT"
	fi

	if "$CHECKSFAILED"
	then return 1
	else return 0
	fi
}

##-------------------------------------##
## Added by Martinski W. [2025-Jul-20] ##
##-------------------------------------##
Show_Help()
{
	printf "HELP ${MGNTct}${SCRIPT_VERS_INFO}${CLRct}\n"
	cat <<EOF
Available commands:
  $SCRIPT_NAME about            explains functionality
  $SCRIPT_NAME update           checks for updates
  $SCRIPT_NAME forceupdate      updates to latest version (force update)
  $SCRIPT_NAME startup force    runs startup actions such as mount WebUI tab
  $SCRIPT_NAME backupicons      backs up custom user icons from '/jffs/usericon/'
  $SCRIPT_NAME restoreicons     restores custom user icons to '/jffs/usericon/'
  $SCRIPT_NAME install          installs script
  $SCRIPT_NAME uninstall        uninstalls script
  $SCRIPT_NAME develop          switch to development branch version
  $SCRIPT_NAME stable           switch to stable/production branch version

For handling of stuck 'nvram' and 'wl' commands:

  $SCRIPT_NAME wlCmdLibEnable       Enable library script that handles stuck 'wl' commands  
  $SCRIPT_NAME wlCmdLibDisable      Disable library script that handles stuck 'wl' commands
  $SCRIPT_NAME wlCmdLibStatus       Report status of library script that handles stuck 'wl' commands

  $SCRIPT_NAME nvramCmdLibEnable    Enable library script that handles stuck 'nvram' commands 
  $SCRIPT_NAME nvramCmdLibDisable   Disable library script that handles stuck 'nvram' commands
  $SCRIPT_NAME nvramCmdLibStatus    Report status of library script that handles stuck 'nvram' commands

  $SCRIPT_NAME cruCmdMountOn        To mount a modified version of the built-in 'cru' script
  $SCRIPT_NAME cruCmdMountOff       To unmount a modified version of the built-in 'cru' script
  $SCRIPT_NAME cruCmdMountEnable    To enable mounting a modified version of the built-in 'cru' script
  $SCRIPT_NAME cruCmdMountDisable   To disable mounting a modified version of the built-in 'cru' script
  $SCRIPT_NAME cruCmdMountStatus    Reports whether the modified version of the built-in 'cru' script
                               is mounted or unmounted.
EOF
	echo
}

##-------------------------------------##
## Added by Martinski W. [2025-Jul-20] ##
##-------------------------------------##
Show_About()
{
	printf "About ${MGNTct}${SCRIPT_VERS_INFO}${CLRct}\n"
	cat <<EOF
  $SCRIPT_NAME is a feature expansion of the manual DHCP IP assignments on
  AsusWRT-Merlin firmware to read and write DHCP IP address reservations,
  including optional hostname and DNS server, and to increase the limit
  of the maximum number of manually assigned reservations.

License
  $SCRIPT_NAME is free to use under the GNU General Public License
  version 3 (GPL-3.0) https://opensource.org/licenses/GPL-3.0

Help & Support
  https://www.snbforums.com/forums/asuswrt-merlin-addons.60/?prefix_id=31

Source code
  https://github.com/AMTM-OSR/$SCRIPT_NAME
EOF
	printf "\n"
}

##----------------------------------------##
## Modified by Martinski W. [2024-Feb-26] ##
##----------------------------------------##
# Catch unexpected exit to release lock #
trap 'Clear_Lock; exit 10' HUP INT QUIT ABRT TERM

if [ $# -eq 1 ] && [ "$1" = "resetLock" ]
then Clear_Lock ; exit 0
fi

if [ "$SCRIPT_BRANCH" = "master" ]
then SCRIPT_VERS_INFO=""
else SCRIPT_VERS_INFO="[$versionDev_TAG]"
fi

##----------------------------------------##
## Modified by Martinski W. [2026-Feb-18] ##
##----------------------------------------##
if [ $# -eq 0 ] || [ -z "$1" ]
then
	isInteractiveMenuMode=true
	Create_Dirs
	Set_Version_Custom_Settings local
	Create_Symlinks 2>/dev/null
	Auto_Startup create 2>/dev/null
	Auto_ServiceEvent create 2>/dev/null
	_Update_GuestNetCheck_Status_ INIT
	_Check_ActiveGuestNetwork_SubnetInfo_
	Auto_DNSMASQ create
	Shortcut_Script create
	if _CheckFor_WebGUI_Page_
	then
		ScriptHeader
		MainMenu
	else
		printf "${REDct}Exiting...${CLRct}\n\n"
	fi
	exit 0
fi

##----------------------------------------##
## Modified by Martinski W. [2026-Oct-10] ##
##----------------------------------------##
case "$1" in
	install)
		Check_Lock
		Menu_Install
		exit 0
	;;
	uninstall)
		Check_Lock
		Menu_Uninstall
		exit 0
	;;
	startup)
		shift
		Menu_Startup "$@"
		exit 0
	;;
	service_event)
		if [ "$2" = "restart" ] && [ "$3" = "wireless" ]
		then
			NTP_Ready
			sleepSecs=30
			if [ -s "${JFFS_SCRIPTS}/YazFi" ]
			then sleepSecs=60
			elif [ "$fwInstalledBaseVers" -lt 3006 ]
			then sleepSecs=30
			fi
			wifiRestarted=true
			Print_Output true "Wireless was restarted. Check for available Guest Networks in $sleepSecs sec." "$WARN"
			Check_Lock
			sleep "$sleepSecs"
			_Update_GuestNetCheck_Status_ INIT
			_Check_ActiveGuestNetwork_SubnetInfo_
			Process_DHCP_Clients
			Clear_Lock
		elif [ "$2" = "start" ]
		then
			if echo "$3" | grep -qE "^${SCRIPT_NAME}config"
			then
                Conf_FromSettings
				if [ "$3" = "${SCRIPT_NAME}config_restartNet" ]
				then
					sleepSecs=60
					Print_Output true "Network was restarted. Check for IP address reservations in $sleepSecs sec." "$WARN"
					{
						NTP_Ready
						sleep "$sleepSecs"
						exec "$0" processDHCPclients
					} &
				fi
				exit 0
			fi
			case "$3" in
				"${SCRIPT_NAME}backupconfig")
					BackUpConfigSettings
				;;
				"${SCRIPT_NAME}checkupdate")
					Update_Check
				;;
				"${SCRIPT_NAME}doupdate")
					Update_Version force unattended
				;;
				"${SCRIPT_NAME}checkUserIcons")
					CheckUserIconFiles
				;;
				"${SCRIPT_NAME}backupIcons")
					BackUpUserIconFiles
				;;
				"${SCRIPT_NAME}restoreIcons_reqList")
					GetSavedBackupFilesList
				;;
				"${SCRIPT_NAME}restoreIcons_reqNum_"*)
					RestoreUserIconFilesReq "$3"
				;;
				"${SCRIPT_NAME}checkGNetReservations")
					_Update_GuestNetCheck_Status_ INIT
					_Check_ActiveGuestNetwork_SubnetInfo_
					Process_DHCP_Clients
				;;
				"${SCRIPT_NAME}enableGNetReservations")
					_AllowGuestNetwork_IP_Reservations_ enable
				;;
				"${SCRIPT_NAME}disableGNetReservations")
					_AllowGuestNetwork_IP_Reservations_ disable
				;;
			esac
		fi
		exit 0
	;;
	processDHCPclients)
		shift
		_Update_GuestNetCheck_Status_ INIT
		_Check_ActiveGuestNetwork_SubnetInfo_
		Process_DHCP_Clients true
		exit 0
	;;
	backupicons)
		BackUpUserIconFiles
		exit 0
	;;
	restoreicons)
		option="$([ $# -gt 1 ] && [ "$2" = "true" ] && echo "$2" || echo false)"
		RestoreUserIconFiles "$option"
		exit 0
	;;
	update)
		Update_Version unattended
		exit 0
	;;
	forceupdate)
		Update_Version force unattended
		exit 0
	;;
	amtmupdate)
		shift
		ScriptUpdateFromAMTM "$@"
		exit "$?"
	;;
	wlCmdLibEnable)
		_WL_CmdLibHandler_ ENABLE
		exit 0
	;;
	wlCmdLibDisable)
		_WL_CmdLibHandler_ DISABLE
		exit 0
	;;
	wlCmdLibStatus)
		_WL_CmdLibHandler_ STATUS
		exit 0
	;;
	nvramCmdLibEnable)
		_NVRAM_CmdLibHandler_ ENABLE
		exit 0
	;;
	nvramCmdLibDisable)
		_NVRAM_CmdLibHandler_ DISABLE
		exit 0
	;;
	nvramCmdLibStatus)
		_NVRAM_CmdLibHandler_ STATUS
		exit 0
	;;
	cruCmdMountOn)
		_CRU_CmdHandler_ MOUNT
		exit 0
	;;
	cruCmdMountOff)
		_CRU_CmdHandler_ UNMOUNT
		exit 0
	;;
	cruCmdMountEnable)
		_CRU_CmdHandler_ ENABLE
		exit 0
	;;
	cruCmdMountDisable)
		_CRU_CmdHandler_ DISABLE
		exit 0
	;;
	cruCmdMountStatus)
		_CRU_CmdHandler_ STATUS
		exit 0
	;;
	postupdate|setversion)
		Create_Dirs
		Create_Symlinks
		_MoveToSharedLibsDir_
		_CheckStuckCmdsConfig_
		_PromptForMountingModifiedCRU_
		Set_Version_Custom_Settings local
		Set_Version_Custom_Settings server "$SCRIPT_VERSION"
		if [ $# -lt 2 ] || [ -z "$2" ]
		then
			exec "$0"
		fi
		exit 0
	;;
	checkupdate)
		Update_Check
		exit 0
	;;
	develop)
		SCRIPT_BRANCH="develop"
		SCRIPT_REPO="https://raw.githubusercontent.com/AMTM-OSR/$SCRIPT_NAME/$SCRIPT_BRANCH"
		Update_Version force
		exit 0
	;;
	stable)
		SCRIPT_BRANCH="master"
		SCRIPT_REPO="https://raw.githubusercontent.com/AMTM-OSR/$SCRIPT_NAME/$SCRIPT_BRANCH"
		Update_Version force
		exit 0
	;;
	about)
		ScriptHeader
		Show_About
		exit 0
	;;
	help)
		ScriptHeader
		Show_Help
		exit 0
	;;
	*)
		ScriptHeader
		Print_Output false "Parameter [$*] is NOT recognised." "$ERR"
		exit 1
	;;
esac

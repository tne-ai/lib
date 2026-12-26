#!/usr/bin/env bash
##
## Mac OS X specific routines
##

# plist_mark domain
#   Returns 0 if scripts have already configured this domain (sentinel exists)
#   Returns 1 if not yet configured
plist_mark() {
	local domain="${1:?plist_mark: domain required}"
	defaults read "$domain" scriptConfigApplied &>/dev/null
}

# plist_add domain <<-EOF
#     key -type value
#     key -dict k1 v1 k2 v2
# EOF
#   Runs `defaults write domain` for each non-blank, non-comment line
#   from stdin, then writes a sentinel key. Caller should guard with
#   plist_mark if idempotency is needed.
#   Lines are word-split, so values must not contain spaces.
plist_add() {
	local domain="${1:?plist_add: domain required}"

	log_verbose "configuring plist $domain"
	while IFS= read -r line; do
		# trim leading whitespace
		line="${line#"${line%%[![:space:]]*}"}"
		# skip blank lines and comments
		[[ -z $line || $line == \#* ]] && continue
		# word-split is intentional — each line is defaults write args
		# shellcheck disable=SC2086
		defaults write "$domain" $line
	done

	# write sentinel so plist_mark returns true on next check
	defaults write "$domain" scriptConfigApplied -bool true
	log_verbose "plist $domain configured"
}

# https://stackoverflow.com/questions/9483959/osx-10-8-loginitems
# https://apple.stackexchange.com/questions/310495/can-login-items-be-added-via-the-command-line-in-high-sierra
## usage: mac_login_item [items...]
mac_login_item_add() {
	for item in "$@"; do
		# this worked for Mac OS 10.8 but not Monterey
		#defaults write "$HOME/Library/Preferences/loginwindow" \
		#    AutoLaunchedApplicationDictionary -array-add \
		#    -array-add "{ \"Path\" = \"$item\"; \"Hide\" = \"0\"; }"
		osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"$item\", hidden:false }"
	done
}

# If this is full xcode make sure to accept the license
xcode_license_accept() {
	# https://apple.stackexchange.com/questions/175069/how-to-accept-xcode-license:w
	# command line tools do not have xcodebuild and do not need a license
	# note we cannot use bash 4.x constructs as this might be called with vanilla MacOS
	if ! xcode-select -p | grep -q CommandLineTools; then
		sudo xcodebuild -license accept
	fi
}

# xcode_cli_install: check for the tools and install them
xcode_cli_install() {
	if ! xcode-select -p >/dev/null && ! pkgutil --pkg-info=com.apple.pkg.CLTools_Executables >/dev/null; then
		xcode-select --install
	fi
}

# returns the mac release
mac_version() {
	sw_vers -productVersion
}

# return the Mac architecture arm64 or i386
mac_arch() {
	uname -m
}

mac_is_arm() {
	[[ $OSTYPE =~ darwin ]] && mac_arch | grep -q arm64
}

#  converst version to the code name used for things like install-macports.sh which needs names
# https://en.wikipedia.org/wiki/MacOS
mac_codename() {
	case $(mac_version) in
	13.*)
		echo Ventura
		;;
	12.*)
		echo Monterey
		;;
	11.*)
		echo Big Sur
		;;
	10.15*)
		echo Catalina
		;;
	10.14*)
		echo Mojave
		;;
	10.13*)
		echo High Sierra
		;;
	10.12*)
		echo Sierra
		;;
	10.11*)
		echo El Capitan
		;;
	10.10*)
		echo Yosemite
		;;
	10.9*)
		echo Mavericks
		;;
	10.8*)
		echo Mountain Lion
		;;
	10.7*)
		echo Lion
		;;
	10.6*)
		echo Snow Leopard
		;;
	10.5*)
		echo Leopard
		;;
	10.4*)
		echo Tiger
		;;
	10.3*)
		echo Panther
		;;
	10.2*)
		echo Jaguar
		;;
	10.1*)
		echo Puma
		;;
	10.0*)
		echo Cheetah
		;;
	*)
		return 1
		;;
	esac
}

# mac_dmg_attach dmg mountpoint
#   Mount read-only and hidden from Finder. Uses `diskutil image` (hdiutil is
#   deprecated) and falls back to hdiutil on macOS releases that lack it.
mac_dmg_attach() {
	local dmg="${1:?mac_dmg_attach: dmg required}" mnt="${2:?mac_dmg_attach: mountpoint required}"
	if diskutil image attach --help &>/dev/null; then
		diskutil image attach --mountOptions nobrowse --readOnly --mountPoint "$mnt" "$dmg" >/dev/null
	else
		hdiutil attach -nobrowse -readonly -mountpoint "$mnt" "$dmg" >/dev/null
	fi
}

# mac_dmg_detach mountpoint
mac_dmg_detach() {
	local mnt="${1:?mac_dmg_detach: mountpoint required}"
	if diskutil image attach --help &>/dev/null; then
		diskutil eject "$mnt" >/dev/null
	else
		hdiutil detach "$mnt" >/dev/null
	fi
}

# find a file in the /Volumes and you can use the wild card at the end
# usage: find_in_volume filename [volume with wild carding]
find_in_volume() {
	if [[ ! $OSTYPE =~ darwin ]]; then return 0; fi
	if (($# < 1)); then return 1; fi
	local path="/Volumes"
	if (($# > 1)); then local path="$path/$2"; fi
	# Find the first volume that has the app
	# Note that we use $path so there are can be multiple directories here
	# http://askubuntu.com/questions/444551/get-absolute-path-of-files-using-find-command
	# but readlink -f not availabe on Mac OS, so use feeding find an absolute path
	# returns an absolute path trick
	find "$path"* -name "$1" -print -quit 2>/dev/null
}

# Looks in /Volumes for the app, runs the command and then detaches
# find_in_volume_open_then_detach name_of_app [volume]
find_in_volume_open_then_detach() {
	if [[ ! $OSTYPE =~ darwin ]]; then return 0; fi
	if (($# < 1)); then return 1; fi

	# Find the first volume that hass the app
	# http://stackoverflow.com/questions/5720194/bash-argument-passing-to-child-or
	# uses special behaviou or $@ in double quotes to keep arguments wrapped
	local app
	app=$(find_in_volume "$@")
	if [[ -z $app ]]; then return 1; fi

	open "$app"
	read -r -p "Press any key when you are done installing $app "
	mac_dmg_detach "$(dirname "$app")"
}

# Looks in /Volumes and then moves the app it finds
# usage find_in_volume_copy_then_detach app [volumes]
find_in_volume_copy_then_detach() {
	if [[ ! $OSTYPE =~ darwin ]]; then return 0; fi
	if (($# < 1)); then return 1; fi
	local app
	app=$(find_in_volume "$@")
	if [[ -z $app ]]; then return 1; fi

	if [[ ! -e /Applications/$(basename "$app") ]]; then
		cp -R "$app" /Applications
	fi
	mac_dmg_detach "$(dirname "$app")"
}

# mac_gatekeeper_allow app_path...
#   Make Gatekeeper accept unnotarized apps: clear the quarantine flag and
#   ad-hoc sign if the signature does not verify.
mac_gatekeeper_allow() {
	local app
	for app in "$@"; do
		xattr -dr com.apple.quarantine "$app" 2>/dev/null || true
		codesign --verify "$app" 2>/dev/null || codesign --force --deep --sign - "$app" 2>/dev/null || true
	done
}

# mac_dmg_install [-g] name url
#   Last resort for apps with no Homebrew cask (r-cio99): download a .dmg and
#   copy its .app to /Applications. The download is cached via download_url
#   (lib-install.sh, must be sourced) in DOWNLOAD_DIR (default $WS_DIR/cache).
#   -g also runs mac_gatekeeper_allow (clear quarantine, ad-hoc sign). It is
#   never implied: only pass it for apps Homebrew disabled for failing Gatekeeper.
#   MAC_APPS_DIR overrides /Applications (for tests).
#   Idempotent: skips if the app exists unless FORCE=true.
mac_dmg_install() {
	local gatekeeper=false opt OPTIND=1
	while getopts g opt; do
		case $opt in
		g) gatekeeper=true ;;
		*) return 1 ;;
		esac
	done
	shift $((OPTIND - 1))
	local name="${1:?mac_dmg_install: app name required}"
	local url="${2:?mac_dmg_install: url required}"
	local app="${MAC_APPS_DIR:-/Applications}/$name.app"
	if [[ -e $app ]] && ! ${FORCE:-false}; then
		log_verbose "$app already installed"
		return 0
	fi
	if ! declare -F download_url >/dev/null; then
		log_error "mac_dmg_install needs lib-install.sh for download_url"
		return 1
	fi
	local dir="${DOWNLOAD_DIR:-${WS_DIR:?mac_dmg_install: WS_DIR or DOWNLOAD_DIR required}/cache}"
	local file="${url##*/}"
	file="${file%%\?*}"
	[[ $file == *.dmg ]] || file="$name.dmg"
	local dmg="$dir/$file"
	download_url "$url" "$dmg" "$dir" || {
		log_error "download failed: $url"
		return 1
	}
	local tmp mnt src
	tmp="$(mktemp -d)"
	mnt="$tmp/mnt"
	mkdir -p "$mnt"
	if ! mac_dmg_attach "$dmg" "$mnt"; then
		log_error "$dmg is not a mountable dmg (bad download?), removing it from the cache"
		rm -rf "$dmg" "$tmp"
		return 1
	fi
	src="$(find "$mnt" -maxdepth 2 -name '*.app' -print -quit)"
	if [[ -z $src ]]; then
		log_error "no .app found in $url"
		mac_dmg_detach "$mnt"
		rm -rf "$tmp"
		return 1
	fi
	mkdir -p "$(dirname "$app")"
	rm -rf "$app"
	ditto "$src" "$app"
	mac_dmg_detach "$mnt"
	rm -rf "$tmp"
	if $gatekeeper; then mac_gatekeeper_allow "$app"; fi
	log_verbose "installed $app"
}

# mac_jxa script.js [args...]
#   Runs a JavaScript for Automation (JXA) file with osascript. The args reach
#   the script's run(argv). Returns 1 if the file or osascript is missing.
mac_jxa() {
	local script="${1:?mac_jxa: script file required}"
	shift
	if [[ ! -r $script ]]; then
		log_warning "mac_jxa: cannot read $script"
		return 1
	fi
	if ! command -v osascript >/dev/null; then
		log_warning "mac_jxa: osascript not found (macOS only)"
		return 1
	fi
	osascript -l JavaScript "$script" "$@"
}

# mac_music_backup [dest_dir]
#   Copies the Apple Music library bundle to dest_dir (default ~/Music/backups)
#   as "Music Library-YYYYmmdd-HHMMSS.musiclibrary" and prints the path.
#   MUSIC_LIBRARY overrides the source (for tests). Returns 1 if it is missing.
mac_music_backup() {
	local dest="${1:-$HOME/Music/backups}"
	local src="${MUSIC_LIBRARY:-$HOME/Music/Music/Music Library.musiclibrary}"
	if [[ ! -e $src ]]; then
		log_warning "mac_music_backup: no library at $src"
		return 1
	fi
	mkdir -p "$dest"
	local out
	out="$dest/Music Library-$(date +%Y%m%d-%H%M%S).musiclibrary"
	cp -R "$src" "$out"
	log_verbose "backed up $src to $out"
	echo "$out"
}

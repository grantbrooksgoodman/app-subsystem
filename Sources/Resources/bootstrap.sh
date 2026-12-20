#!/bin/bash
#
#  bootstrap.sh
#
#  Configures an Xcode project for use with AppSubsystem.
#
#  This script scaffolds the source files, build settings, build
#  phases, package dependencies, and scheme environment variables
#  required to adopt AppSubsystem in an existing Xcode project. The
#  project must use the Xcode 27 project format (project.xcproj).
#
#  Usage:
#
#      bootstrap.sh [--target <path>]
#
#  Options:
#
#      --target <path>     Path to the .xcodeproj bundle. When omitted,
#                          the script searches the current working
#                          directory for a .xcodeproj and infers the
#                          target name from its filename.
#
#      --help, -h          Prints usage information and exits.
#
#  Created files:
#
#      <target>/AppDelegate.swift
#      <target>/ContentView.swift
#      <target>/SceneDelegate.swift
#      <target>/Info.plist
#      <target>/LocalizedStrings.plist
#      <target>.xcodeproj/xcshareddata/xcschemes/<target>.xcscheme
#          (only when no scheme for the target exists on disk)
#
#  Copyright (c) NEOTechnica Corporation. All rights reserved.
#

set -euo pipefail


# ===================================================================
# MARK: - Terminal Formatting
# ===================================================================

SUPPORTS_COLOR=false
if [[ -t 1 ]] && [[ "$(tput colors 2>/dev/null)" -ge 8 ]]; then
    SUPPORTS_COLOR=true
fi

format_bold=""
format_dim=""
format_reset=""
format_green=""
format_yellow=""
format_red=""
format_cyan=""

if [[ "$SUPPORTS_COLOR" == true ]]; then
    format_bold=$(tput bold)
    format_dim=$(tput dim)
    format_reset=$(tput sgr0)
    format_green=$(tput setaf 2)
    format_yellow=$(tput setaf 3)
    format_red=$(tput setaf 1)
    format_cyan=$(tput setaf 6)
fi


# ===================================================================
# MARK: - Logging
# ===================================================================

log_created() {
    local description="$1"
    printf "  ${format_green}✓${format_reset}  Created   %s\n" "$description"
}

log_updated() {
    local description="$1"
    printf "  ${format_green}✓${format_reset}  Updated   %s\n" "$description"
}

log_skipped() {
    local description="$1"
    printf "  ${format_dim}–  Skipped   %s${format_reset}\n" "$description"
}

log_removed() {
    local description="$1"
    printf "  ${format_cyan}✓${format_reset}  Removed   %s\n" "$description"
}

log_warning() {
    local description="$1"
    printf "  ${format_yellow}!${format_reset}  Warning   %s\n" "$description"
}

log_error() {
    local description="$1"
    printf "  ${format_red}✗${format_reset}  Error     %s\n" "$description" >&2
}

log_detail() {
    local description="$1"
    printf "              %s\n" "$description"
}


# ===================================================================
# MARK: - Parse Arguments
# ===================================================================

target_path=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --target)
            target_path="$2"
            shift 2
            ;;
        --help|-h)
            echo "Usage: bootstrap.sh [--target <path>]"
            echo ""
            echo "Options:"
            echo "  --target <path>   Path to the .xcodeproj bundle."
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            echo "  Run with --help for usage information."
            exit 1
            ;;
    esac
done


# ===================================================================
# MARK: - Resolve Target
# ===================================================================

if [[ -n "$target_path" ]]; then
    if [[ "$target_path" != *.xcodeproj ]]; then
        log_error "Expected a path ending in .xcodeproj: $target_path"
        exit 1
    fi

    if [[ ! -d "$target_path" ]]; then
        log_error "Xcode project does not exist: $target_path"
        exit 1
    fi

    target_name=$(basename "$target_path" .xcodeproj)
    cd "$(dirname "$target_path")"
else
    xcode_project_bundle=$(find . -maxdepth 1 -name "*.xcodeproj" -print -quit)

    if [[ -z "$xcode_project_bundle" ]]; then
        log_error "No .xcodeproj found in $(pwd)."
        echo "  Pass --target <path> or run this script from the project root."
        exit 1
    fi

    target_name=$(basename "$xcode_project_bundle" .xcodeproj)
fi

target_source_directory="$target_name"

if [[ ! -d "$target_source_directory" ]]; then
    mkdir -p "$target_source_directory"
fi


# ===================================================================
# MARK: - Banner
# ===================================================================

echo ""
echo "${format_bold}  AppSubsystem Bootstrap${format_reset}"
echo "${format_dim}  Configuring ${target_name}...${format_reset}"
echo ""


# ===================================================================
# MARK: - Remove Existing @main Entry Point
# ===================================================================
#
# Xcode's default SwiftUI template generates a file annotated with
# @main. Because AppSubsystem uses a UIKit-based AppDelegate as the
# application entry point, the template's @main struct must be removed
# to avoid a duplicate entry point error at compile time.

existing_main_file=$(grep -rlm 1 '@main' "$target_source_directory"/*.swift 2>/dev/null || true)

if [[ -n "$existing_main_file" ]]; then
    rm "$existing_main_file"
    log_removed "$existing_main_file (conflicting @main entry point)"
fi


# ===================================================================
# MARK: - Scaffold Source Files
# ===================================================================

# -- AppDelegate.swift ----------------------------------------------

app_delegate_path="$target_source_directory/AppDelegate.swift"

if [[ -f "$app_delegate_path" ]]; then
    log_skipped "$app_delegate_path (already exists)"
else
    cat > "$app_delegate_path" << 'SWIFT'
//
//  AppDelegate.swift
//

import AppSubsystem
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        AppSubsystem.initialize(
            appStoreBuildNumber: 0,
            buildMilestone: .preAlpha,
            codeName: "Alpine",
            finalName: "My App",
            languageCode: Locale.systemLanguageCode,
            loggingEnabled: true
        )

        return true
    }
}
SWIFT
    log_created "$app_delegate_path"
fi

# -- SceneDelegate.swift --------------------------------------------

scene_delegate_path="$target_source_directory/SceneDelegate.swift"

if [[ -f "$scene_delegate_path" ]]; then
    log_skipped "$scene_delegate_path (already exists)"
else
    cat > "$scene_delegate_path" << 'SWIFT'
//
//  SceneDelegate.swift
//

import AppSubsystem
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    // MARK: - Properties

    var window: UIWindow?

    // MARK: - UIScene

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        window = RootWindowScene.instantiate(
            scene,
            rootView: ContentView() // Replace with your root view.
        )
    }

    // MARK: - UIWindowScene

    func windowScene(
        _ windowScene: UIWindowScene,
        didUpdate previousCoordinateSpace: UICoordinateSpace,
        interfaceOrientation previousInterfaceOrientation:
        UIInterfaceOrientation,
        traitCollection previousTraitCollection: UITraitCollection
    ) {
        RootWindowScene.traitCollectionChanged()
    }
}
SWIFT
    log_created "$scene_delegate_path"
fi

# -- Info.plist -----------------------------------------------------

info_plist_path="$target_source_directory/Info.plist"

if [[ -f "$info_plist_path" ]]; then
    log_skipped "$info_plist_path (already exists)"
else
    cat > "$info_plist_path" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBuildDate</key>
    <string>1183100400</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleName</key>
    <string>$(PRODUCT_NAME)</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.0.0</string>
    <key>CFBundleVersion</key>
    <string>0</string>
    <key>CFFirstCompileDate</key>
    <string>1183100400</string>
    <key>CFTargetName</key>
    <string>$(TARGET_NAME)</string>
    <key>LSRequiresIPhoneOS</key>
    <true/>
    <key>NSPhotoLibraryAddUsageDescription</key>
    <string>Photo library access is requested to save images for Breadcrumbs capture.</string>
    <key>UIApplicationSceneManifest</key>
    <dict>
        <key>UIApplicationSupportsMultipleScenes</key>
        <false/>
        <key>UISceneConfigurations</key>
        <dict>
            <key>UIWindowSceneSessionRoleApplication</key>
            <array>
                <dict>
                    <key>UISceneConfigurationName</key>
                    <string>Default Configuration</string>
                    <key>UISceneDelegateClassName</key>
                    <string>$(PRODUCT_MODULE_NAME).SceneDelegate</string>
                </dict>
            </array>
        </dict>
    </dict>
    <key>UILaunchScreen</key>
    <dict/>
    <key>UISupportedInterfaceOrientations</key>
    <array>
        <string>UIInterfaceOrientationLandscapeLeft</string>
        <string>UIInterfaceOrientationLandscapeRight</string>
        <string>UIInterfaceOrientationPortrait</string>
        <string>UIInterfaceOrientationPortraitUpsideDown</string>
    </array>
</dict>
</plist>
PLIST
    log_created "$info_plist_path"
fi

# -- ContentView.swift ----------------------------------------------

content_view_path="$target_source_directory/ContentView.swift"

if [[ -f "$content_view_path" ]]; then
    log_skipped "$content_view_path (already exists)"
else
    cat > "$content_view_path" << 'SWIFT'
//
//  ContentView.swift
//

import AppSubsystem
import ComponentKit
import SwiftUI

struct ContentView: View {
    var body: some View {
        Components.text("Hello, world!")
    }
}
SWIFT
    log_created "$content_view_path"
fi

# -- LocalizedStrings.plist -----------------------------------------
#
# The app's localized strings property list is separate from the
# framework's own. Generate a starter file with a single key so
# that adopting apps have a working example out of the box.

localized_strings_path="$target_source_directory/LocalizedStrings.plist"

if [[ -f "$localized_strings_path" ]]; then
    log_skipped "$localized_strings_path (already exists)"
else
    cat > "$localized_strings_path" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>hello_world</key>
    <dict>
        <key>af</key>
        <string>Hallo, wêreld!</string>
        <key>ar</key>
        <string>مرحبا بالعالم!</string>
        <key>az</key>
        <string>Salam, dünya!</string>
        <key>be</key>
        <string>Прывітанне, свет!</string>
        <key>bg</key>
        <string>Здравей, свят!</string>
        <key>bn</key>
        <string>হ্যালো, বিশ্ব!</string>
        <key>bs</key>
        <string>Zdravo, svijete!</string>
        <key>ca</key>
        <string>Hola, món!</string>
        <key>cs</key>
        <string>Ahoj, světe!</string>
        <key>cy</key>
        <string>Helô, byd!</string>
        <key>da</key>
        <string>Hej, verden!</string>
        <key>de</key>
        <string>Hallo, Welt!</string>
        <key>el</key>
        <string>Γεια σου, κόσμε!</string>
        <key>en</key>
        <string>Hello, world!</string>
        <key>eo</key>
        <string>Saluton, mondo!</string>
        <key>es</key>
        <string>¡Hola, mundo!</string>
        <key>et</key>
        <string>Tere, maailm!</string>
        <key>eu</key>
        <string>Kaixo, mundua!</string>
        <key>fa</key>
        <string>سلام، دنیا!</string>
        <key>fi</key>
        <string>Hei, maailma!</string>
        <key>fr</key>
        <string>Bonjour le monde!</string>
        <key>ga</key>
        <string>Dia duit, domhan!</string>
        <key>gd</key>
        <string>Halò, a shaoghail!</string>
        <key>gl</key>
        <string>Ola, mundo!</string>
        <key>gu</key>
        <string>હેલો દુનિયા!</string>
        <key>he</key>
        <string>שלום, עולם!</string>
        <key>hi</key>
        <string>हैलो वर्ल्ड!</string>
        <key>hr</key>
        <string>Pozdrav, svijete!</string>
        <key>ht</key>
        <string>Bonjou, lemonn!</string>
        <key>hu</key>
        <string>Helló, világ!</string>
        <key>hy</key>
        <string>Բարև, աշխարհ։</string>
        <key>id</key>
        <string>Halo, dunia!</string>
        <key>is</key>
        <string>Halló, heimur!</string>
        <key>it</key>
        <string>Ciao, mondo!</string>
        <key>ja</key>
        <string>こんにちは世界！</string>
        <key>ka</key>
        <string>Გამარჯობა, სამყარო!</string>
        <key>kk</key>
        <string>Сәлем, әлем!</string>
        <key>kn</key>
        <string>ನಮಸ್ಕಾರ ಜಗತ್ತೇ!</string>
        <key>ko</key>
        <string>안녕하세요, 세상아!</string>
        <key>ky</key>
        <string>Салам дүйнө!</string>
        <key>lt</key>
        <string>Sveikas, pasauli!</string>
        <key>mg</key>
        <string>Salama, tontolo!</string>
        <key>mi</key>
        <string>Kia ora, te ao!</string>
        <key>mk</key>
        <string>Здраво, свету!</string>
        <key>ml</key>
        <string>ഹലോ വേൾഡ്!</string>
        <key>mn</key>
        <string>Сайн уу, дэлхий!</string>
        <key>mt</key>
        <string>Bongu, dinja!</string>
        <key>ne</key>
        <string>नमस्ते, संसार!</string>
        <key>nl</key>
        <string>Hallo, wereld!</string>
        <key>no</key>
        <string>Hei, verden!</string>
        <key>pa</key>
        <string>ਸਤਿ ਸ੍ਰੀ ਅਕਾਲ ਦੁਨਿਆ!</string>
        <key>pl</key>
        <string>Witaj, świecie!</string>
        <key>pt</key>
        <string>Olá, mundo!</string>
        <key>ro</key>
        <string>Salut, lume!</string>
        <key>ru</key>
        <string>Привет, мир!</string>
        <key>si</key>
        <string>හෙලෝ වර්ල්ඩ්!</string>
        <key>sk</key>
        <string>Ahoj, svet!</string>
        <key>sl</key>
        <string>Pozdravljen, svet!</string>
        <key>sq</key>
        <string>Përshëndetje, botë!</string>
        <key>sr</key>
        <string>Здраво, свете!</string>
        <key>su</key>
        <string>Halo, dunya!</string>
        <key>sv</key>
        <string>Hej världen!</string>
        <key>sw</key>
        <string>Habari, dunia!</string>
        <key>ta</key>
        <string>வணக்கம், உலகம்!</string>
        <key>te</key>
        <string>నమస్కారం, ప్రపంచమా!</string>
        <key>tg</key>
        <string>Салом Ҷаҳон!</string>
        <key>th</key>
        <string>สวัสดีชาวโลก!</string>
        <key>tl</key>
        <string>Kumusta, mundo!</string>
        <key>tr</key>
        <string>Selam, dünya!</string>
        <key>tt</key>
        <string>Сәлам, дөнья!</string>
        <key>uk</key>
        <string>Привіт, світе!</string>
        <key>ur</key>
        <string>ہیلو، دنیا!</string>
        <key>uz</key>
        <string>Salom, dunyo!</string>
        <key>vi</key>
        <string>Xin chào thế giới!</string>
        <key>yi</key>
        <string>העלא, וועלט!</string>
        <key>zh</key>
        <string>你好世界！</string>
    </dict>
</dict>
</plist>
PLIST
    log_created "$localized_strings_path"
fi

echo ""


# ===================================================================
# MARK: - Configure project.xcproj
# ===================================================================
#
# All project file modifications are handled by a single inline
# Python script so the file is read and written atomically. Python 3
# ships with Xcode Command Line Tools on macOS.
#
# The script performs five operations:
#
#   1. Adjust build settings (sandboxing, plist generation, plist path,
#      supported platforms).
#   2. Add the "Stamp Build Date" run-script build phase.
#   3. Add the "Embed Package Versions" run-script build phase.
#   4. Exclude Info.plist from the target's synchronized folder.
#   5. Add the AppSubsystem Swift Package dependency.
#
# The project file is edited as a JSON document and then handed to
# xcodebuild, which rewrites it in Xcode's canonical layout.

xcode_project_bundle=$(find . -maxdepth 1 -name "*.xcodeproj" -print -quit)
project_file_path=""

if [[ -z "$xcode_project_bundle" ]]; then
    log_warning "No .xcodeproj found – configure project settings manually (see README)."
elif ! command -v python3 &>/dev/null; then
    log_warning "python3 not found – configure project settings manually (see README)."
else
    project_file_path="$xcode_project_bundle/project.xcproj"

    if [[ -f "$project_file_path" ]]; then
        python3 - "$project_file_path" "$target_name" "$xcode_project_bundle" << 'PYTHON_SCRIPT'
import copy
import json
import subprocess
import sys


# ===================================================================
# Read project file
# ===================================================================

project_file_path = sys.argv[1]
target_name = sys.argv[2]
xcode_project_bundle = sys.argv[3]

with open(project_file_path, "r") as file_handle:
    original_content = file_handle.read()

status_messages = []

# Terminal formatting (ANSI codes, safe for any terminal).
DIM = "\033[2m"
RESET = "\033[0m"
GREEN = "\033[32m"
YELLOW = "\033[33m"

def log_created(description):
    status_messages.append(f"  {GREEN}✓{RESET}  Created   {description}")

def log_updated(description):
    status_messages.append(f"  {GREEN}✓{RESET}  Updated   {description}")

def log_skipped(description):
    status_messages.append(f"  {DIM}–  Skipped   {description}{RESET}")

def log_warning(description):
    status_messages.append(f"  {YELLOW}!{RESET}  Warning   {description}")

def log_detail(description):
    status_messages.append(f"              {description}")

def print_status_messages():
    for message in status_messages:
        print(message)

def strip_trailing_commas(text):
    """Remove the trailing commas Xcode writes, which JSON forbids."""
    characters = []
    index = 0
    is_inside_string = False

    while index < len(text):
        character = text[index]

        if is_inside_string:
            characters.append(character)
            if character == "\\":
                characters.append(text[index + 1])
                index += 1
            elif character == '"':
                is_inside_string = False
        elif character == '"':
            is_inside_string = True
            characters.append(character)
        elif character == "," and text[index + 1:].lstrip()[:1] in ("]", "}"):
            pass
        else:
            characters.append(character)

        index += 1

    return "".join(characters)

try:
    project = json.loads(strip_trailing_commas(original_content))
except ValueError:
    log_warning(f"Could not parse {project_file_path} – configure project settings manually.")
    print_status_messages()
    sys.exit(0)

original_project = copy.deepcopy(project)

target = next(
    (
        candidate for candidate in project.get("targets", [])
        if candidate.get("name") == target_name
    ),
    None,
)

if target is None:
    log_warning(f'Could not find target "{target_name}" – configure project settings manually.')
    print_status_messages()
    sys.exit(0)

project_build_settings = project.setdefault("build-settings", {})
target_build_settings = target.setdefault("build-settings", {})
build_phases = target.setdefault("build-phases", [])


# ===================================================================
# 1. Build Settings
# ===================================================================
#
# Five settings must be configured:
#
#   ENABLE_USER_SCRIPT_SANDBOXING = NO
#       Allows the run-script build phases to write to the Info.plist
#       and to read the project's Package.resolved file.
#
#   GENERATE_INFOPLIST_FILE = NO
#       Tells Xcode to use the hand-authored Info.plist rather than
#       generating one automatically.
#
#   INFOPLIST_FILE = "<target>/Info.plist"
#       Points the build system to the correct plist path.
#
#   SUPPORTED_PLATFORMS = "iphoneos iphonesimulator"
#   TARGETED_DEVICE_FAMILY = "1,2"
#       Restrict the target to iOS. Xcode's default app template also
#       targets macOS and visionOS, which AppSubsystem does not support.

def disable_build_setting(build_settings, setting_name):
    """Set the setting, and any conditional variant of it, to NO."""
    did_change = False

    for key, value in build_settings.items():
        if key.split("[")[0] == setting_name and value == "YES":
            build_settings[key] = "NO"
            did_change = True

    return did_change

changed_build_settings = []

for setting_name in ("ENABLE_USER_SCRIPT_SANDBOXING", "GENERATE_INFOPLIST_FILE"):
    did_disable = [
        disable_build_setting(build_settings, setting_name)
        for build_settings in (project_build_settings, target_build_settings)
    ]

    if any(did_disable):
        changed_build_settings.append(f"{setting_name} = NO")

info_plist_build_setting_value = f"{target_name}/Info.plist"

if target_build_settings.get("INFOPLIST_FILE") != info_plist_build_setting_value:
    target_build_settings["INFOPLIST_FILE"] = info_plist_build_setting_value
    changed_build_settings.append(f'INFOPLIST_FILE = "{info_plist_build_setting_value}"')

ios_platforms = "iphoneos iphonesimulator"
supported_platforms = target_build_settings.get("SUPPORTED_PLATFORMS")

if (
    supported_platforms is not None
    and not set(supported_platforms.split()) <= set(ios_platforms.split())
):
    target_build_settings["SUPPORTED_PLATFORMS"] = ios_platforms
    changed_build_settings.append(f'SUPPORTED_PLATFORMS = "{ios_platforms}"')

# Device families 1 and 2 are iPhone and iPad.
targeted_device_family = target_build_settings.get("TARGETED_DEVICE_FAMILY")

if targeted_device_family is not None:
    ios_device_family = ",".join(
        family for family in targeted_device_family.split(",")
        if family.strip() in ("1", "2")
    ) or "1,2"

    if ios_device_family != targeted_device_family:
        target_build_settings["TARGETED_DEVICE_FAMILY"] = ios_device_family
        changed_build_settings.append(f'TARGETED_DEVICE_FAMILY = "{ios_device_family}"')

if changed_build_settings:
    log_updated("Build settings")
    for changed_build_setting in changed_build_settings:
        log_detail(changed_build_setting)
else:
    log_skipped("Build settings (already configured)")


# ===================================================================
# 2. Run Script Build Phase ("Stamp Build Date")
# ===================================================================
#
# This build phase increments the build number and stamps the current
# date into the Info.plist on every compile. On the very first build
# it also records the initial compile date.
#
# The script rewrites the Info.plist in place, so the phase declares
# the file as an output. The build system then runs the script before
# it processes the property list, and each build embeds the values
# that the script stamps.

build_phase_name = "Stamp Build Date"
build_phase_output_path = "$(SRCROOT)/$(INFOPLIST_FILE)"

existing_build_phase = next(
    (
        build_phase for build_phase in build_phases
        if isinstance(build_phase, dict) and build_phase.get("name") == build_phase_name
    ),
    None,
)

if existing_build_phase is not None:
    output_paths = existing_build_phase.setdefault("output-paths", [])

    if build_phase_output_path in output_paths:
        log_skipped(f"Run Script build phase ({build_phase_name} already exists)")
    else:
        output_paths.append(build_phase_output_path)
        log_updated("Run Script build phase (declared Info.plist as an output)")
else:
    shell_script_source = (
        "#!/bin/bash\n"
        "\n"
        "set -e\n"
        'PLIST="$INFOPLIST_FILE"\n'
        "\n"
        "# Increment build number\n"
        'BUILD_NUMBER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")\n'
        "BUILD_NUMBER=$((BUILD_NUMBER + 1))\n"
        "\n"
        "# Current build timestamp\n"
        "BUILD_DATE=$(date +%s)\n"
        "\n"
        "# Update CFBuildDate and CFBundleVersion\n"
        '/usr/libexec/PlistBuddy -c "Set :CFBuildDate $BUILD_DATE" "$PLIST"\n'
        '/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$PLIST"\n'
        "\n"
        "# Conditionally set CFFirstCompileDate\n"
        'PLACEHOLDER_FIRST_COMPILE_DATE="1183100400"\n'
        "CURRENT_FIRST_COMPILE_DATE=$("
        '/usr/libexec/PlistBuddy -c "Print :CFFirstCompileDate" "$PLIST"'
        ' 2>/dev/null || echo "")\n'
        "\n"
        'if [[ "$CURRENT_FIRST_COMPILE_DATE" == "$PLACEHOLDER_FIRST_COMPILE_DATE" ]]; then\n'
        '  /usr/libexec/PlistBuddy -c "Set :CFFirstCompileDate $BUILD_DATE" "$PLIST"\n'
        "fi\n"
    )

    # The project file stores a script as an array of its lines.
    build_phases.append({
        "kind": "script",
        "name": build_phase_name,
        "output-paths": [build_phase_output_path],
        "run-on-every-build": True,
        "shell": "/bin/bash",
        "script": shell_script_source.split("\n"),
    })

    log_created(f"Run Script build phase ({build_phase_name})")


# ===================================================================
# 3. Run Script Build Phase ("Embed Package Versions")
# ===================================================================
#
# This build phase copies the project's Package.resolved file into the
# app bundle on every compile. AppSubsystem reads the embedded file at
# runtime to report the version, or the commit, that each of the
# project's package dependencies resolves to.
#
# Xcode writes Package.resolved inside the project bundle when it
# resolves the project's package dependencies. If the file is absent,
# the script removes any copy that a previous build embedded.

package_versions_build_phase_name = "Embed Package Versions"

has_package_versions_build_phase = any(
    isinstance(build_phase, dict)
    and build_phase.get("name") == package_versions_build_phase_name
    for build_phase in build_phases
)

if has_package_versions_build_phase:
    log_skipped(
        f"Run Script build phase ({package_versions_build_phase_name} already exists)"
    )
else:
    package_versions_shell_script_source = (
        "#!/bin/bash\n"
        "\n"
        "set -e\n"
        'RESOLVED="$PROJECT_FILE_PATH/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"\n'
        'RESOURCES="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"\n'
        "\n"
        "# Embed resolved package versions\n"
        'if [[ -f "$RESOLVED" ]]; then\n'
        '  mkdir -p "$RESOURCES"\n'
        '  cp -f "$RESOLVED" "$RESOURCES/Package.resolved"\n'
        "else\n"
        '  rm -f "$RESOURCES/Package.resolved"\n'
        "fi\n"
    )

    build_phases.append({
        "kind": "script",
        "name": package_versions_build_phase_name,
        "output-paths": [
            "$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/Package.resolved",
        ],
        "run-on-every-build": True,
        "shell": "/bin/bash",
        "script": package_versions_shell_script_source.split("\n"),
    })

    log_created(f"Run Script build phase ({package_versions_build_phase_name})")


# ===================================================================
# 4. Exclude Info.plist from the Synchronized Folder
# ===================================================================
#
# The target's source folder is synchronized with the file system, so
# every file in it joins the target automatically. Info.plist is read
# by the build system directly and must not be copied into the app
# bundle as a resource; a membership exception keeps it out of the
# target's build phases.

def find_folder(file_entries, folder_path):
    """Return the folder entry at the given path, searching groups."""
    for file_entry in file_entries:
        if not isinstance(file_entry, dict):
            continue

        if file_entry.get("kind") == "folder" and file_entry.get("path") == folder_path:
            return file_entry

        nested_folder = find_folder(file_entry.get("children", []), folder_path)
        if nested_folder is not None:
            return nested_folder

    return None

source_folder = find_folder(project.get("files", []), target_name)

if source_folder is None:
    log_skipped(f'Info.plist exclusion (no synchronized "{target_name}" folder)')
else:
    membership_exceptions = source_folder.setdefault("membership-exceptions", [])
    target_exception = next(
        (
            exception for exception in membership_exceptions
            if exception.get("target") == target_name
        ),
        None,
    )

    if target_exception is None:
        target_exception = {"target": target_name, "exclusions": []}
        membership_exceptions.append(target_exception)

    exclusions = target_exception.setdefault("exclusions", [])

    if "Info.plist" in exclusions:
        log_skipped("Info.plist exclusion (already excluded)")
    else:
        exclusions.append("Info.plist")
        log_updated("Excluded Info.plist via synchronized folder exception")


# ===================================================================
# 5. Add AppSubsystem Swift Package Dependency
# ===================================================================

repository_url = "https://github.com/grantbrooksgoodman/app-subsystem"
package_identity = "app-subsystem"
product_name = "AppSubsystem"
package_branch = "main"
frameworks_build_phase = "frameworks"

def normalized_repository_url(url):
    return url.lower().rstrip("/").removesuffix(".git")

packages = project.get("packages", [])
package_product_members = target.get("package-product-members", [])

has_package = any(
    normalized_repository_url(package.get("repository", "")) == repository_url
    for package in packages
)
has_package_product = any(
    member.get("product-name") == product_name
    for member in package_product_members
)

if has_package and has_package_product:
    log_skipped("AppSubsystem package dependency (already added)")
else:
    if not has_package:
        packages.append({
            "kind": "remote",
            "repository": repository_url,
            "version": {"branch": package_branch},
        })
        project["packages"] = packages

    if not has_package_product:
        if frameworks_build_phase not in build_phases:
            build_phases.append(frameworks_build_phase)

        package_product_members.append({
            "package": package_identity,
            "product-name": product_name,
            "build-phase": {"build-phase": frameworks_build_phase},
        })
        target["package-product-members"] = package_product_members

    log_created(f"AppSubsystem package dependency (branch: {package_branch})")


# ===================================================================
# Write project file
# ===================================================================
#
# The file is written as plain JSON, which Xcode reads, and xcodebuild
# then converts the project to its own format in place. That rewrites
# the file in Xcode's canonical layout and confirms that Xcode accepts
# the result. If Xcode rejects it, the original file is restored.

def is_xcodebuild_available():
    try:
        return subprocess.run(
            ["xcodebuild", "-version"],
            capture_output=True,
        ).returncode == 0
    except OSError:
        return False

if project != original_project:
    with open(project_file_path, "w") as file_handle:
        file_handle.write(json.dumps(project, indent=2) + "\n")

    if is_xcodebuild_available():
        did_normalize = subprocess.run(
            [
                "xcodebuild",
                "-project", xcode_project_bundle,
                "-convert-project", "Xcode Project",
            ],
            capture_output=True,
        ).returncode == 0

        if not did_normalize:
            with open(project_file_path, "w") as file_handle:
                file_handle.write(original_content)

            status_messages.clear()
            log_warning("Xcode could not read the updated project file; it was left unchanged.")
            log_detail("Configure project settings manually (see README).")

print_status_messages()

PYTHON_SCRIPT
    else
        echo ""
        log_warning "Could not find $project_file_path – configure project settings manually."
        log_detail "This script requires a project in the Xcode 27 format."
    fi
fi


# ===================================================================
# MARK: - Configure Scheme Environment Variables
# ===================================================================
#
# Xcode schemes live in either xcshareddata/xcschemes (shared) or
# xcuserdata/<user>.xcuserdatad/xcschemes (personal). Modern versions
# of Xcode auto-generate schemes in memory from targets, so no
# .xcscheme file exists on disk until the scheme is shared or edited
# manually. When no file is found, this section creates a minimal
# shared scheme with the required environment variable.

if [[ -n "$xcode_project_bundle" ]] && command -v python3 &>/dev/null; then
    scheme_file_path=""

    # Prefer shared schemes; fall back to user-scoped schemes.
    for candidate_path in \
        "$xcode_project_bundle/xcshareddata/xcschemes/$target_name.xcscheme" \
        "$xcode_project_bundle"/xcuserdata/*/xcschemes/"$target_name.xcscheme"
    do
        if [[ -f "$candidate_path" ]]; then
            scheme_file_path="$candidate_path"
            break
        fi
    done

    # If no scheme exists on disk, prepare a shared scheme path.
    if [[ -z "$scheme_file_path" ]]; then
        shared_schemes_directory="$xcode_project_bundle/xcshareddata/xcschemes"
        mkdir -p "$shared_schemes_directory"
        scheme_file_path="$shared_schemes_directory/$target_name.xcscheme"
    fi

    python3 - "$scheme_file_path" "$target_name" "$xcode_project_bundle" "$project_file_path" << 'PYTHON_SCRIPT'
import os
import re
import sys
import xml.etree.ElementTree as ET


# ===================================================================
# Parse arguments
# ===================================================================

scheme_file_path = sys.argv[1]
target_name = sys.argv[2]
xcode_project_basename = os.path.basename(sys.argv[3])
project_file_path = sys.argv[4]

# Terminal formatting.
GREEN = "\033[32m"
DIM = "\033[2m"
YELLOW = "\033[33m"
RESET = "\033[0m"


# ===================================================================
# Parse or create scheme
# ===================================================================

if os.path.isfile(scheme_file_path):
    tree = ET.parse(scheme_file_path)
    root = tree.getroot()
    did_create_scheme = False
else:
    # Resolve the target's identifier from the project file. This is
    # required to build a valid BuildableReference element. Xcode
    # writes a target's "id" directly after its "name".
    target_identifier = None

    if os.path.isfile(project_file_path):
        with open(project_file_path) as file_handle:
            project_content = file_handle.read()

        targets_content = project_content.partition('"targets"')[2]
        target_identifier_match = re.search(
            r'"name"\s*:\s*"'
            + re.escape(target_name)
            + r'"\s*,\s*"id"\s*:\s*"([^"]+)"',
            targets_content,
        )

        if target_identifier_match:
            target_identifier = target_identifier_match.group(1)

    if not target_identifier:
        print(f"  {YELLOW}!{RESET}  Warning   Could not resolve target identifier for scheme creation.")
        print(f"              Set OS_ACTIVITY_MODE manually in Edit Scheme > Run > Environment Variables.")
        sys.exit(0)

    # Construct a minimal shared scheme document.
    root = ET.Element("Scheme", attrib={
        "LastUpgradeVersion": "2700",
        "version": "1.7",
    })

    def create_buildable_reference(parent_element):
        """Append a BuildableReference element to the given parent."""
        reference = ET.SubElement(parent_element, "BuildableReference")
        reference.set("BuildableIdentifier", "primary")
        reference.set("BlueprintIdentifier", target_identifier)
        reference.set("BuildableName", f"{target_name}.app")
        reference.set("BlueprintName", target_name)
        reference.set("ReferencedContainer", f"container:{xcode_project_basename}")
        return reference

    # BuildAction
    build_action = ET.SubElement(root, "BuildAction", attrib={
        "parallelizeBuildables": "YES",
        "buildImplicitDependencies": "YES",
        "buildArchitectures": "Automatic",
    })
    build_action_entries = ET.SubElement(build_action, "BuildActionEntries")
    build_action_entry = ET.SubElement(build_action_entries, "BuildActionEntry", attrib={
        "buildForTesting": "YES",
        "buildForRunning": "YES",
        "buildForProfiling": "YES",
        "buildForArchiving": "YES",
        "buildForAnalyzing": "YES",
    })
    create_buildable_reference(build_action_entry)

    # TestAction
    ET.SubElement(root, "TestAction", attrib={
        "buildConfiguration": "Debug",
        "selectedDebuggerIdentifier": "Xcode.DebuggerFoundation.Debugger.LLDB",
        "selectedLauncherIdentifier": "Xcode.DebuggerFoundation.Launcher.LLDB",
        "shouldUseLaunchSchemeArgsEnv": "YES",
        "shouldAutocreateTestPlan": "YES",
    })

    # LaunchAction
    launch_action = ET.SubElement(root, "LaunchAction", attrib={
        "buildConfiguration": "Debug",
        "selectedDebuggerIdentifier": "Xcode.DebuggerFoundation.Debugger.LLDB",
        "selectedLauncherIdentifier": "Xcode.DebuggerFoundation.Launcher.LLDB",
        "launchStyle": "0",
        "useCustomWorkingDirectory": "NO",
        "ignoresPersistentStateOnLaunch": "NO",
        "debugDocumentVersioning": "YES",
        "debugServiceExtension": "internal",
        "allowLocationSimulation": "YES",
    })
    buildable_product_runnable = ET.SubElement(launch_action, "BuildableProductRunnable", attrib={
        "runnableDebuggingMode": "0",
    })
    create_buildable_reference(buildable_product_runnable)

    # ProfileAction
    ET.SubElement(root, "ProfileAction", attrib={
        "buildConfiguration": "Release",
        "shouldUseLaunchSchemeArgsEnv": "YES",
        "savedToolIdentifier": "",
        "useCustomWorkingDirectory": "NO",
        "debugDocumentVersioning": "YES",
    })

    # AnalyzeAction and ArchiveAction
    ET.SubElement(root, "AnalyzeAction", attrib={
        "buildConfiguration": "Debug",
    })
    ET.SubElement(root, "ArchiveAction", attrib={
        "buildConfiguration": "Release",
        "revealArchiveInOrganizer": "YES",
    })

    tree = ET.ElementTree(root)
    did_create_scheme = True


# ===================================================================
# Inject OS_ACTIVITY_MODE environment variable
# ===================================================================

launch_action_element = root.find("LaunchAction")

if launch_action_element is None:
    print(f"  {YELLOW}!{RESET}  Warning   No LaunchAction found in scheme.")
    sys.exit(0)

environment_variables = launch_action_element.find("EnvironmentVariables")

if environment_variables is None:
    environment_variables = ET.SubElement(launch_action_element, "EnvironmentVariables")

for existing_variable in environment_variables.findall("EnvironmentVariable"):
    if existing_variable.get("key") == "OS_ACTIVITY_MODE":
        print(f"  {DIM}–  Skipped   OS_ACTIVITY_MODE (already set in scheme){RESET}")
        sys.exit(0)

new_environment_variable = ET.SubElement(environment_variables, "EnvironmentVariable")
new_environment_variable.set("key", "OS_ACTIVITY_MODE")
new_environment_variable.set("value", "disable")
new_environment_variable.set("isEnabled", "YES")

ET.indent(tree, space="   ")
tree.write(scheme_file_path, xml_declaration=True, encoding="UTF-8")

if did_create_scheme:
    print(f"  {GREEN}✓{RESET}  Created   Shared scheme with OS_ACTIVITY_MODE = disable")
else:
    print(f"  {GREEN}✓{RESET}  Updated   Scheme: OS_ACTIVITY_MODE = disable")

PYTHON_SCRIPT
fi


# ===================================================================
# MARK: - Complete
# ===================================================================

echo ""
echo "${format_bold}  Configuration complete.${format_reset}"
echo "${format_dim}  Build and run the project to verify the setup.${format_reset}"
echo ""

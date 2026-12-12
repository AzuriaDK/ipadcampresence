TARGET := iphone:clang:latest:14.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

TOOL_NAME = campresence-watchdog

campresence-watchdog_FILES = main.m
campresence-watchdog_CFLAGS = -fobjc-arc -Wall
campresence-watchdog_FRAMEWORKS = Foundation
campresence-watchdog_CODESIGN_FLAGS = -Sentitlements.plist
campresence-watchdog_INSTALL_PATH = /usr/libexec

include $(THEOS_MAKE_PATH)/tool.mk

# The LaunchDaemon plist must contain the real binary path, which differs
# between rootful (/usr/libexec) and rootless (/var/jb/usr/libexec).
internal-stage::
	$(ECHO_NOTHING)mkdir -p "$(THEOS_STAGING_DIR)/Library/LaunchDaemons"$(ECHO_END)
	$(ECHO_NOTHING)sed 's|@PREFIX@|$(THEOS_PACKAGE_INSTALL_PREFIX)|g' launchd.plist.in > "$(THEOS_STAGING_DIR)/Library/LaunchDaemons/dk.azuria.campresence.watchdog.plist"$(ECHO_END)

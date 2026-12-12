TARGET := iphone:clang:latest:14.0
ARCHS := arm64
INSTALL_TARGET_PROCESSES = CamPresence

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = CamPresence

CamPresence_FILES = $(wildcard Sources/*.m)
CamPresence_RESOURCE_DIRS = Resources
CamPresence_FRAMEWORKS = UIKit Foundation AVFoundation CoreMedia CoreVideo WebKit Security
CamPresence_CFLAGS = -fobjc-arc -Wall -Wno-deprecated-declarations
CamPresence_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk

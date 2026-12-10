include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = CharacterWallpaperPrefs
CharacterWallpaperPrefs_FILES = CWRootListController.m
CharacterWallpaperPrefs_INSTALL_PATH = /Library/PreferenceBundles
CharacterWallpaperPrefs_FRAMEWORKS = UIKit PhotosUI
CharacterWallpaperPrefs_PRIVATE_FRAMEWORKS = Preferences
CharacterWallpaperPrefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/CharacterWallpaper.plist$(ECHO_END)

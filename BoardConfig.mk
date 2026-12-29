#
# Copyright (C) 2023 The Android Open Source Project
#
# SPDX-License-Identifier: Apache-2.0
#
# Copyright (C) 2025 The OrangeFox Recovery Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

# Building with minimal manifest
ALLOW_MISSING_DEPENDENCIES := true

# Assert
TARGET_OTA_ASSERT_DEVICE := marble,marblein

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a-branchprot
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := kryo385

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-2a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a75

# Power
ENABLE_CPUSETS := true
ENABLE_SCHEDBOOST := true

# Bootloader
PRODUCT_PLATFORM := ukee
TARGET_BOOTLOADER_BOARD_NAME := taro
TARGET_NO_BOOTLOADER := true
TARGET_USES_UEFI := true

# Platform
TARGET_BOARD_PLATFORM := ukee
TARGET_BOARD_PLATFORM_GPU := qcom-adreno725
TARGET_USES_VULKAN := true
QCOM_BOARD_PLATFORMS += ukee

# Kernel
BOARD_KERNEL_PAGESIZE         := 4096
TARGET_KERNEL_ARCH            := arm64
TARGET_KERNEL_HEADER_ARCH     := arm64
BOARD_KERNEL_IMAGE_NAME       := Image
BOARD_BOOT_HEADER_VERSION     := 4
BOARD_MKBOOTIMG_ARGS          += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS          += --pagesize $(BOARD_KERNEL_PAGESIZE)
TARGET_PREBUILT_KERNEL        := $(DEVICE_PATH)/prebuilt/kernel
BOARD_USES_GENERIC_KERNEL_IMAGE := true

# Ramdisk use lz4
BOARD_RAMDISK_USE_LZ4 := true

# A/B
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true

AB_OTA_UPDATER := true
AB_OTA_PARTITIONS += \
    boot \
    vendor_boot \
    recovery \
    dtbo \
    vbmeta \
    vbmeta_system \
    odm \
    product \
    system \
    system_dlkm \
    system_ext \
    vendor \
    vendor_dlkm

# Verified Boot
BOARD_AVB_ENABLE := true

# Partitions
BOARD_FLASH_BLOCK_SIZE := 262144
BOARD_BOOTIMAGE_PARTITION_SIZE := 201326592
BOARD_KERNEL-GKI_BOOTIMAGE_PARTITION_SIZE := $(BOARD_BOOTIMAGE_PARTITION_SIZE)
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 100663296
BOARD_DTBOIMG_PARTITION_SIZE := 25165824
BOARD_METADATAIMAGE_PARTITION_SIZE := 16777216
BOARD_PERSISTIMAGE_PARTITION_SIZE := 67108864
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 104857600

# Dynamic Partition
BOARD_SUPER_PARTITION_SIZE := 9663676416
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 9659482112
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_dlkm system_ext product vendor vendor_dlkm odm

BOARD_PARTITION_LIST := $(call to-upper, $(BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST))
$(foreach p, $(BOARD_PARTITION_LIST), $(eval BOARD_$(p)IMAGE_FILE_SYSTEM_TYPE := erofs))
$(foreach p, $(BOARD_PARTITION_LIST), $(eval TARGET_COPY_OUT_$(p) := $(call to-lower, $(p))))

BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs

# File systems
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
BOARD_USES_SYSTEM_DLKMIMAGE := true
BOARD_USES_VENDOR_DLKMIMAGE := true

# Workaround for error copying vendor files to recovery ramdisk
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor

# Recovery
BOARD_HAS_LARGE_FILESYSTEM := true
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888

# Crypto
FIXED_DECRYPT := true
AERA_INCLUDE_CRYPTO := $(FIXED_DECRYPT)
AERA_INCLUDE_CRYPTO_FBE := $(FIXED_DECRYPT)
AERA_INCLUDE_FBE_METADATA_DECRYPT := $(FIXED_DECRYPT)
BOARD_USES_QCOM_FBE_DECRYPTION := $(FIXED_DECRYPT)
AERA_USE_FSCRYPT_POLICY := 2

BOARD_USES_METADATA_PARTITION := true
PLATFORM_VERSION := 99.87.36
PLATFORM_SECURITY_PATCH := 2127-12-31
PLATFORM_VERSION_LAST_STABLE := $(PLATFORM_VERSION)
VENDOR_SECURITY_PATCH   := $(PLATFORM_SECURITY_PATCH)
BOOT_SECURITY_PATCH     := $(PLATFORM_SECURITY_PATCH)

# Board
TARGET_BOARD_INFO_FILE := $(DEVICE_PATH)/board-info.txt

# Tool
AERA_INCLUDE_REPACKTOOLS := true
AERA_INCLUDE_RESETPROP := true
AERA_INCLUDE_LIBRESETPROP := true
AERA_INCLUDE_LPDUMP := true
AERA_INCLUDE_LPTOOLS := true

# Debug
TARGET_USES_LOGD := true
AERA_INCLUDE_LOGCAT := true

# Fastbootd
AERA_INCLUDE_FASTBOOTD := true

# Other AERA configurations
AERA_THEME := portrait_hdpi
AERA_FRAMERATE := 120
RECOVERY_SDCARD_ON_DATA := true
TARGET_RECOVERY_QCOM_RTC_FIX := true
AERA_EXCLUDE_DEFAULT_USB_INIT := true
AERA_INCLUDE_NTFS_3G := true
AERA_NO_EXFAT_FUSE := false
AERA_USE_TOOLBOX := true
TARGET_USES_MKE2FS := true
AERA_INPUT_BLACKLIST := "hbtp_vm"
AERA_BRIGHTNESS_PATH := "/sys/class/backlight/panel0-backlight/brightness"
AERA_MAX_BRIGHTNESS := 4095
AERA_EXTRA_LANGUAGES := true
AERA_DEFAULT_LANGUAGE := ja
AERA_DEFAULT_BRIGHTNESS := 420
AERA_NO_SCREEN_BLANK := true
AERA_EXCLUDE_APEX := true
AERA_HAS_EDL_MODE := true
AERA_USE_SERIALNO_PROPERTY_FOR_DEVICE_ID := true

# Haptic
FIXED_HAPTICS := true

ifeq ($(FIXED_HAPTICS),true)
   AERA_SUPPORT_INPUT_AIDL_HAPTICS := true
   AERA_SUPPORT_INPUT_AIDL_HAPTICS_FQNAME := "IVibrator/vibratorfeature"
#  AERA_SUPPORT_INPUT_AIDL_HAPTICS_FIX_OFF := true
else
   AERA_NO_HAPTICS := true
endif

# UI element positions, matching the taro-family recovery layout
AERA_CUSTOM_CPU_POS := "50"
AERA_CUSTOM_CLOCK_POS := "600"
AERA_CUSTOM_BATTERY_POS := "800"

# Libs
TARGET_RECOVERY_DEVICE_MODULES += \
    android.hardware.security.keymint-V4-ndk \
    android.hardware.security.rkp-V3-ndk \
    android.hardware.security.secureclock-V1-ndk \
    android.hardware.security.sharedsecret-V1-ndk \
    libexpat

RECOVERY_LIBRARY_SOURCE_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.keymint-V4-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.rkp-V3-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.secureclock-V1-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.sharedsecret-V1-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hidl.allocator@1.0.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hidl.memory@1.0.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hidl.memory.token@1.0.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libdmabufheap.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libexpat.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libhidlmemory.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libion.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libnetutils.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libdebuggerd_client.so \
    $(TARGET_OUT_SYSTEM_EXT_SHARED_LIBRARIES)/vendor.display.config@1.0.so \
    $(TARGET_OUT_SYSTEM_EXT_SHARED_LIBRARIES)/vendor.display.config@2.0.so

# Debug
TARGET_RECOVERY_DEVICE_MODULES += debuggerd
RECOVERY_BINARY_SOURCE_FILES += $(TARGET_OUT_EXECUTABLES)/debuggerd
TARGET_RECOVERY_DEVICE_MODULES += strace
RECOVERY_BINARY_SOURCE_FILES += $(TARGET_OUT_EXECUTABLES)/strace

AERA_ENABLE_WLAN := 1
AERA_WLAN_AP := 1

# ipa_clientsm registers the IPA clients and tells ipam they are in place.
# Until then ipam does not register its API with ipa_fmwk and rmnet_ipa0 is
# never created. Stock loads rndisipam and ipa_clientsm right after ipanetm.
AERA_LOAD_VENDOR_MODULES := "adsp_loader_dlkm.ko rproc_qcom_common.ko q6_dlkm.ko q6_notifier_dlkm.ko q6_pdr_dlkm.ko qcom_q6v5.ko qcom_q6v5_pas.ko mdt_loader.ko qcom_pil_info.ko qcom_esoc.ko qcom_sysmon.ko qcom_glink.ko qcom_glink_smem.ko qcom_smd.ko pdr_interface.ko qmi_helpers.ko qti_pmic_glink.ko pmic_glink.ko ucsi_qti_glink.ko ucsi_glink.ko charger-ulog-glink.ko frpc-adsprpc.ko msm_drm.ko panel_event_notifier.ko xiaomi_touch.ko qts.ko goodix_core.ko goodix_ts.ko goodix_brl_touch.ko goodix_berlin_driver.ko goodix_fod.ko goodix_health.ko goodix_3626.ko focaltech_fts.ko focaltech_touch.ko fts_touch_spi.ko aw882xx_dlkm.ko tfa98xx_dlkm.ko qti_battery_charger.ko qti_battery_charger_main.ko qcom-hv-haptics.ko swr_haptics_dlkm.ko aw862xx_haptic.ko aw8697-haptic.ko leds-qpnp-vibrator-ldo.ko pm8941-pwrkey.ko qcom-pon.ko hwmon.ko leds-qti-flash.ko leds-qti-tri-led.ko qseecom_dlkm.ko qseecom-mod.ko smcinvoke_dlkm.ko smcinvoke_mod.ko qce50_dlkm.ko qce50.ko qcedev-mod_dlkm.ko qcedev-mod.ko qsee_ipc_irq_bridge.ko spcom.ko spss_utils.ko qcom_ice.ko ufshcd-crypto-qti.ko rfkill.ko cfg80211.ko mac80211.ko libarc4.ko ipa_fmwk.ko gsim.ko rmnet_mem.ko ipam.ko rmnet_ctl.ko ipanetm.ko rndisipam.ko ipa_clientsm.ko rmnet_core.ko icnss2.ko cnss_prealloc.ko cnss_utils.ko mi_cnss_statistic.ko cnss_plat_ipc_qmi_svc.ko cnss_nl.ko wlan_firmware_service.ko cnss2.ko qca_cld3_qca6490.ko qca_cld3_qca6750.ko qca_cld3_wlan.ko msm_kgsl.ko"
AERA_POST_DECRYPT_MODULES := "rfkill.ko cfg80211.ko mac80211.ko libarc4.ko"
AERA_LOAD_VENDOR_MODULES_EXCLUDE_GKI := true

AERA_CUSTOM_CPU_TEMP_PATH := "/sys/devices/virtual/thermal/thermal_zone34/temp"
AERA_BATTERY_SYSFS_WAIT_SECONDS := 6

AERA_QCOM_ATS_OFFSET := 1666528204500

AERA_OVERRIDE_SYSTEM_PROPS := "ro.build.fingerprint=ro.vendor.build.fingerprint;ro.build.version.incremental"

#MacBook Air Mid 2020 UEFI DSC file
#some parts borrowed from WOA-Project/SurfaceDuoPkg
#Disclaimer: probably not the best UEFI dev out there
#
#  Copyright (c) 2011-2015, ARM Limited. All rights reserved.
#  Copyright (c) 2014, Linaro Limited. All rights reserved.
#  Copyright (c) 2015 - 2016, Intel Corporation. All rights reserved.
#  Copyright (c) 2018, Bingxing Wang. All rights reserved.
#
#  This program and the accompanying materials
#  are licensed and made available under the terms and conditions of the BSD License
#  which accompanies this distribution.  The full text of the license may be found at
#  http://opensource.org/licenses/bsd-license.php
#
#  THE PROGRAM IS DISTRIBUTED UNDER THE BSD LICENSE ON AN "AS IS" BASIS,
#  WITHOUT WARRANTIES OR REPRESENTATIONS OF ANY KIND, EITHER EXPRESS OR IMPLIED.
#
#

#SPDX-License-Identifier: BSD 2-Clause

[Defines]
  PLATFORM_NAME                  = MacBookAirM3J613
  PLATFORM_GUID                  = 482c40bb-f36c-4c25-bc04-2c05e75542ef
  PLATFORM_VERSION               = 1.0
  DSC_SPECIFICATION              = 0x00010005
  OUTPUT_DIRECTORY               = Build/MacBookAirM3J613-$(ARCH)
  SUPPORTED_ARCHITECTURES        = AARCH64
  BUILD_TARGETS                  = DEBUG|RELEASE
  SKUID_IDENTIFIER               = DEFAULT
  FLASH_DEFINITION               = MacBookAirM3J613Pkg/MacBookAirM3J613.fdf
  SECURE_BOOT_ENABLE             = FALSE
  # The J613 only runs on m1n1's vGIC: the MADT (T8122FamilyPkg) takes the GICD/GICR bases
  # from PcdGicDistributorBase/PcdGicRedistributorsBase, which T8122FamilyPkg.dsc.inc sets only
  # when AIC_BUILD is FALSE. build-standalone.sh passes BLD_*_AIC_BUILD=FALSE; this default
  # keeps any other build from silently producing an AIC firmware with an unusable MADT.
  AIC_BUILD                      = FALSE
  NETWORK_TLS_ENABLE             = TRUE

[BuildOptions.common]
  GCC:*_*_AARCH64_CC_FLAGS = -DSILICON_PLATFORM=8122
  *_*_*_CC_FLAGS = -D DISABLE_NEW_DEPRECATED_INTERFACES -D HAS_MEMCPY_INTRINSICS

[PcdsFixedAtBuild.common]
  #
  # SMBIOS Type 1 identity (SmbiosInfoDxe reads these since CHG-20261208-71; before, it
  # published "Not Specified" and these still said M1 MacBook Air). Model identifier
  # Mac15,12 as m1n1 reports it on this machine (EXP J613 bring-up 2026-11-05); marketing
  # name as in the J613 device tree (Asahi Linux / Aurora Silicon t8122-j613.dts "model").
  # The family string comes from MacBookAirFamily.dsc.inc ("MacBook Air").
  #
  gAppleSiliconPkgTokenSpaceGuid.PcdSmbiosSystemModel|"MacBook Air (13-inch, M3, 2024)"
  gAppleSiliconPkgTokenSpaceGuid.PcdSmbiosSystemModelNumber|"Mac15,12"
  gAppleSiliconPkgTokenSpaceGuid.PcdSmbiosSystemSku|"J613"
  # Every sibling M1 platform sets this; the Air did not, so it fell back to the .dec
  # default of 1. AppleUsbTypeCBringupDxe skips index 0 (the DFU port), so with a count
  # of 1 its loop body never runs at all and no USB controller is ever registered.
  # The Air has two Type-C ports, hence two DWC3 controllers.
  gAppleSiliconPkgTokenSpaceGuid.PcdAppleNumDwc3Controllers|2
  # Gate for BootRamdiskHelperDxe; without it the driver exits before looking for the
  # embedded image. Defaults to FALSE in AppleSiliconPkg.dec.
  gAppleSiliconPkgTokenSpaceGuid.PcdInitializeRamdisk|TRUE
  

[Components.common]

  MacBookAirM3J613Pkg/AcpiTables/DeviceAcpiTables.inf

  # Built as a standalone application, deliberately NOT packaged into the FV: it is copied
  # onto the embedded RAMDisk instead. Running it exercises LoadImage/StartImage from a FAT
  # volume on BlockIo - the same path bootmgfw.efi takes - and the shell profile here has
  # no built-in acpiview, so it doubles as the ACPI table dumper.
  # Same idea: standalone, copied onto the RAMDisk, never packaged into the FV.
  AppleSiliconPkg/Application/BootLaunchApp/BootLaunchApp.inf
  AppleSiliconPkg/Drivers/WindowsAutoBootDxe/WindowsAutoBootDxe.inf
  AppleSiliconPkg/Application/BootLaunchApp/BootLaunchAppQemu.inf {
    <LibraryClasses>
      DebugLib|MdePkg/Library/UefiDebugLibConOut/UefiDebugLibConOut.inf
  }

  ShellPkg/Application/AcpiViewApp/AcpiViewApp.inf {
    <LibraryClasses>
      AcpiViewCommandLib|ShellPkg/Library/UefiShellAcpiViewCommandLib/UefiShellAcpiViewCommandLib.inf
  }

#
# The family package was not included at all, unlike every sibling platform
# (MacMini2020.dsc and MacBookProLate2020.dsc both pull theirs in first). Consequences:
# DeviceFamilyAcpiTables.inf was never built, so AcpiPlatformDxe asserted looking for the
# device family tables, and the family's display/console PCDs were never applied either.
#
!include MacBookAirFamilyPkg/MacBookAirFamily.dsc.inc
!include T8122FamilyPkg/T8122FamilyPkg.dsc.inc
!include MacBookAirM3J613Pkg/J613GuestLayout.dsc.inc
!include AppleSiliconPkg/AppleSiliconPkg.dsc.inc
!include AppleSiliconPkg/FrontpageDsc.inc
#
# Trim the debug output. The MemoryAttributesTable dump and the GCD memory space maps run
# to hundreds of lines each and are emitted right at ReadyToBoot, drowning out exactly the
# part we need to see: whether BDS calls StartImage for Boot0003 (Internal UEFI Shell) and
# what it returns. Keep ERROR/WARN/INIT/LOAD/INFO/BM, drop VERBOSE, GCD, POOL and PAGE.
#
# DebugLib here is MdePkg/BaseDebugLibSerialPort, which honours this PCD.
# Placed after the !include lines above so it is the last word on the value.
#
[PcdsFixedAtBuild.common]
  # 0x40 = DEBUG_INFO. AppleUsbTypeCBringupDxe logs its whole bringup at INFO, so
  # without this bit the driver is simply inaudible rather than silent.
  gEfiMdePkgTokenSpaceGuid.PcdDebugPrintErrorLevel|0x80000447
  #
  # EfiBootManagerBoot() -> BmSetMemoryTypeInformationVariable() does a warm reset when the
  # memory type information changes, so that the new pool sizes take effect. On real
  # hardware that happens once: the variable persists and the next boot proceeds.
  #
  # Here there is no non-volatile variable storage -- the firmware is reloaded into RAM on
  # every run -- so the variable is always "missing", and the machine reset forever, always
  # before StartImage (hence no "Booting ..." line ever appeared in the log). Confirmed by
  # instrumenting RuntimeServiceResetSystem: "RESET CALLED: type=1 status=Success
  # caller=0x9DDB426DC" resolved to EfiBootManagerBoot +0xa2c.
  #
  gEfiMdeModulePkgTokenSpaceGuid.PcdResetOnMemoryTypeInformationChange|FALSE

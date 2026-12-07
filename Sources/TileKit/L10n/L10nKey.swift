import Foundation

/// Stable localization keys — French and English catalogs must both define every case.
public enum L10nKey: String, CaseIterable, Sendable {
    // Language
    case languageSystem
    case languageSection
    case languageDetail
    case keyboardSection
    case keyboardDetail
    case keyboardAuto
    case keyboardAutoDetail
    case keyboardAzertyFR
    case keyboardAzertyBE
    case keyboardQwertyCA
    case keyboardQwertyUS
    case keyboardQwertyUK
    case keyboardQwertz
    case keyboardActiveLabels
    case keyboardLayoutFR
    case keyboardLayoutEN

    // Settings sections
    case settingsGeneral
    case settingsAppearance
    case settingsShortcuts
    case settingsWheel
    case settingsPlacement
    case settingsTiling
    case settingsDesks
    case settingsApplications
    case settingsPermissions
    case settingsDiagnostics
    case settingsAbout

    case settingsGeneralSub
    case settingsAppearanceSub
    case settingsShortcutsSub
    case settingsWheelSub
    case settingsPlacementSub
    case settingsTilingSub
    case settingsDesksSub
    case settingsApplicationsSub
    case settingsPermissionsSub
    case settingsDiagnosticsSub
    case settingsAboutSub

    // Policies / chrome
    case policyDynamic
    case policyOnce
    case policyUnmanaged
    case policyStop
    case daemonStopped
    case spacesUnavailable

    // Layout categories
    case categoryTopology
    case categorySplit
    case categoryMain
    case categoryGrid
    case categoryFocus
    case categoryFree

    // Wheel organizations
    case orgAdvisor
    case orgMain
    case orgEqual
    case orgGrid
    case orgBSP

    // Intention edges / ratios / structures
    case edgeLeft
    case edgeRight
    case edgeTop
    case edgeBottom
    case edgePrincipal
    case ratioHalf
    case ratioTwoThirds
    case ratioBand
    case ratioBanner
    case ratioWide
    case ratioThreeFifths
    case intentCentered
    case intentEqualThirds
    case intentEqualRows
    case intentEqualColumns
    case intentQuarters
    case intentGrid
    case intentBSP
    case intentMonocle
    case intentStack
    case intentUnmanaged
    case intentFloat

    // Layout registry short names
    case layoutBSP
    case layoutGrid
    case layoutColumns
    case layoutRows
    case layoutThirds
    case layoutQuarters
    case layoutTwoThirdsLeft
    case layoutTwoThirdsRight
    case layoutMainLeft
    case layoutMainRight
    case layoutMainTop
    case layoutMainBottom
    case layoutCenterMain
    case layoutSidebarLeft
    case layoutSidebarRight
    case layoutTopBanner
    case layoutStack
    case layoutMonocle
    case layoutFloat
    case layoutUnmanaged

    // Keybinding contexts / categories
    case kbCtxGlobal
    case kbCtxWheel
    case kbCtxSelector
    case kbCtxApp
    case kbShortGlobal
    case kbShortWheel
    case kbShortSelector
    case kbShortApp
    case kbCatPaving
    case kbCatPositioning
    case kbCatOrganization
    case kbCatWheel
    case kbCatNavigation
    case kbCatApplication
    case kbScopeContextual
    case kbScopeGlobal
    case kbUnassigned
    case placementCompatSubtitle
    case placementApplyOnce
    case placementCopyCLI
    case placementCopiedCLI
    case placementToggleShortcutHelp
    case placementShowInMenu
    case placementShowInMenuDetail
    case menuPlaceWindow
    case menuPaveWindows
    case menuThirds
    case aboutLicenses
    case aboutLicenseRectangle
    case aboutLicenseYabai

    // Usage presets
    case usageSection
    case usageSectionDetail
    case usageOnboardingTitle
    case usageOnboardingSubtitle
    case usagePlacement
    case usagePlacementDetail
    case usagePaving
    case usagePavingDetail
    case usageBoth
    case usageBothDetail
    case usageCustom
    case usageCustomDetail
    case usageConfirmTitle
    case usageConfirmDetail
    case usageConfirmDisable
    case usageCancel
    case usageRectangleConflict
    case usageAppliedPlacement
    case usageAppliedPaving
    case usageAppliedBoth
    case usageAppliedCustom
    case wheelHoldToggle
    case wheelHoldToggleDetail
    case placementWheelHoldToggle
    case placementWheelHoldToggleDetail
    case placementWheelActive
    case placementWheelBanner
    case placementWheelLegend
    case placementWheelIntentHint
    case placementWheelVariantHint
    case placementManagedBanner
    case placementDetachedHint
    case placementManagedIntentHint
    case placementCornerUnavailable
    case placementPromotedHint
    case placementOtherWindows
    case pavingWheelBanner
    case wheelSideDistinctionToggle
    case wheelSideDistinctionDetail

    // Menu / common UI
    case menuChange
    case menuDesks
    case menuAllLayouts
    case menuSettings
    case menuQuit
    case menuNewDesk
    case menuUndo
    case menuPause
    case menuBusy
    case menuUnmanaged
    case menuBannerAccessibility
    case menuBannerDaemonStopped
    case menuBannerSuspended
    case menuActionOpenSettings
    case menuActionRelaunch
    case menuActionStart
    case menuActionResume
    case menuUndoNothing
    case menuUndoHelp
    case menuPauseHelp
    case menuNoWindows
    case menuNoOtherLayout
    case menuKeyHelp
    case menuCompose
    case menuFill
    case menuSaveCurrent
    case menuAllDesks
    case windowsNone
    case windowsOne
    case windowsMany
    case mainPrefix
    case tilingOnSpace
    case unavailableSpacesDetail
    case applyFailedGeneric
    case applyFailedDaemon
    case applyFailedIncompatible
    case applyFailedAccessibility
    case applyFailedNotRunning
    case themeSection
    case themeAppliesEverywhere
    case wheelOpacitiesOnly

    // Wheel legend (localized; keys themselves come from chrome)
    case wheelLegendOrgs
    case wheelLegendRefine
    case wheelStatusChip

    // Theme presets
    case themeSystem
    case themeDarkOpaque
    case themeLightOpaque
    case themeHighContrast
    case themeColorblind
    case themeCatppuccin
    case themeMaterial
    case themeDracula
    case themeSystemDetail
    case themeDarkOpaqueDetail
    case themeLightOpaqueDetail
    case themeHighContrastDetail
    case themeColorblindDetail
    case themeCatppuccinDetail
    case themeMaterialDetail
    case themeDraculaDetail
}

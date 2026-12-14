//
//  GenerationStrings.swift
//  FaceNow
//

import Foundation
#if canImport(Localization)
    import Localization
#endif

/// Provides module-owned English defaults and stable localization keys for page presentation.
enum GenerationStrings {

    static var echoCancellation: String {
        Localization.string("controls.echo.title", table: "Generation", defaultValue: "Echo Cancellation")
    }

    static var echoPlaybackDevice: String {
        Localization.string("controls.echo.playback_device", table: "Generation", defaultValue: "Playback device")
    }

    static var echoFollowSystem: String {
        Localization.string("controls.echo.follow_system", table: "Generation", defaultValue: "Follow System")
    }

    static var echoDeviceUnavailable: String {
        Localization.string("controls.echo.device_unavailable", table: "Generation", defaultValue: "Selected device unavailable")
    }

    static var echoOff: String {
        Localization.string("controls.echo.off", table: "Generation", defaultValue: "Uses playback audio to reduce echo in your microphone.")
    }

    static var echoWaiting: String {
        Localization.string("controls.echo.waiting", table: "Generation", defaultValue: "Select an active microphone to use echo cancellation.")
    }

    static var echoStarting: String {
        Localization.string("controls.echo.starting", table: "Generation", defaultValue: "Connecting to the playback device…")
    }

    static var echoWaitingForReference: String {
        Localization.string(
            "controls.echo.waiting_for_reference",
            table: "Generation",
            defaultValue: "Waiting for matching audio from the playback device."
        )
    }

    static var echoListening: String {
        Localization.string("controls.echo.listening", table: "Generation", defaultValue: "Processing microphone audio before it is sent.")
    }

    static var echoNoDevice: String {
        Localization.string("controls.echo.no_device", table: "Generation", defaultValue: "Connect the selected device or choose another one.")
    }

    static var echoUnavailable: String {
        Localization.string("controls.echo.unavailable", table: "Generation", defaultValue: "Requires macOS 14.2 or later.")
    }

    static var echoFailed: String {
        Localization.string("controls.echo.failed", table: "Generation", defaultValue: "Playback unavailable. Check audio recording permission in System Settings.")
    }


    /// Explains a denied or restricted microphone permission after an explicit request.
    static var microphonePermissionRequired: String {
        Localization.string(
            "controls.microphone_permission_required",
            table: "Generation",
            defaultValue: "Microphone access is unavailable. Allow FaceNow to access your microphone in System Settings."
        )
    }

    /// Shown when the SDK cannot open a selected local video.
    static var errorOpenVideo: String {
        Localization.string(
            "error.open_video",
            table: "Generation",
            defaultValue: "Couldn’t open this video. Choose a readable video in a supported format."
        )
    }

    /// Tooltip for live translation when a video file supplies the audio.
    static var translationUnavailableForVideo: String {
        Localization.string(
            "translation.unavailable_for_video",
            table: "Generation",
            defaultValue: "Live translation requires microphone input."
        )
    }

    /// Names the live translation configuration.
    static var translation: String {
        Localization.string(
            "translation.title",
            table: "Generation",
            defaultValue: "Live Translation"
        )
    }

    /// Labels the close control on the translation configuration dialog.
    static var translationCloseDialog: String {
        Localization.string(
            "translation.close_dialog",
            table: "Generation",
            defaultValue: "Close live translation settings"
        )
    }

    /// Prompts the user to select an input before enabling translation.
    static var translationChooseMicrophone: String {
        Localization.string(
            "translation.choose_microphone",
            table: "Generation",
            defaultValue: "Select a microphone to turn on live translation."
        )
    }

    /// Explains that live translation is listening to the selected microphone.
    static var translationListening: String {
        Localization.string(
            "translation.listening",
            table: "Generation",
            defaultValue: "Listening to the selected microphone."
        )
    }

    /// Explains that live translation is stopped.
    static var translationOff: String {
        Localization.string(
            "translation.off",
            table: "Generation",
            defaultValue: "Off"
        )
    }

    /// Shows that speech and translation resources are being prepared.
    static var translationPreparing: String {
        Localization.string(
            "translation.preparing",
            table: "Generation",
            defaultValue: "Preparing live translation…"
        )
    }

    /// Identifies the first-run language download separately from microphone startup.
    static var translationDownloadingLanguages: String {
        Localization.string(
            "translation.downloading_languages",
            table: "Generation",
            defaultValue: "Downloading language packs…"
        )
    }

    /// Explains the minimum system version for live translation.
    static var translationRequiresMacOS: String {
        Localization.string(
            "translation.requires_macos",
            table: "Generation",
            defaultValue: "Live translation requires macOS 26 or later."
        )
    }

    /// Explains a recoverable failure of live translation.
    static var translationUnavailable: String {
        Localization.string(
            "translation.unavailable",
            table: "Generation",
            defaultValue: "Live translation has stopped. Check your microphone and system language downloads, then try again."
        )
    }

    /// Shows that live translation is waiting for the chosen input.
    static var translationWaitingForMicrophone: String {
        Localization.string(
            "translation.waiting_for_microphone",
            table: "Generation",
            defaultValue: "Waiting for the microphone…"
        )
    }

    /// Labels the shared physical audio input.
    static var translationInput: String {
        Localization.string(
            "translation.input",
            table: "Generation",
            defaultValue: "Microphone"
        )
    }

    /// Prompts for microphone authorization before the first translation.
    static var translationMicrophoneAccess: String {
        Localization.string(
            "translation.microphone_access",
            table: "Generation",
            defaultValue: "Allow microphone access to start live translation."
        )
    }

    /// Labels the language spoken into the microphone.
    static var translationSourceLanguage: String {
        Localization.string(
            "translation.source_language",
            table: "Generation",
            defaultValue: "Spoken language"
        )
    }

    /// Labels the translation language used for subtitles.
    static var translationTargetLanguage: String {
        Localization.string(
            "translation.target_language",
            table: "Generation",
            defaultValue: "Subtitle language"
        )
    }

    /// Labels the live translation state.
    static var translationStatus: String {
        Localization.string(
            "translation.status",
            table: "Generation",
            defaultValue: "Status"
        )
    }

    /// Shows that an active translation stopped unexpectedly.
    static var translationStatusInterrupted: String {
        Localization.string(
            "translation.status_interrupted",
            table: "Generation",
            defaultValue: "Interrupted"
        )
    }

    /// Shows that translation needs microphone permission.
    static var translationStatusNeedsPermission: String {
        Localization.string(
            "translation.status_needs_permission",
            table: "Generation",
            defaultValue: "Microphone access required"
        )
    }

    /// Shows that translation needs a selected microphone.
    static var translationStatusNeedsMicrophone: String {
        Localization.string(
            "translation.status_needs_microphone",
            table: "Generation",
            defaultValue: "Select a microphone"
        )
    }

    /// Labels the speech and translation resource status.
    static var translationLanguagePacks: String {
        Localization.string(
            "translation.language_packs",
            table: "Generation",
            defaultValue: "Language packs"
        )
    }

    /// Distinguishes the speech asset from the translation languages in the same list.
    static func translationSpeechLanguage(
        _ language: String
    ) -> String {
        Localization.format(
            "translation.speech_language",
            table: "Generation",
            defaultValue: "Speech pack: %@",
            arguments: [language]
        )
    }

    /// Names the language pack row using the selected translation direction.
    static func translationPackDirection(
        from source: String,
        to target: String
    ) -> String {
        Localization.format(
            "translation.pack_direction",
            table: "Generation",
            defaultValue: "Translation: %1$@ → %2$@",
            arguments: [source, target]
        )
    }

    /// Explains why translation cannot start until the required languages are installed.
    static var translationStatusNeedsLanguages: String {
        Localization.string(
            "translation.status_needs_languages",
            table: "Generation",
            defaultValue: "Translation languages needed"
        )
    }

    /// Shows that the app is checking language availability.
    static var translationResourcesChecking: String {
        Localization.string(
            "translation.resources_checking",
            table: "Generation",
            defaultValue: "Checking…"
        )
    }

    /// Shows that the selected language resources are installed.
    static var translationResourcesReady: String {
        Localization.string(
            "translation.resources_ready",
            table: "Generation",
            defaultValue: "Installed"
        )
    }

    /// Marks a resource that the system cannot use.
    static var translationResourcesUnavailable: String {
        Localization.string(
            "translation.resources_unavailable",
            table: "Generation",
            defaultValue: "Unavailable"
        )
    }

    /// Shows a download without a reported percentage.
    static var translationResourceDownloading: String {
        Localization.string(
            "translation.resource_downloading",
            table: "Generation",
            defaultValue: "Downloading…"
        )
    }

    /// Reports an unsuccessful resource download.
    static var translationResourceFailed: String {
        Localization.string(
            "translation.resource_failed",
            table: "Generation",
            defaultValue: "Download failed"
        )
    }

    /// Downloads the language resource shown in a single row.
    static var translationDownloadResource: String {
        Localization.string(
            "translation.download_resource",
            table: "Generation",
            defaultValue: "Download"
        )
    }

    /// Retries a failed language resource download.
    static var translationRetryDownload: String {
        Localization.string(
            "translation.retry_download",
            table: "Generation",
            defaultValue: "Retry"
        )
    }

    /// Distinguishes identical row actions for VoiceOver.
    static func translationResourceAction(
        _ action: String,
        resource: String
    ) -> String {
        Localization.format(
            "translation.resource_action",
            table: "Generation",
            defaultValue: "%1$@, %2$@",
            arguments: [action, resource]
        )
    }

    /// Formats the percentage reported by the system's speech download.
    static func translationResourceProgress(
        percent: Int
    ) -> String {
        Localization.format(
            "translation.resource_progress",
            table: "Generation",
            defaultValue: "Downloading %@",
            arguments: [(Double(percent) / 100).formatted(.percent.locale(Localization.locale))]
        )
    }

    /// Starts listening and translating with the current settings.
    static var translationStart: String {
        Localization.string(
            "translation.start",
            table: "Generation",
            defaultValue: "Start Translation"
        )
    }

    /// Stops listening and clears subtitles.
    static var translationStop: String {
        Localization.string(
            "translation.stop",
            table: "Generation",
            defaultValue: "Stop Translation"
        )
    }


    /// Opens the audio and video synchronization settings card.
    static var audioVideoAdjustments: String {
        Localization.string(
            "controls.audio_video_adjustments",
            table: "Generation",
            defaultValue: "Audio & Video"
        )
    }

    /// Names the generated-audio gain control.
    static var virtualMicrophoneVolume: String {
        Localization.string(
            "audio.virtual_microphone_volume",
            table: "Generation",
            defaultValue: "Virtual microphone volume"
        )
    }

    /// Formats the complete output volume including its percent sign.
    static func volumePercentage(
        value: Int
    ) -> String {
        Localization.format(
            "audio.volume_percentage",
            table: "Generation",
            defaultValue: "%lld%%",
            arguments: [Int64(value)]
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var adjustmentsClose: String {
        Localization.string(
            "sync.close",
            table: "Generation",
            defaultValue: "Close audio and video adjustments"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var automaticSync: String {
        Localization.string(
            "sync.automatic_title",
            table: "Generation",
            defaultValue: "Automatic A/V Sync"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var syncEnabled: String {
        Localization.string(
            "sync.enabled",
            table: "Generation",
            defaultValue: "Enabled"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var automaticSyncDescription: String {
        Localization.string(
            "sync.automatic_description",
            table: "Generation",
            defaultValue: "Automatically align audio with generated video"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var manualSyncOffset: String {
        Localization.string(
            "sync.manual_title",
            table: "Generation",
            defaultValue: "Manual Sync Offset"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var manualSyncDescription: String {
        Localization.string(
            "sync.manual_description",
            table: "Generation",
            defaultValue: "Fine-tune the automatic synchronization"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var audioEarlier: String {
        Localization.string(
            "sync.audio_earlier",
            table: "Generation",
            defaultValue: "Audio earlier"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var audioLater: String {
        Localization.string(
            "sync.audio_later",
            table: "Generation",
            defaultValue: "Audio later"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var syncOffsetValue: String {
        Localization.string(
            "sync.offset_value",
            table: "Generation",
            defaultValue: "Offset"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var syncReset: String {
        Localization.string(
            "sync.reset",
            table: "Generation",
            defaultValue: "Reset"
        )
    }

    /// Localized copy for the audio synchronization settings card.
    static var syncRealtimeHint: String {
        Localization.string(
            "sync.realtime_hint",
            table: "Generation",
            defaultValue: "Adjustments apply to meeting output"
        )
    }

    /// Formats the complete manual offset value with its millisecond unit.
    static func syncOffsetMilliseconds(
        value: Int
    ) -> String {
        Localization.format(
            "sync.offset_milliseconds",
            table: "Generation",
            defaultValue: "%lld ms",
            arguments: [Int64(value)]
        )
    }

    /// The heading and accessibility label of the physical microphone input meter.
    static var inputLevel: String {
        Localization.string(
            "controls.input_level",
            table: "Generation",
            defaultValue: "Input Level"
        )
    }

    /// Explains how to check the selected microphone's input activity.
    static var inputLevelHelp: String {
        Localization.string(
            "controls.input_level_help",
            table: "Generation",
            defaultValue: "Speak into your microphone to check the input."
        )
    }

    /// The volume of generated audio played on the local machine.
    static var monitoringVolume: String {
        Localization.string(
            "controls.monitoring_volume",
            table: "Generation",
            defaultValue: "Monitoring Volume"
        )
    }

    /// Explains the user-visible separation between local monitoring and virtual microphone output.
    static var monitoringVolumeDescription: String {
        Localization.string(
            "controls.monitoring_volume_description",
            table: "Generation",
            defaultValue: "Only affects local playback; virtual microphone output is unchanged."
        )
    }

    /// Collapses the controls without changing the active beauty effect.
    static var beautyClose: String {
        Localization.string(
            "beauty.close",
            table: "Generation",
            defaultValue: "Hide beauty controls"
        )
    }

    /// Expands the controls for the active beauty effect.
    static var beautyShow: String {
        Localization.string(
            "beauty.show",
            table: "Generation",
            defaultValue: "Show beauty controls"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beauty: String {
        Localization.string(
            "controls.beauty",
            table: "Generation",
            defaultValue: "Beauty"
        )
    }

    /// Titles the beauty controls displayed over the generated result.
    static var beautyPanelTitle: String {
        Localization.string(
            "beauty.panel_title",
            table: "Generation",
            defaultValue: "Beauty Controls"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautyDescription: String {
        Localization.string(
            "beauty.description",
            table: "Generation",
            defaultValue: "Applies to generated results"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautySmoothness: String {
        Localization.string(
            "beauty.smoothness",
            table: "Generation",
            defaultValue: "Smoothing"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautyLightening: String {
        Localization.string(
            "beauty.lightening",
            table: "Generation",
            defaultValue: "Brightening"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautySharpness: String {
        Localization.string(
            "beauty.sharpness",
            table: "Generation",
            defaultValue: "Sharpening"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautyRedness: String {
        Localization.string(
            "beauty.redness",
            table: "Generation",
            defaultValue: "Rosiness"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautyReset: String {
        Localization.string(
            "beauty.reset",
            table: "Generation",
            defaultValue: "Reset to default"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautyApplying: String {
        Localization.string(
            "beauty.applying",
            table: "Generation",
            defaultValue: "Applying…"
        )
    }

    /// Result beauty control or recoverable effect status.
    static var beautyUnavailable: String {
        Localization.string(
            "beauty.unavailable",
            table: "Generation",
            defaultValue: "Beauty is unavailable and has been turned off. Generation will continue."
        )
    }

    /// Displayed text in Modules/FNGeneration/GenerationRepository.swift.
    static var errorThePreviousSessionIsStillStoppingPleaseTryAgain: String {
        Localization.string(
            "error.the_previous_session_is_still_stopping_please_try_again",
            table: "Generation",
            defaultValue: "The previous session is still stopping. Please try again in a moment."
        )
    }

    /// Displayed text in Modules/FNGeneration/GenerationRepository.swift.
    static var errorConnectAPhysicalCameraAndSelectItFromThe: String {
        Localization.string(
            "error.connect_a_physical_camera_and_select_it_from_the",
            table: "Generation",
            defaultValue: "Connect a physical camera and select it from the camera list."
        )
    }

    /// Displayed text in Modules/FNGeneration/GenerationRepository.swift.
    static var errorUnableToDecodeReferenceImagePleaseChooseASupported: String {
        Localization.string(
            "error.unable_to_decode_reference_image_please_choose_a_supported",
            table: "Generation",
            defaultValue: "Unable to decode reference image; please choose a supported image file"
        )
    }

    /// Prompts the user to choose a different image after a safety rejection.
    static var errorReferenceImageRejected: String {
        Localization.string(
            "error.reference_image_rejected",
            table: "Generation",
            defaultValue: "This reference image did not pass the safety check. Choose a different image."
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/Model/GenerationMode.swift.
    static var modeCharacterSwap: String {
        Localization.string(
            "mode.character_swap",
            table: "Generation",
            defaultValue: "Character Swap"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/Model/GenerationMode.swift.
    static var modeVirtualTryOn: String {
        Localization.string(
            "mode.virtual_try_on",
            table: "Generation",
            defaultValue: "Virtual Try-On"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/Model/GenerationMode.swift.
    static var modeStyleTransfer: String {
        Localization.string(
            "mode.style_transfer",
            table: "Generation",
            defaultValue: "Style Transfer"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/Model/GenerationMode.swift.
    static var modeFreePrompt: String {
        Localization.string(
            "mode.free_prompt",
            table: "Generation",
            defaultValue: "Free Prompt"
        )
    }

    /// The mode for adding a subject to the live scene.
    static var modeSummon: String {
        Localization.string(
            "mode.summon",
            table: "Generation",
            defaultValue: "Virtual Summon"
        )
    }

    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxLittleDog: String {
        Localization.string(
            "preset.dimx_little_dog",
            table: "Generation",
            defaultValue: "Little Dog"
        )
    }

    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxLittleMouse: String {
        Localization.string(
            "preset.dimx_little_mouse",
            table: "Generation",
            defaultValue: "Little Mouse"
        )
    }

    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxPenguinPlushie: String {
        Localization.string(
            "preset.dimx_penguin_plushie",
            table: "Generation",
            defaultValue: "Penguin Doll"
        )
    }

    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxFluffyBunny: String {
        Localization.string(
            "preset.dimx_fluffy_bunny",
            table: "Generation",
            defaultValue: "Little Rabbit"
        )
    }

    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxCreamKitten: String {
        Localization.string(
            "preset.dimx_cream_kitten",
            table: "Generation",
            defaultValue: "Cream-White Bunny"
        )
    }



    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxCowPlushie: String {
        Localization.string(
            "preset.dimx_cow_plushie",
            table: "Generation",
            defaultValue: "Cow Doll"
        )
    }

    /// The localized name of a Playground X2.1 summon preset.
    static var presetDimxHelloKitty: String {
        Localization.string(
            "preset.dimx_hello_kitty",
            table: "Generation",
            defaultValue: "Hello Kitty"
        )
    }



    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxCandyGirl: String {
        Localization.string(
            "preset.charx_candy_girl",
            table: "Generation",
            defaultValue: "Candy Girl"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxCuteGirl: String {
        Localization.string(
            "preset.charx_cute_girl",
            table: "Generation",
            defaultValue: "Cute Girl"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxSuitedGuy: String {
        Localization.string(
            "preset.charx_suited_guy",
            table: "Generation",
            defaultValue: "Suited Guy"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxShortHairedCoolGirl: String {
        Localization.string(
            "preset.charx_short_haired_cool_girl",
            table: "Generation",
            defaultValue: "Short-Haired Cool Girl"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxDreamyGirl: String {
        Localization.string(
            "preset.charx_dreamy_girl",
            table: "Generation",
            defaultValue: "Dreamy Girl"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxAnimeGirl: String {
        Localization.string(
            "preset.charx_anime_girl",
            table: "Generation",
            defaultValue: "Anime Girl"
        )
    }













    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxCorporateCow: String {
        Localization.string(
            "preset.charx_corporate_cow",
            table: "Generation",
            defaultValue: "Chosen Workhorse"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxMechaGirl: String {
        Localization.string(
            "preset.charx_mecha_girl",
            table: "Generation",
            defaultValue: "Mecha Girl"
        )
    }



    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxHumanoidRobot: String {
        Localization.string(
            "preset.charx_humanoid_robot",
            table: "Generation",
            defaultValue: "Humanoid Robot"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxSpecialOps: String {
        Localization.string(
            "preset.charx_special_ops",
            table: "Generation",
            defaultValue: "Special Forces Soldier"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetCharxCuteHamster: String {
        Localization.string(
            "preset.charx_cute_hamster",
            table: "Generation",
            defaultValue: "Adorable Hamster"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxPinkAcademy: String {
        Localization.string(
            "preset.clothx_pink_academy",
            table: "Generation",
            defaultValue: "Pink Preppy Outfit"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxBlackCollarAcademy: String {
        Localization.string(
            "preset.clothx_black_collar_academy",
            table: "Generation",
            defaultValue: "Black-Collared Preppy Outfit"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxMonochromeVanguard: String {
        Localization.string(
            "preset.clothx_monochrome_vanguard",
            table: "Generation",
            defaultValue: "Black-and-White Avant-Garde Outfit"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxVintageBrown: String {
        Localization.string(
            "preset.clothx_vintage_brown",
            table: "Generation",
            defaultValue: "Brown Artsy Outfit"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxSilverFantasyRobe: String {
        Localization.string(
            "preset.clothx_silver_fantasy_robe",
            table: "Generation",
            defaultValue: "Silver-White Xianxia Robe"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxTopReplacement: String {
        Localization.string(
            "preset.clothx_top_replacement",
            table: "Generation",
            defaultValue: "Top Replacement"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxTopReplacement2: String {
        Localization.string(
            "preset.clothx_top_replacement_2",
            table: "Generation",
            defaultValue: "Top Replacement"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxBottomsReplacement2: String {
        Localization.string(
            "preset.clothx_bottoms_replacement_2",
            table: "Generation",
            defaultValue: "Bottoms Replacement"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxBottomsReplacement: String {
        Localization.string(
            "preset.clothx_bottoms_replacement",
            table: "Generation",
            defaultValue: "Bottoms Replacement"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxNavySailorOutfit: String {
        Localization.string(
            "preset.clothx_navy_sailor_outfit",
            table: "Generation",
            defaultValue: "Navy Sailor Outfit"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxBaseballCap: String {
        Localization.string(
            "preset.clothx_baseball_cap",
            table: "Generation",
            defaultValue: "Baseball Cap"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetClothxSunglasses: String {
        Localization.string(
            "preset.clothx_sunglasses",
            table: "Generation",
            defaultValue: "Sunglasses"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexAmericanCartoon: String {
        Localization.string(
            "preset.vibex_american_cartoon",
            table: "Generation",
            defaultValue: "Calf on Grass"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexPhotorealisticPortrait: String {
        Localization.string(
            "preset.vibex_photorealistic_portrait",
            table: "Generation",
            defaultValue: "Photorealistic Portrait"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexHellMeme: String {
        Localization.string(
            "preset.vibex_hell_meme",
            table: "Generation",
            defaultValue: "Dark Humor Meme"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexSentaiTokusatsu: String {
        Localization.string(
            "preset.vibex_sentai_tokusatsu",
            table: "Generation",
            defaultValue: "Sentai Tokusatsu"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexRealisticAnimals: String {
        Localization.string(
            "preset.vibex_realistic_animals",
            table: "Generation",
            defaultValue: "Photorealistic Animals"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibex3dCartoon: String {
        Localization.string(
            "preset.vibex_3d_cartoon",
            table: "Generation",
            defaultValue: "3D Cartoon"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexDesignerToy: String {
        Localization.string(
            "preset.vibex_designer_toy",
            table: "Generation",
            defaultValue: "Designer Toy Figurines"
        )
    }

    /// The localized name of a Playground X2.1 reference image.
    static var presetVibexSurrealism: String {
        Localization.string(
            "preset.vibex_surrealism",
            table: "Generation",
            defaultValue: "Surrealism"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationReferenceButton.swift.
    static var controlsUploadYourOwnReferenceImage: String {
        Localization.string(
            "controls.upload_your_own_reference_image",
            table: "Generation",
            defaultValue: "Upload your own reference image"
        )
    }

    /// Describes the reference button while the selected image is being uploaded and checked.
    static var controlsReferenceImageUploading: String {
        Localization.string(
            "controls.reference_image_uploading",
            table: "Generation",
            defaultValue: "Uploading and checking reference image…"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationReferenceButton.swift.
    static var controlsUploadReferenceImage: String {
        Localization.string(
            "controls.upload_reference_image",
            table: "Generation",
            defaultValue: "Upload reference image"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationReferenceButton.swift.
    static var selected: String {
        Localization.string(
            "state.selected",
            table: "Common",
            defaultValue: "Selected"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationReferenceButton.swift.
    static var controlsUpload: String {
        Localization.string(
            "controls.upload",
            table: "Generation",
            defaultValue: "Upload"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationReferenceButton.swift.
    static var retry: String {
        Localization.string(
            "action.retry",
            table: "Common",
            defaultValue: "Retry"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsShowStatistics: String {
        Localization.string(
            "controls.show_statistics",
            table: "Generation",
            defaultValue: "Show statistics"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsAdjustRemotePlaybackVolume: String {
        Localization.string(
            "controls.adjust_remote_playback_volume",
            table: "Generation",
            defaultValue: "Adjust remote playback volume"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsRemoteVolume: String {
        Localization.string(
            "controls.remote_volume",
            table: "Generation",
            defaultValue: "Remote volume"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsFrameInterpolation: String {
        Localization.string(
            "controls.frame_interpolation",
            table: "Generation",
            defaultValue: "Frame interpolation"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsStopSession: String {
        Localization.string(
            "controls.stop_session",
            table: "Generation",
            defaultValue: "Stop Session"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsMuted: String {
        Localization.string(
            "controls.muted",
            table: "Generation",
            defaultValue: "Muted"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsStopping: String {
        Localization.string(
            "controls.stopping",
            table: "Generation",
            defaultValue: "Stopping…"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsHideStatisticsCollectionAndLoggingContinue: String {
        Localization.string(
            "controls.hide_statistics_collection_and_logging_continue",
            table: "Generation",
            defaultValue: "Hide statistics (collection and logging continue)"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var on: String {
        Localization.string(
            "state.on",
            table: "Common",
            defaultValue: "On"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var off: String {
        Localization.string(
            "state.off",
            table: "Common",
            defaultValue: "Off"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsSwitchingFrameInterpolation: String {
        Localization.string(
            "controls.switching_frame_interpolation",
            table: "Generation",
            defaultValue: "Switching frame interpolation…"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controls2FrameInterpolationIsOnClickToTurnOff: String {
        Localization.string(
            "controls.2_frame_interpolation_is_on_click_to_turn_off",
            table: "Generation",
            defaultValue: "2× frame interpolation is on. Click to turn off"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsFrameInterpolationIsOffClickToTurnOn: String {
        Localization.string(
            "controls.frame_interpolation_is_off_click_to_turn_on",
            table: "Generation",
            defaultValue: "Frame interpolation is off. Click to turn on"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationToolbarView.swift.
    static var controlsSwitching: String {
        Localization.string(
            "controls.switching",
            table: "Generation",
            defaultValue: "Switching"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsLocal: String {
        Localization.string(
            "controls.local",
            table: "Generation",
            defaultValue: "Preview"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsResult: String {
        Localization.string(
            "controls.result",
            table: "Generation",
            defaultValue: "AI Generation"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsDescribeHowYouWantTheVideoToChange: String {
        Localization.string(
            "controls.describe_how_you_want_the_video_to_change",
            table: "Generation",
            defaultValue: "Describe how you want the video to change"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsRemoveReference: String {
        Localization.string(
            "controls.remove_reference",
            table: "Generation",
            defaultValue: "Remove reference"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsSubmitPrompt: String {
        Localization.string(
            "controls.submit_prompt",
            table: "Generation",
            defaultValue: "Submit prompt"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsGenerating: String {
        Localization.string(
            "controls.generating",
            table: "Generation",
            defaultValue: "Generating…"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/View/GenerationWorkspaceView.swift.
    static var controlsWaitingForConnection: String {
        Localization.string(
            "controls.waiting_for_connection",
            table: "Generation",
            defaultValue: "Waiting for connection…"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsLaunchTiming: String {
        Localization.string(
            "statistics.launch_timing",
            table: "Generation",
            defaultValue: "Launch timing"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsSessionCreation: String {
        Localization.string(
            "statistics.session_creation",
            table: "Generation",
            defaultValue: "Session creation"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsTimeSpentCreatingTheServerSideGenerationSession: String {
        Localization.string(
            "statistics.time_spent_creating_the_server_side_generation_session",
            table: "Generation",
            defaultValue: "Time spent creating the server-side generation session"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsFromJoiningTheRTCChannelUntilTheConnectionSucceeds: String {
        Localization.string(
            "statistics.from_joining_the_rtc_channel_until_the_connection_succeeds",
            table: "Generation",
            defaultValue: "From joining the RTC channel until the connection succeeds"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsStreamPublication: String {
        Localization.string(
            "statistics.stream_publication",
            table: "Generation",
            defaultValue: "Stream publication"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsTimeSpentPublishingTheLocalMediaStreamToThe: String {
        Localization.string(
            "statistics.time_spent_publishing_the_local_media_stream_to_the",
            table: "Generation",
            defaultValue: "Time spent publishing the local media stream to the RTC channel"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsFirstFrameLatency: String {
        Localization.string(
            "statistics.first_frame_latency",
            table: "Generation",
            defaultValue: "First frame latency"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsFromGenerationSignalSubmissionToTheFirstDisplayReady: String {
        Localization.string(
            "statistics.from_generation_signal_submission_to_the_first_display_ready",
            table: "Generation",
            defaultValue: "From generation signal submission to the first display-ready result frame"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsTotalStartup: String {
        Localization.string(
            "statistics.total_startup",
            table: "Generation",
            defaultValue: "Total startup"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsFromStartingGenerationAfterCameraReadinessToTheFirst: String {
        Localization.string(
            "statistics.from_starting_generation_after_camera_readiness_to_the_first",
            table: "Generation",
            defaultValue:
                "From starting generation after camera readiness to the first display-ready result. Camera preparation is excluded; the total is measured directly, not added from stage durations."
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkVideoStatistics: String {
        Localization.string(
            "statistics.uplink_video_statistics",
            table: "Generation",
            defaultValue: "Uplink video statistics"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkResolution: String {
        Localization.string(
            "statistics.uplink_resolution",
            table: "Generation",
            defaultValue: "Uplink resolution"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkFrameRate: String {
        Localization.string(
            "statistics.uplink_frame_rate",
            table: "Generation",
            defaultValue: "Uplink frame rate"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkBitrate: String {
        Localization.string(
            "statistics.uplink_bitrate",
            table: "Generation",
            defaultValue: "Uplink bitrate"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkNetworkAndLatency: String {
        Localization.string(
            "statistics.uplink_network_and_latency",
            table: "Generation",
            defaultValue: "Uplink network and latency"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkPacketLoss: String {
        Localization.string(
            "statistics.uplink_packet_loss",
            table: "Generation",
            defaultValue: "Uplink packet loss"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsPacketLossFromThisSDKToTheRTCCloud: String {
        Localization.string(
            "statistics.packet_loss_from_this_sdk_to_the_rtc_cloud",
            table: "Generation",
            defaultValue: "Packet loss from this SDK to the RTC cloud, not local preview loss"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkNetworkQuality: String {
        Localization.string(
            "statistics.uplink_network_quality",
            table: "Generation",
            defaultValue: "Uplink network quality"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsUplinkRTT: String {
        Localization.string(
            "statistics.uplink_rtt",
            table: "Generation",
            defaultValue: "Uplink RTT"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsNotExposedByTheMacOSSDK: String {
        Localization.string(
            "statistics.not_exposed_by_the_macos_sdk",
            table: "Generation",
            defaultValue: "Not exposed by the macOS SDK"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkVideoStatistics: String {
        Localization.string(
            "statistics.downlink_video_statistics",
            table: "Generation",
            defaultValue: "Downlink video statistics"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkResolution: String {
        Localization.string(
            "statistics.downlink_resolution",
            table: "Generation",
            defaultValue: "Downlink resolution"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkFrameRate: String {
        Localization.string(
            "statistics.downlink_frame_rate",
            table: "Generation",
            defaultValue: "Downlink frame rate"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkBitrate: String {
        Localization.string(
            "statistics.downlink_bitrate",
            table: "Generation",
            defaultValue: "Downlink bitrate"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkNetworkAndLatency: String {
        Localization.string(
            "statistics.downlink_network_and_latency",
            table: "Generation",
            defaultValue: "Downlink network and latency"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsPlaybackBufferDelay: String {
        Localization.string(
            "statistics.playback_buffer_delay",
            table: "Generation",
            defaultValue: "Playback buffer delay"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkPacketLoss: String {
        Localization.string(
            "statistics.downlink_packet_loss",
            table: "Generation",
            defaultValue: "Downlink packet loss"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsDownlinkNetworkQuality: String {
        Localization.string(
            "statistics.downlink_network_quality",
            table: "Generation",
            defaultValue: "Downlink network quality"
        )
    }

    /// Displayed text in Modules/FNGeneration/MVVM/ViewModel/GenerationStatisticsViewModel.swift.
    static var statisticsVeryBad: String {
        Localization.string(
            "statistics.very_bad",
            table: "Generation",
            defaultValue: "Very bad"
        )
    }

    /// Display label for a diagnostic metric; the metric ID remains stable.
    static var statisticsRTCConnection: String {
        Localization.string(
            "statistics.rtc_connection",
            table: "Generation",
            defaultValue: "RTC connection"
        )
    }

    /// Display label for a diagnostic metric; the metric ID remains stable.
    static var statisticsRTTCloud: String {
        Localization.string(
            "statistics.rtt_cloud",
            table: "Generation",
            defaultValue: "RTT (cloud)"
        )
    }

    /// Display label for a diagnostic metric; the metric ID remains stable.
    static var statisticsE2ERTCEstimate: String {
        Localization.string(
            "statistics.e2e_rtc_estimate",
            table: "Generation",
            defaultValue: "E2E (RTC estimate)"
        )
    }

    /// Generation control state or interpolation label.
    static var controls2x: String {
        Localization.string(
            "controls.2x",
            table: "Generation",
            defaultValue: "2x"
        )
    }

    /// Complete message; preserve all format placeholders.
    static func outputFailed(
        message: String
    ) -> String {
        Localization.format(
            "message.virtual_camera_output_failed_error_localizeddescription",
            table: "Generation",
            defaultValue: "Virtual camera output failed: %@",
            arguments: [message]
        )
    }

    /// Localizes metric labels while keeping their existing identity values unchanged.
    static func statisticsTitle(
        _ id: String
    ) -> String {
        switch id {
        case "Launch timing": statisticsLaunchTiming
        case "Session creation": statisticsSessionCreation
        case "RTC connection": statisticsRTCConnection
        case "Stream publication": statisticsStreamPublication
        case "First frame latency": statisticsFirstFrameLatency
        case "Total startup": statisticsTotalStartup
        case "Uplink video statistics": statisticsUplinkVideoStatistics
        case "Uplink resolution": statisticsUplinkResolution
        case "Uplink frame rate": statisticsUplinkFrameRate
        case "Uplink bitrate": statisticsUplinkBitrate
        case "Uplink network and latency": statisticsUplinkNetworkAndLatency
        case "Uplink packet loss": statisticsUplinkPacketLoss
        case "Uplink network quality": statisticsUplinkNetworkQuality
        case "Uplink RTT": statisticsUplinkRTT
        case "Downlink video statistics": statisticsDownlinkVideoStatistics
        case "Downlink resolution": statisticsDownlinkResolution
        case "Downlink frame rate": statisticsDownlinkFrameRate
        case "Downlink bitrate": statisticsDownlinkBitrate
        case "Downlink network and latency": statisticsDownlinkNetworkAndLatency
        case "Playback buffer delay": statisticsPlaybackBufferDelay
        case "Downlink packet loss": statisticsDownlinkPacketLoss
        case "Downlink network quality": statisticsDownlinkNetworkQuality
        case "RTT (cloud)": statisticsRTTCloud
        case "E2E (RTC estimate)": statisticsE2ERTCEstimate
        default: id
        }
    }
    /// Complete display message; preserve the format placeholders.
    static func retryUpload(
        message: String
    ) -> String {
        Localization.format(
            "reference.retry_error",
            table: "Generation",
            defaultValue: "%@ — Click to retry",
            arguments: [message]
        )
    }

    /// Complete display message; preserve the format placeholders.
    static func percentage(
        value: Int
    ) -> String {
        Localization.format(
            "value.percentage",
            table: "Generation",
            defaultValue: "%lld%%",
            arguments: [Int64(value)]
        )
    }

    /// Complete display message; preserve the format placeholders.
    static func milliseconds(
        value: Double
    ) -> String {
        Localization.format(
            "statistics.milliseconds",
            table: "Generation",
            defaultValue: "%.1f ms",
            arguments: [value]
        )
    }

    /// Complete display message; preserve the format placeholders.
    static func metric(
        value: Int,
        unit: String
    ) -> String {
        Localization.format(
            "statistics.metric",
            table: "Generation",
            defaultValue: "%1$lld %2$@",
            arguments: [Int64(value), unit]
        )
    }

    /// Complete display message; preserve the format placeholders.
    static func resolution(
        width: Int,
        height: Int
    ) -> String {
        Localization.format(
            "statistics.resolution",
            table: "Generation",
            defaultValue: "%1$lld × %2$lld",
            arguments: [Int64(width), Int64(height)]
        )
    }

    /// Localized SDK network-quality display value; the SDK enum is unchanged.
    static var qualityUnknown: String {
        Localization.string("statistics.qualityUnknown", table: "Generation", defaultValue: "Unknown")
    }

    /// Localized SDK network-quality display value; the SDK enum is unchanged.
    static var qualityExcellent: String {
        Localization.string("statistics.qualityExcellent", table: "Generation", defaultValue: "Excellent")
    }

    /// Localized SDK network-quality display value; the SDK enum is unchanged.
    static var qualityGood: String {
        Localization.string("statistics.qualityGood", table: "Generation", defaultValue: "Good")
    }

    /// Localized SDK network-quality display value; the SDK enum is unchanged.
    static var qualityPoor: String {
        Localization.string("statistics.qualityPoor", table: "Generation", defaultValue: "Poor")
    }

    /// Localized SDK network-quality display value; the SDK enum is unchanged.
    static var qualityBad: String {
        Localization.string("statistics.qualityBad", table: "Generation", defaultValue: "Bad")
    }

    /// Localized SDK network-quality display value; the SDK enum is unchanged.
    static var qualityDown: String {
        Localization.string("statistics.qualityDown", table: "Generation", defaultValue: "Down")
    }

}

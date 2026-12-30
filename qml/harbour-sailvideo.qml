/*
    Copyright (C) 2026 edp17 and chatGPT

    This file is part of harbour-sailvideo.

    The harbour-sailvideo is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    The harbour-sailvideo is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with the harbour-sailvideo. If not, see <http://www.gnu.org/licenses/>.
*/
import QtQuick 2.0
import QtMultimedia 5.0
import Sailfish.Silica 1.0
import Nemo.KeepAlive 1.2

import "pages"

ApplicationWindow {
    id: appWindow

    property alias player: mediaPlayer
    property string currentMediaUrl: ""
    property string currentPlaybackUrl: ""
    property string currentMediaTitle: ""
    property string playbackError: ""
    property string playbackStatus: ""
    property int pendingResumePosition: 0
    property bool pendingResumeSeek: false
    property int pendingResumeAttempts: 0
    property double pendingResumeLastAttemptMs: 0
    property int lastKnownPosition: 0
    property bool playerSuspended: false
    property bool currentUsesStreamBridge: false
    property string currentSourceKind: ""
    property string currentSmbHost: ""
    property int currentSmbPort: 445
    property string currentSmbShare: ""
    property string currentSmbPath: ""
    property string currentSmbDomain: ""
    property string currentSmbUsername: ""
    property string currentSmbPassword: ""
    property bool currentSmbGuest: true
    property var currentSmbSize: 0
    property bool playbackCompleted: false
    property bool hasMedia: currentMediaUrl.length > 0
    property var playbackQueue: []
    property int playbackQueueIndex: -1
    property bool hasPreviousVideo: playbackQueueIndex > 0
    property bool hasNextVideo: playbackQueueIndex >= 0 && playbackQueueIndex < playbackQueue.length - 1
    property var pictureQueue: []
    property int pictureQueueIndex: -1
    property bool hasPreviousPicture: pictureQueueIndex > 0
    property bool hasNextPicture: pictureQueueIndex >= 0 && pictureQueueIndex < pictureQueue.length - 1

    // Unified SMB folder media queue. The specialised video/picture queues
    // remain useful for video-only playback and picture-only slideshows, while
    // this queue lets Cast previous/next move naturally through mixed folders.
    property var folderMediaQueue: []
    property int folderMediaQueueIndex: -1
    property bool hasPreviousFolderMedia: folderMediaQueueIndex > 0
    property bool hasNextFolderMedia: folderMediaQueueIndex >= 0
                                      && folderMediaQueueIndex < folderMediaQueue.length - 1
    property bool castFolderNavigationActive: castMode
                                              && folderMediaQueueIndex >= 0
                                              && folderMediaQueue.length > 0
    property bool hasPreviousVideoControl: castFolderNavigationActive
                                           && videoCastActive
                                           ? hasPreviousFolderMedia
                                           : hasPreviousVideo
    property bool hasNextVideoControl: castFolderNavigationActive
                                       && videoCastActive
                                       ? hasNextFolderMedia
                                       : hasNextVideo
    property bool hasPreviousPictureControl: castFolderNavigationActive
                                             && castActivePicture
                                             ? hasPreviousFolderMedia
                                             : hasPreviousPicture
    property bool hasNextPictureControl: castFolderNavigationActive
                                         && castActivePicture
                                         ? hasNextFolderMedia
                                         : hasNextPicture
    property bool castPictureSlideshowRunning: false
    property bool castUnsupportedVideoVisible: false
    property string castUnsupportedVideoTitle: ""
    property string castUnsupportedVideoMessage: ""
    property bool remoteQueueSwitch: false
    property bool keepCastControlPageDuringQueueSwitch: false

    property string currentPictureTitle: ""
    property string currentPictureSource: ""
    property string currentPictureKind: ""
    property string currentPictureSmbHost: ""
    property int currentPictureSmbPort: 445
    property string currentPictureSmbShare: ""
    property string currentPictureSmbPath: ""
    property string currentPictureSmbDomain: ""
    property string currentPictureSmbUsername: ""
    property string currentPictureSmbPassword: ""
    property bool currentPictureSmbGuest: true
    property var currentPictureSmbSize: 0
    property real videoDimming: 0.0
    property int playbackVolumePercent: 30
    property int localVolumeReapplyAttempts: 0
    property string pendingNetworkSourceUrl: ""
    property string pendingNetworkTitle: ""
    property int pendingNetworkResumePosition: 0
    property var urlDownloadCacheObject: null
    property string adjustmentStatus: ""
    property bool userSeekPending: false

    // Sailfish QtMultimedia/GStreamer can deadlock when avidemux receives a
    // flushing seek while its playback tasks are still running.  For local
    // AVI playback, pause first, allow the pipeline to settle, then seek and
    // resume only after the new position is observed.
    property bool aviLocalSeekPending: false
    property string aviLocalSeekPhase: ""
    property int aviLocalSeekTarget: 0
    property bool aviLocalSeekResume: false
    property bool aviLocalSeekIsResume: false

    // Chromecast sender state. castRequested remains true while a Cast transfer
    // is being established, before the TLS session reports connected.
    property bool castRequested: false
    property bool castResumeLocalAfterDisconnect: false
    property bool castDisconnectOnly: false
    property bool castRejoinPending: false
    // What the user came to the Cast page intending to send.
    property string castTargetKind: "video"

    // What the receiver is actually showing. During initial connection there
    // is no receiver media status yet, so use the requested kind as fallback.
    // During picture <-> video replacement, keep the old confirmed type until
    // Chromecast acknowledges the new media.
    property bool castActivePicture: castMode
                                     && (castManager.mediaInfoKnown
                                         ? castManager.imageMedia
                                         : castTargetKind === "picture")
    property bool videoCastActive: castMode && !castActivePicture

    property int castReturnPosition: 0
    property int castEstimatedPosition: 0
    property bool castUsesLanBridge: false
    property string castLastDeviceName: ""
    property string castLastHost: ""
    property int castLastPort: 8009

    // AVI Cast preparation is asynchronous. Compatible H.264/AAC/MP3
    // tracks are remuxed losslessly; other decodable AVI streams can fall back
    // to VP8/Vorbis WebM transcoding before the receiver LOAD.
    property bool aviCastPending: false
    property string aviCastPendingMode: ""
    property string aviCastPendingSourceKey: ""
    property string aviCastPendingMediaUrl: ""
    property string aviCastPendingDeviceName: ""
    property string aviCastPendingHost: ""
    property int aviCastPendingPort: 8009
    property int aviCastPendingPosition: 0
    property bool aviCastResumeLocalOnFailure: false
    property bool aviCastTranscoding: false
    property bool castCompatibilityTranscodePending: false
    property bool aviCastStreamingStarted: false
    property bool aviCastProgressiveSession: false
    property string aviCastGrowingFileUrl: ""
    property string aviCastRetiredGrowingFileUrl: ""
    property int aviCastTimelineOffset: 0
    property int aviCastSeekGeneration: 0
    property int aviCastQueuedSeekTarget: -1
    property string aviCastQueuedSeekKey: ""
    property string aviCastQueuedSeekMediaUrl: ""

    property bool castMode: castRequested
                            || castManager.connected
                            || castManager.casting
                            || castManager.disconnecting


    allowedOrientations: Orientation.All

    function integerSetting(name, fallback, minimum, maximum) {
        try {
            var value = appSettings ? appSettings[name] : undefined
            if (value === undefined || value === null || isNaN(value)) {
                return fallback
            }
            value = Math.round(value)
            if (value < minimum || value > maximum) {
                return fallback
            }
            return value
        } catch (ignoredSettingError) {
            return fallback
        }
    }

    function defaultVolumePercent() {
        return integerSetting("defaultVolumePercent", 30, 0, 100)
    }

    function defaultBrightnessPercent() {
        return integerSetting("defaultBrightnessPercent", 50, 20, 100)
    }

    function bindUrlDownloadCache() {
        try {
            if (typeof urlDownloadCache !== "undefined" && urlDownloadCache) {
                urlDownloadCacheObject = urlDownloadCache
            } else {
                urlDownloadCacheObject = null
            }
        } catch (ignoredUrlCacheError) {
            urlDownloadCacheObject = null
        }
    }

    function hasUrlDownloadCache() {
        return urlDownloadCacheObject !== null
                && urlDownloadCacheObject !== undefined
                && typeof urlDownloadCacheObject.prepare === "function"
    }

    DisplayBlanking {
        preventBlanking: appSettings.keepDisplayOn
                         && mediaPlayer.playbackState === MediaPlayer.PlayingState
                         && !appWindow.playerSuspended
    }

    // A bridged Cast session depends on this process continuing to service
    // the LAN HTTP socket (and, for NAS media, the SMB worker) after the phone
    // display blanks. DisplayBlanking only keeps the screen on; it does not
    // prevent device suspend. Keep direct HTTP/HTTPS Cast independent so the
    // phone may still suspend when Chromecast no longer needs SailVideo.
    KeepAlive {
        enabled: appWindow.castUsesLanBridge && appWindow.castMode
    }

    function twoDigits(value) {
        return value < 10 ? "0" + value : value
    }

    function formatTime(milliseconds) {
        if (!milliseconds || milliseconds < 0) {
            return "00:00"
        }

        var totalSeconds = Math.floor(milliseconds / 1000)
        var hours = Math.floor(totalSeconds / 3600)
        var minutes = Math.floor((totalSeconds % 3600) / 60)
        var seconds = totalSeconds % 60

        if (hours > 0) {
            return hours + ":" + twoDigits(minutes) + ":" + twoDigits(seconds)
        }

        return twoDigits(minutes) + ":" + twoDigits(seconds)
    }

    function skipMilliseconds() {
        return Math.max(1, appSettings.skipSeconds) * 1000
    }

    function fillModeShortLabel() {
        if (appSettings.videoFillMode === "crop") {
            return qsTr("Crop")
        }
        if (appSettings.videoFillMode === "stretch") {
            return qsTr("Stretch")
        }
        return qsTr("Fit")
    }

    function cycleVideoFillMode() {
        if (appSettings.videoFillMode === "fit") {
            appSettings.videoFillMode = "crop"
        } else if (appSettings.videoFillMode === "crop") {
            appSettings.videoFillMode = "stretch"
        } else {
            appSettings.videoFillMode = "fit"
        }
        showAdjustmentStatus(qsTr("Scaling: %1").arg(fillModeShortLabel()))
    }

    function showAdjustmentStatus(message) {
        adjustmentStatus = message || ""
        if (adjustmentStatus.length > 0) {
            adjustmentStatusTimer.restart()
        }
    }

    function volumePercent() {
        if (videoCastActive) {
            return castManager.volumePercent
        }
        return playbackVolumePercent
    }

    function applyLocalPlaybackVolume() {
        if (videoCastActive) {
            return
        }

        var bounded = Math.max(0, Math.min(100, Math.round(playbackVolumePercent)))
        var mute = bounded <= 0

        // Application/player level only. Never write @DEFAULT_SINK@ here: the
        // Sailfish system media volume must remain the master level and must be
        // able to keep SailVideo silent at system volume 0%.
        mediaPlayer.muted = mute
        mediaPlayer.volume = mute ? 0.0 : bounded / 100.0
    }

    function scheduleLocalVolumeReapply() {
        if (videoCastActive) {
            localVolumeReapplyTimer.stop()
            return
        }

        localVolumeReapplyAttempts = 0
        applyLocalPlaybackVolume()
        localVolumeReapplyTimer.restart()
    }

    function setVolumePercent(value) {
        var bounded = Math.max(0, Math.min(100, Math.round(value)))

        if (videoCastActive) {
            if (castManager.connected) {
                castManager.setVolumePercent(bounded)
                showAdjustmentStatus(qsTr("Cast volume: %1%").arg(bounded))
            } else {
                showAdjustmentStatus(qsTr("Chromecast is connecting"))
            }
            return
        }

        playbackVolumePercent = bounded
        applyLocalPlaybackVolume()
        showAdjustmentStatus(qsTr("Media volume: %1%").arg(bounded))
    }

    function adjustVolume(deltaPercent) {
        setVolumePercent(volumePercent() + deltaPercent)
    }

    function castReplacementVolumePercent() {
        if (castManager.connected && castManager.volumeKnown) {
            return castManager.volumePercent
        }

        console.log("SailVideo Cast: receiver volume not known yet; "
                    + "using local playback volume " + playbackVolumePercent)
        return playbackVolumePercent
    }

    function brightnessPercent() {
        return Math.round((1.0 - videoDimming) * 100)
    }

    function setBrightnessPercent(value) {
        var bounded = Math.max(20, Math.min(100, Math.round(value)))
        videoDimming = (100 - bounded) / 100.0
        showAdjustmentStatus(qsTr("Video brightness: %1%").arg(bounded))
    }

    function adjustVideoBrightness(deltaPercent) {
        setBrightnessPercent(brightnessPercent() + deltaPercent)
    }

    function resetPlaybackAdjustmentsForNewVideo() {
        setVolumePercent(defaultVolumePercent())
        setBrightnessPercent(defaultBrightnessPercent())
        adjustmentStatus = ""
        adjustmentStatusTimer.stop()
    }

    function formatBytes(bytes) {
        if (!bytes || bytes <= 0) {
            return ""
        }
        if (bytes >= 1024 * 1024 * 1024) {
            return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GB"
        }
        if (bytes >= 1024 * 1024) {
            return (bytes / (1024 * 1024)).toFixed(1) + " MB"
        }
        if (bytes >= 1024) {
            return Math.round(bytes / 1024) + " KB"
        }
        return bytes + " B"
    }

    function reportedCastPlaybackPosition() {
        var remotePosition = Math.max(0, castManager.position)
        if (isAviVideo(currentMediaTitle, currentMediaUrl)) {
            return Math.max(0, aviCastTimelineOffset + remotePosition)
        }
        return remotePosition
    }

    function playbackPosition() {
        if (videoCastActive) {
            return Math.max(0, castEstimatedPosition)
        }
        return Math.max(0, mediaPlayer.position)
    }

    function playbackDuration() {
        if (videoCastActive
                && isAviVideo(currentMediaTitle, currentMediaUrl)
                && mediaPlayer.duration > 0) {
            return Math.max(0, mediaPlayer.duration)
        }
        if (videoCastActive && castManager.duration > 0) {
            return castManager.duration
        }
        return Math.max(0, mediaPlayer.duration)
    }

    function playbackIsPlaying() {
        if (videoCastActive) {
            return castManager.playing
        }
        return mediaPlayer.playbackState === MediaPlayer.PlayingState
    }

    function togglePlayback() {
        if (videoCastActive) {
            if (castManager.mediaStopped) {
                // A completed transcoded AVI may have used a short prepared
                // fragment whose cache is released at natural EOS. Rebuild
                // from the beginning instead of reloading that stale URL.
                if (playbackCompleted
                        && isAviVideo(currentMediaTitle, currentMediaUrl)) {
                    playbackCompleted = false
                    lastKnownPosition = 0
                    playbackHistory.updatePosition(currentMediaUrl,
                                                   playbackDuration(),
                                                   0)
                    castCurrentVideoToConnectedDevice(0)
                } else {
                    castManager.continueMedia()
                }
            } else if (castManager.playing) {
                castManager.pause()
            } else {
                castManager.play()
            }
            return
        }

        if (mediaPlayer.playbackState === MediaPlayer.PlayingState) {
            mediaPlayer.pause()
        } else if (playerSuspended) {
            resumeCurrentMedia()
        } else {
            mediaPlayer.play()
        }
    }

    function prepareCastTarget(kind) {
        castTargetKind = kind === "picture" ? "picture" : "video"
        if (castDeviceModel.count === 0 && !castDeviceModel.discovering) {
            castDeviceModel.startDiscovery()
        }
    }

    function openCastDevices() {
        if (hasMedia) {
            prepareCastTarget("video")
        }
    }

    function openCastDevicesForPicture() {
        if (currentPictureSource && currentPictureSource.length > 0) {
            prepareCastTarget("picture")
        }
    }

    function valueEndsWithIgnoreCase(value, suffix) {
        var text = cleanedValue(value).toLowerCase()
        var ending = cleanedValue(suffix).toLowerCase()
        return ending.length > 0
                && text.length >= ending.length
                && text.lastIndexOf(ending) === text.length - ending.length
    }

    function isAviVideo(title, mediaUrl) {
        var cleanUrl = cleanedValue(mediaUrl)
        var query = cleanUrl.indexOf("?")
        if (query >= 0) cleanUrl = cleanUrl.substring(0, query)
        var fragment = cleanUrl.indexOf("#")
        if (fragment >= 0) cleanUrl = cleanUrl.substring(0, fragment)

        return valueEndsWithIgnoreCase(title, ".avi")
                || valueEndsWithIgnoreCase(cleanUrl, ".avi")
    }

    function isMp4Video(title, mediaUrl) {
        var cleanUrl = cleanedValue(mediaUrl)
        var query = cleanUrl.indexOf("?")
        if (query >= 0) cleanUrl = cleanUrl.substring(0, query)
        var fragment = cleanUrl.indexOf("#")
        if (fragment >= 0) cleanUrl = cleanUrl.substring(0, fragment)

        return valueEndsWithIgnoreCase(title, ".mp4")
                || valueEndsWithIgnoreCase(cleanUrl, ".mp4")
    }

    function isWebmVideo(title, mediaUrl) {
        var cleanUrl = cleanedValue(mediaUrl)
        var query = cleanUrl.indexOf("?")
        if (query >= 0) cleanUrl = cleanUrl.substring(0, query)
        var fragment = cleanUrl.indexOf("#")
        if (fragment >= 0) cleanUrl = cleanUrl.substring(0, fragment)

        return valueEndsWithIgnoreCase(title, ".webm")
                || valueEndsWithIgnoreCase(cleanUrl, ".webm")
    }

    function currentVideoCodecName() {
        try {
            var md = mediaPlayer.metaData
            if (!md || md.videoCodec === undefined || md.videoCodec === null) {
                return ""
            }
            return cleanedValue(String(md.videoCodec)).toLowerCase()
        } catch (ignoredCodecMetadataError) {
            return ""
        }
    }

    function currentVideoNeedsCastCompatibilityTranscode() {
        var codec = currentVideoCodecName()

        if (codec.indexOf("vp9") >= 0 || codec.indexOf("vp09") >= 0) {
            console.log("SailVideo Cast compatibility: VP9 detected ("
                        + codec
                        + "); preparing VP8/Vorbis WebM fallback")
            return true
        }

        if (codec.length === 0
                && isWebmVideo(currentMediaTitle, currentMediaUrl)) {
            console.log("SailVideo Cast compatibility: WebM video codec is not known yet; "
                        + "using conservative VP8/Vorbis WebM fallback")
            return true
        }

        if (!isMp4Video(currentMediaTitle, currentMediaUrl)) {
            return false
        }

        var width = 0
        var height = 0
        try {
            var md = mediaPlayer.metaData
            var resolution = md
                    ? (md.resolution || md.videoResolution || md.Resolution)
                    : null
            if (resolution) {
                width = Number(resolution.width)
                height = Number(resolution.height)
            }
        } catch (ignoredMetadataError) {
        }

        if (width > 1920 || height > 1080) {
            console.log("SailVideo Cast: MP4 exceeds conservative direct H.264 envelope "
                        + width + "x" + height
                        + "; preparing VP8/Vorbis WebM fallback")
            return true
        }

        return false
    }

    function resetAviLocalSeek() {
        aviLocalSeekPauseTimer.stop()
        aviLocalSeekCompletionTimer.stop()
        aviLocalSeekResumeTimer.stop()
        aviLocalSeekPending = false
        aviLocalSeekPhase = ""
        aviLocalSeekTarget = 0
        aviLocalSeekResume = false
        aviLocalSeekIsResume = false
        userSeekPending = false
    }

    function finishAviLocalSeek(reason) {
        if (!aviLocalSeekPending) {
            return
        }

        var resumeAfterSeek = aviLocalSeekResume
        var resumeOperation = aviLocalSeekIsResume
        var target = aviLocalSeekTarget
        var actual = Math.max(0, mediaPlayer.position)

        console.log("SailVideo AVI seek: finished reason=" + reason
                    + " target=" + target + " actual=" + actual
                    + " resume=" + resumeAfterSeek)

        aviLocalSeekPauseTimer.stop()
        aviLocalSeekCompletionTimer.stop()
        aviLocalSeekPending = false
        aviLocalSeekPhase = ""
        aviLocalSeekTarget = 0
        aviLocalSeekResume = false
        aviLocalSeekIsResume = false
        userSeekPending = false

        if (resumeOperation) {
            pendingResumeSeek = false
            pendingResumeAttempts = 0
            pendingResumeLastAttemptMs = 0
            resumeSeekTimer.stop()
        }

        if (actual > 0 || target === 0) {
            lastKnownPosition = actual
        }

        updatePlaybackStatus()
        if (resumeAfterSeek
                && !playerSuspended
                && mediaPlayer.status !== MediaPlayer.NoMedia
                && mediaPlayer.status !== MediaPlayer.InvalidMedia) {
            aviLocalSeekResumeTimer.restart()
        }
    }

    function performAviLocalSeek() {
        if (!aviLocalSeekPending) {
            return
        }

        // Do not send the avidemux flushing seek until QtMultimedia has really
        // left PlayingState.  If something restarted playback meanwhile, pause
        // again and wait for the next PausedState notification.
        if (mediaPlayer.playbackState === MediaPlayer.PlayingState) {
            aviLocalSeekPhase = "pausing"
            console.log("SailVideo AVI seek: playback restarted before seek; pausing again")
            mediaPlayer.pause()
            return
        }

        aviLocalSeekPhase = "seeking"
        console.log("SailVideo AVI seek: issuing paused seek target=" + aviLocalSeekTarget)
        mediaPlayer.seek(aviLocalSeekTarget)
        aviLocalSeekCompletionTimer.restart()
    }

    function startAviLocalSeek(target, resumeAfterSeek, isResumeOperation) {
        aviLocalSeekPauseTimer.stop()
        aviLocalSeekCompletionTimer.stop()
        aviLocalSeekResumeTimer.stop()

        aviLocalSeekPending = true
        aviLocalSeekPhase = "pausing"
        aviLocalSeekTarget = Math.max(0, Math.round(target))
        aviLocalSeekResume = resumeAfterSeek === true
        aviLocalSeekIsResume = isResumeOperation === true
        if (!aviLocalSeekIsResume) {
            userSeekPending = true
        }

        playbackStatus = aviLocalSeekIsResume ? qsTr("Resuming") : qsTr("Seeking")
        console.log("SailVideo AVI seek: pause-before-seek target=" + aviLocalSeekTarget
                    + " resume=" + aviLocalSeekResume
                    + " state=" + mediaPlayer.playbackState)

        // Guard the whole operation as well as the seek itself.  This does not
        // make a blocked GStreamer call interruptible, but it prevents a lost
        // PausedState notification from leaving SailVideo permanently pending.
        aviLocalSeekCompletionTimer.restart()

        if (mediaPlayer.playbackState === MediaPlayer.PlayingState) {
            mediaPlayer.pause()
            if (mediaPlayer.playbackState === MediaPlayer.PausedState) {
                aviLocalSeekPhase = "paused"
                aviLocalSeekPauseTimer.restart()
            }
        } else {
            aviLocalSeekPhase = "paused"
            aviLocalSeekPauseTimer.restart()
        }
    }

    function castVideoFormatSupported(title, mediaUrl) {
        var cleanUrl = cleanedValue(mediaUrl)
        var query = cleanUrl.indexOf("?")
        if (query >= 0) cleanUrl = cleanUrl.substring(0, query)
        var fragment = cleanUrl.indexOf("#")
        if (fragment >= 0) cleanUrl = cleanUrl.substring(0, fragment)

        return !valueEndsWithIgnoreCase(title, ".mov")
                && !valueEndsWithIgnoreCase(cleanUrl, ".mov")
    }

    function clearUnsupportedCastVideo() {
        var genericText = qsTr("This video format is not supported by Chromecast.")
        var previousText = castUnsupportedVideoMessage
        castUnsupportedVideoVisible = false
        castUnsupportedVideoTitle = ""
        castUnsupportedVideoMessage = ""
        if (playbackError === genericText || playbackError === previousText) {
            playbackError = ""
        }
        if (playbackStatus === genericText || playbackStatus === previousText) {
            playbackStatus = ""
        }
    }

    function rejectUnsupportedCastVideo(title, message) {
        var unsupportedText = message && String(message).length > 0
                ? String(message)
                : qsTr("This video format is not supported by Chromecast.")
        castUnsupportedVideoVisible = true
        castUnsupportedVideoTitle = cleanedValue(title)
        castUnsupportedVideoMessage = unsupportedText
        playbackError = unsupportedText
        playbackStatus = playbackError
        return false
    }

    function resetPendingAviCast() {
        aviCastPending = false
        aviCastPendingMode = ""
        aviCastPendingSourceKey = ""
        aviCastPendingMediaUrl = ""
        aviCastPendingDeviceName = ""
        aviCastPendingHost = ""
        aviCastPendingPort = 8009
        aviCastPendingPosition = 0
        aviCastResumeLocalOnFailure = false
        aviCastTranscoding = false
        castCompatibilityTranscodePending = false
    }

    function releasePreparedAviCache() {
        aviCastSeekPrepareTimer.stop()
        aviCastQueuedSeekTarget = -1
        aviCastQueuedSeekKey = ""
        aviCastQueuedSeekMediaUrl = ""
        aviCastSeekGeneration = 0

        if (aviCastGrowingFileUrl.length > 0) {
            localFileStreamServer.abortGrowingLocalFile(aviCastGrowingFileUrl)
        }
        if (castMediaPreparer.busy) {
            castMediaPreparer.cancel()
        }
        castMediaPreparer.clearPreparedCache()
        aviCastStreamingStarted = false
        aviCastProgressiveSession = false
        aviCastGrowingFileUrl = ""
        if (aviCastRetiredGrowingFileUrl.length > 0) {
            localFileStreamServer.abortGrowingLocalFile(aviCastRetiredGrowingFileUrl)
        }
        aviCastRetiredGrowingFileUrl = ""
        aviCastTimelineOffset = 0
        aviCastTranscoding = false
        if (aviCastPending) {
            resetPendingAviCast()
        }
    }

    function failPendingAviCast(message) {
        var shouldResume = aviCastResumeLocalOnFailure
        var failedTitle = currentMediaTitle
        var failedSeek = aviCastPendingMode === "seek"
        var compatibilityTranscode = castCompatibilityTranscodePending
        var failureText = message && String(message).length > 0
                ? String(message)
                : (compatibilityTranscode
                   ? qsTr("This video could not be converted for Chromecast.")
                   : qsTr("This AVI could not be prepared for Chromecast."))
        resetPendingAviCast()

        if (failedSeek && (castManager.connected || castManager.casting)) {
            userSeekPending = false
            playbackError = failureText
            playbackStatus = qsTr("AVI seek preparation failed; keeping the previous Cast stream")
            castManager.play()
            return false
        }

        rejectUnsupportedCastVideo(failedTitle, failureText)

        if (shouldResume
                && !castManager.connected
                && mediaPlayer.source
                && String(mediaPlayer.source).length > 0) {
            mediaPlayer.play()
        }
        return false
    }

    function prepareAviCast(mode, deviceName, host, port, startPosition, preparationKey) {
        if (castMediaPreparer.busy) {
            if (aviCastPending && aviCastPendingSourceKey === currentMediaUrl) {
                // The remux output is independent of the receiver. If the user
                // chooses another receiver while preparation is still running,
                // honour the most recent target without restarting the remux.
                aviCastPendingMode = mode
                aviCastPendingDeviceName = cleanedValue(deviceName)
                aviCastPendingHost = cleanedValue(host)
                aviCastPendingPort = port > 0 ? port : 8009
                aviCastPendingPosition = startPosition !== undefined && startPosition !== null
                        ? Math.max(0, Math.round(startPosition))
                        : aviCastPendingPosition
                playbackStatus = aviCastTranscoding
                        ? qsTr("Transcoding AVI for Chromecast")
                        : qsTr("Preparing AVI for Chromecast")
                return true
            }
            playbackError = qsTr("Another AVI file is already being prepared for Chromecast.")
            playbackStatus = playbackError
            return false
        }

        // currentPlaybackUrl is a real local file for local/downloaded media
        // and the existing loopback Range URL for SMB media.
        var inputUrl = cleanedValue(currentPlaybackUrl)
        if (inputUrl.length === 0) {
            inputUrl = cleanedValue(currentMediaUrl)
        }
        if (inputUrl.length === 0) {
            playbackError = qsTr("The AVI playback source is unavailable.")
            playbackStatus = playbackError
            return false
        }

        var position = startPosition !== undefined && startPosition !== null
                ? Math.max(0, Math.round(startPosition))
                : Math.max(0, playbackPosition())
        if (position <= 0 && lastKnownPosition > 0) {
            position = lastKnownPosition
        }

        var wasPlaying = mediaPlayer.playbackState === MediaPlayer.PlayingState
        if (mode === "start") {
            savePlaybackPosition(false)
            lastKnownPosition = position
        }

        var mediaSourceKey = currentMediaUrl
        var prepKey = preparationKey && String(preparationKey).length > 0
                ? String(preparationKey)
                : mediaSourceKey

        aviCastPending = true
        aviCastPendingMode = mode
        aviCastPendingSourceKey = prepKey
        aviCastPendingMediaUrl = mediaSourceKey
        aviCastPendingDeviceName = cleanedValue(deviceName)
        aviCastPendingHost = cleanedValue(host)
        aviCastPendingPort = port > 0 ? port : 8009
        aviCastPendingPosition = position
        aviCastResumeLocalOnFailure = mode === "start" && wasPlaying
        aviCastTranscoding = false
        aviCastStreamingStarted = false
        aviCastGrowingFileUrl = ""

        clearUnsupportedCastVideo()
        playbackError = ""
        playbackStatus = qsTr("Preparing AVI for Chromecast")

        if (wasPlaying) {
            mediaPlayer.pause()
        }

        if (!castMediaPreparer.prepareAvi(inputUrl, prepKey, position)) {
            return failPendingAviCast(castMediaPreparer.lastError)
        }

        return true
    }


    function prepareCompatibilityCast(mode, deviceName, host, port, startPosition) {
        if (castMediaPreparer.busy) {
            playbackError = qsTr("Another video is already being prepared for Chromecast.")
            playbackStatus = playbackError
            return false
        }

        var inputUrl = cleanedValue(currentPlaybackUrl)
        if (inputUrl.length === 0) {
            inputUrl = cleanedValue(currentMediaUrl)
        }
        if (inputUrl.length === 0) {
            playbackError = qsTr("The video playback source is unavailable.")
            playbackStatus = playbackError
            return false
        }

        var position = startPosition !== undefined && startPosition !== null
                ? Math.max(0, Math.round(startPosition))
                : Math.max(0, playbackPosition())
        if (position <= 0 && lastKnownPosition > 0) {
            position = lastKnownPosition
        }

        var wasPlaying = mediaPlayer.playbackState === MediaPlayer.PlayingState
        if (mode === "start") {
            savePlaybackPosition(false)
            lastKnownPosition = position
        }

        var mediaSourceKey = currentMediaUrl
        var prepKey = mediaSourceKey + "|cast-compat-webm-720p"

        aviCastPending = true
        aviCastPendingMode = mode
        aviCastPendingSourceKey = prepKey
        aviCastPendingMediaUrl = mediaSourceKey
        aviCastPendingDeviceName = cleanedValue(deviceName)
        aviCastPendingHost = cleanedValue(host)
        aviCastPendingPort = port > 0 ? port : 8009
        aviCastPendingPosition = position
        aviCastResumeLocalOnFailure = mode === "start" && wasPlaying
        aviCastTranscoding = true
        castCompatibilityTranscodePending = true
        aviCastStreamingStarted = false
        aviCastGrowingFileUrl = ""

        clearUnsupportedCastVideo()
        playbackError = ""
        playbackStatus = qsTr("Transcoding video for Chromecast")

        if (wasPlaying) {
            mediaPlayer.pause()
        }

        if (!castMediaPreparer.prepareCastTranscode(inputUrl, prepKey)) {
            return failPendingAviCast(castMediaPreparer.lastError)
        }

        return true
    }

    function startStreamingPreparedAviCast(sourceKey, fileUrl, contentType) {
        if (!aviCastPending
                || aviCastStreamingStarted
                || sourceKey !== aviCastPendingSourceKey
                || aviCastPendingMediaUrl !== currentMediaUrl) {
            return
        }

        var mode = aviCastPendingMode
        var compatibilityTranscode = castCompatibilityTranscodePending
        var deviceName = aviCastPendingDeviceName
        var host = aviCastPendingHost
        var port = aviCastPendingPort
        var resumeOnFailure = aviCastResumeLocalOnFailure

        var remoteUrl = localFileStreamServer.lanStreamUrlForGrowingLocalFile(
                    fileUrl, host, contentType)
        if (!remoteUrl || remoteUrl.length === 0) {
            failPendingAviCast(
                        localFileStreamServer.lastError.length > 0
                        ? localFileStreamServer.lastError
                        : (compatibilityTranscode
                           ? qsTr("The converted video buffer could not be exposed to Chromecast.")
                           : qsTr("The transcoded AVI buffer could not be exposed to Chromecast.")))
            return
        }

        castUsesLanBridge = true
        aviCastStreamingStarted = true
        aviCastProgressiveSession = true
        aviCastGrowingFileUrl = fileUrl

        // A growing WebM has no final index/duration yet. When the preparer
        // source-seeks first, WebM time 0 represents the requested AVI source
        // position, tracked separately in aviCastTimelineOffset.
        var streamPosition = 0
        var preparedTimelineOffset = Math.max(0, castMediaPreparer.timelineOffset)

        if (mode === "replace" || mode === "seek") {
            var requestedVolume = castManager.mediaInfoKnown && !castManager.imageMedia
                    ? castManager.volumePercent
                    : playbackVolumePercent
            clearUnsupportedCastVideo()
            playbackError = ""
            playbackStatus = qsTr("Starting transcoded AVI on Chromecast")

            if (!castManager.replaceMediaWithVolume(remoteUrl,
                                                    contentType,
                                                    currentMediaTitle,
                                                    streamPosition,
                                                    requestedVolume)) {
                aviCastStreamingStarted = false
                localFileStreamServer.abortGrowingLocalFile(fileUrl)
                failPendingAviCast(castManager.lastError)
                return
            }

            aviCastTimelineOffset = preparedTimelineOffset
            castEstimatedPosition = preparedTimelineOffset + streamPosition
            userSeekPending = false
            playbackError = ""
            playbackStatus = mode === "seek"
                    ? qsTr("Seeking on %1").arg(
                          castManager.deviceName.length > 0
                          ? castManager.deviceName
                          : qsTr("Chromecast"))
                    : qsTr("Starting transcoded AVI on Chromecast")
            if (aviCastRetiredGrowingFileUrl.length > 0) {
                aviCastRetiredStreamCleanupTimer.restart()
            }
            return
        }

        clearUnsupportedCastVideo()
        castLastDeviceName = deviceName
        castLastHost = host
        castLastPort = port
        castRequested = true
        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        castRejoinPending = false
        aviCastTimelineOffset = preparedTimelineOffset
        castEstimatedPosition = preparedTimelineOffset + streamPosition
        castReturnPosition = preparedTimelineOffset + streamPosition
        playerSuspended = false
        playbackError = ""
        playbackStatus = qsTr("Connecting to %1").arg(
                    deviceName.length > 0 ? deviceName : qsTr("Chromecast"))

        var started = castManager.startCasting(
                    deviceName,
                    host,
                    port,
                    remoteUrl,
                    contentType,
                    currentMediaTitle,
                    streamPosition,
                    playbackVolumePercent)
        if (!started) {
            castRequested = false
            localFileStreamServer.abortGrowingLocalFile(fileUrl)
            localFileStreamServer.stopLanSharing()
            castUsesLanBridge = false
            aviCastStreamingStarted = false
            playbackError = castManager.lastError
            playbackStatus = playbackError
            if (resumeOnFailure
                    && mediaPlayer.source
                    && String(mediaPlayer.source).length > 0) {
                mediaPlayer.play()
            }
        }
    }

    function promoteCompletedAviCast(sourceKey, fileUrl, contentType) {
        if (!aviCastPending
                || !aviCastStreamingStarted
                || sourceKey !== aviCastPendingSourceKey
                || aviCastPendingMediaUrl !== currentMediaUrl) {
            return false
        }

        var compatibilityTranscode = castCompatibilityTranscodePending
        localFileStreamServer.markGrowingLocalFileComplete(fileUrl)

        var host = cleanedValue(castManager.host)
        if (host.length === 0) {
            host = aviCastPendingHost
        }

        var remoteUrl = localFileStreamServer.lanStreamUrlForLocalFile(
                    fileUrl, host)
        if (!remoteUrl || remoteUrl.length === 0) {
            resetPendingAviCast()
            playbackStatus = qsTr("AVI prepared; continuing current Cast stream")
            return false
        }

        var resumePosition = Math.max(0, castManager.position)
        var requestedVolume = castReplacementVolumePercent()

        if (!castManager.replaceMediaWithVolume(remoteUrl,
                                                contentType,
                                                currentMediaTitle,
                                                resumePosition,
                                                requestedVolume)) {
            resetPendingAviCast()
            playbackStatus = qsTr("AVI prepared; continuing current Cast stream")
            return false
        }

        aviCastProgressiveSession = false
        aviCastStreamingStarted = false
        aviCastGrowingFileUrl = fileUrl
        resetPendingAviCast()
        playbackError = ""
        playbackStatus = compatibilityTranscode
                ? qsTr("Video conversion finished; seek enabled on Chromecast")
                : qsTr("AVI prepared; enabling seek on Chromecast")
        return true
    }

    function completePreparedAviCast(sourceKey, fileUrl, contentType) {
        if (!aviCastPending
                || sourceKey !== aviCastPendingSourceKey
                || aviCastPendingMediaUrl !== currentMediaUrl) {
            return
        }

        if (aviCastStreamingStarted) {
            promoteCompletedAviCast(sourceKey, fileUrl, contentType)
            return
        }

        var mode = aviCastPendingMode
        var compatibilityTranscode = castCompatibilityTranscodePending
        var deviceName = aviCastPendingDeviceName
        var host = aviCastPendingHost
        var port = aviCastPendingPort
        var preparedTimelineOffset = Math.max(0, castMediaPreparer.timelineOffset)
        var position = preparedTimelineOffset > 0
                ? 0
                : aviCastPendingPosition
        var resumeOnFailure = aviCastResumeLocalOnFailure

        var remoteUrl = localFileStreamServer.lanStreamUrlForLocalFile(
                    fileUrl, host)
        if (!remoteUrl || remoteUrl.length === 0) {
            failPendingAviCast(
                        localFileStreamServer.lastError.length > 0
                        ? localFileStreamServer.lastError
                        : qsTr("The prepared AVI could not be exposed to Chromecast."))
            return
        }

        castUsesLanBridge = true

        if (mode === "replace") {
            var requestedVolume = castManager.mediaInfoKnown && !castManager.imageMedia
                    ? castManager.volumePercent
                    : playbackVolumePercent
            resetPendingAviCast()
            clearUnsupportedCastVideo()
            playbackError = ""
            playbackStatus = compatibilityTranscode
                    ? qsTr("Loading converted video on Chromecast")
                    : qsTr("Loading AVI on Chromecast")

            if (!castManager.replaceMediaWithVolume(remoteUrl,
                                                    contentType,
                                                    currentMediaTitle,
                                                    position,
                                                    requestedVolume)) {
                rejectUnsupportedCastVideo(currentMediaTitle,
                                           castManager.lastError)
                return
            }
            aviCastTimelineOffset = preparedTimelineOffset
            castEstimatedPosition = preparedTimelineOffset + position
            userSeekPending = false
            if (aviCastRetiredGrowingFileUrl.length > 0) {
                aviCastRetiredStreamCleanupTimer.restart()
            }
            return
        }

        resetPendingAviCast()
        clearUnsupportedCastVideo()

        castLastDeviceName = deviceName
        castLastHost = host
        castLastPort = port
        castRequested = true
        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        castRejoinPending = false
        aviCastTimelineOffset = preparedTimelineOffset
        castEstimatedPosition = preparedTimelineOffset + position
        castReturnPosition = preparedTimelineOffset + position
        playerSuspended = false
        playbackError = ""
        playbackStatus = qsTr("Connecting to %1").arg(
                    deviceName.length > 0 ? deviceName : qsTr("Chromecast"))

        var started = castManager.startCasting(
                    deviceName,
                    host,
                    port,
                    remoteUrl,
                    contentType,
                    currentMediaTitle,
                    position,
                    playbackVolumePercent)
        if (!started) {
            castRequested = false
            localFileStreamServer.stopLanSharing()
            castUsesLanBridge = false
            playbackError = castManager.lastError
            playbackStatus = playbackError
            if (resumeOnFailure
                    && mediaPlayer.source
                    && String(mediaPlayer.source).length > 0) {
                mediaPlayer.play()
            }
        }
    }

    function castFromMediaPage(kind, deviceName, host, port) {
        var targetKind = kind === "picture" ? "picture" : "video"
        castTargetKind = targetKind

        if (targetKind === "video"
                && !castVideoFormatSupported(currentMediaTitle, currentMediaUrl)) {
            return rejectUnsupportedCastVideo(currentMediaTitle)
        }

        var cleanHost = cleanedValue(host)
        var cleanPort = port > 0 ? port : 8009

        if (castManager.connected) {
            var sameDevice = cleanHost === cleanedValue(castManager.host)
                    && cleanPort === (castManager.port > 0 ? castManager.port : 8009)
            if (sameDevice) {
                return castRequestedMediaToConnectedDevice(false)
            }
            playbackError = qsTr("Disconnect the current Chromecast before selecting another device.")
            playbackStatus = playbackError
            return false
        }

        if (castRequested || castManager.disconnecting) {
            playbackError = qsTr("Chromecast is still changing connection state.")
            playbackStatus = playbackError
            return false
        }

        return startCastingToDevice(deviceName, cleanHost, cleanPort)
    }

    function castUrlForCurrentMedia(peerHost) {
        castUsesLanBridge = false

        if (currentSourceKind === "network"
                && isNetworkUrl(currentMediaUrl)) {
            return currentMediaUrl
        }

        if (currentSourceKind === "smb") {
            var smbLanUrl = localFileStreamServer.lanStreamUrlForSmbFile(
                        currentSmbHost,
                        currentSmbPort,
                        currentSmbShare,
                        currentSmbPath,
                        currentSmbDomain,
                        currentSmbUsername,
                        currentSmbPassword,
                        currentSmbGuest,
                        currentSmbSize,
                        currentMediaTitle,
                        peerHost)
            if (smbLanUrl && smbLanUrl.length > 0) {
                castUsesLanBridge = true
            }
            return smbLanUrl
        }

        if (localFileStreamServer.isLocalFile(currentMediaUrl)) {
            var localLanUrl = localFileStreamServer.lanStreamUrlForLocalFile(
                        currentMediaUrl, peerHost)
            if (localLanUrl && localLanUrl.length > 0) {
                castUsesLanBridge = true
            }
            return localLanUrl
        }

        // currentPlaybackUrl may be a cached local URL source. Do not expose
        // localhost to Chromecast. Original HTTP/HTTPS sources were handled
        // above; other source types are not Cast-compatible yet.
        return ""
    }

    function castUrlForCurrentPicture(peerHost) {
        castUsesLanBridge = false

        if (currentPictureKind === "smb") {
            var pictureLanUrl = localFileStreamServer.lanStreamUrlForSmbFile(
                        currentPictureSmbHost,
                        currentPictureSmbPort,
                        currentPictureSmbShare,
                        currentPictureSmbPath,
                        currentPictureSmbDomain,
                        currentPictureSmbUsername,
                        currentPictureSmbPassword,
                        currentPictureSmbGuest,
                        currentPictureSmbSize,
                        currentPictureTitle,
                        peerHost)
            if (pictureLanUrl && pictureLanUrl.length > 0) {
                castUsesLanBridge = true
            }
            return pictureLanUrl
        }

        if (isNetworkUrl(currentPictureSource)) {
            return currentPictureSource
        }

        return ""
    }

    function startCastingToDevice(deviceName, host, port) {
        var picture = castTargetKind === "picture"
        if ((!picture && !hasMedia)
                || (picture && (!currentPictureSource || currentPictureSource.length === 0))
                || castManager.disconnecting) {
            return false
        }

        if (!picture
                && !castVideoFormatSupported(currentMediaTitle, currentMediaUrl)) {
            return rejectUnsupportedCastVideo(currentMediaTitle)
        }

        clearUnsupportedCastVideo()
        var cleanHost = cleanedValue(host)
        if (cleanHost.length === 0) {
            playbackError = qsTr("The Chromecast address is missing.")
            playbackStatus = playbackError
            return false
        }

        if (!picture && currentVideoNeedsCastCompatibilityTranscode()) {
            var compatibilityStartPosition = playbackPosition()
            if (compatibilityStartPosition <= 0 && lastKnownPosition > 0) {
                compatibilityStartPosition = lastKnownPosition
            }
            return prepareCompatibilityCast("start",
                                            deviceName,
                                            cleanHost,
                                            port > 0 ? port : 8009,
                                            compatibilityStartPosition)
        }

        if (!picture && isAviVideo(currentMediaTitle, currentMediaUrl)) {
            var aviStartPosition = playbackPosition()
            if (aviStartPosition <= 0 && lastKnownPosition > 0) {
                aviStartPosition = lastKnownPosition
            }
            return prepareAviCast("start",
                                  deviceName,
                                  cleanHost,
                                  port > 0 ? port : 8009,
                                  aviStartPosition)
        }

        var remoteUrl = picture
                ? castUrlForCurrentPicture(cleanHost)
                : castUrlForCurrentMedia(cleanHost)
        if (!remoteUrl || remoteUrl.length === 0) {
            playbackError = localFileStreamServer.lastError.length > 0
                    ? localFileStreamServer.lastError
                    : (picture
                       ? qsTr("This picture cannot currently be exposed to Chromecast.")
                       : qsTr("This video cannot currently be exposed to Chromecast."))
            playbackStatus = playbackError
            return false
        }

        var startPosition = 0
        var initialCastVolume = picture ? -1 : playbackVolumePercent
        var mediaTitle = picture ? currentPictureTitle : currentMediaTitle
        if (!picture) {
            startPosition = playbackPosition()
            if (startPosition <= 0 && lastKnownPosition > 0) {
                startPosition = lastKnownPosition
            }

            savePlaybackPosition(false)
            lastKnownPosition = Math.max(0, startPosition)

            // Leave the local source loaded so a proper Disconnect can continue
            // on the phone at the remote position without reopening SMB or URL media.
            if (mediaPlayer.playbackState === MediaPlayer.PlayingState) {
                mediaPlayer.pause()
            }
        }

        castLastDeviceName = cleanedValue(deviceName)
        castLastHost = cleanHost
        castLastPort = port > 0 ? port : 8009
        castRequested = true
        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        castRejoinPending = false
        castReturnPosition = startPosition
        castEstimatedPosition = startPosition
        playerSuspended = picture ? playerSuspended : false
        playbackError = ""
        playbackStatus = qsTr("Connecting to %1").arg(
                    castLastDeviceName.length > 0
                    ? castLastDeviceName
                    : qsTr("Chromecast"))

        var contentType = castManager.contentTypeForUrl(remoteUrl, mediaTitle)
        var started = castManager.startCasting(
                    castLastDeviceName,
                    castLastHost,
                    castLastPort,
                    remoteUrl,
                    contentType,
                    mediaTitle,
                    startPosition,
                    initialCastVolume)
        if (!started) {
            castRequested = false
            if (castUsesLanBridge) {
                localFileStreamServer.stopLanSharing()
                castUsesLanBridge = false
            }
            playbackError = castManager.lastError
            playbackStatus = playbackError
            if (!picture && mediaPlayer.source && String(mediaPlayer.source).length > 0) {
                mediaPlayer.play()
            }
            return false
        }

        console.log("SailVideo Cast: transferring current "
                    + (picture ? "picture" : "video") + " to "
                    + castLastDeviceName + " url=" + remoteUrl
                    + " positionMs=" + startPosition)
        return true
    }

    function castCurrentPictureToConnectedDevice() {
        if (castTargetKind !== "picture"
                || !castManager.connected
                || !currentPictureSource
                || currentPictureSource.length === 0) {
            return false
        }

        clearUnsupportedCastVideo()
        var remoteUrl = castUrlForCurrentPicture(castManager.host)
        if (!remoteUrl || remoteUrl.length === 0) {
            playbackError = localFileStreamServer.lastError.length > 0
                    ? localFileStreamServer.lastError
                    : qsTr("This picture cannot currently be exposed to Chromecast.")
            return false
        }

        var contentType = castManager.contentTypeForUrl(remoteUrl, currentPictureTitle)
        return castManager.replaceMedia(remoteUrl,
                                        contentType,
                                        currentPictureTitle,
                                        0)
    }


    function castCurrentVideoToConnectedDevice(startPositionMs) {
        if (castTargetKind !== "video"
                || !castManager.connected
                || !hasMedia) {
            return false
        }

        if (!castVideoFormatSupported(currentMediaTitle, currentMediaUrl)) {
            return rejectUnsupportedCastVideo(currentMediaTitle)
        }

        clearUnsupportedCastVideo()

        var startPosition = startPositionMs !== undefined && startPositionMs !== null
                ? Math.max(0, Math.round(startPositionMs))
                : Math.max(0, lastKnownPosition)

        if (currentVideoNeedsCastCompatibilityTranscode()) {
            return prepareCompatibilityCast("replace",
                                            castManager.deviceName,
                                            castManager.host,
                                            castManager.port,
                                            startPosition)
        }

        if (isAviVideo(currentMediaTitle, currentMediaUrl)) {
            return prepareAviCast("replace",
                                  castManager.deviceName,
                                  castManager.host,
                                  castManager.port,
                                  startPosition)
        }

        var remoteUrl = castUrlForCurrentMedia(castManager.host)
        if (!remoteUrl || remoteUrl.length === 0) {
            playbackError = localFileStreamServer.lastError.length > 0
                    ? localFileStreamServer.lastError
                    : qsTr("This video cannot currently be exposed to Chromecast.")
            playbackStatus = playbackError
            return false
        }

        if (mediaPlayer.playbackState === MediaPlayer.PlayingState) {
            mediaPlayer.pause()
        }

        lastKnownPosition = startPosition
        castEstimatedPosition = startPosition
        var contentType = castManager.contentTypeForUrl(remoteUrl, currentMediaTitle)
        var requestedVolume = castReplacementVolumePercent()
        return castManager.replaceMediaWithVolume(remoteUrl,
                                                  contentType,
                                                  currentMediaTitle,
                                                  startPosition,
                                                  requestedVolume)
    }

    function castRequestedMediaToConnectedDevice(startSlideshow) {
        if (!castManager.connected || castManager.disconnecting) {
            return false
        }

        if (castTargetKind === "picture") {
            var pictureStarted = castCurrentPictureToConnectedDevice()
            if (pictureStarted && startSlideshow === true) {
                castPictureSlideshowRunning = true
            }
            return pictureStarted
        }

        castPictureSlideshowRunning = false
        var startPosition = mediaPlayer.position > 0
                ? mediaPlayer.position
                : Math.max(0, lastKnownPosition)
        return castCurrentVideoToConnectedDevice(startPosition)
    }

    function toggleCastPictureSlideshowFromControlPage() {
        if (castPictureSlideshowRunning) {
            castPictureSlideshowRunning = false
            return true
        }

        if (castTargetKind !== "picture" || pictureQueue.length < 2) {
            return false
        }

        if (!castActivePicture) {
            return castRequestedMediaToConnectedDevice(true)
        }

        castPictureSlideshowRunning = true
        return true
    }

    function returnToActiveCastMedia() {
        if (!castMode) {
            return false
        }

        var picture = castActivePicture
        castTargetKind = picture ? "picture" : "video"
        if (picture && currentPictureSource && currentPictureSource.length > 0) {
            if (!pageStack.currentPage
                    || pageStack.currentPage.objectName !== "pictureViewerPage") {
                pageStack.push(Qt.resolvedUrl("pages/PictureViewerPage.qml"))
            }
            return true
        }

        if (!picture && hasMedia) {
            if (!pageStack.currentPage
                    || pageStack.currentPage.objectName !== "playerPage") {
                pageStack.push(Qt.resolvedUrl("pages/PlayerPage.qml"))
            }
            return true
        }

        return false
    }

    function completeCastDisconnectOnly() {
        castPictureSlideshowRunning = false
        castRequested = false
        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        castRejoinPending = false
        if (castUsesLanBridge) {
            localFileStreamServer.stopLanSharing()
            castUsesLanBridge = false
        }
        releasePreparedAviCache()
        appSettings.clearDetachedCastSession()
        playbackStatus = qsTr("Chromecast disconnected")
    }

    function completeCastReturnToPhone() {
        castPictureSlideshowRunning = false
        var target = Math.max(0, castReturnPosition)
        castRequested = false
        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        castRejoinPending = false
        appSettings.clearDetachedCastSession()
        if (castUsesLanBridge) {
            localFileStreamServer.stopLanSharing()
            castUsesLanBridge = false
        }
        releasePreparedAviCache()

        if (!hasMedia) {
            return
        }

        playbackError = ""
        playerSuspended = false
        pendingResumeSeek = false
        pendingResumeAttempts = 0
        resumeSeekTimer.stop()

        if (mediaPlayer.source && String(mediaPlayer.source).length > 0) {
            if (target > 0) {
                mediaPlayer.seek(target)
            }
            lastKnownPosition = target
            mediaPlayer.play()
            playbackStatus = ""
        } else {
            lastKnownPosition = target
            resumeCurrentMedia()
        }
    }

    function disconnectCastAndResume() {
        if (!castMode) {
            return
        }

        appSettings.clearDetachedCastSession()

        if (castActivePicture) {
            castResumeLocalAfterDisconnect = false
            castDisconnectOnly = true
            if (castManager.connected || castManager.casting) {
                castManager.disconnectAndStopReceiver()
            } else {
                castManager.detach()
                completeCastDisconnectOnly()
            }
            return
        }

        castReturnPosition = playbackPosition()
        if (castReturnPosition > 0) {
            lastKnownPosition = castReturnPosition
        }
        savePlaybackPosition(false)
        castResumeLocalAfterDisconnect = true
        castDisconnectOnly = false

        if (castManager.connected || castManager.casting) {
            castManager.disconnectAndStopReceiver()
        } else {
            castManager.detach()
            completeCastReturnToPhone()
        }
    }

    function detachCastKeepPlaying() {
        if (!castMode) {
            return
        }

        if (videoCastActive) {
            var remotePosition = playbackPosition()
            if (remotePosition > 0) {
                lastKnownPosition = remotePosition
            }
            savePlaybackPosition(false)
        }

        appSettings.setDetachedCastSession(
                    castManager.deviceName.length > 0 ? castManager.deviceName : castLastDeviceName,
                    castManager.host.length > 0 ? castManager.host : castLastHost,
                    castManager.port > 0 ? castManager.port : castLastPort)

        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        castRejoinPending = false
        castRequested = false
        castManager.detach()
        playbackStatus = qsTr("Cast playback left running on TV")
        // Intentionally keep the LAN bridge alive. Local/NAS playback can
        // continue while SailVideo remains running; direct URLs no longer
        // depend on the phone once detached.
    }

    function tryRejoinDetachedCast(openPage) {
        if (!appSettings.hasDetachedCastSession || castManager.disconnecting) {
            return false
        }

        if (castManager.connected || castManager.casting) {
            return true
        }

        castLastDeviceName = cleanedValue(appSettings.detachedCastDeviceName)
        castLastHost = cleanedValue(appSettings.detachedCastHost)
        castLastPort = appSettings.detachedCastPort > 0
                ? appSettings.detachedCastPort
                : 8009

        if (castLastHost.length === 0) {
            return false
        }

        castRequested = true
        castRejoinPending = true
        castResumeLocalAfterDisconnect = false
        castDisconnectOnly = false
        playbackError = ""
        playbackStatus = qsTr("Reconnecting to %1").arg(
                    castLastDeviceName.length > 0
                    ? castLastDeviceName
                    : qsTr("Chromecast"))

        var started = castManager.rejoin(castLastDeviceName,
                                         castLastHost,
                                         castLastPort)
        if (!started) {
            castRequested = false
            castRejoinPending = false
            playbackError = castManager.lastError
            playbackStatus = playbackError
            return false
        }

        return true
    }

    function handleCastFailureIfIdle() {
        if (castManager.connected
                || castManager.casting
                || castManager.disconnecting
                || castManager.lastError.length === 0) {
            return false
        }

        if (castRejoinPending) {
            castRequested = false
            castRejoinPending = false
            playbackError = castManager.lastError
            playbackStatus = playbackError
            return true
        }

        if (!castRequested) {
            return false
        }

        var failedPosition = castReturnPosition > 0
                ? castReturnPosition
                : lastKnownPosition
        var failedPictureCast = castTargetKind === "picture"
        castRequested = false
        if (castUsesLanBridge) {
            localFileStreamServer.stopLanSharing()
            castUsesLanBridge = false
        }
        if (aviCastProgressiveSession || aviCastGrowingFileUrl.length > 0) {
            releasePreparedAviCache()
        }
        playbackError = castManager.lastError
        playbackStatus = playbackError
        lastKnownPosition = failedPosition
        if (!failedPictureCast
                && mediaPlayer.source
                && String(mediaPlayer.source).length > 0) {
            if (failedPosition > 0) {
                mediaPlayer.seek(failedPosition)
            }
            mediaPlayer.play()
        }
        return true
    }

    function leavePlayerView() {
        if (aviCastPending && !aviCastStreamingStarted) {
            castMediaPreparer.cancel()
            resetPendingAviCast()
        }

        if (videoCastActive) {
            savePlaybackPosition(false)
            return
        }
        suspendPlayback()
    }

    function requestAviCastSeek(targetPosition) {
        if (!videoCastActive
                || !castManager.connected
                || !isAviVideo(currentMediaTitle, currentMediaUrl)) {
            return false
        }

        var target = Math.max(0, Math.round(targetPosition))
        var inputUrl = cleanedValue(currentPlaybackUrl)
        if (inputUrl.length === 0) {
            inputUrl = cleanedValue(currentMediaUrl)
        }
        if (inputUrl.length === 0) {
            playbackError = qsTr("The AVI playback source is unavailable.")
            playbackStatus = playbackError
            return false
        }

        if (castManager.playing) {
            castManager.pause()
        }

        aviCastRetiredStreamCleanupTimer.stop()

        if (aviCastRetiredGrowingFileUrl.length > 0
                && aviCastRetiredGrowingFileUrl !== aviCastGrowingFileUrl) {
            localFileStreamServer.abortGrowingLocalFile(
                        aviCastRetiredGrowingFileUrl)
            aviCastRetiredGrowingFileUrl = ""
        }

        if (aviCastGrowingFileUrl.length > 0) {
            aviCastRetiredGrowingFileUrl = aviCastGrowingFileUrl
        }

        if (castMediaPreparer.busy) {
            console.log("SailVideo AVI Cast seek: stopping active generation before next seek")
            castMediaPreparer.cancelPreservingOutput()
        }

        resetPendingAviCast()
        aviCastSeekGeneration += 1
        var seekKey = currentMediaUrl
                + "|castseek|" + aviCastSeekGeneration
                + "|" + target

        userSeekPending = true
        playbackError = ""
        playbackStatus = qsTr("Preparing AVI seek for Chromecast")
        lastKnownPosition = target

        // Always allow the previous transcode/SMB generation to settle.
        // Device testing showed that the one rare preroll timeout occurred on
        // the formerly immediate first seek, while settled generations were
        // reliable with the tee-based warm-up/output handoff.
        aviCastQueuedSeekTarget = target
        aviCastQueuedSeekKey = seekKey
        aviCastQueuedSeekMediaUrl = currentMediaUrl

        console.log("SailVideo AVI Cast seek: generation "
                    + aviCastSeekGeneration
                    + " queued for " + target
                    + " ms; allowing transcode pipeline to settle")
        aviCastSeekPrepareTimer.restart()
        return true
    }

    function requestSeek(targetPosition, forceResumeAfterSeek) {
        if (!hasMedia || userSeekPending || aviLocalSeekPending) {
            return
        }

        var requestedTarget = Number(targetPosition)
        if (isNaN(requestedTarget) || !isFinite(requestedTarget)) {
            return
        }

        var duration = playbackDuration()
        if (duration <= 0 || isNaN(duration) || !isFinite(duration)) {
            return
        }

        if (!videoCastActive
                && (playerSuspended
                    || mediaPlayer.status === MediaPlayer.NoMedia
                    || mediaPlayer.status === MediaPlayer.InvalidMedia)) {
            return
        }

        var safeTarget = Math.max(0, Math.min(duration, Math.round(requestedTarget)))
        if (duration > 5000) {
            safeTarget = Math.min(safeTarget, duration - 1000)
        }

        if (videoCastActive) {
            if (castCompatibilityTranscodePending
                    && aviCastProgressiveSession) {
                playbackStatus = qsTr("Seek will be available when video conversion finishes")
                return
            }

            castEstimatedPosition = safeTarget
            if (isAviVideo(currentMediaTitle, currentMediaUrl)
                    && (aviCastProgressiveSession || aviCastTimelineOffset > 0)) {
                lastKnownPosition = safeTarget
                playbackHistory.updatePosition(currentMediaUrl, duration, safeTarget)
                requestAviCastSeek(safeTarget)
                return
            }

            userSeekPending = true
            playbackStatus = qsTr("Seeking on %1").arg(
                        castManager.deviceName.length > 0
                        ? castManager.deviceName
                        : qsTr("Chromecast"))
            lastKnownPosition = safeTarget
            playbackHistory.updatePosition(currentMediaUrl, duration, safeTarget)
            castManager.seek(safeTarget)
            seekSettleTimer.restart()
            return
        }

        pendingResumeSeek = false
        pendingResumeAttempts = 0
        pendingResumeLastAttemptMs = 0
        resumeSeekTimer.stop()
        playbackStatus = qsTr("Seeking")
        lastKnownPosition = safeTarget
        playbackHistory.updatePosition(currentMediaUrl, duration, safeTarget)

        if (isAviVideo(currentMediaTitle, currentMediaUrl)) {
            startAviLocalSeek(safeTarget,
                              forceResumeAfterSeek === true
                              || mediaPlayer.playbackState === MediaPlayer.PlayingState,
                              false)
            return
        }

        userSeekPending = true
        mediaPlayer.seek(safeTarget)
        seekSettleTimer.restart()
    }

    function restartCurrentMedia() {
        if (!hasMedia) {
            return
        }

        if (videoCastActive) {
            if (castCompatibilityTranscodePending
                    && aviCastProgressiveSession) {
                playbackStatus = qsTr("Restart will be available when video conversion finishes")
                return
            }

            var castAvi = isAviVideo(currentMediaTitle, currentMediaUrl)

            if (castAvi && castManager.mediaStopped && playbackCompleted) {
                // Natural EOS releases prepared AVI cache files. Restart by
                // preparing a fresh Cast source instead of asking CastManager
                // to reload the now-stale prepared URL.
                playbackCompleted = false
                lastKnownPosition = 0
                playbackHistory.updatePosition(currentMediaUrl, playbackDuration(), 0)
                castCurrentVideoToConnectedDevice(0)
                return
            }

            if (castAvi
                    && (aviCastProgressiveSession || aviCastTimelineOffset > 0)) {
                playbackHistory.updatePosition(currentMediaUrl, playbackDuration(), 0)
                requestAviCastSeek(0)
                return
            }

            if (castManager.mediaStopped) {
                castManager.seek(0)
                castManager.continueMedia()
            } else {
                castManager.seek(0)
                castManager.play()
            }
            if (videoCastActive) {
                lastKnownPosition = 0
                playbackHistory.updatePosition(currentMediaUrl, playbackDuration(), 0)
            }
            return
        }

        if (playerSuspended) {
            lastKnownPosition = 0
            playbackHistory.updatePosition(currentMediaUrl, mediaPlayer.duration, 0)
            resumeCurrentMedia()
            return
        }

        var localAvi = isAviVideo(currentMediaTitle, currentMediaUrl)
        requestSeek(0, localAvi)
        if (localAvi) {
            return
        }
        if (mediaPlayer.playbackState !== MediaPlayer.PlayingState) {
            mediaPlayer.play()
        }
    }

    function cleanedValue(value) {
        if (value === undefined || value === null) {
            return ""
        }

        var text = String(value).replace(/^\s+|\s+$/g, "")
        for (var i = 0; i < 3; ++i) {
            if (text.length >= 2
                    && ((text.charAt(0) === "'" && text.charAt(text.length - 1) === "'")
                        || (text.charAt(0) === "\"" && text.charAt(text.length - 1) === "\""))) {
                text = text.substring(1, text.length - 1).replace(/^\s+|\s+$/g, "")
            } else {
                break
            }
        }
        return text
    }

    function normalizedMediaUrl(mediaUrl) {
        return cleanedValue(mediaUrl)
    }

    function titleFromPickerProperties(properties) {
        if (!properties) {
            return ""
        }

        var candidates = [
            properties.title,
            properties.fileName,
            properties.name,
            properties.displayName
        ]

        for (var i = 0; i < candidates.length; ++i) {
            var candidate = cleanedValue(candidates[i])
            if (candidate.length > 0) {
                return candidate
            }
        }

        return ""
    }

    function mediaUrlFromPickerProperties(properties) {
        if (!properties) {
            return ""
        }

        var candidates = [
            properties.url,
            properties.filePath,
            properties.path
        ]

        for (var i = 0; i < candidates.length; ++i) {
            var candidate = cleanedValue(candidates[i])
            if (candidate.length > 0) {
                return candidate
            }
        }

        return ""
    }

    function isCurrentLocalFile() {
        return hasMedia && localFileStreamServer.isLocalFile(currentMediaUrl)
    }

    function isNetworkUrl(mediaUrl) {
        return networkSources.isSupportedPlaybackUrl(mediaUrl)
    }

    function isSmbUrl(mediaUrl) {
        return smbBackend.isSmbUrl(mediaUrl)
    }

    function isPictureFile(fileName) {
        return smbBackend.isLikelyImageFile(fileName)
    }

    function clearPlaybackQueue() {
        playbackQueue = []
        playbackQueueIndex = -1
    }

    function clearPictureQueue() {
        pictureQueue = []
        pictureQueueIndex = -1
    }

    function clearFolderMediaQueue() {
        folderMediaQueue = []
        folderMediaQueueIndex = -1
    }

    function normalizedQueuePath(value) {
        var text = cleanedValue(value).replace(/\\/g, "/")
        while (text.indexOf("//") >= 0) {
            text = text.replace(/\/\//g, "/")
        }
        while (text.length > 0 && text.charAt(0) === "/") {
            text = text.substring(1)
        }
        while (text.length > 0 && text.charAt(text.length - 1) === "/") {
            text = text.substring(0, text.length - 1)
        }
        return text
    }

    function queuePathLeaf(value) {
        var text = normalizedQueuePath(value)
        var slash = text.lastIndexOf("/")
        return slash >= 0 ? text.substring(slash + 1) : text
    }

    function persistSmbPlaybackQueueSnapshot(sourceUrl) {
        if (!isSmbUrl(sourceUrl) || playbackQueue.length <= 0) {
            return
        }

        var snapshot = []
        for (var i = 0; i < playbackQueue.length; ++i) {
            var item = playbackQueue[i]
            if (!item) {
                continue
            }

            var itemUrl = ""
            if (item.kind === "smb") {
                itemUrl = smbBackend.smbUrlForFile(item.host,
                                                   item.port,
                                                   item.share,
                                                   item.path)
            } else if (item.kind === "rememberedSmb") {
                itemUrl = cleanedValue(item.url)
            }

            if (!itemUrl || itemUrl.length === 0) {
                continue
            }

            snapshot.push({
                              url: itemUrl,
                              title: cleanedValue(item.title),
                              sourceSize: item.size > 0 ? item.size : 0
                          })
        }

        if (snapshot.length > 0) {
            playbackHistory.updatePlaybackQueue(sourceUrl, snapshot)
        }
    }

    function restoreSmbPlaybackQueueFromHistory(mediaUrl) {
        var stored = playbackHistory.playbackQueueForUrl(mediaUrl)
        if (!stored || stored.length === undefined || stored.length <= 0) {
            return false
        }

        var queue = []
        var selected = -1
        var currentUrl = normalizedMediaUrl(mediaUrl)

        for (var i = 0; i < stored.length; ++i) {
            var storedItem = stored[i]
            var itemUrl = cleanedValue(storedItem.url)
            var parsed = smbBackend.parseSmbUrl(itemUrl)
            if (!parsed.valid) {
                continue
            }

            if (normalizedMediaUrl(itemUrl) === currentUrl) {
                selected = queue.length
            }

            queue.push({
                           kind: "rememberedSmb",
                           url: itemUrl,
                           path: parsed.path,
                           title: cleanedValue(storedItem.title),
                           size: storedItem.sourceSize > 0
                                 ? storedItem.sourceSize
                                 : 0
                       })
        }

        if (selected < 0 || queue.length <= 0) {
            return false
        }

        clearPictureQueue()
        clearFolderMediaQueue()
        playbackQueue = queue
        playbackQueueIndex = selected
        return true
    }

    function setLocalPlaybackQueue(model, selectedIndex) {
        clearPictureQueue()
        clearFolderMediaQueue()
        var queue = []
        var selected = -1

        if (!model || model.count === undefined
                || typeof model.urlAt !== "function"
                || typeof model.titleAt !== "function") {
            clearPlaybackQueue()
            return
        }

        for (var i = 0; i < model.count; ++i) {
            var url = cleanedValue(model.urlAt(i))
            if (url.length === 0) {
                continue
            }

            if (i === selectedIndex) {
                selected = queue.length
            }
            queue.push({
                           kind: "local",
                           url: url,
                           title: cleanedValue(model.titleAt(i))
                       })
        }

        playbackQueue = queue
        playbackQueueIndex = selected
    }

    function setSmbPictureQueueFromModel(model, selectedPath, host, port, share, domain, username, password, guest) {
        var queue = []
        var selected = -1
        var cleanSelectedPath = normalizedQueuePath(selectedPath)
        var selectedLeaf = queuePathLeaf(selectedPath)

        if (!model || model.count === undefined) {
            clearPictureQueue()
            return
        }

        for (var i = 0; i < model.count; ++i) {
            var entry = model.get(i)
            if (!entry || entry.isDirectory === true || entry.isDirectory === 1) {
                continue
            }
            if (!(entry.isImage === true || entry.isImage === 1 || smbBackend.isLikelyImageFile(entry.name))) {
                continue
            }

            var rawPath = cleanedValue(entry.path)
            var cleanPath = normalizedQueuePath(rawPath)
            var item = {
                kind: "smb",
                host: cleanedValue(host),
                port: port > 0 ? port : 445,
                share: cleanedValue(share),
                path: rawPath,
                domain: cleanedValue(domain),
                username: cleanedValue(username),
                password: password || "",
                guest: guest === true,
                size: entry.size > 0 ? entry.size : 0,
                title: cleanedValue(entry.name)
            }

            if (cleanPath === cleanSelectedPath
                    || (selected < 0
                        && selectedLeaf.length > 0
                        && queuePathLeaf(cleanPath) === selectedLeaf)) {
                selected = queue.length
            }
            queue.push(item)
        }

        pictureQueue = queue
        pictureQueueIndex = selected
    }


    function setSmbFolderMediaQueueFromModel(model, selectedPath, host, port, share, domain, username, password, guest) {
        var queue = []
        var selected = -1
        var cleanSelectedPath = normalizedQueuePath(selectedPath)
        var selectedLeaf = queuePathLeaf(selectedPath)

        if (!model || model.count === undefined) {
            clearFolderMediaQueue()
            return
        }

        for (var i = 0; i < model.count; ++i) {
            var entry = model.get(i)
            if (!entry || entry.isDirectory === true || entry.isDirectory === 1) {
                continue
            }

            var imageEntry = entry.isImage === true
                    || entry.isImage === 1
                    || smbBackend.isLikelyImageFile(entry.name)
            var videoEntry = entry.isVideo === true
                    || entry.isVideo === 1
                    || smbBackend.isLikelyVideoFile(entry.name)
            if (!imageEntry && !videoEntry) {
                continue
            }

            var rawPath = cleanedValue(entry.path)
            var cleanPath = normalizedQueuePath(rawPath)
            var item = {
                mediaType: imageEntry ? "picture" : "video",
                kind: "smb",
                host: cleanedValue(host),
                port: port > 0 ? port : 445,
                share: cleanedValue(share),
                path: rawPath,
                domain: cleanedValue(domain),
                username: cleanedValue(username),
                password: password || "",
                guest: guest === true,
                size: entry.size > 0 ? entry.size : 0,
                title: cleanedValue(entry.name)
            }

            if (cleanPath === cleanSelectedPath
                    || (selected < 0
                        && selectedLeaf.length > 0
                        && queuePathLeaf(cleanPath) === selectedLeaf)) {
                selected = queue.length
            }
            queue.push(item)
        }

        folderMediaQueue = queue
        folderMediaQueueIndex = selected
    }

    function queueIndexForPath(queue, path) {
        var cleanPath = normalizedQueuePath(path)
        var leaf = queuePathLeaf(path)
        for (var i = 0; i < queue.length; ++i) {
            var item = queue[i]
            if (!item || !item.path) {
                continue
            }
            var candidate = normalizedQueuePath(item.path)
            if (candidate === cleanPath
                    || (leaf.length > 0 && queuePathLeaf(candidate) === leaf)) {
                return i
            }
        }
        return -1
    }

    function syncSmbQueueIndices(path, mediaType) {
        var folderIndex = queueIndexForPath(folderMediaQueue, path)
        if (folderIndex >= 0) {
            folderMediaQueueIndex = folderIndex
        }

        if (mediaType === "picture") {
            var pictureIndex = queueIndexForPath(pictureQueue, path)
            if (pictureIndex >= 0) {
                pictureQueueIndex = pictureIndex
            }
        } else if (mediaType === "video") {
            var videoIndex = queueIndexForPath(playbackQueue, path)
            if (videoIndex >= 0) {
                playbackQueueIndex = videoIndex
            }
        }
    }

    function openFolderMediaQueueIndex(index, stayOnCastPage) {
        if (index < 0 || index >= folderMediaQueue.length) {
            return false
        }

        var item = folderMediaQueue[index]
        if (!item || item.kind !== "smb") {
            return false
        }

        var wasCasting = castMode && castManager.connected
        if (wasCasting
                && item.mediaType === "video"
                && !castVideoFormatSupported(item.title, item.path)) {
            folderMediaQueueIndex = index
            castTargetKind = "video"
            return rejectUnsupportedCastVideo(item.title)
        }

        folderMediaQueueIndex = index
        keepCastControlPageDuringQueueSwitch = stayOnCastPage === true
        remoteQueueSwitch = wasCasting

        if (item.mediaType === "picture") {
            castTargetKind = "picture"
            var pictureOpened = openSmbPicture(item.host, item.port, item.share, item.path,
                                               item.domain, item.username, item.password,
                                               item.guest, item.size, item.title)
            remoteQueueSwitch = false
            keepCastControlPageDuringQueueSwitch = false
            return pictureOpened
        }

        castPictureSlideshowRunning = false
        castTargetKind = "video"
        var videoOpened = openSmbFile(item.host, item.port, item.share, item.path,
                                      item.domain, item.username, item.password,
                                      item.guest, item.size, item.title, 0)
        remoteQueueSwitch = false
        keepCastControlPageDuringQueueSwitch = false

        if (videoOpened && wasCasting) {
            return castCurrentVideoToConnectedDevice(0)
        }
        return videoOpened
    }

    function showPreviousVideoControl() {
        if (castFolderNavigationActive && videoCastActive) {
            return openFolderMediaQueueIndex(folderMediaQueueIndex - 1, false)
        }
        return playPreviousVideo()
    }

    function showNextVideoControl() {
        if (castFolderNavigationActive && videoCastActive) {
            return openFolderMediaQueueIndex(folderMediaQueueIndex + 1, false)
        }
        return playNextVideo()
    }

    function showPreviousPictureControl() {
        castPictureSlideshowRunning = false
        if (castFolderNavigationActive && castActivePicture) {
            return openFolderMediaQueueIndex(folderMediaQueueIndex - 1, false)
        }
        return showPreviousPicture()
    }

    function showNextPictureControl() {
        castPictureSlideshowRunning = false
        if (castFolderNavigationActive && castActivePicture) {
            return openFolderMediaQueueIndex(folderMediaQueueIndex + 1, false)
        }
        return showNextPicture()
    }

    function showPreviousCastMediaFromControlPage() {
        castPictureSlideshowRunning = false
        if (castFolderNavigationActive) {
            return openFolderMediaQueueIndex(folderMediaQueueIndex - 1, true)
        }
        if (castActivePicture) {
            return showPreviousPicture()
        }
        return playPreviousVideo()
    }

    function showNextCastMediaFromControlPage() {
        castPictureSlideshowRunning = false
        if (castFolderNavigationActive) {
            return openFolderMediaQueueIndex(folderMediaQueueIndex + 1, true)
        }
        if (castActivePicture) {
            return showNextPicture()
        }
        return playNextVideo()
    }

    function advanceCastPictureSlideshow() {
        if (!castPictureSlideshowRunning
                || !castMode
                || !castActivePicture
                || pictureQueue.length < 2) {
            castPictureSlideshowRunning = false
            return false
        }

        if (pictureQueueIndex < 0) {
            pictureQueueIndex = queueIndexForPath(pictureQueue, currentPictureSmbPath)
        }

        var nextIndex = pictureQueueIndex + 1
        if (nextIndex >= pictureQueue.length) {
            nextIndex = 0
        }

        keepCastControlPageDuringQueueSwitch = true
        var advanced = openPictureQueueIndex(nextIndex)
        keepCastControlPageDuringQueueSwitch = false
        return advanced
    }

    function openPictureQueueIndex(index) {
        if (index < 0 || index >= pictureQueue.length) {
            return false
        }

        var item = pictureQueue[index]
        pictureQueueIndex = index
        if (item.kind === "smb") {
            return openSmbPicture(item.host, item.port, item.share, item.path,
                                  item.domain, item.username, item.password,
                                  item.guest, item.size, item.title)
        }

        return false
    }

    function showPreviousPicture() {
        return openPictureQueueIndex(pictureQueueIndex - 1)
    }

    function showNextPicture() {
        return openPictureQueueIndex(pictureQueueIndex + 1)
    }

    function setSmbPlaybackQueueFromModel(model, selectedPath, host, port, share, domain, username, password, guest) {
        var queue = []
        var selected = -1
        var cleanSelectedPath = normalizedQueuePath(selectedPath)
        var selectedLeaf = queuePathLeaf(selectedPath)

        if (!model || model.count === undefined) {
            clearPlaybackQueue()
            return
        }

        for (var i = 0; i < model.count; ++i) {
            var entry = model.get(i)
            if (!entry || entry.isDirectory === true || entry.isDirectory === 1) {
                continue
            }
            if (!(entry.isVideo === true || entry.isVideo === 1 || smbBackend.isLikelyVideoFile(entry.name))) {
                continue
            }

            var rawPath = cleanedValue(entry.path)
            var cleanPath = normalizedQueuePath(rawPath)
            var item = {
                kind: "smb",
                host: cleanedValue(host),
                port: port > 0 ? port : 445,
                share: cleanedValue(share),
                path: rawPath,
                domain: cleanedValue(domain),
                username: cleanedValue(username),
                password: password || "",
                guest: guest === true,
                size: entry.size > 0 ? entry.size : 0,
                title: cleanedValue(entry.name)
            }

            if (cleanPath === cleanSelectedPath
                    || (selected < 0
                        && selectedLeaf.length > 0
                        && queuePathLeaf(cleanPath) === selectedLeaf)) {
                selected = queue.length
            }
            queue.push(item)
        }

        playbackQueue = queue
        playbackQueueIndex = selected
    }

    function playQueueIndex(index) {
        if (index < 0 || index >= playbackQueue.length) {
            return false
        }

        var wasCasting = videoCastActive && castManager.connected
        var item = playbackQueue[index]
        playbackQueueIndex = index

        // Keep the current Cast session alive across Previous/Next/auto-next.
        // This mirrors openFolderMediaQueueIndex(): playSource() must not reset
        // local playback adjustments while we are preparing a remote queue
        // replacement, and castCurrentVideoToConnectedDevice() will reuse the
        // receiver's confirmed current volume through replaceMediaWithVolume().
        if (wasCasting) {
            castTargetKind = "video"
            remoteQueueSwitch = true
            keepCastControlPageDuringQueueSwitch = true
        }

        var opened = false
        if (item.kind === "smb") {
            opened = openSmbFile(item.host, item.port, item.share, item.path,
                                 item.domain, item.username, item.password,
                                 item.guest, item.size, item.title, 0)
        } else if (item.kind === "rememberedSmb") {
            opened = openRememberedSmbFromUrl(
                        item.url,
                        item.title,
                        0,
                        true)
        } else if (item.kind === "local") {
            openMedia(item.url, item.title, 0, true)
            opened = true
        }

        remoteQueueSwitch = false
        keepCastControlPageDuringQueueSwitch = false

        if (opened && wasCasting) {
            lastKnownPosition = 0
            console.log("SailVideo Cast queue: replacing media in existing session; "
                        + "receiverVolume=" + castManager.volumePercent)
            return castCurrentVideoToConnectedDevice(0)
        }

        return opened
    }

    function playPreviousVideo() {
        return playQueueIndex(playbackQueueIndex - 1)
    }

    function playNextVideo() {
        return playQueueIndex(playbackQueueIndex + 1)
    }

    function storedSourceSize(url) {
        if (playbackHistory
                && typeof playbackHistory.sourceSizeForUrl === "function") {
            return playbackHistory.sourceSizeForUrl(url)
        }

        return 0
    }

    function logHistoryState(prefix) {
        console.log(prefix + ": historyUrl=" + playbackHistory.latestUrlValue()
                    + " historyTitle=" + playbackHistory.latestTitleValue()
                    + " historyPosition=" + playbackHistory.latestPositionValue()
                    + " storage=" + playbackHistory.storagePath)
    }

    function openNetworkUrl(mediaUrl, title, resumePosition) {
        clearPlaybackQueue()
        clearPictureQueue()
        clearFolderMediaQueue()
        var playbackUrl = networkSources.normalizedUrl(mediaUrl)
        if (!playbackUrl || playbackUrl.length === 0) {
            playbackError = networkSources.lastError
            playbackStatus = playbackError
            return false
        }

        pendingNetworkSourceUrl = playbackUrl
        pendingNetworkTitle = cleanedValue(title)
        pendingNetworkResumePosition = resumePosition !== undefined && resumePosition !== null
                ? Math.max(0, resumePosition)
                : playbackHistory.resumePosition(playbackUrl)

        playbackError = ""
        playbackStatus = qsTr("Downloading URL")
        playerSuspended = false
        playbackCompleted = false
        pendingResumeSeek = false
        pendingResumeAttempts = 0
        lastKnownPosition = pendingNetworkResumePosition
        currentMediaUrl = playbackUrl
        currentPlaybackUrl = ""
        currentMediaTitle = playbackHistory.titleForUrl(playbackUrl,
                                                        pendingNetworkTitle.length > 0
                                                        ? pendingNetworkTitle
                                                        : playbackUrl)
        currentUsesStreamBridge = true
        currentSourceKind = "network"

        if (!pageStack.currentPage
                || pageStack.currentPage.objectName !== "playerPage") {
            pageStack.push(Qt.resolvedUrl("pages/PlayerPage.qml"))
        }

        bindUrlDownloadCache()
        if (!hasUrlDownloadCache()) {
            playbackError = qsTr("URL playback helper is unavailable. The installed executable is older than the QML files; fully rebuild and reinstall SailVideo.")
            playbackStatus = playbackError
            console.warn("SailVideo: URL download cache helper is missing from the QML context")
            return false
        }

        if (!urlDownloadCacheObject.prepare(playbackUrl)) {
            playbackError = urlDownloadCacheObject.lastError
            playbackStatus = playbackError
            return false
        }

        return true
    }

    function playPreparedNetworkUrl(sourceUrl, cachedFileUrl) {
        if (cleanedValue(sourceUrl) !== pendingNetworkSourceUrl) {
            return false
        }

        var streamUrl = localFileStreamServer.streamUrlForLocalFile(cachedFileUrl)
        if (!streamUrl || streamUrl.length === 0) {
            playbackError = localFileStreamServer.lastError
            playbackStatus = playbackError
            return false
        }

        var title = pendingNetworkTitle.length > 0
                ? pendingNetworkTitle
                : currentMediaTitle
        var resume = pendingNetworkResumePosition
        pendingNetworkSourceUrl = ""
        pendingNetworkTitle = ""
        pendingNetworkResumePosition = 0

        playSource(sourceUrl, streamUrl, title, resume, true, "network")
        return true
    }

    function openHistoryEntry(mediaUrl, title, resumePosition) {
        clearPlaybackQueue()
        clearPictureQueue()
        clearFolderMediaQueue()
        if (isNetworkUrl(mediaUrl)) {
            openNetworkUrl(mediaUrl, title, resumePosition)
        } else if (isSmbUrl(mediaUrl)) {
            restoreSmbPlaybackQueueFromHistory(mediaUrl)
            openRememberedSmbFromUrl(mediaUrl, title, resumePosition, true)
        } else {
            openMedia(mediaUrl, title, resumePosition)
        }
    }

    function normalizedNasPathForMatch(value) {
        var text = cleanedValue(value).replace(/\\/g, "/")
        while (text.length > 0 && text.charAt(0) === "/") {
            text = text.substring(1)
        }
        while (text.length > 0 && text.charAt(text.length - 1) === "/") {
            text = text.substring(0, text.length - 1)
        }
        return text
    }

    function findNasSourceIndexForPath(host, port, share, path) {
        var cleanHost = cleanedValue(host).toLowerCase()
        var cleanPort = port > 0 ? port : 445
        var cleanShare = cleanedValue(share).toLowerCase()
        var cleanPath = normalizedNasPathForMatch(path)
        var bestIndex = -1
        var bestRootLength = -1

        for (var i = 0; i < nasSources.count; ++i) {
            if (cleanedValue(nasSources.hostAt(i)).toLowerCase() !== cleanHost
                    || nasSources.portAt(i) !== cleanPort
                    || cleanedValue(nasSources.shareAt(i)).toLowerCase() !== cleanShare) {
                continue
            }

            var candidateRoot = normalizedNasPathForMatch(nasSources.pathAt(i))
            var containsPath = candidateRoot.length === 0
                    || cleanPath === candidateRoot
                    || cleanPath.indexOf(candidateRoot + "/") === 0
            if (containsPath && candidateRoot.length > bestRootLength) {
                bestIndex = i
                bestRootLength = candidateRoot.length
            }
        }

        return bestIndex
    }

    function openRememberedSmbFromUrl(mediaUrl, title, resumePosition, showBrowserWhenPasswordMissing) {
        var parsed = smbBackend.parseSmbUrl(mediaUrl)
        if (!parsed.valid) {
            playbackError = qsTr("The remembered SMB video location is invalid.")
            playbackStatus = playbackError
            return false
        }

        var sourceIndex = findNasSourceIndexForPath(
                    parsed.host, parsed.port, parsed.share, parsed.path)
        var sourceTitle = sourceIndex >= 0 ? nasSources.nameAt(sourceIndex) : parsed.host + "/" + parsed.share
        var sourceDomain = sourceIndex >= 0 ? nasSources.domainAt(sourceIndex) : ""
        var sourceUsername = sourceIndex >= 0 ? nasSources.usernameAt(sourceIndex) : ""
        var sourceGuest = sourceIndex >= 0 ? nasSources.guestAt(sourceIndex) : false
        var sourcePassword = sourceGuest ? "" : smbCredentialStore.passwordFor(parsed.host,
                                                                                 parsed.port,
                                                                                 parsed.share,
                                                                                 sourceDomain,
                                                                                 sourceUsername,
                                                                                 sourceGuest)

        if (!sourceGuest && sourcePassword.length === 0) {
            playbackError = qsTr("Open the NAS source and enter the password to resume this SMB video.")
            playbackStatus = playbackError
            if (showBrowserWhenPasswordMissing === true) {
                pageStack.push(Qt.resolvedUrl("pages/NasBrowserPage.qml"),
                               { sourceTitle: sourceTitle,
                                 host: parsed.host,
                                 port: parsed.port,
                                 share: parsed.share,
                                 domain: sourceDomain,
                                 username: sourceUsername,
                                 guest: sourceGuest,
                                 currentPath: sourceIndex >= 0 ? nasSources.pathAt(sourceIndex) : "",
                                 sourceRootPath: sourceIndex >= 0 ? nasSources.pathAt(sourceIndex) : "",
                                 sourceRootLocked: true })
            }
            return false
        }

        return openSmbFile(parsed.host, parsed.port, parsed.share, parsed.path,
                           sourceDomain, sourceUsername, sourcePassword, sourceGuest,
                           0,
                           title && title.length > 0 ? title : parsed.fileName, resumePosition)
    }

    function openMedia(mediaUrl, title, resumePosition, preserveQueue) {
        if (preserveQueue !== true) {
            clearPlaybackQueue()
            clearPictureQueue()
            clearFolderMediaQueue()
        }

        var replaceConnectedCast = castManager.connected
                && !castManager.disconnecting
                && !remoteQueueSwitch
        if (replaceConnectedCast) {
            castTargetKind = "video"
            remoteQueueSwitch = true
        }

        playSource(mediaUrl, mediaUrl, title, resumePosition, false)

        if (replaceConnectedCast) {
            remoteQueueSwitch = false
            console.log("SailVideo Cast selection: replacing connected receiver "
                        + "with directly selected local video")
            return castCurrentVideoToConnectedDevice(
                        Math.max(0, lastKnownPosition))
        }

        return true
    }

    function openLocalFileThroughBridge(mediaUrl, title, resumePosition) {
        clearPlaybackQueue()
        clearPictureQueue()
        clearFolderMediaQueue()
        var sourceUrl = normalizedMediaUrl(mediaUrl)
        if (sourceUrl.length === 0) {
            return
        }

        var streamUrl = localFileStreamServer.streamUrlForLocalFile(sourceUrl)
        if (!streamUrl || streamUrl.length === 0) {
            playbackError = localFileStreamServer.lastError
            playbackStatus = playbackError
            return
        }

        playSource(sourceUrl, streamUrl, title, resumePosition, true)
    }

    function openSmbPicture(host, port, share, path, domain, username, password, guest, size, title) {
        var cleanPath = cleanedValue(path)
        var pictureTitle = cleanedValue(title)
        if (pictureTitle.length === 0) {
            pictureTitle = cleanPath.length > 0 ? cleanPath.substring(cleanPath.lastIndexOf("/") + 1) : qsTr("Picture")
        }

        if (hasMedia && !playerSuspended) {
            suspendPlayback()
        }

        var streamUrl = localFileStreamServer.streamUrlForSmbFile(
                    host, port, share, cleanPath, domain, username, password, guest, size, pictureTitle)
        if (!streamUrl || streamUrl.length === 0) {
            playbackError = localFileStreamServer.lastError
            playbackStatus = playbackError
            return false
        }

        currentPictureKind = "smb"
        currentPictureSmbHost = cleanedValue(host)
        currentPictureSmbPort = port > 0 ? port : 445
        currentPictureSmbShare = cleanedValue(share)
        currentPictureSmbPath = cleanPath
        currentPictureSmbDomain = cleanedValue(domain)
        currentPictureSmbUsername = cleanedValue(username)
        currentPictureSmbPassword = password || ""
        currentPictureSmbGuest = guest === true
        currentPictureSmbSize = localFileStreamServer.lastResolvedSize > 0
                ? localFileStreamServer.lastResolvedSize
                : (size > 0 ? size : 0)
        clearUnsupportedCastVideo()
        currentPictureTitle = pictureTitle
        currentPictureSource = streamUrl
        syncSmbQueueIndices(cleanPath, "picture")

        if (!keepCastControlPageDuringQueueSwitch
                && (!pageStack.currentPage
                    || pageStack.currentPage.objectName !== "pictureViewerPage")) {
            pageStack.push(Qt.resolvedUrl("pages/PictureViewerPage.qml"))
        }

        if (castMode
                && castTargetKind === "picture"
                && castManager.connected) {
            castCurrentPictureToConnectedDevice()
        }

        return true
    }

    function openSmbFile(host, port, share, path, domain, username, password, guest, size, title, resumePosition) {
        var cleanPath = cleanedValue(path)
        var fileTitle = cleanedValue(title)
        if (fileTitle.length === 0) {
            fileTitle = cleanPath.length > 0 ? cleanPath.substring(cleanPath.lastIndexOf("/") + 1) : qsTr("SMB video")
        }

        var sourceUrl = smbBackend.smbUrlForFile(host, port, share, cleanPath)
        if (!sourceUrl || sourceUrl.length === 0) {
            playbackError = qsTr("The SMB file location is incomplete.")
            playbackStatus = playbackError
            return false
        }

        var streamUrl = localFileStreamServer.streamUrlForSmbFile(
                    host, port, share, cleanPath, domain, username, password, guest, size, fileTitle)
        if (!streamUrl || streamUrl.length === 0) {
            playbackError = localFileStreamServer.lastError
            playbackStatus = playbackError
            return false
        }

        currentSmbHost = cleanedValue(host)
        currentSmbPort = port > 0 ? port : 445
        currentSmbShare = cleanedValue(share)
        currentSmbPath = cleanPath
        currentSmbDomain = cleanedValue(domain)
        currentSmbUsername = cleanedValue(username)
        currentSmbPassword = password || ""
        currentSmbGuest = guest === true
        // This is only a hint for later token creation. Each SMB HTTP token
        // verifies the open file handle's real end-of-file before serving.
        currentSmbSize = size > 0 ? size : 0
        syncSmbQueueIndices(cleanPath, "video")

        var replaceConnectedCast = castManager.connected
                && !castManager.disconnecting
                && !remoteQueueSwitch
        if (replaceConnectedCast) {
            castTargetKind = "video"
            remoteQueueSwitch = true
        }

        playSource(sourceUrl, streamUrl, fileTitle, resumePosition, true, "smb")
        persistSmbPlaybackQueueSnapshot(sourceUrl)

        if (replaceConnectedCast) {
            remoteQueueSwitch = false
            console.log("SailVideo Cast selection: replacing connected receiver "
                        + "with directly selected SMB video")
            return castCurrentVideoToConnectedDevice(
                        Math.max(0, lastKnownPosition))
        }

        return true
    }

    function playSource(sourceUrl, playbackUrl, title, resumePosition, usesStreamBridge, sourceKind) {
        var cleanSourceUrl = normalizedMediaUrl(sourceUrl)
        var cleanPlaybackUrl = normalizedMediaUrl(playbackUrl)
        if (cleanSourceUrl.length === 0 || cleanPlaybackUrl.length === 0) {
            return
        }

        if ((aviCastProgressiveSession || aviCastGrowingFileUrl.length > 0)
                && currentMediaUrl.length > 0
                && currentMediaUrl !== cleanSourceUrl) {
            releasePreparedAviCache()
        }

        if (aviCastPending
                && aviCastPendingSourceKey.length > 0
                && aviCastPendingSourceKey !== cleanSourceUrl) {
            castMediaPreparer.cancel()
            resetPendingAviCast()
        }

        var resume = 0
        if (resumePosition !== undefined && resumePosition !== null) {
            resume = Math.max(0, resumePosition)
        } else {
            resume = playbackHistory.resumePosition(cleanSourceUrl)
        }

        clearUnsupportedCastVideo()
        playbackError = ""
        playbackStatus = qsTr("Opening")
        playerSuspended = false
        playbackCompleted = false
        pendingResumePosition = resume
        pendingResumeSeek = resume > 5000
        pendingResumeAttempts = 0
        pendingResumeLastAttemptMs = 0
        lastKnownPosition = resume
        currentMediaUrl = cleanSourceUrl
        currentPlaybackUrl = cleanPlaybackUrl
        currentMediaTitle = playbackHistory.titleForUrl(cleanSourceUrl, cleanedValue(title))
        currentUsesStreamBridge = usesStreamBridge === true
        currentSourceKind = sourceKind && sourceKind.length > 0
                ? sourceKind
                : (usesStreamBridge === true ? "bridge" : (isNetworkUrl(cleanSourceUrl) ? "network" : "local"))
        if (currentSourceKind !== "smb") {
            currentSmbHost = ""
            currentSmbPort = 445
            currentSmbShare = ""
            currentSmbPath = ""
            currentSmbDomain = ""
            currentSmbUsername = ""
            currentSmbPassword = ""
            currentSmbGuest = true
            currentSmbSize = 0
        }

        // Do not preroll a normal playback source before PlayerPage has
        // attached its VideoOutput. Explicit play() loads the source instead.
        // Keep autoload enabled for receiver-owned metadata-only source swaps.
        var restoreAutoLoad = !remoteQueueSwitch && mediaPlayer.autoLoad
        if (restoreAutoLoad) {
            mediaPlayer.autoLoad = false
            console.log("SailVideo playback: deferring media load until explicit play")
        }
        try {
            resetAviLocalSeek()
            if (remoteQueueSwitch) {
                // The receiver owns playback during a remote queue change. Avoid
                // explicitly stopping and clearing the local QtMultimedia source:
                // assigning the new source already performs one orderly teardown.
                // This also keeps the new item's metadata available for Cast
                // compatibility checks without sending repeated STOPPING commands
                // through gst-droid/MediaCodec.
                playerSuspended = true
                pendingResumeSeek = false
                pendingResumeAttempts = 0
                resumeSeekTimer.stop()
                console.log("SailVideo Cast queue: single suspended local source swap")
                mediaPlayer.source = currentPlaybackUrl
            } else {
                mediaPlayer.stop()
                resetPlaybackAdjustmentsForNewVideo()
                mediaPlayer.source = ""
                mediaPlayer.source = currentPlaybackUrl
            }

            playbackHistory.addOrUpdate(currentMediaUrl,
                                        currentMediaTitle,
                                        0,
                                        resume)

            if (!keepCastControlPageDuringQueueSwitch
                    && (!pageStack.currentPage
                        || pageStack.currentPage.objectName !== "playerPage")) {
                pageStack.push(Qt.resolvedUrl("pages/PlayerPage.qml"))
            }

            if (!remoteQueueSwitch) {
                mediaPlayer.play()
            } else {
                playerSuspended = true
                pendingResumeSeek = false
                pendingResumeAttempts = 0
            }

            if (pendingResumeSeek) {
                resumeSeekTimer.restart()
            }
        } finally {
            // Also restore the previous setting if opening the player page fails.
            if (restoreAutoLoad) {
                mediaPlayer.autoLoad = true
            }
        }
    }

    function resumeCurrentMedia() {
        if (!hasMedia) {
            return
        }

        var resume = lastKnownPosition > 0
                ? lastKnownPosition
                : playbackHistory.resumePosition(currentMediaUrl)

        if (currentSourceKind === "smb") {
            if (!currentSmbGuest && currentSmbPassword.length === 0) {
                openRememberedSmbFromUrl(currentMediaUrl, currentMediaTitle, resume, true)
            } else {
                if (currentSmbSize <= 0) {
                    currentSmbSize = storedSourceSize(currentMediaUrl)
                }
                openSmbFile(currentSmbHost, currentSmbPort, currentSmbShare, currentSmbPath,
                            currentSmbDomain, currentSmbUsername, currentSmbPassword,
                            currentSmbGuest, currentSmbSize, currentMediaTitle, resume)
            }
        } else if (currentUsesStreamBridge) {
            openLocalFileThroughBridge(currentMediaUrl, currentMediaTitle, resume)
        } else if (isNetworkUrl(currentMediaUrl)) {
            openNetworkUrl(currentMediaUrl, currentMediaTitle, resume)
        } else {
            openMedia(currentMediaUrl, currentMediaTitle, resume)
        }
    }

    function restoreLastPlayedFromHistory() {
        var url = playbackHistory.latestUrlValue()
        console.log("SailVideo restoreLastPlayedFromHistory url=" + url
                    + " hasMedia=" + hasMedia)
        if (!url || url.length === 0 || hasMedia) {
            return
        }

        currentMediaUrl = url
        currentPlaybackUrl = ""
        currentMediaTitle = playbackHistory.latestTitleValue()
        lastKnownPosition = playbackHistory.latestPositionValue()
        pendingResumePosition = lastKnownPosition
        pendingResumeSeek = false
        pendingResumeAttempts = 0
        playerSuspended = true
        playbackCompleted = false
        playbackError = ""

        if (isSmbUrl(url)) {
            var parsed = smbBackend.parseSmbUrl(url)
            currentSourceKind = "smb"
            currentUsesStreamBridge = true
            currentSmbHost = parsed.host || ""
            currentSmbPort = parsed.port || 445
            currentSmbShare = parsed.share || ""
            currentSmbPath = parsed.path || ""
            currentSmbSize = 0
            var sourceIndex = nasSources.indexForLocation(currentSmbHost, currentSmbPort, currentSmbShare)
            currentSmbDomain = sourceIndex >= 0 ? nasSources.domainAt(sourceIndex) : ""
            currentSmbUsername = sourceIndex >= 0 ? nasSources.usernameAt(sourceIndex) : ""
            currentSmbGuest = sourceIndex >= 0 ? nasSources.guestAt(sourceIndex) : false
            currentSmbPassword = currentSmbGuest
                    ? ""
                    : smbCredentialStore.passwordFor(currentSmbHost, currentSmbPort, currentSmbShare,
                                                     currentSmbDomain, currentSmbUsername, currentSmbGuest)
            restoreSmbPlaybackQueueFromHistory(url)
            playbackStatus = currentSmbGuest || currentSmbPassword.length > 0
                    ? qsTr("Ready to resume")
                    : qsTr("Password needed")
        } else if (isNetworkUrl(url)) {
            currentSourceKind = "network"
            currentUsesStreamBridge = false
            playbackStatus = qsTr("Ready to resume")
        } else {
            currentSourceKind = localFileStreamServer.isLocalFile(url) ? "local" : "local"
            currentUsesStreamBridge = false
            playbackStatus = qsTr("Ready to resume")
        }
    }

    function suspendPlayback() {
        if (videoCastActive) {
            savePlaybackPosition(false)
            return
        }

        if (!hasMedia || playerSuspended) {
            return
        }

        resetAviLocalSeek()
        savePlaybackPosition(false)
        if (mediaPlayer.position > 0) {
            lastKnownPosition = mediaPlayer.position
        }

        pendingResumeSeek = false
        pendingResumeAttempts = 0
        resumeSeekTimer.stop()
        playerSuspended = true

        if (mediaPlayer.playbackState !== MediaPlayer.StoppedState
                || currentPlaybackUrl.length > 0) {
            mediaPlayer.pause()
            mediaPlayer.stop()
            mediaPlayer.source = ""
        }

        if (!playbackCompleted) {
            playbackStatus = qsTr("Paused")
        }
    }

    function savePlaybackPosition(completed) {
        if (!hasMedia) {
            return
        }

        if (!completed && pendingResumeSeek && !videoCastActive) {
            return
        }

        var videoCast = videoCastActive
        var durationToSave = videoCast
                ? playbackDuration()
                : mediaPlayer.duration
        var positionToSave = completed
                ? 0
                : (videoCast ? playbackPosition() : mediaPlayer.position)

        if (!completed && positionToSave <= 0 && lastKnownPosition > 0) {
            positionToSave = lastKnownPosition
        }

        if (!completed && positionToSave > 0) {
            lastKnownPosition = positionToSave
        }

        playbackHistory.updatePosition(currentMediaUrl,
                                       durationToSave,
                                       positionToSave)
    }

    function tryPendingResumeSeek() {
        if (!pendingResumeSeek || pendingResumePosition <= 0 || playerSuspended) {
            resumeSeekTimer.stop()
            return
        }

        var target = pendingResumePosition
        if (mediaPlayer.duration > 0) {
            target = Math.min(target, Math.max(0, mediaPlayer.duration - 1000))
        }

        if (Math.abs(mediaPlayer.position - target) < 1500) {
            pendingResumeSeek = false
            pendingResumeAttempts = 0
            pendingResumeLastAttemptMs = 0
            lastKnownPosition = target
            resumeSeekTimer.stop()
            updatePlaybackStatus()
            return
        }

        // Do not hammer a cold SMB Range bridge with a new seek every 300 ms.
        // One seek can itself cause several demuxer HTTP probes/ranges.
        var now = Date.now()
        if (pendingResumeLastAttemptMs > 0
                && now - pendingResumeLastAttemptMs < 1500) {
            resumeSeekTimer.restart()
            return
        }

        var readyForSeek = mediaPlayer.seekable
                || mediaPlayer.status === MediaPlayer.Loaded
                || mediaPlayer.status === MediaPlayer.Buffered
                || mediaPlayer.status === MediaPlayer.Buffering
                || mediaPlayer.playbackState === MediaPlayer.PlayingState

        if (!readyForSeek) {
            resumeSeekTimer.restart()
            return
        }

        ++pendingResumeAttempts
        if (pendingResumeAttempts > 8) {
            pendingResumeSeek = false
            pendingResumeAttempts = 0
            pendingResumeLastAttemptMs = 0
            resumeSeekTimer.stop()
            updatePlaybackStatus()
            return
        }

        pendingResumeLastAttemptMs = now
        lastKnownPosition = target

        if (isAviVideo(currentMediaTitle, currentMediaUrl)) {
            // The same avidemux deadlock can occur during automatic resume.
            // Route resume through the pause -> settle -> seek -> resume path
            // instead of repeatedly issuing seeks while the AVI is playing.
            if (aviLocalSeekPending) {
                resumeSeekTimer.stop()
                return
            }
            startAviLocalSeek(target, true, true)
            resumeSeekTimer.stop()
            return
        }

        mediaPlayer.seek(target)
        resumeSeekTimer.restart()
    }

    function updatePlaybackStatus() {
        if (playbackError.length > 0) {
            playbackStatus = playbackError
            return
        }

        if (aviLocalSeekPending) {
            playbackStatus = aviLocalSeekIsResume ? qsTr("Resuming") : qsTr("Seeking")
            return
        }

        if (videoCastActive) {
            playbackStatus = castManager.statusText.length > 0
                    ? castManager.statusText
                    : qsTr("Casting to %1").arg(
                          castManager.deviceName.length > 0
                          ? castManager.deviceName
                          : (castLastDeviceName.length > 0
                             ? castLastDeviceName
                             : qsTr("Chromecast")))
            return
        }

        if (pendingResumeSeek) {
            playbackStatus = qsTr("Resuming")
            return
        }

        if (playerSuspended) {
            playbackStatus = playbackCompleted ? qsTr("Finished") : qsTr("Paused")
            return
        }

        switch (mediaPlayer.status) {
        case MediaPlayer.NoMedia:
            playbackStatus = ""
            break
        case MediaPlayer.Loading:
            playbackStatus = qsTr("Loading")
            break
        case MediaPlayer.Loaded:
            playbackStatus = mediaPlayer.playbackState === MediaPlayer.PausedState
                    ? qsTr("Paused")
                    : ""
            break
        case MediaPlayer.Buffering:
            playbackStatus = qsTr("Buffering")
            break
        case MediaPlayer.Stalled:
            playbackStatus = qsTr("Playback stalled")
            break
        case MediaPlayer.EndOfMedia:
            playbackStatus = qsTr("Finished")
            break
        case MediaPlayer.InvalidMedia:
            playbackStatus = qsTr("This video could not be played")
            break
        default:
            if (mediaPlayer.playbackState === MediaPlayer.PausedState) {
                playbackStatus = qsTr("Paused")
            } else {
                playbackStatus = ""
            }
            break
        }
    }

    Connections {
        target: castMediaPreparer

        onReady: {
            appWindow.completePreparedAviCast(sourceKey, fileUrl, contentType)
        }

        onTranscodingStarted: {
            if (appWindow.aviCastPending
                    && sourceKey === appWindow.aviCastPendingSourceKey) {
                appWindow.aviCastTranscoding = true
                appWindow.playbackError = ""
                appWindow.playbackStatus = appWindow.castCompatibilityTranscodePending
                        ? qsTr("Transcoding video for Chromecast")
                        : qsTr("Transcoding AVI for Chromecast")
            }
        }

        onTranscodeProgress: {
            if (appWindow.aviCastPending
                    && !appWindow.aviCastStreamingStarted
                    && sourceKey === appWindow.aviCastPendingSourceKey) {
                appWindow.playbackStatus = appWindow.castCompatibilityTranscodePending
                        ? qsTr("Transcoding video for Chromecast (%1)")
                              .arg(appWindow.formatBytes(bytesWritten))
                        : qsTr("Transcoding AVI for Chromecast (%1 buffered)")
                              .arg(appWindow.formatBytes(bytesWritten))
            }
        }

        onTranscodeStreamReady: {
            if (!appWindow.castCompatibilityTranscodePending) {
                appWindow.startStreamingPreparedAviCast(sourceKey,
                                                        fileUrl,
                                                        contentType)
                return
            }

            // Generic MP4 WebM starts at source time zero. A growing stream
            // has no Range support yet, so use progressive LOAD only for a
            // near-zero handoff. Mid-video handoff keeps r14 behaviour and
            // waits for the completed seekable WebM.
            if (appWindow.aviCastPendingPosition <= 2000) {
                console.log("SailVideo Cast compatibility: startup buffer ready; "
                            + "starting progressive WebM")
                appWindow.startStreamingPreparedAviCast(sourceKey,
                                                        fileUrl,
                                                        contentType)
            } else {
                console.log("SailVideo Cast compatibility: startup buffer ready "
                            + "but handoff position is "
                            + appWindow.aviCastPendingPosition
                            + " ms; waiting for completed WebM")
            }
        }

        onFailed: {
            if (appWindow.aviCastPending
                    && sourceKey === appWindow.aviCastPendingSourceKey) {
                if (appWindow.aviCastStreamingStarted
                        && appWindow.aviCastGrowingFileUrl.length > 0) {
                    localFileStreamServer.abortGrowingLocalFile(
                                appWindow.aviCastGrowingFileUrl)
                    if (castManager.connected || castManager.casting) {
                        castManager.disconnectAndStopReceiver()
                    }
                }
                appWindow.failPendingAviCast(message)
                castMediaPreparer.clearPreparedCache()
                appWindow.aviCastStreamingStarted = false
                appWindow.aviCastGrowingFileUrl = ""
            }
        }
    }

    Connections {
        target: castManager

        onConnectedChanged: {
            if (castManager.connected) {
                castRequested = true
                playbackError = ""
                updatePlaybackStatus()
                return
            }

            if (castDisconnectOnly && !castManager.disconnecting) {
                completeCastDisconnectOnly()
                return
            }

            if (castResumeLocalAfterDisconnect && !castManager.disconnecting) {
                completeCastReturnToPhone()
                return
            }

            if (handleCastFailureIfIdle()) {
                return
            }
        }

        onCastingChanged: {
            if (castManager.casting) {
                castRequested = true
                castRejoinPending = false
                if (castManager.mediaInfoKnown && !castManager.imageMedia) {
                    castPictureSlideshowRunning = false
                }
                castLastDeviceName = castManager.deviceName
                castLastHost = castManager.host
                castLastPort = castManager.port > 0 ? castManager.port : 8009
                appSettings.setDetachedCastSession(
                            castLastDeviceName,
                            castLastHost,
                            castLastPort)
            }
            updatePlaybackStatus()
        }

        onMediaInfoChanged: {
            if (castManager.mediaInfoKnown) {
                if (castRejoinPending) {
                    // Rejoin has no page/source intent, so the receiver is the
                    // only authoritative source for the current media type.
                    castTargetKind = castManager.imageMedia ? "picture" : "video"
                }
                if (!castManager.imageMedia) {
                    castPictureSlideshowRunning = false
                }
            }
            updatePlaybackStatus()
        }

        onPlayingChanged: {
            if (videoCastActive && !castManager.playing) {
                var reported = reportedCastPlaybackPosition()
                if (reported > 0 || castEstimatedPosition <= 0) {
                    castEstimatedPosition = reported
                }
            }
            updatePlaybackStatus()
        }

        onPositionChanged: {
            if (videoCastActive && castManager.position >= 0) {
                var reported = reportedCastPlaybackPosition()

                // Receiver currentTime may remain zero or update only
                // sporadically for progressive AVI WebM playback. Do not
                // rewind an advancing local estimate to a stale zero while
                // the receiver is PLAYING.
                if (!castManager.playing
                        || reported > 0
                        || castEstimatedPosition <= 0) {
                    castEstimatedPosition = reported
                }

                lastKnownPosition = castEstimatedPosition
            }
        }

        onStatusTextChanged: {
            if (videoCastActive) {
                updatePlaybackStatus()
            }
        }

        onLastErrorChanged: {
            if (castManager.lastError.length > 0) {
                playbackError = castManager.lastError
                playbackStatus = playbackError
                handleCastFailureIfIdle()
            }
        }

        onPlaybackFinished: {
            if (castActivePicture) {
                return
            }

            var clearPreparedAvi = aviCastProgressiveSession
                    || aviCastGrowingFileUrl.length > 0
            var canAdvance = playbackQueueIndex >= 0
                    && playbackQueueIndex + 1 < playbackQueue.length

            playbackCompleted = true
            lastKnownPosition = 0
            savePlaybackPosition(true)
            playbackStatus = qsTr("Finished on %1").arg(
                        castManager.deviceName.length > 0
                        ? castManager.deviceName
                        : qsTr("Chromecast"))

            if (clearPreparedAvi) {
                releasePreparedAviCache()
            }
            if (canAdvance) {
                castAutoNextVideoTimer.restart()
            }
        }
    }

    // SMB file size is token-scoped inside LocalFileStreamServer. Do not
    // attribute the stream server's global lastResolvedSize to whichever media
    // happens to be current when an older request finishes.

    Connections {
        target: appWindow.urlDownloadCacheObject

        onDownloadProgress: {
            if (cleanedValue(sourceUrl) !== pendingNetworkSourceUrl) {
                return
            }

            if (bytesTotal > 0) {
                playbackStatus = qsTr("Downloading URL: %1 / %2")
                        .arg(formatBytes(bytesReceived))
                        .arg(formatBytes(bytesTotal))
            } else {
                playbackStatus = qsTr("Downloading URL: %1")
                        .arg(formatBytes(bytesReceived))
            }
        }

        onReady: {
            playPreparedNetworkUrl(sourceUrl, fileUrl)
        }

        onFailed: {
            if (cleanedValue(sourceUrl) === pendingNetworkSourceUrl
                    || currentSourceKind === "network") {
                playbackError = message
                playbackStatus = message
            }
        }
    }

    MediaPlayer {
        id: mediaPlayer
        autoLoad: true

        onStatusChanged: {
            if (status === MediaPlayer.EndOfMedia) {
                appWindow.playbackCompleted = true
                appWindow.pendingResumeSeek = false
                appWindow.pendingResumeAttempts = 0
                resumeSeekTimer.stop()
                appWindow.lastKnownPosition = 0
                appWindow.savePlaybackPosition(true)

                // Natural local playback completion should advance through the
                // same folder/video queue used by the Previous/Next controls.
                // Delay slightly so QtMultimedia can finish tearing down the
                // completed AVI pipeline before openMedia() replaces it.
                if (!appWindow.videoCastActive
                        && appWindow.playbackQueueIndex >= 0
                        && appWindow.playbackQueueIndex + 1 < appWindow.playbackQueue.length) {
                    localAutoNextVideoTimer.restart()
                }
            } else if (status !== MediaPlayer.NoMedia) {
                appWindow.playbackCompleted = false
                appWindow.tryPendingResumeSeek()
            }

            appWindow.updatePlaybackStatus()
        }

        onPlaybackStateChanged: {
            if (appWindow.aviLocalSeekPending
                    && appWindow.aviLocalSeekPhase === "pausing"
                    && playbackState === MediaPlayer.PausedState) {
                appWindow.aviLocalSeekPhase = "paused"
                console.log("SailVideo AVI seek: PausedState reached; waiting before seek")
                aviLocalSeekPauseTimer.restart()
            }

            appWindow.updatePlaybackStatus()

            if (playbackState === MediaPlayer.PlayingState
                    && !appWindow.videoCastActive) {
                appWindow.scheduleLocalVolumeReapply()
            } else if (playbackState !== MediaPlayer.PlayingState) {
                localVolumeReapplyTimer.stop()
            }

            if (!appWindow.playerSuspended
                    && !appWindow.aviLocalSeekPending
                    && playbackState !== MediaPlayer.PlayingState
                    && status !== MediaPlayer.NoMedia
                    && status !== MediaPlayer.EndOfMedia) {
                appWindow.savePlaybackPosition(false)
            }
        }

        onPositionChanged: {
            if (appWindow.aviLocalSeekPending
                    && appWindow.aviLocalSeekPhase === "seeking"
                    && Math.abs(position - appWindow.aviLocalSeekTarget) < 7500) {
                console.log("SailVideo AVI seek: target position observed=" + position)
                appWindow.finishAviLocalSeek("position")
            }

            if (appWindow.pendingResumeSeek
                    && Math.abs(position - appWindow.pendingResumePosition) < 1500) {
                appWindow.pendingResumeSeek = false
                appWindow.pendingResumeAttempts = 0
                resumeSeekTimer.stop()
                appWindow.updatePlaybackStatus()
            }

            if (!appWindow.playerSuspended && position > 0) {
                appWindow.lastKnownPosition = position
            }
        }

        onDurationChanged: appWindow.tryPendingResumeSeek()
        onSeekableChanged: appWindow.tryPendingResumeSeek()

        onError: {
            appWindow.playbackError = errorString && errorString.length > 0
                    ? errorString
                    : qsTr("Playback error")
            if (appWindow.playbackError.toLowerCase().indexOf("corrupt") >= 0) {
                appWindow.playbackError = appWindow.playbackError + "\n"
                        + qsTr("The decoder rejected this file. It may be damaged, incomplete, or encoded with an unsupported codec/profile.")
            }
            appWindow.updatePlaybackStatus()
        }
    }

    Timer {
        id: aviCastSeekPrepareTimer
        interval: 1000
        repeat: false
        onTriggered: {
            var target = appWindow.aviCastQueuedSeekTarget
            var seekKey = appWindow.aviCastQueuedSeekKey
            var mediaUrl = appWindow.aviCastQueuedSeekMediaUrl

            appWindow.aviCastQueuedSeekTarget = -1
            appWindow.aviCastQueuedSeekKey = ""
            appWindow.aviCastQueuedSeekMediaUrl = ""

            if (target < 0
                    || seekKey.length === 0
                    || mediaUrl.length === 0
                    || mediaUrl !== appWindow.currentMediaUrl
                    || !appWindow.videoCastActive
                    || !castManager.connected) {
                appWindow.userSeekPending = false
                return
            }

            console.log("SailVideo AVI Cast seek: starting settled generation at "
                        + target + " ms")

            var started = appWindow.prepareAviCast(
                        "seek",
                        castManager.deviceName,
                        castManager.host,
                        castManager.port,
                        target,
                        seekKey)
            if (!started) {
                appWindow.userSeekPending = false
                if (castManager.connected) {
                    castManager.play()
                }
            }
        }
    }

    Timer {
        id: aviCastRetiredStreamCleanupTimer
        interval: 4000
        repeat: false
        onTriggered: {
            if (appWindow.aviCastRetiredGrowingFileUrl.length > 0) {
                localFileStreamServer.abortGrowingLocalFile(
                            appWindow.aviCastRetiredGrowingFileUrl)
                appWindow.aviCastRetiredGrowingFileUrl = ""
            }
        }
    }

    Timer {
        id: castPositionEstimateTimer
        interval: 250
        repeat: true
        running: appWindow.videoCastActive
                 && castManager.playing
                 && !appWindow.castActivePicture
        onTriggered: {
            var nextPosition = appWindow.castEstimatedPosition + interval
            var duration = appWindow.playbackDuration()
            if (duration > 0) {
                nextPosition = Math.min(nextPosition, duration)
            }
            appWindow.castEstimatedPosition = Math.max(0, nextPosition)
            appWindow.lastKnownPosition = appWindow.castEstimatedPosition
        }
    }

    Timer {
        id: castAutoNextVideoTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (appWindow.videoCastActive
                    && appWindow.playbackQueueIndex >= 0
                    && appWindow.playbackQueueIndex + 1 < appWindow.playbackQueue.length) {
                appWindow.playNextVideo()
            }
        }
    }

    Timer {
        id: localAutoNextVideoTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (!appWindow.videoCastActive
                    && appWindow.playbackCompleted
                    && appWindow.playbackQueueIndex >= 0
                    && appWindow.playbackQueueIndex + 1 < appWindow.playbackQueue.length) {
                console.log("SailVideo auto-next: advancing from queue index "
                            + appWindow.playbackQueueIndex
                            + " to " + (appWindow.playbackQueueIndex + 1))
                appWindow.playNextVideo()
            }
        }
    }

    Timer {
        id: resumeSeekTimer
        interval: 500
        repeat: false
        onTriggered: appWindow.tryPendingResumeSeek()
    }

    Timer {
        id: seekSettleTimer
        interval: 650
        repeat: false
        onTriggered: {
            appWindow.userSeekPending = false
            appWindow.updatePlaybackStatus()
        }
    }

    Timer {
        id: aviLocalSeekPauseTimer
        interval: 500
        repeat: false
        onTriggered: appWindow.performAviLocalSeek()
    }

    Timer {
        id: aviLocalSeekCompletionTimer
        interval: 6000
        repeat: false
        onTriggered: {
            if (appWindow.aviLocalSeekPending) {
                console.warn("SailVideo AVI seek: timeout phase="
                             + appWindow.aviLocalSeekPhase
                             + " target=" + appWindow.aviLocalSeekTarget
                             + " actual=" + mediaPlayer.position)
                appWindow.finishAviLocalSeek("timeout")
            }
        }
    }

    Timer {
        id: aviLocalSeekResumeTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (!appWindow.playerSuspended
                    && !appWindow.videoCastActive
                    && mediaPlayer.status !== MediaPlayer.NoMedia
                    && mediaPlayer.status !== MediaPlayer.InvalidMedia
                    && mediaPlayer.playbackState !== MediaPlayer.PlayingState) {
                mediaPlayer.play()
            }
        }
    }

    Timer {
        id: adjustmentStatusTimer
        interval: 1200
        repeat: false
        onTriggered: appWindow.adjustmentStatus = ""
    }

    Timer {
        id: localVolumeReapplyTimer
        interval: 200
        repeat: true
        onTriggered: {
            if (appWindow.videoCastActive
                    || mediaPlayer.playbackState !== MediaPlayer.PlayingState) {
                stop()
                return
            }

            appWindow.applyLocalPlaybackVolume()
            appWindow.localVolumeReapplyAttempts += 1
            if (appWindow.localVolumeReapplyAttempts >= 5) {
                stop()
            }
        }
    }

    Timer {
        id: castPictureSlideshowTimer
        interval: Math.max(1, appSettings.pictureSlideshowSeconds) * 1000
        repeat: true
        running: appWindow.castPictureSlideshowRunning
                 && appWindow.castActivePicture
                 && appWindow.pictureQueue.length > 1
        onTriggered: appWindow.advanceCastPictureSlideshow()
    }

    Timer {
        id: castRejoinStartupTimer
        interval: 100
        repeat: false
        onTriggered: appWindow.tryRejoinDetachedCast(false)
    }

    Timer {
        id: historySaveTimer
        interval: 5000
        repeat: true
        running: appWindow.hasMedia
                 && ((appWindow.videoCastActive && castManager.playing)
                     || (!appWindow.videoCastActive
                         && !appWindow.playerSuspended
                         && mediaPlayer.playbackState === MediaPlayer.PlayingState))
        onTriggered: appWindow.savePlaybackPosition(false)
    }

    initialPage: Component {
        MainPage {}
    }

    cover: Qt.resolvedUrl("cover/CoverPage.qml")

    Component.onCompleted: {
        bindUrlDownloadCache()
        logHistoryState("SailVideo startup")
        if (initialMediaUrl && String(initialMediaUrl).length > 0) {
            if (isNetworkUrl(String(initialMediaUrl))) {
                openNetworkUrl(String(initialMediaUrl), "")
            } else if (isSmbUrl(String(initialMediaUrl))) {
                openRememberedSmbFromUrl(String(initialMediaUrl), "", undefined, false)
            } else {
                openMedia(initialMediaUrl, "")
            }
        } else {
            restoreLastPlayedFromHistory()
            if (appSettings.hasDetachedCastSession) {
                castRejoinStartupTimer.start()
            }
        }
    }

    Component.onDestruction: {
        if (castMode
                && !castManager.mediaStopped
                && (castManager.connected || castManager.casting)
                && (castManager.host.length > 0 || castLastHost.length > 0)) {
            appSettings.setDetachedCastSession(
                        castManager.deviceName.length > 0 ? castManager.deviceName : castLastDeviceName,
                        castManager.host.length > 0 ? castManager.host : castLastHost,
                        castManager.port > 0 ? castManager.port : castLastPort)
        } else if (castMode && castManager.mediaStopped) {
            appSettings.clearDetachedCastSession()
        }
        castDeviceModel.stopDiscovery()
        suspendPlayback()
    }
}

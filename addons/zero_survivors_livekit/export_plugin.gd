@tool
extends EditorPlugin

var export_plugin: AndroidLiveKitExportPlugin

func _enter_tree() -> void:
    export_plugin = AndroidLiveKitExportPlugin.new()
    add_export_plugin(export_plugin)

func _exit_tree() -> void:
    if export_plugin:
        remove_export_plugin(export_plugin)
        export_plugin = null


class AndroidLiveKitExportPlugin extends EditorExportPlugin:
    const PLUGIN_NAME := "ZeroSurvivorsLiveKit"

    func _supports_platform(platform: EditorExportPlatform) -> bool:
        return platform is EditorExportPlatformAndroid

    func _get_name() -> String:
        return PLUGIN_NAME

    func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
        var variant := "debug" if debug else "release"
        return PackedStringArray([
            "res://addons/zero_survivors_livekit/bin/%s/ZeroSurvivorsLiveKit-%s.aar" % [variant, variant]
        ])

    func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
        return PackedStringArray([
            "io.livekit:livekit-android:2.32.0"
        ])

    func _get_android_dependencies_maven_repos(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
        return PackedStringArray([
            "https://jitpack.io"
        ])

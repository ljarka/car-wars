## Android export plugin (ADR 0014 item 1): debug/release AAR by the `debug` flag + Maven deps.
## AARs are build outputs (gitignored) copied to `bin/` by `scripts/verify.sh`. Versions are kept in
## sync with `android-plugin/` by verify.sh (`play-services-nearby`, template Kotlin).
@tool
extends EditorExportPlugin

const PLUGIN_NAME: String = "CarWarsNearby"
const NEARBY_DEP: String = "com.google.android.gms:play-services-nearby:19.3.0"
const ZXING_DEP: String = "com.google.zxing:core:3.5.3"
const KOTLIN_DEP: String = "org.jetbrains.kotlin:kotlin-stdlib:2.1.21"


func _get_name() -> String:
	return PLUGIN_NAME


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
	var variant: String = "debug" if debug else "release"
	return PackedStringArray(["carwars_nearby/bin/carwars-nearby-%s.aar" % variant])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([NEARBY_DEP, ZXING_DEP, KOTLIN_DEP])

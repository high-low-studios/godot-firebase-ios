extends Node

## Firebase App Check. The provider is picked at startup by the
## `FirebaseAppCheckProvider` Info.plist key (app_attest / device_check /
## debug); Auth and Firestore attach tokens on their own once it is installed.
## Use get_app_check_token() for requests the SDK does not make, such as a
## Cloud Function called over HTTPS (send it as `X-Firebase-AppCheck`).

signal app_check_token_result(token: String)
signal app_check_token_error(error_message: String)

var _plugin: Object

func _connect_signals():
	if not _plugin:
		return
	_plugin.connect("app_check_token_result", app_check_token_result.emit)
	_plugin.connect("app_check_token_error", app_check_token_error.emit)

## "app_attest", "device_check", "debug", or "none" (SDK default).
func get_provider() -> String:
	if _plugin:
		return _plugin.get_provider()
	return "none"

func get_app_check_token(force_refresh: bool = false) -> void:
	if _plugin:
		_plugin.get_app_check_token(force_refresh)

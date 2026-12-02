extends RefCounted
## An opt-in evidence recording must attest to the exact existing line and media.
const VoiceLines := preload("res://scripts/audio/voice_lines.gd")
const LINE_ID := "I-00.i00_caesar"
const VOICE_ROOT := "res://assets/audio/voice/"
const AUDIO := "lines/I-00.i00_caesar.ogg"
const VISEMES := "visemes/I-00.i00_caesar.json"
const AUDIO_SHA := "cb68d6066a01c203ba030ce3743b4b7dc4aa17295f62ac7d48f49c8eb1795749"
const VISEMES_SHA := "aa13e02094e7bf5c0c9f012e02f58c4f58c566b5897e1a25f5817f22d33ee5c2"

static func matches(line: Dictionary, recording_sha: String, track_sha: String) -> bool:
	var text: String = str(line.get("text", ""))
	return line.get("line_id") == LINE_ID and line.get("speaker_id") == "caesar" \
		and not text.is_empty() and line.get("text_key") == VoiceLines.text_key(text) \
		and line.get("file") == AUDIO and line.get("visemes") == VISEMES \
		and line.get("sha256") == AUDIO_SHA and recording_sha == AUDIO_SHA \
		and line.get("visemes_sha256") == VISEMES_SHA and track_sha == VISEMES_SHA

static func verified() -> Dictionary:
	var line: Dictionary = VoiceLines.find_line_id(LINE_ID)
	var audio_path := VOICE_ROOT + AUDIO
	var track_path := VOICE_ROOT + VISEMES
	if not FileAccess.file_exists(audio_path) or not FileAccess.file_exists(track_path):
		return {}
	var audio_sha := FileAccess.get_sha256(audio_path)
	var track_sha := FileAccess.get_sha256(track_path)
	if not matches(line, audio_sha, track_sha):
		return {}
	var track := VoiceLines.viseme_track(line)
	var stream := VoiceLines.stream_for(line)
	if track.is_empty() or stream == null or absf(stream.get_length() - float(line.get("duration_s", 0.0))) > 0.003:
		return {}
	return {"line": line, "track": track, "stream": stream, "sha256": audio_sha, "visemes_sha256": track_sha}

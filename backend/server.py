from gemini_service import generate_diary_entry, format_transcript, process_diary 
from flask import Flask, request, jsonify
from faster_whisper import WhisperModel
import tempfile
import os

app = Flask(__name__)

# "small" is a good balance on CPU. Use "medium" for better accuracy but slower.
model = WhisperModel("base", device="cpu", compute_type="int8")


@app.route("/transcribe", methods=["POST"])
def transcribe():
    if "audio" not in request.files:
        return jsonify({"error": "no audio file"}), 400

    audio_file = request.files["audio"]
    temp = tempfile.NamedTemporaryFile(delete=False, suffix=".m4a")
    audio_file.save(temp.name)
    temp.close()

    try:
        segments, info = model.transcribe(temp.name, beam_size=1)
        text = ""
        for segment in segments:
            text += segment.text
        return jsonify({"text": text.strip(), "language": info.language})
    finally:
        os.remove(temp.name)
@app.route("/process-diary", methods=["POST"])
def process_diary_route():
    data = request.get_json(silent=True) or {}

    transcript = data.get("transcript", "").strip()
    language = data.get("language", "english")

    if not transcript:
        return jsonify({"error": "Transcript cannot be empty"}), 400

    try:
        result = process_diary(transcript, language)
        return jsonify(result), 200

    except Exception as e:
        print(f"Diary processing error: {e}")
        return jsonify({"error": str(e)}), 500

@app.route("/process-diary", methods=["POST"])
def process_diary_route():
    data = request.get_json(silent=True) or {}

    transcript = data.get("transcript", "").strip()
    language = data.get("language", "english")

    if not transcript:
        return jsonify({"error": "Transcript cannot be empty"}), 400

    try:
        result = process_diary(transcript, language)
        return jsonify(result), 200

    except Exception as e:
        print(f"Diary processing error: {e}")
        return jsonify({"error": str(e)}), 500
    
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
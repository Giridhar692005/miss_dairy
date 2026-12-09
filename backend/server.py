from flask import Flask, request, jsonify
from faster_whisper import WhisperModel
import tempfile
import os

app = Flask(__name__)

# "small" is a good balance on CPU. Use "medium" for better accuracy but slower.
model = WhisperModel("small", device="cpu", compute_type="int8")


@app.route("/transcribe", methods=["POST"])
def transcribe():
    if "audio" not in request.files:
        return jsonify({"error": "no audio file"}), 400

    audio_file = request.files["audio"]
    temp = tempfile.NamedTemporaryFile(delete=False, suffix=".m4a")
    audio_file.save(temp.name)
    temp.close()

    try:
        segments, info = model.transcribe(temp.name, beam_size=5)
        text = ""
        for segment in segments:
            text += segment.text
        return jsonify({"text": text.strip(), "language": info.language})
    finally:
        os.remove(temp.name)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
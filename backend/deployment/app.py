import os
import sys
import json
import mimetypes
from pathlib import Path

from flask import Flask, request, jsonify
from google import genai
from google.genai import types


# Locate the existing backend folder.
BACKEND_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND_DIR))

# Use ONLY the new deployment API key.
DEPLOY_API_KEY = os.getenv("DEPLOY_GEMINI_API_KEY")

if not DEPLOY_API_KEY:
    raise RuntimeError("DEPLOY_GEMINI_API_KEY is missing")

# The existing gemini_service.py reads GEMINI_API_KEY.
os.environ["GEMINI_API_KEY"] = DEPLOY_API_KEY

# Reuse existing diary and task processing.
from gemini_service import process_diary, parse_tasks

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 30 * 1024 * 1024

client = genai.Client(api_key=DEPLOY_API_KEY)

TRANSCRIPTION_MODEL = "gemini-3.8-flash"


@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "online"}), 200


@app.route("/transcribe", methods=["POST"])
def transcribe():

    audio_file = request.files.get("audio")

    if not audio_file:
        return jsonify({"error": "No audio file received"}), 400

    audio_bytes = audio_file.read()

    if not audio_bytes:
        return jsonify({"error": "Audio file is empty"}), 400

    mime_type = request.files["audio"].mimetype

    if not mime_type or mime_type == "application/octet-stream":
        mime_type = "audio/mp4"
    print("Received MIME:", audio_file.mimetype)
    print("Final MIME sent to Gemini:", mime_type)
    prompt = """
    Transcribe the supplied audio accurately.

    Rules:
    - Preserve the speaker's original words.
    - Do not translate the speech.
    - Preserve Hindi, English and Hinglish naturally.
    - Do not summarize or rewrite.
    - Identify the primary spoken language.

    Return valid JSON with exactly these fields:
    {
        "text": "complete transcription",
        "language": "en, hi, hinglish or another language code"
    }
    """

    try:
        response = client.models.generate_content(
            model=TRANSCRIPTION_MODEL,
            contents=[
                prompt,
                types.Part.from_bytes(
                    data=audio_bytes,
                    mime_type=mime_type
                )
            ],
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                temperature=0.1
            )
        )

        result = json.loads(response.text)

        text = result.get("text", "").strip()
        language = result.get("language", "en").lower()

        if not text:
            return jsonify({"error": "Empty transcription"}), 500

        return jsonify({
            "text": text,
            "language": language
        }), 200

    except Exception as e:
        print("Transcription error:", str(e))
        return jsonify({"error": str(e)}), 500


@app.route("/process-diary", methods=["POST"])
def process_diary_route():

    data = request.get_json(silent=True) or {}

    transcript = data.get("transcript", "").strip()
    language = data.get("language", "english").lower()

    if not transcript:
        return jsonify({"error": "Transcript cannot be empty"}), 400

    language_map = {
        "en": "english",
        "hi": "hindi",
        "hinglish": "hinglish",
        "english": "english",
        "hindi": "hindi"
    }

    language = language_map.get(language, "english")

    try:
        result = process_diary(transcript, language)
        return jsonify(result), 200

    except Exception as e:
        print("Diary processing error:", str(e))
        return jsonify({"error": str(e)}), 500


@app.route("/parse-tasks", methods=["POST"])
def parse_tasks_route():

    data = request.get_json(silent=True) or {}

    text = (data.get("text") or "").strip()
    today = (data.get("today") or "").strip()
    default_date = (data.get("default_date") or today).strip()

    if not text:
        return jsonify({"error": "Text cannot be empty"}), 400

    from datetime import datetime

    try:
        datetime.strptime(today, "%Y-%m-%d")
        datetime.strptime(default_date, "%Y-%m-%d")
    except ValueError:
        return jsonify({
            "error": "Dates must look like YYYY-MM-DD"
        }), 400

    try:
        items = parse_tasks(text, today, default_date)
        return jsonify({"items": items}), 200

    except Exception as e:
        print("Task parsing error:", str(e))
        return jsonify({"error": str(e)}), 500


if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=int(os.environ.get("PORT", 5000))
    )
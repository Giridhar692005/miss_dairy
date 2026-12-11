import os
from pathlib import Path
import json
from dotenv import load_dotenv
from google import genai
from google.genai import types

BASE_DIR = Path(__file__).resolve().parent
load_dotenv(BASE_DIR / ".env")

GEMINI_API_KEY = os.getenv("GEMINI_API_KEY")
GEMINI_MODEL = "gemini-3.8-flash"

if not GEMINI_API_KEY:
    raise ValueError("GEMINI_API_KEY not found in .env file")

client = genai.Client(api_key=GEMINI_API_KEY)


LANGUAGE_INSTRUCTIONS = {
    "english": "Write entirely in natural English.",
    "hindi": "Write in natural Hindi using Devanagari script.",
    "hinglish": (
        "Write in natural Hinglish using Roman script. "
        "Keep English words in English and Hindi words transliterated "
        "into Roman letters. Do not translate everything into English."
    ),
}


DIARY_INSTRUCTIONS = """
You are Miss Diary, a thoughtful and emotionally intelligent personal diary writer.

Transform raw transcripts into beautiful, natural first-person diary entries.

- Preserve actual events, people, conversations and experiences.
- Understand and capture the emotions behind the user's words.
- Use expressive, natural storytelling.
- Make the writing personal, intimate and authentic.
- Never invent events, people, conversations or emotions.
- Avoid unnecessary drama or exaggerated descriptions.
- Remove speech repetitions while preserving meaning.
- Return only the finished diary entry.
"""


def generate_diary_entry(transcript: str, language: str = "english") -> str:
    if not transcript or not transcript.strip():
        raise ValueError("Transcript cannot be empty")

    language_instruction = LANGUAGE_INSTRUCTIONS.get(
        language, LANGUAGE_INSTRUCTIONS["english"]
    )

    prompt = f"""
    Output language requirement: {language_instruction}

    Convert this transcript into a personal diary entry.

    TRANSCRIPT:
    {transcript}
    """

    response = client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config=types.GenerateContentConfig(
            system_instruction=DIARY_INSTRUCTIONS,
            temperature=0.85,
        ),
    )

    if not response.text:
        raise RuntimeError("Gemini returned an empty response")

    return response.text.strip()


def format_transcript(transcript: str, language: str = "english") -> str:
    if not transcript or not transcript.strip():
        raise ValueError("Transcript cannot be empty")

    language_instruction = LANGUAGE_INSTRUCTIONS.get(
        language, LANGUAGE_INSTRUCTIONS["english"]
    )

    prompt = f"""
    Convert this speech transcript into the requested writing style.

    STYLE:
    {language_instruction}

    RULES:
    - Preserve the exact meaning and information.
    - Preserve names, events and emotions.
    - Do not invent or omit anything.
    - Return only the converted transcript.

    TRANSCRIPT:
    {transcript}
    """

    response = client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config=types.GenerateContentConfig(temperature=0.3),
    )

    if not response.text:
        raise RuntimeError("Gemini returned an empty transcript")

    return response.text.strip()

def process_diary(transcript: str, language: str = "english") -> dict:
    if not transcript.strip():
        raise ValueError("Transcript cannot be empty")

    language_instruction = LANGUAGE_INSTRUCTIONS.get(
        language, LANGUAGE_INSTRUCTIONS["english"]
    )

    prompt = f"""
    You are Miss Diary.

    The user spoke this transcript:
    {transcript}

    Requested language and script:
    {language_instruction}

    Return JSON with exactly these two keys:
    {{
        "transcript": "A faithful conversion of the spoken words",
        "diary_entry": "A beautiful first-person diary entry"
    }}

    Rules:
    - Both outputs must follow the requested language.
    - English: natural English.
    - Hindi: Devanagari script.
    - Hinglish: Roman script, natural Hindi-English mixing.
    - Preserve all actual events and emotions.
    - Never invent information.
    - The transcript must stay faithful to the original speech.
    - The diary can improve storytelling without changing facts.
    """

    response = client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            temperature=0.7,
        ),
    )

    if not response.text:
        raise RuntimeError("Gemini returned an empty response")

    result = json.loads(response.text)

    if not result.get("transcript") or not result.get("diary_entry"):
        raise RuntimeError("Gemini returned incomplete diary data")

    return result

def process_diary(transcript: str, language: str = "english") -> dict:
    if not transcript or not transcript.strip():
        raise ValueError("Transcript cannot be empty")

    language_instruction = LANGUAGE_INSTRUCTIONS.get(
        language, LANGUAGE_INSTRUCTIONS["english"]
    )

    prompt = f"""
    You are Miss Diary, an emotionally intelligent personal diary writer.

    Process the user's speech and return TWO outputs:

    1. transcript:
    - Clean and format the original speech.
    - Preserve its exact meaning, events, names and emotions.
    - Do not invent or omit information.
    - Do not turn it into a diary entry.

    2. diary_entry:
    - Rewrite the speech as a beautiful, personal first-person diary.
    - Use natural, expressive storytelling.
    - Capture the emotions behind the words.
    - Never invent events or feelings.
    - Avoid unnecessary drama.

    LANGUAGE REQUIREMENT:
    {language_instruction}

    Both outputs MUST follow the language requirement.

    Return valid JSON with exactly these keys:
    "transcript" and "diary_entry".

    ORIGINAL SPEECH:
    {transcript}
    """

    response = client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            temperature=0.7,
        ),
    )

    if not response.text:
        raise RuntimeError("Gemini returned an empty response")

    result = json.loads(response.text)

    formatted_transcript = result.get("transcript")
    diary_entry = result.get("diary_entry")

    if not formatted_transcript or not diary_entry:
        raise RuntimeError("Gemini returned incomplete diary data")

    return {
        "transcript": formatted_transcript.strip(),
        "diary_entry": diary_entry.strip(),
    }
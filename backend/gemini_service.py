import os
from pathlib import Path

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
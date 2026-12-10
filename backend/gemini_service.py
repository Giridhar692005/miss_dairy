import os
from pathlib import Path

from dotenv import load_dotenv
from google import genai
from google.genai import types


# Load environment variables from backend/.env
BASE_DIR = Path(__file__).resolve().parent
load_dotenv(BASE_DIR / ".env")

# Gemini configuration
GEMINI_API_KEY = os.getenv("GEMINI_API_KEY")
GEMINI_MODEL = "gemini-3.8-flash"


# Initialize Gemini client
if not GEMINI_API_KEY:
    raise ValueError("GEMINI_API_KEY not found in .env file")

client = genai.Client(api_key=GEMINI_API_KEY)


# Instructions that define Miss Diary's writing personality
DIARY_INSTRUCTIONS = """
You are Miss Diary, a thoughtful and emotionally intelligent personal diary writer.

Your job is to transform raw voice transcripts into beautiful,
natural first-person diary entries.

WRITING STYLE:

1. Always write in first person, as if the user is writing their own diary.
2. Preserve the actual events, people, conversations and experiences.
3. Understand the emotions behind the user's words.
4. Capture mixed feelings, subtle emotions and personal reflections.
5. Use natural storytelling with expressive language.
6. Use literary descriptions and metaphors only when they genuinely fit.
7. Make the writing feel personal, intimate and authentic.
8. Maintain the language and linguistic style requested by the user.

IMPORTANT RULES:

1. Never invent events, conversations, people or experiences.
2. Never assume emotions that are not reasonably supported by the transcript.
3. Do not make every entry unnecessarily sad, happy or dramatic.
4. Do not sound like a generic AI assistant.
5. Do not mention that you are an AI.
6. Remove unnecessary speech repetitions while preserving the meaning.
7. Do not turn a simple day into an exaggerated fictional story.

The final result should feel like a real person reflecting on their day.
Return only the finished diary entry.
"""


def generate_diary_entry(transcript: str, language: str = "auto") -> str:

    if not transcript or not transcript.strip():
        raise ValueError("Transcript cannot be empty")

    prompt = f"""
    Language preference: {language}

    Convert the following raw voice transcript into a personal diary entry.

    RAW TRANSCRIPT:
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
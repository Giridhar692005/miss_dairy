import os
from pathlib import Path
import json
from dotenv import load_dotenv
from google import genai
from google.genai import types
import re
from datetime import datetime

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
TASK_KINDS = {"task", "reminder"}


def parse_tasks(text: str, today: str, default_date: str) -> list:
    if not text or not text.strip():
        raise ValueError("Text cannot be empty")

    weekday = datetime.strptime(today, "%Y-%m-%d").strftime("%A")

    prompt = f"""
You organise the plans of a very busy person. The message may be in English,
Hindi or Hinglish (Hindi in Roman letters) and may mix them.

TODAY is {today} ({weekday}). Use it to work out relative dates such as
"tomorrow", "kal", "day after tomorrow", "parso", "next Monday",
"this Friday", "on the 20th".
DEFAULT DATE for tasks with no date mentioned: {default_date}

Split the message into separate items. For each item return:
- "title": short and clear, in the SAME language and script the user used.
  Keep a time phrase in the title if the user said one (for example "Walk at 5 am").
  Do not translate. Do not invent details.
- "date": YYYY-MM-DD.
  For a task with no date mentioned use the DEFAULT DATE.
  For a reminder with no date mentioned use "".
- "time": 24-hour "HH:MM" only if the user said a clock time, otherwise "".
  Use morning/evening words (subah, shaam, raat) to decide am or pm.
  If am or pm is unclear leave "".
- "kind": "reminder" if the user says remind me, remember, don't forget, yaad,
  or it is something to remember rather than something to do and tick off.
  Otherwise "task".

Return valid JSON in exactly this shape:
{{"items": [{{"title": "...", "date": "YYYY-MM-DD", "time": "HH:MM", "kind": "task"}}]}}
If nothing can be extracted return {{"items": []}}.

MESSAGE:
{text}
"""

    response = client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            temperature=0.2,
        ),
    )

    if not response.text:
        raise RuntimeError("Gemini returned an empty response")

    result = json.loads(response.text)
    if isinstance(result, dict):
        raw_items = result.get("items", [])
    else:
        raw_items = result

    items = []
    for raw in raw_items:
        if not isinstance(raw, dict):
            continue

        title = str(raw.get("title", "")).strip()
        if not title:
            continue

        kind = str(raw.get("kind", "task")).strip().lower()
        if kind not in TASK_KINDS:
            kind = "task"

        date = str(raw.get("date", "")).strip()
        try:
            datetime.strptime(date, "%Y-%m-%d")
        except ValueError:
            date = ""
        if not date and kind == "task":
            date = default_date

        time = str(raw.get("time", "")).strip()
        if not re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d", time):
            time = ""

        items.append({"title": title, "date": date, "time": time, "kind": kind})

    return items
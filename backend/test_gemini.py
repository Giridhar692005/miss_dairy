from gemini_service import generate_diary_entry

sample_transcript = """
Today was quite exhausting. I had a lot of work,
but meeting my friends in the evening made me happy.
I was laughing with them, but I still had some things
on my mind. Overall, it was a strange but memorable day.
"""

result = generate_diary_entry(sample_transcript, "English")

print("\n--- GENERATED DIARY ENTRY ---\n")
print(result)

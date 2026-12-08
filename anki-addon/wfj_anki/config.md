**WoW Forever Japanese** has its own settings window: Tools → WoW Forever Japanese → Settings.

- `folder`: your World of Warcraft folder. Empty: the usual places are searched.
- `front`: `sentence` (the whole sentence, with the word marked) or `word` (the word alone).
- `audio`: `back` (the sentence's audio plays with the answer) or `front` (with the question too).
- `deck`: the deck new words go into. Empty: the add-on's own deck, `WoW Forever Japanese`. A deck that is not in the profile, or a filtered deck, means the add-on's own.
- `note_type`: the note type new words are made of. Empty: the add-on's own. A note type that is not in the profile, a cloze type, or one whose first field nothing fills means the add-on's own.
- `fields`: for each note type, by its name, what the game puts in each of its fields: `{"field": "game value"}`. The game values: `Word`, `Reading`, `Dictionary form`, `Its reading`, `Meaning`, `Sentence` (with furigana), `Sentence (no readings)`, `Word (furigana)`, `Japanese sentence`, `Image`, `Audio`, `Source`, `Quest`, `Quest ID`. A field not listed stays empty. Keep the maps of note types you used before: notes made with them keep updating.

Changing `deck` or `note_type` moves no card: notes already made keep their deck and note type, and only new words take the new choice. `front` and `audio` change only the add-on's own note type.

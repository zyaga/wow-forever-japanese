"""The window test's load read: the word data folder loads exactly when a word feature is on (ADR-119)."""

from wfj.dev import client_surface

SAVED = """WFJScanDB = {
\t["probe"] = {
\t\t["load"] = {
\t\t\t["kb"] = 102400,
\t\t\t["wordsKb"] = 51200,
\t\t\t["words"] = WORDS,
\t\t\t["wanted"] = WANTED,
\t\t},
\t},
}
"""


def load(words: int, wanted: int) -> dict[str, float] | None:
    return client_surface.read_load(SAVED.replace("WORDS", str(words)).replace("WANTED", str(wanted)))


def test_the_read_carries_the_word_data_fields():
    assert load(1, 1) == {"kb": 102400.0, "wordsKb": 51200.0, "words": 1.0, "wanted": 1.0}


def test_loaded_while_wanted_and_out_while_not_are_fine():
    assert client_surface.load_problems(load(1, 1)) == []
    assert client_surface.load_problems(load(0, 0)) == []


def test_not_loaded_while_a_word_feature_is_on_is_a_problem():
    (problem,) = client_surface.load_problems(load(0, 1))
    assert "did not load" in problem


def test_loaded_with_every_word_feature_off_is_fine():
    # a word window the run opened (the marks and chat panels open the known words and chat words windows) asks
    assert client_surface.load_problems(load(1, 0)) == []


def test_a_run_from_before_the_word_data_folder_says_nothing():
    assert client_surface.load_problems({"kb": 1.0}) == []
    assert client_surface.load_problems(None) == []

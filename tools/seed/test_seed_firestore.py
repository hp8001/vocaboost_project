#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Unit test cho seed_firestore.py (P17a) — unittest chuẩn, không cài package."""

import collections
import csv
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import seed_firestore as sf


RFIELDS = ["topicId", "word", "partOfSpeech", "cefr_level", "ipa",
           "meaning", "exampleEn", "exampleVi"]


def make_row(topic="family", word="mother", pos="n", cefr="A1",
             ipa="/ˈmʌðər/", meaning="mẹ", en="My mother cooks dinner.",
             vi="Mẹ tôi nấu bữa tối."):
    return [topic, word, pos, cefr, ipa, meaning, en, vi]


def as_rows(*rows):
    """Chuyển danh sách dòng CSV thành [(doc_id, dict)] như load_vocab trả về."""
    out = []
    for r in rows:
        d = dict(zip(RFIELDS, r))
        out.append((f"{d['topicId']}_{sf.slug(d['word'])}", d))
    return out


def write_seed_dir(tmp, rows, topic_ids=("family", "food_drink")):
    tmp = Path(tmp)
    (tmp / "topics.json").write_text(
        json.dumps([{"id": tid, "nameVi": tid, "nameEn": tid, "icon": "",
                     "order": i + 1, "isActive": True}
                    for i, tid in enumerate(topic_ids)], ensure_ascii=False),
        encoding="utf-8")
    (tmp / "badges.json").write_text(json.dumps([]), encoding="utf-8")
    with open(tmp / "vocab_seed.csv", "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(RFIELDS)
        w.writerows(rows)
    return tmp


class TestLengthErrors(unittest.TestCase):
    def _errs(self, **kw):
        return sf.validate_lengths(dict(zip(RFIELDS, make_row(**kw))))

    def test_word_too_long(self):
        self.assertTrue(any("word" in m for m in self._errs(word="a" * 51)))

    def test_meaning_too_long(self):
        self.assertTrue(any("meaning" in m for m in self._errs(meaning="a" * 101)))

    def test_ipa_too_long(self):
        self.assertTrue(any("ipa" in m for m in self._errs(ipa="/" + "a" * 50 + "/")))

    def test_example_en_too_long(self):
        self.assertTrue(any("exampleEn" in m for m in self._errs(en="a" * 201)))

    def test_example_vi_too_long(self):
        self.assertTrue(any("exampleVi" in m for m in self._errs(vi="a" * 201)))

    def test_boundary_limits_pass(self):
        ok = make_row(word="a" * 50, meaning="b" * 100, ipa="/" + "c" * 48 + "/",
                      en="d" * 200, vi="e" * 200)
        self.assertEqual(sf.validate_lengths(dict(zip(RFIELDS, ok))), [])


class TestCrossTopicDuplicates(unittest.TestCase):
    def test_duplicate_word_across_topics_error(self):
        rows = as_rows(make_row("family", "mother"), make_row("food_drink", "mother"))
        self.assertTrue(sf.validate_cross_topic_duplicates(rows))

    def test_no_duplicate_across_topics(self):
        rows = as_rows(make_row("family", "mother"), make_row("food_drink", "father"))
        self.assertEqual(sf.validate_cross_topic_duplicates(rows), [])


class TestExampleContainsWord(unittest.TestCase):
    def test_whole_word_match_ok(self):
        self.assertTrue(sf.contains_word_whole("My mother cooks dinner.", "mother"))
        self.assertTrue(sf.contains_word_whole("MY MOTHER is here.", "mother"))

    def test_inflected_form_warns(self):
        r = make_row(word="parent", en="My parents live near the city center.")
        self.assertTrue(sf.validate_example_contains_word(r[6], r[1]))

    def test_no_warning_when_exact_word_present(self):
        r = make_row(word="parent", en="My parent lives near the city center.")
        self.assertEqual(sf.validate_example_contains_word(r[6], r[1]), [])


class TestWordChars(unittest.TestCase):
    def test_non_alpha_word_warns(self):
        self.assertTrue(sf.validate_word_chars("hello1"))
        self.assertTrue(sf.validate_word_chars("mẹ"))

    def test_alpha_word_ok(self):
        self.assertEqual(sf.validate_word_chars("mother"), [])


class TestIpaChars(unittest.TestCase):
    def test_ascii_apostrophe_warns(self):
        self.assertTrue(sf.validate_ipa_chars("mother", "/mʌð'ər/"))

    def test_ascii_colon_warns(self):
        self.assertTrue(sf.validate_ipa_chars("mother", "/mʌð:ər/"))

    def test_ascii_g_warns(self):
        self.assertTrue(sf.validate_ipa_chars("girl", "/gɜːrl/"))

    def test_unicode_pronunciation_symbols_ok(self):
        self.assertEqual(sf.validate_ipa_chars("grandmother", "/ˈɡrænˌmʌðər/"), [])


class TestWhitespaceControl(unittest.TestCase):
    def test_leading_whitespace_warns(self):
        raw = {"meaning": " mẹ", "exampleEn": "My mother cooks.", "exampleVi": "Mẹ tôi."}
        msgs = sf.validate_whitespace_control("mother", raw)
        self.assertTrue(any("meaning" in m and "khoảng trắng" in m for m in msgs))

    def test_control_char_warns(self):
        raw = {"meaning": "mẹ", "exampleEn": "My mother cooks.", "exampleVi": "Mẹ\t tôi."}
        msgs = sf.validate_whitespace_control("mother", raw)
        self.assertTrue(any("exampleVi" in m and "điều khiển" in m for m in msgs))

    def test_clean_values_ok(self):
        raw = {"meaning": "mẹ", "exampleEn": "My mother cooks.", "exampleVi": "Mẹ tôi."}
        self.assertEqual(sf.validate_whitespace_control("mother", raw), [])


class TestPlanOnlyNew(unittest.TestCase):
    def test_new_id_created(self):
        to_create, same_id, same_word = sf.plan_only_new(
            [("family_mother", "mother")], as_rows(make_row("family", "father")))
        self.assertEqual([d for d, _ in to_create], ["family_father"])
        self.assertEqual(same_id, [])
        self.assertEqual(same_word, [])

    def test_existing_id_skipped(self):
        to_create, same_id, same_word = sf.plan_only_new(
            [("family_mother", "mother")], as_rows(make_row("family", "mother")))
        self.assertEqual(to_create, [])
        self.assertEqual([d for d, _ in same_id], ["family_mother"])
        self.assertEqual(same_word, [])

    def test_duplicate_word_other_id_skipped(self):
        to_create, same_id, same_word = sf.plan_only_new(
            [("family_mother", "mother")], as_rows(make_row("food_drink", "mother")))
        self.assertEqual(to_create, [])
        self.assertEqual(same_id, [])
        self.assertEqual([(d, w, o) for d, w, o in same_word],
                         [("food_drink_mother", "mother", "family_mother")])

    def test_case_insensitive_word_match(self):
        to_create, _, same_word = sf.plan_only_new(
            [("family_mother", "Mother")], as_rows(make_row("food_drink", "mother")))
        self.assertEqual(to_create, [])
        self.assertTrue(same_word)


class TestSummarizeByTopic(unittest.TestCase):
    def test_total_and_distribution(self):
        rows = as_rows(
            make_row("family", "mother", cefr="A1", pos="n"),
            make_row("family", "delicious", cefr="A2", pos="adj"),
            make_row("family", "run", cefr="B1", pos="v"),
            make_row("food_drink", "rice", cefr="A1", pos="n"),
        )
        summary = sf.summarize_by_topic(rows)
        fam = summary["family"]
        self.assertEqual(fam["total"], 3)
        self.assertEqual(fam["cefr"], {"A1": 1, "A2": 1, "B1": 1})
        self.assertEqual(fam["pos"], {"n": 1, "adj": 1, "v": 1})
        self.assertEqual(summary["food_drink"]["total"], 1)

    def test_missing_topic_defaults_empty(self):
        summary = sf.summarize_by_topic(as_rows(make_row("family", "mother")))
        self.assertEqual(summary.get("travel", {"total": 0})["total"], 0)


class TestMissingTopicIds(unittest.TestCase):
    def test_missing_detected(self):
        self.assertEqual(sf.missing_topic_ids({"family", "travel"}, {"family"}), ["travel"])

    def test_none_missing(self):
        self.assertEqual(sf.missing_topic_ids({"family"}, {"family", "travel"}), [])


class TestConfirmOverwrite(unittest.TestCase):
    def test_yes_flag_skips_prompt(self):
        def boom(_):
            raise AssertionError("input_fn không được gọi khi có --yes")
        self.assertTrue(sf.should_proceed(True, input_fn=boom))

    def test_typing_yes_continues(self):
        self.assertTrue(sf.should_proceed(False, input_fn=lambda _: "yes"))
        self.assertTrue(sf.should_proceed(False, input_fn=lambda _: " YES "))

    def test_typing_other_stops(self):
        self.assertFalse(sf.should_proceed(False, input_fn=lambda _: "no"))
        self.assertFalse(sf.should_proceed(False, input_fn=lambda _: ""))


class TestLoadVocabRawPipeline(unittest.TestCase):
    def test_raw_keeps_pre_strip_value_for_whitespace_check(self):
        with tempfile.TemporaryDirectory() as tmp:
            write_seed_dir(tmp, [make_row(meaning="  mẹ  ")], topic_ids=("family",))
            vocab_rows, raw_rows = sf.load_vocab({"family"}, tmp)
            self.assertEqual(vocab_rows[0][1]["meaning"], "mẹ")   # data đã strip
            warns = sf.validate_whitespace_control(vocab_rows[0][1]["word"], raw_rows[0])
            self.assertTrue(warns)                                # raw giữ gốc -> bắt được


class TestKnownInflectedWarnings(unittest.TestCase):
    def test_known_5_inflected_examples_warn(self):
        rows = [
            make_row("family", "parent", en="My parents live near the city center."),
            make_row("family", "relative", en="We invited all our relatives to the party."),
            make_row("food_drink", "vegetable", en="She buys fresh vegetables at the market."),
            make_row("food_drink", "order", pos="v", en="We ordered two pizzas."),
            make_row("travel", "tourist", en="Many tourists visit Da Nang every year."),
        ]
        warns = []
        for r in rows:
            warns += sf.validate_example_contains_word(r[6], r[1])
        self.assertEqual(len(warns), 5)


class TestCurrentSeedData(unittest.TestCase):
    """Dữ liệu thật tools/seed — không gán cứng 100 từ / 10 từ mỗi chủ đề / số cảnh báo."""

    @classmethod
    def setUpClass(cls):
        cls.topics = sf.load_topics()
        cls.topic_ids = {t["id"] for t in cls.topics}
        cls.rows, cls.raw = sf.load_vocab(cls.topic_ids)

    def test_current_data_no_new_errors(self):
        errs = sf.validate_cross_topic_duplicates(self.rows)
        for _, r in self.rows:
            errs += sf.validate_lengths(r)
        self.assertEqual(errs, [])

    def test_current_data_ten_topics_and_all_rows_valid(self):
        self.assertEqual(len(self.topics), 10)
        for _, r in self.rows:
            self.assertIn(r["topicId"], self.topic_ids)

    def test_each_topic_at_least_10_words(self):
        counts = collections.Counter(r["topicId"] for _, r in self.rows)
        for tid in self.topic_ids:
            self.assertGreaterEqual(counts.get(tid, 0), 10)

    def test_badges_loaded(self):
        self.assertEqual(len(sf.load_badges()), 10)


if __name__ == "__main__":
    unittest.main()
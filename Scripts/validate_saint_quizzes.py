#!/usr/bin/env python3
"""Validate the curated saint quiz catalogue against the bundled saints data."""

from __future__ import annotations

import argparse
import json
import sys
import unicodedata
from pathlib import Path
from urllib.parse import urlparse


ROOT = Path(__file__).resolve().parents[1]
QUIZZES_PATH = ROOT / "Klimax" / "saint-quizzes.json"
SAINTS_PATH = ROOT / "Klimax" / "saints.json"
COMPLETED_RANKS = {"apostoloi", "profitai", "ierarchai"}


def search_key(value: str) -> str:
    # Match saintSearchKey in the reader, including punctuation and spacing.
    decomposed = unicodedata.normalize("NFD", value.casefold())
    folded = "".join(character if character.isalnum() else " " for character in decomposed
                     if not unicodedata.combining(character))
    return " ".join(folded.split())


def fail(message: str, errors: list[str]) -> None:
    errors.append(message)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--require-complete", action="store_true",
                        help="also fail on unpublished quizzes in unfinished ranks")
    args = parser.parse_args()
    quizzes_document = json.loads(QUIZZES_PATH.read_text(encoding="utf-8"))
    saints_document = json.loads(SAINTS_PATH.read_text(encoding="utf-8"))
    errors: list[str] = []

    if quizzes_document.get("schemaVersion") != 1:
        fail("schemaVersion must be 1", errors)

    rank_ids = [rank["id"] for rank in saints_document["ranks"]]
    if len(set(rank_ids)) != len(rank_ids):
        fail("duplicate rank IDs in saints.json", errors)
    for rank_id in sorted(COMPLETED_RANKS.difference(rank_ids)):
        fail(f"{rank_id}: completed rank missing from saints.json", errors)
    saints = {
        saint["id"]: saint
        for rank in saints_document.get("ranks", [])
        for saint in rank.get("saints", [])
    }
    if len(saints) != sum(len(rank["saints"]) for rank in saints_document["ranks"]):
        fail("duplicate saint IDs in saints.json", errors)
    missing_hymns = [
        key for key, saint in saints.items()
        if not ((saint.get("apolytikion") or {}).get("textEl") or "").strip()
    ]
    if missing_hymns:
        fail("missing apolytikion text: " + ", ".join(missing_hymns), errors)

    quizzes = quizzes_document.get("quizzes")
    if not isinstance(quizzes, list):
        fail("quizzes must be an array", errors)
        quizzes = []

    seen_saint_ids: set[str] = set()
    seen_prompts: dict[str, str] = {}

    for number, quiz in enumerate(quizzes, start=1):
        if not isinstance(quiz, dict) or not isinstance(quiz.get("saintID"), str):
            fail(f"quiz {number}: expected an object with a saintID string", errors)
            continue
        saint_id = quiz.get("saintID", "")
        label = saint_id or "<missing saintID>"

        if saint_id in seen_saint_ids:
            fail(f"{label}: duplicate quiz", errors)
        seen_saint_ids.add(saint_id)

        if saint_id not in saints:
            fail(f"{label}: saintID does not exist in saints.json", errors)

        source_urls = quiz.get("sourceUrls")
        if (not isinstance(source_urls, list) or len(source_urls) < 2
                or not all(isinstance(url, str) for url in source_urls)):
            fail(f"{label}: sourceUrls must contain at least two references", errors)
        else:
            if len(set(source_urls)) != len(source_urls):
                fail(f"{label}: sourceUrls must not contain duplicates", errors)
            for source_url in source_urls:
                try:
                    parsed = urlparse(source_url)
                except ValueError:
                    parsed = None
                if parsed is None or parsed.scheme != "https" or not parsed.netloc:
                    fail(f"{label}: invalid HTTPS source URL {source_url!r}", errors)
                elif parsed.path in ("", "/"):
                    fail(f"{label}: source URL must link to a specific page {source_url!r}", errors)

        questions = quiz.get("questions")
        if not isinstance(questions, list) or len(questions) != 10:
            count = len(questions) if isinstance(questions, list) else "not an array"
            fail(f"{label}: expected 10 questions, found {count}", errors)
            continue

        if not all(isinstance(question, dict) for question in questions):
            fail(f"{label}: questions must be objects", errors)
            continue
        if questions[0].get("topic") != "feast":
            fail(f"{label}: the first question must use the feast topic", errors)

        topics = [question.get("topic", "") for question in questions]
        if all(isinstance(topic, str) for topic in topics) and len(set(topics)) != len(topics):
            fail(f"{label}: question topics must be unique", errors)

        for index, question in enumerate(questions, start=1):
            prefix = f"{label} question {index}"
            for field in ("topic", "prompt", "correctAnswer", "explanation"):
                value = question.get(field)
                if not isinstance(value, str) or not value.strip():
                    fail(f"{prefix}: {field} must be non-empty text", errors)

            distractors = question.get("distractors")
            if not isinstance(distractors, list) or len(distractors) != 2:
                fail(f"{prefix}: expected exactly two distractors", errors)
                continue
            if not all(isinstance(value, str) and value.strip() for value in distractors):
                fail(f"{prefix}: distractors must be non-empty text", errors)
                continue

            if not isinstance(question.get("correctAnswer"), str) or not isinstance(question.get("prompt"), str):
                continue  # Reported in the field checks above.
            answers = [question["correctAnswer"], *distractors]
            if len({search_key(answer.strip()) for answer in answers}) != 3:
                fail(f"{prefix}: correct answer and distractors must be distinct", errors)

            prompt = question.get("prompt", "").strip()
            prompt_key = search_key(prompt)
            if prompt_key in seen_prompts:
                fail(
                    f"{prefix}: duplicates a prompt from {seen_prompts[prompt_key]}",
                    errors,
                )
            else:
                seen_prompts[prompt_key] = prefix

    print(f"Apolytikia: {len(saints) - len(missing_hymns)}/{len(saints)}")
    covered = len(saints.keys() & seen_saint_ids)
    print(f"Quiz entries: {covered}/{len(saints)} ({len(saints) - covered} pending)")
    for rank in saints_document["ranks"]:
        missing = [s for s in rank["saints"] if s["id"] not in seen_saint_ids]
        total = len(rank["saints"])
        detail = f", first pending: {missing[0]['id']} ({missing[0]['name']})" if missing else ""
        print(f"  {rank['id']}: {total - len(missing)}/{total}{detail}")
        if missing and (args.require_complete or rank["id"] in COMPLETED_RANKS):
            fail(f"{rank['id']}: {len(missing)} missing quizzes, first: {missing[0]['id']}", errors)

    if errors:
        print("Saint quiz validation failed:", file=sys.stderr)
        for error in errors:
            print(f"- {error}", file=sys.stderr)
        return 1

    question_count = sum(len(quiz["questions"]) for quiz in quizzes)
    print(f"Validated {len(quizzes)} published saint quizzes and {question_count} questions.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

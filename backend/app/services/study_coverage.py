"""Conservative, extractive inventory for supported study document text."""
import re
from collections import Counter
from functools import lru_cache
from hashlib import sha256
from typing import NamedTuple


class LearningUnit(NamedTuple):
    id: str
    section: str
    concept: str
    reference: str
    evidence: str
    importance: str


_word = re.compile(r"[^\W_]+(?:[-’'][^\W_]+)*|[=×÷±*/]", re.UNICODE)
_stop = frozenset("a an as at be by in is it of on or to and are for from that the this with was were which when where how can could use using called refers term defined definition step type process important must will".split())
_patterns = {
    "definition": r"\bis defined as\b|\brefers to\b|^definition\s*:",
    "formula": r"\w\s*=[^=]|\w\s*[×÷±]\s*\w|^formula\s*:",
    "comparison": r"\b(?:whereas|in contrast|unlike|compared with|differs from)\b",
    "process": r"\b(?:first|then|finally)\b.{8,}\b(?:then|next|finally)\b|^steps?\s+\d",
    "principle": r"^(?:learning objectives?|principle|exam focus|key finding|takeaway|classification)\s*:|\b(?:causes|results in|consists of|classified into)\b",
}
_signals = {key: re.compile(value, re.I) for key, value in _patterns.items()}
_glossary = re.compile(r"^([\w -]{3,65}) (?:is|are) (?:a|an|the) (.{12,})", re.I)


def tokens(text):
    canonical = text.casefold().replace("×", "*").replace("÷", "/")
    return [word for word in _word.findall(canonical) if word not in _stop]


def inventory(sections):
    return _inventory(tuple((s["id"], s["label"], s["text"]) for s in sections))


@lru_cache(maxsize=24)
def _inventory(sections):
    lines = [
        [line.strip(" \t•–") for line in text.splitlines()
         if not re.match(r"^(?:(?:Page|Slide) \d+\b|Heading:)", line.strip(), re.I)]
        for _, _, text in sections
    ]
    repeats = Counter(line.casefold() for block in lines for line in set(block) if line)
    seen = set()
    units = []
    for (section, label, _), block in zip(sections, lines):
        for line in block:
            for evidence in re.split(r"(?<=[.!?])\s+(?=[A-Z])", line):
                words = tokens(evidence)
                if len(words) < 4:
                    continue
                description = " ".join(words)
                if description in seen:
                    continue
                seen.add(description)
                # Related source sections can share a concept without losing their references.
                heading = re.sub(r"^(?:(?:Page|Slide) \d+\s*:?\s*|Heading:\s*)", "",
                                 label.split(" · ")[0], flags=re.I)
                concept = heading.strip().casefold() or section
                kind = next((name for name, signal in _signals.items() if signal.search(evidence)), None)
                glossary = _glossary.match(evidence)
                if not kind and glossary and heading and set(tokens(heading)) & set(tokens(glossary[1])):
                    kind = "definition"
                supporting = bool(re.match(r"^(?:example|illustration|aside|footnote)\b", evidence, re.I))
                repeated = repeats[line.casefold()] >= 3
                priority = "essential" if kind and not supporting else "supplementary" if supporting or repeated else "supporting"
                key = sha256(description.encode()).hexdigest()[:20]
                units.append(LearningUnit(key, section, concept, label, evidence, priority))
    return tuple(units)


def teaching_text(mode, item):
    if mode == "quiz":
        options = item.get("options", [])
        correct = [options[index] for index in item.get("correct", []) if 0 <= index < len(options)]
        return " ".join([*correct, item.get("explanation", "")])
    if mode == "flashcards":
        return item.get("back", "")
    if mode == "summary":
        return " ".join(item.get("paragraphs", []))
    return item.get("point", "")


def covered_units(mode, item, units):
    response = teaching_text(mode, item)
    material = set(tokens(response))
    covered = []
    for unit in units:
        anchors = set(tokens(unit.evidence))
        required_symbols = {word for word in anchors if word in "=*/±" or word.isdecimal()}
        equation = re.search(r"\b\w+\s*=\s*\w+(?:\s*[×÷+*/−-]\s*\w+)*", unit.evidence)
        if equation:
            math = lambda text: re.sub(r"\s+", "", text.casefold()).replace("×", "*").replace("÷", "/")
            if math(equation[0]) not in math(response):
                continue
        if required_symbols <= material and len(anchors & material) >= max(4, (len(anchors) * 3 + 4) // 5):
            covered.append(unit.id)
    return covered


def workload_floor(sections):
    amounts = Counter(unit.section for unit in inventory(sections) if unit.importance == "essential")
    return {section["id"]: max(1, amounts[section["id"]]) for section in sections}


def partition_sections(text: str) -> list[dict]:
    words = re.split(r"(?m)(?=^(?:(?:Page|Slide)\s+\d+\b|Heading:\s))", text)
    sections = []
    for block in filter(str.strip, words):
        cursor = 0
        while cursor < len(block):
            end = min(cursor + 10000, len(block))
            if end < len(block):
                boundary = block.rfind("\n", cursor + 5000, end)
                if boundary < 0:
                    boundary = block.rfind(" ", cursor + 5000, end)
                if boundary > cursor:
                    end = boundary
            part = block[cursor:end].strip()
            if part:
                heading = re.match(r"(?:(?:Page|Slide)\s+\d+|Heading:)[^\n]{0,100}", block)
                label = heading.group(0) if heading else "Section"
                index = len(sections) + 1
                excerpt = " ".join(part.split()[:8])
                sections.append({"id": f"section-{index}", "label": f"{label} · {index} — {excerpt}", "text": part})
            cursor = end
    return sections

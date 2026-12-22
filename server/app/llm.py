from __future__ import annotations

import json
import re
from typing import Any

import httpx

from app.config import settings
from app.schemas import GradeResult, TokenSpan


class LlmError(Exception):
    pass


PASSAGE_SCHEMA_HINT = """
只返回 JSON，不要 markdown。字段：
{
  "scene": "场景名",
  "body": "不带读音的短文",
  "body_with_readings": "汉字后紧跟括号假名，如 先生（せんせい）",
  "tokens": [{"text": "先生", "reading": "せんせい"}]
}
规则：一次一个场景；短文下不要给中文词义；难度随 set_number 增加，后一组比前一组稍长；适合刚学完五十音、正在学基础句型的学习者。
"""

GRADE_SCHEMA_HINT = """
只返回 JSON，不要 markdown。字段：
{
  "score": 0到100的整数,
  "summary": "总评",
  "sentences": [{"source": "原句", "comment": "讲评", "ok": true}],
  "notes": [{"kind": "word|grammar|phrase", "jp": "...", "reading": "...", "meaning": "中文", "example": "原句"}]
}
把用户译不出或译错的词、重要固定搭配、语法点写入 notes。已掌握且这次译对的内容不要重复堆砌。
"""


def _extract_json(text: str) -> dict[str, Any]:
    text = text.strip()
    if text.startswith("```"):
        text = re.sub(r"^```(?:json)?", "", text).strip()
        text = re.sub(r"```$", "", text).strip()
    try:
        data = json.loads(text)
        if isinstance(data, dict):
            return data
    except json.JSONDecodeError:
        pass
    match = re.search(r"\{.*\}", text, re.S)
    if not match:
        raise LlmError("模型没有返回 JSON")
    data = json.loads(match.group(0))
    if not isinstance(data, dict):
        raise LlmError("模型 JSON 不是对象")
    return data


def _chat(system: str, user: str) -> str:
    if settings.mock_llm or not settings.dashscope_api_key:
        raise LlmError("MOCK")
    url = settings.llm_base_url.rstrip("/") + "/chat/completions"
    headers = {
        "Authorization": f"Bearer {settings.dashscope_api_key}",
        "Content-Type": "application/json",
    }
    payload = {
        "model": settings.llm_model,
        "temperature": 0.4,
        "messages": [
            {"role": "system", "content": system},
            {"role": "user", "content": user},
        ],
    }
    try:
        with httpx.Client(timeout=settings.llm_timeout_seconds) as client:
            response = client.post(url, headers=headers, json=payload)
            response.raise_for_status()
            data = response.json()
            return data["choices"][0]["message"]["content"]
    except Exception as exc:  # noqa: BLE001
        raise LlmError(f"模型调用失败：{exc}") from exc


def _mock_passage(set_number: int, recent_mistakes: list[str]) -> dict[str, Any]:
    scenes = ["便利店", "咖啡馆", "车站", "教室", "餐厅"]
    scene = scenes[(set_number - 1) % len(scenes)]
    extra = "今日（きょう）は雨（あめ）です。" if set_number > 2 else ""
    body = f"すみません。このお茶はいくらですか。冷たいのは百二十円です。お茶を二つください。{extra}"
    body_r = (
        "すみません。このお茶（ちゃ）はいくらですか。"
        "冷（つめ）たいのは百二十円（ひゃくにじゅうえん）です。"
        "お茶（ちゃ）を二（ふた）つください。"
        + ("今日（きょう）は雨（あめ）です。" if set_number > 2 else "")
    )
    tokens = [
        {"text": "お茶", "reading": "ちゃ"},
        {"text": "冷たい", "reading": "つめたい"},
        {"text": "百二十円", "reading": "ひゃくにじゅうえん"},
    ]
    if set_number > 2:
        tokens.append({"text": "雨", "reading": "あめ"})
    if recent_mistakes:
        tokens.append({"text": recent_mistakes[0], "reading": None})
    return {
        "scene": scene,
        "body": body,
        "body_with_readings": body_r,
        "tokens": tokens,
    }


def _mock_grade(translation: str, marked_words: list[str]) -> dict[str, Any]:
    notes = [
        {
            "kind": "word",
            "jp": "冷たい",
            "reading": "つめたい",
            "meaning": "凉的",
            "example": "冷たいのは百二十円です。",
        },
        {
            "kind": "phrase",
            "jp": "お茶を二つください",
            "reading": "おちゃをふたつください",
            "meaning": "请给我两杯茶",
            "example": "お茶を二つください。",
        },
        {
            "kind": "grammar",
            "jp": "冷たいの",
            "reading": "つめたいの",
            "meaning": "凉的那个",
            "example": "冷たいのは百二十円です。",
        },
    ]
    known = {item["jp"] for item in notes}
    readings = {"お茶": "おちゃ", "冷たい": "つめたい", "百二十円": "ひゃくにじゅうえん", "雨": "あめ", "先生": "せんせい"}
    for word in marked_words:
        if word in known:
            continue
        notes.append(
            {
                "kind": "word",
                "jp": word,
                "reading": readings.get(word, word),
                "meaning": "待确认",
                "example": word,
            }
        )
        known.add(word)
    score = 82 if "凉" in translation or "冷" in translation else 70
    return {
        "score": score,
        "summary": "大意清楚。请留意「の」表示「……的那个」。",
        "sentences": [
            {"source": "冷たいのは百二十円です。", "comment": "应译出「凉的那个」。", "ok": "那个" in translation},
            {"source": "お茶を二つください。", "comment": "数量和请求语气可以再核对。", "ok": True},
        ],
        "notes": notes,
    }


def generate_passage(set_number: int, known: list[str], mistakes: list[str]) -> dict[str, Any]:
    user = (
        f"set_number={set_number}\n已掌握：{', '.join(known) or '尚少'}\n"
        f"最近错题：{', '.join(mistakes) or '无'}\n请生成下一组短文。"
    )
    last_error: Exception | None = None
    for _ in range(2):
        try:
            raw = _chat("你是日语短文出题老师。" + PASSAGE_SCHEMA_HINT, user)
            data = _extract_json(raw)
            _validate_passage(data)
            return data
        except LlmError as exc:
            if str(exc) == "MOCK":
                data = _mock_passage(set_number, mistakes)
                _validate_passage(data)
                return data
            last_error = exc
        except Exception as exc:  # noqa: BLE001
            last_error = exc
    raise LlmError(str(last_error) if last_error else "出题失败")


def grade_attempt(passage: dict[str, Any], translation: str, marked_words: list[str]) -> GradeResult:
    user = (
        f"短文：{passage['body_with_readings']}\n"
        f"用户译文：{translation}\n"
        f"用户点选译不出的词：{', '.join(marked_words) or '无'}\n"
        "请批改并给出应入库笔记。"
    )
    last_error: Exception | None = None
    for _ in range(2):
        try:
            raw = _chat("你是日语翻译批改老师。" + GRADE_SCHEMA_HINT, user)
            data = _extract_json(raw)
            return GradeResult.model_validate(data)
        except LlmError as exc:
            if str(exc) == "MOCK":
                return GradeResult.model_validate(_mock_grade(translation, marked_words))
            last_error = exc
        except Exception as exc:  # noqa: BLE001
            last_error = exc
    raise LlmError(str(last_error) if last_error else "批改失败")


def _validate_passage(data: dict[str, Any]) -> None:
    for key in ("scene", "body", "body_with_readings", "tokens"):
        if key not in data:
            raise LlmError(f"短文缺少字段 {key}")
    if "（" not in data["body_with_readings"]:
        raise LlmError("短文未标注读音")
    tokens = [TokenSpan.model_validate(item) for item in data["tokens"]]
    data["tokens"] = [token.model_dump() for token in tokens]
